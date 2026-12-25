import 'dart:collection';

import '../contract/profile.dart';
import '../kb/knowledge_base.dart';
import 'prescribe.dart';
import 'plan_parameters.dart' show mesocycleWeeksFor, minRirTargetFor;

/// Origine del carico iniziale di un esercizio.
enum LoadSource {
  profile,
  estimate,
  manual,
  trialSet;

  String get json => switch (this) {
    LoadSource.profile => 'profile',
    LoadSource.estimate => 'estimate',
    LoadSource.manual => 'manual',
    LoadSource.trialSet => 'trial_set',
  };
}

/// Carico iniziale: `kg` nullo quando lo si chiede alla prima serie.
class InitialLoad {
  InitialLoad(this.kg, this.source);

  final double? kg;
  final LoadSource source;
}

/// RIR più alto tra le settimane di tipo `load` del mesociclo, o null.
int? _maxLoadRir(KnowledgeBase kb, Profile profile) {
  final weeks = mesocycleWeeksFor(kb, profile);
  if (weeks == null) return null;
  int? best;
  for (final w in weeks) {
    if (w is! Map) continue;
    if (w['type'] != 'load') continue;
    final rir = w['rirTarget'];
    if (rir is! num) continue;
    final r = rir.toInt();
    if (best == null || r > best) best = r;
  }
  return best;
}

/// Limite di ripetizioni più RIR per proporre la serie di prova, o null.
num? _trialLimit(KnowledgeBase kb) {
  final group = kb.parameterGroups['trialLoad'];
  if (group == null) return null;
  final limit = group.engineConstraints['maxRepsPlusRir'];
  return limit is num ? limit : null;
}

/// Parametri della conversione di un carico noto con le ripetizioni.
class _Conversion {
  _Conversion(this.divisor, this.assumedRir);
  final num divisor;
  final num assumedRir;
}

_Conversion? _conversion(KnowledgeBase kb) {
  final group = kb.parameterGroups['trialLoad'];
  final c = group?.engineConstraints['knownLoadConversion'];
  if (c is! Map) return null;
  final d = c['epleyDivisor'];
  final r = c['assumedRir'];
  if (d is! num || d <= 0 || r is! num || r < 0) return null;
  return _Conversion(d, r);
}

/// RIR target della prima settimana di tipo `load`, o null: lo stesso del
/// piano, quindi non sotto il minimo per esperienza (`minRirTargetByExperience`,
/// `P-RIR-BEGINNER`), come in `buildMesocycle`.
int? _firstLoadRir(KnowledgeBase kb, Profile profile) {
  final weeks = mesocycleWeeksFor(kb, profile);
  if (weeks == null) return null;
  final minRir = minRirTargetFor(kb, profile);
  for (final w in weeks) {
    if (w is Map && w['type'] == 'load' && w['rirTarget'] is num) {
      final rir = (w['rirTarget'] as num).toInt();
      return minRir != null && rir < minRir ? minRir : rir;
    }
  }
  return null;
}

/// Carico di lavoro da un carico fatto per [reps] ripetizioni: massimale
/// stimato con Epley, poi carico alle ripetizioni e al RIR target della
/// prima settimana, arrotondato al passo inferiore. Nullo se manca un dato.
double? _convertedKg({
  required double kg,
  required int reps,
  required PrescribedExercise pe,
  required _Conversion? conversion,
  required int? targetRir,
  required List<double>? dumbbellsKg,
}) {
  final series = pe.exercise.equipment == 'dumbbell' ? dumbbellsKg : null;
  final isDumbbell = series != null;
  // Per i manubri la serie del profilo fa da passo: si arrotonda al manubrio
  // più vicino per difetto; se nessun manubrio basta, il carico non si converte.
  // Senza serie nel profilo vale il `stepKg` dell'esercizio, come prima.
  final step = isDumbbell ? 1.0 : pe.exercise.stepKg;
  if (conversion == null || targetRir == null || step == null || step <= 0) {
    return null;
  }
  final e1rm = kg * (1 + (reps + conversion.assumedRir) / conversion.divisor);
  final work = e1rm / (1 + (pe.repsMin + targetRir) / conversion.divisor);
  if (isDumbbell) {
    double? best;
    for (final d in series) {
      if (d <= work + 1e-9 && (best == null || d > best)) best = d;
    }
    return best;
  }
  return (work / step).floorToDouble() * step;
}

/// Carichi iniziali del piano: per `exerciseId` (la prima occorrenza) e per
/// occorrenza ([of]). Un carico noto con le ripetizioni si converte per ogni
/// occorrenza con le sue ripetizioni minime: lo stesso esercizio a 6-8 e a
/// 10-12 non parte dallo stesso carico. Il contratto dà a ogni occorrenza il
/// suo `initialLoad` e l'app legge quello dell'occorrenza.
class LoadAssignment extends MapView<String, InitialLoad> {
  LoadAssignment(super.byExercise, this._byOccurrence);

  final Map<PrescribedExercise, InitialLoad> _byOccurrence;

  /// Carico iniziale dell'occorrenza [pe]; lancia se l'esercizio non ne ha.
  InitialLoad of(PrescribedExercise pe) =>
      _byOccurrence[pe] ??
      this[pe.exercise.id] ??
      (throw StateError('no initial load assigned to ${pe.exercise.id}'));
}

/// Passo 4: carico iniziale di ogni esercizio scelto.
///
/// Un carico noto del profilo vale per qualunque slot (convertito per ogni
/// occorrenza se ha le ripetizioni); altrimenti la serie di prova se lo slot
/// la chiede e la KB la ammette; altrimenti il carico si digita alla prima
/// serie (stima nulla). Le voci di `knownLoads` per esercizi non scelti nel
/// piano si ignorano.
LoadAssignment assignLoads(
  List<PrescribedSession> sessions,
  Profile profile,
  KnowledgeBase kb,
) {
  final conversion = _conversion(kb);
  final firstRir = _firstLoadRir(kb, profile);
  final limit = _trialLimit(kb);
  final maxRir = _maxLoadRir(kb, profile);
  final result = <String, InitialLoad>{};
  final byOccurrence = Map<PrescribedExercise, InitialLoad>.identity();
  for (final session in sessions) {
    for (final block in session.blocks) {
      for (final pe in block.exercises) {
        final id = pe.exercise.id;
        final known = profile.knownLoads[id];
        if (known != null) {
          final reps = profile.knownReps[id];
          final converted = reps == null
              ? null
              : _convertedKg(
                  kg: known,
                  reps: reps,
                  pe: pe,
                  conversion: conversion,
                  targetRir: firstRir,
                  dumbbellsKg: profile.dumbbellsKg,
                );
          final load = converted == null || converted <= 0
              ? InitialLoad(known, LoadSource.profile)
              : InitialLoad(converted, LoadSource.estimate);
          byOccurrence[pe] = load;
          result.putIfAbsent(id, () => load);
          continue;
        }
        // La prova decisa da un'occorrenza vale per le altre che la reggono con
        // le loro ripetizioni: la panca a 6-8 fa la prova, quella a 8-12 di
        // un'altra seduta si digita.
        final trial =
            (pe.askLoad || result[id]?.source == LoadSource.trialSet) &&
            pe.exercise.whenLoadUnknown == 'trial_set' &&
            limit != null &&
            maxRir != null &&
            pe.repsMin + maxRir <= limit;
        final load = InitialLoad(
          null,
          trial ? LoadSource.trialSet : LoadSource.manual,
        );
        byOccurrence[pe] = load;
        if (trial) {
          result[id] = load;
        } else {
          result.putIfAbsent(id, () => load);
        }
      }
    }
  }
  return LoadAssignment(result, byOccurrence);
}
