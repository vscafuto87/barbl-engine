import 'package:barbl_engine/barbl_engine.dart';
import '../test/judge/judge_matrix.dart';
void main() {
  final run = JudgeRun.load('../kb');
  final tot = <String,int>{}, spare = <String,int>{}; var over = 0, all = 0; final ex = <String>[];
  for (final c in allCombos()) {
    if (c.goal == 'strength') continue;
    final r = generatePlan(run.profile(c), run.kb) as Generated;
    final vol = <String,double>{}; final est = <String,int>{};
    for (final s in r.plan['sessions'] as List) { est[s['id']] = s['estimatedDurationMin'];
      for (final b in s['blocks']) for (final e in b['exercises']) { final ms = e['muscles'] as List;
        for (var i=0;i<ms.length;i++) vol[ms[i]] = (vol[ms[i]]??0) + (e['sets'] as int)*(i==0?1:.5); } }
    for (final m in ['chest','back','side_delts','quadriceps','hamstrings','glutes','biceps','triceps','calves']) {
      final min = run.kb.weeklyVolumeMinFor(m, c.goal)!;
      if ((vol[m]??0) >= min) continue; all++;
      final k='${c.days}d ${c.duration}'; tot[k]=(tot[k]??0)+1;
      for (final s in r.plan['sessions'] as List) { if (c.duration - est[s['id']]! >= 5) { spare[k]=(spare[k]??0)+1; if (ex.length<4000 ) ex.add('${c.key} $m ${vol[m]} ${s['id']} ${est[s['id']]}'); break; } }
    }
  }
  print(all); for (final k in tot.keys) print('$k ${tot[k]} con >=5 min liberi ${spare[k]??0}');
  ex.shuffle(); ex.take(25).forEach(print);
}
