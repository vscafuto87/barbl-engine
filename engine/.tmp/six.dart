import 'dart:io';
import 'package:barbl_engine/barbl_engine.dart';
import 'package:barbl_engine/src/bundle/bundle_builder.dart';
import 'package:yaml/yaml.dart';
void main() {
  final kb = KnowledgeBase.fromJson(buildBundle(Directory('../kb')).json!);
  final gyms = (loadYaml(File('../kb/vocab/equipment.yaml').readAsStringSync()) as YamlMap)['gymTypes'] as YamlMap;
  for (final d in [3,4,5,6]) for (final dur in [60,75,90]) {
    final mins = <String,double>{};
    for (final g in ['muscle_gain','both']) for (final gym in ['full','home','dumbbells']) for (final x in (d==6?['over_2_years']:['under_6_months','6_months_2_years','over_2_years'])) {
    final json = {'schemaVersion': d == 6 ? '1.6' : '1.0','goal': g,
      'gym': {'type': gym, 'equipment': [for (final e in gyms[gym] as YamlList) e], 'barKg': 20, 'platesKg': [25,20,15,10,5,2.5,1.25]},
      'daysPerWeek': d, 'sessionDurationMin': dur, 'experience': x, 'knownLoads': []};
    final r = generatePlan(json, kb) as Generated;
    final t = <String,double>{};
    for (final s in r.plan['sessions'] as List) for (final b in (s as Map)['blocks'] as List) for (final e in (b as Map)['exercises'] as List) {
      final m = (e as Map)['muscles'] as List; final sets = e['sets'] as int;
      for (var i=0;i<m.length;i++) t[m[i]] = (t[m[i]]??0)+sets*(i==0?1.0:0.5);
    }
    for (final m in ['shoulders','side_delts','rear_delts']) { final v=t[m]??0; if (!mins.containsKey(m) || v<mins[m]!) mins[m]=v; }
    }
    print('$d $dur $mins');
  }
}
