import '../kb/knowledge_base.dart';
import '../kb/models.dart';
import 'choose_exercises.dart';
import 'session_time.dart';
import 'weekly_volume.dart';

/// Ruolo degli esercizi principali, che non perdono serie (formato del
/// template).
const String _roleMain = 'main';

/// Serie della settimana di [sessions] che contano (ruolo nella durata e non
/// facoltativo) e quante di queste sono pesanti (massimo delle ripetizioni
/// entro [repsMax]).
({int heavy, int total}) heavySets(
  Iterable<ChosenSession> sessions,
  KbPrescription prescription,
  int repsMax,
) {
  var heavy = 0;
  var total = 0;
  for (final s in sessions) {
    for (final b in s.blocks) {
      for (final slot in b.slots) {
        final role = prescription.roles[slot.slot.role];
        if (role == null || role.optional || !role.countsTowardDuration) {
          continue;
        }
        final sets = slot.sets ?? role.sets;
        total += sets;
        if (slotReps(slot, role).max <= repsMax) heavy += sets;
      }
    }
  }
  return (heavy: heavy, total: total);
}

/// Passo 2b-bis, solo per una prescrizione con `heavySetShare` (la forza,
/// `P-STRENGTH-REP-ZONE`): finché la quota di serie pesanti della settimana è
/// sotto `minShare`, toglie lavoro a ripetizioni moderate.
///
/// Una serie in meno, una alla volta, a un esercizio non principale e non
/// pesante sopra `timeBudget.minSetsPerExercise`: quello del muscolo primario
/// che nella settimana ha più serie (a parità, l'ultimo).
///
/// Se a 2 serie la quota non c'è ancora, esce un isolamento doppio
/// (`P-STRENGTH-HEAVY-FIRST`, [_redundantIsolation]); poi si ferma (la quota
/// la alzano i multiarticolari pesanti dei template per la forza,
/// `byGoal`, `P-STRENGTH-STRUCTURE`). Le sedute non toccate restano le
/// stesse.
List<ChosenSession> balanceHeavyShare(
  List<ChosenSession> sessions,
  KbPrescription prescription,
  KnowledgeBase kb,
  String goal,
) {
  final share = prescription.heavySetShare;
  if (share == null) return sessions;
  final work = [
    for (final s in sessions)
      ChosenSession(s.session, [
        for (final b in s.blocks) ChosenBlock(b.type, b.label, [...b.slots]),
      ]),
  ];
  final touched = <int>{};
  bool below() {
    final c = heavySets(work, prescription, share.repsMax);
    return c.total > 0 && c.heavy < share.minShare * c.total;
  }

  bool isModerate(ChosenSlot slot, KbRole role) =>
      slotReps(slot, role).max > share.repsMax;

  while (below()) {
    final volume = weeklyVolume(work, prescription, kb);
    ({int s, int b, int j})? best;
    var bestVolume = double.negativeInfinity;
    void consider(int i, int b, int j) {
      final slot = work[i].blocks[b].slots[j];
      final v = volume[slot.exercise.primaryMuscle] ?? 0;
      if (v >= bestVolume) {
        bestVolume = v;
        best = (s: i, b: b, j: j);
      }
    }

    final minSets = prescription.minSetsPerExercise;
    if (minSets != null) {
      for (var i = 0; i < work.length; i++) {
        for (var b = 0; b < work[i].blocks.length; b++) {
          for (var j = 0; j < work[i].blocks[b].slots.length; j++) {
            final slot = work[i].blocks[b].slots[j];
            final role = prescription.roles[slot.slot.role];
            if (role == null ||
                slot.slot.role == _roleMain ||
                role.optional ||
                !role.countsTowardDuration ||
                !isModerate(slot, role) ||
                (slot.sets ?? role.sets) <= minSets) {
              continue;
            }
            consider(i, b, j);
          }
        }
      }
    }
    var at = best;
    final drop = at == null;
    if (drop) {
      at = _redundantIsolation(
        work,
        prescription,
        kb,
        goal,
        volume,
        isModerate,
      );
    }
    if (at == null) break;
    touched.add(at.s);
    final blocks = work[at.s].blocks;
    if (drop) {
      final slots = blocks[at.b].slots..removeAt(at.j);
      if (slots.isEmpty) {
        blocks.removeAt(at.b);
      } else if (slots.length == 1) {
        blocks[at.b] = ChosenBlock('single', null, slots);
      }
      continue;
    }
    final slot = blocks[at.b].slots[at.j];
    final sets = slot.sets ?? prescription.roles[slot.slot.role]!.sets;
    blocks[at.b].slots[at.j] = slot.withSets(sets - 1);
  }
  return [
    for (var i = 0; i < work.length; i++)
      touched.contains(i) ? work[i] : sessions[i],
  ];
}

/// L'isolamento moderato da togliere: il suo muscolo ne ha un altro nella
/// settimana e resta sopra il minimo della fascia, e la seduta tiene almeno
/// `heavyShareMinExercises` esercizi. Quello del muscolo con più serie (a
/// parità, l'ultimo); nullo se non c'è.
({int s, int b, int j})? _redundantIsolation(
  List<ChosenSession> work,
  KbPrescription prescription,
  KnowledgeBase kb,
  String goal,
  Map<String, double> volume,
  bool Function(ChosenSlot, KbRole) isModerate,
) {
  final keep = kb.heavyShareMinExercises;
  if (keep == null) return null;
  bool counts(ChosenSlot slot) {
    final role = prescription.roles[slot.slot.role];
    return role != null && !role.optional && role.countsTowardDuration;
  }

  final direct = <String, int>{};
  for (final s in work) {
    for (final slot in s.blocks.expand((b) => b.slots).where(counts)) {
      direct.update(
        slot.exercise.primaryMuscle,
        (n) => n + 1,
        ifAbsent: () => 1,
      );
    }
  }
  ({int s, int b, int j})? best;
  var bestVolume = double.negativeInfinity;
  for (var i = 0; i < work.length; i++) {
    final blocks = work[i].blocks;
    if (blocks.expand((b) => b.slots).where(counts).length <= keep) continue;
    final supersets = blocks.where((b) => b.type == 'superset').length;
    for (var b = 0; b < blocks.length; b++) {
      // L'ultimo superset della seduta resta, come nel taglio per la durata.
      if (blocks[b].type == 'superset' && supersets == 1) continue;
      for (var j = 0; j < blocks[b].slots.length; j++) {
        final slot = blocks[b].slots[j];
        final ex = slot.exercise;
        if (!counts(slot) || !ex.isIsolation) continue;
        final role = prescription.roles[slot.slot.role]!;
        if (!isModerate(slot, role)) continue;
        final v = volume[ex.primaryMuscle] ?? 0;
        final floor = kb.weeklyVolumeMinFor(ex.primaryMuscle, goal);
        final left = v - (slot.sets ?? role.sets) * kb.primaryWeight;
        if (direct[ex.primaryMuscle]! < 2 || floor == null || left < floor) {
          continue;
        }
        if (v >= bestVolume) {
          bestVolume = v;
          best = (s: i, b: b, j: j);
        }
      }
    }
  }
  return best;
}
