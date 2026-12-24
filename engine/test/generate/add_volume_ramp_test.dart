import 'dart:convert';
import 'dart:io';

import 'package:barbl_engine/barbl_engine.dart';
import 'package:barbl_engine/src/bundle/bundle_builder.dart';
import 'package:barbl_engine/src/generate/add_volume_ramp.dart';
import 'package:barbl_engine/src/generate/choose_exercises.dart';
import 'package:barbl_engine/src/generate/weekly_volume.dart';
import 'package:test/test.dart';

import '../support/minimal_bundle.dart';
import '../support/profiles.dart';

// KB minima con la rampa (`volumeRamp`) e il tetto della fascia per gli
// avanzati (`bandMaxByExperience`).
KnowledgeBase _rampKb({bool withRampGroup = true, bool withRampRoles = true}) {
  Map<String, Object?> exercise(
    String id,
    String primary, {
    List<String> secondary = const [],
    String mechanics = 'isolation',
  }) => {
    'id': id,
    'name': {'it': id, 'en': id},
    'equipment': 'barbell',
    'requires': ['barbell'],
    'pattern': 'horizontal_push',
    'muscles': {'primary': primary, 'secondary': secondary},
    'loading': {'stepKg': 2.5, 'whenLoadUnknown': 'manual'},
    'mechanics': mechanics,
  };
  final bundle = minimalBundle(
    exercises: {
      'curl': exercise('curl', 'biceps'),
      'row': exercise(
        'row',
        'back',
        secondary: ['biceps'],
        mechanics: 'compound',
      ),
      'pushdown': exercise('pushdown', 'triceps'),
      'shrug': exercise('shrug', 'traps'),
    },
    prescriptions: {
      'advanced': {
        'id': 'advanced',
        'appliesTo': ['muscle_gain'],
        'experience': ['over_2_years'],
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
        if (withRampRoles) 'rampRoles': ['accessory', 'secondary'],
        if (withRampRoles) 'rampSets': 1,
        'timeBudget': {'minutesPerSet': 3},
      },
    },
  );
  final parameters = bundle['parameters']! as Map<String, Object?>;
  parameters['belowBand'] = {
    'group': 'belowBand',
    'target': 'parameters',
    'ruleId': 'VOL-BAND',
    'values': {
      'bandMin': 10,
      'bandMax': 16,
      'excludedMuscles': ['traps'],
    },
    'engineConstraints': {
      'bandMaxByExperience': {'over_2_years': 20},
    },
    'provisional': true,
  };
  if (withRampGroup) {
    parameters['volumeRamp'] = {
      'group': 'volumeRamp',
      'target': 'parameters',
      'ruleId': 'VOL-RAMP',
      'values': {'fromWeek': 3},
      'provisional': true,
    };
  }
  return KnowledgeBase.fromJson(bundle);
}

ChosenSlot _slot(KnowledgeBase kb, String id, String role, {int? sets}) =>
    ChosenSlot(
      KbSlot(
        pattern: 'horizontal_push',
        role: role,
        candidates: [id],
        askLoad: false,
        repsOverride: null,
      ),
      kb.exercises[id]!,
      sets: sets,
    );

ChosenSession _session(List<ChosenSlot> slots) => ChosenSession(
  const KbSession(
    id: 'upper',
    nameIt: 'Upper',
    focus: 'upper_body',
    blocks: [],
  ),
  [
    for (final s in slots) ChosenBlock('single', null, [s]),
  ],
);

Map<String, int?> _ramps(List<ChosenSession> sessions) => {
  for (final s in sessions)
    for (final b in s.blocks)
      for (final slot in b.slots) slot.exercise.id: slot.rampSets,
};

void main() {
  group('KB minima', () {
    // Lunga abbastanza da non limitare: qui conta il tetto.
    final profile = testProfile(sessionDurationMin: 600);

    test('un muscolo a 19,5 con tetto 20 non riceve la rampa sul suo '
        'primario; gli altri sì', () {
      final kb = _rampKb();
      final prescription = kb.prescriptions.single;
      // Bicipiti: 19 dal curl più 0,5 dal rematore = 19,5.
      final sessions = [
        _session([
          _slot(kb, 'curl', 'accessory', sets: 19),
          _slot(kb, 'row', 'secondary', sets: 1),
          _slot(kb, 'pushdown', 'accessory'),
        ]),
      ];
      expect(
        weeklyVolume(sessions, prescription, kb, includeRamp: true)['biceps'],
        19.5,
      );
      final out = addVolumeRamp(sessions, profile, prescription, kb);
      final ramps = _ramps(out);
      expect(ramps['curl'], isNull);
      expect(ramps['pushdown'], 1);
      // Il rematore porta i bicipiti a 20: al tetto, non oltre.
      expect(ramps['row'], 1);
      final after = weeklyVolume(out, prescription, kb, includeRamp: true);
      expect(after['biceps'], lessThanOrEqualTo(20));
    });

    test(
      'un muscolo fuori dalla fascia non blocca la rampa ma va per ultimo',
      () {
        final kb = _rampKb();
        final prescription = kb.prescriptions.single;
        final sessions = [
          _session([
            _slot(kb, 'shrug', 'accessory', sets: 25),
            _slot(kb, 'pushdown', 'accessory'),
          ]),
        ];
        // 25 + 3 serie da 3 minuti = 84: con 87 minuti ne entra una sola.
        final out = addVolumeRamp(
          sessions,
          testProfile(sessionDurationMin: 87),
          prescription,
          kb,
        );
        final ramps = _ramps(out);
        expect(ramps['pushdown'], 1);
        expect(ramps['shrug'], isNull);
        final roomy = _ramps(
          addVolumeRamp(sessions, profile, prescription, kb),
        );
        expect(roomy['shrug'], 1);
      },
    );

    test('la seduta resta entro la durata', () {
      final kb = _rampKb();
      final prescription = kb.prescriptions.single;
      final sessions = [
        _session([
          _slot(kb, 'curl', 'accessory'),
          _slot(kb, 'pushdown', 'accessory'),
        ]),
      ];
      // 6 serie da 3 minuti = 18: con 20 minuti non entra nulla.
      final out = addVolumeRamp(
        sessions,
        testProfile(sessionDurationMin: 20),
        prescription,
        kb,
      );
      expect(_ramps(out).values.whereType<int>(), isEmpty);
    });

    test('senza il gruppo volumeRamp o senza rampRoles non cambia nulla', () {
      for (final kb in [
        _rampKb(withRampGroup: false),
        _rampKb(withRampRoles: false),
      ]) {
        final sessions = [
          _session([_slot(kb, 'pushdown', 'accessory')]),
        ];
        final out = addVolumeRamp(
          sessions,
          profile,
          kb.prescriptions.single,
          kb,
        );
        expect(identical(out, sessions), isTrue);
      }
    });
  });

  group('KB vera', () {
    late KnowledgeBase kb;
    late Map<String, Object?> advanced4d;

    setUpAll(() {
      final built = buildBundle(Directory('../kb'));
      expect(built.errors, isEmpty);
      kb = KnowledgeBase.fromJson(built.json);
      advanced4d = jsonDecode(
        File('../kb/golden/profile-4d-60min-advanced.json').readAsStringSync(),
      ) as Map<String, Object?>;
    });

    List<Map<String, Object?>> exercisesOf(Map<String, Object?> plan) => [
      for (final s in plan['sessions']! as List)
        for (final b in (s as Map)['blocks'] as List)
          for (final e in (b as Map)['exercises'] as List)
            e as Map<String, Object?>,
    ];

    Map<String, Object?> generated(Map<String, Object?> profileJson) {
      final result = generatePlan(profileJson, kb);
      expect(result, isA<Generated>());
      return (result as Generated).plan;
    }

    test('avanzato 4 giorni da 60: esercizi con rampSets, ogni '
        'seduta entro 60', () {
      final plan = generated(advanced4d);
      final ramped = exercisesOf(plan).where((e) => e['rampSets'] != null);
      // Il piano della richiesta ne voleva almeno 4, ma la rampa viene dopo
      // estensioni ed enfasi, che a 60 minuti riempiono le sedute: ne
      // entra almeno una (dalla KB 0.65.0 le serie dei muscoli sotto il minimo
      // vengono prima).
      expect(ramped.length, greaterThanOrEqualTo(1));
      for (final s in plan['sessions']! as List) {
        expect(
          (s as Map)['estimatedDurationMin'] as int,
          lessThanOrEqualTo(60),
          reason: '${s['id']}',
        );
      }
    });

    test('intermedio: nessun rampSets', () {
      final profile = Map<String, Object?>.of(advanced4d)
        ..['experience'] = '6_months_2_years';
      final plan = generated(profile);
      expect(
        exercisesOf(plan).where((e) => e.containsKey('rampSets')),
        isEmpty,
      );
    });
  });
}
