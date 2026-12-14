import 'package:barbl_engine/barbl_engine.dart';
import 'package:barbl_engine/src/generate/choose_exercises.dart';
import 'package:barbl_engine/src/generate/weekly_volume.dart';
import 'package:test/test.dart';

import '../support/minimal_bundle.dart';

void main() {
  final kb = KnowledgeBase.fromJson(
    minimalBundle(
      prescriptions: {
        'muscle_gain': {
          'id': 'muscle_gain',
          'appliesTo': ['muscle_gain'],
          'roles': {
            for (final r in ['main', 'secondary', 'accessory'])
              r: {
                'sets': 3,
                'reps': {'min': 8, 'max': 12},
                'restSeconds': {'upper': 90, 'lower': 90},
                'rirFollowsMesocycle': true,
                'warmup': false,
              },
          },
          'supersetRestSeconds': 60,
          'rampRoles': ['accessory'],
          'timeBudget': {'minutesPerSet': 3},
        },
      },
    ),
  );
  final prescription = kb.prescriptions.single;
  final slot = ChosenSlot(
    const KbSlot(
      pattern: 'squat',
      role: 'accessory',
      candidates: ['squat'],
      askLoad: false,
      repsOverride: null,
    ),
    kb.exercises['squat']!,
  );
  ChosenSession session(ChosenSlot s) => ChosenSession(
    const KbSession(id: 's', nameIt: 's', focus: 'legs', blocks: []),
    [
      ChosenBlock('single', null, [s]),
    ],
  );

  test('senza includeRamp le serie in più non contano', () {
    final v = weeklyVolume([session(slot.withRampSets(1))], prescription, kb);
    expect(v['quadriceps'], 3);
  });

  test('con includeRamp contano, anche con le serie dell\'enfasi', () {
    final v = weeklyVolume(
      [session(slot.withRampSets(1))],
      prescription,
      kb,
      includeRamp: true,
    );
    expect(v['quadriceps'], 4);
    expect(v['glutes'], 2);
    final w = weeklyVolume(
      [session(slot.withSets(2).withRampSets(1))],
      prescription,
      kb,
      includeRamp: true,
    );
    expect(w['quadriceps'], 3);
  });
}
