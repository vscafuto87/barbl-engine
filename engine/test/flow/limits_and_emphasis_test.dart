/// KB 0.63.0 con la KB vera: esclusi che svuotano uno slot
/// (`P-EXCLUDED-EXERCISE`, `P-SQUAT-RESERVE`), riscaldamento del primo
/// multiarticolare (`P-WARMUP-FIRST-COMPOUND`), enfasi che non toglie serie
/// (`P-EMPHASIS-NO-LOSS`), quadricipiti a 6 giorni (`P-VOL-BAND-CAP`),
/// alternative che reggono le ripetizioni dello slot (`P-REPS-FLOOR`,
/// `P-HINGE-FLOOR`) e due giorni della settimana scelti.
library;

import 'dart:convert';
import 'dart:io';

import 'package:barbl_engine/barbl_engine.dart';
import 'package:barbl_engine/src/bundle/bundle_builder.dart';
import 'package:barbl_engine/src/bundle/eval_runner.dart';
import 'package:test/test.dart';

late KnowledgeBase kb;
final planSchema = File('../kb/contract/plan.schema.json');

const _goals = [
  'muscle_gain',
  'strength',
  'both',
  'general_fitness',
  'fat_loss',
];
const _experiences = ['under_6_months', '6_months_2_years', 'over_2_years'];
const _durations = [45, 60, 75, 90];
const _gyms = ['full', 'home', 'dumbbells'];

typedef _Case = ({
  String goal,
  String experience,
  int days,
  int minutes,
  String gym,
});

Iterable<_Case> _cases({List<int>? days, List<String> gyms = _gyms}) sync* {
  for (final goal in _goals) {
    for (final experience in _experiences) {
      final six = experience == 'over_2_years' && goal != 'general_fitness';
      for (final d in days ?? [2, 3, 4, 5, 6]) {
        if (d == 6 && !six) continue;
        for (final minutes in _durations) {
          for (final gym in gyms) {
            yield (
              goal: goal,
              experience: experience,
              days: d,
              minutes: minutes,
              gym: gym,
            );
          }
        }
      }
    }
  }
}

Map<String, Object?> _plan(
  _Case c, {
  List<String> emphasis = const [],
  List<String> excluded = const [],
  List<String> areas = const [],
}) {
  final result = generatePlan({
    'schemaVersion': '1.10',
    'goal': c.goal,
    'gym': {'type': c.gym, 'equipment': kb.gymTypes[c.gym]},
    'daysPerWeek': c.days,
    'sessionDurationMin': c.minutes,
    'experience': c.experience,
    'knownLoads': <Object?>[],
    if (emphasis.isNotEmpty) 'emphasis': emphasis,
    if (excluded.isNotEmpty) 'excludedExercises': excluded,
    if (areas.isNotEmpty) 'protectedAreas': areas,
  }, kb);
  expect(result, isA<Generated>(), reason: '$c $emphasis $excluded $areas');
  return (result as Generated).plan;
}

Iterable<Map<String, Object?>> _of(Object? session) sync* {
  for (final b in (session! as Map)['blocks']! as List) {
    for (final e in (b as Map)['exercises']! as List) {
      yield e as Map<String, Object?>;
    }
  }
}

Iterable<Map<String, Object?>> _exercises(Map<String, Object?> plan) =>
    (plan['sessions']! as List).expand(_of);

Set<Object?> _rules(Map<String, Object?> plan) => {
  for (final e in _exercises(plan)) ...e['rules']! as List,
};

Map<String, double> _volume(Map<String, Object?> plan, {required bool ramp}) {
  final out = <String, double>{};
  for (final e in _exercises(plan)) {
    final sets =
        (e['sets']! as int) + (ramp ? (e['rampSets'] as int? ?? 0) : 0);
    final muscles = (e['muscles']! as List).cast<String>();
    for (final m in muscles) {
      final weight = m == muscles.first ? kb.primaryWeight : kb.secondaryWeight;
      out[m] = (out[m] ?? 0) + sets * weight;
    }
  }
  return out;
}

/// Il piano con [emphasis] contro quello senza: nessun muscolo scelto perde
/// serie, chi cita EMPHASIS ne ha di più (nella settimana più carica, con la
/// rampa, il distretto non ne ha meno), e un distretto senza un esercizio in più
/// lo dice.
List<String> _emphasisProblems(_Case c, List<String> emphasis) {
  final base = _plan(c);
  final plan = _plan(c, emphasis: emphasis);
  final out = <String>[];
  for (final ramp in [false, true]) {
    final before = _volume(base, ramp: ramp);
    final now = _volume(plan, ramp: ramp);
    for (final id in emphasis) {
      final muscles = kb.emphases[id]!.muscles;
      var gain = 0.0;
      for (final m in muscles) {
        final delta = (now[m] ?? 0) - (before[m] ?? 0);
        gain += delta;
        if (!ramp && delta < -1e-9) out.add('$c $emphasis $m: $delta');
      }
      final added = _exercises(plan).any(
        (e) =>
            ((e['rules']! as List).contains(emphasisRuleId) ||
                (e['rules']! as List).contains(emphasisSetsRuleId)) &&
            muscles.contains((e['muscles']! as List).first),
      );
      if (gain < -1e-9) out.add('$c $emphasis $id: $gain (rampa $ramp)');
      if (!ramp && added && gain <= 1e-9) {
        out.add('$c $emphasis: EMPHASIS senza serie');
      }
      final rules = _rules(plan);
      if (!added &&
          !rules.contains(emphasisNoRoomRuleId) &&
          !rules.contains(emphasisAtCapRuleId)) {
        out.add('$c $emphasis: $id senza una frase');
      }
    }
  }
  return out;
}

void main() {
  setUpAll(() {
    final built = buildBundle(Directory('../kb'));
    expect(built.errors, isEmpty);
    kb = KnowledgeBase.fromJson(built.json);
  });

  group('esercizi esclusi', () {
    test('nessun esercizio due volte nella seduta', () {
      final twice = <String>[];
      for (final c in _cases(days: [5, 6], gyms: ['dumbbells'])) {
        for (final id in ['dumbbell_bench_press', 'dumbbell_floor_press']) {
          for (final s in _plan(c, excluded: [id])['sessions']! as List) {
            final ids = [for (final e in _of(s)) e['exerciseId']];
            if (ids.toSet().length != ids.length) twice.add('$c $id: $ids');
          }
        }
      }
      expect(twice, isEmpty, reason: twice.join('\n'));
    });

    test('goblet squat escluso con soli manubri: entra un affondo o uno '
        'step-up, e lo dice', () {
      final reserves = {
        'dumbbell_reverse_lunge',
        'dumbbell_step_up',
        'dumbbell_walking_lunge',
        'bulgarian_split_squat',
      };
      for (final c in _cases(gyms: ['dumbbells'])) {
        final plan = _plan(c, excluded: ['goblet_squat']);
        expect(
          _exercises(plan).any((e) => reserves.contains(e['exerciseId'])),
          isTrue,
          reason: '$c',
        );
        // Dopo i sei mesi il goblet non è comunque la prima scelta
        // (P-GOBLET-LIMIT): escluderlo non cambia l'esercizio.
        if (c.experience == 'under_6_months') {
          expect(_rules(plan), contains('EXCLUDED-EXERCISE'), reason: '$c');
        }
        final before = _volume(_plan(c), ramp: false)['quadriceps'] ?? 0;
        final now = _volume(plan, ramp: false)['quadriceps'] ?? 0;
        expect(now, greaterThan(before / 2), reason: '$c');
      }
    });

    test('senza limitazioni le riserve non cambiano i piani', () {
      const c = (
        goal: 'muscle_gain',
        experience: 'under_6_months',
        days: 2,
        minutes: 45,
        gym: 'dumbbells',
      );
      expect([
        for (final e in _exercises(_plan(c))) e['exerciseId'],
      ], contains('goblet_squat'));
    });
  });

  test('il primo multiarticolare di ogni seduta si scalda, dentro la durata '
      'scelta', () {
    final cold = <String>[];
    for (final c in _cases(days: [4], gyms: ['dumbbells', 'home'])) {
      for (final excluded in [
        <String>[],
        ['goblet_squat'],
        ['squat', 'goblet_squat'],
      ]) {
        for (final s in _plan(c, excluded: excluded)['sessions']! as List) {
          final first = _of(s)
              .firstWhere((e) => kb.exercises[e['exerciseId']]!.isCompound);
          if (first['warmup'] != true) {
            cold.add(
              '$c $excluded ${(s as Map)['id']}: ${first['exerciseId']}',
            );
          }
          expect(
            (s as Map)['estimatedDurationMin'],
            lessThanOrEqualTo(c.minutes),
          );
        }
      }
    }
    expect(cold, isEmpty, reason: cold.join('\n'));
  });

  test('un\'enfasi non dà mai meno serie del piano senza', () {
    final problems = <String>[];
    for (final c in _cases(gyms: ['full', 'dumbbells'])) {
      for (final id in kb.emphases.keys) {
        problems.addAll(_emphasisProblems(c, [id]));
      }
    }
    expect(problems, isEmpty, reason: problems.take(20).join('\n'));
  });

  test('due enfasi: nessuna delle due perde serie', () {
    final problems = <String>[];
    for (final c in _cases(gyms: ['full'])) {
      for (final pair in [
        ['chest', 'arms'],
        ['glutes_hamstrings', 'back'],
        ['shoulders', 'quadriceps'],
      ]) {
        problems.addAll(_emphasisProblems(c, pair));
      }
    }
    expect(problems, isEmpty, reason: problems.take(20).join('\n'));
  });

  test('quadricipiti a 6 giorni: l\'esercizio entra solo sotto il tetto, '
      'altrimenti il piano dice perché', () {
    final seen = <String>{};
    for (final c in _cases(days: [6])) {
      final plan = _plan(c, emphasis: ['quadriceps']);
      final rules = _rules(plan);
      final cited = {
        emphasisRuleId,
        emphasisSetsRuleId,
        emphasisNoRoomRuleId,
        emphasisAtCapRuleId,
      }.where(rules.contains).toList();
      // Un posto può dare l'esercizio e un altro le serie (P-VARIANT-FAMILY).
      expect(cited, isNotEmpty, reason: '$c');
      expect(
        cited.length == 1 || !cited.contains(emphasisNoRoomRuleId),
        isTrue,
        reason: '$c $cited',
      );
      seen.addAll(cited);
      expect([
        for (final r in plan['rationales']! as List) (r as Map)['ruleId'],
      ], containsAll(cited));
      expect(planSchemaErrors(plan, planSchema), isEmpty);
      if (cited.contains(emphasisRuleId) ||
          cited.contains(emphasisSetsRuleId)) {
        expect(
          _volume(plan, ramp: true)['quadriceps'],
          lessThanOrEqualTo(kb.weeklyVolumeCapFor(c.experience, c.goal)!),
          reason: '$c',
        );
      }
    }
    // Dalla KB 0.64.0 senza posto per un esercizio entrano serie in più
    // (P-EMPHASIS-SETS).
    expect(seen, containsAll([emphasisRuleId, emphasisSetsRuleId]));
    expect(seen, contains(emphasisAtCapRuleId));
  });

  test('senza enfasi al tetto il piano non porta EMPHASIS-AT-CAP', () {
    final plan = _plan((
      goal: 'muscle_gain',
      experience: '6_months_2_years',
      days: 4,
      minutes: 60,
      gym: 'full',
    ));
    expect([
      for (final r in plan['rationales']! as List) (r as Map)['ruleId'],
    ], isNot(contains(emphasisAtCapRuleId)));
  });

  test('le alternative reggono le ripetizioni dello slot', () {
    final bad = <String>[];
    for (final c in _cases()) {
      if (c.minutes != 60) continue;
      for (final e in _exercises(_plan(c))) {
        final reps = e['reps']! as Map;
        for (final a in e['alternatives'] as List? ?? const []) {
          final alt = kb.exercises[(a as Map)['exerciseId']]!;
          final max = alt.repsCeiling?.max;
          final min = alt.repsFloor?.min;
          if ((max != null && (reps['max'] as int) > max) ||
              (min != null && (reps['min'] as int) < min)) {
            bad.add('$c ${e['exerciseId']} $reps: ${alt.id}');
          }
        }
      }
    }
    expect(bad, isEmpty, reason: bad.take(20).join('\n'));
  });

  test('lo schema del profilo ammette due giorni scelti', () {
    final schema = jsonDecode(
      File('../kb/contract/profile.schema.json').readAsStringSync(),
    ) as Map<String, Object?>;
    final weekdays =
        (schema['properties']! as Map)['weekdays'] as Map<String, Object?>;
    expect(weekdays['minItems'], 2);
  });

  test('EMPHASIS-TRADE non promette la parte alta della fascia', () {
    final r = kb.rationales.singleWhere((r) => r.ruleId == emphasisTradeRuleId);
    expect(jsonEncode([r.textIt, r.textEn]), isNot(contains('parte alta')));
    expect(jsonEncode([r.textIt, r.textEn]), isNot(contains('upper part')));
  });
}
