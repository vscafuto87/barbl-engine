import '../contract/profile.dart';
import '../kb/knowledge_base.dart';
import '../kb/models.dart';
import 'assemble_plan.dart' show weekDays;
import 'choose_exercises.dart';
import 'session_time.dart';
import 'spread_isolations.dart';
import 'superset_fill.dart' show lastSetFitsSuperset, pairIntoSuperset;
import 'week_guard.dart';
import 'weekly_volume.dart';

typedef _At = ({int i, int b, int j, ChosenSlot slot});

/// Un muscolo di `spreadDays` (`parameters/exerciseChoice`,
/// `P-SIDE-DELTS-SPREAD`: i deltoidi laterali) non lavora con un suo isolamento
/// in due giorni di fila.
///
/// Le serie di una delle due sedute passano, nell'ordine: agli altri isolamenti
/// del muscolo, se ne restano almeno due sedute; a una seduta lontana dalle
/// altre, da sole in fondo o in superset; al posto di un isolamento di quella
/// seduta, che prende il suo. Se non c'è posto per tutte ne può mancare una.
/// Le sedute restano nella durata, nessun isolamento supera `raiseMaxSets` e la
/// settimana non perde altro ([losesGround]); se nessuno scambio riesce resta
/// com'era.
List<ChosenSession> spreadDays(
  List<ChosenSession> sessions,
  KbTemplate template,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb,
) {
  var week = sessions;
  for (final muscle in kb.spreadDayMuscles) {
    for (var n = 0; n < sessions.length; n++) {
      final next = _spreadOnce(
        week,
        muscle,
        template,
        profile,
        prescription,
        kb,
      );
      if (next == null) break;
      week = next;
    }
  }
  return week;
}

/// [week] con un isolamento di [muscle] in meno tra quelli in due giorni di
/// fila; null se non ce ne sono o se nessuno scambio riesce.
List<ChosenSession>? _spreadOnce(
  List<ChosenSession> week,
  String muscle,
  KbTemplate template,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb,
) {
  int? dayOf(int i) {
    for (final (n, day) in weekDays.indexed) {
      if (template.defaultSchedule[day] == week[i].session.id) return n;
    }
    return null;
  }

  bool adjacent(int i, int k) {
    final a = dayOf(i), b = dayOf(k);
    return a != null && b != null && (a - b).abs() == 1;
  }

  bool optional(ChosenSlot s) =>
      prescription.roles[s.slot.role]?.optional ?? false;
  bool isolates(ChosenSlot s, String m) =>
      s.exercise.isIsolation && s.exercise.primaryMuscle == m;
  final all = <_At>[
    for (final (i, s) in week.indexed)
      for (final (b, block) in s.blocks.indexed)
        for (final (j, slot) in block.slots.indexed)
          (i: i, b: b, j: j, slot: slot),
  ];
  final direct = [
    for (final a in all)
      if (isolates(a.slot, muscle)) a,
  ];
  final days = {for (final a in direct) a.i};
  bool stuck(int i) => days.any((k) => adjacent(i, k));
  final beginner = profile.experience == experienceBeginner;

  // Un esercizio al posto di un altro (null = tolto).
  List<ChosenSession> put(List<ChosenSession> w, _At at, ChosenSlot? slot) {
    final s = w[at.i];
    final block = s.blocks[at.b];
    final slots = [...block.slots];
    if (slot == null) {
      slots.removeAt(at.j);
    } else {
      slots[at.j] = slot;
    }
    return [...w]
      ..[at.i] = ChosenSession(s.session, [
        for (final (b, x) in s.blocks.indexed)
          if (b != at.b)
            x
          else if (slots.isNotEmpty)
            ChosenBlock(
              slots.length == 1 ? 'single' : block.type,
              slots.length == 1 ? null : block.label,
              slots,
            ),
      ]);
  }

  // [slot] sta bene in [at]: compagno di superset comodo, niente doppioni.
  bool settles(ChosenSlot slot, _At at) {
    for (final o in all) {
      if (o.i != at.i || (o.b == at.b && o.j == at.j)) continue;
      if (o.slot.exercise.id == slot.exercise.id ||
          kb.sameFamily(o.slot.exercise.id, slot.exercise.id)) {
        return false;
      }
      if (o.b == at.b) {
        final a = o.slot.exercise, e = slot.exercise;
        if (!lastSetFitsSuperset(slot, profile) ||
            !kb.nearby(a, e, equipment: profile.equipment) ||
            !kb.practicalPair(a, e, beginner: beginner) ||
            {
              a.primaryMuscle,
              ...a.secondaryMuscles,
            }.any({e.primaryMuscle, ...e.secondaryMuscles}.contains)) {
          return false;
        }
        int n(ChosenSlot s) => s.sets ?? prescription.roles[s.slot.role]!.sets;
        if ((n(o.slot) - n(slot)).abs() > 1) return false;
      }
    }
    return true;
  }

  int sessionsFor(List<ChosenSession> w, String m) => w
      .where(
        (s) => s.blocks.any(
          (b) => b.slots.any((x) => x.exercise.primaryMuscle == m),
        ),
      )
      .length;

  int setsOf(ChosenSlot s) => s.sets ?? prescription.roles[s.slot.role]!.sets;
  int neighbours(ChosenSession s) {
    final blocks = s.blocks;
    var n = 0;
    for (var b = 1; b < blocks.length; b++) {
      if (blocks[b].slots.length > 1 || blocks[b - 1].slots.length > 1) {
        continue;
      }
      final x = blocks[b - 1].slots.single, y = blocks[b].slots.single;
      if (x.exercise.isIsolation &&
          y.exercise.isIsolation &&
          x.exercise.primaryMuscle == y.exercise.primaryMuscle) {
        n++;
      }
    }
    return n;
  }

  // Multiarticolari, o isolamenti con un carico da multiarticolare
  // (`P-HIP-THRUST-COMPOUND`), dopo un isolamento per [muscle].
  int late(ChosenSession s) {
    var n = 0;
    var seen = false;
    for (final block in s.blocks) {
      if (seen) {
        n += block.slots
            .where(
              (x) =>
                  !x.exercise.isIsolation || x.exercise.loadedIsolation != null,
            )
            .length;
      }
      seen = seen || block.slots.any((x) => isolates(x, muscle));
    }
    return n;
  }

  final mostSets = kb.maxSetsFor(profile.experience);
  final mostExercises = kb.maxExercisesFor(profile.experience);
  ({int sets, int exercises}) sizeOf(ChosenSession s) {
    final slots = [
      for (final b in s.blocks)
        for (final x in b.slots)
          if (!optional(x)) x,
    ];
    return (
      sets: slots.fold(0, (n, x) => n + setsOf(x)),
      exercises: slots.length,
    );
  }

  bool good(List<ChosenSession> raw, Set<int> touched, Set<String> muscles) {
    final next = [...raw];
    if (_repeats(next) > _repeats(week)) return false;
    for (final i in touched) {
      if (next[i].blocks.isEmpty) return false;
      next[i] = spreadIsolations([next[i]], profile, prescription, kb).single;
      final ordered = spreadIsolations([week[i]], profile, prescription, kb);
      if (neighbours(next[i]) > neighbours(ordered.single)) return false;
      if (late(next[i]) > late(week[i])) return false;
      final a = sizeOf(week[i]), b = sizeOf(next[i]);
      if (mostSets != null && b.sets > mostSets && b.sets > a.sets) {
        return false;
      }
      if (mostExercises != null &&
          b.exercises > mostExercises &&
          b.exercises > a.exercises) {
        return false;
      }
      if (chosenSessionMinutes(next[i], profile, prescription, kb) >
          profile.sessionDurationMin) {
        return false;
      }
      final was = sessionVolume(week[i].blocks, prescription, kb);
      final now = sessionVolume(next[i].blocks, prescription, kb);
      for (final m in now.keys) {
        if (kb.volumeExcludedMuscles.contains(m)) continue;
        final cap = kb.sessionMaxFor(m, profile.goal);
        if (cap != null && now[m]! > cap + 1e-9 && now[m]! > (was[m] ?? 0)) {
          return false;
        }
      }
    }
    for (final m in muscles) {
      final a = sessionsFor(week, m), b = sessionsFor(next, m);
      if (b < a && b < 2) return false;
    }
    // Un distretto scelto non perde serie (P-EMPHASIS-NO-LOSS).
    if (profile.emphasis.isNotEmpty) {
      final was = weeklyVolume(week, prescription, kb);
      final now = weeklyVolume(next, prescription, kb);
      for (final id in profile.emphasis) {
        double sum(Map<String, double> v) => [
          for (final m in kb.emphases[id]?.muscles ?? const <String>[])
            v[m] ?? 0,
        ].fold(0, (n, x) => n + x);
        if (sum(now) < sum(was) - 1e-9) return false;
      }
      // Né l'esercizio che dice com'è andata la scelta.
      final said = _emphasisNotes(next);
      if (_emphasisNotes(week).entries
          .any((e) => (said[e.key] ?? 0) < e.value)) {
        return false;
      }
    }
    return !losesGround(week, next, profile, prescription, kb);
  }

  final least = prescription.minSetsPerExercise ?? 1;
  final most = kb.raiseMaxSets ?? 0;
  // Le serie dei compagni di superset restano vicine.
  bool even(_At at, int sets) => all.every(
    (o) =>
        o.i != at.i ||
        o.b != at.b ||
        o.j == at.j ||
        (setsOf(o.slot) - sets).abs() <= 1,
  );

  // [next] con le serie che non stanno in [t] passate, una alla volta, agli
  // isolamenti degli stessi muscoli in [to].
  List<ChosenSession>? eased(List<ChosenSession> next, int t, int to) {
    var w = next;
    while (chosenSessionMinutes(w[t], profile, prescription, kb) >
        profile.sessionDurationMin) {
      List<ChosenSession>? step;
      search:
      for (final (b, block) in w[t].blocks.indexed) {
        for (final (j, x) in block.slots.indexed) {
          if (!x.exercise.isIsolation ||
              optional(x) ||
              x.exercise.primaryMuscle == muscle ||
              setsOf(x) <= least ||
              block.slots.length > 1) {
            continue;
          }
          for (final (c, other) in w[to].blocks.indexed) {
            for (final (k, y) in other.slots.indexed) {
              if (!y.exercise.isIsolation ||
                  y.exercise.primaryMuscle != x.exercise.primaryMuscle ||
                  setsOf(y) >= most ||
                  other.slots.length > 1) {
                continue;
              }
              step = put(
                put(w, (i: t, b: b, j: j, slot: x), x.withSets(setsOf(x) - 1)),
                (i: to, b: c, j: k, slot: y),
                y.withSets(setsOf(y) + 1),
              );
              break search;
            }
          }
        }
      }
      if (step == null) return null;
      w = step;
    }
    return w;
  }

  // Prima con le sue serie, poi con una in meno.
  for (final (r, given) in [
    for (final less in [0, 1])
      for (final a in direct)
        if (stuck(a.i) && (less == 0 || setsOf(a.slot) - less >= least))
          (a, less == 0 ? a.slot : a.slot.withSets(setsOf(a.slot) - less)),
  ]) {
    // Le sue serie alle altre alzate, se ne restano abbastanza.
    final others = [
      for (final a in direct)
        if (a.i != r.i) a,
    ];
    if ({for (final a in others) a.i}.length > 1) {
      var left = setsOf(given);
      var w = week;
      for (var more = true; left > 0 && more;) {
        more = false;
        for (final a in others) {
          final now = w[a.i].blocks[a.b].slots[a.j];
          final sets = setsOf(now) + 1;
          if (left == 0 || sets > most || !even(a, sets)) continue;
          w = put(w, a, now.withSets(sets));
          left--;
          more = true;
        }
      }
      final shared = put(w, r, null);
      if (good(shared, {for (final a in direct) a.i}, {muscle})) return shared;
    }
    for (var t = week.length - 1; t >= 0; t--) {
      if (days.contains(t) || days.any((d) => d != r.i && adjacent(d, t))) {
        continue;
      }
      // Da solo, in fondo alla seduta (prima del finisher).
      final blocks = [...week[t].blocks];
      var at = blocks.length;
      while (at > 0 && blocks[at - 1].slots.any(optional)) {
        at--;
      }
      blocks.insert(at, ChosenBlock('single', null, [given]));
      final moved = [...put(week, r, null)]
        ..[t] = ChosenSession(week[t].session, blocks);
      if (good(moved, {t, r.i}, {muscle})) return moved;
      // Con il posto di qualche serie passata alla seduta che si alleggerisce.
      final lighter = eased(moved, t, r.i);
      if (lighter != null && good(lighter, {t, r.i}, {muscle})) return lighter;
      List<ChosenSession> joined(List<ChosenBlock> blocks) {
        final w = put(week, r, null);
        return [...w]..[t] = ChosenSession(week[t].session, blocks);
      }

      final paired = pairIntoSuperset(
        week[t].blocks,
        given,
        setsOf(given),
        null,
        profile,
        prescription,
        kb,
        (blocks) => good(joined(blocks), {t, r.i}, {muscle}),
      );
      if (paired != null) return joined(paired.blocks);
      // Al posto di un isolamento che va dove stava lei.
      for (final x in all.reversed) {
        if (x.i != t || !x.slot.exercise.isIsolation || optional(x.slot)) {
          continue;
        }
        final m = x.slot.exercise.primaryMuscle;
        final worked = {m, ...x.slot.exercise.secondaryMuscles};
        if (all.any(
          (o) =>
              worked.contains(o.slot.exercise.primaryMuscle) &&
              adjacent(o.i, r.i) &&
              !(o.i == x.i && o.b == x.b && o.j == x.j),
        )) {
          continue;
        }
        if (!settles(given, x)) continue;
        // Le sue serie vanno all'isolamento per lo stesso muscolo che c'è già.
        final twin = [
          for (final o in all)
            if (o.i == r.i && isolates(o.slot, m)) o,
        ];
        if (twin.isNotEmpty) {
          for (final o in twin) {
            final whole = setsOf(o.slot) + setsOf(x.slot);
            final sets = whole > most ? most : whole;
            if (sets < setsOf(o.slot) || !even(o, sets)) continue;
            final merged = put(
              put(put(week, o, o.slot.withSets(sets)), x, given),
              r,
              null,
            );
            if (good(merged, {t, r.i}, {muscle, m})) return merged;
          }
          continue;
        }
        if (!settles(x.slot, r)) continue;
        final swapped = put(put(week, r, x.slot), x, given);
        if (good(swapped, {t, r.i}, {muscle, m})) return swapped;
      }
    }
  }
  return null;
}

/// Quante volte un esercizio torna nella settimana.
int _repeats(List<ChosenSession> week) {
  final ids = [
    for (final s in week)
      for (final b in s.blocks)
        for (final x in b.slots) x.exercise.id,
  ];
  return ids.length - ids.toSet().length;
}

/// Gli esercizi che citano una regola dell'enfasi, per regola e muscolo.
Map<(String, String), int> _emphasisNotes(List<ChosenSession> week) {
  final notes = <(String, String), int>{};
  for (final s in week) {
    for (final b in s.blocks) {
      for (final x in b.slots) {
        for (final rule in [
          if (x.fromEmphasis) emphasisRuleId,
          for (final r in x.rules)
            if (r == emphasisSetsRuleId ||
                r == emphasisNoRoomRuleId ||
                r == emphasisAtCapRuleId)
              r,
        ]) {
          notes.update(
            (rule, x.exercise.primaryMuscle),
            (n) => n + 1,
            ifAbsent: () => 1,
          );
        }
      }
    }
  }
  return notes;
}
