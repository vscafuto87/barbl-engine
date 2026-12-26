/// Matrice del giudice: ogni profilo che l'onboarding può scrivere (come
/// `profile_matrix_test.dart`) per più semi di variante, giudicato con
/// [judgePlan]. Lo usano il test di regressione e `tool/plan_judge.dart`.
library;

import 'dart:convert';
import 'dart:io';

import 'package:barbl_engine/barbl_engine.dart';
import 'package:barbl_engine/src/bundle/bundle_builder.dart';
import 'package:json_schema/json_schema.dart';
import 'package:yaml/yaml.dart';

import 'plan_judge.dart';
import 'wide_profiles.dart';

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

  /// Difetti di un piano generato da [profile].
  List<Finding> judge(
    Map<String, Object?> plan,
    Map<String, Object?> profile,
  ) => judgePlan(
    plan,
    kb,
    equipment: {
      for (final e in (profile['gym']! as Map)['equipment'] as List) '$e',
    },
    experience: profile['experience']! as String,
    profile: profile,
  );

  /// I profili larghi, giudicati più a fondo: oltre ai criteri del piano, lo
  /// schema del contratto (se c'è [schema]), il determinismo e, con
  /// un'enfasi, il confronto con lo stesso profilo senza enfasi. I non
  /// coperti vanno in [notCovered].
  Map<String, List<Finding>> judgeWide(
    Iterable<WideCase> cases, {
    JsonSchema? schema,
    List<String>? notCovered,
  }) {
    final out = <String, List<Finding>>{};
    for (final c in cases) {
      final r = generatePlan(c.profile, kb);
      if (r is InvalidProfile) {
        throw StateError('${c.key}: profilo non valido ${r.errors}');
      }
      if (r is! Generated) {
        notCovered?.add(c.key);
        continue;
      }
      final found = judge(r.plan, c.profile);
      final json = jsonEncode(r.plan);
      final again = generatePlan(c.profile, kb);
      if (again is! Generated || jsonEncode(again.plan) != json) {
        found.add(const Finding('not_deterministic', 'secondo giro diverso'));
      }
      if (schema != null) {
        final checked = schema.validate(jsonDecode(json));
        for (final e in checked.errors) {
          found.add(Finding('contract_invalid', '$e'));
        }
      }
      final emphasis = c.profile['emphasis'] as List?;
      if (emphasis != null) {
        final plain = generatePlan({...c.profile}..remove('emphasis'), kb);
        if (plain is Generated) {
          found.addAll(_emphasisLoss(r.plan, plain.plan, emphasis));
        }
      }
      out[c.key] = found;
    }
    return out;
  }

  Iterable<Finding> _emphasisLoss(
    Map<String, Object?> plan,
    Map<String, Object?> plain,
    List<Object?> emphasis,
  ) sync* {
    final a = weekSets(plan, kb);
    final b = weekSets(plain, kb);
    for (final district in emphasis) {
      final muscles = kb.emphases[district]!.muscles;
      double sum(Map<String, double> of) =>
          muscles.fold(0, (n, m) => n + (of[m] ?? 0));
      if (sum(a) < sum(b) - 1e-9) {
        yield Finding('emphasis_loss', '$district ${sum(b)} → ${sum(a)}');
      }
    }
  }

  /// Piani giudicati: chiave del profilo → difetti; i profili non coperti
  /// non compaiono e vanno in [notCovered].
  Map<String, List<Finding>> judgeAll([
    List<Combo>? combos,
    List<String>? notCovered,
  ]) {
    final out = <String, List<Finding>>{};
    for (final c in combos ?? allCombos()) {
      final r = generatePlan(profile(c), kb);
      if (r is Generated) {
        out[c.key] = judge(r.plan, profile(c));
      }
      if (r is NotCovered) notCovered?.add('${c.key}: ${r.detail}');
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

/// Serie frazionarie della settimana 1 per muscolo.
Map<String, double> weekSets(Map<String, Object?> plan, KnowledgeBase kb) {
  final out = <String, double>{};
  for (final s in plan['sessions']! as List) {
    for (final b in (s as Map)['blocks'] as List) {
      for (final e in (b as Map)['exercises'] as List) {
        final muscles = (e as Map)['muscles'] as List;
        for (final (i, m) in muscles.indexed) {
          final w = i == 0 ? kb.primaryWeight : kb.secondaryWeight;
          out['$m'] = (out['$m'] ?? 0) + (e['sets'] as int) * w;
        }
      }
    }
  }
  return out;
}

/// Schema del piano del contratto.
JsonSchema planSchema(String kbDir) => JsonSchema.create(
  jsonDecode(File('$kbDir/contract/plan.schema.json').readAsStringSync()),
);

/// Semi che danno sedute con esercizi uguali: per ogni profilo senza seme,
/// quanti piani diversi danno i semi della matrice.
int distinctBySeed(JudgeRun run, Combo base) => {
  for (final s in seeds)
    if (generatePlan(
          run.profile(
            Combo(
              base.days,
              base.duration,
              base.goal,
              base.gym,
              base.experience,
              s,
            ),
          ),
          run.kb,
        )
        case Generated(:final plan))
      [
        for (final x in plan['sessions']! as List)
          for (final b in (x as Map)['blocks'] as List)
            for (final e in (b as Map)['exercises'] as List)
              (e as Map)['exerciseId'],
      ].join(','),
}.length;

/// I difetti di [criterion] nei piani dei profili la cui chiave comincia con
/// [prefix].
List<String> findingsOf(JudgeRun run, String prefix, String criterion) => [
  for (final c in allCombos())
    if (c.key.startsWith(prefix))
      for (final f in run.judge(
        jsonDecode(
          jsonEncode((generatePlan(run.profile(c), run.kb) as Generated).plan),
        ) as Map<String, Object?>,
        run.profile(c),
      ))
        if (f.criterion == criterion) '${c.key} ${f.detail}',
];
