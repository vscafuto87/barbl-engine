/// Controlli nati dal terzo parere cieco di un coach (48 piani della KB
/// 0.72.0, KB 0.73.0). Le soglie sono scritte qui e non lette dalla KB, così un
/// errore di là si vede.
library;

import 'package:barbl_engine/barbl_engine.dart';

import 'plan_judge.dart';

/// Chi comincia: serie ed esercizi di una seduta oltre i quali il tempo in più
/// è diventato solo volume.
const int noviceSessionSets = 22;
const int noviceSessionExercises = 7;

/// Minimo della fascia di chi comincia (P-VOL-NOVICE).
const double noviceBandMin = 8;

/// Minimo della fascia di [muscle] per il giudice: al più [noviceBandMin] per
/// chi comincia, anche con una KB che non lo dice.
double? bandMinOf(
  KnowledgeBase kb,
  String muscle,
  String? goal,
  Object? experience,
) {
  final min = kb.weeklyVolumeMinFor(muscle, goal);
  return experience == 'under_6_months' && min != null && min > noviceBandMin
      ? noviceBandMin
      : min;
}

/// Forza: sedute a settimana per lo squat e per lo stacco e le sue varianti.
const int strengthLiftSessions = 2;
const int strengthLiftSetsTwoDays = 4;

/// Fino a questa durata la settimana non ha posto per ogni alzata due volte.
const int shortSession = 45;

/// Recupero oltre il quale con i manubri si aspetta e basta.
const int dumbbellRestMax = 180;

/// Deltoide posteriore coperto, per i riempitivi.
const double rearDeltsCovered = 5;

/// Serie di rematore a settimana con una sola tirata verticale.
const int manyRows = 7;

/// Muscoli che la settimana copre prima di trapezio, avambracci, abduttori e
/// adduttori.
const List<String> _firstMuscles = [
  'chest',
  'back',
  'biceps',
  'triceps',
  'calves',
  'hamstrings',
  'side_delts',
];

/// Esercizi inclinati per il petto alto.
const Set<String> _inclinePush = {
  'incline_barbell_bench_press',
  'incline_dumbbell_press',
  'incline_machine_press',
  'smith_machine_incline_press',
  'incline_dumbbell_fly',
  'low_to_high_cable_fly',
  'landmine_press',
};

/// Camminando si lascia la stazione.
const Set<String> _walking = {'dumbbell_walking_lunge'};

/// Bilanciere o multipower con i dischi: due esercizi vogliono due carichi.
bool _loadedBar(KbExercise x) =>
    x.equipment == 'barbell' || x.equipment == 'smith_machine';

List<Finding> judgeAsThirdCoach(
  Map<String, Object?> plan,
  KnowledgeBase kb,
  Map<String, Object?> profileJson,
) {
  final out = <Finding>[];
  void add(String c, String d) => out.add(Finding(c, d));
  final profile = (readProfile(profileJson) as ProfileOk).profile;
  final beginner = profile.experience == 'under_6_months';
  final middle = profile.experience == '6_months_2_years';
  final strength = profile.goal == 'strength';
  final free = !profile.hasLimitations;
  final days = profile.daysPerWeek;
  bool can(String id) =>
      kb.exercises[id]!.requires.every(profile.equipment.contains) &&
      !profile.excludedExercises.contains(id);
  final barbell = {'barbell', 'rack'}.every(profile.equipment.contains);

  final sessions = [
    for (final s in plan['sessions']! as List)
      (
        id: '${(s as Map)['id']}',
        row: [
          for (final (n, b) in (s['blocks'] as List).indexed)
            for (final e in (b as Map)['exercises'] as List)
              if ((e as Map)['optional'] != true &&
                  kb.exercises[e['exerciseId']] != null)
                (x: kb.exercises[e['exerciseId']]!, e: e, b: n),
        ],
      ),
  ];
  final week = <String, double>{};
  final direct = <String, int>{};
  final setsOf = <String, int>{};
  final sessionsOf = <String, Set<String>>{};
  final ids = <String>[];
  final fillers = <String>[];
  var quadSessions = 0, gobletFirst = 0;

  for (final (:id, :row) in sessions) {
    var sets = 0;
    KbExercise? firstQuad;
    int? lateral;
    for (final (:x, :e, :b) in row) {
      final n = e['sets'] as int;
      sets += n;
      ids.add(x.id);
      for (final (i, m) in (e['muscles'] as List).indexed) {
        week['$m'] =
            (week['$m'] ?? 0) +
            n * (i == 0 ? kb.primaryWeight : kb.secondaryWeight);
      }
      if (x.isIsolation) {
        direct[x.primaryMuscle] = (direct[x.primaryMuscle] ?? 0) + n;
      }
      setsOf[x.pattern] = (setsOf[x.pattern] ?? 0) + n;
      (sessionsOf[x.pattern] ??= {}).add(id);
      if ({'squat', 'lunge'}.contains(x.pattern)) firstQuad ??= x;
      if ({'traps', 'forearms', 'adductors'}.contains(x.primaryMuscle) ||
          x.pattern == 'hip_abduction') {
        fillers.add('$id: ${x.id}');
      }
      if (x.pattern == 'lateral_raise') lateral ??= b;
      if (x.pattern == 'vertical_push' && lateral != null && lateral < b) {
        add('lateral_before_press', '$id: ${x.id} dopo le alzate laterali');
      }
      if (strength &&
          x.equipment == 'dumbbell' &&
          (e['restSeconds'] as int? ?? 0) > dumbbellRestMax) {
        add('dumbbell_long_rest', '$id: ${x.id} ${e['restSeconds']} s');
      }
    }
    for (var i = 1; i < row.length; i++) {
      final a = row[i - 1], c = row[i];
      if (a.b != c.b) continue;
      if (_loadedBar(a.x) && a.x.equipment == c.x.equipment) {
        add('superset_reload', '$id: ${a.x.id} + ${c.x.id}');
      }
      for (final (one, other) in [(a.x, c.x), (c.x, a.x)]) {
        if (_walking.contains(one.id) &&
            other.requires.any((r) => r != 'dumbbells')) {
          add('superset_walking', '$id: ${one.id} + ${other.id}');
        }
      }
    }
    if (firstQuad != null) {
      quadSessions++;
      if (firstQuad.id == 'goblet_squat') gobletFirst++;
      if (middle && free && barbell && firstQuad.id == 'goblet_squat') {
        add('goblet_with_barbell', id);
      }
    }
    if (beginner &&
        (sets > noviceSessionSets || row.length > noviceSessionExercises)) {
      add('novice_volume', '$id: $sets serie, ${row.length} esercizi');
    }
  }

  if (middle && free && quadSessions > 0 && gobletFirst == quadSessions) {
    add('goblet_only', '$quadSessions sedute');
  }
  if (!strength && free) {
    final none = [
      for (final m in ['biceps', 'triceps'])
        if ((direct[m] ?? 0) == 0) m,
    ];
    if (none.isNotEmpty) add('no_direct_arms', none.join(', '));
  }
  if (profile.emphasis.isEmpty && fillers.isNotEmpty) {
    final low = [
      for (final m in _firstMuscles)
        if ((week[m] ?? 0) + 1e-9 <
            (bandMinOf(kb, m, profile.goal, profile.experience) ?? 0))
          m,
      if ((week['rear_delts'] ?? 0) < rearDeltsCovered) 'rear_delts',
    ];
    if (low.isNotEmpty) {
      for (final f in fillers) {
        add('minor_filler', '$f, sotto: ${low.join(' ')}');
      }
    }
  }
  if (free) {
    final rows = sessionsOf['horizontal_pull']?.length ?? 0;
    // Tre rematori tutti diversi allenano punti diversi del dorso; chi comincia
    // li ripete apposta (P-BEGINNER-REPEAT).
    final rowIds = [
      for (final i in ids)
        if (kb.exercises[i]!.pattern == 'horizontal_pull') i,
    ];
    if (!beginner &&
        rowIds.toSet().length < rowIds.length &&
        !can('lat_pulldown') &&
        !can('pull_up') &&
        can('dumbbell_pullover') &&
        rows >= 3 &&
        !sessionsOf.containsKey('vertical_pull') &&
        !sessionsOf.containsKey('shoulder_extension')) {
      add('no_lat_work', '$rows sedute di soli rematori, uno ripetuto');
    }
    if (can('lat_pulldown') &&
        days >= 4 &&
        (sessionsOf['vertical_pull']?.length ?? 0) +
                (sessionsOf['shoulder_extension']?.length ?? 0) <
            2 &&
        (setsOf['horizontal_pull'] ?? 0) >= manyRows) {
      add('vertical_pull_once', '${setsOf['horizontal_pull']} di rematore');
    }
    final presses = ids
        .where((i) => kb.exercises[i]!.pattern == 'horizontal_push')
        .length;
    if (!beginner &&
        !strength &&
        presses >= 2 &&
        _inclinePush.any(can) &&
        !ids.any(_inclinePush.contains)) {
      add('no_incline', '$presses spinte, nessuna inclinata');
    }
  }
  if (strength && free) {
    for (final (name, patterns) in [
      ('squat', ['squat', 'lunge']),
      ('cerniera', ['hinge']),
    ]) {
      final n = {for (final p in patterns) ...?sessionsOf[p]}.length;
      final sets = patterns.fold(0, (a, p) => a + (setsOf[p] ?? 0));
      // In 45 minuti non c'è posto per tutto: con 2 giorni una volta ciascuna, con
      // 3 giorni due squat e uno stacco.
      if (profile.sessionDurationMin <= shortSession &&
          (days == 2 || days == 3 && name == 'cerniera')) {
        continue;
      }
      if (days == 2
          ? sets < strengthLiftSetsTwoDays
          : n < strengthLiftSessions) {
        add('strength_lift_once', '$name: $n sedute, $sets serie');
      }
    }
    if (beginner && !barbell) {
      final light = [
        for (final s in sessions)
          for (final r in s.row)
            if (r.x.isCompound &&
                r.x.id != 'goblet_squat' &&
                ((r.e['reps'] as Map)['min'] as int) < dumbbellStrengthMin)
              r,
      ];
      if (light.isEmpty) add('novice_strength_light', 'tutto a 8 o più');
    }
  }
  return out;
}

/// Ripetizioni minime oltre le quali un'alzata non è più per la forza.
const int dumbbellStrengthMin = 8;
