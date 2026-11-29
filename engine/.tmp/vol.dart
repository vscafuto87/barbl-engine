import 'dart:io';
import 'package:barbl_engine/barbl_engine.dart';
import 'package:barbl_engine/src/bundle/bundle_builder.dart';
import 'package:yaml/yaml.dart';

void main(List<String> args) {
  final built = buildBundle(Directory('../kb'));
  if (built.errors.isNotEmpty) { print(built.errors); return; }
  final kb = KnowledgeBase.fromJson(built.json!);
  final vocab = loadYaml(File('../kb/vocab/equipment.yaml').readAsStringSync()) as YamlMap;
  final gyms = vocab['gymTypes'] as YamlMap;
  final muscles = args.isEmpty ? ['shoulders','side_delts','rear_delts','back','chest','triceps'] : args;
  final profiles = <(int,int,String,String,String,List<String>)>[
    (3,60,'muscle_gain','full','6_months_2_years',[]),
    (4,60,'muscle_gain','full','6_months_2_years',[]),
    (4,45,'muscle_gain','full','6_months_2_years',[]),
    (4,75,'both','full','over_2_years',[]),
    (5,60,'muscle_gain','full','6_months_2_years',[]),
    (6,75,'muscle_gain','full','over_2_years',[]),
    (4,60,'muscle_gain','dumbbells','6_months_2_years',[]),
    (4,60,'strength','full','6_months_2_years',[]),
    (4,60,'muscle_gain','full','6_months_2_years',['shoulders']),
    (3,90,'muscle_gain','full','under_6_months',[]),
  ];
  print('profilo | ${muscles.join(' | ')} | max min');
  for (final p in profiles) {
    final json = {
      'schemaVersion': p.$1 == 6 ? '1.6' : '1.2',
      'goal': p.$3,
      'gym': {'type': p.$4, 'equipment': [for (final x in gyms[p.$4] as YamlList) x], 'barKg': 20, 'platesKg': [25,20,15,10,5,2.5,1.25]},
      'daysPerWeek': p.$1, 'sessionDurationMin': p.$2, 'experience': p.$5,
      'knownLoads': [], if (p.$6.isNotEmpty) 'emphasis': p.$6,
    };
    final r = generatePlan(json, kb);
    if (r is! Generated) { print('${p} -> $r'); continue; }
    final totals = <String,double>{};
    final ex = <String>[];
    for (final s in r.plan['sessions'] as List) {
      for (final b in (s as Map)['blocks'] as List) for (final e in (b as Map)['exercises'] as List) {
        final m = (e as Map)['muscles'] as List; final sets = e['sets'] as num;
        for (var i=0;i<m.length;i++) totals[m[i]] = (totals[m[i]]??0)+sets*(i==0?1.0:0.5);
        if (args.contains('-v')) ex.add('${s['id']}:${e['exerciseId']}x$sets');
      }
    }
    print('${p.$1}d/${p.$2}/${p.$3}/${p.$4}/${p.$5}${p.$6} | ${muscles.map((m)=>totals[m]?.toStringAsFixed(1)??'0').join(' | ')} | ${(r.plan['sessions'] as List).map((s)=>(s as Map)['estimatedDurationMin']).toList()}');
    if (ex.isNotEmpty) print('   ${ex.join(', ')}');
  }
}
