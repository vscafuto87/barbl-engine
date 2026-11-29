import 'dart:io';
import 'package:barbl_engine/barbl_engine.dart';
import 'package:barbl_engine/src/bundle/bundle_builder.dart';
import 'package:yaml/yaml.dart';

void main(List<String> args) {
  final built = buildBundle(Directory('../kb'));
  final kb = KnowledgeBase.fromJson(built.json!);
  final gyms = (loadYaml(File('../kb/vocab/equipment.yaml').readAsStringSync()) as YamlMap)['gymTypes'] as YamlMap;
  final profiles = <(int,int,String,String,String)>[
    (3,60,'muscle_gain','full','6_months_2_years'),
    (4,60,'muscle_gain','full','6_months_2_years'),
    (4,75,'muscle_gain','full','6_months_2_years'),
    (5,60,'muscle_gain','full','6_months_2_years'),
    (4,60,'muscle_gain','dumbbells','6_months_2_years'),
    (6,75,'muscle_gain','full','over_2_years'),
    (4,45,'muscle_gain','full','6_months_2_years'),
    (3,90,'muscle_gain','full','6_months_2_years'),
  ];
  for (final p in profiles) {
    final json = {'schemaVersion': p.$1 == 6 ? '1.6' : '1.0','goal': p.$3,
      'gym': {'type': p.$4, 'equipment': [for (final x in gyms[p.$4] as YamlList) x], 'barKg': 20, 'platesKg': [25,20,15,10,5,2.5,1.25]},
      'daysPerWeek': p.$1, 'sessionDurationMin': p.$2, 'experience': p.$5, 'knownLoads': []};
    final r = generatePlan(json, kb) as Generated;
    final t = <String,double>{}; final pat = <String,int>{};
    var maxMin = 0;
    for (final s in r.plan['sessions'] as List) {
      final mm = (s as Map)['estimatedDurationMin'] as int; if (mm > maxMin) maxMin = mm;
      for (final b in s['blocks'] as List) for (final e in (b as Map)['exercises'] as List) {
        final m = (e as Map)['muscles'] as List; final sets = e['sets'] as int;
        for (var i=0;i<m.length;i++) t[m[i]] = (t[m[i]]??0)+sets*(i==0?1.0:0.5);
        final pt = kb.exercises[e['exerciseId']]!.pattern; pat[pt] = (pat[pt]??0)+sets;
      }
    }
    String f(String m) => (t[m]??0).toString().replaceAll('.0','').replaceAll('.',',');
    print('| ${p.$1} g · ${p.$2}\' · ${p.$4} · ${p.$5} | ${f('shoulders')} | ${f('side_delts')} | ${f('rear_delts')} | VP ${pat['vertical_push']??0} · LR ${pat['lateral_raise']??0} · RD ${pat['rear_delt_fly']??0} · HP ${pat['horizontal_pull']??0} | $maxMin |');
  }
}
