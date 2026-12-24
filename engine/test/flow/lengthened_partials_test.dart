/// Parziali in allungamento (KB 0.61.0, piano 3.9) con la KB vera: gli
/// avanzati li ricevono sugli isolamenti con `lengthenedPartials`, con la
/// motivazione `ADV-PARTIALS` e `intensityTechniques.partialReps`; nessun
/// esercizio senza il flag li riceve, e intermedi e forma generale non li
/// hanno.
library;

import 'dart:io';

import 'package:barbl_engine/barbl_engine.dart';
import 'package:barbl_engine/src/bundle/bundle_builder.dart';
import 'package:barbl_engine/src/bundle/eval_runner.dart';
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

late KnowledgeBase _kb;
late List<String> _fullEquipment;
final File _planSchema = File('../kb/contract/plan.schema.json');

Map<String, Object?> _profile({
  String goal = 'muscle_gain',
  String experience = 'over_2_years',
  int days = 4,
  int duration = 60,
}) => {
  'schemaVersion': goal == 'general_fitness' ? '1.10' : '1.0',
  'goal': goal,
  'gym': {
    'type': 'full',
    'equipment': _fullEquipment,
    'barKg': 20,
    'platesKg': [25, 20, 15, 10, 5, 2.5, 1.25],
  },
  'daysPerWeek': days,
  'sessionDurationMin': duration,
  'experience': experience,
  'knownLoads': <Object?>[],
};

Map<String, Object?> _plan(Map<String, Object?> profile) {
  final r = generatePlan(profile, _kb);
  expect(r, isA<Generated>(), reason: r is NotCovered ? r.detail : '$r');
  return (r as Generated).plan;
}

List<Map<String, Object?>> _exercises(Map<String, Object?> plan) => [
  for (final s in plan['sessions']! as List)
    for (final b in (s as Map)['blocks'] as List)
      for (final e in (b as Map)['exercises'] as List)
        (e as Map).cast<String, Object?>(),
];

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
    'avanzati, ogni frequenza: parziali solo sugli esercizi che li reggono',
    () {
      for (final days in [3, 4, 5, 6]) {
        for (final duration in [45, 60, 75, 90]) {
          final plan = _plan(_profile(days: days, duration: duration));
          final reason = '$days giorni $duration min';
          expect(plan['schemaVersion'], '3.11', reason: reason);
          expect(planSchemaErrors(plan, _planSchema), isEmpty, reason: reason);
          final partials = _exercises(plan)
              .where((e) => e['lastSet'] == 'lengthened_partials')
              .toList();
          if (duration >= 60) expect(partials, isNotEmpty, reason: reason);
          for (final e in partials) {
            final ex = _kb.exercises[e['exerciseId']]!;
            expect(ex.lengthenedPartials, isTrue, reason: '$reason ${ex.id}');
            expect(e['rules'], contains('ADV-PARTIALS'));
          }
          final params = plan['parameters']! as Map<String, Object?>;
          final techniques = params['intensityTechniques']! as Map;
          expect(techniques['partialReps'], {'min': 4, 'max': 6});
          final ids = [
            for (final r in plan['rationales']! as List) (r as Map)['ruleId'],
          ];
          expect(
            ids.contains('ADV-PARTIALS'),
            partials.isNotEmpty,
            reason: reason,
          );
        }
      }
    },
  );

  test('intermedi e forma generale: niente parziali', () {
    for (final p in [
      _profile(experience: '6_months_2_years'),
      _profile(goal: 'general_fitness'),
    ]) {
      final plan = _plan(p);
      expect(
        _exercises(plan).where((e) => e['lastSet'] == 'lengthened_partials'),
        isEmpty,
      );
      final ids = [
        for (final r in plan['rationales']! as List) (r as Map)['ruleId'],
      ];
      expect(ids, isNot(contains('ADV-PARTIALS')));
    }
  });
}
