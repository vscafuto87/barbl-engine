/// Un piano scritto come lo leggerebbe un coach: calendario, sedute, esercizi
/// con serie, ripetizioni e recupero, e le serie frazionarie della settimana.
library;

import 'package:barbl_engine/barbl_engine.dart';

String planText(Map<String, Object?> plan, KnowledgeBase kb) {
  final out = StringBuffer();
  final days = {
    for (final d in plan['schedule']! as List)
      (d as Map)['sessionId'] as String: d['day'] as String,
  };
  final weeks = [
    for (final w in (plan['mesocycle']! as Map)['weeks'] as List)
      '${(w as Map)['type'] == 'deload' ? 'S' : ''}${w['rirTarget']}',
  ];
  out.writeln('${plan['id']} · ${plan['goal']} · RIR ${weeks.join(' ')}');
  final week = <String, double>{};
  final peak = <String, double>{};
  for (final s in plan['sessions']! as List) {
    final session = s as Map;
    out.writeln(
      ' ${days[session['id']]} ${session['id']} '
      '(${session['estimatedDurationMin']} min)',
    );
    for (final b in session['blocks']! as List) {
      final block = b as Map;
      final superset = block['type'] == 'superset';
      for (final e in block['exercises']! as List) {
        final ex = e as Map;
        final reps = ex['reps'] as Map;
        final load = ex['initialLoad'] as Map;
        final muscles = ex['muscles'] as List;
        final sets = ex['sets'] as int;
        final ramp = (ex['rampSets'] as int?) ?? 0;
        for (var i = 0; i < muscles.length; i++) {
          final w = i == 0 ? kb.primaryWeight : kb.secondaryWeight;
          final m = muscles[i] as String;
          week[m] = (week[m] ?? 0) + sets * w;
          peak[m] = (peak[m] ?? 0) + (sets + ramp) * w;
        }
        out.writeln(
          [
            '   ',
            superset ? '${block['label']}|' : '  ',
            '${ex['exerciseId']}'.padRight(38),
            '$sets${ramp > 0 ? '+$ramp' : ''}×${reps['min']}-${reps['max']}',
            ' ${superset ? block['restSeconds'] : ex['restSeconds']}s',
            if (ex['warmup'] == true) ' W',
            if (ex['lastSet'] != null) ' ${ex['lastSet']}',
            if (ex['optional'] == true) ' (facoltativo)',
            if (load['source'] != 'manual') ' ${load['source']} ${load['kg']}',
            ' alt:${(ex['alternatives'] as List?)?.length ?? 0}',
          ].join(),
        );
      }
    }
  }
  final sorted = week.keys.toList()..sort();
  String n(double v) => v == v.roundToDouble() ? '${v.toInt()}' : '$v';
  out.writeln(
    ' serie: ${[for (final m in sorted) '$m ${n(week[m]!)}${peak[m] != week[m] ? '→${n(peak[m]!)}' : ''}'].join(', ')}',
  );
  return out.toString();
}
