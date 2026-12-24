import 'package:barbl_engine/barbl_engine.dart';
import '../test/judge/judge_matrix.dart';
import '../test/judge/wide_profiles.dart';
void main(List<String> a) {
  final run = JudgeRun.load('../kb');
  final pairs = <String,int>{}; final pex = <String,String>{};
  final combos = <String,int>{}; final cex = <String,String>{};
  final under = <String,int>{};
  final inv = <String,int>{}; final invT = <String,int>{};
  void scan(String key, Map<String,Object?> prof, bool main) {
    final r = generatePlan(prof, run.kb); if (r is! Generated) return;
    final vol = <String,double>{};
    for (final s in r.plan['sessions'] as List) {
      final ids = <String>[];
      for (final b in s['blocks'] as List) for (final e in b['exercises'] as List) {
        final rules = [...(e['rules'] as List? ?? const [])]..sort();
        for (var i=0;i<rules.length;i++) for (var j=i+1;j<rules.length;j++) { final k='${rules[i]}+${rules[j]}'; pairs[k]=(pairs[k]??0)+1; pex[k]??=key; }
        final x = run.kb.exercises[e['exerciseId']]!;
        if (x.isCompound) ids.add(x.id);
        final m = e['muscles'] as List; for (var i=0;i<m.length;i++) vol[m[i]]=(vol[m[i]]??0)+(e['sets'] as int)*(i==0?1:.5);
      }
      ids.sort();
      if (main) for (var i=0;i<ids.length;i++) for (var j=i+1;j<ids.length;j++) if (run.kb.exercises[ids[i]]!.pattern==run.kb.exercises[ids[j]]!.pattern) { final k='${ids[i]}+${ids[j]}'; combos[k]=(combos[k]??0)+1; cex[k]??='$key ${s['id']}'; }
      final lim = prof['sessionDurationMin'] as int; final est = s['estimatedDurationMin'] as int;
      if (main && prof['goal']!='strength' && est < lim*.75) { final k='${prof['daysPerWeek']}d ${prof['goal']} $lim ${s['id']} ${key.split('-')[3]} ${prof['experience']}'; under[k]=(under[k]??0)+1; }
    }
    if (main && prof['goal']!='strength') { final min = prof['goal']=='general_fitness'?6:10;
      final g = ['chest','back','glutes','hamstrings','quadriceps'].where((m)=>(vol[m]??0)<=min-2).toList();
      final k='${prof['daysPerWeek']}d ${prof['sessionDurationMin']}';
      invT[k]=(invT[k]??0)+1;
      if (g.isNotEmpty && (vol['side_delts']??0)>=(min==6?6:8)+2) inv['$k $g']=(inv['$k $g']??0)+1; }
  }
  for (final c in allCombos()) scan(c.key, run.profile(c), true);
  for (final c in [...coveringCases(run.kb,2), ...fuzzCases(run.kb, seed: 77, count: 1500)]) scan(c.key, c.profile, false);
  void pr(String t, Map<String,int> m, [Map<String,String>? ex]) { print('== $t'); for (final e in (m.entries.toList()..sort((a,b)=>b.value-a.value)).take(60)) print('${e.value} ${e.key} ${ex?[e.key]??''}'); }
  pr('pairs', pairs, pex); pr('combos', combos, cex); pr('under', under); pr('inv', inv);
}
