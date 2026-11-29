import 'dart:io';
import 'package:barbl_engine/barbl_engine.dart';
import 'package:barbl_engine/src/bundle/bundle_builder.dart';
import 'package:yaml/yaml.dart';
void main(List<String> a) {
  final kb = KnowledgeBase.fromJson(buildBundle(Directory('../kb')).json!);
  final gyms = (loadYaml(File('../kb/vocab/equipment.yaml').readAsStringSync()) as YamlMap)['gymTypes'] as YamlMap;
  final out = StringBuffer();
  for (final d in [3,4,5,6]) for (final dur in [45,60,75,90]) for (final g in ['muscle_gain','strength','both']) for (final gym in ['full','home','dumbbells']) for (final x in ['under_6_months','6_months_2_years','over_2_years']) for (final em in [<String>[], ['shoulders']]) {
    if (d == 6 && x != 'over_2_years') continue;
    final json = {'schemaVersion': d == 6 ? '1.6' : '1.2','goal': g,
      'gym': {'type': gym, 'equipment': [for (final e in gyms[gym] as YamlList) e], 'barKg': 20, 'platesKg': [25,20,15,10,5,2.5,1.25]},
      'daysPerWeek': d, 'sessionDurationMin': dur, 'experience': x, 'knownLoads': [], if (em.isNotEmpty) 'emphasis': em};
    final r = generatePlan(json, kb);
    if (r is! Generated) { out.writeln('$d-$dur-$g-$gym-$x-$em NC'); continue; }
    out.writeln('$d-$dur-$g-$gym-$x-$em ' + [for (final s in r.plan['sessions'] as List) for (final b in (s as Map)['blocks'] as List) for (final e in (b as Map)['exercises'] as List) '${s['id']}:${(e as Map)['exerciseId']}x${e['sets']}'].join(','));
  }
  File(a[0]).writeAsStringSync(out.toString());
}
