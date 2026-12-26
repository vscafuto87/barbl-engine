import 'dart:convert';
import 'dart:io';

import 'package:barbl_engine/barbl_engine.dart';
import 'package:barbl_engine/src/bundle/bundle_builder.dart';
import 'package:barbl_engine/src/generate/choose_exercises.dart';
import 'package:barbl_engine/src/generate/spread_isolations.dart';
import 'package:test/test.dart';

import '../judge/judge_matrix.dart';
import '../support/profiles.dart';

/// Ogni passo che riempie la seduta (`parameters/sessionFill`, KB 0.64.0) si
/// prova per confronto: gli stessi profili con la KB vera e con la KB a cui
/// manca solo quel valore. Se un passo smette di agire, il confronto lo dice.
void main() {
  final bundle = buildBundle(Directory('../kb')).json;
  final run = JudgeRun.load('../kb');
  final kb = run.kb;

  KnowledgeBase without(String value) {
    final json = jsonDecode(jsonEncode(bundle)) as Map<String, Object?>;
    final fill =
        (json['parameters']! as Map)['sessionFill'] as Map<String, Object?>;
    (fill['values']! as Map).remove(value);
    return KnowledgeBase.fromJson(json);
  }

  final cases = [
    for (final c in allCombos())
      if (c.seed == null && (c.gym != 'home')) c,
  ];

  Map<String, Object?> plan(Combo c, KnowledgeBase kb, {String? emphasis}) {
    final p = Map<String, Object?>.of(run.profile(c));
    if (emphasis != null) {
      p['emphasis'] = [emphasis];
      if (const {'1.0', '1.1'}.contains(p['schemaVersion'])) {
        p['schemaVersion'] = '1.2';
      }
    }
    return (generatePlan(p, kb) as Generated).plan;
  }

  /// Serie che mancano ai muscoli della fascia per arrivare al minimo.
  double deficit(Combo c, Map<String, Object?> plan) {
    final v = weekSets(plan, kb);
    var total = 0.0;
    for (final m in kb.trimProtectedMuscles) {
      final gap = (kb.weeklyVolumeMinFor(m, c.goal) ?? 0) - (v[m] ?? 0);
      if (gap > 0) total += gap;
    }
    return total;
  }

  List<Map<String, Object?>> exercises(Map<String, Object?> session) => [
    for (final b in session['blocks']! as List)
      for (final e in (b as Map)['exercises'] as List)
        if ((e as Map)['optional'] != true) e.cast<String, Object?>(),
  ];

  Iterable<Map<String, Object?>> sessions(Map<String, Object?> plan) =>
      (plan['sessions']! as List).cast<Map<String, Object?>>();

  test('P-VOL-RAISE e P-SUPERSET-TRIM: meno serie mancanti alla fascia', () {
    final noRaise = without('raiseMaxSets');
    final noPairs = without('trimMaxSupersets');
    var now = 0.0;
    var plain = 0.0;
    var single = 0.0;
    for (final c in cases) {
      if (c.goal == 'strength') continue;
      now += deficit(c, plan(c, kb));
      plain += deficit(c, plan(c, noRaise));
      single += deficit(c, plan(c, noPairs));
    }
    expect(now, lessThan(plain));
    expect(now, lessThan(single));
  });

  test('P-VOL-RAISE: nessun esercizio oltre il massimo di serie', () {
    for (final c in cases) {
      if (c.goal == 'strength') continue;
      for (final s in sessions(plan(c, kb))) {
        for (final e in exercises(s)) {
          final muscle = (e['muscles']! as List).first as String;
          expect(
            e['sets'],
            lessThanOrEqualTo(kb.raiseMaxSetsFor(muscle)!),
            reason: '$c',
          );
        }
      }
    }
  });

  test('P-SESSION-MAX-EXERCISES: il massimo per livello, che senza il valore '
      'si supera', () {
    final free = without('maxExercises');
    var over = 0;
    for (final c in cases) {
      // Per un muscolo sotto il minimo chi comincia arriva a 9
      // (`maxExercisesNeeded`, P-NOVICE-SESSION).
      final most = kb.maxExercisesNeededFor(c.experience)!;
      for (final s in sessions(plan(c, kb))) {
        expect(exercises(s).length, lessThanOrEqualTo(most), reason: '$c');
      }
      over += sessions(plan(c, free))
          .where((s) => exercises(s).length > most)
          .length;
    }
    expect(over, greaterThan(0));
  });

  test('P-SWAP-FALLBACK: meno della metà degli esercizi senza sostituto', () {
    final free = without('swapFallbackMax');
    int empty(KnowledgeBase kb) => [
      for (final c in cases)
        for (final s in sessions(plan(c, kb)))
          for (final e in exercises(s))
            if ((e['alternatives'] as List? ?? const []).isEmpty) e,
    ].length;
    expect(empty(kb), lessThan(empty(free) / 2));
  });

  test('P-EMPHASIS-SETS: senza posto per un esercizio il distretto riceve '
      'serie, e solo i suoi esercizi citano la regola', () {
    var cited = 0;
    for (final c in cases) {
      if (c.experience != '6_months_2_years' || c.goal != 'muscle_gain') {
        continue;
      }
      for (final id in ['chest', 'quadriceps', 'arms']) {
        final muscles = kb.emphases[id]!.muscles;
        final p = plan(c, kb, emphasis: id);
        final raised = [
          for (final s in sessions(p))
            for (final e in exercises(s))
              if ((e['rules']! as List).contains('EMPHASIS-SETS')) e,
        ];
        if (raised.isEmpty) continue;
        cited++;
        for (final e in raised) {
          expect(muscles, contains((e['muscles']! as List).first));
        }
        final base = weekSets(plan(c, kb), kb);
        final now = weekSets(p, kb);
        double total(Map<String, double> v) =>
            muscles.fold(0, (sum, m) => sum + (v[m] ?? 0));
        expect(total(now), greaterThan(total(base)), reason: '${c.key} $id');
        expect([
          for (final r in p['rationales']! as List) (r as Map)['ruleId'],
        ], contains('EMPHASIS-SETS'));
      }
    }
    expect(cited, greaterThan(5));
  });

  group('P-ISOLATION-SPREAD', () {
    final profile = testProfile(sessionDurationMin: 90);
    final prescription = kb.prescriptions.firstWhere(
      (p) => p.id == 'muscle_gain',
    );
    final session = kb.templates.first.sessions.first;
    ChosenBlock block(String id) {
      final x = kb.exercises[id]!;
      return ChosenBlock('single', null, [
        ChosenSlot(
          KbSlot(
            pattern: x.pattern,
            role: x.isCompound ? 'secondary' : 'accessory',
            candidates: [id],
            askLoad: false,
            repsOverride: null,
          ),
          x,
        ),
      ]);
    }

    List<String> order(List<String> ids) => [
      for (final b in spreadIsolations(
        [
          ChosenSession(session, [for (final id in ids) block(id)]),
        ],
        profile,
        prescription,
        kb,
      ).single.blocks)
        b.slots.single.exercise.id,
    ];

    test('due isolamenti dello stesso muscolo si separano', () {
      final out = order([
        'squat',
        'dumbbell_curl',
        'hammer_curl',
        'dumbbell_lateral_raise',
      ]);
      expect(out.first, 'squat');
      expect(
        (out.indexOf('dumbbell_curl') - out.indexOf('hammer_curl')).abs(),
        greaterThan(1),
      );
    });

    test('un multiarticolare in coda passa prima del suo isolamento', () {
      final out = order(['squat', 'dumbbell_fly', 'dumbbell_bench_press']);
      expect(
        out.indexOf('dumbbell_bench_press'),
        lessThan(out.indexOf('dumbbell_fly')),
      );
    });

    test('un ordine già buono non cambia', () {
      const ids = ['squat', 'dumbbell_curl', 'dumbbell_lateral_raise'];
      expect(order(ids), ids);
    });
  });

  test('dentro un superset l’hip thrust con il bilanciere viene prima di un '
      'isolamento piccolo (P-HIP-THRUST-COMPOUND)', () {
    final run = JudgeRun.load('../kb');
    final late = [
      for (final c in allCombos())
        if (c.key.startsWith('3d-both-75min') ||
            c.key.startsWith('3d-muscle_gain-60min'))
          for (final session
              in (generatePlan(
                    run.profile(c),
                    run.kb,
                  ) as Generated).plan['sessions']!
                  as List)
            for (final block in (session as Map)['blocks']! as List)
              if ((block as Map)['exercises'] case final List exercises)
                for (final (i, e) in exercises.indexed)
                  if (i > 0 &&
                      '${(e as Map)['exerciseId']}'.startsWith(
                        'barbell_hip_thrust',
                      ) &&
                      '${(exercises[i - 1] as Map)['exerciseId']}'.contains(
                        RegExp('raise'),
                      ))
                    '${c.key} ${session['id']}',
    ];
    expect(late, isEmpty);
  });
}
