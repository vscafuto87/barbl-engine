import '../contract/profile.dart';
import '../kb/knowledge_base.dart';
import '../kb/models.dart';
import 'add_volume_ramp.dart';
import 'choose_exercises.dart';
import 'session_time.dart';
import 'trim_to_cap.dart';
import 'weekly_volume.dart';

/// Ruoli che non cedono mai serie all'enfasi: gli esercizi principali.
/// Nome di ruolo del formato del template, non un numero di dominio.
const String _roleMain = 'main';

/// Passo 2d: aggiunge alle sedute, prima del finisher facoltativo, gli slot
/// delle enfasi del profilo (`kb/emphasis/`), ciascuno in un blocco singolo.
/// Viene dopo le estensioni, così il piano di base (taglio per la durata ed
/// estensioni) è lo stesso con e senza enfasi e l'enfasi aggiunge lavoro solo
/// al distretto scelto.
///
/// Gli slot si valutano nell'ordine di `emphasis` del profilo e poi in quello
/// dei posti del template; uno slot senza candidati disponibili che la seduta
/// non abbia già si salta. Uno slot entra se la seduta resta entro
/// `sessionDurationMin` secondo [sessionMinutes]. Altrimenti, nell'ordine:
///
/// 1. salta il finisher facoltativo, se senza ci sta (`P-CORE-FINISHER`);
/// 2. fa spazio togliendo serie, una alla volta, ad altri esercizi della
///    seduta (`P-EMPHASIS-TRADE`): mai a un principale, a un esercizio
///    dell'enfasi o a un esercizio che allena un distretto scelto; il
///    muscolo primario che cede resta almeno al centro della fascia
///    (`donorFloorShare` tra `bandMin` e il tetto del livello) e nessun suo
///    muscolo scende sotto `bandMin`; un esercizio scende fino a
///    `timeBudget.minSetsPerExercise` serie, poi esce. Cede per primo il muscolo con più
///    margine. Se anche così la seduta non ci sta, lo slot si salta e le
///    serie tolte tornano.
///
/// Gli esercizi che hanno ceduto serie citano `EMPHASIS-TRADE`; un'enfasi che
/// non trova posto in nessuna seduta cita `EMPHASIS-NO-ROOM` nel primo
/// esercizio del piano che allena il distretto (o, se non ce n'è, nel primo
/// esercizio della seduta del suo primo posto). Le citazioni ci sono solo se
/// la KB ha le motivazioni. Un posto `onlyBelowCap` entra solo se il muscolo
/// dell'esercizio resta entro il tetto della fascia (`P-VOL-BAND-CAP`): se
/// l'enfasi non entra solo per questo, il piano cita `EMPHASIS-AT-CAP` al posto
/// di `EMPHASIS-NO-ROOM`. Con [place] falso non aggiunge nulla e dice soltanto
/// che posto non ce n'è (`emphasiseWithoutLoss`). Senza enfasi restituisce
/// [sessions].
List<ChosenSession> applyEmphasis(
  List<ChosenSession> sessions,
  KbTemplate template,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb, {
  bool place = true,
}) {
  if (profile.emphasis.isEmpty) return sessions;
  // I blocchi non si cambiano mai sul posto: chi cambia un blocco lo
  // sostituisce, così le sedute e i blocchi non toccati restano gli stessi.
  final work = [
    for (final s in sessions) ChosenSession(s.session, [...s.blocks]),
  ];
  final touched = <int>{};
  final indexById = <String, int>{
    for (var i = 0; i < work.length; i++) work[i].session.id: i,
  };
  final emphasised = <String>{
    for (final id in profile.emphasis) ...?kb.emphases[id]?.muscles,
  };
  final floorShare = kb.emphasisDonorFloorShare;
  final minSets = prescription.minSetsPerExercise;
  final bandMin = kb.weeklyVolumeMinOf(profile.goal);
  final cap = kb.weeklyVolumeCapFor(profile.experience, profile.goal);
  final excluded = kb.volumeExcludedMuscles;
  final cedeFirst = kb.cedeFirstMuscles;
  final protectedMuscles = kb.trimProtectedMuscles;
  // Volume del piano senza enfasi: un muscolo di un distretto scelto non
  // scende mai sotto questo valore.
  final base = weeklyVolume(work, prescription, kb);
  final traded = <String>{}; // «seduta|esercizio» che hanno ceduto serie
  final applied = <String>{}; // enfasi con almeno un posto applicato
  final atCap = <String>{}; // enfasi con almeno un posto fermo al tetto
  final tried = <String>{}; // enfasi con almeno un posto provato

  bool fits(int i, List<ChosenBlock> blocks) =>
      sessionMinutes(
        work[i].session.focus,
        blocks,
        profile,
        prescription,
        kb,
      ) <=
      profile.sessionDurationMin;

  bool hasMissingRole(int i) => work[i].blocks.any(
    (b) => b.slots.any((s) => prescription.roles[s.slot.role] == null),
  );

  // Toglie una serie (o lo slot, sotto il minimo) all'esercizio con più
  // margine della seduta [i], per far posto a [pending]; falso se nessuno può
  // cedere.
  bool giveOneSet(int i, ChosenSlot pending) {
    if (floorShare == null || minSets == null) return false;
    if (bandMin == null || cap == null) return false;
    // Soglia di chi cede: il minimo della fascia del muscolo
    // (`bandMinByMuscle`) più la quota fino al tetto.
    double floorOf(String m) {
      final min = kb.weeklyVolumeMinFor(m, profile.goal) ?? bandMin;
      return min + floorShare * (cap - min);
    }

    final volume = weeklyVolume(work, prescription, kb);
    final blocks = work[i].blocks;
    int? bestBlock;
    int? bestSlot;
    var bestMargin = double.negativeInfinity;
    for (var b = 0; b < blocks.length; b++) {
      for (var j = 0; j < blocks[b].slots.length; j++) {
        final slot = blocks[b].slots[j];
        final role = prescription.roles[slot.slot.role];
        if (role == null ||
            slot.slot.role == _roleMain ||
            slot.fromEmphasis ||
            slot.guaranteed ||
            role.optional ||
            !role.countsTowardDuration) {
          continue;
        }
        final exercise = slot.exercise;
        final muscles = [exercise.primaryMuscle, ...exercise.secondaryMuscles];
        // Un esercizio del distretto scelto non cede; uno che lo allena solo
        // come secondario sì, se con l'esercizio dell'enfasi quel muscolo
        // resta almeno al piano senza enfasi.
        if (emphasised.contains(exercise.primaryMuscle)) continue;
        final sets = slot.sets ?? role.sets;
        final give = sets - 1 < minSets ? sets : 1;
        // Un superset perde serie ma non esercizi: resta un superset.
        if (give == sets && blocks[b].type == 'superset') continue;
        final after = Map<String, double>.of(volume);
        addSets(after, exercise, -give, kb);
        addSets(
          after,
          pending.exercise,
          prescription.roles[pending.slot.role]!.sets,
          kb,
        );
        var ok = true;
        for (final m in muscles) {
          // Un muscolo di un distretto scelto non scende sotto il piano senza
          // enfasi, anche se è fuori dalla fascia (il capo anteriore e il
          // posteriore del deltoide con l'enfasi delle spalle).
          if (excluded.contains(m) && !emphasised.contains(m)) continue;
          final limit = emphasised.contains(m)
              ? (base[m] ?? 0)
              : m == exercise.primaryMuscle
              ? floorOf(m)
              : (kb.weeklyVolumeMinFor(m, profile.goal) ?? bandMin);
          if ((after[m] ?? 0) + 1e-9 < limit) ok = false;
        }
        // Un muscolo grande (`trimProtectedMuscles`) non cede se scenderebbe
        // sotto il muscolo piccolo che ne ha di più, come nel taglio per la
        // durata (`P-EMPHASIS-TRADE`, `P-TIME-TRIM`). I muscoli piccoli si
        // misurano sul piano senza enfasi: l'enfasi li fa crescere apposta,
        // anche come secondari.
        final primary = exercise.primaryMuscle;
        if (ok && protectedMuscles.contains(primary)) {
          var largestSmall = 0.0;
          for (final e in base.entries) {
            if (protectedMuscles.contains(e.key) ||
                excluded.contains(e.key) ||
                emphasised.contains(e.key)) {
              continue;
            }
            if (e.value > largestSmall) largestSmall = e.value;
          }
          if ((after[primary] ?? 0) + 1e-9 < largestSmall) ok = false;
        }
        if (!ok) continue;
        // Un muscolo fuori dalla fascia cede per primo: non ha una soglia
        // (salvo quelli che contano con il volume vero, `capOnlyMuscles`).
        final margin = cedeFirst.contains(exercise.primaryMuscle)
            ? double.infinity
            : (after[exercise.primaryMuscle] ?? 0) -
                  floorOf(exercise.primaryMuscle);
        // A parità di margine, l'ultimo esercizio della seduta.
        if (margin >= bestMargin) {
          bestMargin = margin;
          bestBlock = b;
          bestSlot = j;
        }
      }
    }
    if (bestBlock == null || bestSlot == null) return false;
    final block = blocks[bestBlock];
    final slots = [...block.slots];
    final slot = slots[bestSlot];
    final sets = slot.sets ?? prescription.roles[slot.slot.role]!.sets;
    traded.add('${work[i].session.id}|${slot.exercise.id}');
    if (sets - 1 < minSets) {
      slots.removeAt(bestSlot);
    } else {
      slots[bestSlot] = slot.withSets(sets - 1);
    }
    final next = [...blocks];
    if (slots.isEmpty) {
      next.removeAt(bestBlock);
    } else {
      next[bestBlock] = ChosenBlock(block.type, block.label, slots);
    }
    work[i] = ChosenSession(work[i].session, next);
    return true;
  }

  for (final id in profile.emphasis) {
    final placements = kb.emphases[id]?.placements[template.id];
    if (placements == null) continue;
    for (final placement in placements) {
      final i = indexById[placement.session];
      if (i == null || hasMissingRole(i)) continue;
      if (prescription.roles[placement.slot.role] == null) continue;
      // Il primo candidato disponibile che la seduta non ha già (anche da
      // un'enfasi precedente): l'enfasi non ripete un esercizio.
      final used = <String>{
        for (final block in work[i].blocks)
          for (final slot in block.slots) slot.exercise.id,
      };
      // Tra questi, un esercizio fermo del ciclo scorso solo se non c'è
      // altro (`previousCycle.avoid`).
      final fresh = withoutAvoided([
        for (final candidate in availableCandidates(
          placement.slot,
          profile,
          kb,
        ))
          if (!used.contains(candidate.id)) candidate,
      ], profile);
      final exercise = fresh.isEmpty ? null : fresh.first;
      if (exercise == null) continue;
      final fullSets = prescription.roles[placement.slot.role]!.sets;
      var roleSets = fullSets;
      if (placement.onlyBelowCap && cap != null) {
        // Le serie che entrano sotto il tetto, mai meno del minimo per
        // esercizio.
        final volume = weeklyVolume(work, prescription, kb, includeRamp: true);
        final least = minSets ?? fullSets;
        while (roleSets >= least &&
            _overCap(volume, exercise, roleSets, cap, kb)) {
          roleSets--;
        }
        if (roleSets < least) {
          atCap.add(id);
          continue;
        }
      }
      tried.add(id);
      if (!place) continue;
      final added = ChosenSlot(placement.slot, exercise, fromEmphasis: true);
      final block = ChosenBlock('single', null, [
        roleSets == fullSets ? added : added.withSets(roleSets),
      ]);
      final withBlock = insertBeforeOptionalTail(work[i].blocks, [
        block,
      ], prescription);
      if (fits(i, withBlock)) {
        work[i] = ChosenSession(work[i].session, withBlock);
        applied.add(id);
        touched.add(i);
        continue;
      }
      // L'enfasi scelta dalla persona vince sul finisher facoltativo: se
      // senza il finisher ci sta, il finisher salta (`P-CORE-FINISHER`).
      if (optionalTailSets(work[i].blocks, prescription) > 0) {
        final noTail = insertBeforeOptionalTail(
          work[i].blocks,
          [block],
          prescription,
          dropTail: true,
        );
        if (fits(i, noTail)) {
          work[i] = ChosenSession(work[i].session, noTail);
          applied.add(id);
          touched.add(i);
          continue;
        }
      }
      // Fa spazio togliendo serie a chi ha margine (`P-EMPHASIS-TRADE`).
      final before = work[i];
      final tradedBefore = {...traded};
      var placed = false;
      while (giveOneSet(i, block.slots.single)) {
        final candidate = insertBeforeOptionalTail(work[i].blocks, [
          block,
        ], prescription);
        if (fits(i, candidate)) {
          work[i] = ChosenSession(work[i].session, candidate);
          placed = true;
          break;
        }
      }
      // Senza altre serie da prendere, l'esercizio dell'enfasi entra con il
      // minimo di serie per esercizio, se così ci sta.
      if (!placed && minSets != null && minSets < roleSets) {
        final reduced = ChosenBlock('single', null, [
          block.slots.single.withSets(minSets),
        ]);
        final candidate = insertBeforeOptionalTail(work[i].blocks, [
          reduced,
        ], prescription);
        if (fits(i, candidate)) {
          work[i] = ChosenSession(work[i].session, candidate);
          placed = true;
        }
      }
      if (placed) {
        applied.add(id);
        touched.add(i);
      } else {
        work[i] = before;
        traded
          ..clear()
          ..addAll(tradedBefore);
      }
    }
  }

  if (applied.isEmpty &&
      !_inPlan(kb, emphasisNoRoomRuleId) &&
      !_inPlan(kb, emphasisAtCapRuleId)) {
    return sessions;
  }
  final tradeRule = _inPlan(kb, emphasisTradeRuleId);
  final noRoomRule = _inPlan(kb, emphasisNoRoomRuleId);
  final atCapRule = _inPlan(kb, emphasisAtCapRuleId);
  // Dove citare EMPHASIS-NO-ROOM ed EMPHASIS-AT-CAP: «seduta|esercizio» per
  // enfasi.
  final noRoom = <String>{};
  final full = <String>{};
  if (noRoomRule || atCapRule) {
    for (final id in profile.emphasis) {
      if (applied.contains(id)) continue;
      final onlyCap = atCap.contains(id) && !tried.contains(id);
      if (onlyCap ? !atCapRule : !noRoomRule) continue;
      final emphasis = kb.emphases[id];
      final placements = emphasis?.placements[template.id];
      if (emphasis == null || placements == null || placements.isEmpty) {
        continue;
      }
      String? target;
      for (final s in work) {
        for (final b in s.blocks) {
          for (final slot in b.slots) {
            if (target == null &&
                emphasis.muscles.contains(slot.exercise.primaryMuscle)) {
              target = '${s.session.id}|${slot.exercise.id}';
            }
          }
        }
      }
      if (target == null) {
        final i = indexById[placements.first.session];
        final first = i == null || work[i].blocks.isEmpty
            ? null
            : work[i].blocks.first.slots.first;
        if (first != null) {
          target = '${work[i!].session.id}|${first.exercise.id}';
        }
      }
      if (target != null) (onlyCap ? full : noRoom).add(target);
    }
  }
  if (!tradeRule) traded.clear();
  List<String> rulesOf(String sessionId, ChosenSlot slot) {
    final key = '$sessionId|${slot.exercise.id}';
    return [
      if (traded.contains(key) && slot.sets != null) emphasisTradeRuleId,
      if (noRoom.contains(key)) emphasisNoRoomRuleId,
      if (full.contains(key)) emphasisAtCapRuleId,
    ];
  }

  return [
    for (var i = 0; i < work.length; i++)
      if (!touched.contains(i) &&
          !work[i].blocks.any(
            (b) =>
                b.slots.any((s) => rulesOf(work[i].session.id, s).isNotEmpty),
          ))
        sessions[i]
      else
        ChosenSession(work[i].session, [
          for (final b in work[i].blocks)
            if (b.slots.every((s) => rulesOf(work[i].session.id, s).isEmpty))
              b
            else
              ChosenBlock(b.type, b.label, [
                for (final slot in b.slots)
                  _withRules(slot, rulesOf(work[i].session.id, slot)),
              ]),
        ]),
  ];
}

/// Vero se [sets] serie in più di [exercise] portano il suo muscolo primario
/// oltre [cap] serie a settimana.
bool _overCap(
  Map<String, double> volume,
  KbExercise exercise,
  int sets,
  num cap,
  KnowledgeBase kb,
) {
  final next = Map<String, double>.of(volume);
  addSets(next, exercise, sets, kb);
  return (next[exercise.primaryMuscle] ?? 0) > cap + 1e-9;
}

/// Il piano di [profile] con l'enfasi, mai con meno serie per i distretti
/// scelti del piano senza ([base], già completo). [complete] porta a termine un
/// piano a cui l'enfasi ha aggiunto i suoi esercizi (rampa, superset di
/// riempimento, tetto).
///
/// Nell'ordine (`P-EMPHASIS-NO-LOSS`): l'enfasi prima della rampa e dei
/// superset di riempimento, che usano il tempo che resta; se così un distretto
/// scelto perde serie (l'esercizio dell'enfasi ha preso il posto di un superset
/// di riempimento), l'enfasi sul piano [base], che cede solo dove
/// `P-EMPHASIS-TRADE` lo permette; se nemmeno così va, [base] com'è, e il piano
/// dice che non c'è posto.
List<ChosenSession> emphasiseWithoutLoss({
  required List<ChosenSession> extended,
  required List<ChosenSession> base,
  required List<ChosenSession> Function(List<ChosenSession>) complete,
  required KbTemplate template,
  required Profile profile,
  required KbPrescription prescription,
  required KnowledgeBase kb,
}) {
  final first = complete(
    applyEmphasis(extended, template, profile, prescription, kb),
  );
  bool keeps(List<ChosenSession> plan, {required bool everyMuscleAtPeak}) =>
      _keepsAreas(
        plan,
        base,
        profile,
        prescription,
        kb,
        everyMuscleAtPeak: everyMuscleAtPeak,
      );
  if (keeps(first, everyMuscleAtPeak: true)) return first;
  final onBase = trimToCap(
    rampWithinCap(
      applyEmphasis(base, template, profile, prescription, kb),
      profile,
      prescription,
      kb,
    ),
    profile,
    prescription,
    kb,
  );
  if (keeps(onBase, everyMuscleAtPeak: true)) return onBase;
  if (keeps(first, everyMuscleAtPeak: false)) return first;
  if (keeps(onBase, everyMuscleAtPeak: false)) return onBase;
  return applyEmphasis(base, template, profile, prescription, kb, place: false);
}

/// Vero se in [plan] ogni muscolo dei distretti scelti ha almeno le serie di
/// [base], ogni distretto con un esercizio dell'enfasi ne ha di più, e nella
/// settimana più carica (con la rampa) il distretto non ne ha meno. In quella
/// settimana il guadagno può essere nullo: la rampa del piano senza enfasi
/// porta già il muscolo al tetto. Con [everyMuscleAtPeak] lì il confronto vale
/// anche per ogni muscolo da solo.
bool _keepsAreas(
  List<ChosenSession> plan,
  List<ChosenSession> base,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb, {
  required bool everyMuscleAtPeak,
}) {
  final added = {
    for (final s in plan)
      for (final b in s.blocks)
        for (final slot in b.slots)
          if (slot.fromEmphasis) slot.exercise.primaryMuscle,
  };
  for (final ramp in [false, true]) {
    final now = weeklyVolume(plan, prescription, kb, includeRamp: ramp);
    final before = weeklyVolume(base, prescription, kb, includeRamp: ramp);
    for (final id in profile.emphasis) {
      final muscles = kb.emphases[id]?.muscles ?? const <String>[];
      var gain = 0.0;
      for (final m in muscles) {
        final delta = (now[m] ?? 0) - (before[m] ?? 0);
        if (delta < -1e-9 && (!ramp || everyMuscleAtPeak)) return false;
        gain += delta;
      }
      if (gain < -1e-9) return false;
      if (!ramp && muscles.any(added.contains) && gain <= 1e-9) return false;
    }
  }
  return true;
}

bool _inPlan(KnowledgeBase kb, String ruleId) =>
    kb.rationales.any((r) => r.ruleId == ruleId && r.inPlan);

ChosenSlot _withRules(ChosenSlot slot, List<String> rules) => rules.isEmpty
    ? slot
    : ChosenSlot(
        slot.slot,
        slot.exercise,
        fromEmphasis: slot.fromEmphasis,
        fromExtension: slot.fromExtension,
        guaranteed: slot.guaranteed,
        sets: slot.sets,
        rampSets: slot.rampSets,
        rules: [...slot.rules, ...rules],
        rotation: slot.rotation,
      );
