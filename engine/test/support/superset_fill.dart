import 'dart:convert';

/// [plan] senza le estensioni entrate in superset di riempimento
/// (`P-SUPERSET-FILL`): il secondo esercizio di un superset in cui entrambi
/// citano `SUPERSET-FILL`. I riempimenti vengono dopo l'enfasi e usano il
/// tempo che resta, quindi alcune proprietà valgono sul piano senza di loro.
Map<String, Object?> withoutSupersetFill(Map<String, Object?> plan) {
  final copy = jsonDecode(jsonEncode(plan)) as Map<String, Object?>;
  for (final s in copy['sessions']! as List<Object?>) {
    for (final b in (s! as Map<String, Object?>)['blocks']! as List<Object?>) {
      final exercises =
          (b! as Map<String, Object?>)['exercises']! as List<Object?>;
      bool fill(Object? e) =>
          ((e! as Map<String, Object?>)['rules']! as List<Object?>).contains(
            'SUPERSET-FILL',
          );
      // Un esercizio del piano messo in superset per far entrare altre serie
      // (`P-SUPERSET-TRIM`) non è un riempimento: resta.
      final added =
          ((exercises.last! as Map<String, Object?>)['rules']! as List<Object?>)
              .contains('TIME-EXTEND');
      if (exercises.length == 2 && exercises.every(fill) && added) {
        exercises.removeLast();
      }
    }
  }
  return copy;
}
