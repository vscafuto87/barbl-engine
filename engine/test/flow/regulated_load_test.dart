/// Le regole della KB 0.69.0 sui piani veri: carico regolabile, muscoli grandi
/// due volte a settimana, tirate della forza, tirate verticali diverse.
library;

import 'dart:convert';

import 'package:barbl_engine/barbl_engine.dart';
import 'package:test/test.dart';

import '../judge/judge_matrix.dart';
import '../judge/wide_profiles.dart';

typedef _Json = Map<String, Object?>;

void main() {
  final run = JudgeRun.load('../kb');
  final kb = run.kb;

  List<List<_Json>> sessionsOf({
    required int days,
    required int duration,
    required String goal,
    required String gym,
    required String experience,
    List<String> excluded = const [],
    List<String> protect = const [],
    Map<String, List<String>>? previousCycle,
  }) {
    final profile = jsonDecode(
      jsonEncode({
        ...wideProfile(
          days: days,
          duration: duration,
          goal: goal,
          gym: wideGyms[gym]!,
          experience: experience,
          excluded: excluded,
        ),
        'previousCycle': ?previousCycle,
        if (protect.isNotEmpty) 'protectedAreas': protect,
      }),
    ) as _Json;
    final plan = (generatePlan(profile, kb) as Generated).plan;
    return [
      for (final s in plan['sessions']! as List)
        [
          for (final b in (s as Map)['blocks'] as List)
            for (final e in (b as Map)['exercises'] as List)
              if ((e as Map)['optional'] != true) e.cast<String, Object?>(),
        ],
    ];
  }

  KbExercise of(_Json e) => kb.exercises[e['exerciseId']]!;

  group('carico regolabile (P-LOAD-REGULATED)', () {
    const reserves = {
      'nordic_curl',
      'glute_ham_raise',
      'reverse_nordic',
      'sissy_squat',
      'close_grip_push_up',
      'sliding_leg_curl',
      'single_leg_hip_thrust',
      'inverted_row',
      'side_lying_hip_abduction',
      'copenhagen_adduction',
    };

    test('le riserve della KB sono queste, più i piegamenti', () {
      expect(
        {
          for (final e in kb.exercises.values)
            if (e.loadFallback) e.id,
        },
        {...reserves, 'push_up', 'incline_push_up', 'deficit_push_up'},
      );
    });

    test('nel ciclo dopo un esercizio fermo non lascia il posto a una riserva, '
        'e una riserva da tenere non torna', () {
      for (final days in [2, 3, 4, 5]) {
        for (final (avoid, keep) in [
          (['leg_curl'], <String>[]),
          (['seated_leg_curl', 'leg_curl'], ['inverted_row']),
          (['barbell_hip_thrust', 'dumbbell_hip_thrust'], ['inverted_row']),
        ]) {
          final ids = sessionsOf(
            days: days,
            duration: 60,
            goal: 'muscle_gain',
            gym: 'full',
            experience: '6_months_2_years',
            previousCycle: {'avoid': avoid, 'keep': keep},
          ).expand((s) => s).map((e) => e['exerciseId']);
          expect(ids.where(reserves.contains), isEmpty, reason: '$days $avoid');
        }
      }
    });

    test('con gli esclusi una riserva entra solo se non resta altro', () {
      const curls = ['leg_curl', 'seated_leg_curl', 'standing_leg_curl'];
      Iterable<Object?> without(List<String> excluded) => sessionsOf(
        days: 4,
        duration: 75,
        goal: 'muscle_gain',
        gym: 'home',
        experience: '6_months_2_years',
        excluded: excluded,
      ).expand((s) => s).map((e) => e['exerciseId']);
      expect(without(curls), contains('dumbbell_leg_curl'));
      expect(without(curls), isNot(contains('sliding_leg_curl')));
      expect(
        without([...curls, 'dumbbell_leg_curl']),
        contains('sliding_leg_curl'),
      );
    });

    test('in «Sostituisci» le riserve vengono dopo gli esercizi con il '
        'carico', () {
      var mixed = 0;
      for (final gym in ['full', 'home', 'dumbbells']) {
        for (final e in sessionsOf(
          days: 4,
          duration: 75,
          goal: 'muscle_gain',
          gym: gym,
          experience: '6_months_2_years',
        ).expand((s) => s)) {
          final marks = [
            for (final a in (e['alternatives'] as List?) ?? const [])
              kb.exercises[(a as Map)['exerciseId']]!.loadFallback,
          ];
          final first = marks.indexOf(true);
          if (first < 0) continue;
          mixed++;
          expect(marks.skip(first), everyElement(isTrue), reason: '$e');
        }
      }
      expect(mixed, greaterThan(0));
    });

    test('in palestra completa nessun esercizio senza carico regolabile', () {
      for (final days in [2, 3, 4, 5, 6]) {
        for (final duration in [45, 75, 90]) {
          final ids = sessionsOf(
            days: days,
            duration: duration,
            goal: 'muscle_gain',
            gym: 'full',
            experience: 'over_2_years',
          ).expand((s) => s).map((e) => e['exerciseId']);
          expect(
            ids.where(reserves.contains),
            isEmpty,
            reason: '$days/$duration',
          );
        }
      }
    });

    test('con i soli manubri resta per l\'estensione del ginocchio, che non '
        'ha un\'altra scelta', () {
      final ids = sessionsOf(
        days: 6,
        duration: 90,
        goal: 'muscle_gain',
        gym: 'dumbbells',
        experience: 'over_2_years',
      ).expand((s) => s).map((e) => e['exerciseId']).toSet();
      expect(ids.intersection({'reverse_nordic', 'sissy_squat'}), isNotEmpty);
      expect(ids, isNot(contains('nordic_curl')));
    });

    test('chi comincia non riceve trazioni a corpo libero se c\'è altro '
        '(P-PULL-UP-CAPACITY)', () {
      for (final gym in ['full', 'home_bar', 'dumbbells_bar']) {
        final ids = sessionsOf(
          days: 4,
          duration: 60,
          goal: 'muscle_gain',
          gym: gym,
          experience: 'under_6_months',
        ).expand((s) => s).map((e) => e['exerciseId']);
        expect(
          ids.where({'pull_up', 'chin_up', 'neutral_grip_pull_up'}.contains),
          isEmpty,
          reason: gym,
        );
      }
    });
  });

  test('a 2 giorni da 45 minuti i quadricipiti restano in due sedute '
      '(P-FREQ-MIN-2, P-TIME-TRIM)', () {
    final sessions = sessionsOf(
      days: 2,
      duration: 45,
      goal: 'muscle_gain',
      gym: 'home',
      experience: '6_months_2_years',
    );
    expect(
      sessions.where((s) => s.any((e) => of(e).primaryMuscle == 'quadriceps')),
      hasLength(2),
    );
  });

  test('forza: le sedute di sola tirata hanno due tirate pesanti '
      '(P-STRENGTH-TIME)', () {
    for (final (days, experience) in [
      (5, '6_months_2_years'),
      (6, 'over_2_years'),
    ]) {
      final pulls = [
        for (final s in sessionsOf(
          days: days,
          duration: 75,
          goal: 'strength',
          gym: 'full',
          experience: experience,
        ))
          if (s.every((e) => !of(e).pattern.endsWith('_push')) &&
              s.any((e) => of(e).pattern == 'horizontal_pull') &&
              s.every((e) => of(e).pattern != 'squat'))
            s,
      ];
      expect(pulls, isNotEmpty);
      for (final s in pulls) {
        expect(
          s.where((e) => of(e).isCompound && of(e).pattern.endsWith('_pull')),
          hasLength(greaterThanOrEqualTo(2)),
          reason: '$days: ${s.map((e) => e['exerciseId'])}',
        );
      }
    }
  });

  test('forza: il rematore non lascia indietro la panca della sua seduta, e i '
      'rematori restano a 4-6 (P-STRENGTH-BACKOFF, P-REPS-FLOOR)', () {
    for (final days in [3, 4, 5]) {
      for (final s in sessionsOf(
        days: days,
        duration: 75,
        goal: 'strength',
        gym: 'full',
        experience: 'over_2_years',
      )) {
        final rows = s.where((e) => of(e).pattern == 'horizontal_pull');
        for (final row in rows) {
          expect((row['reps']! as Map)['min'], greaterThanOrEqualTo(4));
          for (final bench in s.where(
            (e) => e['exerciseId'] == 'barbell_bench_press',
          )) {
            // Una serie in più solo se le tirate della settimana sono
            // indietro (P-PUSH-PULL).
            expect(row['sets'], lessThanOrEqualTo((bench['sets']! as int) + 1));
          }
        }
      }
    }
  });

  test('forza: una seduta che perde un isolamento da un superset resta nella '
      'durata (upper_b, 4 giorni da 60 minuti in casa)', () {
    for (final protect in [
      <String>[],
      ['elbow'],
    ]) {
      expect(
        sessionsOf(
          days: 4,
          duration: 60,
          goal: 'strength',
          gym: 'home',
          experience: 'over_2_years',
          protect: protect,
        ),
        hasLength(4),
      );
    }
  });

  test('due tirate verticali diverse solo per la presa non stanno nella stessa '
      'seduta (P-VARIANT-FAMILY)', () {
    for (final days in [4, 5, 6]) {
      for (final duration in [60, 90]) {
        for (final s in sessionsOf(
          days: days,
          duration: duration,
          goal: 'muscle_gain',
          gym: 'full',
          experience: 'over_2_years',
        )) {
          expect(
            s.where((e) => of(e).pattern == 'vertical_pull').length,
            lessThanOrEqualTo(1),
            reason: '$days/$duration: ${s.map((e) => e['exerciseId'])}',
          );
        }
      }
    }
  });
}
