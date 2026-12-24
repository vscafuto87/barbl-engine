import 'dart:convert';
import 'dart:io';
import 'package:barbl_engine/barbl_engine.dart';
import '../test/judge/judge_matrix.dart';
import '../test/judge/plan_judge.dart';
import '../test/judge/plan_text.dart';
// riga: days dur goal gym exp seed [json extra]
void main(List<String> a) {
  final run = JudgeRun.load('../kb');
  for (final l in File(a[0]).readAsLinesSync()) {
    if (l.trim().isEmpty) continue;
    final p = l.split(' ');
    final c = Combo(int.parse(p[0]), int.parse(p[1]), p[2], p[3], p[4], int.tryParse(p[5]));
    final prof = run.profile(c);
    if (p.length > 6) { prof.addAll((jsonDecode(p.sublist(6).join(' ')) as Map).cast<String,Object?>()); prof['schemaVersion'] ??= '1.8'; }
    final r = generatePlan(prof, run.kb);
    print('### $l');
    if (r is! Generated) { print(r is InvalidProfile ? r.errors : r); continue; }
    print(planText(r.plan, run.kb));
    if (a.contains('--rules')) for (final s in r.plan['sessions'] as List) for (final b in s['blocks'] as List) for (final e in b['exercises'] as List)
      print('   ${s['id']} ${e['exerciseId']}: ${e['rules']}');
    for (final f in run.judge(r.plan, prof)) print('  - $f');
  }
}
