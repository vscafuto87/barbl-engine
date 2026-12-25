/// Campione per il voto cieco dei piani (`docs/voto-cieco.md`): piani estratti
/// a caso, a strati per obiettivo, palestra ed esperienza, più quelli del caso
/// comune, scritti come testo. I voti del giudice vanno in un file a parte,
/// che chi legge i piani non deve vedere.
///
///   dart run tool/blind_sample.dart --seed 41 --out piani.txt --scores voti.json
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:barbl_engine/barbl_engine.dart';

import '../test/judge/judge_matrix.dart';
import '../test/judge/plan_text.dart';
import '../test/judge/scorecard.dart';

/// Piani a strati e piani del caso comune.
const stratifiedPlans = 40;
const commonPlans = 8;

/// Il profilo più frequente: massa, da 6 mesi a 2 anni, palestra completa.
bool isCommon(String key) =>
    RegExp('^[34]d-muscle_gain-(60|75)min-full-6_months_2_years-')
        .hasMatch(key);

void main(List<String> args) {
  String? value(String name) {
    final i = args.indexOf(name);
    return i >= 0 && i + 1 < args.length ? args[i + 1] : null;
  }

  final seed = int.tryParse(value('--seed') ?? '');
  final out = value('--out');
  if (seed == null || out == null) {
    stderr.writeln('Servono --seed N e --out FILE');
    exitCode = 64;
    return;
  }
  final run = JudgeRun.load('../kb');
  final combos = {for (final c in allCombos()) c.key: c};
  final random = Random(seed);
  final picked = _pick(combos.keys.toList(), random);

  final text = StringBuffer();
  final scores = <String, Object>{};
  for (final key in picked) {
    final profile = run.profile(combos[key]!);
    final result = generatePlan(profile, run.kb);
    text.writeln('\n### $key');
    if (result is! Generated) {
      text.writeln('non coperto');
      continue;
    }
    text.writeln(
      planText(result.plan, run.kb).replaceAll(RegExp(' alt:[0-9]+'), ''),
    );
    final findings = run.judge(result.plan, profile);
    scores[key] = {
      'score': Scorecard.of(findings).total,
      'findings': [for (final f in findings) '$f'],
    };
  }
  File(out).writeAsStringSync('$text');
  final scoresPath = value('--scores');
  if (scoresPath != null) {
    File(scoresPath).writeAsStringSync(
      '${const JsonEncoder.withIndent(' ').convert(scores)}\n',
    );
  }
  stdout.writeln('${picked.length} piani in $out');
}

List<String> _pick(List<String> keys, Random random) {
  final strata = <String, List<String>>{};
  for (final key in keys) {
    final p = key.split('-');
    (strata['${p[1]}-${p[3]}-${p[4]}'] ??= []).add(key);
  }
  final cells = strata.values.toList()..shuffle(random);
  final picked = <String>{};
  for (var i = 0; picked.length < stratifiedPlans; i++) {
    final cell = cells[i % cells.length];
    picked.add(cell[random.nextInt(cell.length)]);
  }
  final common = [
    for (final k in keys)
      if (isCommon(k) && !picked.contains(k)) k,
  ]..shuffle(random);
  return [...picked, ...common.take(commonPlans)];
}
