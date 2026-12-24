/// Contratto 3.10 con la KB vera: regole sul carico e sul rientro, peso della
/// barra dell'esercizio e serie in più che stanno nella durata scelta.
library;

import 'dart:io';

import 'package:barbl_engine/barbl_engine.dart';
import 'package:barbl_engine/src/bundle/bundle_builder.dart';
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

late KnowledgeBase _kb;
late List<String> _fullEquipment;

Map<String, Object?> _plan(
  int days,
  int duration,
  String experience, {
  int seed = 0,
}) {
  final result = generatePlan({
    'schemaVersion': days == 2 ? '1.9' : '1.3',
    'goal': 'muscle_gain',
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
    'variantSeed': seed,
  }, _kb);
  return (result as Generated).plan;
}

List<Map<String, Object?>> _sessions(Map<String, Object?> plan) =>
    (plan['sessions']! as List).cast();

Iterable<Map<String, Object?>> _exercises(Map<String, Object?> session) => [
  for (final b in (session['blocks']! as List).cast<Map<String, Object?>>())
    ...(b['exercises']! as List).cast<Map<String, Object?>>(),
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

  test('ogni piano ha i gruppi del carico e del rientro', () {
    for (final x in ['under_6_months', '6_months_2_years', 'over_2_years']) {
      final plan = _plan(3, 60, x);
      final p = plan['parameters']! as Map<String, Object?>;
      final guard = p['loadGuard']! as Map<String, Object?>;
      final layoff = p['layoff']! as Map<String, Object?>;
      expect((p['progression']! as Map)['rirScaleTop'], 5);
      final cited = {
        for (final r in (plan['rationales']! as List).cast<Map>()) r['ruleId'],
      };
      expect(
        cited,
        containsAll([
          guard['stepRuleId'],
          guard['resetRuleId'],
          guard['correctionRuleId'],
          guard['raiseRuleId'],
          layoff['ruleId'],
        ]),
      );
    }
  });

  test('barKg è quello della KB, anche nelle alternative', () {
    var found = 0;
    for (var seed = 0; seed < 6; seed++) {
      for (final s in _sessions(_plan(5, 90, '6_months_2_years', seed: seed))) {
        for (final e in _exercises(s)) {
          for (final x in [
            e,
            ...((e['alternatives'] as List?) ?? const [])
                .cast<Map<String, Object?>>(),
          ]) {
            expect(x['barKg'], _kb.exercises[x['exerciseId']]!.barKg);
            if (x['barKg'] != null) found++;
          }
        }
      }
    }
    expect(found, greaterThan(0));
  });

  test('spareSets: una serie in più a testa sta nella durata scelta', () {
    for (final days in [2, 3, 4, 5]) {
      for (final duration in [45, 60, 90]) {
        for (final s in _sessions(_plan(days, duration, 'under_6_months'))) {
          final spare = s['spareSets']! as int;
          final left = duration - (s['estimatedDurationMin']! as int);
          expect(spare, greaterThanOrEqualTo(0));
          if (left <= 0) expect(spare, 0);
          // Nessuna serie, recupero compreso, dura meno di un minuto e mezzo.
          expect(spare * 1.5, lessThanOrEqualTo(left < 0 ? 0 : left));
        }
      }
    }
  });
}
