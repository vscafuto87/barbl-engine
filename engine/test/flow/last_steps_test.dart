/// Gli ultimi passi del generatore non tolgono quello che i passi prima hanno
/// dato: un superset che si può fare, il minimo di un muscolo, un esercizio per
/// ogni muscolo.
library;

import 'package:test/test.dart';

import '../judge/judge_matrix.dart';
import '../judge/wide_profiles.dart';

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

  test('P-REAR-DELTS: un pullover al posto di un rematore non lascia il '
      'deltoide posteriore senza lavoro', () {
    for (final (gym, time) in [('dumbbells', 60), ('home', 75)]) {
      final key = '3d-muscle_gain-${time}min-$gym-under_6_months';
      expect(
        findingsOf(run, key, 'rear_delts_forgotten'),
        isEmpty,
        reason: key,
      );
    }
  });

  test('P-VOL-RAISE: dopo gli ultimi scambi le serie che ci stanno tornano a '
      'chi è sotto il minimo', () {
    for (final (gym, time, muscle) in [
      ('dumbbells', 45, 'chest'),
      ('home', 60, 'side_delts'),
      ('dumbbells', 60, 'calves'),
    ]) {
      final key = '3d-muscle_gain-${time}min-$gym-under_6_months';
      expect(
        findingsOf(
          run,
          key,
          'volume_below_band',
        ).where((f) => f.contains(muscle)),
        isEmpty,
        reason: '$key $muscle',
      );
    }
  });

  test('P-STRENGTH-SETTLE: la quota di serie pesanti non si perde per strada', () {
    // Quattro profili a caso, due da meno di sei mesi e due da più di due anni.
    final cases = fuzzCases(run.kb, seed: 73125, count: 843);
    final light = run.judgeWide([
      for (final i in [89, 103, 132, 842]) cases[i],
    ]);
    for (final MapEntry(:key, :value) in light.entries) {
      expect(
        value.where((f) => f.criterion == 'strength_heavy_share'),
        isEmpty,
        reason: key,
      );
    }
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

  test('P-VOL-BAND-CAP: una tirata al posto di una distensione non porta il '
      'dorso o i bicipiti oltre il tetto di chi comincia', () {
    // Due profili a caso di chi si allena 5 giorni da meno di sei mesi.
    final cases = fuzzCases(run.kb, seed: 73125, count: 185);
    final over = run.judgeWide([cases[129], cases[184]]);
    for (final MapEntry(:key, :value) in over.entries) {
      expect(
        value.where((f) => f.criterion == 'volume_over_cap'),
        isEmpty,
        reason: key,
      );
    }
  });
}
