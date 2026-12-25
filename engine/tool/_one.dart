import 'dart:convert';import 'dart:io';
import 'package:barbl_engine/barbl_engine.dart';
import '../test/judge/judge_matrix.dart';
void main(List<String> a){final run=JudgeRun.load('../kb');
for(final f in a){final r=generatePlan(jsonDecode(File(f).readAsStringSync()) as Map<String,Object?>,run.kb);
print('== $f');if(r is! Generated){print(r);continue;}
for(final s in r.plan['sessions']! as List){print(' ${(s as Map)['id']} ${s['estimatedDurationMin']}');for(final b in s['blocks'] as List)for(final e in (b as Map)['exercises'] as List)print('   ${b['type']=='superset'?'|':' '} ${(e as Map)['exerciseId']} ${e['sets']} ${e['reps']} ${e['initialLoad']} ${e['lastSet']??''} ${e['rules']??''}');}}}
