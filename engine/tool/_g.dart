import 'dart:convert';
import 'dart:io';
import 'package:barbl_engine/barbl_engine.dart';
import '../test/judge/judge_matrix.dart';
import '../test/judge/plan_text.dart';
void main(List<String> a) {
  final run = JudgeRun.load(a[0]);
  for (final f in a.skip(1)) {
    final p = jsonDecode(File(f).readAsStringSync()) as Map<String, Object?>;
    final r = generatePlan(p, run.kb) as Generated;
    print('#### $f\n${planText(r.plan, run.kb)}');
    for (final x in run.judge(r.plan, p)) print('  - $x');
  }
}
