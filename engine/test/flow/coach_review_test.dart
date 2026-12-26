/// Le correzioni del parere cieco di un coach (KB 0.71.0) sui passi del motore.
library;

import 'package:barbl_engine/barbl_engine.dart';
import 'package:barbl_engine/src/generate/weekly_volume.dart' show addSets;
import 'package:test/test.dart';

import '../judge/judge_matrix.dart';
import '../judge/wide_profiles.dart';

typedef Row = ({
  String session,
  KbExercise x,
  int sets,
  int min,
  int max,
  int? rest,
  Map<Object?, Object?> e,
});

void main() {
  final kb = JudgeRun.load('../kb').kb;

  List<Row> rows({
    required String goal,
    String gym = 'full',
    int days = 3,
    int duration = 60,
    String experience = '6_months_2_years',
  }) {
    final plan = (generatePlan(
      wideProfile(
        days: days,
        duration: duration,
        goal: goal,
        gym: wideGyms[gym]!,
        experience: experience,
      ),
      kb,
    ) as Generated).plan;
    return [
      for (final s in plan['sessions']! as List)
        for (final b in (s as Map)['blocks'] as List)
          for (final e in (b as Map)['exercises'] as List)
            (
              session: s['id'] as String,
              x: kb.exercises[(e as Map)['exerciseId']]!,
              sets: e['sets'] as int,
              min: (e['reps'] as Map)['min'] as int,
              max: (e['reps'] as Map)['max'] as int,
              rest: (e['restSeconds'] ?? b['restSeconds']) as int?,
              e: e,
            ),
    ];
  }

  test('P-DUMBBELL-REPS e P-STRENGTH-NOVICE: i minimi della forza', () {
    for (final days in [2, 3, 4, 5]) {
      for (final gym in ['full', 'home', 'dumbbells']) {
        for (final (experience, dumbbell, other) in [
          ('under_6_months', 6, 6),
          ('6_months_2_years', 6, 3),
        ]) {
          for (final r in rows(
            goal: 'strength',
            gym: gym,
            days: days,
            experience: experience,
          )) {
            if (!r.x.isCompound) continue;
            // Il goblet squat resta a 8-12 (P-STRENGTH-NOVICE).
            final floor = r.x.id == 'goblet_squat'
                ? 8
                : r.x.equipment == 'dumbbell'
                ? dumbbell
                : other;
            expect(r.min, greaterThanOrEqualTo(floor), reason: r.x.id);
          }
        }
      }
    }
  });

  test('P-STRENGTH-ORDER: squat leggero dopo lo stacco pesante', () {
    final day = [
      for (final r in rows(goal: 'strength', days: 4, duration: 75))
        if (r.session == 'lower_b') r,
    ];
    expect(day.first.x.id, 'deadlift');
    expect(day.first.max, 5);
    final squat = day.firstWhere((r) => r.x.id == 'squat');
    expect((squat.min, squat.max), (5, 8));
  });

  test(
    'P-LEG-CURL-MACHINE: il manubrio solo senza macchine, mai a cedimento',
    () {
      for (final gym in ['full', 'dumbbells']) {
        final curls = [
          for (final days in [3, 4, 5])
            for (final r in rows(
              goal: 'muscle_gain',
              gym: gym,
              days: days,
              duration: 75,
              experience: 'over_2_years',
            ))
              if (r.x.id == 'dumbbell_leg_curl') r,
        ];
        expect(curls, gym == 'full' ? isEmpty : isNotEmpty);
        expect(curls.every((r) => r.e['lastSet'] == null), isTrue);
      }
    },
  );

  test('P-HIP-THRUST-COMPOUND: riscaldamento e almeno 90 secondi', () {
    var seen = 0;
    for (final days in [2, 3, 4, 5]) {
      for (final duration in [75, 90]) {
        for (final gym in ['full', 'home']) {
          for (final r in rows(
            goal: 'muscle_gain',
            gym: gym,
            days: days,
            duration: duration,
          )) {
            if (r.x.loadedIsolation == null) continue;
            seen++;
            expect(r.e['warmup'], isTrue);
            // In un superset il recupero è del blocco.
            expect(r.rest, greaterThanOrEqualTo(90), reason: '$days $gym');
          }
        }
      }
    }
    expect(seen, greaterThan(0));
  });

  test('P-BEGINNER-REPEAT: chi comincia ripete, gli altri variano', () {
    int distinct(String experience) => {
      for (final r in rows(goal: 'muscle_gain', experience: experience)) r.x.id,
    }.length;
    expect(distinct('under_6_months'), lessThanOrEqualTo(18));
    expect(distinct('under_6_months'), lessThan(distinct('6_months_2_years')));
    expect(kb.repeatInWeek, {'under_6_months'});
  });

  test('P-SUPERSET-ONE-BARBELL e la vicinanza delle macchine', () {
    bool near(String a, String b) => kb.nearby(
      kb.exercises[a]!,
      kb.exercises[b]!,
      equipment: wideGyms['full']!.$2.toSet(),
    );
    expect(near('barbell_row', 'military_press'), isFalse);
    expect(near('leg_extension', 'leg_curl'), isTrue);
    expect(near('leg_curl', 'leg_curl'), isFalse);
    expect(near('leg_press', 'leg_curl'), isFalse);
  });

  test('P-SMALL-YIELD: il deltoide laterale non passa davanti ai grandi né '
      'scende sotto il minimo di fondo', () {
    final run = JudgeRun.load('../kb');
    for (final duration in [60, 75, 90]) {
      final p = wideProfile(
        days: 3,
        duration: duration,
        goal: 'muscle_gain',
        gym: wideGyms['full']!,
        experience: '6_months_2_years',
      );
      final plan = (generatePlan(p, kb) as Generated).plan;
      expect(
        run.judge(plan, p).map((f) => f.criterion),
        isNot(contains('side_delts_first')),
      );
      expect(
        weekSets(plan, kb)['side_delts'],
        greaterThanOrEqualTo(kb.weeklyVolumeFloor!),
      );
    }
  });

  test('polpacci: al più 6 serie in una seduta', () {
    expect(kb.sessionMaxFor('calves'), 6);
    expect(kb.sessionMaxFor('chest'), kb.sessionMaxPerMuscle);
  });

  test(
    'un esercizio ripetuto a ripetizioni diverse: la prova solo dove regge',
    () {
      final bench = [
        for (final r in rows(goal: 'muscle_gain', experience: 'under_6_months'))
          if (r.x.id == 'barbell_bench_press')
            (r.min, (r.e['initialLoad'] as Map)['source']),
      ];
      expect(bench, contains((6, 'trial_set')));
      expect(bench, contains((8, 'manual')));
    },
  );

  // Il secondo parere (KB 0.72.0).
  test('P-GOBLET-LIMIT: il goblet è di chi comincia, poi un unilaterale', () {
    List<String> legs(String experience) => [
      for (final r in rows(
        goal: 'muscle_gain',
        gym: 'dumbbells',
        experience: experience,
      ))
        if ({'squat', 'lunge'}.contains(r.x.pattern)) r.x.id,
    ];
    expect(legs('over_2_years'), isNotEmpty);
    expect(legs('over_2_years'), isNot(contains('goblet_squat')));
    expect(legs('6_months_2_years'), isNot(contains('goblet_squat')));
    expect(legs('under_6_months'), contains('goblet_squat'));
  });

  test('P-UNILATERAL-MAIN: un lato alla volta recupera al più 120 secondi', () {
    final single = [
      for (final r in rows(
        goal: 'muscle_gain',
        gym: 'dumbbells',
        days: 4,
        experience: 'over_2_years',
      ))
        if (r.x.isCompound && r.x.perSide && r.e['restSeconds'] != null) r,
    ];
    expect(single, isNotEmpty);
    for (final r in single) {
      expect(r.e['restSeconds'], lessThanOrEqualTo(120), reason: r.x.id);
    }
  });

  test(
    'P-STRENGTH-HINGE-SPACING: niente rumeno pesante prima dello stacco',
    () {
      final all = rows(goal: 'strength', duration: 75);
      final first = all.first.session;
      expect(all.map((r) => r.x.id), contains('deadlift'));
      expect(
        all.where((r) => r.session == first && r.x.pattern == 'hinge'),
        everyElement(predicate<Row>((r) => r.min >= 8)),
      );
    },
  );

  test('P-CALVES-SPREAD: a 5 giorni i polpacci in due o tre sedute', () {
    for (final experience in ['6_months_2_years', 'over_2_years']) {
      final days = {
        for (final r in rows(
          goal: 'muscle_gain',
          days: 5,
          experience: experience,
        ))
          if (r.x.primaryMuscle == 'calves') r.session,
      };
      expect(days.length, inInclusiveRange(2, 3), reason: '$days');
    }
  });

  test('P-SWAP-HEAVY: in testa a «Sostituisci» chi regge 3-5 ripetizioni', () {
    final heavy = [
      for (final r in rows(goal: 'strength', days: 4, duration: 75))
        if (r.max <= 5 && r.e['alternatives'] != null) r,
    ];
    expect(heavy, isNotEmpty);
    for (final r in heavy) {
      final first = ((r.e['alternatives']! as List).first as Map)['exerciseId'];
      expect(kb.exercises[first]!.equipment, isNot('dumbbell'));
    }
  });

  test('P-STRENGTH-NOVICE: lo stacco da terra, 3 serie e non pesante', () {
    for (final days in [2, 3, 4, 5]) {
      final pulls = [
        for (final r in rows(
          goal: 'strength',
          days: days,
          experience: 'under_6_months',
        ))
          if (r.x.id == 'deadlift') r,
      ];
      expect(pulls, hasLength(1), reason: '$days giorni');
      expect(pulls.single.sets, lessThanOrEqualTo(3));
      expect(pulls.single.min, greaterThanOrEqualTo(6));
    }
  });

  test('un isolamento scambiato in un superset non porta la sua tecnica', () {
    // Il profilo 4710 del fuzz 72125: l'alzata laterale di un superset
    // diventava un calf raise con i parziali in allungamento.
    final p = fuzzCases(kb, seed: 72125, count: 4711).last.profile;
    final plan = (generatePlan(p, kb) as Generated).plan;
    for (final s in plan['sessions']! as List) {
      for (final b in (s as Map)['blocks'] as List) {
        if ((b as Map)['type'] != 'superset') continue;
        for (final e in b['exercises'] as List) {
          expect((e as Map)['lastSet'], anyOf(isNull, 'failure'));
        }
      }
    }
  });

  test('P-NOVICE-SESSION: chi comincia non riempie il tempo', () {
    for (final days in [2, 3, 4, 5]) {
      for (final goal in ['muscle_gain', 'strength', 'general_fitness']) {
        final week = [
          for (final r in rows(
            goal: goal,
            days: days,
            duration: 90,
            experience: 'under_6_months',
          ))
            if (r.e['optional'] != true) r,
        ];
        final volume = <String, double>{};
        for (final r in week) {
          addSets(volume, r.x, r.sets, kb);
        }
        // Senza [sets] serie di [r] un muscolo resterebbe sotto il suo minimo,
        // o il deltoide posteriore scoperto (P-REAR-DELTS).
        bool needed(Row r, int sets) =>
            [
              (r.x.primaryMuscle, kb.primaryWeight),
              for (final m in r.x.secondaryMuscles) (m, kb.secondaryWeight),
            ].any((m) {
              final left = volume[m.$1]! - m.$2 * sets;
              return kb.volumeExcludedMuscles.contains(m.$1)
                  ? kb.shareIsolation.any(
                      (x) => x.to == m.$1 && left <= x.toAtMost,
                    )
                  : left < (kb.weeklyVolumeMinFor(m.$1, goal) ?? 0);
            });
        // Le sedute che allenano il muscolo di [r] oltre alla sua.
        bool alone(Row r) =>
            {
              for (final o in week)
                if (!identical(o, r) && o.x.primaryMuscle == r.x.primaryMuscle)
                  o.session,
            }.length <
            2;
        final least = kb.prescriptions
            .firstWhere((p) => p.appliesTo.contains(goal))
            .minSetsPerExercise!;
        final bySession = <String, List<Row>>{};
        for (final r in week) {
          (bySession[r.session] ??= []).add(r);
        }
        for (final s in bySession.entries) {
          final sets = s.value.fold(0, (n, r) => n + r.sets);
          final why = '$goal $days ${s.key}, $sets serie';
          expect(s.value.length, lessThanOrEqualTo(9), reason: why);
          // Oltre 22 serie nessuna serie si può togliere, oltre 7 esercizi
          // nessun isolamento.
          for (final r in s.value) {
            if (sets > 22 && r.sets > least) {
              expect(needed(r, 1), isTrue, reason: '$why ${r.x.id}');
            }
            if (s.value.length > 7 && r.x.isIsolation) {
              expect(
                needed(r, r.sets) || alone(r),
                isTrue,
                reason: '$why ${r.x.id}',
              );
            }
          }
        }
      }
    }
  });

  test('P-ARMS-DIRECT: due giorni da 60 minuti, una serie diretta', () {
    for (final gym in ['full', 'home', 'dumbbells']) {
      final direct = {
        for (final r in rows(goal: 'muscle_gain', gym: gym, days: 2))
          if (r.x.isIsolation) r.x.primaryMuscle,
      };
      expect(direct, containsAll(['biceps', 'triceps']), reason: gym);
    }
  });

  test('P-STRENGTH-EXPOSURE: squat e cerniera due volte a settimana', () {
    for (final (days, duration, gym, experience) in [
      (3, 60, 'home', '6_months_2_years'),
      (4, 60, 'full', 'over_2_years'),
      (6, 45, 'full', 'over_2_years'),
    ]) {
      final week = rows(
        goal: 'strength',
        days: days,
        duration: duration,
        gym: gym,
        experience: experience,
      );
      for (final patterns in [
        {'squat', 'lunge'},
        {'hinge'},
      ]) {
        final sessions = {
          for (final r in week)
            if (patterns.contains(r.x.pattern)) r.session,
        };
        expect(
          sessions.length,
          greaterThanOrEqualTo(2),
          reason: '$days $duration $gym $patterns',
        );
      }
    }
  });

  test('P-DUMBBELL-REST: con i manubri mai più di 150 secondi', () {
    for (final r in rows(goal: 'strength', gym: 'dumbbells', days: 2)) {
      if (r.e['restSeconds'] case final int rest) {
        expect(rest, lessThanOrEqualTo(150), reason: r.x.id);
      }
    }
  });

  test('P-LAT-WITHOUT-PULLDOWN: tre sedute di rematori, uno è un pullover', () {
    final week = rows(
      goal: 'muscle_gain',
      gym: 'dumbbells',
      days: 6,
      experience: 'over_2_years',
    );
    expect(week.map((r) => r.x.id), contains('dumbbell_pullover'));
    // Con la lat machine non serve.
    expect(
      rows(goal: 'muscle_gain', days: 3).map((r) => r.x.id),
      isNot(contains('dumbbell_pullover')),
    );
  });

  test('P-CHEST-ANGLES: due spinte, una inclinata, non per chi comincia', () {
    final rule = kb.pressAngle!;
    expect(rule.experiences, isNot(contains('under_6_months')));
    expect(rule.goals, isNot(contains('strength')));
    for (final gym in ['full', 'home', 'dumbbells']) {
      final ids = {
        for (final r in rows(goal: 'muscle_gain', gym: gym, days: 4)) r.x.id,
      };
      expect(ids.any(rule.enough.contains), isTrue, reason: gym);
    }
  });

  test('P-SUPERSET-NEARBY: chi cammina e il multipower', () {
    bool near(String a, String b) => kb.nearby(
      kb.exercises[a]!,
      kb.exercises[b]!,
      equipment: wideGyms['full']!.$2.toSet(),
    );
    expect(near('dumbbell_walking_lunge', 'leg_curl'), isFalse);
    expect(near('face_pull', 'dumbbell_walking_lunge'), isFalse);
    expect(near('dumbbell_walking_lunge', 'dumbbell_curl'), isTrue);
    expect(
      near('smith_machine_split_squat', 'smith_machine_calf_raise'),
      isFalse,
    );
    expect(near('cable_curl', 'cable_lateral_raise'), isTrue);
  });
}
