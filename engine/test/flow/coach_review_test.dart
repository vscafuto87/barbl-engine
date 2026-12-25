/// Le correzioni del parere cieco di un coach (KB 0.71.0) sui passi del motore.
library;

import 'package:barbl_engine/barbl_engine.dart';
import 'package:test/test.dart';

import '../judge/judge_matrix.dart';
import '../judge/wide_profiles.dart';

typedef Row = ({
  String session,
  KbExercise x,
  int sets,
  int min,
  int max,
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
              e: e,
            ),
    ];
  }

  test(
    'P-STRENGTH-DUMBBELL-REPS e P-STRENGTH-NOVICE: i minimi della forza',
    () {
      for (final days in [2, 3, 4, 5]) {
        for (final gym in ['full', 'home', 'dumbbells']) {
          for (final (experience, dumbbell, other) in [
            ('under_6_months', 8, 6),
            ('6_months_2_years', 6, 3),
          ]) {
            for (final r in rows(
              goal: 'strength',
              gym: gym,
              days: days,
              experience: experience,
            )) {
              if (!r.x.isCompound) continue;
              final floor = r.x.equipment == 'dumbbell' ? dumbbell : other;
              expect(r.min, greaterThanOrEqualTo(floor), reason: r.x.id);
            }
          }
        }
      }
    },
  );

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
            expect(r.e['restSeconds'], greaterThanOrEqualTo(90));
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
    final x = kb.exercises;
    expect(kb.nearby(x['barbell_row']!, x['military_press']!), isFalse);
    expect(kb.nearby(x['leg_extension']!, x['leg_curl']!), isTrue);
    expect(kb.nearby(x['leg_curl']!, x['leg_curl']!), isFalse);
    expect(kb.nearby(x['leg_press']!, x['leg_curl']!), isFalse);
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
}
