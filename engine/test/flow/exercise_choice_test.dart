import 'dart:convert';
import 'dart:io';

import 'package:barbl_engine/barbl_engine.dart';
import 'package:barbl_engine/src/bundle/bundle_builder.dart';
import 'package:test/test.dart';

import '../judge/judge_matrix.dart';

/// La scelta tra esercizi simili (`parameters/exerciseChoice`, KB 0.65.0 e 0.66.0) e i
/// superset praticabili, su profili di ogni tipo; con la KB senza quei valori
/// gli stessi profili danno i difetti che le regole tolgono.
void main() {
  final bundle = buildBundle(Directory('../kb')).json;
  final run = JudgeRun.load('../kb');
  final kb = run.kb;
  final cases = [
    for (final c in allCombos())
      if (c.seed == null || c.seed == 3) c,
  ];

  KnowledgeBase without(String group, List<String> values) {
    final json = jsonDecode(jsonEncode(bundle)) as Map<String, Object?>;
    final all = ((json['parameters']! as Map)[group] as Map)['values']! as Map;
    values.forEach(all.remove);
    return KnowledgeBase.fromJson(json);
  }

  Map<String, Object?> plan(Combo c, KnowledgeBase kb) =>
      (generatePlan(run.profile(c), kb) as Generated).plan;

  Iterable<Map<String, Object?>> sessions(Map<String, Object?> plan) =>
      (plan['sessions']! as List).cast<Map<String, Object?>>();
  List<String> ids(Map<String, Object?> session) => [
    for (final b in session['blocks']! as List)
      for (final e in (b as Map)['exercises'] as List)
        (e as Map)['exerciseId'] as String,
  ];

  /// Coppie della stessa famiglia nella stessa seduta.
  List<String> alike(KnowledgeBase used) => [
    for (final c in cases)
      for (final s in sessions(plan(c, used)))
        for (final (i, a) in ids(s).indexed)
          for (final b in ids(s).skip(i + 1))
            if (kb.sameFamily(a, b)) '${c.key} ${s['id']}: $a e $b',
  ];

  test('P-VARIANT-FAMILY: mai due esercizi quasi uguali nella seduta', () {
    expect(alike(kb), isEmpty);
    expect(alike(without('exerciseChoice', ['families'])), isNotEmpty);
  });

  test('P-BEGINNER-FAMILIAR: chi comincia ha le versioni comuni', () {
    int rare(KnowledgeBase used) => [
      for (final c in cases)
        if (c.experience == 'under_6_months' && c.gym == 'full')
          for (final s in sessions(plan(c, used)))
            ...ids(s).where(kb.uncommonExercises.contains),
    ].length;
    expect(rare(kb), 0);
    expect(rare(without('exerciseChoice', ['uncommon'])), greaterThan(100));
  });

  test('P-BEGINNER-FAMILIAR: le varianti restano tra le alternative', () {
    final offered = {
      for (final c in cases)
        if (c.experience == 'under_6_months')
          for (final s in sessions(plan(c, kb)))
            for (final b in s['blocks']! as List)
              for (final e in (b as Map)['exercises'] as List)
                for (final a in ((e as Map)['alternatives'] as List? ?? []))
                  (a as Map)['exerciseId'],
    };
    expect(offered.intersection(kb.uncommonExercises), isNotEmpty);
  });

  test('P-SUPERSET-PRACTICAL: niente avambracci in superset, né stacchi per '
      'chi comincia', () {
    int awkward(KnowledgeBase used) {
      var n = 0;
      for (final c in cases) {
        for (final s in sessions(plan(c, used))) {
          for (final b in s['blocks']! as List) {
            if ((b as Map)['type'] != 'superset') continue;
            for (final e in b['exercises'] as List) {
              final x = kb.exercises[(e as Map)['exerciseId']]!;
              if (x.pattern == 'forearm_isolation' ||
                  (c.experience == 'under_6_months' && x.pattern == 'hinge')) {
                n++;
              }
            }
          }
        }
      }
      return n;
    }

    expect(awkward(kb), 0);
    expect(
      awkward(without('sessionFill', ['soloPatterns', 'beginnerSoloPatterns'])),
      greaterThan(0),
    );
  });

  test('P-SCHEDULE-A-FIRST: la seduta A prima della B, con ogni scelta dei '
      'giorni', () {
    const days = ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'];
    void check(Map<String, Object?> plan, String where) {
      final at = {
        for (final e in plan['schedule']! as List)
          (e as Map)['sessionId'] as String: days.indexOf(e['day'] as String),
      };
      for (final a in at.keys.where((k) => k.endsWith('_a'))) {
        final b = '${a.substring(0, a.length - 1)}b';
        if (at[b] case final day?) {
          expect(at[a], lessThan(day), reason: '$where $a');
        }
      }
    }

    for (final c in cases) {
      check(plan(c, kb), c.key);
    }
    const c = Combo(4, 60, 'muscle_gain', 'full', '6_months_2_years', null);
    for (var skip = 0; skip < days.length; skip++) {
      final chosen = [
        for (final (i, d) in days.indexed)
          if (i != skip && i != (skip + 3) % 7 && i != (skip + 5) % 7) d,
      ];
      final p = generatePlan({
        ...run.profile(c),
        'schemaVersion': '1.5',
        'weekdays': chosen,
      }, kb);
      check((p as Generated).plan, '$chosen');
    }
  });

  test('P-CALVES-FLOOR: polpacci in ogni full body da 60 minuti', () {
    for (final c in cases) {
      if (c.days > 3 || c.duration < 60 || c.goal == 'strength') continue;
      final sets = weekSets(plan(c, kb), kb)['calves'] ?? 0;
      expect(sets, greaterThanOrEqualTo(2), reason: c.key);
    }
  });
}
