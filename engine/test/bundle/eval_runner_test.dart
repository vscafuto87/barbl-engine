import 'dart:convert';
import 'dart:io';

import 'package:barbl_engine/barbl_engine.dart';
import 'package:barbl_engine/src/bundle/bundle_builder.dart';
import 'package:barbl_engine/src/bundle/eval_runner.dart';
import 'package:test/test.dart';

void copyDir(Directory from, Directory to) {
  to.createSync(recursive: true);
  for (final e in from.listSync(followLinks: false)) {
    final name = e.uri.pathSegments.where((s) => s.isNotEmpty).last;
    if (e is Directory) {
      copyDir(e, Directory('${to.path}/$name'));
    } else if (e is File) {
      e.copySync('${to.path}/$name');
    }
  }
}

void main() {
  test('il caso d\'oro 01 passa sulla KB vera', () {
    final cases = runEval(Directory('../kb'));
    expect(cases, isNotEmpty);
    final first = cases.firstWhere((c) => c.id == 'golden-01');
    expect(first.failures, isEmpty);
    expect(first.passed, isTrue);
  });

  test('un expect.sessions sbagliato fa fallire il caso con il motivo', () {
    final tmp = Directory.systemTemp.createTempSync('eval_copy');
    addTearDown(() => tmp.deleteSync(recursive: true));
    copyDir(Directory('../kb'), tmp);
    final f = File('${tmp.path}/golden/01-intermediate-4d-muscle.yaml');
    final text = f.readAsStringSync();
    expect(text.contains('sessions: 4'), isTrue);
    f.writeAsStringSync(text.replaceFirst('sessions: 4', 'sessions: 5'));
    final cases = runEval(tmp);
    final c = cases.firstWhere((c) => c.id == 'golden-01');
    expect(c.passed, isFalse);
    expect(c.failures.any((m) => m.contains('sessions')), isTrue);
  });

  const goldenName = 'golden/01-intermediate-4d-muscle.yaml';

  /// Copia della KB con il caso d'oro 01 modificato da [edit].
  EvalCase editedCase(
    String Function(String) edit, {
    void Function(Directory)? also,
  }) {
    final tmp = Directory.systemTemp.createTempSync('eval_copy');
    addTearDown(() => tmp.deleteSync(recursive: true));
    copyDir(Directory('../kb'), tmp);
    final f = File('${tmp.path}/$goldenName');
    f.writeAsStringSync(edit(f.readAsStringSync()));
    if (also != null) also(tmp);
    return runEval(tmp).firstWhere((c) => c.id == 'golden-01');
  }

  String replaceOnce(String text, String from, String to) {
    expect(text.contains(from), isTrue, reason: from);
    return text.replaceFirst(from, to);
  }

  String replaceSection(String text, String from, String until, String to) {
    final a = text.indexOf(from);
    final b = text.indexOf(until);
    expect(a >= 0 && b > a, isTrue);
    return text.substring(0, a) + to + text.substring(b);
  }

  bool mentions(EvalCase c, String word) =>
      c.failures.any((m) => m.contains(word));

  test('il caso d\'oro 05 (enfasi) passa sulla KB vera', () {
    final c = runEval(Directory('../kb'))
        .firstWhere((c) => c.id == 'golden-05');
    expect(c.failures, isEmpty);
  });

  group('proprietà del livello avanzato (golden-09)', () {
    EvalCase run09(String Function(String) edit) {
      final tmp = Directory.systemTemp.createTempSync('eval_copy');
      addTearDown(() => tmp.deleteSync(recursive: true));
      copyDir(Directory('../kb'), tmp);
      final f = File('${tmp.path}/golden/09-advanced-4d-60min-muscle.yaml');
      f.writeAsStringSync(edit(f.readAsStringSync()));
      return runEval(tmp).firstWhere((c) => c.id == 'golden-09');
    }

    test('passa sulla KB vera', () {
      final c = runEval(Directory('../kb'))
          .firstWhere((c) => c.id == 'golden-09');
      expect(c.failures, isEmpty);
    });

    test('troppi superset attesi fa fallire', () {
      final c = run09(
        (t) => replaceOnce(
          t,
          'supersetsPerSessionAtLeast: 1',
          'supersetsPerSessionAtLeast: 3',
        ),
      );
      expect(mentions(c, 'supersetsPerSessionAtLeast'), isTrue);
    });

    test('troppe tecniche attese fa fallire', () {
      final c = run09((t) => replaceOnce(t, 'atLeast: 3', 'atLeast: 99'));
      expect(mentions(c, 'techniques.atLeast'), isTrue);
    });

    test('una chiave sconosciuta in techniques fa fallire', () {
      final c = run09(
        (t) => replaceOnce(
          t,
          'beforeDeload: true',
          'beforeDeload: true\n    foo: 1',
        ),
      );
      expect(mentions(c, 'expect.techniques.foo'), isTrue);
    });
  });

  group('rampa del volume e superset (KB 0.52.0)', () {
    EvalCase runCase(String file, String id, String Function(String) edit) {
      final tmp = Directory.systemTemp.createTempSync('eval_copy');
      addTearDown(() => tmp.deleteSync(recursive: true));
      copyDir(Directory('../kb'), tmp);
      final f = File('${tmp.path}/golden/$file');
      f.writeAsStringSync(edit(f.readAsStringSync()));
      return runEval(tmp).firstWhere((c) => c.id == id);
    }

    EvalCase run09(String Function(String) edit) =>
        runCase('09-advanced-4d-60min-muscle.yaml', 'golden-09', edit);

    test('troppi esercizi con rampSets attesi fa fallire', () {
      final c = run09(
        (t) => replaceOnce(t, 'rampSetsAtLeast: 1', 'rampSetsAtLeast: 99'),
      );
      expect(mentions(c, 'rampSetsAtLeast: attesi almeno 99'), isTrue);
    });

    test('rampSetsAtLeast non positivo è malformato', () {
      final c = run09(
        (t) => replaceOnce(t, 'rampSetsAtLeast: 1', 'rampSetsAtLeast: 0'),
      );
      expect(mentions(c, 'expect.rampSetsAtLeast'), isTrue);
    });

    test('noRampSets su un piano avanzato fa fallire', () {
      final c = run09(
        (t) => replaceOnce(
          t,
          'rampWithinBandMax: true',
          'rampWithinBandMax: true\n  noRampSets: true',
        ),
      );
      expect(mentions(c, 'noRampSets'), isTrue);
    });

    test('supersetsWithout: la coppia leg extension e leg curl di Lower A', () {
      final c = run09(
        (t) => replaceOnce(
          t,
          '    - lunge\n',
          '    - lunge\n    - knee_extension\n    - knee_flexion\n',
        ),
      );
      expect(mentions(c, 'lower_a ha un superset tra'), isTrue);
    });

    test('supersetsWithout: una chiave sconosciuta fa fallire', () {
      final c = run09(
        (t) => replaceOnce(t, '    roles:\n', '    foo: 1\n    roles:\n'),
      );
      expect(mentions(c, 'expect.supersetsWithout.foo'), isTrue);
    });

    test(
      'supersetsWithout con main fallisce a 45 minuti (P-SUPERSET-SHORT)',
      () {
        final c = runCase(
          '10-advanced-3d-45min-dumbbells.yaml',
          'golden-10',
          (t) => replaceOnce(
            t,
            '  supersetsWithout:\n',
            '  supersetsWithout:\n    roles:\n    - main\n',
          ),
        );
        expect(mentions(c, 'con uno slot main'), isTrue);
      },
    );

    Map<String, Object?> plan09() {
      final kb = KnowledgeBase.fromJson(buildBundle(Directory('../kb')).json);
      final profile = jsonDecode(
        File('../kb/golden/profile-4d-60min-advanced.json').readAsStringSync(),
      ) as Map<String, Object?>;
      return (generatePlan(profile, kb) as Generated).plan;
    }

    KbPrescription advancedMuscleGain() {
      final kb = KnowledgeBase.fromJson(buildBundle(Directory('../kb')).json);
      return kb.prescriptions.firstWhere((p) => p.id == 'advanced_muscle_gain');
    }

    test(
      'planSessionMinutes coincide con estimatedDurationMin (golden-09)',
      () {
        final plan = plan09();
        final prescription = advancedMuscleGain();
        final kb = KnowledgeBase.fromJson(buildBundle(Directory('../kb')).json);
        for (final s in plan['sessions'] as List) {
          final session = s as Map;
          expect(
            planSessionMinutes(plan, session, prescription, kb),
            session['estimatedDurationMin'],
            reason: '${session['id']}',
          );
        }
      },
    );

    test('planSessionMinutes conta rampSets solo con volumeRamp; nel superset '
        'i giri seguono la voce con più serie', () {
      final prescription = advancedMuscleGain();
      final model = prescription.perExercise!;
      Map<String, Object?> item(String id, {int? ramp}) => {
        'exerciseId': id,
        'sets': 2,
        'rampSets': ?ramp,
        'reps': {'min': 10, 'max': 10},
        'warmup': false,
        'restSeconds': null,
      };
      final session = {
        'id': 's',
        'blocks': [
          {
            'type': 'superset',
            'restSeconds': 90,
            'exercises': [item('a', ramp: 1), item('b')],
          },
        ],
      };
      Map<String, Object?> plan({required bool ramp}) => {
        'mesocycle': {
          'weeks': [
            for (var n = 1; n <= 4; n++) {'number': n, 'type': 'load'},
            {'number': 5, 'type': 'deload'},
          ],
        },
        'parameters': {
          if (ramp)
            'volumeRamp': {
              'fromWeek': 3,
              'ruleId': 'VOL-RAMP',
              'provisional': true,
            },
        },
        'sessions': [session],
      };
      int minutes(int sets, int rounds) {
        final seconds =
            sets * model.executionSeconds(10, 10) +
            2 * model.changeoverSeconds +
            rounds * 90;
        return (seconds + 59) ~/ 60;
      }

      // Con la rampa: 3 + 2 serie, 3 giri (la voce con più serie).
      expect(
        planSessionMinutes(plan(ramp: true), session, prescription),
        minutes(5, 3),
      );
      // Senza il gruppo `volumeRamp`, rampSets si ignora: 2 + 2, 2 giri.
      expect(
        planSessionMinutes(plan(ramp: false), session, prescription),
        minutes(4, 2),
      );
    });
    group('controlli della rampa su un piano modificato a mano', () {
      List<String> ramp(Map<String, Object?> plan, String key) {
        final kb = KnowledgeBase.fromJson(buildBundle(Directory('../kb')).json);
        final profileJson = jsonDecode(
          File('../kb/golden/profile-4d-60min-advanced.json')
              .readAsStringSync(),
        ) as Map<String, Object?>;
        final profile = (readProfile(profileJson) as ProfileOk).profile;
        final failures = <String>[];
        checkVolumeRamp(plan, {key: true}, profileJson, profile, kb, failures);
        return failures;
      }

      Map<String, Object?> copy(Map<String, Object?> plan) =>
          jsonDecode(jsonEncode(plan)) as Map<String, Object?>;

      Iterable<Map> exercisesOf(Map<String, Object?> plan) => [
        for (final s in plan['sessions'] as List)
          for (final b in (s as Map)['blocks'] as List)
            for (final e in (b as Map)['exercises'] as List) e as Map,
      ];

      test('il piano generato passa entrambi i controlli', () {
        final plan = plan09();
        expect(ramp(plan, 'rampWithinBandMax'), isEmpty);
        expect(ramp(plan, 'durationWithRampWithinProfile'), isEmpty);
      });

      test('rampWithinBandMax: una rampa enorme oltre il tetto fa fallire', () {
        final plan = copy(plan09());
        final first = exercisesOf(plan)
            .firstWhere((e) => e['rampSets'] != null);
        first['rampSets'] = 100;
        final failures = ramp(plan, 'rampWithinBandMax');
        expect(failures, isNotEmpty);
        expect(failures.any((m) => m.startsWith('rampWithinBandMax:')), isTrue);
      });

      test(
        'durationWithRampWithinProfile: rampSets enormi sforano la durata',
        () {
          final plan = copy(plan09());
          for (final e in exercisesOf(plan)) {
            if (e['rampSets'] != null) e['rampSets'] = 50;
          }
          final failures = ramp(plan, 'durationWithRampWithinProfile');
          expect(failures, isNotEmpty);
          expect(
            failures.any((m) => m.contains('con la rampa, limite')),
            isTrue,
          );
        },
      );
    });
  });

  group('piano a 6 giorni (KB 0.33.0)', () {
    EvalCase runCase(String file, String id, String Function(String) edit) {
      final tmp = Directory.systemTemp.createTempSync('eval_copy');
      addTearDown(() => tmp.deleteSync(recursive: true));
      copyDir(Directory('../kb'), tmp);
      final f = File('${tmp.path}/golden/$file');
      f.writeAsStringSync(edit(f.readAsStringSync()));
      return runEval(tmp).firstWhere((c) => c.id == id);
    }

    test('i casi d\'oro a 6 giorni passano sulla KB vera', () {
      final cases = runEval(Directory('../kb'));
      for (final id in [
        'golden-15',
        'golden-16',
        'golden-17',
        'golden-18',
        'golden-19',
      ]) {
        final c = cases.firstWhere((c) => c.id == id);
        expect(c.failures, isEmpty, reason: id);
      }
    });

    test('notCovered: un intermedio a 6 giorni non è coperto', () {
      final c = runEval(Directory('../kb'))
          .firstWhere((c) => c.id == 'golden-19');
      expect(c.failures, isEmpty);
    });

    test('notCovered su un profilo coperto fa fallire', () {
      final c = runCase(
        '01-intermediate-4d-muscle.yaml',
        'golden-01',
        (t) => replaceOnce(t, 'expect:\n', 'expect:\n  notCovered: goal\n'),
      );
      expect(mentions(c, 'notCovered'), isTrue);
    });

    test('notCovered con un altro motivo fa fallire', () {
      final c = runCase(
        '19-intermediate-6d-not-covered.yaml',
        'golden-19',
        (t) => replaceOnce(t, 'notCovered: goal', 'notCovered: days'),
      );
      expect(mentions(c, 'notCovered'), isTrue);
    });

    test('noPrimaryMuscleOnConsecutiveDays fa fallire un calendario che '
        'ripete un primario il giorno dopo', () {
      // Nel 4 giorni Lower A (mercoledì) e Upper B (giovedì) hanno entrambe
      // un'alzata laterale: nell'avanzato da 60 minuti non c'è posto altrove
      // (P-SIDE-DELTS-SPREAD). Il 5 giorni dalla KB 0.72.0 non ripete più i
      // polpacci tra Pull e Gambe (P-CALVES-SPREAD).
      final c = runCase(
        '09-advanced-4d-60min-muscle.yaml',
        'golden-09',
        (t) => replaceOnce(
          t,
          '  validAgainst: contract/plan.schema.json',
          '  noPrimaryMuscleOnConsecutiveDays: true\n'
              '  validAgainst: contract/plan.schema.json',
        ),
      );
      expect(mentions(c, 'noPrimaryMuscleOnConsecutiveDays'), isTrue);
    });
  });

  test('emphasisExercises sbagliato o mancante fa fallire', () {
    EvalCase run05(String Function(String) edit) {
      final tmp = Directory.systemTemp.createTempSync('eval_copy');
      addTearDown(() => tmp.deleteSync(recursive: true));
      copyDir(Directory('../kb'), tmp);
      final f = File(
        '${tmp.path}/golden/05-intermediate-5d-60min-emphasis.yaml',
      );
      f.writeAsStringSync(edit(f.readAsStringSync()));
      return runEval(tmp).firstWhere((c) => c.id == 'golden-05');
    }

    final wrong = run05(
      (t) => replaceOnce(t, '- hammer_curl', '- barbell_curl'),
    );
    expect(wrong.passed, isFalse);
    expect(mentions(wrong, 'emphasisExercises.pull'), isTrue);

    final missing = run05(
      (t) =>
          replaceSection(t, '  emphasisExercises:', '  weeklySetsAtLeast:', ''),
    );
    expect(missing.passed, isFalse);
    expect(mentions(missing, 'emphasisExercises'), isTrue);
  });

  test('una chiave sconosciuta in expect fa fallire', () {
    final c = editedCase(
      (t) => replaceOnce(t, 'expect:\n', 'expect:\n  bogus: 1\n'),
    );
    expect(c.passed, isFalse);
    expect(mentions(c, 'bogus'), isTrue);
  });

  test('una chiave sconosciuta dentro mesocycle fa fallire', () {
    final c = editedCase(
      (t) => replaceOnce(
        t,
        'lastWeekType: deload',
        'lastWeekType: deload\n    lastWeekTyp: x',
      ),
    );
    expect(c.passed, isFalse);
    expect(mentions(c, 'lastWeekTyp'), isTrue);
  });

  test(
    'una chiave sconosciuta dentro weeklySetsAtLeast e initialLoad fa fallire',
    () {
      final a = editedCase(
        (t) => replaceOnce(
          t,
          'counting: fractional',
          'counting: fractional\n    extra: 1',
        ),
      );
      expect(mentions(a, 'extra'), isTrue);
      final b = editedCase(
        (t) => replaceOnce(t, 'kg: 77.5\n', 'kg: 77.5\n      weird: 1\n'),
      );
      expect(mentions(b, 'weird'), isTrue);
    },
  );

  test('un initialLoad malformato fa fallire', () {
    final c = editedCase(
      (t) => replaceSection(
        t,
        '  initialLoad:',
        '  weeklySetsAtLeast:',
        '  initialLoad: nope\n',
      ),
    );
    expect(c.passed, isFalse);
    expect(mentions(c, 'initialLoad'), isTrue);
  });

  test('mesocycle e weeklySetsAtLeast malformati fanno fallire', () {
    final a = editedCase(
      (t) => replaceSection(
        t,
        '  mesocycle:',
        '  initialLoad:',
        '  mesocycle: 5\n',
      ),
    );
    expect(mentions(a, 'mesocycle'), isTrue);
    final b = editedCase(
      (t) => replaceSection(
        t,
        '  weeklySetsAtLeast:',
        '  validAgainst:',
        '  weeklySetsAtLeast: 3\n',
      ),
    );
    expect(mentions(b, 'weeklySetsAtLeast'), isTrue);
  });

  test('un carico iniziale diverso fa fallire', () {
    final c = editedCase((t) => replaceOnce(t, 'kg: 77.5\n', 'kg: 78\n'));
    expect(c.passed, isFalse);
    expect(mentions(c, 'barbell_bench_press'), isTrue);
  });

  test('un volume sotto il minimo fa fallire', () {
    final c = editedCase((t) => replaceOnce(t, 'back: 10', 'back: 999'));
    expect(c.passed, isFalse);
    expect(mentions(c, 'back'), isTrue);
  });

  test('un validAgainst che non passa fa fallire', () {
    final c = editedCase(
      (t) => replaceOnce(
        t,
        'validAgainst: contract/plan.schema.json',
        'validAgainst: contract/impossible.schema.json',
      ),
      also: (dir) => File('${dir.path}/contract/impossible.schema.json')
          .writeAsStringSync('{"type":"object","required":["nonexistent"]}'),
    );
    expect(c.passed, isFalse);
    expect(mentions(c, 'validAgainst'), isTrue);
  });

  test('una cartella golden senza casi è un fallimento', () {
    final tmp = Directory.systemTemp.createTempSync('eval_empty');
    addTearDown(() => tmp.deleteSync(recursive: true));
    copyDir(Directory('../kb'), tmp);
    for (final e in Directory('${tmp.path}/golden').listSync()) {
      if (e is File && e.path.endsWith('.yaml')) e.deleteSync();
    }
    final cases = runEval(tmp);
    expect(cases, hasLength(1));
    expect(cases.single.passed, isFalse);
  });

  test('planSchemaErrors segnala un piano a cui manca un campo', () {
    final built = buildBundle(Directory('../kb'));
    final kb = KnowledgeBase.fromJson(built.json);
    final profile = jsonDecode(
      File('../kb/golden/profile-example.json').readAsStringSync(),
    ) as Map<String, Object?>;
    final result = generatePlan(profile, kb);
    final plan = Map<String, Object?>.from((result as Generated).plan);
    final schema = File('../kb/contract/plan.schema.json');
    expect(planSchemaErrors(plan, schema), isEmpty);
    final copy = jsonDecode(jsonEncode(plan)) as Map<String, Object?>;
    final firstExercise =
        ((((copy['sessions']! as List).first as Map)['blocks'] as List).first
                as Map)['exercises']
            as List;
    (firstExercise.first as Map)['equipment'] = 'kettlebell';
    expect(planSchemaErrors(copy, schema), isNotEmpty);
    final copy2 = jsonDecode(jsonEncode(plan)) as Map<String, Object?>;
    ((copy2['parameters']! as Map)['progression']! as Map)['extraKey'] = 1;
    expect(planSchemaErrors(copy2, schema), isNotEmpty);
    plan.remove('sessions');
    expect(planSchemaErrors(plan, schema), isNotEmpty);
  });
}
