/// Obiettivo «Definizione» (`fat_loss`, KB 0.59.0, profilo 1.10, piano 3.7)
/// con la KB vera: gli stessi template e carichi della massa, fascia 10-12 per
/// ogni livello (P-FAT-LOSS), tecniche degli avanzati tenute ma nessuna rampa
/// del volume.
library;

import 'dart:io';

import 'package:barbl_engine/barbl_engine.dart';
import 'package:barbl_engine/src/bundle/bundle_builder.dart';
import 'package:barbl_engine/src/bundle/eval_runner.dart';
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

const List<int> _days = [2, 3, 4, 5, 6];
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
  String goal = 'fat_loss',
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

  test('ogni profilo dà un piano 3.7 valido (6 giorni solo agli avanzati)', () {
    for (final d in _days) {
      for (final dur in _durations) {
        for (final gym in _gyms) {
          for (final x in _experiences) {
            if (d == 6 && x != 'over_2_years') continue;
            final plan = _plan(
              _profile(days: d, duration: dur, gym: gym, experience: x),
            );
            expect(
              plan['schemaVersion'],
              x == 'under_6_months'
                  ? '3.7'
                  : x == 'over_2_years' && d != 2
                  ? '3.9'
                  : '3.8',
            );
            expect(plan['goal'], 'fat_loss');
            expect(planSchemaErrors(plan, _planSchema), isEmpty);
          }
        }
      }
    }
  });

  test('fascia 10-12 per ogni livello e motivazione FAT-LOSS', () {
    for (final x in _experiences) {
      final plan = _plan(_profile(experience: x));
      final params = plan['parameters']! as Map<String, Object?>;
      final band = params['belowBand']! as Map<String, Object?>;
      expect(band['bandMin'], 10, reason: x);
      expect(band['bandMax'], 12, reason: x);
      expect(_ruleIds(plan), contains('FAT-LOSS'), reason: x);
    }
  });

  test('gli avanzati tengono template e tecniche, senza la rampa', () {
    for (final d in [3, 4, 5, 6]) {
      final plan = _plan(_profile(days: d, experience: 'over_2_years'));
      expect(plan['id'], startsWith('advanced_'));
      final params = plan['parameters']! as Map<String, Object?>;
      expect(params, contains('intensityTechniques'));
      for (final e in _exercises(plan)) {
        expect(e, isNot(contains('rampSets')));
      }
    }
  });

  test('stessi carichi e ripetizioni della massa', () {
    final fat = _plan(_profile(days: 4));
    final gain = _plan(_profile(goal: 'muscle_gain', days: 4));
    Map<String, Object?> reps(Map<String, Object?> p) => {
      for (final e in _exercises(p)) e['exerciseId'] as String: e['reps'],
    };
    final g = reps(gain);
    for (final entry in reps(fat).entries) {
      if (g.containsKey(entry.key)) {
        expect(entry.value, g[entry.key], reason: entry.key);
      }
    }
  });

  test('la massa non cita FAT-LOSS', () {
    final plan = _plan(_profile(goal: 'muscle_gain', schemaVersion: '1.0'));
    expect(plan['schemaVersion'], '3.8');
    expect(_ruleIds(plan), isNot(contains('FAT-LOSS')));
  });
}
