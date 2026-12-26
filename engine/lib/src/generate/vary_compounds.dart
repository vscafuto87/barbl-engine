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
  final proposed = _proposedBy(template);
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
    bool free(_At x) => _free(x.slot, profile);
    final others = [
      for (final e in _others(
        again.value.last.slot,
        now,
        proposed,
        profile,
        kb,
      ))
        if (!used.contains(e.id)) e,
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

/// Se alla fine i due esercizi di un superset non stanno vicini, uno dei due
/// lascia il posto a un altro dello stesso schema e per lo stesso muscolo che
/// sta accanto al compagno (`P-SUPERSET-NEARBY`): la scelta, uno slot alla
/// volta, non può tornare sul primo quando per il secondo non c'è niente.
///
/// Prima il secondo esercizio, poi il primo. Un multiarticolare che la settimana
/// usa già non entra, tranne per chi comincia (`P-BEGINNER-REPEAT`). Restano
/// ferme le alzate di cui l'app chiede il carico e gli esercizi tenuti dal ciclo
/// scorso o scelti per una regola.
List<ChosenSession> bringTogether(
  List<ChosenSession> sessions,
  KbTemplate template,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb,
) {
  final proposed = _proposedBy(template);
  final repeats = kb.repeatInWeek.contains(profile.experience);
  var work = sessions;
  for (final (i, s) in sessions.indexed) {
    for (final (b, block) in s.blocks.indexed) {
      final slots = block.slots;
      if (slots.length != 2 ||
          kb.nearby(
            slots[0].exercise,
            slots[1].exercise,
            equipment: profile.equipment,
          )) {
        continue;
      }
      final used = {
        for (final s in work)
          for (final b in s.blocks)
            for (final x in b.slots) x.exercise.id,
      };
      List<ChosenSession>? next;
      for (final j in [1, 0]) {
        final slot = slots[j];
        if (next != null || !_free(slot, profile)) continue;
        for (final e in _others(slot, slot.exercise, proposed, profile, kb)) {
          if (e.isCompound && !repeats && used.contains(e.id)) continue;
          if (shareMuscle(e, slots[1 - j].exercise) &&
              !shareMuscle(slot.exercise, slots[1 - j].exercise)) {
            continue;
          }
          final week = _put(
            work,
            (i: i, b: b, j: j, slot: slot),
            e,
            profile,
            prescription,
            kb,
          );
          if (week != null &&
              !losesGround(work, week, profile, prescription, kb)) {
            next = week;
            break;
          }
        }
      }
      work = next ?? work;
    }
  }
  return work;
}

/// Gli esercizi che [template] propone, anche nelle estensioni.
Set<String> _proposedBy(KbTemplate template) => {
  for (final s in template.sessions)
    for (final b in s.blocks)
      for (final x in b.slots) ...x.candidates,
  for (final e in template.extensions) ...e.slot.candidates,
};

/// Vero se l'esercizio di [slot] può cambiare: l'app non ne chiede il carico e
/// nessuna regola l'ha voluto lì.
bool _free(ChosenSlot slot, Profile profile) =>
    !slot.slot.askLoad &&
    !(profile.previousCycle?.keep.contains(slot.exercise.id) ?? false) &&
    slot.rules.every((r) => r == supersetFillRuleId);

/// Gli esercizi che possono prendere il posto di [now] in [slot]: stesso schema
/// e stesso muscolo, tra quelli del template ([proposed]).
List<KbExercise> _others(
  ChosenSlot slot,
  KbExercise now,
  Set<String> proposed,
  Profile profile,
  KnowledgeBase kb,
) => [
  for (final e in withoutAvoided(
    availableCandidates(
      slot.slot.withCandidates([...now.substitutes.where(proposed.contains)]),
      profile,
      kb,
    ),
    profile,
  ))
    if (e.pattern == now.pattern &&
        e.primaryMuscle == now.primaryMuscle &&
        !(e.loadFallback && !now.loadFallback) &&
        !(stressesProtectedArea(e, profile) &&
            !stressesProtectedArea(now, profile)))
      e,
];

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
