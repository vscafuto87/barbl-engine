import 'dart:math';

import '../contract/profile.dart';
import '../kb/knowledge_base.dart';
import '../kb/models.dart';
import 'choose_exercises.dart';
import 'session_time.dart';
import 'superset_fill.dart' show lastSetFitsSuperset, pairSingles;
import 'week_guard.dart';
import 'weekly_volume.dart';

/// Con molte sedute e molti rematori la tirata dall'alto torna almeno in due
/// sedute: un rematore le lascia il posto (`verticalPull` di
/// `parameters/belowBand`, `P-VERTICAL-PULL-TWICE`).
///
/// Vale con almeno `minWeekSessions` sedute, `minSets` serie di rematore e una
/// tirata dall'alto in meno di `minSessions` sedute. Cede il posto un rematore
/// di una seduta senza tirate dall'alto, dall'ultima alla prima: mai quello
/// principale, mai l'unica seduta con i rematori. Serie, ripetizioni e posto
/// restano gli stessi. In un superset la tirata si fa accanto al compagno; se
/// non si può, il compagno cambia con un suo equivalente o il superset si
/// scioglie. Se nessun rematore può cedere il posto lo cede un isolamento per
/// un muscolo di `orIsolationOf` che la settimana allena anche altrove.
///
/// I rematori perdono una serie finché il muscolo della tirata supera il tetto
/// e il deltoide posteriore riprende le sue, se ci stanno. Lo scambio vale solo
/// se la seduta resta nella durata e la settimana non perde altro
/// ([losesGround], comprese le serie pesanti della forza).
List<ChosenSession> addVerticalPull(
  List<ChosenSession> sessions,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb,
) {
  final rule = kb.verticalPull;
  if (rule == null || sessions.length < rule.minWeekSessions) return sessions;
  bool pulls(ChosenSession s) => s.blocks.any(
    (b) => b.slots.any((x) => rule.counts.contains(x.exercise.pattern)),
  );
  if (sessions.where(pulls).length >= rule.minSessions) return sessions;
  final rows = <({int i, int b, int j, ChosenSlot slot, int sets})>[
    for (final (i, s) in sessions.indexed)
      for (final (b, block) in s.blocks.indexed)
        for (final (j, slot) in block.slots.indexed)
          if (slot.exercise.pattern == rule.from)
            (
              i: i,
              b: b,
              j: j,
              slot: slot,
              sets: slot.sets ?? prescription.roles[slot.slot.role]!.sets,
            ),
  ];
  if (rows.fold(0, (n, r) => n + r.sets) < rule.minSets) return sessions;
  final keep = profile.previousCycle?.keep ?? const <String>[];
  final used = {
    for (final s in sessions)
      for (final b in s.blocks)
        for (final x in b.slots) x.exercise.id,
  };
  // Esercizi che la settimana fa in più di una seduta.
  final twice = {
    for (final id in used)
      if (sessions.where((s) => _does(s, id)).length > 1) id,
  };
  bool known(KbExercise e) => used.contains(e.id);
  bool fresh(KbExercise e) => !known(e);
  final repeats = kb.repeatInWeek.contains(profile.experience);
  final cap = kb.weeklyVolumeCapFor(profile.experience, profile.goal);
  final was = weeklyVolume(sessions, prescription, kb);
  // Nessun muscolo resta senza il suo lavoro né va oltre il tetto per lo scambio.
  bool balanced(List<ChosenSession> week) {
    final now = weeklyVolume(week, prescription, kb);
    return {...was.keys, ...now.keys}.every((m) {
      final a = was[m] ?? 0, b = now[m] ?? 0;
      if (b < a) {
        // Con la forza conta il minimo di fondo (`P-VOL-FLOOR`).
        final floor = profile.goal == _goalStrength
            ? kb.weeklyVolumeFloor
            : null;
        return b >=
            (floor == null || kb.volumeExcludedMuscles.contains(m)
                ? kb.weeklyTargetFor(m, profile.goal)
                : floor);
      }
      return b == a ||
          cap == null ||
          b <= cap ||
          kb.volumeExcludedMuscles.contains(m);
    });
  }

  bool stays(ChosenSlot x) =>
      x.slot.role == _roleMain ||
      x.fromEmphasis ||
      keep.contains(x.exercise.id) ||
      x.rules.any((r) => r != supersetFillRuleId);
  // Prima le tirate che la settimana non usa ancora (P-WEEK-VARIATION); chi
  // comincia ripete quella che fa già, e ne impara una nuova solo al posto di un
  // esercizio che la settimana non fa altrove (P-BEGINNER-REPEAT).
  final (first, then) = repeats ? (known, fresh) : (fresh, known);
  Iterable<KbExercise> among(KbSlot slot, String leaves) {
    final can = withoutAvoided(availableCandidates(slot, profile, kb), profile);
    return [
      ...can.where(first),
      if (!repeats || !twice.contains(leaves)) ...can.where(then),
    ];
  }

  KbSlot pulldown(KbSlot from, String role) => from
      .withCandidates(rule.candidates)
      .withRole(role, rule.pattern)
      .withLastSet(from.lastSet);
  List<ChosenSession>? accepted(int i, List<ChosenBlock> blocks) {
    final week = _backToTarget(
      _withinCap(
        [...sessions]..[i] = ChosenSession(sessions[i].session, blocks),
        rule,
        was,
        cap,
        prescription,
        kb,
      ),
      profile,
      prescription,
      kb,
    );
    return chosenSessionMinutes(week[i], profile, prescription, kb) <=
                profile.sessionDurationMin &&
            balanced(week) &&
            !losesGround(
              sessions,
              week,
              profile,
              prescription,
              kb,
              missedHeavyShare: true,
            )
        ? week
        : null;
  }

  for (final r in rows.reversed) {
    if (pulls(sessions[r.i]) ||
        rows.every((o) => o.i == r.i) ||
        stays(r.slot)) {
      continue;
    }
    final blocks = sessions[r.i].blocks;
    final block = blocks[r.b];
    final slot = pulldown(r.slot.slot, r.slot.slot.role);
    for (final e in among(slot, r.slot.exercise.id)) {
      final swapped = r.slot.withExercise(e, among: slot);
      for (final slots in _together(
        block,
        r.j,
        swapped,
        used,
        twice,
        profile,
        kb,
      )) {
        final week = accepted(
          r.i,
          [...blocks]..[r.b] = ChosenBlock(block.type, block.label, slots),
        );
        if (week != null) return week;
      }
      // Il superset si scioglie: la tirata o il compagno si uniscono a un
      // isolamento della seduta, se serve per la durata.
      if (block.slots.length < 2) continue;
      var apart = <ChosenBlock>[
        for (final (b, o) in blocks.indexed)
          if (b != r.b)
            o
          else
            for (final (j, x) in o.slots.indexed)
              ChosenBlock(_singleBlock, null, [j == r.j ? swapped : x]),
      ];
      for (;;) {
        final week = accepted(r.i, apart);
        if (week != null) return week;
        final closer = pairSingles(apart, profile, prescription, kb);
        if (closer == null) break;
        apart = closer;
      }
    }
  }
  // Nessun rematore può: lo lascia un isolamento per un muscolo che la tirata
  // allena comunque, se la settimana ne ha un altro.
  int direct(String m) => [
    for (final s in sessions)
      for (final b in s.blocks)
        for (final x in b.slots)
          if (x.exercise.isIsolation && x.exercise.primaryMuscle == m) x,
  ].length;
  for (final (i, s) in sessions.indexed.toList().reversed) {
    if (pulls(s)) continue;
    for (final (b, block) in s.blocks.indexed) {
      for (final (j, x) in block.slots.indexed) {
        final m = x.exercise.primaryMuscle;
        if (!x.exercise.isIsolation ||
            !rule.orIsolationOf.contains(m) ||
            direct(m) < 2 ||
            stays(x)) {
          continue;
        }
        final slot = pulldown(x.slot, _roleSecondary).withLastSet(null);
        for (final e in among(slot, x.exercise.id)) {
          final swapped = x.withExercise(e, among: slot);
          // Da sola la tirata va prima degli isolamenti (P-EXERCISE-ORDER).
          final rest = [...s.blocks]..removeAt(b);
          var at = rest.indexWhere(
            (o) => o.slots.every((y) => y.exercise.isIsolation),
          );
          if (at < 0) at = rest.length;
          final options = [
            if (block.slots.length == 1)
              [...rest]
                ..insert(at, ChosenBlock(block.type, block.label, [swapped]))
            else
              for (final slots in _together(
                block,
                j,
                swapped,
                used,
                twice,
                profile,
                kb,
              ))
                [...s.blocks]
                  ..[b] = ChosenBlock(block.type, block.label, slots),
          ];
          for (final blocks in options) {
            final week = accepted(i, blocks);
            if (week != null) return week;
          }
        }
      }
    }
  }
  return sessions;
}

/// [week] con una serie in meno ai rematori, finché il muscolo della tirata non
/// supera il tetto [cap] o le serie che aveva già ([was]).
List<ChosenSession> _withinCap(
  List<ChosenSession> week,
  KbVerticalPull rule,
  Map<String, double> was,
  double? cap,
  KbPrescription prescription,
  KnowledgeBase kb,
) {
  final least = prescription.minSetsPerExercise;
  if (cap == null || least == null) return week;
  var w = week;
  for (;;) {
    final now = weeklyVolume(w, prescription, kb);
    ({int i, int b, int j, ChosenSlot x, int sets})? row;
    for (final (i, s) in w.indexed) {
      for (final (b, block) in s.blocks.indexed) {
        for (final (j, x) in block.slots.indexed) {
          final sets = x.sets ?? prescription.roles[x.slot.role]!.sets;
          final m = x.exercise.primaryMuscle;
          if (x.exercise.pattern != rule.from ||
              (now[m] ?? 0) <= max(cap, was[m] ?? 0) ||
              sets <= (row?.sets ?? least)) {
            continue;
          }
          row = (i: i, b: b, j: j, x: x, sets: sets);
        }
      }
    }
    if (row == null) return w;
    final s = w[row.i], block = s.blocks[row.b];
    w = [...w]
      ..[row.i] = ChosenSession(
        s.session,
        [...s.blocks]
          ..[row.b] = ChosenBlock(
            block.type,
            block.label,
            [...block.slots]..[row.j] = row.x.withSets(row.sets - 1),
          ),
      );
  }
}

/// [week] con le serie che lo scambio toglie a un muscolo sotto il suo minimo
/// di `fillLast` (il deltoide posteriore) ridate a un suo isolamento, finché
/// ci stanno.
List<ChosenSession> _backToTarget(
  List<ChosenSession> week,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb,
) {
  final most = kb.raiseMaxSets;
  if (most == null) return week;
  var w = week;
  for (var more = true; more;) {
    more = false;
    final has = weeklyVolume(w, prescription, kb);
    for (final (i, s) in w.indexed) {
      for (final (b, block) in s.blocks.indexed) {
        final x = block.slots.first;
        final m = x.exercise.primaryMuscle;
        final sets = x.sets ?? prescription.roles[x.slot.role]!.sets;
        if (more ||
            block.slots.length > 1 ||
            !x.exercise.isIsolation ||
            !kb.volumeExcludedMuscles.contains(m) ||
            (has[m] ?? 0) >= kb.weeklyTargetFor(m, profile.goal) ||
            sets >= most) {
          continue;
        }
        final next = ChosenSession(
          s.session,
          [
            ...s.blocks,
          ]..[b] = ChosenBlock(block.type, block.label, [x.withSets(sets + 1)]),
        );
        if (chosenSessionMinutes(next, profile, prescription, kb) >
            profile.sessionDurationMin) {
          continue;
        }
        w = [...w]..[i] = next;
        more = true;
      }
    }
  }
  return w;
}

bool _does(ChosenSession s, String id) =>
    s.blocks.any((b) => b.slots.any((x) => x.exercise.id == id));

/// Il blocco con [swapped] al posto [j], prima con il compagno di adesso e poi
/// con un suo equivalente che si fa lì accanto.
Iterable<List<ChosenSlot>> _together(
  ChosenBlock block,
  int j,
  ChosenSlot swapped,
  Set<String> used,
  Set<String> twice,
  Profile profile,
  KnowledgeBase kb,
) sync* {
  final slots = [...block.slots]..[j] = swapped;
  if (slots.length == 1) {
    yield slots;
    return;
  }
  if (!lastSetFitsSuperset(swapped, profile)) return;
  bool fits(KbExercise mate) =>
      kb.nearby(mate, swapped.exercise, equipment: profile.equipment) &&
      !{mate.primaryMuscle, ...mate.secondaryMuscles}.any(
        {
          swapped.exercise.primaryMuscle,
          ...swapped.exercise.secondaryMuscles,
        }.contains,
      ) &&
      kb.practicalPair(
        mate,
        swapped.exercise,
        beginner: profile.experience == experienceBeginner,
      );
  final others = [
    for (final (o, _) in slots.indexed)
      if (o != j && !fits(slots[o].exercise)) o,
  ];
  if (others.isEmpty) {
    yield slots;
    return;
  }
  if (others.length > 1) return;
  final o = others.single;
  final mate = slots[o];
  if ((profile.previousCycle?.keep ?? const []).contains(mate.exercise.id) ||
      mate.slot.askLoad && !twice.contains(mate.exercise.id) ||
      mate.rules.any((r) => r != supersetFillRuleId)) {
    return;
  }
  for (final e in withoutAvoided(
    availableCandidates(mate.slot, profile, kb),
    profile,
  )) {
    if (used.contains(e.id) ||
        e.pattern != mate.exercise.pattern ||
        e.primaryMuscle != mate.exercise.primaryMuscle ||
        !fits(e)) {
      continue;
    }
    final other = mate.withExercise(e);
    if (lastSetFitsSuperset(other, profile)) yield [...slots]..[o] = other;
  }
}

// Ruolo dell'esercizio principale (formato della KB).
const String _roleMain = 'main';

// Ruolo di un multiarticolare che non apre la seduta (formato della KB).
const String _roleSecondary = 'secondary';

// Tipo di un blocco con un esercizio solo (formato della KB).
const String _singleBlock = 'single';

// Obiettivo forza del profilo (formato del contratto).
const String _goalStrength = 'strength';
