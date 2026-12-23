/// Zone da proteggere ed esercizi esclusi (`P-PROTECT-AREA`,
/// `P-EXCLUDED-EXERCISE`) sulla matrice del giudice senza semi: ogni zona da
/// sola e un gruppo di esercizi esclusi.
library;

import 'package:barbl_engine/barbl_engine.dart';
import 'package:barbl_engine/src/contract/profile.dart'
    show protectedAreaValues;
import 'package:test/test.dart';

import 'judge_matrix.dart';

/// Esercizi tra i più scelti dal motore: escluderli tocca quasi ogni piano, e
/// con soli manubri svuota lo slot dello squat (goblet squat).
const List<String> _excluded = [
  'barbell_bench_press',
  'squat',
  'deadlift',
  'military_press',
  'lat_pulldown',
  'dumbbell_row',
  'goblet_squat',
  'leg_extension',
];

Iterable<Map<String, Object?>> _exercises(Map<String, Object?> plan) sync* {
  for (final s in plan['sessions']! as List) {
    for (final b in (s as Map)['blocks']! as List) {
      for (final e in (b as Map)['exercises']! as List) {
        yield e as Map<String, Object?>;
      }
    }
  }
}

void main() {
  late JudgeRun run;
  late List<Combo> combos;
  setUpAll(() {
    run = JudgeRun.load('../kb');
    combos = [
      for (final c in allCombos())
        if (c.seed == null) c,
    ];
  });

  Map<String, Object?> withLimits(
    Combo c, {
    List<String> areas = const [],
    List<String> excluded = const [],
  }) => {
    ...run.profile(c),
    'schemaVersion': '1.8',
    if (areas.isNotEmpty) 'protectedAreas': areas,
    if (excluded.isNotEmpty) 'excludedExercises': excluded,
  };

  test('un esercizio escluso non compare mai, né tra le alternative', () {
    final found = <String>[];
    var skipped = 0;
    for (final c in combos) {
      final r = generatePlan(withLimits(c, excluded: _excluded), run.kb);
      expect(r, isA<Generated>(), reason: c.key);
      final plan = (r as Generated).plan;
      for (final e in _exercises(plan)) {
        if (_excluded.contains(e['exerciseId'])) {
          found.add('${c.key}: ${e['exerciseId']}');
        }
        for (final a in (e['alternatives'] as List?) ?? const []) {
          if (_excluded.contains((a as Map)['exerciseId'])) {
            found.add('${c.key}: ${a['exerciseId']} tra le alternative');
          }
        }
        final rules = (e['rules'] as List?) ?? const [];
        if (rules.contains('EXCLUDED-EXERCISE')) skipped++;
      }
    }
    expect(found, isEmpty, reason: found.take(20).join('\n'));
    // La motivazione si cita dove la scelta è cambiata.
    expect(skipped, greaterThan(0));
  });

  test('con soli manubri e il goblet squat escluso entra una riserva, il piano '
      'resta', () {
    final c = combos.firstWhere(
      (c) =>
          c.gym == 'dumbbells' &&
          c.days == 4 &&
          c.duration == 60 &&
          c.goal == 'muscle_gain' &&
          c.experience == '6_months_2_years',
    );
    final r = generatePlan(withLimits(c, excluded: ['goblet_squat']), run.kb);
    expect(r, isA<Generated>());
    final ids = {
      for (final e in _exercises((r as Generated).plan)) e['exerciseId'],
    };
    expect(ids, isNot(contains('goblet_squat')));
  });

  for (final area in protectedAreaValues) {
    test('zona protetta $area: meno esercizi che la caricano, nessun piano '
        'rifiutato', () {
      var before = 0;
      var after = 0;
      var cited = 0;
      for (final c in combos) {
        final base = generatePlan(run.profile(c), run.kb);
        final r = generatePlan(withLimits(c, areas: [area]), run.kb);
        expect(r, isA<Generated>(), reason: c.key);
        int stressed(Map<String, Object?> plan) => [
          for (final e in _exercises(plan))
            if (run.kb.exercises[e['exerciseId']]!.jointStress.contains(area))
              e,
        ].length;
        final b = stressed((base as Generated).plan);
        final a = stressed((r as Generated).plan);
        expect(a, lessThanOrEqualTo(b), reason: c.key);
        before += b;
        after += a;
        for (final e in _exercises(r.plan)) {
          final rules = (e['rules'] as List?) ?? const [];
          if (rules.contains('PROTECT-AREA')) cited++;
        }
        // Le alternative non caricano la zona, salvo che non ci sia altro.
        for (final e in _exercises(r.plan)) {
          final alts = [
            for (final x in (e['alternatives'] as List?) ?? const [])
              run.kb.exercises[(x as Map)['exerciseId']]!,
          ];
          final stressing = alts.where((x) => x.jointStress.contains(area));
          if (stressing.isNotEmpty) {
            expect(stressing.length, alts.length, reason: c.key);
          }
        }
      }
      // ignore: avoid_print
      print('$area: esercizi che caricano la zona $before → $after');
      if (before > 0) {
        expect(after, lessThan(before));
        expect(cited, greaterThan(0));
      }
    });
  }

  test('senza limitazioni il piano è identico a quello di prima', () {
    for (final c in combos.take(60)) {
      final a = generatePlan(run.profile(c), run.kb) as Generated;
      final b = generatePlan({
        ...run.profile(c),
        'protectedAreas': <String>[],
        'excludedExercises': <String>[],
      }, run.kb) as Generated;
      expect(b.plan, a.plan, reason: c.key);
    }
  });
}
