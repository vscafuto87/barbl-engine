import 'package:barbl_engine/barbl_engine.dart';
import 'package:barbl_engine/src/generate/balance_heavy_share.dart';
import 'package:barbl_engine/src/generate/choose_exercises.dart';
import 'package:barbl_engine/src/generate/session_time.dart';
import 'package:test/test.dart';

import '../support/minimal_bundle.dart';

KbRole _role(int sets, int min, int max) => KbRole(
  sets: sets,
  repsMin: min,
  repsMax: max,
  restUpper: 120,
  restLower: 120,
  rirFollowsMesocycle: true,
  warmupMode: KbWarmupMode.never,
);

KbExercise _exercise(
  String id, {
  String primary = 'quadriceps',
  ({int min, int max})? floor,
}) => KbExercise(
  id: id,
  nameIt: id,
  nameEn: id,
  equipment: 'barbell',
  requires: const ['barbell'],
  pattern: 'squat',
  primaryMuscle: primary,
  secondaryMuscles: const [],
  stepKg: 2.5,
  whenLoadUnknown: 'manual',
  substitutes: const [],
  mechanics: 'compound',
  technicalDemandHigh: false,
  heavyCompound: false,
  noFailure: false,
  loadFallback: false,
  repsFloor: floor,
);

ChosenSlot _slot(String role, KbExercise e) => ChosenSlot(
  KbSlot(
    pattern: 'squat',
    role: role,
    candidates: [e.id],
    askLoad: false,
    repsOverride: null,
  ),
  e,
);

void main() {
  test('byGoal: i campi dell\'obiettivo sostituiscono quelli dello slot', () {
    final slot = KbSlot.fromJson({
      'pattern': 'horizontal_push',
      'role': 'main',
      'candidates': ['incline_dumbbell_press'],
      'repsOverride': {'min': 8, 'max': 12},
      'byGoal': {
        'strength': {
          'candidates': ['barbell_bench_press'],
          'repsOverride': null,
        },
      },
    }, 'slot');
    expect(slot.forGoal('muscle_gain'), same(slot));
    final strength = slot.forGoal('strength');
    expect(strength.candidates, ['barbell_bench_press']);
    expect(strength.repsOverride, isNull);
    expect(strength.role, 'main');
    expect(strength.pattern, 'horizontal_push');
  });

  test('repsFloor: un ruolo sotto il minimo prende l\'intervallo '
      'dell\'esercizio', () {
    final lunge = _exercise('lunge', floor: (min: 8, max: 12));
    expect(slotReps(_slot('secondary', lunge), _role(3, 4, 6)), (
      min: 8,
      max: 12,
    ));
    expect(slotReps(_slot('secondary', lunge), _role(3, 10, 12)), (
      min: 10,
      max: 12,
    ));
    expect(slotReps(_slot('secondary', _exercise('squat')), _role(3, 4, 6)), (
      min: 4,
      max: 6,
    ));
  });

  test('balanceHeavyShare: il lavoro moderato scende a 2 serie, gli '
      'esercizi restano', () {
    final json = minimalBundle(
      prescriptions: {
        'strength': {
          'id': 'strength',
          'appliesTo': ['strength'],
          'roles': {
            'main': {
              'sets': 3,
              'reps': {'min': 3, 'max': 5},
              'restSeconds': {'upper': 180, 'lower': 240},
              'rirFollowsMesocycle': true,
            },
            'accessory': {
              'sets': 3,
              'reps': {'min': 8, 'max': 12},
              'restSeconds': {'upper': 90, 'lower': 90},
              'rirFollowsMesocycle': true,
            },
          },
          'supersetRestSeconds': 120,
          'heavySetShare': {'repsMax': 6, 'minShare': 0.67},
          'timeBudget': {'minutesPerSet': 3, 'minSetsPerExercise': 2},
        },
      },
    );
    final kb = KnowledgeBase.fromJson(json);
    final prescription = kb.prescriptions.single;
    final session = ChosenSession(
      const KbSession(id: 's', nameIt: 's', focus: 'legs', blocks: []),
      [
        ChosenBlock('single', null, [_slot('main', _exercise('squat'))]),
        ChosenBlock('single', null, [
          _slot('accessory', _exercise('curl', primary: 'biceps')),
        ]),
        ChosenBlock('single', null, [
          _slot('accessory', _exercise('raise', primary: 'calves')),
        ]),
      ],
    );
    // 3 pesanti su 9: le due moderate scendono a 2 serie (3 su 7) e poi ci si
    // ferma, perché gli esercizi non escono.
    final out = balanceHeavyShare(
      [session],
      prescription,
      kb,
      'strength',
    ).single;
    expect([for (final b in out.blocks) b.slots.single.sets], [null, 2, 2]);
    expect(heavySets([out], prescription, 6), (heavy: 3, total: 7));
  });
}
