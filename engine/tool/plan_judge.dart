/// Giudice dei piani su tutta la matrice (profili × semi).
///
///   dart run tool/plan_judge.dart                    # riepilogo ed esempi
///   dart run tool/plan_judge.dart --update-baseline  # riscrive la baseline
///   dart run tool/plan_judge.dart --criterion X      # tutti i difetti di X
library;

import 'dart:convert';
import 'dart:io';

import '../test/judge/judge_matrix.dart';
import '../test/judge/plan_judge.dart';

const baselinePath = 'test/judge/baseline.json';

void main(List<String> args) {
  final run = JudgeRun.load('../kb');
  final judged = run.judgeAll();
  final summary = summarize(judged);
  final only = args.contains('--criterion')
      ? args[args.indexOf('--criterion') + 1]
      : null;

  stdout.writeln('Piani giudicati: ${judged.length}');
  for (final e in summary.entries) {
    stdout.writeln(
      '  ${e.key.padRight(26)} piani ${e.value['plans'].toString().padLeft(5)}'
      '  difetti ${e.value['findings'].toString().padLeft(6)}',
    );
  }
  for (final crit in criteria.keys) {
    if (only != null && crit != only) continue;
    // Raggruppa i dettagli per (giorni, durata) e per testo.
    final byGroup = <String, int>{};
    final examples = <String, String>{};
    for (final p in judged.entries) {
      for (final f in p.value.where((f) => f.criterion == crit)) {
        final detailKey = f.detail.replaceAll(RegExp(r'[0-9.]+'), '#');
        final g = '${p.key.substring(0, p.key.lastIndexOf('-s'))} | $detailKey';
        byGroup.update(g, (n) => n + 1, ifAbsent: () => 1);
        examples.putIfAbsent(g, () => '${p.key}: ${f.detail}');
      }
    }
    if (byGroup.isEmpty) continue;
    stdout.writeln('\n== $crit (${criteria[crit]})');
    final sorted = byGroup.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    for (final e in sorted.take(only == null ? 15 : 400)) {
      stdout.writeln('  ${e.value.toString().padLeft(5)}  ${examples[e.key]}');
    }
  }
  if (args.contains('--update-baseline')) {
    File(baselinePath).writeAsStringSync(
      '${const JsonEncoder.withIndent('  ').convert({'plans': judged.length, 'criteria': summary})}\n',
    );
    stdout.writeln('\nBaseline scritta in $baselinePath');
  }
}
