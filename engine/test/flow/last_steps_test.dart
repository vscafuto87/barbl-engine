/// Gli ultimi passi del generatore non tolgono quello che i passi prima hanno
/// dato: un superset che si può fare, il minimo di un muscolo, un esercizio per
/// ogni muscolo.
library;

import 'package:test/test.dart';

import '../judge/judge_matrix.dart';
import '../judge/plan_judge.dart';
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

  // Profili a caso in cui un passo toglieva quello che un altro garantiva.
  Map<String, List<Finding>> fuzz(int seed, List<int> indexes) {
    final cases = fuzzCases(
      run.kb,
      seed: seed,
      count: indexes.reduce((a, b) => a > b ? a : b) + 1,
    );
    return run.judgeWide([for (final i in indexes) cases[i]]);
  }

  void expectNone(Map<String, List<Finding>> found, String criterion) {
    for (final MapEntry(:key, :value) in found.entries) {
      expect(
        value.where((f) => f.criterion == criterion),
        isEmpty,
        reason: key,
      );
    }
  }

  test('P-AXIAL-SESSION-CAP: le serie in più dell\'enfasi su glutei e femorali '
      'non portano la zona lombare oltre il tetto della seduta', () {
    expectNone(fuzz(73125, [2808, 3606, 3855, 5116]), 'axial_session');
  });

  test('P-PUSH-PULL: la tirata al posto di una distensione in superset non '
      'allena il muscolo del compagno', () {
    expectNone(fuzz(73125, [3764, 4024, 5941]), 'superset_shared_muscle');
  });

  test('P-SMALL-YIELD: gli ultimi scambi non lasciano le alzate laterali '
      'davanti a un muscolo grande sotto il minimo', () {
    expectNone(fuzz(73126, [74]), 'side_delts_first');
  });

  test('P-VOL-SESSION-CAP: anche con la forza una seduta di tirate non mette '
      'insieme quattro rematori', () {
    for (final key in [
      '5d-strength-75min-full-over_2_years',
      '5d-strength-60min-home-6_months_2_years',
      '6d-strength-75min-home-over_2_years',
    ]) {
      expect(
        findingsOf(run, key, 'strength_session_volume'),
        isEmpty,
        reason: key,
      );
    }
  });

  test('P-FLOOR-PRESS-FALLBACK: il floor press solo senza panca', () {
    for (final key in [
      '3d-muscle_gain-60min-home',
      '3d-strength-60min-home',
      '5d-muscle_gain-75min-full',
    ]) {
      expect(
        findingsOf(run, key, 'floor_press_with_bench'),
        isEmpty,
        reason: key,
      );
    }
  });

  test('P-SUPERSET-NEARBY: se i due esercizi di un superset non stanno vicini '
      'uno dei due cambia', () {
    expectNone(fuzz(73125, [158]), 'superset_two_places');
  });

  void expectNoneIn(List<String> keys, String criterion) {
    for (final key in keys) {
      expect(findingsOf(run, key, criterion), isEmpty, reason: key);
    }
  }

  test('P-VERTICAL-PULL-TWICE: nel 5 giorni le tirate dall\'alto stanno in due '
      'sedute', () {
    expectNoneIn([
      '5d-general_fitness-45min-full-under_6_months',
      '5d-muscle_gain-60min-full-6_months_2_years',
      '5d-muscle_gain-90min-full-over_2_years',
    ], 'vertical_pull_once');
  });

  test('P-CHEST-ANGLES: una spinta è inclinata anche se per farla cambia il '
      'compagno del superset', () {
    expectNoneIn([
      '2d-muscle_gain-45min-home-6_months_2_years',
      '2d-muscle_gain-45min-home-over_2_years',
      '3d-both-45min-dumbbells-over_2_years',
    ], 'no_incline');
  });

  test('P-SIDE-DELTS-SPREAD: le alzate laterali non stanno in due giorni di '
      'fila', () {
    expectNoneIn([
      '4d-general_fitness-45min-full-under_6_months',
      '4d-muscle_gain-60min-home-under_6_months',
      '4d-fat_loss-90min-home-over_2_years',
    ], 'side_delts_spread');
  });

  test('P-SIDE-DELTS-SPREAD: spostare le alzate laterali non toglie serie al '
      'distretto scelto', () {
    expectNone(
      fuzz(73125, [816, 933, 1262, 1924, 3176, 3203, 3478, 5099]),
      'emphasis_loss',
    );
  });

  test('P-CHEST-ANGLES: il compagno nuovo non ripete un esercizio della '
      'settimana', () {
    for (final MapEntry(:key, :value) in fuzz(73125, [
      1620, 1764, 2468, 2792, 2960, 5596, 5690, //
    ]).entries) {
      expect(
        value.where(
          (f) =>
              f.criterion == 'duplicate_in_week' &&
              '$f'.contains('chest_supported_dumbbell_row'),
        ),
        isEmpty,
        reason: key,
      );
    }
  });

  test('P-VERTICAL-PULL-TWICE: la tirata dall\'alto non va in superset con un '
      'esercizio per i bicipiti e non aggiunge esercizi a chi comincia', () {
    expectNone(fuzz(73126, [3865]), 'superset_shared_muscle');
    expectNone(fuzz(73126, [1519]), 'beginner_too_many_different');
  });
}
