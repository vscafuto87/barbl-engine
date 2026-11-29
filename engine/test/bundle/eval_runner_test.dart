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
      // Nel 5 giorni Pull (venerdì) e Gambe (sabato) allenano entrambe i
      // polpacci come primario. Fino alla KB 0.40.0 c'erano anche Push e Pull
      // con le spalle; dalla 0.41.0 alzate laterali e deltoidi posteriori sono
      // muscoli diversi (P-VOL-DELT-HEADS).
      final c = runCase(
        '05-intermediate-5d-60min-emphasis.yaml',
        'golden-05',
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
      (t) => replaceOnce(t, '- dumbbell_curl', '- barbell_curl'),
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
