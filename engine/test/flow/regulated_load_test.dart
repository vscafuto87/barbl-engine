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
    };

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
