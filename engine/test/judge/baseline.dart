/// Baseline del giudice: cosa si misura e come si confronta. Un errore deve
/// restare a zero; un avviso non può crescere, né il punteggio scendere.
library;

import 'judge_matrix.dart';
import 'plan_judge.dart';
import 'scorecard.dart';
import 'wide_profiles.dart';

const String baselinePath = 'test/judge/baseline.json';

/// Fuzz dei test: piccolo e fisso. Uno più grande si lancia dallo strumento.
const int testFuzzSeed = 20261223;
const int testFuzzCount = 400;

/// Le due popolazioni della baseline: la matrice dell'onboarding e i profili
/// larghi (copertura a coppie più fuzz fisso).
Map<String, Object?> measureBaseline(JudgeRun run) => {
  'matrix': section(run.judgeAll()),
  'wide': measureWide(run),
};

Map<String, Object?> measureWide(JudgeRun run) {
  final notCovered = <String>[];
  final judged = run.judgeWide(
    [
      ...coveringCases(run.kb, 2),
      ...fuzzCases(run.kb, seed: testFuzzSeed, count: testFuzzCount),
    ],
    schema: planSchema('../kb'),
    notCovered: notCovered,
  );
  return {...section(judged), 'notCovered': notCovered.length};
}

Map<String, Object?> section(Map<String, List<Finding>> judged) => {
  'plans': judged.length,
  'score': scoreStats(judged.values),
  'criteria': summarize(judged),
};

/// Dove [now] è peggio di [baseline]; vuoto = nessuna regressione.
List<String> regressions(
  Map<String, Object?> now,
  Map<String, Object?> baseline,
) {
  final worse = <String>[];
  if (now['plans'] != baseline['plans']) {
    worse.add('piani: ${now['plans']} invece di ${baseline['plans']}');
  }
  if (((now['notCovered'] as num?) ?? 0) >
      ((baseline['notCovered'] as num?) ?? 0)) {
    worse.add('non coperti: ${now['notCovered']}');
  }
  final score = now['score']! as Map;
  final before = baseline['score']! as Map;
  for (final k in ['mean', 'p5', 'min']) {
    if ((score[k] as num) < (before[k] as num)) {
      worse.add('punteggio $k: ${score[k]} < ${before[k]}');
    }
  }
  final counts = now['criteria']! as Map;
  final expected = baseline['criteria']! as Map;
  for (final id in criteria.keys) {
    final c = counts[id] as Map;
    if (criteria[id]!.severity == Severity.error) {
      if (c['findings'] != 0) worse.add('errore $id: ${c['findings']}');
      continue;
    }
    final b = expected[id] as Map?;
    if (b == null) {
      worse.add('$id: manca nella baseline');
      continue;
    }
    for (final k in ['plans', 'findings']) {
      if ((c[k] as num) > (b[k] as num)) {
        worse.add('$id.$k: ${c[k]} > ${b[k]}');
      }
    }
  }
  return worse;
}
