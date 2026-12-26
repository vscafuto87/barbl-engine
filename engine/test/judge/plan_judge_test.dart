/// Regressione del giudice dei piani: sulla matrice intera (profili × semi) e
/// sui profili larghi (copertura a coppie più un fuzz fisso) gli errori sono
/// zero, e avvisi e punteggi non peggiorano rispetto a `baseline.json`.
/// Se una modifica migliora, si riscrive la baseline con
/// `dart run tool/plan_judge.dart --update-baseline` nella stessa pull request.
library;

import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import 'baseline.dart';
import 'judge_matrix.dart';

void main() {
  final run = JudgeRun.load('../kb');
  final baseline =
      jsonDecode(File(baselinePath).readAsStringSync()) as Map<String, Object?>;

  void compare(Map<String, Object?> now, String part) {
    final worse = regressions(now, baseline[part]! as Map<String, Object?>);
    expect(worse, isEmpty, reason: worse.join('\n'));
  }

  late final Map<String, Object?> matrix = section(run.judgeAll());

  test('matrice: nessun errore, nessun criterio peggiora', () {
    compare(matrix, 'matrix');
  });

  test('matrice: nessun criterio ha più piani della KB 0.72.0', () {
    // Piani della 0.72.0 (commit 18ba2c8) letti con il giudice di oggi. Il
    // confronto è fisso: riscrivere la baseline non lo sposta.
    final reference = jsonDecode(
      File('test/judge/reference_0_72.json').readAsStringSync(),
    ) as Map<String, Object?>;
    expect(matrix['plans'], reference['plans']);
    final before = reference['criteria']! as Map<String, Object?>;
    final now = matrix['criteria']! as Map;
    final worse = [
      for (final MapEntry(key: id, value: c) in now.entries)
        if (((c as Map)['plans'] as num) > ((before[id] as num?) ?? 0))
          '$id: ${c['plans']} piani invece di ${before[id] ?? 0}',
    ];
    expect(worse, isEmpty, reason: worse.join('\n'));
  });

  test('profili larghi: nessun errore, nessun criterio peggiora', () {
    compare(measureWide(run), 'wide');
  });

  test('i semi danno piani diversi', () {
    // «Rigenera piano» deve proporre altro: con una palestra completa i dieci
    // semi della matrice danno almeno otto piani diversi.
    for (final d in days) {
      for (final x in experiences) {
        expect(
          distinctBySeed(run, Combo(d, 60, 'muscle_gain', 'full', x, null)),
          greaterThanOrEqualTo(8),
          reason: '$d giorni, $x',
        );
      }
    }
  });
}
