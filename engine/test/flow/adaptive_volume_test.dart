/// Volume che si adatta e scarico anticipato (KB 0.60.0, piano 3.8) con la KB
/// vera: i gruppi `volumeAdapt` ed `earlyDeload` e le motivazioni `VOL-ADAPT`
/// ed `EARLY-DELOAD` ci sono per chi si allena da almeno sei mesi, con ogni
/// obiettivo; il principiante resta con il piano di prima.
library;

import 'dart:io';

import 'package:barbl_engine/barbl_engine.dart';
import 'package:barbl_engine/src/bundle/bundle_builder.dart';
import 'package:barbl_engine/src/bundle/eval_runner.dart';
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

const List<String> _goals = [
  'muscle_gain',
  'strength',
  'both',
  'general_fitness',
  'fat_loss',
];

late KnowledgeBase _kb;
late List<String> _fullEquipment;
final File _planSchema = File('../kb/contract/plan.schema.json');

Map<String, Object?> _profile({
  required String goal,
  required String experience,
  int days = 4,
}) => {
  'schemaVersion': const {'general_fitness', 'fat_loss'}.contains(goal)
      ? '1.10'
      : '1.0',
  'goal': goal,
  'gym': {
    'type': 'full',
    'equipment': _fullEquipment,
    'barKg': 20,
    'platesKg': [25, 20, 15, 10, 5, 2.5, 1.25],
  },
  'daysPerWeek': days,
  'sessionDurationMin': 60,
  'experience': experience,
  'knownLoads': <Object?>[],
};

Map<String, Object?> _plan(Map<String, Object?> profile) {
  final r = generatePlan(profile, _kb);
  expect(r, isA<Generated>(), reason: r is NotCovered ? r.detail : '$r');
  return (r as Generated).plan;
}

Map<String, Map<String, Object?>> _rationales(Map<String, Object?> plan) => {
  for (final r in plan['rationales']! as List)
    (r as Map)['ruleId'] as String: r.cast<String, Object?>(),
};

void main() {
  setUpAll(() {
    final built = buildBundle(Directory('../kb'));
    expect(built.errors, isEmpty);
    _kb = KnowledgeBase.fromJson(built.json);
    final vocab = loadYaml(
      File('../kb/vocab/equipment.yaml').readAsStringSync(),
    ) as YamlMap;
    _fullEquipment = [
      for (final x in (vocab['gymTypes'] as YamlMap)['full'] as YamlList)
        x as String,
    ];
  });

  test(
    'dai sei mesi: piano 3.8 con volumeAdapt, earlyDeload e motivazioni',
    () {
      for (final goal in _goals) {
        for (final x in ['6_months_2_years', 'over_2_years']) {
          final plan = _plan(_profile(goal: goal, experience: x));
          // Gli avanzati hanno le tecniche dell'ultima serie: contratto 3.9.
          final version = x == 'over_2_years' && goal != 'general_fitness'
              ? '3.9'
              : '3.8';
          expect(plan['schemaVersion'], version, reason: '$goal $x');
          expect(planSchemaErrors(plan, _planSchema), isEmpty);
          final params = plan['parameters']! as Map<String, Object?>;
          expect(params['volumeAdapt'], {
            'fromWeek': 2,
            'step': 1,
            'maxUp': 3,
            'maxDown': 2,
            'minSetsPerExercise': 2,
            'provisional': true,
            'ruleId': 'VOL-ADAPT',
          });
          expect(params['earlyDeload'], {
            'fromWeek': 2,
            'missedExercises': 3,
            'provisional': true,
            'ruleId': 'EARLY-DELOAD',
          });
          final rationales = _rationales(plan);
          expect(rationales['VOL-ADAPT']?['level'], 'session');
          expect(rationales['EARLY-DELOAD']?['level'], 'mesocycle');
        }
      }
    },
  );

  test(
    'principiante: nessun gruppo nuovo, nessuna motivazione, niente 3.8',
    () {
      for (final goal in _goals) {
        final plan = _plan(_profile(goal: goal, experience: 'under_6_months'));
        expect(plan['schemaVersion'], isNot('3.8'), reason: goal);
        final params = plan['parameters']! as Map<String, Object?>;
        expect(params.containsKey('volumeAdapt'), isFalse);
        expect(params.containsKey('earlyDeload'), isFalse);
        final rationales = _rationales(plan);
        expect(rationales.containsKey('VOL-ADAPT'), isFalse);
        expect(rationales.containsKey('EARLY-DELOAD'), isFalse);
      }
    },
  );
}
