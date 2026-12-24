/// «Continua e progredisci» con la KB vera: un multiarticolare tenuto non
/// finisce in due slot al posto di un altro tenuto. E, nella stessa matrice,
/// nessun esercizio ripetuto in una seduta per una zona da proteggere e
/// lettere dei superset in ordine.
library;

import 'package:barbl_engine/barbl_engine.dart';
import 'package:test/test.dart';

import '../judge/judge_matrix.dart';

Iterable<Map<String, Object?>> _sessions(Map<String, Object?> plan) =>
    (plan['sessions']! as List).cast<Map<String, Object?>>();

List<String> _ids(Map<String, Object?> session, [String? rule]) => [
  for (final b in session['blocks']! as List)
    for (final e in (b as Map)['exercises'] as List)
      if (rule == null || ((e as Map)['rules'] as List).contains(rule))
        (e as Map)['exerciseId'] as String,
];

void main() {
  final run = JudgeRun.load('../kb');
  final combos = [
    for (final c in allCombos())
      if (c.seed == 1 && c.goal == 'muscle_gain') c,
  ];

  Map<String, Object?> plan(Combo c, Map<String, Object?> extra) =>
      (generatePlan({...run.profile(c), ...extra}, run.kb) as Generated).plan;

  test('un esercizio tenuto ha un solo posto nella settimana', () {
    for (final c in combos) {
      final before = plan(c, const {});
      final keep = {
        for (final s in _sessions(before))
          for (final id in _ids(s))
            if (run.kb.exercises[id]!.isCompound) id,
      };
      final after = plan(c, {
        'schemaVersion': c.days == 2 ? '1.9' : '1.7',
        'variantSeed': 7,
        'previousCycle': {'keep': keep.toList(), 'avoid': <String>[]},
      });
      final kept = [
        for (final s in _sessions(after)) ..._ids(s, 'NEXT-CYCLE-KEEP'),
      ];
      expect(kept, isNotEmpty, reason: c.key);
      expect(kept.toSet().length, kept.length, reason: '${c.key}: $kept');
    }
  });

  test('principiante, 3 giorni da 60 minuti: le due spinte salite restano', () {
    const c = Combo(3, 60, 'muscle_gain', 'full', 'under_6_months', 1);
    final after = plan(c, {
      'schemaVersion': '1.7',
      'previousCycle': {
        'keep': ['smith_machine_incline_press', 'close_grip_bench_press'],
        'avoid': <String>[],
      },
    });
    final all = [for (final s in _sessions(after)) ..._ids(s)];
    expect(
      all.where((id) => id == 'smith_machine_incline_press'),
      hasLength(1),
    );
    expect(all.where((id) => id == 'close_grip_bench_press'), hasLength(1));
  });

  test('zone da proteggere: nessun esercizio due volte nella seduta', () {
    for (final c in combos) {
      for (final area in ['knee', 'shoulder', 'lower_back']) {
        final p = plan(c, {
          'schemaVersion': c.days == 2 ? '1.9' : '1.8',
          'protectedAreas': [area],
        });
        for (final s in _sessions(p)) {
          final ids = _ids(s);
          expect(
            ids.toSet().length,
            ids.length,
            reason: '${c.key} $area ${s['id']}: $ids',
          );
        }
      }
    }
  });

  test('le lettere dei superset seguono l\'ordine della seduta', () {
    for (final c in combos) {
      for (final s in _sessions(plan(c, const {}))) {
        final labels = [
          for (final b in s['blocks']! as List)
            if ((b as Map)['type'] == 'superset') b['label'] as String,
        ];
        expect(labels, [
          for (var i = 0; i < labels.length; i++) String.fromCharCode(65 + i),
        ], reason: '${c.key} ${s['id']}');
      }
    }
  });
}
