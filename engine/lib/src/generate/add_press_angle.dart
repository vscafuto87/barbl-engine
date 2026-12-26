import '../contract/profile.dart';
import '../kb/knowledge_base.dart';
import '../kb/models.dart';
import 'choose_exercises.dart';
import 'session_time.dart';
import 'superset_fill.dart' show lastSetFitsSuperset;

/// Dai sei mesi in su, con due spinte orizzontali diverse o più nella
/// settimana, una è inclinata (`pressAngle` di `parameters/exerciseChoice`,
/// `P-CHEST-ANGLES`).
///
/// Cambia l'ultima spinta che non è la prima della settimana, con uno degli
/// esercizi di `candidates` che il suo slot già prevede. Serie, ripetizioni e
/// posto restano gli stessi. Niente cambio se l'esercizio cita una regola sua
/// (il ciclo scorso, le limitazioni), se non si alterna con il compagno del superset
/// o se la seduta esce dalla durata.
List<ChosenSession> addPressAngle(
  List<ChosenSession> sessions,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb,
) {
  final rule = kb.pressAngle;
  if (rule == null ||
      !rule.experiences.contains(profile.experience) ||
      !rule.goals.contains(profile.goal)) {
    return sessions;
  }
  final presses = <({int i, int b, int j, ChosenSlot slot})>[];
  for (final (i, s) in sessions.indexed) {
    for (final (b, block) in s.blocks.indexed) {
      for (final (j, slot) in block.slots.indexed) {
        if (rule.enough.contains(slot.exercise.id)) return sessions;
        if (slot.exercise.pattern != rule.pattern) continue;
        presses.add((i: i, b: b, j: j, slot: slot));
      }
    }
  }
  if ({for (final p in presses) p.slot.exercise.id}.length <
      rule.minExercises) {
    return sessions;
  }
  final first = presses.first.slot.exercise.id;
  final keep = profile.previousCycle?.keep ?? const <String>[];
  for (final p in presses.reversed) {
    final now = p.slot.exercise;
    if (now.id == first ||
        keep.contains(now.id) ||
        p.slot.rules.any((r) => r != supersetFillRuleId)) {
      continue;
    }
    final session = sessions[p.i];
    final block = session.blocks[p.b];
    final here = {
      for (final b in session.blocks)
        for (final s in b.slots) s.exercise.id,
    };
    final can = {
      for (final e in withoutAvoided(
        availableCandidates(p.slot.slot, profile, kb),
        profile,
      ))
        e.id: e,
    };
    for (final id in rule.candidates) {
      final e = can[id];
      if (e == null || here.contains(id)) continue;
      final swapped = p.slot.withExercise(e);
      if (block.slots.length > 1 &&
          (!lastSetFitsSuperset(swapped, profile) ||
              !block.slots.indexed.every(
                (o) =>
                    o.$1 == p.j ||
                    kb.nearby(o.$2.exercise, e, equipment: profile.equipment) &&
                        kb.practicalPair(
                          e,
                          o.$2.exercise,
                          beginner: profile.experience == experienceBeginner,
                        ),
              ))) {
        continue;
      }
      final next = ChosenSession(
        session.session,
        [...session.blocks]
          ..[p.b] = ChosenBlock(
            block.type,
            block.label,
            [...block.slots]..[p.j] = swapped,
          ),
      );
      if (chosenSessionMinutes(next, profile, prescription, kb) >
          profile.sessionDurationMin) {
        continue;
      }
      return [...sessions]..[p.i] = next;
    }
  }
  return sessions;
}
