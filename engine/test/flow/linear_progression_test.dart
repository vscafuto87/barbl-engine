/// Progressione lineare dei principianti (KB 0.57.0, `P-LINEAR-NOVICE`): con
/// la KB vera solo i multiarticolari con carico esterno di chi ha meno di sei
/// mesi hanno `progression: linear` e citano `LINEAR-LOAD`.
library;

import 'dart:convert';
import 'dart:io';

import 'package:barbl_engine/barbl_engine.dart';
import 'package:barbl_engine/src/bundle/bundle_builder.dart';
import 'package:barbl_engine/src/bundle/eval_runner.dart';
import 'package:test/test.dart';

late KnowledgeBase kb;
final planSchema = File('../kb/contract/plan.schema.json');

Map<String, Object?> _golden(String name) =>
    jsonDecode(File('../kb/golden/$name').readAsStringSync())
        as Map<String, Object?>;

Map<String, Object?> _plan(Map<String, Object?> profile) {
  final result = generatePlan(profile, kb);
  expect(result, isA<Generated>());
  final plan = (result as Generated).plan;
  expect(planSchemaErrors(plan, planSchema), isEmpty);
  return plan;
}

List<Map<String, Object?>> _exercises(Map<String, Object?> plan) => [
  for (final s in plan['sessions']! as List<Object?>)
    for (final b in (s! as Map)['blocks']! as List<Object?>)
      for (final e in (b! as Map)['exercises']! as List<Object?>)
        e! as Map<String, Object?>,
];

List<String> _ruleIds(Map<String, Object?> plan) => [
  for (final r in plan['rationales']! as List<Object?>)
    (r! as Map)['ruleId']! as String,
];

void main() {
  setUpAll(() {
    final built = buildBundle(Directory('../kb'));
    expect(built.errors, isEmpty);
    kb = KnowledgeBase.fromJson(built.json);
  });

  test('principiante: lineari tutti e soli i multiarticolari con carico', () {
    for (final gym in ['full', 'dumbbells']) {
      final profile = _golden('profile-4d-beginner.json');
      if (gym == 'dumbbells') {
        profile['gym'] = {
          'type': 'dumbbells',
          'equipment': ['dumbbells', 'bench'],
        };
      }
      final plan = _plan(profile);
      expect(plan['schemaVersion'], '3.6');
      final params = plan['parameters']! as Map<String, Object?>;
      expect(params['linearProgression'], {
        'ruleId': 'LINEAR-LOAD',
        'provisional': true,
      });
      var linear = 0;
      for (final e in _exercises(plan)) {
        final kbEx = kb.exercises[e['exerciseId']]!;
        final expected = kbEx.isCompound && kbEx.equipment != 'bodyweight';
        expect(
          e['progression'],
          expected ? 'linear' : isNull,
          reason: '$gym ${e['exerciseId']}',
        );
        expect((e['rules']! as List).contains('LINEAR-LOAD'), expected);
        if (expected) linear++;
      }
      expect(linear, greaterThan(0), reason: gym);
      expect(_ruleIds(plan), contains('LINEAR-LOAD'));
    }
  });

  for (final name in [
    'profile-example.json',
    'profile-4d-60min-advanced.json',
  ]) {
    test('$name: nessun esercizio lineare né motivazione', () {
      final plan = _plan(_golden(name));
      expect(plan['schemaVersion'], name.contains('advanced') ? '3.9' : '3.8');
      expect(
        _exercises(plan).where((e) => e.containsKey('progression')),
        isEmpty,
      );
      expect(_ruleIds(plan), isNot(contains('LINEAR-LOAD')));
    });
  }
}
