/// Enfasi con la KB vera: piani senza enfasi invariati, piani con enfasi
/// validi, durata rispettata, ordine stabile, palestra a soli manubri.
library;

import 'dart:convert';
import 'dart:io';

import 'package:barbl_engine/barbl_engine.dart';
import 'package:barbl_engine/src/bundle/bundle_builder.dart';
import 'package:barbl_engine/src/bundle/eval_runner.dart';
import 'package:test/test.dart';

import '../support/superset_fill.dart';

late KnowledgeBase kb;

/// La stessa KB senza enfasi e senza la motivazione EMPHASIS: dà i piani di
/// prima dell'enfasi.
late KnowledgeBase kbWithoutEmphasis;
final planSchema = File('../kb/contract/plan.schema.json');

const List<String> _full = [
  'barbell',
  'rack',
  'bench',
  'dumbbells',
  'machines',
  'cables',
  'smith_machine',
];
const List<String> _dumbbells = ['dumbbells', 'bench'];

Map<String, Object?> _golden(String name) =>
    jsonDecode(File('../kb/golden/$name').readAsStringSync())
        as Map<String, Object?>;

Map<String, Object?> profile({
  int days = 5,
  int minutes = 60,
  String goal = 'muscle_gain',
  String gymType = 'full',
  List<String> equipment = _full,
  List<String>? emphasis,
}) {
  final json = _golden('profile-5d-45min.json');
  json['daysPerWeek'] = days;
  json['sessionDurationMin'] = minutes;
  json['goal'] = goal;
  final gym = json['gym']! as Map<String, Object?>;
  gym['type'] = gymType;
  gym['equipment'] = equipment;
  if (emphasis != null) {
    json['schemaVersion'] = '1.2';
    json['emphasis'] = emphasis;
  }
  return json;
}

Map<String, Object?> plan(Map<String, Object?> profileJson) {
  final result = generatePlan(profileJson, kb);
  expect(result, isA<Generated>());
  final generated = (result as Generated).plan;
  expect(planSchemaErrors(generated, planSchema), isEmpty);
  return generated;
}

/// Esercizi aggiunti per enfasi (con la regola EMPHASIS), per seduta.
Map<String, List<String>> emphasisExercises(Map<String, Object?> p) {
  final out = <String, List<String>>{};
  for (final s in p['sessions']! as List) {
    final m = s as Map;
    for (final b in m['blocks'] as List) {
      for (final e in (b as Map)['exercises'] as List) {
        final ex = e as Map;
        if ((ex['rules'] as List).contains('EMPHASIS')) {
          out
              .putIfAbsent(m['id'] as String, () => [])
              .add(ex['exerciseId'] as String);
        }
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
    final without = Map<String, Object?>.of(built.json)..remove('emphasis');
    without['rationales'] = Map<String, Object?>.of(
      built.json['rationales']! as Map<String, Object?>,
    )..remove('EMPHASIS');
    kbWithoutEmphasis = KnowledgeBase.fromJson(without);
    expect(kbWithoutEmphasis.emphases, isEmpty);
  });

  test('senza enfasi il piano è identico a quello di una KB senza enfasi', () {
    for (final name in [
      'profile-example.json',
      'profile-3d.json',
      'profile-4d-strength.json',
      'profile-5d-45min.json',
    ]) {
      final json = _golden(name);
      final before = generatePlan(json, kbWithoutEmphasis);
      final now = generatePlan(json, kb);
      expect(before, isA<Generated>(), reason: name);
      expect(now, isA<Generated>(), reason: name);
      final expected = jsonEncode((before as Generated).plan);
      expect(jsonEncode((now as Generated).plan), expected, reason: name);

      // Profilo 1.2 con emphasis vuota: stesso piano.
      final empty = _golden(name)
        ..['schemaVersion'] = '1.2'
        ..['emphasis'] = <Object?>[];
      final withEmpty = generatePlan(empty, kb) as Generated;
      expect(jsonEncode(withEmpty.plan), expected, reason: name);
    }
  });

  test('5 giorni da 60 minuti, glutei e femorali più braccia', () {
    final p = plan(profile(emphasis: ['glutes_hamstrings', 'arms']));
    // Dalla KB 0.42.0 l'estensione del gomito in Upper torna a entrare: il
    // deltoide laterale ha le sue alzate garantite (P-SIDE-DELTS-FLOOR).
    expect(emphasisExercises(p), {
      'pull': ['hammer_curl'],
      'legs': ['barbell_hip_thrust'],
      'upper': ['overhead_cable_triceps_extension'],
    });
    for (final s in p['sessions']! as List) {
      expect((s as Map)['estimatedDurationMin'] as num, lessThanOrEqualTo(60));
    }
    final ruleIds = [
      for (final r in p['rationales']! as List) (r as Map)['ruleId'],
    ];
    expect(ruleIds, contains('EMPHASIS'));
  });

  test('sedute già piene a 45 minuti: l\'enfasi entra solo facendo posto', () {
    for (final emphasis in [
      ['glutes_hamstrings'],
      ['shoulders'],
      ['arms'],
      ['glutes_hamstrings', 'arms'],
    ]) {
      final p = plan(profile(minutes: 45, emphasis: emphasis));
      for (final s in p['sessions']! as List) {
        expect(
          (s as Map)['estimatedDurationMin'] as num,
          lessThanOrEqualTo(45),
        );
      }
      // Ogni distretto o ha un esercizio dell'enfasi (entrato facendo posto,
      // P-EMPHASIS-TRADE) o il piano dice che non c'è posto.
      final rules = [
        for (final s in p['sessions']! as List)
          for (final b in (s as Map)['blocks'] as List)
            for (final e in (b as Map)['exercises'] as List)
              ...((e as Map)['rules'] as List),
      ];
      final added = emphasisExercises(p).values.expand((e) => e).toList();
      for (final district in emphasis) {
        final muscles = kb.emphases[district]!.muscles;
        final placed = added.any(
          (id) => muscles.contains(kb.exercises[id]!.primaryMuscle),
        );
        expect(
          placed ||
              rules.contains('EMPHASIS-SETS') ||
              rules.contains('EMPHASIS-NO-ROOM'),
          isTrue,
          reason: '$emphasis $district',
        );
      }
    }
  });

  test('due enfasi: ordine del profilo e durata', () {
    // Upper ha un posto per le spalle e uno per le braccia: a 90 minuti
    // entrano entrambi, nell'ordine del profilo; a 60 minuti le sedute
    // restano nel tempo, con quello che ci sta.
    final c = plan(profile(minutes: 90, emphasis: ['arms', 'shoulders']));
    expect(emphasisExercises(c)['upper'], [
      'overhead_cable_triceps_extension',
      'dumbbell_rear_delt_fly',
    ]);
    final d = plan(profile(minutes: 90, emphasis: ['shoulders', 'arms']));
    expect(emphasisExercises(d)['upper'], [
      'dumbbell_rear_delt_fly',
      'overhead_cable_triceps_extension',
    ]);
    final a = plan(profile(emphasis: ['shoulders', 'arms']));
    for (final (p, limit) in [(a, 60), (c, 90), (d, 90)]) {
      for (final s in p['sessions']! as List) {
        expect(
          (s as Map)['estimatedDurationMin'] as num,
          lessThanOrEqualTo(limit),
        );
      }
    }
  });

  test(
    '4 giorni da 60 minuti, petto e braccia: l\'enfasi fa posto o lo dice',
    () {
      // Caso misurato prima della KB 0.40.0: le sedute erano piene e l'enfasi
      // si scartava in silenzio, con le stesse serie del piano senza enfasi.
      final p = plan(profile(days: 4, emphasis: ['chest', 'arms']));
      final base = plan(profile(days: 4));
      final rules = <String, List<String>>{};
      for (final s in p['sessions']! as List) {
        for (final b in (s as Map)['blocks'] as List) {
          for (final e in (b as Map)['exercises'] as List) {
            for (final r in (e as Map)['rules'] as List) {
              rules
                  .putIfAbsent(r as String, () => [])
                  .add(e['exerciseId'] as String);
            }
          }
        }
      }
      // Dalla KB 0.42.0 le sedute da 60 minuti hanno le alzate laterali
      // garantite (P-SIDE-DELTS-FLOOR) e il dorso non cede serie alle braccia
      // se scenderebbe sotto il muscolo piccolo che ne ha di più
      // (P-EMPHASIS-TRADE): né il petto né le braccia trovano posto, e il
      // piano lo dice per entrambi. Dalla KB 0.64.0 un distretto senza posto
      // per un esercizio in più può ricevere serie agli esercizi che ha
      // (P-EMPHASIS-SETS).
      expect(
        (rules['EMPHASIS-NO-ROOM'] ?? const []).length +
            (rules['EMPHASIS-SETS'] ?? const []).length,
        greaterThanOrEqualTo(2),
      );
      double sets(Map<String, Object?> plan, String muscle) {
        var total = 0.0;
        for (final s in plan['sessions']! as List) {
          for (final b in (s as Map)['blocks'] as List) {
            for (final e in (b as Map)['exercises'] as List) {
              final m = (e as Map)['muscles'] as List;
              final n = (e['sets'] as num).toDouble();
              if (m.first == muscle) total += n;
              if (m.skip(1).contains(muscle)) total += n / 2;
            }
          }
        }
        return total;
      }

      // Il petto, scelto, non perde serie; il dorso può cederne finché resta
      // nella fascia (P-EMPHASIS-TRADE).
      expect(sets(p, 'chest'), greaterThanOrEqualTo(sets(base, 'chest')));
      expect(sets(p, 'back'), greaterThanOrEqualTo(10));
      for (final s in p['sessions']! as List) {
        expect(
          (s as Map)['estimatedDurationMin'] as num,
          lessThanOrEqualTo(60),
        );
      }
    },
  );

  test('4 giorni da 75 minuti, petto e braccia: le estensioni restano', () {
    // Prima della KB 0.40.0 l'enfasi prendeva il posto delle estensioni dei
    // polpacci e delle spalle; ora le estensioni si decidono prima.
    // I superset di riempimento vengono dopo l'enfasi e usano il tempo che
    // resta (P-SUPERSET-FILL): il confronto è sul piano senza di loro.
    final p = withoutSupersetFill(
      plan(profile(days: 4, minutes: 75, emphasis: ['chest', 'arms'])),
    );
    final base = withoutSupersetFill(plan(profile(days: 4, minutes: 75)));
    int calves(Map<String, Object?> plan) => [
      for (final s in plan['sessions']! as List)
        for (final b in (s as Map)['blocks'] as List)
          for (final e in (b as Map)['exercises'] as List)
            if (((e as Map)['muscles'] as List).first == 'calves')
              (e['sets'] as num).toInt(),
    ].fold(0, (a, b) => a + b);
    // I polpacci possono cedere serie all'enfasi, ma restano nella fascia
    // (P-EMPHASIS-TRADE).
    expect(calves(base), greaterThanOrEqualTo(kb.weeklyVolumeMin!));
    expect(calves(p), greaterThanOrEqualTo(kb.weeklyVolumeMin!));
    // Dalla KB 0.41.0 il deltoide laterale è protetto dal taglio
    // (P-VOL-DELT-HEADS): l'alzata laterale delle estensioni entra in Upper A
    // prendendo serie alle braccia. Dalla KB 0.64.0 l'enfasi senza posto per
    // un esercizio dà serie a quelli che ci sono (P-EMPHASIS-SETS): ogni
    // distretto ne ha di più o il piano dice che non c'è posto.
    final cited = {
      for (final s in p['sessions']! as List)
        for (final b in (s as Map)['blocks'] as List)
          for (final e in (b as Map)['exercises'] as List)
            ...((e as Map)['rules'] as List),
    };
    expect(cited, anyOf(contains('EMPHASIS'), contains('EMPHASIS-SETS')));
    final upperA = (p['sessions']! as List).firstWhere(
      (s) => (s as Map)['id'] == 'upper_a',
    ) as Map;
    expect([
      for (final b in upperA['blocks'] as List)
        for (final e in (b as Map)['exercises'] as List)
          ((e as Map)['muscles'] as List).first,
    ], contains('side_delts'));
  });

  test('palestra a soli manubri: ogni posto ha un esercizio disponibile', () {
    final templateByDays = {for (final t in kb.templates) t.daysPerWeek: t.id};
    for (final days in [3, 4, 5]) {
      for (final emphasis in kb.emphases.keys) {
        final p = plan(
          profile(
            days: days,
            minutes: 90,
            gymType: 'dumbbells',
            equipment: _dumbbells,
            emphasis: [emphasis],
          ),
        );
        final placements =
            kb.emphases[emphasis]!.placements[templateByDays[days]]!;
        final added = emphasisExercises(p);
        // Eccezioni: con i soli manubri la seduta ha già tutti gli esercizi
        // disponibili del posto, e l'enfasi non li ripete. Dalla KB 0.51.0 il
        // rematore a gomito largo dà all'enfasi della schiena a 4 giorni un
        // esercizio in più, quindi lì l'enfasi c'è (a 5 giorni nella seduta Upper).
        final skipped =
            const {
              // Dalla KB 0.40.0 le estensioni vengono prima dell'enfasi:
              // l'alzata posteriore con manubri è già un'estensione.
              '4 shoulders': {'upper_b'},
              '5 back': {'pull'},
            }['$days $emphasis'] ??
            const <String>{};
        // Un posto con solo esercizi quasi uguali a quelli della seduta diventa
        // serie in più (P-VARIANT-FAMILY, P-EMPHASIS-SETS).
        final rules = [
          for (final s in p['sessions']! as List)
            for (final b in (s as Map)['blocks'] as List)
              for (final e in (b as Map)['exercises'] as List)
                ...(e as Map)['rules'] as List,
        ];
        final free = {
          for (final pl in placements)
            if (!skipped.contains(pl.session)) pl.session,
        };
        expect(free.containsAll(added.keys), isTrue, reason: '$added');
        if (added.keys.toSet().length < free.length) {
          expect(
            rules,
            anyOf(
              contains(emphasisSetsRuleId),
              contains(emphasisAtCapRuleId),
              contains(emphasisRuleId),
            ),
            reason: '$days $emphasis',
          );
        }
        expect(
          added.isNotEmpty ||
              rules.contains(emphasisSetsRuleId) ||
              rules.contains(emphasisAtCapRuleId),
          isTrue,
          reason: '$days $emphasis',
        );
        for (final id in added.values.expand((e) => e)) {
          expect(
            kb.exercises[id]!.requires.every(_dumbbells.contains),
            isTrue,
            reason: '$days $emphasis $id',
          );
        }
      }
    }
  });

  test('forza: l\'enfasi usa la prescrizione dell\'obiettivo', () {
    final p = plan(
      profile(days: 4, minutes: 90, goal: 'strength', emphasis: ['arms']),
    );
    expect(emphasisExercises(p), {
      'upper_a': ['hammer_curl'],
      'upper_b': ['overhead_cable_triceps_extension'],
    });
    final accessory = kb.prescriptions
        .singleWhere((x) => x.id == 'strength')
        .roles['accessory']!;
    for (final s in p['sessions']! as List) {
      for (final b in (s as Map)['blocks'] as List) {
        for (final e in (b as Map)['exercises'] as List) {
          final ex = e as Map;
          if (!(ex['rules'] as List).contains('EMPHASIS')) continue;
          // Le serie si fermano al tetto della fascia (P-VOL-BAND-CAP).
          expect(ex['sets'], lessThanOrEqualTo(accessory.sets));
          expect(ex['sets'], greaterThanOrEqualTo(2));
          expect((ex['reps'] as Map)['min'], accessory.repsMin);
          expect((ex['reps'] as Map)['max'], accessory.repsMax);
        }
      }
      expect((s['estimatedDurationMin']) as num, lessThanOrEqualTo(90));
    }
  });

  test('l\'enfasi non ripete un esercizio della seduta', () {
    const gyms = {
      'full': _full,
      'home': ['barbell', 'rack', 'bench', 'dumbbells'],
      'dumbbells': _dumbbells,
    };
    final dup = <String>[];
    for (final days in [3, 4, 5]) {
      for (final gym in gyms.entries) {
        for (final emphasis in kb.emphases.keys) {
          for (final seed in [null, 1, 2, 3]) {
            final json = profile(
              days: days,
              minutes: 90,
              gymType: gym.key,
              equipment: gym.value,
              emphasis: [emphasis],
            );
            if (seed != null) {
              json['schemaVersion'] = '1.3';
              json['variantSeed'] = seed;
            }
            final p = plan(json);
            for (final s in p['sessions']! as List) {
              final all = <String>[];
              final added = <String>[];
              for (final b in (s as Map)['blocks'] as List) {
                for (final e in (b as Map)['exercises'] as List) {
                  final ex = e as Map;
                  final id = ex['exerciseId'] as String;
                  all.add(id);
                  if ((ex['rules'] as List).contains('EMPHASIS')) added.add(id);
                }
              }
              if (added.any((id) => all.where((x) => x == id).length > 1)) {
                dup.add(
                  '$days, ${gym.key}, $emphasis, $seed, ${s['id']}: $all',
                );
              }
            }
          }
        }
      }
    }
    expect(dup, isEmpty, reason: dup.join('\n'));
  });
}
