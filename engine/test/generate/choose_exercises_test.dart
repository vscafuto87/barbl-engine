import 'dart:convert';
import 'dart:io';

import 'package:barbl_engine/barbl_engine.dart';
import 'package:barbl_engine/src/bundle/bundle_builder.dart';
import 'package:barbl_engine/src/generate/select_template.dart';
import 'package:barbl_engine/src/generate/choose_exercises.dart';
import 'package:barbl_engine/src/generate/result.dart';
import 'package:test/test.dart';

import '../support/minimal_bundle.dart';
import '../support/profiles.dart';

Map<String, Object?> _exercise(String id, List<String> requires) => {
  'id': id,
  'name': {'it': id, 'en': id},
  'equipment': requires.isEmpty ? 'bodyweight' : requires.first,
  'requires': requires,
  'pattern': 'squat',
  'muscles': {'primary': 'quadriceps'},
  'loading': {'stepKg': 2.5, 'whenLoadUnknown': 'trial_set'},
};

KnowledgeBase _kb() => KnowledgeBase.fromJson(
  minimalBundle(
    exercises: {
      'squat': _exercise('squat', ['barbell', 'rack']),
      'db_squat': _exercise('db_squat', ['dumbbells']),
    },
    templates: {
      't1': {
        'id': 't1',
        'split': 'upper_lower',
        'daysPerWeek': 4,
        'goals': ['muscle_gain'],
        'defaultSchedule': {'mon': 'lower_a'},
        'sessions': [
          {
            'id': 'lower_a',
            'name': {'it': 'Lower A', 'en': 'Lower A'},
            'focus': 'legs',
            'blocks': [
              {
                'type': 'single',
                'slots': [
                  {
                    'pattern': 'squat',
                    'role': 'main',
                    'candidates': ['squat', 'db_squat'],
                  },
                ],
              },
            ],
          },
        ],
      },
    },
  ),
);

Result<List<ChosenSession>> _choose(Set<String> equipment) {
  final kb = _kb();
  return chooseExercises(
    kb.templates.single,
    testProfile(equipment: equipment),
    kb,
  );
}

String _firstId(Result<List<ChosenSession>> r) => (r as Ok<List<ChosenSession>>)
    .value
    .single
    .blocks
    .single
    .slots
    .single
    .exercise
    .id;

void _expectNoEquipment(Result<List<ChosenSession>> r) {
  expect(r, isA<Rejected<List<ChosenSession>>>());
  final reason = (r as Rejected<List<ChosenSession>>).reason;
  expect(reason.reason, NotCoveredReason.equipment);
  expect(reason.detail, contains('lower_a'));
  expect(reason.detail, contains('squat'));
}

void main() {
  _nextCycleTests();
  _uniqueCompoundTests();
  _stableHashTests();
  _loadFallbackTests();
  group('chooseExercises', () {
    test('sceglie il primo candidato disponibile', () {
      expect(_firstId(_choose({'barbell', 'rack', 'bench'})), 'squat');
    });

    test('salta il bilanciere senza rack e sceglie il manubrio', () {
      expect(_firstId(_choose({'dumbbells', 'bench'})), 'db_squat');
    });

    test('attrezzatura vuota: NotCovered(equipment)', () {
      _expectNoEquipment(_choose(<String>{}));
    });

    test('duplicato e valore sconosciuto: stesso esito del caso vuoto', () {
      const withDuplicate = ['barbell', 'barbell', 'jetpack'];
      _expectNoEquipment(_choose({...withDuplicate}));
    });

    test('un valore sconosciuto accanto a quelli buoni è ignorato', () {
      expect(_firstId(_choose({'barbell', 'rack', 'jetpack'})), 'squat');
    });
  });

  group('nessun esercizio ripetuto nella seduta', () {
    KnowledgeBase kb() => KnowledgeBase.fromJson(
      minimalBundle(
        exercises: {
          'squat': _exercise('squat', ['barbell', 'rack']),
          'goblet': _exercise('goblet', ['dumbbells']),
          'split_squat': {
            ..._exercise('split_squat', ['dumbbells']),
            'technicalDemand': 'high',
          },
          'leg_ext': _exercise('leg_ext', ['machine']),
        },
        templates: {
          't1': {
            'id': 't1',
            'split': 'upper_lower',
            'daysPerWeek': 4,
            'goals': ['muscle_gain'],
            'defaultSchedule': {'mon': 'lower_a'},
            'sessions': [
              {
                'id': 'lower_a',
                'name': {'it': 'Lower A', 'en': 'Lower A'},
                'focus': 'legs',
                'blocks': [
                  {
                    'type': 'single',
                    'slots': [
                      {
                        'pattern': 'squat',
                        'role': 'main',
                        'candidates': ['squat', 'goblet'],
                      },
                    ],
                  },
                  {
                    'type': 'single',
                    'slots': [
                      {
                        'pattern': 'squat',
                        'role': 'isolation',
                        'candidates': ['leg_ext', 'goblet', 'split_squat'],
                      },
                    ],
                  },
                ],
              },
            ],
          },
        },
      ),
    );

    List<String> ids(Set<String> equipment, {String? experience}) {
      final k = kb();
      final r = chooseExercises(
        k.templates.single,
        testProfile(
          equipment: equipment,
          experience: experience ?? 'over_2_years',
        ),
        k,
      );
      return [
        for (final b in (r as Ok<List<ChosenSession>>).value.single.blocks)
          for (final s in b.slots) s.exercise.id,
      ];
    }

    test('un candidato di riserva già scelto si salta', () {
      expect(ids({'dumbbells'}), ['goblet', 'split_squat']);
    });

    test('principiante: un doppione semplice prima di uno impegnativo', () {
      // P-BEGINNER-SIMPLER vince: senza un'alternativa semplice resta il
      // doppione (la KB deve offrire una riserva semplice).
      expect(ids({'dumbbells'}, experience: 'under_6_months'), [
        'goblet',
        'goblet',
      ]);
    });

    test('senza alternative resta il doppione (nessun rifiuto)', () {
      final k = KnowledgeBase.fromJson(
        minimalBundle(
          exercises: {
            'goblet': _exercise('goblet', ['dumbbells']),
          },
          templates: {
            't1': {
              'id': 't1',
              'split': 'upper_lower',
              'daysPerWeek': 4,
              'goals': ['muscle_gain'],
              'defaultSchedule': {'mon': 'lower_a'},
              'sessions': [
                {
                  'id': 'lower_a',
                  'name': {'it': 'Lower A', 'en': 'Lower A'},
                  'focus': 'legs',
                  'blocks': [
                    for (var i = 0; i < 2; i++)
                      {
                        'type': 'single',
                        'slots': [
                          {
                            'pattern': 'squat',
                            'role': 'main',
                            'candidates': ['goblet'],
                          },
                        ],
                      },
                  ],
                },
              ],
            },
          },
        ),
      );
      final r = chooseExercises(
        k.templates.single,
        testProfile(equipment: {'dumbbells'}),
        k,
      );
      expect(r, isA<Ok<List<ChosenSession>>>());
    });
  });

  group('principianti', () {
    KnowledgeBase kb({bool allHigh = false}) {
      Map<String, Object?> ex(String id, List<String> requires, bool high) => {
        ..._exercise(id, requires),
        if (high) 'technicalDemand': 'high',
      };
      return KnowledgeBase.fromJson(
        minimalBundle(
          exercises: {
            'front_squat': ex('front_squat', ['barbell', 'rack'], true),
            'squat': ex('squat', ['barbell', 'rack'], allHigh),
            'goblet': ex('goblet', ['dumbbells'], allHigh),
          },
          templates: {
            't1': {
              'id': 't1',
              'split': 'upper_lower',
              'daysPerWeek': 4,
              'goals': ['muscle_gain'],
              'defaultSchedule': {'mon': 'lower_a'},
              'sessions': [
                {
                  'id': 'lower_a',
                  'name': {'it': 'Lower A', 'en': 'Lower A'},
                  'focus': 'legs',
                  'blocks': [
                    {
                      'type': 'single',
                      'slots': [
                        {
                          'pattern': 'squat',
                          'role': 'main',
                          'equivalent': 3,
                          'candidates': ['front_squat', 'squat', 'goblet'],
                        },
                      ],
                    },
                  ],
                },
              ],
            },
          },
        ),
      );
    }

    String pick(KnowledgeBase k, String experience, {String? seed}) {
      final profile = testProfile(
        equipment: {'barbell', 'rack', 'dumbbells'},
        experience: experience,
      );
      final r = chooseExercises(k.templates.single, profile, k);
      return _firstId(r);
    }

    test('chi comincia non riceve l\'esercizio impegnativo se c\'è altro', () {
      final k = kb();
      expect(pick(k, 'under_6_months'), isNot('front_squat'));
    });

    test('chi non comincia lo riceve come tutti gli altri candidati', () {
      final k = kb();
      expect(pick(k, 'over_2_years'), isIn(['front_squat', 'squat', 'goblet']));
    });

    test('se tutti sono impegnativi restano tutti', () {
      final k = kb(allHigh: true);
      expect(
        pick(k, 'under_6_months'),
        isIn(['front_squat', 'squat', 'goblet']),
      );
    });

    test('l\'ordine dei candidati disponibili tiene gli altri in fila', () {
      final k = kb();
      final profile = testProfile(
        equipment: {'barbell', 'rack', 'dumbbells'},
        experience: 'under_6_months',
      );
      final slot =
          k.templates.single.sessions.single.blocks.single.slots.single;
      expect(availableCandidates(slot, profile, k).map((e) => e.id), [
        'squat',
        'goblet',
      ]);
    });
  });
}

void _loadFallbackTests() {
  group('loadFallback (P-PUSH-UP-LOW-LOAD)', () {
    KnowledgeBase kb() {
      final pushUp = {..._exercise('push_up', []), 'loadFallback': true};
      return KnowledgeBase.fromJson(
        minimalBundle(
          exercises: {
            'push_up': pushUp,
            'db_squat': _exercise('db_squat', ['dumbbells']),
          },
          templates: {
            't1': {
              'id': 't1',
              'split': 'upper_lower',
              'daysPerWeek': 4,
              'goals': ['muscle_gain'],
              'defaultSchedule': {'mon': 'lower_a'},
              'sessions': [
                {
                  'id': 'lower_a',
                  'name': {'it': 'Lower A', 'en': 'Lower A'},
                  'focus': 'legs',
                  'blocks': [
                    {
                      'type': 'single',
                      'slots': [
                        {
                          'pattern': 'squat',
                          'role': 'secondary',
                          'equivalent': 2,
                          'candidates': ['push_up', 'db_squat'],
                        },
                      ],
                    },
                  ],
                },
              ],
            },
          },
        ),
      );
    }

    List<String> ids(Set<String> equipment) {
      final k = kb();
      final slot =
          k.templates.single.sessions.single.blocks.single.slots.single;
      return [
        for (final e in availableCandidates(
          slot,
          testProfile(equipment: equipment),
          k,
        ))
          e.id,
      ];
    }

    test('con un candidato con carico esterno il piegamento non c\'è', () {
      expect(ids({'dumbbells'}), ['db_squat']);
    });

    test('senza attrezzi resta il piegamento', () {
      expect(ids({}), ['push_up']);
    });
  });
}

void _stableHashTests() {
  group('pickFresh (P-WEEK-VARIATION)', () {
    final kb = KnowledgeBase.fromJson(
      minimalBundle(
        exercises: {
          for (final id in ['a', 'b', 'c', 'd']) id: _exercise(id, const []),
        },
      ),
    );
    final pool = [
      for (final id in ['a', 'b', 'c', 'd']) kb.exercises[id]!,
    ];

    test('preferisce un equivalente che la settimana non usa ancora', () {
      for (var k = 0; k < 20; k++) {
        final chosen = pickFresh(pool, 3, 'k$k', {'a', 'b'});
        expect(chosen.id, 'c');
      }
    });

    test('resta tra i primi equivalenti, non va oltre la larghezza', () {
      final chosen = pickFresh(pool, 2, 'x', {'a', 'b'});
      expect(chosen.id, pickFromPool(pool, 2, 'x').id);
    });

    test(
      'senza esercizi usati o con larghezza 1 sceglie come pickFromPool',
      () {
        for (var k = 0; k < 20; k++) {
          expect(
            pickFresh(pool, 3, 'k$k', {}).id,
            pickFromPool(pool, 3, 'k$k').id,
          );
          expect(pickFresh(pool, 1, 'k$k', {'a'}).id, 'a');
        }
      },
    );
  });

  group('stableHash', () {
    test('valori noti e bit bassi ben distribuiti', () {
      expect(stableHash('a'), stableHash('a'));
      expect(stableHash('a'), isNot(stableHash('b')));
      final parities = {for (var i = 0; i < 40; i++) stableHash('seed=$i') % 2};
      expect(parities, {0, 1});
      final thirds = {for (var i = 0; i < 40; i++) stableHash('x$i') % 3};
      expect(thirds, {0, 1, 2});
    });
  });
}

/// KB minima per `previousCycle`: seduta A con un principale (a, b, c, uno
/// solo intercambiabile) e un isolamento (i1, i2); seduta B con un
/// principale (d, a: a è solo una riserva).
KnowledgeBase _nextCycleKb() {
  final bundle = minimalBundle(
    exercises: {
      for (final id in ['a', 'b', 'c', 'd', 'i1', 'i2'])
        id: _exercise(id, ['barbell']),
    },
    templates: {
      't1': {
        'id': 't1',
        'split': 'upper_lower',
        'daysPerWeek': 4,
        'goals': ['muscle_gain', 'strength'],
        'defaultSchedule': {'mon': 'sa', 'thu': 'sb'},
        'sessions': [
          {
            'id': 'sa',
            'name': {'it': 'A', 'en': 'A'},
            'focus': 'legs',
            'blocks': [
              {
                'type': 'single',
                'slots': [
                  {
                    'pattern': 'squat',
                    'role': 'main',
                    'candidates': ['a', 'b', 'c'],
                  },
                ],
              },
              {
                'type': 'single',
                'slots': [
                  {
                    'pattern': 'squat',
                    'role': 'isolation',
                    'candidates': ['i1', 'i2'],
                  },
                ],
              },
            ],
          },
          {
            'id': 'sb',
            'name': {'it': 'B', 'en': 'B'},
            'focus': 'legs',
            'blocks': [
              {
                'type': 'single',
                'slots': [
                  {
                    'pattern': 'squat',
                    'role': 'main',
                    'candidates': ['d', 'a'],
                  },
                ],
              },
            ],
          },
        ],
      },
    },
  );
  final parameters = bundle['parameters']! as Map<String, Object?>;
  parameters['nextCycle'] = {
    'group': 'nextCycle',
    'target': 'parameters',
    'values': {
      'loadRuleId': 'NEXT-CYCLE-LOAD',
      'keepRuleId': 'NEXT-CYCLE-KEEP',
      'swapRuleId': 'NEXT-CYCLE-SWAP',
      'pauseDays': 7,
    },
    'provisional': true,
    'principles': ['P-1'],
  };
  final rationales = bundle['rationales']! as Map<String, Object?>;
  for (final (id, level) in [
    ('NEXT-CYCLE-LOAD', 'set'),
    ('NEXT-CYCLE-KEEP', 'session'),
    ('NEXT-CYCLE-SWAP', 'session'),
  ]) {
    rationales[id] = {
      'ruleId': id,
      'key': id,
      'level': level,
      'text': {'it': id, 'en': id},
      'principles': ['P-1'],
    };
  }
  return KnowledgeBase.fromJson(bundle);
}

void _nextCycleTests() {
  group('previousCycle (mesociclo successivo)', () {
    final kb = _nextCycleKb();
    List<String> chosen({
      List<String> keep = const [],
      List<String> avoid = const [],
      String goal = 'muscle_gain',
      bool withPrevious = true,
    }) {
      final r = chooseExercises(
        kb.templates.single,
        testProfile(
          goal: goal,
          equipment: const {'barbell'},
          previousCycle: withPrevious
              ? PreviousCycle(keep: keep, avoid: avoid)
              : null,
        ),
        kb,
      );
      return [
        for (final s in (r as Ok<List<ChosenSession>>).value)
          for (final b in s.blocks)
            for (final slot in b.slots)
              '${slot.exercise.id}:${slot.rules.join(',')}',
      ];
    }

    test('senza previousCycle la scelta di sempre, senza regole', () {
      expect(chosen(withPrevious: false), ['a:', 'i1:', 'd:']);
      expect(chosen(), chosen(withPrevious: false));
    });

    test('keep: tenuto anche fuori dai primi equivalent, con KEEP', () {
      expect(chosen(keep: ['c']).first, 'c:NEXT-CYCLE-KEEP');
    });

    test('keep: non prende lo slot dove è solo una riserva', () {
      final r = chosen(keep: ['a']);
      expect(r[0], 'a:NEXT-CYCLE-KEEP');
      expect(r[2], 'd:');
    });

    test('avoid: principale e isolamento cambiano, con SWAP', () {
      final r = chosen(avoid: ['a', 'i1']);
      expect(r[0], 'b:NEXT-CYCLE-SWAP');
      expect(r[1], 'i2:NEXT-CYCLE-SWAP');
    });

    test('avoid di un esercizio non scelto: nessun cambio', () {
      expect(chosen(avoid: ['b', 'i2']), chosen(withPrevious: false));
    });

    test('avoid che svuoterebbe lo slot: la scelta di sempre', () {
      final r = chosen(avoid: ['a', 'b', 'c', 'i1', 'i2']);
      expect(r[0], 'a:');
      expect(r[1], 'i1:');
      final all = chosen(avoid: ['d', 'a']);
      expect(all[2], 'd:');
    });

    test('isolamento: keep non vale', () {
      expect(chosen(keep: ['i2'])[1], 'i1:');
    });

    test('forza: principale tenuto anche se in avoid, keep ignorato', () {
      final r = chosen(goal: 'strength', avoid: ['a', 'i1'], keep: ['c']);
      expect(r[0], 'a:');
      expect(r[1], 'i2:NEXT-CYCLE-SWAP');
    });

    test('id sconosciuto o non disponibile: la scelta di sempre', () {
      expect(
        chosen(keep: ['nope'], avoid: ['nope2']),
        chosen(withPrevious: false),
      );
    });
  });
}

void _uniqueCompoundTests() {
  group('multiarticolari unici nella settimana (KB vera)', () {
    late KnowledgeBase real;
    late Map<String, Object?> base;

    setUpAll(() {
      final built = buildBundle(Directory('../kb'));
      expect(built.errors, isEmpty);
      real = KnowledgeBase.fromJson(built.json);
      base = jsonDecode(
        File('../kb/golden/profile-4d-60min-advanced.json').readAsStringSync(),
      ) as Map<String, Object?>;
    });

    List<ChosenSession> chosenFor(Map<String, Object?> json) {
      final profile = (readProfile(json) as ProfileOk).profile;
      final template = (selectTemplate(profile, real) as Ok<KbTemplate>).value;
      return (chooseExercises(
        template,
        profile,
        real,
      ) as Ok<List<ChosenSession>>).value;
    }

    Map<String, int> compoundCounts(List<ChosenSession> sessions) {
      final counts = <String, int>{};
      for (final s in sessions) {
        for (final b in s.blocks) {
          for (final slot in b.slots) {
            if (!compoundRoles.contains(slot.slot.role)) continue;
            counts[slot.exercise.id] = (counts[slot.exercise.id] ?? 0) + 1;
          }
        }
      }
      return counts;
    }

    test('avanzato 4 giorni: lo stacco rumeno in un solo slot '
        'multiarticolare (semi 0-30)', () {
      for (var seed = 0; seed <= 30; seed++) {
        final json = Map<String, Object?>.of(base)
          ..['schemaVersion'] = '1.3'
          ..['variantSeed'] = seed;
        final counts = compoundCounts(chosenFor(json));
        expect(
          counts['romanian_deadlift'] ?? 0,
          lessThanOrEqualTo(1),
          reason: 'seme $seed: $counts',
        );
      }
    });
  });
}
