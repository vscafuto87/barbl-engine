/// Il giudice deve accorgersi dei difetti: ogni prova rovina un piano buono in
/// un modo e controlla che il criterio giusto lo dica. Senza queste prove uno
/// zero nella baseline potrebbe voler dire solo che il controllo non guarda.
library;

import 'dart:convert';

import 'package:barbl_engine/barbl_engine.dart';
import 'package:test/test.dart';

import 'covering.dart';
import 'judge_matrix.dart';
import 'plan_judge.dart';
import 'scorecard.dart';
import 'wide_profiles.dart';

typedef Json = Map<String, Object?>;

void main() {
  final run = JudgeRun.load('../kb');
  final schema = planSchema('../kb');

  Json profile({
    int days = 4,
    int duration = 75,
    String goal = 'muscle_gain',
    String experience = 'over_2_years',
    String gym = 'full',
    List<String> excluded = const [],
  }) => wideProfile(
    days: days,
    duration: duration,
    goal: goal,
    gym: wideGyms[gym]!,
    experience: experience,
    excluded: excluded,
    loads: const [
      {'exerciseId': 'barbell_bench_press', 'kg': 100, 'reps': 6},
    ],
  );

  Json planOf(Json p) =>
      jsonDecode(jsonEncode((generatePlan(p, run.kb) as Generated).plan))
          as Json;

  List<Json> sessions(Json plan) => [
    for (final s in plan['sessions']! as List) s as Json,
  ];
  List<Json> exercises(Json session) => [
    for (final b in session['blocks']! as List)
      for (final e in (b as Map)['exercises'] as List) e as Json,
  ];
  Json first(Json plan) => exercises(sessions(plan).first).first;
  Json find(Json plan, bool Function(Json) test) =>
      [for (final s in sessions(plan)) ...exercises(s)].firstWhere(test);
  void become(Map<Object?, Object?> e, String id) {
    final x = run.kb.exercises[id]!;
    e
      ..['exerciseId'] = id
      ..['name'] = {'it': x.nameIt, 'en': x.nameEn}
      ..['muscles'] = [x.primaryMuscle, ...x.secondaryMuscles]
      ..['equipment'] = x.equipment;
  }

  List<Json> all(Json plan) => [
    for (final s in sessions(plan)) ...exercises(s),
  ];
  void reps(Json e, int min, int max) => e['reps'] = {'min': min, 'max': max};
  bool isolated(Json e) =>
      e['optional'] != true && run.kb.exercises[e['exerciseId']]!.isIsolation;
  String pattern(Json e) => run.kb.exercises[e['exerciseId']]!.pattern;
  bool quads(Json e) => {'squat', 'lunge'}.contains(pattern(e));
  List<Json> superset(Json plan) => [
    for (final s in sessions(plan))
      for (final b in s['blocks']! as List)
        if ((b as Map)['type'] == 'superset')
          [for (final e in b['exercises'] as List) e as Json],
  ].first;

  final mutations = <String, (Json, void Function(Json))>{
    'duration_over': (
      profile(),
      (p) => sessions(p).first['estimatedDurationMin'] = 95,
    ),
    'duration_mismatch': (
      profile(),
      (p) => sessions(p).first['estimatedDurationMin'] = 30,
    ),
    'duplicate_in_session': (
      profile(),
      (p) {
        final all = exercises(sessions(p).first);
        become(all[1], all[0]['exerciseId']! as String);
      },
    ),
    'equipment_missing': (
      profile(gym: 'dumbbells'),
      (p) => become(first(p), 'barbell_bench_press'),
    ),
    'excluded_used': (
      profile(excluded: ['machine_chest_press']),
      (p) => become(first(p), 'machine_chest_press'),
    ),
    'kb_mismatch': (profile(), (p) => first(p)['muscles'] = ['calves']),
    'alternative_invalid': (
      profile(),
      (p) => become(
        (first(p)['alternatives']! as List).first as Map,
        first(p)['exerciseId']! as String,
      ),
    ),
    'reps_unsuitable': (
      profile(),
      (p) {
        become(first(p), 'deadlift');
        first(p)['reps'] = {'min': 15, 'max': 20};
      },
    ),
    'sets_out_of_range': (profile(), (p) => first(p)['sets'] = 9),
    'unsafe_technique': (
      profile(),
      (p) {
        become(first(p), 'squat');
        first(p)['lastSet'] = 'failure';
      },
    ),
    'warmup_missing': (profile(), (p) => first(p)['warmup'] = false),
    'rir_invalid': (
      profile(),
      (p) =>
          (((p['mesocycle']! as Map)['weeks'] as List)[1] as Map)['rirTarget'] =
              5,
    ),
    'schedule_invalid': (
      profile(),
      (p) => ((p['schedule']! as List).first as Map)['day'] =
          ((p['schedule']! as List).last as Map)['day'],
    ),
    'load_invalid': (
      profile(),
      (p) => find(p, (e) => e['askLoad'] == true)['initialLoad'] = {
        'kg': 500,
        'source': 'estimate',
      },
    ),
    'rationale_invalid': (profile(), (p) => (p['rationales']! as List).clear()),
    'superset_same_primary': (
      profile(),
      (p) {
        final blocks = sessions(p).first['blocks']! as List;
        final two = [
          for (final id in ['cable_curl', 'dumbbell_curl'])
            {...first(p), 'exerciseId': id},
        ];
        for (final e in two) {
          become(e, e['exerciseId']! as String);
        }
        blocks.add({
          'type': 'superset',
          'label': 'Z',
          'restSeconds': 60,
          'exercises': two,
        });
      },
    ),
    'beginner_too_technical': (
      profile(experience: 'under_6_months'),
      (p) => become(first(p), 'front_squat'),
    ),
    'volume_below_band': (
      profile(),
      (p) {
        for (final s in sessions(p)) {
          for (final e in exercises(s)) {
            e['sets'] = 1;
          }
        }
      },
    ),
    'isolation_before_compound': (
      profile(),
      (p) {
        for (final s in sessions(p)) {
          s['blocks'] = (s['blocks']! as List).reversed.toList();
        }
      },
    ),
    'push_pull_imbalance': (
      profile(),
      (p) {
        for (final s in sessions(p)) {
          for (final e in exercises(s)) {
            if (run.kb.exercises[e['exerciseId']]!.pattern.endsWith('_pull')) {
              e['sets'] = 1;
            }
          }
        }
      },
    ),
    'superset_awkward': (
      profile(experience: 'under_6_months', duration: 45),
      (p) {
        for (final s in sessions(p)) {
          for (final b in s['blocks']! as List) {
            if ((b as Map)['type'] != 'superset') continue;
            become((b['exercises'] as List).last as Map, 'dumbbell_wrist_curl');
          }
        }
      },
    ),
    'near_duplicate_in_session': (
      profile(),
      (p) {
        final all = exercises(sessions(p).first);
        become(all[1], 'cable_lateral_raise');
        become(all[2], 'dumbbell_lateral_raise');
      },
    ),
    'secondary_first': (
      profile(),
      (p) {
        final days = p['schedule']! as List;
        final ids = [for (final d in days) (d as Map)['sessionId']];
        for (var i = 0; i < days.length; i++) {
          (days[i] as Map)['sessionId'] = ids[(i + 2) % ids.length];
        }
      },
    ),
    'beginner_uncommon': (
      profile(experience: 'under_6_months'),
      (p) => become(
        find(p, (e) => (e['muscles']! as List).first == 'biceps'),
        'zottman_curl',
      ),
    ),
    'muscle_absent': (
      profile(),
      (p) {
        for (final s in sessions(p)) {
          for (final e in exercises(s)) {
            if ((e['muscles']! as List).first == 'calves') {
              become(e, 'cable_curl');
            }
          }
        }
      },
    ),
    'rationale_conflict': (
      profile(),
      (p) => first(p)['rules'] = ['TIME-EXTEND', 'EMPHASIS-NO-ROOM'],
    ),
    'unregulated_load': (
      profile(),
      (p) => become(
        find(p, (e) => '${e['exerciseId']}'.contains('leg_curl')),
        'nordic_curl',
      ),
    ),
    'main_lift_behind': (
      profile(goal: 'strength'),
      (p) {
        for (final s in sessions(p)) {
          for (final e in exercises(s)) {
            if ((e['muscles']! as List).first == 'back' &&
                '${e['reps']}'.contains('6')) {
              e['sets'] = 6;
            }
          }
        }
      },
    ),
    'strength_muscle_low': (
      profile(goal: 'strength'),
      (p) {
        for (final s in sessions(p)) {
          for (final e in exercises(s)) {
            if (((e['muscles']! as List).cast<String>()).contains('back')) {
              become(e, 'cable_curl');
            }
          }
        }
      },
    ),
    'no_alternatives': (profile(), (p) => first(p)['alternatives'] = <Json>[]),
    'strength_session_volume': (
      profile(goal: 'strength'),
      (p) => find(p, (e) => '${e['exerciseId']}'.contains('row'))['sets'] = 13,
    ),
    'axial_session': (
      profile(goal: 'strength'),
      (p) => find(p, (e) => e['exerciseId'] == 'deadlift')['sets'] = 10,
    ),
    // Il parere del coach (KB 0.71.0, `coach_checks.dart`).
    'strength_reps_too_low': (
      profile(goal: 'strength', gym: 'dumbbells'),
      (p) => find(p, (e) => '${e['exerciseId']}'.contains('press'))['reps'] = {
        'min': 3,
        'max': 5,
      },
    ),
    'heavy_not_first': (
      profile(goal: 'strength'),
      (p) {
        final blocks = sessions(p).first['blocks']! as List;
        blocks.add(blocks.removeAt(0));
      },
    ),
    'heavy_after_deadlift': (
      profile(goal: 'strength'),
      (p) {
        final day = sessions(p).firstWhere(
          (s) => exercises(s).any((e) => e['exerciseId'] == 'deadlift'),
        );
        final all = exercises(day);
        final at = all.indexWhere((e) => e['exerciseId'] == 'deadlift') + 1;
        become(all[at], 'squat');
        all[at]
          ..['sets'] = 4
          ..['reps'] = {'min': 3, 'max': 5};
      },
    ),
    'dumbbell_leg_curl': (
      profile(),
      (p) => become(
        find(p, (e) => '${e['exerciseId']}'.contains('leg_curl')),
        'dumbbell_leg_curl',
      ),
    ),
    'floor_press_with_bench': (
      profile(),
      (p) => become(
        find(p, (e) => e['exerciseId'] == 'barbell_bench_press'),
        'dumbbell_floor_press',
      ),
    ),
    'hip_thrust_filler': (
      profile(),
      (p) {
        final e = find(p, (e) => '${e['exerciseId']}'.contains('leg_curl'));
        become(e, 'barbell_hip_thrust');
        e
          ..['restSeconds'] = 60
          ..['warmup'] = false;
      },
    ),
    'superset_two_barbells': (
      profile(duration: 45),
      (p) {
        final pair = [
          for (final s in sessions(p))
            for (final b in s['blocks']! as List)
              if ((b as Map)['type'] == 'superset') b['exercises'] as List,
        ].first;
        become(pair[0] as Map, 'barbell_row');
        become(pair[1] as Map, 'military_press');
      },
    ),
    'good_morning_after_squat': (
      profile(),
      (p) {
        final all = exercises(
          sessions(p)
              .firstWhere((s) => exercises(s).first['exerciseId'] == 'squat'),
        );
        become(all[1], 'good_morning');
      },
    ),
    'calves_session': (
      profile(),
      (p) =>
          find(p, (e) => '${e['exerciseId']}'.contains('calf_raise'))['sets'] =
              7,
    ),
    'side_delts_first': (
      profile(),
      (p) {
        for (final s in sessions(p)) {
          for (final e in exercises(s)) {
            final m = (e['muscles']! as List).first;
            if (m == 'chest') e['sets'] = 1;
          }
        }
      },
    ),
    'calves_behind_delts': (
      profile(days: 2, duration: 60),
      (p) => find(
        p,
        (e) => (e['muscles']! as List).first == 'side_delts',
      )['sets'] = 12,
    ),
    'beginner_not_repeated': (
      profile(days: 3, experience: 'under_6_months'),
      (p) {
        // Un rematore diverso in ogni seduta.
        const rows = ['barbell_row', 'dumbbell_row', 'seated_cable_row'];
        var n = 0;
        for (final s in sessions(p)) {
          for (final e in exercises(s)) {
            if (run.kb.exercises[e['exerciseId']]!.pattern ==
                'horizontal_pull') {
              become(e, rows[n++ % rows.length]);
            }
          }
        }
      },
    ),
    'beginner_too_many_different': (
      profile(days: 3, experience: 'under_6_months'),
      (p) {
        final ids = [
          for (final x in run.kb.exercises.values)
            if (x.isIsolation) x.id,
        ];
        var n = 0;
        for (final s in sessions(p)) {
          for (final e in exercises(s)) {
            become(e, ids[n++]);
          }
        }
      },
    ),
    'both_without_heavy': (
      profile(goal: 'both'),
      (p) {
        for (final s in sessions(p)) {
          for (final e in exercises(s)) {
            if ((e['reps']! as Map)['min'] as int < 6) {
              e['reps'] = {'min': 6, 'max': 8};
            }
          }
        }
      },
    ),

    // Secondo parere di un coach (KB 0.72.0).
    'beginner_reps_low': (
      profile(experience: 'under_6_months'),
      (p) => reps(all(p).first, 5, 8),
    ),
    'goblet_after_two_years': (
      profile(),
      (p) => become(find(p, (e) => e['exerciseId'] == 'squat'), 'goblet_squat'),
    ),
    'superset_two_places': (
      profile(),
      (p) {
        final pair = superset(p);
        become(pair[0], 'lat_pulldown');
        become(pair[1], 'low_to_high_cable_fly');
      },
    ),
    'rear_delts_forgotten': (
      profile(),
      (p) {
        // Le aperture posteriori diventano alzate laterali.
        for (final e in all(p)) {
          final muscles = (e['muscles']! as List).cast<String>();
          if (muscles.first == 'rear_delts') {
            become(e, 'dumbbell_lateral_raise');
          } else {
            e['muscles'] = [
              for (final m in muscles)
                if (m != 'rear_delts') m,
            ];
          }
        }
      },
    ),
    'hinge_before_deadlift': (
      profile(days: 3, goal: 'strength', experience: '6_months_2_years'),
      (p) {
        // Il rumeno pesante il lunedì, lo stacco il mercoledì.
        final e = exercises(sessions(p).first).last;
        final work = exercises(sessions(p).first)[1];
        become(e['optional'] == true ? work : e, 'romanian_deadlift');
        reps(work, 4, 6);
        work['sets'] = 4;
      },
    ),
    'deadlift_after_squat': (
      profile(),
      (p) => become(
        find(p, (e) => '${e['exerciseId']}'.contains('romanian_deadlift')),
        'deadlift',
      ),
    ),
    'hip_thrust_station': (
      profile(),
      (p) {
        final e = all(p).last;
        become(e, 'machine_hip_thrust');
        e
          ..remove('optional')
          ..['restSeconds'] = 60;
      },
    ),
    'hip_thrust_dumbbell': (
      profile(),
      (p) => become(all(p).first, 'dumbbell_hip_thrust'),
    ),
    'dumbbell_reps': (
      profile(goal: 'both'),
      (p) {
        become(all(p).first, 'dumbbell_bench_press');
        reps(all(p).first, 4, 6);
      },
    ),
    'swap_light_first': (
      profile(goal: 'strength'),
      (p) {
        final bench = find(p, (e) => (e['reps']! as Map)['max'] == 5);
        final list = bench['alternatives']! as List;
        (list.first as Map)['exerciseId'] = 'dumbbell_bench_press';
      },
    ),
    'calves_spread': (
      profile(days: 5),
      (p) {
        for (final s in sessions(p)) {
          become(exercises(s).firstWhere(isolated), 'standing_calf_raise');
        }
      },
    ),
    'side_delts_spread': (
      profile(days: 5),
      (p) {
        for (final s in sessions(p)) {
          become(exercises(s).firstWhere(isolated), 'cable_lateral_raise');
        }
      },
    ),
    'calves_once': (
      profile(),
      (p) {
        for (final e in all(p)) {
          if ('${e['exerciseId']}'.contains('calf_raise')) {
            become(e, 'leg_extension');
          }
        }
      },
    ),
    'variants_not_repeated': (
      profile(),
      (p) {
        // Tre famiglie con due varianti ciascuna.
        const ids = [
          'dumbbell_lateral_raise',
          'cable_lateral_raise',
          'cable_fly',
          'dumbbell_fly',
          'cable_curl',
          'dumbbell_curl',
        ];
        final free = all(p).where(isolated).toList();
        for (final (i, id) in ids.indexed) {
          become(free[i], id);
        }
      },
    ),
    'kickback_only': (
      profile(),
      (p) {
        for (final e in all(p)) {
          if (run.kb.exercises[e['exerciseId']]!.pattern == 'elbow_extension') {
            become(e, 'cable_triceps_kickback');
          }
        }
      },
    ),
    'glutes_highest': (
      profile(),
      (p) => find(p, (e) => (e['muscles']! as List).contains('glutes'))
        ..['muscles'] = ['glutes']
        ..['sets'] = 30,
    ),
    'strength_no_deadlift': (
      profile(goal: 'strength', experience: 'under_6_months'),
      (p) => become(
        find(p, (e) => e['exerciseId'] == 'deadlift'),
        'romanian_deadlift',
      ),
    ),
    'bench_behind_press': (
      profile(goal: 'strength'),
      (p) => find(
        p,
        (e) => run.kb.exercises[e['exerciseId']]!.pattern == 'vertical_push',
      )['sets'] = 30,
    ),
    'strength_time_unused': (
      profile(goal: 'strength'),
      (p) {
        for (final s in sessions(p)) {
          s['estimatedDurationMin'] = 40;
        }
        for (final e in all(p)) {
          if ((e['muscles']! as List).first == 'chest') e['sets'] = 1;
        }
      },
    ),
    'strength_press_light': (
      profile(goal: 'strength'),
      (p) {
        for (final e in all(p)) {
          if (run.kb.exercises[e['exerciseId']]!.pattern == 'vertical_push') {
            become(e, 'machine_shoulder_press');
          }
        }
      },
    ),
    'goblet_only': (
      profile(gym: 'dumbbells', experience: '6_months_2_years'),
      (p) {
        for (final e in all(p)) {
          if (quads(e)) become(e, 'goblet_squat');
        }
      },
    ),
    'goblet_with_barbell': (
      profile(experience: '6_months_2_years'),
      (p) => become(find(p, quads), 'goblet_squat'),
    ),
    'novice_strength_light': (
      profile(goal: 'strength', gym: 'dumbbells', experience: 'under_6_months'),
      (p) {
        for (final e in all(p)) {
          reps(e, 8, 12);
        }
      },
    ),
    'dumbbell_long_rest': (
      profile(goal: 'strength', gym: 'dumbbells'),
      (p) => first(p)['restSeconds'] = 240,
    ),
    'strength_lift_once': (
      profile(goal: 'strength'),
      (p) {
        // Resta un solo stacco nella settimana.
        for (final e in all(p).where((e) => pattern(e) == 'hinge').skip(1)) {
          become(e, 'leg_curl');
        }
      },
    ),
    'no_direct_arms': (
      profile(),
      (p) {
        for (final e in all(p)) {
          if (pattern(e) == 'elbow_flexion') become(e, 'cable_lateral_raise');
        }
      },
    ),
    'minor_filler': (
      profile(),
      (p) {
        for (final e in all(p)) {
          if (pattern(e) == 'calf_raise') become(e, 'cable_shrug_in');
        }
      },
    ),
    'novice_volume': (
      profile(experience: 'under_6_months'),
      (p) => first(p)['sets'] = 15,
    ),
    'no_lat_work': (
      profile(gym: 'dumbbells', days: 5),
      (p) {
        for (final e in all(p)) {
          if (pattern(e) == 'shoulder_extension') become(e, 'dumbbell_row');
        }
        for (final s in sessions(p)) {
          final compound = exercises(s).firstWhere((e) => !isolated(e));
          become(compound, 'dumbbell_row');
        }
      },
    ),
    'vertical_pull_once': (
      profile(),
      (p) {
        for (final e in all(p)) {
          if (pattern(e) == 'vertical_pull' ||
              pattern(e) == 'shoulder_extension') {
            become(e, 'seated_cable_row');
          }
        }
      },
    ),
    'no_incline': (
      profile(),
      (p) {
        for (final e in all(p)) {
          if ((e['muscles']! as List).first == 'chest') {
            become(e, isolated(e) ? 'cable_fly' : 'machine_chest_press');
          }
        }
        final free = all(p).where((e) => pattern(e) == 'horizontal_pull');
        become(free.first, 'barbell_bench_press');
      },
    ),
    'lateral_before_press': (
      profile(),
      (p) {
        final list = [
          for (final e in exercises(sessions(p).first))
            if (e['optional'] != true) e,
        ];
        become(list.first, 'cable_lateral_raise');
        become(list.last, 'seated_dumbbell_shoulder_press');
      },
    ),
    'superset_walking': (
      profile(duration: 45),
      (p) {
        final pair = superset(p);
        become(pair[0], 'dumbbell_walking_lunge');
        become(pair[1], 'leg_curl');
      },
    ),
    'superset_reload': (
      profile(duration: 45),
      (p) {
        final pair = superset(p);
        become(pair[0], 'smith_machine_romanian_deadlift');
        become(pair[1], 'smith_machine_calf_raise');
      },
    ),
  };

  for (final e in mutations.entries) {
    test('il giudice vede ${e.key}', () {
      final (p, mutate) = e.value;
      final plan = planOf(p);
      Iterable<Finding> of() =>
          run.judge(plan, p).where((f) => f.criterion == e.key);
      final before = of().length;
      final score = Scorecard.of(run.judge(plan, p)).total;
      mutate(plan);
      expect(of().length, greaterThan(before));
      final after = Scorecard.of(run.judge(plan, p)).total;
      if (criteria[e.key]!.severity == Severity.error) {
        expect(after, lessThanOrEqualTo(errorCap));
      } else {
        expect(after, lessThan(score));
      }
    });
  }

  test('unregulated_load vale per ogni riserva della KB', () {
    for (final reserve in [
      'sliding_leg_curl',
      'single_leg_hip_thrust',
      'inverted_row',
      'side_lying_hip_abduction',
      'copenhagen_adduction',
    ]) {
      final p = profile();
      final plan = planOf(p);
      become(
        find(plan, (e) => '${e['exerciseId']}'.contains('leg_curl')),
        reserve,
      );
      expect(
        run
            .judge(plan, p)
            .where((f) => f.criterion == 'unregulated_load')
            .map((f) => f.detail),
        contains(contains(reserve)),
      );
    }
  });

  test('una serie a un lato alla volta dura il doppio delle ripetizioni', () {
    final p = profile();
    final plan = planOf(p);
    for (final e in exercises(sessions(plan).first)) {
      if (e['optional'] != true) become(e, 'cable_lateral_raise');
    }
    expect(
      run.judge(plan, p).map((f) => f.criterion),
      contains('duration_mismatch'),
    );
  });

  test('due distensioni con lo stesso angolo sono quasi uguali', () {
    final p = profile();
    final plan = planOf(p);
    final all = exercises(sessions(plan).first);
    become(all[0], 'barbell_bench_press');
    become(all[1], 'dumbbell_floor_press');
    expect(
      run.judge(plan, p).map((f) => f.criterion),
      contains('near_duplicate_in_session'),
    );
  });

  test('lo schema del contratto rifiuta un campo sbagliato', () {
    final plan = planOf(profile());
    expect(schema.validate(plan).isValid, isTrue);
    first(plan)['sets'] = 'tre';
    expect(schema.validate(plan).isValid, isFalse);
  });

  test('il disegno copre ogni coppia ammessa e il fuzz è ripetibile', () {
    final rows = coveringRows(wideLevels, 2, wideAllowed);
    for (var a = 0; a < wideLevels.length; a++) {
      for (var b = a + 1; b < wideLevels.length; b++) {
        final seen = {for (final r in rows) (r[a], r[b])};
        for (var i = 0; i < wideLevels[a]; i++) {
          for (var j = 0; j < wideLevels[b]; j++) {
            final partial = List<int?>.filled(wideLevels.length, null)
              ..[a] = i
              ..[b] = j;
            if (wideAllowed(partial)) expect(seen, contains((i, j)));
          }
        }
      }
    }
    String fuzz() => jsonEncode([
      for (final c in fuzzCases(run.kb, seed: 3, count: 50)) c.profile,
    ]);
    expect(fuzz(), fuzz());
  });
}
