import 'package:barbl_engine/barbl_engine.dart';
import 'package:test/test.dart';

import '../judge/judge_matrix.dart';

/// `P-VOL-FLOOR` e `P-REST-SHORT` sulla KB vera: quando il tempo è poco nessun
/// muscolo della fascia resta trascurato, e i recuperi si accorciano solo dove
/// serve.
void main() {
  final run = JudgeRun.load('../kb');
  final kb = run.kb;
  final combos = [
    for (final c in allCombos())
      if (c.goal == 'muscle_gain' && (c.seed == null || c.seed == 1)) c,
  ];
  final plans = <String, Map<String, Object?>>{
    for (final c in combos)
      c.key: (generatePlan(run.profile(c), kb) as Generated).plan,
  };
  final muscles = {
    for (final e in kb.exercises.values)
      if (!kb.volumeExcludedMuscles.contains(e.primaryMuscle)) e.primaryMuscle,
  };
  final floor = kb.weeklyVolumeFloor!;

  List<(Map<String, Object?>, Map<String, Object?>)> exercisesOf(
    Map<String, Object?> plan,
  ) => [
    for (final s in plan['sessions']! as List)
      for (final b in (s as Map)['blocks'] as List)
        for (final e in (b as Map)['exercises'] as List)
          (b.cast<String, Object?>(), (e as Map).cast<String, Object?>()),
  ];

  bool isShort(Map<String, Object?> e) =>
      (e['rules']! as List).contains('REST-SHORT');

  // Il minimo della fascia dipende dal livello (P-VOL-NOVICE).
  double minOf(String m, Combo c) =>
      kb.weeklyVolumeMinFor(m, 'muscle_gain', c.experience)!;

  bool belowBand(Combo c, Map<String, Object?> plan) {
    final sets = weekSets(plan, kb);
    return muscles.any((m) => (sets[m] ?? 0) + 1e-9 < minOf(m, c));
  }

  test('da tre giorni in su nessun muscolo resta sotto il minimo di fondo', () {
    final low = <String>[];
    for (final c in combos.where((c) => c.days >= 3)) {
      final sets = weekSets(plans[c.key]!, kb);
      for (final m in muscles) {
        // Tre giorni da 45 minuti in casa, chi comincia: la quarta serie di
        // polpacci costerebbe un rematore o una spinta (C-TIME-VOLUME).
        final least = c.days == 3 && c.duration == 45 && m == 'calves'
            ? floor - 1
            : floor;
        if ((sets[m] ?? 0) + 1e-9 < least) low.add('${c.key}: $m ${sets[m]}');
      }
    }
    expect(low, isEmpty, reason: low.join('\n'));
  });

  test('da quattro giorni e 60 minuti quasi tutti i piani sono completi', () {
    final wide = combos.where((c) => c.days >= 4 && c.duration >= 60).toList();
    final short = [
      for (final c in wide)
        if (belowBand(c, plans[c.key]!)) c.key,
    ];
    expect(short.length, lessThan(wide.length ~/ 10), reason: '$short');
  });

  test('i recuperi si accorciano solo su isolamenti e superset con uno', () {
    var seen = 0;
    for (final c in combos) {
      for (final (b, e) in exercisesOf(plans[c.key]!)) {
        if (!isShort(e)) continue;
        seen++;
        if (b['type'] == 'superset') {
          expect(b['restSeconds'], 90, reason: c.key);
          expect(
            (b['exercises']! as List).any(
              (x) => kb.exercises[(x as Map)['exerciseId']]!.isIsolation,
            ),
            isTrue,
            reason: '${c.key} ${e['exerciseId']}',
          );
        } else {
          expect(e['restSeconds'], 60, reason: c.key);
          expect(
            kb.exercises[e['exerciseId']]!.heavyCompound,
            isFalse,
            reason: '${c.key} ${e['exerciseId']}',
          );
        }
      }
    }
    expect(seen, greaterThan(0));
  });

  test('con tempo a sufficienza i recuperi sono quelli di sempre', () {
    for (final c in combos.where((c) => c.days >= 4 && c.duration == 90)) {
      expect(
        exercisesOf(plans[c.key]!).where((x) => isShort(x.$2)),
        isEmpty,
        reason: c.key,
      );
    }
  });

  test('la forza non accorcia i recuperi', () {
    for (final c in allCombos()) {
      if (c.goal != 'strength' || c.seed != null) continue;
      final plan = (generatePlan(run.profile(c), kb) as Generated).plan;
      expect(
        exercisesOf(plan).where((x) => isShort(x.$2)),
        isEmpty,
        reason: c.key,
      );
    }
  });

  test('planShortfalls dice i muscoli a cui manca almeno una serie', () {
    for (final c in combos) {
      final plan = plans[c.key]!;
      final sets = weekSets(plan, kb);
      final found = planShortfalls(plan, kb);
      expect(
        {for (final f in found) f.muscle: f.sets},
        {
          for (final m in muscles)
            if (minOf(m, c) - (sets[m] ?? 0) >= 1) m: sets[m] ?? 0,
        },
        reason: c.key,
      );
      final shares = [for (final f in found) f.sets / f.minimum];
      expect(shares, [...shares]..sort(), reason: c.key);
    }
    final strength = allCombos().firstWhere((c) => c.goal == 'strength');
    final plan = (generatePlan(run.profile(strength), kb) as Generated).plan;
    expect(planShortfalls(plan, kb), isEmpty);
  });
}
