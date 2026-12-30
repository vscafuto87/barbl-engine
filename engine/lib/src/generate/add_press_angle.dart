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
/// esercizi di `candidates`. Serie, ripetizioni e posto restano gli stessi. In
/// un superset può cambiare anche il compagno, con uno di `mates` che si fa
/// sulla stessa panca. Niente cambio se l'esercizio cita una regola sua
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
  // Il compagno nuovo non ripete un esercizio della settimana (P-WEEK-VARIATION).
  final week = {
    for (final s in sessions)
      for (final b in s.blocks)
        for (final x in b.slots) x.exercise.id,
  };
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
    final wide = p.slot.slot.withCandidates([
      ...p.slot.slot.candidates,
      for (final id in rule.candidates)
        if (!p.slot.slot.candidates.contains(id)) id,
    ]);
    final can = {
      for (final e in withoutAvoided(
        availableCandidates(wide, profile, kb),
        profile,
      ))
        e.id: e,
    };
    // Prima gli esercizi che lo slot già prevede.
    for (final id in [
      ...rule.candidates.where(p.slot.slot.candidates.contains),
      ...rule.candidates.where((c) => !p.slot.slot.candidates.contains(c)),
    ]) {
      final e = can[id];
      if (e == null || here.contains(id)) continue;
      final swapped = p.slot.withExercise(
        e,
        among: p.slot.slot.candidates.contains(id) ? null : wide,
      );
      final slots = [...block.slots]..[p.j] = swapped;
      if (slots.length > 1) {
        if (!lastSetFitsSuperset(swapped, profile)) continue;
        bool together(KbExercise other) =>
            kb.nearby(other, e, equipment: profile.equipment) &&
            kb.practicalPair(
              e,
              other,
              beginner: profile.experience == experienceBeginner,
            );
        var fits = true;
        for (final (o, mate) in block.slots.indexed) {
          if (o == p.j || together(mate.exercise)) continue;
          final other = _mateFor(
            mate,
            {...here, ...week},
            together,
            keep,
            rule,
            profile,
            kb,
          );
          if (other == null) {
            fits = false;
            break;
          }
          slots[o] = other;
        }
        if (!fits) continue;
      }
      final next = ChosenSession(
        session.session,
        [...session.blocks]
          ..[p.b] = ChosenBlock(block.type, block.label, slots),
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

/// Il compagno del superset sulla stessa panca della spinta inclinata: un
/// esercizio di `mates` con lo stesso schema e lo stesso muscolo al posto di
/// [mate]; nullo se non ce n'è uno.
ChosenSlot? _mateFor(
  ChosenSlot mate,
  Set<String> here,
  bool Function(KbExercise) together,
  List<String> keep,
  KbPressAngle rule,
  Profile profile,
  KnowledgeBase kb,
) {
  final now = mate.exercise;
  if (keep.contains(now.id) || mate.rules.any((r) => r != supersetFillRuleId)) {
    return null;
  }
  final wide = mate.slot.withCandidates([
    ...mate.slot.candidates,
    for (final id in rule.mates)
      if (!mate.slot.candidates.contains(id)) id,
  ]);
  for (final e in withoutAvoided(
    availableCandidates(wide, profile, kb),
    profile,
  )) {
    if (!rule.mates.contains(e.id) ||
        here.contains(e.id) ||
        e.pattern != now.pattern ||
        e.primaryMuscle != now.primaryMuscle ||
        !together(e)) {
      continue;
    }
    final swapped = mate.withExercise(
      e,
      among: mate.slot.candidates.contains(e.id) ? null : wide,
    );
    if (lastSetFitsSuperset(swapped, profile)) return swapped;
  }
  return null;
}
