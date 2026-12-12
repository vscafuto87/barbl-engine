import 'dart:io';

import 'package:barbl_engine/barbl_engine.dart';
import 'package:barbl_engine/src/bundle/bundle_builder.dart';
import 'package:barbl_engine/src/generate/choose_exercises.dart';
import 'package:barbl_engine/src/generate/session_time.dart';
import 'package:test/test.dart';

KbRole _accessory() => KbRole.fromJson({
  'sets': 3,
  'reps': {'min': 10, 'max': 12},
  'restSeconds': {'upper': 90, 'lower': 90},
  'rirFollowsMesocycle': true,
  'warmup': false,
  'repsByMuscle': {
    'calves': {'min': 12, 'max': 15},
  },
  'repsRotation': [
    {'min': 8, 'max': 12},
    {'min': 10, 'max': 15},
  ],
}, 'accessory');

KbExercise _exercise(String id, String primary, String mechanics) => KbExercise(
  id: id,
  nameIt: id,
  nameEn: id,
  equipment: 'dumbbells',
  requires: const ['dumbbells'],
  pattern: 'elbow_flexion',
  primaryMuscle: primary,
  secondaryMuscles: const [],
  stepKg: 2,
  whenLoadUnknown: 'manual',
  substitutes: const [],
  mechanics: mechanics,
  technicalDemandHigh: false,
  heavyCompound: false,
  noFailure: false,
  loadFallback: false,
);

ChosenSlot _slot(
  KbExercise e, {
  int rotation = 0,
  ({int min, int max})? override,
}) => ChosenSlot(
  KbSlot(
    pattern: e.pattern,
    role: 'accessory',
    candidates: [e.id],
    askLoad: false,
    repsOverride: override,
  ),
  e,
  rotation: rotation,
);

void main() {
  final curl = _exercise('dumbbell_curl', 'biceps', 'isolation');
  final calf = _exercise('dumbbell_calf_raise', 'calves', 'isolation');
  final lunge = _exercise('dumbbell_lunge', 'quadriceps', 'compound');

  test('KbRole legge fasce per muscolo e rotazione', () {
    final role = _accessory();
    expect(role.repsByMuscle, {'calves': (min: 12, max: 15)});
    expect(role.repsRotation, [(min: 8, max: 12), (min: 10, max: 15)]);
  });

  test('P-REPS-BY-MUSCLE: i polpacci prendono la loro fascia', () {
    expect(slotReps(_slot(calf, rotation: 1), _accessory()), (
      min: 12,
      max: 15,
    ));
  });

  test('P-REPS-ROTATION: un isolamento alterna le fasce nella settimana', () {
    final role = _accessory();
    expect(slotReps(_slot(curl), role), (min: 8, max: 12));
    expect(slotReps(_slot(curl, rotation: 1), role), (min: 10, max: 15));
    expect(slotReps(_slot(curl, rotation: 2), role), (min: 8, max: 12));
  });

  test('un multiarticolare e un repsOverride non ruotano', () {
    final role = _accessory();
    expect(slotReps(_slot(lunge, rotation: 1), role), (min: 10, max: 12));
    expect(
      slotReps(_slot(curl, rotation: 1, override: (min: 6, max: 8)), role),
      (min: 6, max: 8),
    );
  });

  test('sulla KB vera la rotazione segue l\'ordine delle sedute', () {
    final kb = KnowledgeBase.fromJson(buildBundle(Directory('../kb')).json);
    final result = generatePlan({
      'schemaVersion': '1.0',
      'goal': 'muscle_gain',
      'gym': {
        'type': 'full',
        'equipment': [
          'barbell',
          'rack',
          'bench',
          'dumbbells',
          'machines',
          'cables',
          'smith_machine',
          'pull_up_bar',
          'dip_station',
        ],
      },
      'daysPerWeek': 4,
      'sessionDurationMin': 75,
      'experience': '6_months_2_years',
      'knownLoads': <Object>[],
    }, kb);
    final plan = (result as Generated).plan;
    final seen = <String, List<String>>{};
    for (final session in plan['sessions'] as List) {
      for (final block in (session as Map)['blocks'] as List) {
        for (final e in (block as Map)['exercises'] as List) {
          final ex = e as Map;
          final kbEx = kb.exercises[ex['exerciseId']]!;
          // Il finisher dell'addome ha il suo ruolo (core, 10-20).
          if (kbEx.primaryMuscle == 'abs') continue;
          final reps = ex['reps'] as Map;
          final range = '${reps['min']}-${reps['max']}';
          if (kbEx.primaryMuscle == 'calves') {
            expect(range, '12-15', reason: '${ex['exerciseId']}');
          }
          if (kbEx.isIsolation) {
            seen.putIfAbsent(kbEx.primaryMuscle, () => []).add(range);
          }
        }
      }
    }
    final alternating = seen.entries.where(
      (e) =>
          e.key != 'calves' &&
          e.value.length >= 2 &&
          e.value.toSet().length >= 2,
    );
    expect(alternating, isNotEmpty, reason: '$seen');
  });
}
