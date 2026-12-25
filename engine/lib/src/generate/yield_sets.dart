import '../contract/profile.dart';
import '../kb/knowledge_base.dart';
import '../kb/models.dart';
import 'choose_exercises.dart';
import 'cover_floor.dart';
import 'raise_to_band.dart';
import 'session_time.dart';
import 'weekly_volume.dart';

// Valore dell'obiettivo del profilo (formato del contratto).
const String _goalStrength = 'strength';

/// Un muscolo piccolo non riceve più serie dei grandi quando il tempo non basta
/// (`yieldSets` di `parameters/belowBand`, `P-SMALL-YIELD`): finché un muscolo di
/// `from` ne ha più del più basso di `to` che sta sotto il minimo della fascia,
/// i suoi isolamenti cedono serie a un esercizio di quel muscolo nella stessa
/// seduta. Quando nessun grande può più ricevere tocca ai muscoli di `then`, se
/// lo scambio non li porta sopra chi cede.
///
/// Uno scambio vale solo se la settimana non si allontana dai minimi (la somma
/// delle serie che mancano, [bandShortfall]) e se tetti, superset e durata
/// reggono. Un muscolo dell'enfasi non cede. Con l'obiettivo forza, che non ha
/// una fascia, o senza il valore nella KB restituisce [sessions].
List<ChosenSession> yieldSets(
  List<ChosenSession> sessions,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb,
) {
  final rule = kb.yieldSets;
  final minSets = prescription.minSetsPerExercise;
  if (rule == null || minSets == null || profile.goal == _goalStrength) {
    return sessions;
  }
  final spared = {
    for (final id in profile.emphasis) ...?kb.emphases[id]?.muscles,
  };
  var work = sessions;
  for (final from in rule.from) {
    if (spared.contains(from)) continue;
    while (true) {
      final volume = weeklyVolume(work, prescription, kb);
      double of(String m) => volume[m] ?? 0;
      bool below(String m) =>
          of(m) + 1e-9 <
          (kb.weeklyVolumeMinFor(m, profile.goal, profile.experience) ?? 0);
      final large = [
        for (final m in rule.to)
          if (below(m) && of(from) > of(m) + 1e-9) m,
      ]..sort((a, b) => of(a).compareTo(of(b)));
      final others = [
        for (final m in rule.then)
          if (below(m) &&
              of(from) - kb.primaryWeight + 1e-9 >= of(m) + kb.primaryWeight)
            m,
      ];
      List<ChosenSession>? next;
      for (final to in [...large, ...others]) {
        next = _exchange(work, from, to, minSets, profile, prescription, kb);
        if (next != null) break;
      }
      if (next == null) break;
      work = next;
    }
  }
  return work;
}

int _setsOf(ChosenSlot slot, KbPrescription prescription) =>
    slot.sets ?? prescription.roles[slot.slot.role]!.sets;

/// Una serie in più a un esercizio di [to], pagata dagli isolamenti di [from]
/// della stessa seduta; null se nessuno scambio va bene. Tra quelli che vanno
/// bene vince chi lascia meno serie mancanti, a parità il primo.
List<ChosenSession>? _exchange(
  List<ChosenSession> work,
  String from,
  String to,
  int minSets,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb,
) {
  final most = kb.raiseMaxSets ?? 0;
  final cap = kb.weeklyVolumeCapFor(profile.experience, profile.goal);
  final least = kb.weeklyVolumeFloor ?? 0;
  final before = bandShortfall(work, profile, prescription, kb);
  List<ChosenSession>? best;
  var bestMissing = before + 1e-9;
  for (var i = 0; i < work.length; i++) {
    final blocks = work[i].blocks;
    for (var b = 0; b < blocks.length; b++) {
      for (var j = 0; j < blocks[b].slots.length; j++) {
        final slot = blocks[b].slots[j];
        final role = prescription.roles[slot.slot.role];
        if (role == null ||
            role.optional ||
            !role.countsTowardDuration ||
            slot.exercise.primaryMuscle != to) {
          continue;
        }
        final sets = _setsOf(slot, prescription) + 1;
        if (sets + (slot.rampSets ?? 0) > most ||
            overAxialCap(blocks, slot.exercise, 1, prescription, kb) ||
            blocks[b].slots.any((o) => sets - _setsOf(o, prescription) > 1)) {
          continue;
        }
        final raised = withSlotSets(work[i], b, j, sets);
        final paid = _paid(raised, from, minSets, profile, prescription, kb);
        if (paid == null) continue;
        final candidate = [
          for (var k = 0; k < work.length; k++) k == i ? paid : work[k],
        ];
        // Chi cede non scende sotto il minimo di fondo.
        final after = weeklyVolume(candidate, prescription, kb)[from] ?? 0;
        if (after + 1e-9 < least) continue;
        final peak = weeklyVolume(
          candidate,
          prescription,
          kb,
          includeRamp: true,
        );
        if (cap != null &&
            [
              slot.exercise.primaryMuscle,
              ...slot.exercise.secondaryMuscles,
            ].any((m) => (peak[m] ?? 0) > cap + 1e-9)) {
          continue;
        }
        if (overSessionCap(
          sessionVolume(paid.blocks, prescription, kb, includeRamp: true),
          slot.exercise,
          0,
          profile.goal,
          kb,
        )) {
          continue;
        }
        final missing = bandShortfall(candidate, profile, prescription, kb);
        if (missing < bestMissing - (best == null ? 0 : 1e-9)) {
          best = candidate;
          bestMissing = missing;
        }
      }
    }
  }
  return best;
}

/// [session] con meno serie agli isolamenti di [from], almeno una e quante ne
/// servono per stare nel tempo: una alla volta fino a [minSets], poi un
/// esercizio aggiunto intero; null se non bastano.
ChosenSession? _paid(
  ChosenSession session,
  String from,
  int minSets,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb,
) {
  var next = session;
  while (true) {
    ({int b, int j, int sets})? at;
    for (var b = 0; b < next.blocks.length; b++) {
      final slots = next.blocks[b].slots;
      for (var j = 0; j < slots.length; j++) {
        final slot = slots[j];
        final role = prescription.roles[slot.slot.role];
        if (role == null ||
            role.optional ||
            !slot.exercise.isIsolation ||
            slot.exercise.primaryMuscle != from) {
          continue;
        }
        final sets = _setsOf(slot, prescription);
        final after = sets > minSets
            ? sets - 1
            : slot.fromExtension
            ? 0
            : null;
        if (after == null ||
            (after > 0 &&
                slots.any((o) => _setsOf(o, prescription) - after > 1))) {
          continue;
        }
        if (at == null || after > at.sets) at = (b: b, j: j, sets: after);
      }
    }
    if (at == null) return null;
    next = withSlotSets(next, at.b, at.j, at.sets);
    if (chosenSessionMinutes(next, profile, prescription, kb) <=
        profile.sessionDurationMin) {
      return ChosenSession(next.session, relabelSupersets(next.blocks));
    }
  }
}
