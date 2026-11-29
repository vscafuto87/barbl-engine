import 'dart:io';
import 'package:barbl_engine/barbl_engine.dart';
import 'package:barbl_engine/src/bundle/bundle_builder.dart';
import 'package:yaml/yaml.dart';

void main(List<String> args) {
  final kb = KnowledgeBase.fromJson(buildBundle(Directory('../kb')).json!);
  final gyms = (loadYaml(File('../kb/vocab/equipment.yaml').readAsStringSync()) as YamlMap)['gymTypes'] as YamlMap;
  final stats = <String, List<double>>{};
  var sum = 0.0, n = 0;
  for (final d in [3,4,5,6]) for (final dur in [45,60,75,90]) for (final g in ['muscle_gain','strength','both']) for (final gym in ['full','home','dumbbells']) for (final x in ['under_6_months','6_months_2_years','over_2_years']) {
    if (d == 6 && x != 'over_2_years') continue;
    final json = {'schemaVersion': d == 6 ? '1.6' : '1.0','goal': g,
      'gym': {'type': gym, 'equipment': [for (final e in gyms[gym] as YamlList) e], 'barKg': 20, 'platesKg': [25,20,15,10,5,2.5,1.25]},
      'daysPerWeek': d, 'sessionDurationMin': dur, 'experience': x, 'knownLoads': []};
    final r = generatePlan(json, kb);
    if (r is! Generated) { print('NC $d $dur $g $gym $x'); continue; }
    final t = <String,double>{};
    for (final s in r.plan['sessions'] as List) for (final b in (s as Map)['blocks'] as List) for (final e in (b as Map)['exercises'] as List) {
      final m = (e as Map)['muscles'] as List; final sets = e['sets'] as int;
      for (var i=0;i<m.length;i++) t[m[i]] = (t[m[i]]??0)+sets*(i==0?1.0:0.5);
    }
    if (false && (t["side_delts"] ?? 0) < 4.5 && dur >= 60) print("LOW $d $dur $g $gym $x side ${t["side_delts"]} rear ${t["rear_delts"]}");
    if (g == "strength") continue;
    for (final m in args) { (stats['$m@$dur'] ??= []).add(t[m] ?? 0); }
    if (args.contains('side_delts')) { sum += t['side_delts'] ?? 0; n++; }
  }
  for (final e in stats.entries) {
    final l = e.value..sort();
    print('${e.key}: min ${l.first} med ${l[l.length~/2]} max ${l.last} zeros ${l.where((v)=>v==0).length}');
  }
  print('mean side $sum/$n = ${sum/n}');
}
