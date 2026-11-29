import 'dart:io';
import 'package:barbl_engine/barbl_engine.dart';
import 'package:barbl_engine/src/bundle/bundle_builder.dart';
import 'package:yaml/yaml.dart';
void main(List<String> a) {
  final kb = KnowledgeBase.fromJson(buildBundle(Directory('../kb')).json!);
  final gyms = (loadYaml(File('../kb/vocab/equipment.yaml').readAsStringSync()) as YamlMap)['gymTypes'] as YamlMap;
  final d=int.parse(a[0]), dur=int.parse(a[1]), g=a[2], gym=a[3], x=a[4];
  final json = {'schemaVersion': d == 6 ? '1.6' : '1.0','goal': g,
      'gym': {'type': gym, 'equipment': [for (final e in gyms[gym] as YamlList) e], 'barKg': 20, 'platesKg': [25,20,15,10,5,2.5,1.25]},
      'daysPerWeek': d, 'sessionDurationMin': dur, 'experience': x, 'knownLoads': x=='over_2_years' ? [
    {'exerciseId': 'barbell_bench_press', 'kg': 100, 'reps': 6},
    {'exerciseId': 'dumbbell_row', 'kg': 40, 'reps': 10},
    {'exerciseId': 'military_press', 'kg': 60, 'reps': 7},
    {'exerciseId': 'squat', 'kg': 120, 'reps': 5}] : []};
  final r = generatePlan(json, kb) as Generated;
  for (final s in r.plan['sessions'] as List) {
    print('${(s as Map)['id']} ${s['estimatedDurationMin']}: ' + [for (final b in s['blocks'] as List) for (final e in (b as Map)['exercises'] as List) '${(e as Map)['exerciseId']}x${e['sets']}'].join(', '));
  }
}
