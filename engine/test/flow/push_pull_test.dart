/// Le tirate dietro alle spinte (`P-PUSH-PULL`) sui piani veri.
library;

import 'package:barbl_engine/barbl_engine.dart';
import 'package:test/test.dart';

import '../judge/judge_matrix.dart';
import '../judge/wide_profiles.dart';

typedef _Row = ({String id, String pattern, int sets, int repsMax});

void main() {
  final run = JudgeRun.load('../kb');
  final kb = run.kb;
  final rule = kb.pushPull!;

  // Gli esercizi non facoltativi, seduta per seduta.
  List<List<_Row>> plan({
    required int days,
    required int duration,
    required String gym,
    required String experience,
  }) {
    final plan = (generatePlan(
      wideProfile(
        days: days,
        duration: duration,
        goal: 'strength',
        gym: wideGyms[gym]!,
        experience: experience,
      ),
      kb,
    ) as Generated).plan;
    return [
      for (final s in plan['sessions']! as List)
        [
          for (final b in (s as Map)['blocks'] as List)
            for (final e in (b as Map)['exercises'] as List)
              if ((e as Map)['optional'] != true)
                (
                  id: e['exerciseId'] as String,
                  pattern: kb.exercises[e['exerciseId']]!.pattern,
                  sets: e['sets'] as int,
                  repsMax: (e['reps'] as Map)['max'] as int,
                ),
        ],
    ];
  }

  int setsOf(List<List<_Row>> plan, Set<String> patterns) => plan
      .expand((s) => s)
      .where((e) => patterns.contains(e.pattern))
      .fold(0, (n, e) => n + e.sets);

  test('forza a 2 e 3 giorni da 60 minuti: le tirate reggono le spinte e le '
      'alzate principali tengono le loro serie', () {
    for (final days in [2, 3]) {
      for (final gym in ['full', 'home', 'dumbbells']) {
        for (final experience in ['under_6_months', 'over_2_years']) {
          final sessions = plan(
            days: days,
            duration: 60,
            gym: gym,
            experience: experience,
          );
          final where = '$days $gym $experience: $sessions';
          final push = setsOf(sessions, rule.push);
          final pull = setsOf(sessions, rule.pull);
          // Una serie di spinta di scarto: con poche serie il rapporto salta.
          expect(pull * 1.6, greaterThanOrEqualTo(push - 1), reason: where);
          // Le alzate principali non cedono serie: 3-5 ripetizioni, 6-8 per chi
          // comincia e con i manubri, che non scendono sotto (P-STRENGTH-NOVICE,
          // P-DUMBBELL-REPS).
          final main = experience == 'under_6_months' || gym == 'dumbbells'
              ? [for (final s in sessions) s.first]
              : sessions.expand((s) => s).where((e) => e.repsMax <= 5).toList();
          expect(main, isNotEmpty, reason: where);
          expect(main.every((e) => e.sets >= 3), isTrue, reason: where);
        }
      }
    }
  });

  test('la regola si legge dalla KB', () {
    expect(rule.maxRatio, greaterThan(1));
    expect(rule.push, {'horizontal_push', 'vertical_push'});
    expect(rule.pull, contains('horizontal_pull'));
    expect(rule.pushMuscle, 'chest');
    expect(rule.pullMuscle, 'back');
  });
}
