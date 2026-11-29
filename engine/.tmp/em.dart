import 'dart:convert';
import 'dart:io';
import 'package:barbl_engine/barbl_engine.dart';
import 'package:barbl_engine/src/bundle/bundle_builder.dart';
void main(List<String> a) {
  final kb = KnowledgeBase.fromJson(buildBundle(Directory('../kb')).json!);
  final json = jsonDecode(File('../kb/golden/profile-5d-45min.json').readAsStringSync()) as Map<String,Object?>;
  json['daysPerWeek']=int.parse(a[0]); json['sessionDurationMin']=int.parse(a[1]);
  if (a[2]=='db') { (json['gym'] as Map)['type']='dumbbells'; (json['gym'] as Map)['equipment']=['dumbbells','bench']; }
  if (a.length>3) { json['schemaVersion']='1.2'; json['emphasis']=a.sublist(3); }
  final r = generatePlan(json, kb) as Generated;
  for (final s in r.plan['sessions'] as List) print('${(s as Map)['id']} ${s['estimatedDurationMin']}: ' + [for (final b in s['blocks'] as List) for (final e in (b as Map)['exercises'] as List) '${(e as Map)['exerciseId']}x${e['sets']}${(e['rules'] as List).contains('EMPHASIS')?'*':''}${(e['rules'] as List).contains('EMPHASIS-TRADE')?'-':''}'].join(', '));
}
