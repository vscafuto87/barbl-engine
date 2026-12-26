import '../contract/profile.dart';
import '../kb/knowledge_base.dart';
import '../kb/models.dart';
import 'assemble_plan.dart' show weekDays;
import 'choose_exercises.dart';
import 'session_time.dart';
import 'superset_fill.dart' show lastSetFitsSuperset;
import 'week_guard.dart';
import 'weekly_volume.dart';

const String _goalStrength = 'strength';

typedef _At = ({int i, int b, int j, ChosenSlot slot});

/// Alla fine nessun multiarticolare torna in due sedute se per lo stesso schema
/// e lo stesso muscolo ce n'è uno che la settimana non usa
/// (`P-WEEK-VARIATION`): i passi prima possono aver escluso l'esercizio diverso
/// solo perché non sta accanto al compagno di un superset.
///
/// Cambia l'ultima delle due sedute o, se non si può, la prima. Se l'esercizio
/// libero non sta in nessuna delle due (gli affondi in cammino in un superset),
/// prende il posto di un terzo multiarticolare, che passa al loro. Serie,
/// ripetizioni e posto restano gli stessi. Non vale per chi comincia, che ripete
/// apposta (`P-BEGINNER-REPEAT`), né per la forza, né per le alzate di cui
/// l'app chiede il carico.
List<ChosenSession> varyCompounds(
  List<ChosenSession> sessions,
  KbTemplate template,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb,
) {
  if (profile.goal == _goalStrength ||
      kb.repeatInWeek.contains(profile.experience)) {
    return sessions;
  }
  final proposed = {
    for (final s in template.sessions)
      for (final b in s.blocks)
        for (final x in b.slots) ...x.candidates,
    for (final e in template.extensions) ...e.slot.candidates,
  };
  int? dayOf(String session) {
    for (final (n, day) in weekDays.indexed) {
      if (template.defaultSchedule[day] == session) return n;
    }
    return null;
  }

  final stuck = <String>{};
  var work = sessions;
  while (true) {
    final lifts = <_At>[
      for (final (i, s) in work.indexed)
        for (final (b, block) in s.blocks.indexed)
          for (final (j, slot) in block.slots.indexed)
            if (slot.exercise.isCompound) (i: i, b: b, j: j, slot: slot),
    ];
    final byId = <String, List<_At>>{};
    for (final x in lifts) {
      (byId[x.slot.exercise.id] ??= []).add(x);
    }
    final again = byId.entries
        .where((e) => e.value.length > 1 && !stuck.contains(e.key))
        .firstOrNull;
    if (again == null) return work;
    final used = byId.keys.toSet();
    List<ChosenSession>? next;
    final now = again.value.first.slot.exercise;
    bool free(_At x) =>
        !x.slot.slot.askLoad &&
        !(profile.previousCycle?.keep.contains(x.slot.exercise.id) ?? false) &&
        x.slot.rules.every((r) => r == supersetFillRuleId);
    final others = [
      for (final e in withoutAvoided(
        availableCandidates(
          again.value.last.slot.slot.withCandidates([
            ...now.substitutes.where(proposed.contains),
          ]),
          profile,
          kb,
        ),
        profile,
      ))
        if (e.pattern == now.pattern &&
            e.primaryMuscle == now.primaryMuscle &&
            !used.contains(e.id) &&
            !(e.loadFallback && !now.loadFallback) &&
            !(stressesProtectedArea(e, profile) &&
                !stressesProtectedArea(now, profile)))
          e,
    ];
    // Un esercizio che carica la schiena non arriva il giorno prima o dopo un
    // altro (`P-AXIAL-SESSION-CAP`).
    bool besideAxial(int i) {
      final day = dayOf(work[i].session.id);
      return day != null &&
          work.any((s) {
            final other = dayOf(s.session.id);
            return other != null &&
                {1, weekDays.length - 1}.contains((other - day).abs()) &&
                s.blocks.any(
                  (b) => b.slots.any((x) => loadsAxially(x.exercise, kb)),
                );
          });
    }

    List<ChosenSession>? put(
      List<ChosenSession> week,
      _At at,
      KbExercise exercise,
    ) =>
        loadsAxially(exercise, kb) &&
            !loadsAxially(at.slot.exercise, kb) &&
            besideAxial(at.i)
        ? null
        : _put(week, at, exercise, profile, prescription, kb);
    bool keeps(List<ChosenSession> week) =>
        !losesGround(work, week, profile, prescription, kb);
    final doubles = again.value.reversed.where(free).toList();
    for (final e in others) {
      for (final at in doubles) {
        final week = put(work, at, e);
        if (week != null && keeps(week)) next ??= week;
      }
    }
    for (final e in others) {
      if (next != null) break;
      for (final third in lifts.where(free)) {
        final x = third.slot.exercise;
        if (byId[x.id]!.length > 1 ||
            x.pattern != now.pattern ||
            x.primaryMuscle != now.primaryMuscle) {
          continue;
        }
        final moved = put(work, third, e);
        if (moved == null) continue;
        for (final at in doubles) {
          final week = put(moved, at, x);
          if (week != null && keeps(week)) next ??= week;
        }
      }
    }
    if (next == null) {
      stuck.add(now.id);
    } else {
      work = next;
    }
  }
}

/// [week] con [exercise] al posto di quello in [at], o null se la seduta ne ha
/// già uno quasi uguale, se non sta accanto al compagno del superset o se la
/// seduta esce dalla durata.
List<ChosenSession>? _put(
  List<ChosenSession> week,
  _At at,
  KbExercise exercise,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb,
) {
  final session = week[at.i];
  final block = session.blocks[at.b];
  for (final (b, x) in session.blocks.indexed) {
    for (final (j, s) in x.slots.indexed) {
      if (b == at.b && j == at.j) continue;
      if (kb.sameFamily(s.exercise.id, exercise.id)) return null;
      if (b == at.b &&
          (!kb.nearby(s.exercise, exercise, equipment: profile.equipment) ||
              !kb.practicalPair(
                exercise,
                s.exercise,
                beginner: profile.experience == experienceBeginner,
              ))) {
        return null;
      }
    }
  }
  final swapped = block.slots[at.j].withExercise(exercise);
  if (block.slots.length > 1 && !lastSetFitsSuperset(swapped, profile)) {
    return null;
  }
  final next = ChosenSession(
    session.session,
    [...session.blocks]
      ..[at.b] = ChosenBlock(
        block.type,
        block.label,
        [...block.slots]..[at.j] = swapped,
      ),
  );
  if (chosenSessionMinutes(next, profile, prescription, kb) >
      profile.sessionDurationMin) {
    return null;
  }
  return [...week]..[at.i] = next;
}
