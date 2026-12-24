import 'dart:io';

import 'package:barbl_engine/barbl_engine.dart';
import 'package:test/test.dart';

import '../judge/judge_matrix.dart';

/// Uso del tempo della KB 0.66.0: serie a un lato alla volta
/// (`P-TIME-ESTIMATE`, `P-TIME-BOTH-SIDES`) e forza con tempo libero
/// (`P-STRENGTH-TIME`).
void main() {
  late JudgeRun run;
  setUpAll(() => run = JudgeRun.load(Directory('../kb').path));

  List<Map<Object?, Object?>> exercises(Combo c) => [
    for (final s
        in (generatePlan(run.profile(c), run.kb) as Generated).plan['sessions']!
            as List)
      for (final b in (s as Map)['blocks'] as List)
        for (final e in (b as Map)['exercises'] as List) e as Map,
  ];

  test('un lato alla volta: le ripetizioni contano due volte', () {
    const model = KbTimeModel(
      setSeconds: 15,
      repSeconds: 3,
      warmupSeconds: 180,
      changeoverSeconds: 30,
    );
    expect(model.executionSeconds(8, 12), 45);
    expect(model.executionSeconds(8, 12, perSide: true), 75);
  });

  test('i soli multiarticolari pesanti della parte bassa arrivano a 4', () {
    final all = exercises(
      const Combo(5, 90, 'strength', 'full', '6_months_2_years', null),
    );
    int sets(String id) =>
        all.firstWhere((e) => e['exerciseId'] == id)['sets'] as int;
    expect(sets('dumbbell_romanian_deadlift'), 4);
    expect(sets('incline_dumbbell_press'), 3);
  });

  test('con sedute brevi quasi tutti gli isolamenti sono a due lati', () {
    var perSide = 0;
    var total = 0;
    for (final seed in [null, 1, 2, 3, 4]) {
      for (final e in exercises(
        Combo(4, 45, 'muscle_gain', 'full', '6_months_2_years', seed),
      )) {
        final ex = run.kb.exercises[e['exerciseId']]!;
        if (!ex.isIsolation || e['optional'] == true) continue;
        total++;
        if (ex.perSide) perSide++;
      }
    }
    expect(perSide, lessThan(total / 10), reason: '$perSide di $total');
  });
}
