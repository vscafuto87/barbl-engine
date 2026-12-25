/// Piano a 2 giorni (KB 0.58.0, template `full_body_2d`, profilo 1.9) con la
/// KB vera: due full body, lunedì e giovedì, per ogni livello, obiettivo,
/// palestra e durata; da 75 minuti petto, dorso e quadricipiti in tutte e due
/// le sedute (anche come muscoli secondari, come lo stacco per i quadricipiti)
/// e tutti i pattern della settimana (P-FREQ-MIN-2, P-PATTERNS). Il volume
/// sotto la fascia è il compromesso dichiarato (C-TWO-DAYS-VOLUME).
library;

import 'dart:io';

import 'package:barbl_engine/barbl_engine.dart';
import 'package:barbl_engine/src/bundle/bundle_builder.dart';
import 'package:barbl_engine/src/bundle/eval_runner.dart';
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

const String _templateId = 'full_body_2d';
const List<int> _durations = [45, 60, 75, 90];
const List<String> _goals = ['muscle_gain', 'both', 'strength'];
const List<String> _gyms = ['full', 'home', 'dumbbells'];
const List<String> _experiences = [
  'under_6_months',
  '6_months_2_years',
  'over_2_years',
];
const List<String> _patterns = [
  'horizontal_push',
  'horizontal_pull',
  'vertical_push',
  'vertical_pull',
  'squat',
  'hinge',
];

late KnowledgeBase _kb;
late Map<String, List<String>> _equipmentByGym;
final File _planSchema = File('../kb/contract/plan.schema.json');

Map<String, Object?> _profile({
  required String goal,
  required String gym,
  required int duration,
  required String experience,
  List<String>? weekdays,
}) => {
  'schemaVersion': '1.9',
  'goal': goal,
  'gym': {
    'type': gym,
    'equipment': _equipmentByGym[gym],
    'barKg': 20,
    'platesKg': [25, 20, 15, 10, 5, 2.5, 1.25],
  },
  'daysPerWeek': 2,
  'sessionDurationMin': duration,
  'experience': experience,
  'knownLoads': <Object?>[],
  'weekdays': ?weekdays,
};

Map<String, Object?> _plan(Map<String, Object?> profile) {
  final r = generatePlan(profile, _kb);
  expect(r, isA<Generated>(), reason: r is NotCovered ? r.detail : '$r');
  return (r as Generated).plan;
}

List<Map<String, Object?>> _sessions(Map<String, Object?> plan) => [
  for (final s in plan['sessions']! as List) s as Map<String, Object?>,
];

List<Map<String, Object?>> _exercisesOf(Map<String, Object?> session) => [
  for (final b in session['blocks']! as List)
    for (final e in (b as Map)['exercises'] as List) e as Map<String, Object?>,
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

  test('il template vale per ogni livello e cita il suo compromesso', () {
    final t = _kb.templates.singleWhere((t) => t.id == _templateId);
    expect(t.daysPerWeek, 2);
    expect(t.goals.toSet(), {
      'muscle_gain',
      'fat_loss',
      'both',
      'strength',
      'general_fitness',
    });
    expect([for (final s in t.sessions) s.id], ['full_a', 'full_b']);
    final conflicts = loadYaml(File('../kb/conflicts.yaml').readAsStringSync());
    final ids = [
      for (final c in (conflicts as YamlMap)['conflicts'] as YamlList)
        (c as YamlMap)['id'],
    ];
    expect(ids, contains('C-TWO-DAYS-VOLUME'));
  });

  for (final experience in _experiences) {
    for (final goal in _goals) {
      for (final gym in _gyms) {
        for (final duration in _durations) {
          test('$experience $goal $gym $duration min: piano a 2 giorni', () {
            final plan = _plan(
              _profile(
                goal: goal,
                gym: gym,
                duration: duration,
                experience: experience,
              ),
            );
            expect(planSchemaErrors(plan, _planSchema), isEmpty);
            expect(plan['id'], '$_templateId-$gym');
            expect(plan['split'], 'full_body');
            expect(
              [
                for (final e in plan['schedule']! as List)
                  '${(e as Map)['day']}:${e['sessionId']}',
              ],
              ['mon:full_a', 'thu:full_b'],
            );

            final musclesBySession = <String, Set<String>>{};
            final patterns = <String>{};
            for (final s in _sessions(plan)) {
              expect(
                s['estimatedDurationMin']! as num,
                lessThanOrEqualTo(duration),
                reason: '${s['id']}',
              );
              final exercises = _exercisesOf(s);
              final ids = [for (final e in exercises) e['exerciseId']];
              expect(ids.toSet(), hasLength(ids.length), reason: '$ids');
              for (final e in exercises) {
                final kbEx = _kb.exercises[e['exerciseId']]!;
                patterns.add(kbEx.pattern);
                musclesBySession
                    .putIfAbsent(s['id']! as String, () => {})
                    .addAll([
                      for (final m in e['muscles']! as List) m as String,
                    ]);
              }
            }
            // A 45 e 60 minuti il taglio per la durata può lasciare un
            // muscolo grande in una sola seduta (C-TWO-DAYS-VOLUME).
            if (duration >= 75) {
              for (final m in ['chest', 'back', 'quadriceps']) {
                expect(
                  musclesBySession.values.where((v) => v.contains(m)),
                  hasLength(2),
                  reason: '$m in tutte e due le sedute',
                );
              }
              // Un pattern conta se la palestra ha un esercizio che lo fa
              // (con i soli manubri nessuna trazione verticale).
              final equipment = _equipmentByGym[gym]!.toSet();
              final possible = [
                for (final p in _patterns)
                  if (_kb.exercises.values.any(
                    (x) =>
                        x.pattern == p &&
                        equipment.containsAll(x.requires) &&
                        !(experience == 'under_6_months' &&
                            x.technicalDemandHigh),
                  ))
                    p,
              ];
              // Oltre i due anni e con i soli manubri il bulgaro prende il
              // posto del goblet squat (P-GOBLET-LIMIT).
              if (patterns.contains('lunge') && !equipment.contains('rack')) {
                possible.remove('squat');
              }
              expect(patterns, containsAll(possible));
            }
          });
        }
      }
    }
  }

  test('i giorni scelti valgono anche per il piano a 2 giorni', () {
    final plan = _plan(
      _profile(
        goal: 'muscle_gain',
        gym: 'full',
        duration: 60,
        experience: 'under_6_months',
        weekdays: ['tue', 'fri'],
      ),
    );
    expect(
      [
        for (final e in plan['schedule']! as List)
          '${(e as Map)['day']}:${e['sessionId']}',
      ],
      ['tue:full_a', 'fri:full_b'],
    );
  });
}
