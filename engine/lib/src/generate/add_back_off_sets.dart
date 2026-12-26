import '../contract/profile.dart';
import '../kb/knowledge_base.dart';
import '../kb/models.dart';
import 'balance_heavy_share.dart';
import 'balance_pulls.dart';
import 'choose_exercises.dart';
import 'session_time.dart';
import 'weekly_volume.dart';

/// Vero se [slot] è un'alzata principale per le serie di back-off di
/// [prescription] (`backOffSets`): uno slot con un pattern di `patterns`
/// (la distensione sopra la testa, con il bilanciere o i manubri), o con un
/// ruolo di `roles` e un multiarticolare: anche la panca con i manubri, dove il
/// bilanciere non c'è (`P-DUMBBELL-REPS`).
bool isBackOffLift(ChosenSlot slot, KbPrescription prescription) {
  final backOff = prescription.backOffSets;
  return backOff != null &&
      (backOff.patterns.contains(slot.slot.pattern) ||
          (slot.exercise.isCompound && backOff.roles.contains(slot.slot.role)));
}

/// Passo 2b-quater, solo per una prescrizione con `backOffSets` (la forza,
/// `P-STRENGTH-BACKOFF`): se una seduta ha ancora tempo, le sue alzate
/// principali ([isBackOffLift]) ricevono serie in più, una alla volta, fino a
/// `backOffSets.maxSets`, prima delle estensioni.
///
/// A ogni passo, tra le alzate della settimana che possono ancora crescere,
/// riceve la serie quella del muscolo primario con meno serie frazionarie
/// nella settimana (a parità, la prima del piano): così squat e stacco
/// crescono insieme. Un rematore o una variante cede però il posto all'alzata
/// principale della stessa seduta, o dello stesso schema, che non ne ha di più:
/// la panca non resta dietro al rematore della sua seduta. Una serie entra solo se la seduta resta entro
/// `sessionDurationMin` secondo [sessionMinutes] e nessun muscolo
/// dell'esercizio supera il tetto del livello. Le sedute non toccate restano
/// le stesse. Con [secondary] crescono anche gli altri multiarticolari pesanti,
/// fino a `backOffSets.secondaryMaxSets` (`P-STRENGTH-TIME`).
List<ChosenSession> addBackOffSets(
  List<ChosenSession> sessions,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb, {
  bool secondary = false,
}) {
  final backOff = prescription.backOffSets;
  if (backOff == null) return sessions;
  final share = prescription.heavySetShare;
  // Le serie a cui può arrivare [slot]; nullo se non cresce in questo passo.
  int? limit(ChosenSlot slot) {
    // Chi comincia impara lo stacco da terra con le serie del ruolo
    // (`P-STRENGTH-NOVICE`).
    if (profile.experience == experienceBeginner &&
        slot.exercise.technicalDemandHigh) {
      return null;
    }
    if (isBackOffLift(slot, prescription) ||
        backOff.extraPatterns.contains(slot.slot.pattern)) {
      return backOff.maxSets;
    }
    if (!secondary ||
        share == null ||
        !slot.exercise.isCompound ||
        !backOff.secondaryPatterns.contains(slot.slot.pattern)) {
      return null;
    }
    final role = prescription.roles[slot.slot.role]!;
    return isHeavySlot(slot, role, share.repsMax)
        ? backOff.secondaryMaxSets
        : null;
  }

  final cap = kb.weeklyVolumeCapFor(profile.experience, profile.goal);
  final work = [
    for (final s in sessions)
      ChosenSession(s.session, [
        for (final b in s.blocks) ChosenBlock(b.type, b.label, [...b.slots]),
      ]),
  ];
  final skip = <int>{
    for (var i = 0; i < work.length; i++)
      if (work[i].blocks.any(
        (b) => b.slots.any((s) => prescription.roles[s.slot.role] == null),
      ))
        i,
  };
  final axialMax = kb.axialMaxSets;
  // Prima dell'ultimo giro una seduta con pochi esercizi aspetta: il tempo va a
  // un complementare, non alla quarta serie di squat (`P-STRENGTH-TIME`).
  final least = secondary ? null : kb.heavyShareMinExercises;
  bool waits(ChosenSession s) {
    if (least == null) return false;
    final counted = [
      for (final b in s.blocks)
        for (final x in b.slots)
          if (prescription.roles[x.slot.role] case final role?)
            if (!role.optional && role.countsTowardDuration) x,
    ];
    return counted.length < least;
  }

  ChosenSlot slotAt((int, int, int) at) =>
      work[at.$1].blocks[at.$2].slots[at.$3];
  bool isMain(ChosenSlot s) =>
      s.exercise.isCompound && backOff.roles.contains(s.slot.role);
  int setsAt((int, int, int) at) =>
      slotAt(at).sets ?? prescription.roles[slotAt(at).slot.role]!.sets;

  final touched = <int>{};
  final blocked = <(int, int, int)>{};
  while (true) {
    final volume = weeklyVolume(work, prescription, kb);
    (int, int, int)? best;
    var bestVolume = double.infinity;
    final mains = <(int, int, int)>[];
    for (var i = 0; i < work.length; i++) {
      if (skip.contains(i) || waits(work[i])) continue;
      final blocks = work[i].blocks;
      for (var b = 0; b < blocks.length; b++) {
        for (var j = 0; j < blocks[b].slots.length; j++) {
          final slot = blocks[b].slots[j];
          final most = limit(slot);
          if (most == null || blocked.contains((i, b, j))) continue;
          final sets = slot.sets ?? prescription.roles[slot.slot.role]!.sets;
          if (sets >= most) continue;
          // In un superset i due esercizi crescono insieme.
          if (blocks[b].slots.any(
            (o) => (o.sets ?? prescription.roles[o.slot.role]!.sets) < sets,
          )) {
            continue;
          }
          // Troppo lavoro sulla zona lombare nella stessa seduta (squat e
          // stacco insieme, `P-AXIAL-SESSION-CAP`).
          if (axialMax != null &&
              loadsAxially(slot.exercise, kb) &&
              axialSets(blocks, prescription, kb) >= axialMax) {
            continue;
          }
          // Quattro tirate di fila (`P-VOL-SESSION-CAP`).
          if (overSessionCap(
            sessionVolume(work[i].blocks, prescription, kb),
            slot.exercise,
            1,
            profile.goal,
            kb,
          )) {
            continue;
          }
          if (isMain(slot)) mains.add((i, b, j));
          final v = volume[slot.exercise.primaryMuscle] ?? 0;
          if (v < bestVolume) {
            bestVolume = v;
            best = (i, b, j);
          }
        }
      }
    }
    var at = best;
    if (at == null) break;
    final pick = at;
    // Con le spinte già molto avanti la tirata può superare un'alzata ferma
    // (`P-PUSH-PULL`).
    final rule = kb.pushPull;
    final pullNeeded =
        rule != null &&
        rule.pull.contains(slotAt(pick).slot.pattern) &&
        pushesLead(work, rule, prescription, kb);
    final pickIsMain = isMain(slotAt(pick));
    // Tra due alzate principali dello stesso schema (panca e Larsen press)
    // viene prima quella che apre la settimana, l'alzata di gara.
    bool behind((int, int, int) m) =>
        slotAt(m).exercise.id != slotAt(pick).exercise.id &&
        setsAt(m) <= setsAt(pick) &&
        (slotAt(m).slot.pattern == slotAt(pick).slot.pattern
            ? !pickIsMain || m.$1 < pick.$1
            : !pickIsMain && m.$1 == pick.$1);
    final first = mains.where(behind).firstOrNull;
    // L'alzata principale è ferma (tetto, tempo o zona lombare): neanche il
    // rematore o la variante la superano.
    if (first == null &&
        !pullNeeded &&
        _mainsOf(work, isMain).any((m) => blocked.contains(m) && behind(m))) {
      blocked.add(pick);
      continue;
    }
    at = first ?? pick;
    final (i, b, j) = at;
    final blocks = work[i].blocks;
    final slot = blocks[b].slots[j];
    final sets = slot.sets ?? prescription.roles[slot.slot.role]!.sets;
    final next = Map<String, double>.of(volume);
    addSets(next, slot.exercise, 1, kb);
    final muscles = [
      slot.exercise.primaryMuscle,
      ...slot.exercise.secondaryMuscles,
    ];
    blocks[b].slots[j] = slot.withSets(sets + 1);
    final fits =
        sessionMinutes(
          work[i].session.focus,
          blocks,
          profile,
          prescription,
          kb,
        ) <=
        profile.sessionDurationMin;
    if (!fits || (cap != null && muscles.any((m) => (next[m] ?? 0) > cap))) {
      blocks[b].slots[j] = slot;
      blocked.add(at);
      continue;
    }
    touched.add(i);
  }
  return [
    for (var i = 0; i < work.length; i++)
      touched.contains(i) ? work[i] : sessions[i],
  ];
}

/// Dove stanno le alzate principali di [sessions].
Iterable<(int, int, int)> _mainsOf(
  List<ChosenSession> sessions,
  bool Function(ChosenSlot) isMain,
) sync* {
  for (var i = 0; i < sessions.length; i++) {
    for (var b = 0; b < sessions[i].blocks.length; b++) {
      final slots = sessions[i].blocks[b].slots;
      for (var j = 0; j < slots.length; j++) {
        if (isMain(slots[j])) yield (i, b, j);
      }
    }
  }
}

/// Ultimo passo della forza (`P-STRENGTH-TIME`): nel tempo che resta gli
/// esercizi scesi sotto le serie del loro ruolo le riprendono, una alla volta
/// dal muscolo con meno serie, finché la seduta resta nella durata, i muscoli
/// sotto i tetti e la quota pesante sopra il minimo.
List<ChosenSession> restoreAccessorySets(
  List<ChosenSession> sessions,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb,
) {
  final share = prescription.heavySetShare;
  final cap = kb.weeklyVolumeCapFor(profile.experience, profile.goal);
  if (share == null || cap == null) return sessions;
  final work = [
    for (final s in sessions)
      ChosenSession(s.session, [
        for (final b in s.blocks) ChosenBlock(b.type, b.label, [...b.slots]),
      ]),
  ];
  final blocked = <(int, int, int)>{};
  var raised = false;
  while (true) {
    final volume = weeklyVolume(work, prescription, kb, includeRamp: true);
    (int, int, int)? best;
    var least = double.infinity;
    for (var i = 0; i < work.length; i++) {
      for (var b = 0; b < work[i].blocks.length; b++) {
        final slots = work[i].blocks[b].slots;
        for (var j = 0; j < slots.length; j++) {
          final slot = slots[j];
          final role = prescription.roles[slot.slot.role];
          if (role == null ||
              role.optional ||
              !role.countsTowardDuration ||
              blocked.contains((i, b, j)) ||
              (slot.sets ?? role.sets) + (slot.rampSets ?? 0) >= role.sets ||
              pushOutgrowsPull(slots, j, kb.pushPull, prescription)) {
            continue;
          }
          final v = volume[slot.exercise.primaryMuscle] ?? 0;
          if (v < least) {
            least = v;
            best = (i, b, j);
          }
        }
      }
    }
    final at = best;
    if (at == null) break;
    final (i, b, j) = at;
    final slots = work[i].blocks[b].slots;
    final slot = slots[j];
    if (overAxialCap(work[i].blocks, slot.exercise, 1, prescription, kb) ||
        overSessionCap(
          sessionVolume(work[i].blocks, prescription, kb, includeRamp: true),
          slot.exercise,
          1,
          profile.goal,
          kb,
        )) {
      blocked.add(at);
      continue;
    }
    slots[j] = slot.withSets(
      (slot.sets ?? prescription.roles[slot.slot.role]!.sets) + 1,
    );
    final next = Map<String, double>.of(volume);
    addSets(next, slot.exercise, 1, kb);
    final counts = heavySets(work, prescription, share.repsMax);
    if (chosenSessionMinutes(work[i], profile, prescription, kb) >
            profile.sessionDurationMin ||
        counts.heavy < share.minShare * counts.total ||
        [
          slot.exercise.primaryMuscle,
          ...slot.exercise.secondaryMuscles,
        ].any((m) => (next[m] ?? 0) > cap)) {
      slots[j] = slot;
      blocked.add(at);
      continue;
    }
    raised = true;
  }
  return raised ? work : sessions;
}
