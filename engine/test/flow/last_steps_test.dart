/// Gli ultimi passi del generatore non tolgono quello che i passi prima hanno
/// dato: un superset che si può fare, il minimo di un muscolo, un esercizio per
/// ogni muscolo.
library;

import 'package:test/test.dart';

import '../judge/judge_matrix.dart';

void main() {
  final run = JudgeRun.load('../kb');

  test('P-CHEST-ANGLES: la spinta inclinata non entra in un superset che non '
      'si può fare', () {
    expect(
      findingsOf(
        run,
        '3d-fat_loss-75min-home-6_months_2_years',
        'superset_awkward',
      ),
      isEmpty,
    );
  });

  test('P-LAT-WITHOUT-PULLDOWN: il pullover non lascia i bicipiti sotto il '
      'minimo', () {
    for (final gym in ['home', 'dumbbells']) {
      expect(
        findingsOf(
          run,
          '3d-muscle_gain-90min-$gym-under_6_months',
          'volume_below_band',
        ).where((f) => f.contains('biceps')),
        isEmpty,
        reason: gym,
      );
    }
  });

  test('P-REST-SHORT: con i recuperi corti nessun muscolo resta a zero', () {
    expect(
      findingsOf(
        run,
        '2d-muscle_gain-45min-full-6_months_2_years',
        'muscle_absent',
      ).where((f) => f.contains('calves')),
      isEmpty,
    );
  });

  test('P-PUSH-PULL: il tempo per i polpacci non viene dalle tirate quando le '
      'spinte sono già di più', () {
    // In casa con il bilanciere, in 4 semi su 10, non c'è un minuto per una
    // serie di tirata in più: la quota resta nella matrice del giudice.
    for (final goal in ['muscle_gain', 'fat_loss']) {
      final key = '2d-$goal-45min-full-under_6_months';
      expect(findingsOf(run, key, 'push_pull_imbalance'), isEmpty, reason: key);
    }
  });
}
