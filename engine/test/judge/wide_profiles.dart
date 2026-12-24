/// Profili larghi: ogni campo che l'onboarding, il Profilo e il percorso di
/// fine ciclo possono scrivere (enfasi, zone protette, esclusi, carichi noti,
/// giorni scelti, sbarra e parallele, manubri, attrezzatura a scelta, ciclo
/// precedente, seme), combinati con un disegno di copertura a coppie o a terne
/// e con un fuzz a seme fisso.
library;

import 'package:barbl_engine/barbl_engine.dart';
import 'package:barbl_engine/src/contract/profile.dart'
    show protectedAreaValues;

import 'covering.dart';
import 'judge_matrix.dart';

/// Attrezzature oltre alle tre palestre dell'app: con e senza sbarra e
/// parallele, e combinazioni parziali che un profilo può contenere.
const Map<String, (String, List<String>)> wideGyms = {
  'full': (
    'full',
    [
      'barbell', 'rack', 'bench', 'dumbbells', 'machines', 'cables', //
      'smith_machine', 'pull_up_bar', 'dip_station',
    ],
  ),
  'full_no_bars': (
    'full',
    [
      'barbell', 'rack', 'bench', 'dumbbells', 'machines', 'cables', //
      'smith_machine',
    ],
  ),
  'home': ('home', ['barbell', 'rack', 'bench', 'dumbbells']),
  'home_bar': (
    'home',
    [
      'barbell', 'rack', 'bench', 'dumbbells', 'pull_up_bar', //
    ],
  ),
  'home_bars': (
    'home',
    [
      'barbell', 'rack', 'bench', 'dumbbells', 'pull_up_bar', 'dip_station', //
    ],
  ),
  'dumbbells': ('dumbbells', ['dumbbells', 'bench']),
  'dumbbells_bar': ('dumbbells', ['dumbbells', 'bench', 'pull_up_bar']),
  'machines_only': ('full', ['machines', 'cables', 'bench', 'dumbbells']),
  'no_machines': (
    'full',
    [
      'barbell', 'rack', 'bench', 'dumbbells', 'cables', 'pull_up_bar', //
    ],
  ),
};

const Map<String, List<String>> wideEmphasis = {
  'none': [],
  'shoulders': ['shoulders'],
  'glutes_hamstrings': ['glutes_hamstrings'],
  'arms': ['arms'],
  'quadriceps': ['quadriceps'],
  'chest': ['chest'],
  'back': ['back'],
  'arms+chest': ['arms', 'chest'],
  'glutes+quads': ['glutes_hamstrings', 'quadriceps'],
  'back+shoulders': ['back', 'shoulders'],
};

/// Esclusi: nessuno, pochi comuni, un pattern intero, molti (fino a 60).
const List<String> wideExcluded = ['none', 'common', 'pattern', 'many'];
const List<String> wideLoads = ['none', 'typical', 'unknown', 'light', 'heavy'];
const List<String> wideWeekdays = ['none', 'consecutive', 'spread', 'weekend'];
const List<String> wideDumbbells = ['default', 'light', 'coarse'];
const List<String> widePrevious = ['none', 'keep', 'avoid', 'mixed'];
const List<int?> wideSeeds = [null, 1, 7, 123456, 0x7fffffff];
const List<int> _allDays = [2, 3, 4, 5, 6];

const List<String> _week = ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'];

final List<List<String>> _areas = [
  const [],
  for (final a in protectedAreaValues) [a],
  const ['knee', 'lower_back'],
  const ['shoulder', 'elbow'],
];

/// Fattori del disegno, nell'ordine degli indici di riga.
final List<int> wideLevels = [
  _allDays.length,
  durations.length,
  goals.length,
  wideGyms.length,
  experiences.length,
  wideEmphasis.length,
  _areas.length,
  wideExcluded.length,
  wideLoads.length,
  wideWeekdays.length,
  wideDumbbells.length,
  widePrevious.length,
  wideSeeds.length,
];

/// 6 giorni solo per chi si allena da più di 2 anni e mai con la forma
/// generale: gli altri profili non li scrive l'onboarding.
bool wideAllowed(List<int?> row) {
  if (row[0] != null && _allDays[row[0]!] == 6) {
    if (row[4] != null && experiences[row[4]!] != 'over_2_years') return false;
    if (row[2] != null && goals[row[2]!] == 'general_fitness') return false;
  }
  return true;
}

class WideCase {
  const WideCase(this.key, this.profile);
  final String key;
  final Map<String, Object?> profile;
}

WideCase wideCase(Row row, KnowledgeBase kb) {
  final gymKey = wideGyms.keys.elementAt(row[3]);
  final emphasisKey = wideEmphasis.keys.elementAt(row[5]);
  final areas = _areas[row[6]];
  final key = [
    '${_allDays[row[0]]}d',
    '${durations[row[1]]}min',
    goals[row[2]],
    gymKey,
    experiences[row[4]],
    'enf:$emphasisKey',
    'zone:${areas.isEmpty ? 'none' : areas.join('+')}',
    'escl:${wideExcluded[row[7]]}',
    'kg:${wideLoads[row[8]]}',
    'gg:${wideWeekdays[row[9]]}',
    'man:${wideDumbbells[row[10]]}',
    'prec:${widePrevious[row[11]]}',
    's${wideSeeds[row[12]] ?? '-'}',
  ].join(' ');
  return WideCase(
    key,
    wideProfile(
      days: _allDays[row[0]],
      duration: durations[row[1]],
      goal: goals[row[2]],
      gym: wideGyms[gymKey]!,
      experience: experiences[row[4]],
      emphasis: wideEmphasis[emphasisKey]!,
      areas: areas,
      excluded: _excluded(wideExcluded[row[7]], kb),
      loads: _loads(wideLoads[row[8]]),
      weekdays: _weekdays(wideWeekdays[row[9]], _allDays[row[0]]),
      dumbbells: _dumbbells(wideDumbbells[row[10]]),
      previous: _previous(widePrevious[row[11]], kb),
      seed: wideSeeds[row[12]],
    ),
  );
}

/// Profilo del contratto con i soli campi non vuoti.
Map<String, Object?> wideProfile({
  required int days,
  required int duration,
  required String goal,
  required (String, List<String>) gym,
  required String experience,
  List<String> emphasis = const [],
  List<String> areas = const [],
  List<String> excluded = const [],
  List<Map<String, Object?>> loads = const [],
  List<String> weekdays = const [],
  List<num>? dumbbells,
  Map<String, List<String>>? previous,
  int? seed,
}) => {
  'schemaVersion': '1.10',
  'goal': goal,
  'gym': {
    'type': gym.$1,
    'equipment': gym.$2,
    'barKg': 20,
    'platesKg': [25, 20, 15, 10, 5, 2.5, 1.25],
    'dumbbellsKg': ?dumbbells,
  },
  'daysPerWeek': days,
  'sessionDurationMin': duration,
  'experience': experience,
  'knownLoads': loads,
  if (emphasis.isNotEmpty) 'emphasis': emphasis,
  if (areas.isNotEmpty) 'protectedAreas': areas,
  if (excluded.isNotEmpty) 'excludedExercises': excluded,
  if (weekdays.isNotEmpty) 'weekdays': weekdays,
  'previousCycle': ?previous,
  'variantSeed': ?seed,
};

List<String> _excluded(String kind, KnowledgeBase kb) => switch (kind) {
  'common' => const [
    'barbell_bench_press',
    'squat',
    'lat_pulldown',
    'goblet_squat',
    'leg_extension',
    'dumbbell_row',
  ],
  'pattern' => [
    for (final x in kb.exercises.values)
      if (x.pattern == 'lunge' || x.pattern == 'vertical_push') x.id,
  ],
  // Uno sì e due no, in ordine di id: un profilo che ha escluso di tutto.
  'many' => [
    for (final (i, id) in (kb.exercises.keys.toList()..sort()).indexed)
      if (i % 3 == 0) id,
  ].take(60).toList(),
  _ => const [],
};

List<Map<String, Object?>> _loads(String kind) => switch (kind) {
  'typical' => const [
    {'exerciseId': 'barbell_bench_press', 'kg': 80, 'reps': 8},
    {'exerciseId': 'squat', 'kg': 100, 'reps': 6},
    {'exerciseId': 'dumbbell_row', 'kg': 32, 'reps': 10},
    {'exerciseId': 'military_press', 'kg': 47.5, 'reps': 7},
  ],
  'unknown' => const [
    {'exerciseId': 'barbell_bench_press', 'kg': null, 'reps': null},
    {'exerciseId': 'squat', 'kg': null, 'reps': null},
  ],
  'light' => const [
    {'exerciseId': 'barbell_bench_press', 'kg': 20, 'reps': 5},
    {'exerciseId': 'dumbbell_row', 'kg': 4, 'reps': 12},
    {'exerciseId': 'squat', 'kg': 25, 'reps': 8},
  ],
  'heavy' => const [
    {'exerciseId': 'barbell_bench_press', 'kg': 180, 'reps': 1},
    {'exerciseId': 'dumbbell_row', 'kg': 60, 'reps': 12},
    {'exerciseId': 'squat', 'kg': 260, 'reps': 2},
    {'exerciseId': 'barbell_row', 'kg': 120, 'reps': 12},
  ],
  _ => const [],
};

List<String> _weekdays(String kind, int n) {
  switch (kind) {
    case 'consecutive':
      return _week.sublist(0, n);
    case 'spread':
      final days = <int>{for (var i = 0; i < n; i++) i * 7 ~/ n};
      return [for (final d in days) _week[d]];
    case 'weekend':
      return _week.sublist(7 - n);
  }
  return const [];
}

List<num>? _dumbbells(String kind) => switch (kind) {
  'light' => const [1, 2, 3, 4, 5, 6, 8, 10],
  'coarse' => const [5, 10, 15, 20, 25, 30, 40],
  _ => null,
};

Map<String, List<String>>? _previous(String kind, KnowledgeBase kb) {
  const compounds = [
    'barbell_bench_press',
    'squat',
    'romanian_deadlift',
    'lat_pulldown',
    'seated_cable_row',
    'incline_dumbbell_press',
  ];
  const isolations = [
    'leg_extension',
    'cable_curl',
    'dumbbell_lateral_raise',
    'seated_leg_curl',
    'dumbbell_calf_raise',
  ];
  return switch (kind) {
    'keep' => {'keep': compounds, 'avoid': const <String>[]},
    'avoid' => {
      'keep': const <String>[],
      'avoid': [...compounds, ...isolations],
    },
    'mixed' => {
      'keep': [...compounds.take(3), ...isolations.take(2)],
      'avoid': [...compounds.skip(3), ...isolations.skip(2)],
    },
    _ => null,
  };
}

/// I casi del disegno di copertura a [t] vie.
List<WideCase> coveringCases(KnowledgeBase kb, int t) => [
  for (final row in coveringRows(wideLevels, t, wideAllowed)) wideCase(row, kb),
];

/// [count] profili a caso dal seme [seed]: ogni campo libero, anche valori che
/// il disegno non elenca (esclusi, carichi, manubri e giorni qualsiasi).
List<WideCase> fuzzCases(
  KnowledgeBase kb, {
  required int seed,
  required int count,
}) {
  final rng = Prng(seed);
  final ids = kb.exercises.keys.toList()..sort();
  List<T> some<T>(List<T> of, int max) {
    final n = rng.next(max + 1);
    final out = <T>{};
    for (var i = 0; i < n; i++) {
      out.add(rng.pick(of));
    }
    return out.toList();
  }

  final out = <WideCase>[];
  for (var i = 0; i < count; i++) {
    final experience = rng.pick(experiences);
    final goal = rng.pick(goals);
    final days = rng.pick([
      2, 3, 4, 5, //
      if (experience == 'over_2_years' && goal != 'general_fitness') 6,
    ]);
    final gymKey = rng.pick(wideGyms.keys.toList());
    final weekdays = <int>{};
    if (rng.chance(40)) {
      while (weekdays.length < days) {
        weekdays.add(rng.next(7));
      }
    }
    final avoid = rng.chance(25) ? some(ids, 20) : const <String>[];
    final keep = rng.chance(25)
        ? [
            for (final k in some(ids, 12))
              if (!avoid.contains(k)) k,
          ]
        : const <String>[];
    out.add(
      WideCase(
        'fuzz $seed#$i ${days}d $goal $gymKey $experience',
        wideProfile(
          days: days,
          duration: rng.pick(durations),
          goal: goal,
          gym: wideGyms[gymKey]!,
          experience: experience,
          emphasis: rng.chance(40)
              ? rng.pick(wideEmphasis.values.toList())
              : const [],
          areas: rng.chance(30) ? some(protectedAreaValues, 3) : const [],
          excluded: rng.chance(35) ? some(ids, 40) : const [],
          loads: [
            for (final id in rng.chance(50) ? some(ids, 8) : const <String>[])
              {
                'exerciseId': id,
                'kg': rng.chance(20) ? null : 2.5 * (1 + rng.next(60)),
                'reps': null,
              },
            if (rng.chance(50))
              {
                'exerciseId': '',
                'kg': 2.5 * (4 + rng.next(60)),
                'reps': 1 + rng.next(12),
              },
          ],
          weekdays: [
            for (var d = 0; d < 7; d++)
              if (weekdays.contains(d)) _week[d],
          ],
          dumbbells: rng.chance(30)
              ? _dumbbells(rng.pick(wideDumbbells))
              : null,
          previous: keep.isEmpty && avoid.isEmpty
              ? null
              : {'keep': keep, 'avoid': avoid},
          seed: rng.chance(60) ? rng.next(0x7fffffff) : null,
        ),
      ),
    );
  }
  // I carichi con le ripetizioni vanno sugli esercizi che l'app chiede.
  const asked = [
    'barbell_bench_press', 'squat', 'dumbbell_row', 'military_press', //
    'barbell_row',
  ];
  for (final (i, c) in out.indexed) {
    final loads = c.profile['knownLoads']! as List;
    final taken = {for (final l in loads) (l as Map)['exerciseId']};
    loads.removeWhere((l) {
      final m = l as Map;
      if (m['exerciseId'] != '') return false;
      final id = asked[i % asked.length];
      if (taken.contains(id)) return true;
      m['exerciseId'] = id;
      return false;
    });
  }
  return out;
}
