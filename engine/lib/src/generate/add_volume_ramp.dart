import '../contract/profile.dart';
import '../kb/knowledge_base.dart';
import '../kb/models.dart';
import 'choose_exercises.dart';
import 'session_time.dart';
import 'week_guard.dart';
import 'weekly_volume.dart';

/// Passo 2e: la rampa del volume (`P-VOL-RAMP`, `parameters/volumeRamp`). Dà
/// `rampSets` della prescrizione agli slot con un ruolo di `rampRoles` che
/// conta nella durata, uno alla volta, prima a quelli il cui muscolo primario
/// è più lontano dal tetto della fascia (`bandMaxByExperience`, contando le
/// serie della rampa già date), a parità nell'ordine di seduta e di posizione.
/// Gli slot il cui muscolo primario è fuori dalla fascia e cede per primo
/// (`cedeFirstMuscles`) vengono per ultimi. Uno slot riceve la rampa se:
///
/// 1. la seduta, con le serie in più, resta entro `sessionDurationMin`
///    ([sessionMinutes] conta già le serie della rampa: è la settimana più
///    lunga);
/// 2. nessun muscolo dell'esercizio supera il tetto con le serie in più; i
///    muscoli che cedono per primi non bloccano. Contano anche i muscoli
///    secondari (con il loro peso): un esercizio lontano dal tetto sul
///    primario resta senza rampa se un suo secondario è già al tetto (per
///    esempio un rematore con i bicipiti a 20).
///
/// Altrimenti si salta. Senza il gruppo `volumeRamp` nella KB, senza
/// `rampRoles` o `rampSets` nella prescrizione o senza tetto restituisce
/// [sessions] invariate. Deterministico.
List<ChosenSession> addVolumeRamp(
  List<ChosenSession> sessions,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb,
) {
  final extra = prescription.rampSets;
  final cap = kb.weeklyVolumeCapFor(profile.experience, profile.goal);
  if (kb.volumeRampFromWeek == null ||
      prescription.rampRoles.isEmpty ||
      extra == null ||
      cap == null) {
    return sessions;
  }
  final cedeFirst = kb.cedeFirstMuscles;
  final blocks = [
    for (final s in sessions)
      [
        for (final b in s.blocks) ChosenBlock(b.type, b.label, [...b.slots]),
      ],
  ];
  final candidates = <(int, int, int)>[
    for (var i = 0; i < blocks.length; i++)
      for (var j = 0; j < blocks[i].length; j++)
        for (var k = 0; k < blocks[i][j].slots.length; k++)
          if (_admitted(blocks[i][j].slots[k], prescription)) (i, j, k),
  ];
  if (candidates.isEmpty) return sessions;

  List<ChosenSession> current() => [
    for (var i = 0; i < sessions.length; i++)
      ChosenSession(sessions[i].session, blocks[i]),
  ];
  final volume = weeklyVolume(current(), prescription, kb, includeRamp: true);
  ChosenSlot slotAt((int, int, int) c) => blocks[c.$1][c.$2].slots[c.$3];

  // Ordine: prima i muscoli che contano nella fascia, poi quelli più lontani
  // dal tetto, poi seduta e posizione.
  int compare((int, int, int) a, (int, int, int) b) {
    final ma = slotAt(a).exercise.primaryMuscle;
    final mb = slotAt(b).exercise.primaryMuscle;
    final la = cedeFirst.contains(ma) ? 1 : 0;
    final lb = cedeFirst.contains(mb) ? 1 : 0;
    if (la != lb) return la - lb;
    if (la == 0) {
      final room = (cap - (volume[mb] ?? 0)).compareTo(cap - (volume[ma] ?? 0));
      if (room != 0) return room;
    }
    if (a.$1 != b.$1) return a.$1 - b.$1;
    if (a.$2 != b.$2) return a.$2 - b.$2;
    return a.$3 - b.$3;
  }

  var changed = false;
  while (candidates.isNotEmpty) {
    candidates.sort(compare);
    final c = candidates.removeAt(0);
    final slot = slotAt(c);
    final next = Map<String, double>.of(volume);
    addSets(next, slot.exercise, extra, kb);
    final overCap = [
      slot.exercise.primaryMuscle,
      ...slot.exercise.secondaryMuscles,
    ].any((m) => !cedeFirst.contains(m) && (next[m] ?? 0) > cap);
    if (overCap) continue;
    // Né oltre il tetto per seduta nella settimana più carica
    // (`P-VOL-SESSION-CAP`).
    if (overSessionCap(
      sessionVolume(blocks[c.$1], prescription, kb, includeRamp: true),
      slot.exercise,
      extra,
      profile.goal,
      kb,
    )) {
      continue;
    }
    final block = blocks[c.$1][c.$2];
    final trial = [...block.slots]..[c.$3] = slot.withRampSets(extra);
    final trialBlocks = [...blocks[c.$1]]
      ..[c.$2] = ChosenBlock(block.type, block.label, trial);
    final minutes = sessionMinutes(
      sessions[c.$1].session.focus,
      trialBlocks,
      profile,
      prescription,
      kb,
    );
    if (minutes > profile.sessionDurationMin) continue;
    blocks[c.$1] = trialBlocks;
    volume
      ..clear()
      ..addAll(next);
    changed = true;
  }
  return changed ? current() : sessions;
}

/// Se nessun esercizio ha ricevuto la rampa perché il tempo è già tutto usato,
/// la rampa viene dalle serie che ci sono (`P-VOL-RAMP`): per ogni muscolo
/// sopra il minimo della fascia, un esercizio con più serie del minimo parte con
/// `rampSets` serie in meno e le riprende dalla settimana `fromWeek`. La
/// settimana più carica, i tetti e la durata non cambiano, e nessun muscolo
/// dell'esercizio che era nella fascia ne esce nelle prime settimane. I
/// distretti dell'enfasi non cedono serie. Con l'obiettivo forza, che non ha
/// una fascia, o con una rampa già data restituisce [sessions].
List<ChosenSession> deferToRamp(
  List<ChosenSession> sessions,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb,
) {
  final extra = prescription.rampSets;
  final minSets = prescription.minSetsPerExercise;
  if (kb.volumeRampFromWeek == null ||
      prescription.rampRoles.isEmpty ||
      prescription.heavySetShare != null ||
      extra == null ||
      minSets == null ||
      sessions.any(
        (s) => s.blocks.any((b) => b.slots.any((x) => x.rampSets != null)),
      )) {
    return sessions;
  }
  final volume = weeklyVolume(sessions, prescription, kb);
  final done = <String>{
    for (final id in profile.emphasis) ...?kb.emphases[id]?.muscles,
  };
  bool staysInBand(String muscle, double weight) {
    final floor = kb.weeklyVolumeMinFor(muscle, profile.goal);
    final now = volume[muscle] ?? 0;
    return kb.volumeExcludedMuscles.contains(muscle) ||
        floor == null ||
        now + 1e-9 < floor ||
        now - extra * weight + 1e-9 >= floor;
  }

  ChosenSlot deferred(ChosenSlot slot) {
    final ex = slot.exercise;
    final sets = slot.sets ?? prescription.roles[slot.slot.role]?.sets;
    final floor = kb.weeklyVolumeMinFor(ex.primaryMuscle, profile.goal);
    if (sets == null ||
        floor == null ||
        sets - extra < minSets ||
        slot.fromEmphasis ||
        done.contains(ex.primaryMuscle) ||
        kb.volumeExcludedMuscles.contains(ex.primaryMuscle) ||
        (volume[ex.primaryMuscle] ?? 0) + 1e-9 < floor ||
        !_admitted(slot, prescription) ||
        !staysInBand(ex.primaryMuscle, kb.primaryWeight) ||
        ex.secondaryMuscles.any(
          (m) => done.contains(m) || !staysInBand(m, kb.secondaryWeight),
        )) {
      return slot;
    }
    addSets(volume, ex, -extra, kb);
    done.add(ex.primaryMuscle);
    return slot.withSets(sets - extra).withRampSets(extra);
  }

  return [
    for (final s in sessions)
      ChosenSession(s.session, [
        for (final b in s.blocks)
          ChosenBlock(b.type, b.label, [for (final x in b.slots) deferred(x)]),
      ]),
  ];
}

/// La stessa regola per la forza (`P-VOL-RAMP`), che non ha una fascia: un
/// multiarticolare leggero (oltre le ripetizioni di `heavySetShare`) con più
/// serie del minimo parte con `rampSets` serie in meno e le riprende dalla
/// settimana `fromWeek`. La settimana più carica e la durata non cambiano, nelle
/// prime settimane pesa di più il lavoro pesante, e un muscolo grande non scende
/// sotto le serie che la forza gli lascia (`strengthLargeFloor`). La settimana
/// di partenza non perde terreno ([losesGround]) e i distretti dell'enfasi non
/// cedono serie.
List<ChosenSession> deferLightLifts(
  List<ChosenSession> sessions,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb,
) {
  final extra = prescription.rampSets;
  final minSets = prescription.minSetsPerExercise;
  final share = prescription.heavySetShare;
  final floor = kb.strengthLargeFloor;
  if (kb.volumeRampFromWeek == null ||
      extra == null ||
      minSets == null ||
      share == null ||
      floor == null) {
    return sessions;
  }
  final large = largeMuscles(kb);
  final spared = {
    for (final id in profile.emphasis) ...?kb.emphases[id]?.muscles,
  };
  var work = sessions;
  for (var i = 0; i < work.length; i++) {
    for (var b = 0; b < work[i].blocks.length; b++) {
      // In un superset le voci restano con le stesse serie.
      if (work[i].blocks[b].slots.length > 1) continue;
      final slot = work[i].blocks[b].slots.single;
      final ex = slot.exercise;
      final role = prescription.roles[slot.slot.role];
      final sets = slot.sets ?? role?.sets;
      if (role == null ||
          sets == null ||
          !ex.isCompound ||
          sets - extra < minSets ||
          slot.fromEmphasis ||
          !_admitted(slot, prescription) ||
          slotReps(slot, role).max <= share.repsMax ||
          [ex.primaryMuscle, ...ex.secondaryMuscles].any(spared.contains)) {
        continue;
      }
      final block = work[i].blocks[b];
      final week = [...work]
        ..[i] = ChosenSession(work[i].session, [
          ...work[i].blocks.take(b),
          ChosenBlock(block.type, block.label, [
            slot.withSets(sets - extra).withRampSets(extra),
          ]),
          ...work[i].blocks.skip(b + 1),
        ]);
      final left = weeklyVolume(week, prescription, kb)[ex.primaryMuscle] ?? 0;
      if ((large.contains(ex.primaryMuscle) && left + 1e-9 < floor) ||
          losesGround(work, week, profile, prescription, kb)) {
        continue;
      }
      work = week;
    }
  }
  return work;
}

/// Toglie le serie della rampa che portano un muscolo oltre il tetto della
/// fascia nella settimana più carica (`P-VOL-RAMP`): serve quando l'enfasi
/// aggiunge un esercizio a un piano che ha già la rampa. Prima dagli esercizi
/// che hanno il muscolo come primario, poi da chi lo allena come secondario,
/// partendo dall'ultimo della settimana. I muscoli che cedono per primi non
/// contano, come in [addVolumeRamp].
List<ChosenSession> rampWithinCap(
  List<ChosenSession> sessions,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb,
) {
  final cap = kb.weeklyVolumeCapFor(profile.experience, profile.goal);
  if (cap == null) return sessions;
  final cedeFirst = kb.cedeFirstMuscles;
  final work = [
    for (final s in sessions)
      ChosenSession(s.session, [
        for (final b in s.blocks) ChosenBlock(b.type, b.label, [...b.slots]),
      ]),
  ];
  final volume = weeklyVolume(work, prescription, kb, includeRamp: true);
  bool over(String m) =>
      !cedeFirst.contains(m) && (volume[m] ?? 0) > cap + 1e-9;
  var changed = false;
  for (final secondary in [false, true]) {
    for (final session in work.reversed) {
      for (final block in session.blocks.reversed) {
        for (var i = block.slots.length - 1; i >= 0; i--) {
          final slot = block.slots[i];
          final ramp = slot.rampSets ?? 0;
          final ex = slot.exercise;
          final muscles = secondary ? ex.secondaryMuscles : [ex.primaryMuscle];
          if (ramp == 0 || !muscles.any(over)) continue;
          addSets(volume, ex, -ramp, kb);
          block.slots[i] = slot.withoutRamp();
          changed = true;
        }
      }
    }
  }
  return changed ? work : sessions;
}

/// Vero se [slot] può ricevere la rampa: ruolo in `rampRoles`, presente nella
/// prescrizione e che conta nella durata, senza serie della rampa già date.
bool _admitted(ChosenSlot slot, KbPrescription prescription) {
  final role = prescription.roles[slot.slot.role];
  return role != null &&
      role.countsTowardDuration &&
      prescription.rampRoles.contains(slot.slot.role) &&
      slot.rampSets == null;
}
