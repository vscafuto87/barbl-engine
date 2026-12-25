/// Giudice dei piani: la matrice intera (profili × semi) e i profili larghi
/// (disegno di copertura e fuzz), con la scheda a punti.
///
///   dart run tool/plan_judge.dart                     # matrice e riepilogo
///   dart run tool/plan_judge.dart --wide              # copertura a coppie
///   dart run tool/plan_judge.dart --wide --strength 3 # copertura a terne
///   dart run tool/plan_judge.dart --fuzz 5000 --seed 7
///   dart run tool/plan_judge.dart --criterion X       # tutti i difetti di X
///   dart run tool/plan_judge.dart --worst 20          # i piani peggiori
///   dart run tool/plan_judge.dart --where 4d-strength # solo le chiavi che
///                                                     # contengono il testo
///   dart run tool/plan_judge.dart --show CHIAVE       # il piano e i difetti
///                                                     # (più chiavi con la virgola)
///   dart run tool/plan_judge.dart --update-baseline   # riscrive la baseline
library;

import 'dart:convert';
import 'dart:io';

import 'package:barbl_engine/barbl_engine.dart';

import '../test/judge/baseline.dart';
import '../test/judge/judge_matrix.dart';
import '../test/judge/plan_judge.dart';
import '../test/judge/plan_text.dart';
import '../test/judge/scorecard.dart';
import '../test/judge/wide_profiles.dart';

void main(List<String> args) {
  String? value(String name) {
    final i = args.indexOf(name);
    return i >= 0 && i + 1 < args.length ? args[i + 1] : null;
  }

  int number(String name, int fallback) =>
      int.tryParse(value(name) ?? '') ?? fallback;

  final run = JudgeRun.load('../kb');
  if (args.contains('--update-baseline')) {
    final baseline = measureBaseline(run);
    File(baselinePath).writeAsStringSync(
      '${const JsonEncoder.withIndent('  ').convert(baseline)}\n',
    );
    stdout.writeln('Baseline scritta in $baselinePath');
    return;
  }

  final where = value('--where');
  final show = value('--show');
  final wide = args.contains('--wide') || args.contains('--fuzz');
  final Map<String, List<Finding>> judged;
  final notCovered = <String>[];
  final profiles = <String, Map<String, Object?>>{};
  if (wide) {
    final cases = [
      if (args.contains('--wide'))
        ...coveringCases(run.kb, number('--strength', 2)),
      if (args.contains('--fuzz'))
        ...fuzzCases(
          run.kb,
          seed: number('--seed', 1),
          count: number('--fuzz', 1000),
        ),
    ].where((c) => _selected(c.key, where, show)).toList();
    for (final c in cases) {
      profiles[c.key] = c.profile;
    }
    judged = run.judgeWide(
      cases,
      schema: planSchema('../kb'),
      notCovered: notCovered,
    );
  } else {
    final combos = [
      for (final c in allCombos())
        if (_selected(c.key, where, show)) c,
    ];
    for (final c in combos) {
      profiles[c.key] = run.profile(c);
    }
    judged = run.judgeAll(combos, notCovered);
  }

  if (show != null) {
    for (final e in judged.entries) {
      _show(run, e.key, profiles[e.key]!, e.value);
    }
    return;
  }

  stdout.writeln(
    'Piani giudicati: ${judged.length}, non coperti: ${notCovered.length}',
  );
  stdout.writeln('Punteggi: ${scoreStats(judged.values)}');
  final areas = {for (final a in Area.values) a: 0.0};
  for (final f in judged.values) {
    for (final e in Scorecard.of(f).areas.entries) {
      areas[e.key] = areas[e.key]! + e.value;
    }
  }
  stdout.writeln(
    'Medie: ${[for (final e in areas.entries) '${e.key.name} ${(e.value / (judged.isEmpty ? 1 : judged.length)).toStringAsFixed(1)}'].join('  ')}',
  );
  final summary = summarize(judged);
  for (final severity in Severity.values) {
    stdout.writeln(severity == Severity.error ? '\nErrori' : '\nAvvisi');
    for (final e in summary.entries) {
      if (criteria[e.key]!.severity != severity) continue;
      stdout.writeln(
        '  ${e.key.padRight(26)}'
        ' piani ${e.value['plans'].toString().padLeft(5)}'
        '  difetti ${e.value['findings'].toString().padLeft(6)}',
      );
    }
  }

  final worst = number('--worst', 0);
  if (worst > 0) {
    final ranked = [
      for (final e in judged.entries) (Scorecard.of(e.value), e.key),
    ]..sort((a, b) => a.$1.total.compareTo(b.$1.total));
    stdout.writeln('\nPiani peggiori');
    for (final (card, key) in ranked.take(worst)) {
      stdout.writeln('  $card  $key');
    }
    return;
  }

  final only = value('--criterion');
  for (final crit in criteria.keys) {
    if (only != null && crit != only) continue;
    // Raggruppa i dettagli per profilo (senza il seme) e per testo.
    final byGroup = <String, int>{};
    final examples = <String, String>{};
    for (final p in judged.entries) {
      for (final f in p.value.where((f) => f.criterion == crit)) {
        final detailKey = f.detail.replaceAll(RegExp(r'[0-9.]+'), '#');
        final group = wide
            ? detailKey
            : '${p.key.substring(0, p.key.lastIndexOf('-s'))} | $detailKey';
        byGroup.update(group, (n) => n + 1, ifAbsent: () => 1);
        examples.putIfAbsent(group, () => '${p.key}: ${f.detail}');
      }
    }
    if (byGroup.isEmpty) continue;
    stdout.writeln('\n== $crit (${criteria[crit]!.about})');
    final sorted = byGroup.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    for (final e in sorted.take(only == null ? 6 : 1 << 30)) {
      stdout.writeln('  ${e.value.toString().padLeft(5)}  ${examples[e.key]}');
    }
  }
}

bool _selected(String key, String? where, String? show) =>
    (show == null ||
        show.split(',').any((s) => s == key || key.startsWith('$s '))) &&
    (where == null || key.contains(where));

void _show(
  JudgeRun run,
  String key,
  Map<String, Object?> profile,
  List<Finding> findings,
) {
  final r = generatePlan(profile, run.kb) as Generated;
  stdout
    ..writeln('### $key')
    ..writeln(planText(r.plan, run.kb))
    ..writeln('Scheda ${Scorecard.of(findings)}');
  for (final f in findings) {
    stdout.writeln('  - $f');
  }
}
