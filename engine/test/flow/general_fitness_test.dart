/// Obiettivo «Forma generale» (KB 0.59.0, profilo 1.10, piano 3.7) con la KB
/// vera: template di base per ogni livello, fascia 6-10 (P-VOL-GENERAL), RIR
/// 3-3-2-2 con lo scarico (P-GENERAL-FITNESS), prescrizione 8-12 / 10-15 con
/// recuperi brevi, nessuna tecnica dell'ultima serie, nessuna rampa e nessun
/// piano a 6 giorni.
library;

import 'dart:io';

import 'package:barbl_engine/barbl_engine.dart';
import 'package:barbl_engine/src/bundle/bundle_builder.dart';
import 'package:barbl_engine/src/bundle/eval_runner.dart';
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

const List<int> _days = [2, 3, 4, 5];
const List<int> _durations = [45, 60, 75, 90];
const List<String> _gyms = ['full', 'home', 'dumbbells'];
const List<String> _experiences = [
  'under_6_months',
  '6_months_2_years',
  'over_2_years',
];

late KnowledgeBase _kb;
late Map<String, List<String>> _equipmentByGym;
final File _planSchema = File('../kb/contract/plan.schema.json');

Map<String, Object?> _profile({
  String goal = 'general_fitness',
  String schemaVersion = '1.10',
  int days = 3,
  int duration = 60,
  String gym = 'full',
  String experience = '6_months_2_years',
}) => {
  'schemaVersion': schemaVersion,
  'goal': goal,
  'gym': {
    'type': gym,
    'equipment': _equipmentByGym[gym],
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
        e as Map<String, Object?>,
];

List<String> _ruleIds(Map<String, Object?> plan) => [
  for (final r in plan['rationales']! as List) (r as Map)['ruleId'] as String,
];

void main() {
  setUpAll(() {
    final built = buildBundle(Directory('../kb'));
    expect(built.errors, isEmpty);
    _kb = KnowledgeBase.fromJson(built.json);
    final vocab = loadYaml(
      File('../kb/vocab/equipment.yaml').readAsStringSync(),
    ) as YamlMap;
    _equipmentByGym = {
      for (final e in (vocab['gymTypes'] as YamlMap).entries)
        e.key as String: [for (final x in e.value as YamlList) x as String],
    };
  });

  test('ogni profilo da 2 a 5 giorni dà un piano 3.7 valido', () {
    for (final d in _days) {
      for (final dur in _durations) {
        for (final gym in _gyms) {
          for (final x in _experiences) {
            final plan = _plan(
              _profile(days: d, duration: dur, gym: gym, experience: x),
            );
            expect(
              plan['schemaVersion'],
              x == 'under_6_months' ? '3.7' : '3.8',
            );
            expect(plan['goal'], 'general_fitness');
            expect(planSchemaErrors(plan, _planSchema), isEmpty);
          }
        }
      }
    }
  });

  test('6 giorni con «Forma generale» non sono coperti', () {
    final r = generatePlan(_profile(days: 6, experience: 'over_2_years'), _kb);
    expect(r, isA<NotCovered>());
  });

  test('fascia 6-10, RIR 3-3-2-2 e scarico', () {
    final plan = _plan(_profile());
    final params = plan['parameters']! as Map<String, Object?>;
    final band = params['belowBand']! as Map<String, Object?>;
    expect(band['bandMin'], 6);
    expect(band['bandMax'], 10);
    final weeks = (plan['mesocycle']! as Map)['weeks'] as List;
    expect([for (final w in weeks) (w as Map)['rirTarget']], [3, 3, 2, 2, 4]);
    expect((weeks.last as Map)['type'], 'deload');
    expect(_ruleIds(plan), contains('GENERAL-FITNESS'));
  });

  test(
    'il livello avanzato ha i template di base, senza tecniche né rampa',
    () {
      for (final d in _days) {
        final plan = _plan(_profile(days: d, experience: 'over_2_years'));
        expect(plan['id'], isNot(startsWith('advanced_')));
        final params = plan['parameters']! as Map<String, Object?>;
        expect(params, isNot(contains('intensityTechniques')));
        expect(params, isNot(contains('volumeRamp')));
        for (final e in _exercises(plan)) {
          expect(e, isNot(contains('lastSet')));
          expect(e, isNot(contains('rirFloor')));
          expect(e, isNot(contains('rampSets')));
        }
        expect(_ruleIds(plan), isNot(contains(startsWith('ADV-'))));
      }
    },
  );

  test('ripetizioni 8-12 o 10-15 e recuperi fino a 2 minuti', () {
    final plan = _plan(_profile(days: 4, duration: 75));
    for (final e in _exercises(plan)) {
      if (e['optional'] == true) continue;
      final reps = e['reps']! as Map;
      expect(reps['min'], anyOf(8, 10), reason: '${e['exerciseId']}');
      expect(reps['max'], anyOf(12, 15), reason: '${e['exerciseId']}');
      final rest = e['restSeconds'] as int?;
      if (rest != null) expect(rest, lessThanOrEqualTo(120));
    }
  });

  test('gli altri obiettivi non hanno il 3.7 (3.8 dai sei mesi)', () {
    final plan = _plan(_profile(goal: 'muscle_gain', schemaVersion: '1.0'));
    expect(plan['schemaVersion'], '3.8');
    expect(_ruleIds(plan), isNot(contains('GENERAL-FITNESS')));
  });
}
