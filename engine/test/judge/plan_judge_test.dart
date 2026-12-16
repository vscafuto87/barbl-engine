/// Regressione del giudice dei piani: su tutta la matrice (profili × semi) i
/// difetti di ogni criterio non superano la baseline in `baseline.json`.
/// Se una modifica li riduce, si riscrive la baseline con
/// `dart run tool/plan_judge.dart --update-baseline` nella stessa pull request.
library;

import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import 'judge_matrix.dart';

void main() {
  test('nessun criterio del giudice peggiora rispetto alla baseline', () {
    final baseline = jsonDecode(
      File('test/judge/baseline.json').readAsStringSync(),
    ) as Map<String, Object?>;
    final judged = JudgeRun.load('../kb').judgeAll();
    expect(judged.length, baseline['plans']);
    final summary = summarize(judged);
    final expected = baseline['criteria']! as Map<String, Object?>;
    final worse = <String>[];
    for (final e in summary.entries) {
      final b = expected[e.key] as Map<String, Object?>?;
      if (b == null) {
        worse.add('${e.key}: manca nella baseline');
        continue;
      }
      for (final k in ['plans', 'findings']) {
        if (e.value[k]! > (b[k]! as num)) {
          worse.add('${e.key}.$k: ${e.value[k]} > ${b[k]}');
        }
      }
    }
    expect(worse, isEmpty, reason: worse.join('\n'));
  });
}
