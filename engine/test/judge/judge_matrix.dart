/// Matrice del giudice: ogni profilo che l'onboarding può scrivere (come
/// `profile_matrix_test.dart`) per più semi di variante, giudicato con
/// [judgePlan]. Lo usano il test di regressione e `tool/plan_judge.dart`.
library;

import 'dart:io';

import 'package:barbl_engine/barbl_engine.dart';
import 'package:barbl_engine/src/bundle/bundle_builder.dart';
import 'package:yaml/yaml.dart';

import 'plan_judge.dart';

const List<int> days = [2, 3, 4, 5];
const List<int> durations = [45, 60, 75, 90];
const List<String> goals = [
  'muscle_gain',
  'strength',
  'both',
  'general_fitness',
  'fat_loss',
];
const List<String> gyms = ['full', 'home', 'dumbbells'];
const List<String> experiences = [
  'under_6_months',
  '6_months_2_years',
  'over_2_years',
];

/// Semi di variante: `null` è il piano senza seme (l'onboarding), gli altri
/// sono quelli di «Rigenera piano».
const List<int?> seeds = [null, 1, 2, 3, 4, 5, 6, 7, 8, 9];

/// Carichi noti per livello, come nella matrice dei profili.
const Map<String, List<Map<String, Object?>>> _knownLoads = {
  'under_6_months': [],
  '6_months_2_years': [
    {'exerciseId': 'barbell_bench_press', 'kg': 80, 'reps': 8},
    {'exerciseId': 'squat', 'kg': null, 'reps': null},
  ],
  'over_2_years': [
    {'exerciseId': 'barbell_bench_press', 'kg': 100, 'reps': 6},
    {'exerciseId': 'dumbbell_row', 'kg': 40, 'reps': 10},
    {'exerciseId': 'military_press', 'kg': 60, 'reps': 7},
    {'exerciseId': 'squat', 'kg': 120, 'reps': 5},
  ],
};

class Combo {
  const Combo(
    this.days,
    this.duration,
    this.goal,
    this.gym,
    this.experience,
    this.seed,
  );
  final int days;
  final int duration;
  final String goal;
  final String gym;
  final String experience;
  final int? seed;

  String get key =>
      '${days}d-$goal-${duration}min-$gym-$experience-s${seed ?? '-'}';
}

List<Combo> allCombos() => [
  for (final s in seeds)
    for (final x in experiences)
      for (final d in [...days, if (x == 'over_2_years') 6])
        for (final dur in durations)
          for (final g in goals)
            // «Forma generale» non ha il piano a 6 giorni.
            if (!(g == 'general_fitness' && d == 6))
              for (final gym in gyms) Combo(d, dur, g, gym, x, s),
];

class JudgeRun {
  JudgeRun(this.kb, this.equipmentByGym);
  final KnowledgeBase kb;
  final Map<String, List<String>> equipmentByGym;

  static JudgeRun load(String kbDir) {
    final built = buildBundle(Directory(kbDir));
    if (built.errors.isNotEmpty) {
      throw StateError(built.errors.join('\n'));
    }
    final vocab = loadYaml(
      File('$kbDir/vocab/equipment.yaml').readAsStringSync(),
    ) as YamlMap;
    final gymTypes = vocab['gymTypes'] as YamlMap;
    return JudgeRun(KnowledgeBase.fromJson(built.json), {
      for (final e in gymTypes.entries)
        e.key as String: [for (final x in e.value as YamlList) x as String],
    });
  }

  Map<String, Object?> profile(Combo c) => {
    'schemaVersion': c.goal == 'general_fitness' || c.goal == 'fat_loss'
        ? '1.10'
        : c.days == 2
        ? '1.9'
        : c.days == 6
        ? '1.6'
        : (c.seed == null ? '1.0' : '1.3'),
    'goal': c.goal,
    'gym': {
      'type': c.gym,
      'equipment': equipmentByGym[c.gym],
      'barKg': 20,
      'platesKg': [25, 20, 15, 10, 5, 2.5, 1.25],
    },
    'daysPerWeek': c.days,
    'sessionDurationMin': c.duration,
    'experience': c.experience,
    'knownLoads': [
      for (final l in _knownLoads[c.experience]!) Map<String, Object?>.of(l),
    ],
    if (c.seed != null) 'variantSeed': c.seed,
  };

  /// Piani giudicati: chiave del profilo → difetti; i profili non coperti
  /// non compaiono.
  Map<String, List<Finding>> judgeAll([List<Combo>? combos]) {
    final out = <String, List<Finding>>{};
    for (final c in combos ?? allCombos()) {
      final r = generatePlan(profile(c), kb);
      if (r is Generated) {
        out[c.key] = judgePlan(
          r.plan,
          kb,
          equipment: equipmentByGym[c.gym]!.toSet(),
          experience: c.experience,
        );
      }
      if (r is InvalidProfile) {
        throw StateError('${c.key}: profilo non valido ${r.errors}');
      }
    }
    return out;
  }
}

/// Conteggi per criterio: piani con almeno un difetto e difetti totali.
Map<String, Map<String, int>> summarize(Map<String, List<Finding>> judged) {
  final out = {
    for (final k in criteria.keys) k: {'plans': 0, 'findings': 0},
  };
  for (final fs in judged.values) {
    final byCrit = <String, int>{};
    for (final f in fs) {
      byCrit.update(f.criterion, (n) => n + 1, ifAbsent: () => 1);
    }
    for (final e in byCrit.entries) {
      out[e.key]!['plans'] = out[e.key]!['plans']! + 1;
      out[e.key]!['findings'] = out[e.key]!['findings']! + e.value;
    }
  }
  return out;
}
