import 'package:barbl_engine/barbl_engine.dart';
import 'package:barbl_engine/src/generate/choose_exercises.dart';
import 'package:barbl_engine/src/generate/fit_to_duration.dart';
import 'package:barbl_engine/src/generate/session_time.dart';
import 'package:test/test.dart';

import '../support/minimal_bundle.dart';
import '../support/profiles.dart';

Map<String, Object?> _exercise(String id, String pattern, String mechanics) => {
  'id': id,
  'name': {'it': id, 'en': id},
  'equipment': 'barbell',
  'requires': ['barbell'],
  'pattern': pattern,
  'mechanics': mechanics,
  'muscles': {'primary': 'quadriceps'},
  'loading': {'stepKg': 2.5, 'whenLoadUnknown': 'manual'},
};

Map<String, Object?> _role(int sets, int rest, Object warmup) => {
  'sets': sets,
  'reps': {'min': 8, 'max': 12},
  'restSeconds': {'upper': rest, 'lower': rest},
  'rirFollowsMesocycle': true,
  'warmup': warmup,
};

/// KB con la stima per esercizio: esecuzione 40 s, riscaldamento 120 s,
/// cambio 20 s; principale 4 × 100 s di recupero, complementare 3 × 80 s,
/// superset 60 s tra i giri.
KnowledgeBase _kb({int? minSets}) => KnowledgeBase.fromJson(
  minimalBundle(
    exercises: {
      'squat': _exercise('squat', 'squat', 'compound'),
      'front': _exercise('front', 'squat', 'compound'),
      'press': _exercise('press', 'horizontal_push', 'compound'),
      'fly': _exercise('fly', 'horizontal_push', 'isolation'),
    },
    prescriptions: {
      'muscle_gain': {
        'id': 'muscle_gain',
        'appliesTo': ['muscle_gain'],
        'roles': {
          'main': _role(4, 100, true),
          'secondary': _role(3, 80, 'firstCompoundOfPattern'),
          'accessory': _role(3, 80, false),
        },
        'supersetRestSeconds': 60,
        'timeBudget': {
          'minSetsPerExercise': ?minSets,
          'perExercise': {
            'setSeconds': 40,
            'warmupSeconds': 120,
            'changeoverSeconds': 20,
          },
        },
      },
    },
  ),
);

ChosenSlot _slot(KnowledgeBase kb, String id, String role) => ChosenSlot(
  KbSlot(
    pattern: kb.exercises[id]!.pattern,
    role: role,
    candidates: [id],
    askLoad: false,
    repsOverride: null,
  ),
  kb.exercises[id]!,
);

void main() {
  final kb = _kb();
  final prescription = kb.prescriptions.single;
  final profile = testProfile();

  test('blocco singolo: serie × (esecuzione + recupero), cambio e '
      'riscaldamento', () {
    // Principale: 4 × (40 + 100) + 20 + 120 = 700 s; secondario di un altro
    // pattern (primo multiarticolare del pattern, riscaldato): 3 × 120 + 20 +
    // 120 = 500 s; secondario dello stesso pattern dello squat: 380 s.
    final blocks = [
      ChosenBlock('single', null, [_slot(kb, 'squat', 'main')]),
      ChosenBlock('single', null, [_slot(kb, 'press', 'secondary')]),
      ChosenBlock('single', null, [_slot(kb, 'front', 'secondary')]),
    ];
    // 1580 s = 26,3 minuti, per eccesso 27.
    expect(sessionMinutes('legs', blocks, profile, prescription, kb), 27);
  });

  test('superset: il recupero conta una volta per giro', () {
    // 3 + 3 serie × 40 s + 2 cambi + 3 giri × 60 s = 240 + 40 + 180 = 460 s.
    final superset = [
      ChosenBlock('superset', 'A', [
        _slot(kb, 'fly', 'accessory'),
        _slot(kb, 'squat', 'accessory'),
      ]),
    ];
    expect(sessionMinutes('legs', superset, profile, prescription, kb), 8);
    // Gli stessi esercizi in due blocchi singoli: 2 × (3 × 120 + 20) = 760 s.
    final singles = [
      ChosenBlock('single', null, [_slot(kb, 'fly', 'accessory')]),
      ChosenBlock('single', null, [_slot(kb, 'squat', 'accessory')]),
    ];
    expect(sessionMinutes('legs', singles, profile, prescription, kb), 13);
  });

  test('le serie dello slot sostituiscono quelle del ruolo', () {
    final blocks = [
      ChosenBlock('single', null, [_slot(kb, 'fly', 'accessory').withSets(2)]),
    ];
    // 2 × 120 + 20 = 260 s.
    expect(sessionMinutes('legs', blocks, profile, prescription, kb), 5);
  });

  test('fitToDuration toglie prima serie fino al minimo, poi slot', () {
    final kb = _kb(minSets: 2);
    final prescription = kb.prescriptions.single;
    final session = ChosenSession(
      const KbSession(id: 's', nameIt: 's', focus: 'legs', blocks: []),
      [
        ChosenBlock('single', null, [_slot(kb, 'squat', 'main')]),
        ChosenBlock('single', null, [_slot(kb, 'press', 'secondary')]),
        ChosenBlock('single', null, [_slot(kb, 'fly', 'accessory')]),
      ],
    );
    // 700 + 500 + 380 = 1580 s (27 min). Con 24 minuti: l'isolamento scende a
    // 2 serie (1460 s, 25 min), poi il secondario a 2 (1340 s, 23 min).
    final fitted = fitToDuration(
      [session],
      testProfile(sessionDurationMin: 24),
      prescription,
      kb,
    ).single;
    expect([for (final b in fitted.blocks) b.slots.single.sets], [null, 2, 2]);
    // Con 20 minuti, finite le serie da togliere, esce l'isolamento (1080 s).
    final shorter = fitToDuration(
      [session],
      testProfile(sessionDurationMin: 20),
      prescription,
      kb,
    ).single;
    expect(
      [for (final b in shorter.blocks) b.slots.single.exercise.id],
      ['squat', 'press'],
    );
  });
}
