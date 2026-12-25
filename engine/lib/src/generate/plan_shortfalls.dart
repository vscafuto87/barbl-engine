import '../kb/knowledge_base.dart';
import '../kb/models.dart';
import 'cover_floor.dart';
import 'weekly_volume.dart';

// Valore dell'obiettivo del piano (formato del contratto).
const String _goalStrength = 'strength';

/// Un muscolo che nel piano riceve meno serie del suo minimo settimanale.
class MuscleShortfall {
  const MuscleShortfall({
    required this.muscle,
    required this.sets,
    required this.minimum,
  });

  final String muscle;

  /// Serie frazionarie della settimana (`P-VOL-FRACTIONAL`), senza la rampa.
  final double sets;

  /// Minimo della fascia per l'obiettivo del piano.
  final double minimum;
}

/// I muscoli della fascia a cui in [plan], un piano del contratto generato con
/// questa KB, manca almeno una serie intera per arrivare al minimo
/// settimanale, dal più lontano in proporzione (`C-TIME-VOLUME`). Serve all'app
/// per dirlo a chi sceglie sedute corte o pochi giorni. Vuota con l'obiettivo
/// forza, che non ha una fascia. Un esercizio che la KB non conosce non conta.
List<MuscleShortfall> planShortfalls(
  Map<String, Object?> plan,
  KnowledgeBase kb,
) {
  final goal = plan['goal'];
  if (goal == _goalStrength) return const [];
  final totals = <String, double>{};
  for (final s in _maps(plan['sessions'])) {
    for (final b in _maps(s['blocks'])) {
      for (final e in _maps(b['exercises'])) {
        final exercise = kb.exercises[e['exerciseId']];
        final sets = e['sets'];
        if (exercise == null || sets is! num) continue;
        addSets(totals, exercise, sets.toInt(), kb);
      }
    }
  }
  final parameters = plan['parameters'];
  final band = parameters is Map ? parameters[bandGroup] : null;
  final written = band is Map ? band[bandMinKey] : null;
  final found = <MuscleShortfall>[];
  for (final m in bandMuscles(kb).toList()..sort()) {
    final full = kb.weeklyVolumeMinFor(m, goal is String ? goal : null);
    // Il minimo scritto nel piano è quello del livello (`P-VOL-NOVICE`).
    final minimum = full != null && written is num && written < full
        ? written.toDouble()
        : full;
    final sets = totals[m] ?? 0;
    if (minimum != null && minimum - sets + 1e-9 >= kb.primaryWeight) {
      found.add(MuscleShortfall(muscle: m, sets: sets, minimum: minimum));
    }
  }
  // L'ordine di `sort` non è stabile: a parità, l'ordine alfabetico.
  return found..sort((a, b) {
    final byShare = (a.sets / a.minimum).compareTo(b.sets / b.minimum);
    return byShare != 0 ? byShare : a.muscle.compareTo(b.muscle);
  });
}

Iterable<Map<Object?, Object?>> _maps(Object? list) =>
    list is List ? list.whereType<Map<Object?, Object?>>() : const [];
