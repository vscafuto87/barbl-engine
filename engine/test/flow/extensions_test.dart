/// Estensioni, riscaldamento e principianti con la KB vera, sulla matrice dei
/// profili: nessuna seduta oltre la durata, nessun muscolo oltre il tetto,
/// più tempo non dà meno lavoro, i principianti.
library;

import 'dart:convert';
import 'dart:io';

import 'package:barbl_engine/barbl_engine.dart';
import 'package:barbl_engine/src/bundle/bundle_builder.dart';
import 'package:test/test.dart';

import '../support/superset_fill.dart';

late KnowledgeBase kb;
late Map<String, Object?> kbJson;

const _gyms = <String, List<String>>{
  'full': [
    'barbell',
    'rack',
    'bench',
    'dumbbells',
    'machines',
    'cables',
    'smith_machine',
    'pull_up_bar',
    'dip_station',
  ],
  'home': ['barbell', 'rack', 'bench', 'dumbbells'],
  'dumbbells': ['dumbbells', 'bench'],
};

Map<String, Object?> _profile({
  required String goal,
  required String gym,
  required int days,
  required int minutes,
  String experience = '6_months_2_years',
}) => {
  'schemaVersion': '1.1',
  'goal': goal,
  'gym': {
    'type': gym,
    'equipment': _gyms[gym],
    'barKg': 20,
    'platesKg': [25, 20, 15, 10, 5, 2.5, 1.25],
  },
  'daysPerWeek': days,
  'sessionDurationMin': minutes,
  'experience': experience,
  'knownLoads': <Object?>[],
};

/// Durata di una seduta del piano ricalcolata dal JSON con la stima per
/// esercizio della prescrizione (P-TIME-ESTIMATE): blocco singolo serie ×
/// (esecuzione + recupero) + cambio + riscaldamento; superset con il recupero
/// del blocco per giro; per eccesso al minuto, più i minuti delle tecniche.
/// Gli esercizi facoltativi (il finisher) non contano.
int _expectedMinutes(Map<String, Object?> session, KbPrescription p) {
  final model = p.perExercise!;
  var seconds = 0;
  var technique = 0;
  for (final b in session['blocks']! as List) {
    final block = (b as Map).cast<String, Object?>();
    final superset = block['type'] == 'superset';
    var rounds = 0;
    for (final e in block['exercises']! as List) {
      final ex = (e as Map).cast<String, Object?>();
      if (ex['optional'] == true) continue;
      // La stima è sulla settimana più lunga: con le serie della rampa.
      final sets =
          (ex['sets']! as num).toInt() +
          ((ex['rampSets'] as num?)?.toInt() ?? 0);
      final reps = ex['reps']! as Map<String, Object?>;
      seconds +=
          sets *
              model.executionSeconds(
                (reps['min']! as num).toInt(),
                (reps['max']! as num).toInt(),
                perSide: kb.exercises[ex['exerciseId']]?.perSide ?? false,
              ) +
          model.changeoverSeconds;
      if (ex['warmup'] == true) seconds += model.warmupSeconds;
      if (superset) {
        if (sets > rounds) rounds = sets;
      } else {
        seconds += sets * (ex['restSeconds']! as num).toInt();
      }
      final lastSet = ex['lastSet'] as String?;
      if (lastSet != null) technique += p.techniqueMinutes[lastSet] ?? 0;
    }
    if (superset) seconds += rounds * (block['restSeconds']! as num).toInt();
  }
  return (seconds / 60).ceil() + technique;
}

Map<String, Object?> _plan(Map<String, Object?> profile) {
  final r = generatePlan(profile, kb);
  expect(r, isA<Generated>(), reason: jsonEncode(profile));
  return (r as Generated).plan;
}

Iterable<Map<String, Object?>> _exercises(Map<String, Object?> plan) sync* {
  for (final s in plan['sessions']! as List) {
    for (final b in (s as Map)['blocks'] as List) {
      for (final e in (b as Map)['exercises'] as List) {
        yield (e as Map).cast<String, Object?>();
      }
    }
  }
}

Map<String, double> _volume(Map<String, Object?> plan) {
  final totals = <String, double>{};
  for (final e in _exercises(plan)) {
    final muscles = e['muscles']! as List;
    for (var i = 0; i < muscles.length; i++) {
      final key = muscles[i] as String;
      final weight = i == 0 ? kb.primaryWeight : kb.secondaryWeight;
      totals[key] = (totals[key] ?? 0) + (e['sets']! as num) * weight;
    }
  }
  return totals;
}

int _extensions(Map<String, Object?> plan) =>
    _exercises(plan)
        .where((e) => (e['rules']! as List).contains(extensionRuleId))
        .length;

int _sets(Map<String, Object?> plan) =>
    _exercises(plan).fold(0, (a, e) => a + (e['sets']! as num).toInt());

const _durations = [45, 60, 75, 90];
const _goals = ['muscle_gain', 'strength', 'both'];

void main() {
  setUpAll(() {
    final built = buildBundle(Directory('../kb'));
    expect(built.errors, isEmpty);
    kbJson = built.json;
    kb = KnowledgeBase.fromJson(built.json);
  });

  group('estensioni sulla matrice', () {
    for (final goal in _goals) {
      for (final gym in _gyms.keys) {
        for (final days in const [3, 4, 5]) {
          test('$goal, $gym, $days giorni', () {
            Map<String, Object?>? previous;
            for (final minutes in _durations) {
              final full = _plan(
                _profile(goal: goal, gym: gym, days: days, minutes: minutes),
              );
              // Più minuti, mai meno serie: vale senza i superset di
              // riempimento, che stringono il lavoro quando il tempo è poco
              // (P-SUPERSET-FILL).
              final plan = withoutSupersetFill(full);
              final where = '$minutes min';
              for (final s in plan['sessions']! as List) {
                expect(
                  (s as Map)['estimatedDurationMin'] as int,
                  lessThanOrEqualTo(minutes),
                  reason: '$where, ${s['id']}',
                );
              }
              final cap = kb.weeklyVolumeCap!;
              _volume(full).forEach((muscle, v) {
                expect(v, lessThanOrEqualTo(cap), reason: '$where, $muscle');
              });
              if (previous != null) {
                // Con la forza una serie in meno può valere una serie pesante in
                // più (P-STRENGTH-HEAVY-FIRST).
                expect(
                  _sets(plan),
                  greaterThanOrEqualTo(
                    _sets(previous) - (goal == 'strength' ? 1 : 0),
                  ),
                  reason: 'serie a $where',
                );
                // Con la forza le estensioni moderate dipendono dalla quota di
                // serie pesanti (P-STRENGTH-REP-ZONE), non solo dal tempo.
                if (goal != 'strength') {
                  expect(
                    _extensions(plan),
                    // Una in meno se le serie in più vanno agli esercizi che
                    // ci sono (P-VOL-RAISE).
                    greaterThanOrEqualTo(_extensions(previous) - 1),
                    reason: 'estensioni a $where',
                  );
                }
              }
              previous = plan;
            }
          });
        }
      }
    }

    test('con 75 e 90 minuti il piano usa il tempo in più', () {
      for (final goal in const ['muscle_gain', 'both']) {
        for (final days in const [3, 4]) {
          final at60 = _plan(
            _profile(goal: goal, gym: 'full', days: days, minutes: 60),
          );
          final at90 = _plan(
            _profile(goal: goal, gym: 'full', days: days, minutes: 90),
          );
          expect(_sets(at90), greaterThan(_sets(at60)), reason: '$goal $days');
        }
      }
    });

    test('a 60 minuti spalle e polpacci hanno il loro lavoro', () {
      final four = _volume(
        _plan(_profile(goal: 'muscle_gain', gym: 'full', days: 4, minutes: 60)),
      );
      final three = _volume(
        _plan(_profile(goal: 'muscle_gain', gym: 'full', days: 3, minutes: 60)),
      );
      // Dalla KB 0.41.0 i capi del deltoide si contano a parte
      // (P-VOL-DELT-HEADS): la distensione sopra la testa dà 3 serie a
      // shoulders e 1,5 a side_delts, l'alzata laterale 3 a side_delts.
      expect(four['shoulders'], greaterThanOrEqualTo(3));
      expect(four['side_delts'], greaterThanOrEqualTo(4.5));
      // Dalla KB 0.40.0 la stima del tempo è per esercizio (P-TIME-ESTIMATE):
      // il full body da 60 minuti, con quattro multiarticolari riscaldati per
      // seduta, ha meno posto per le estensioni (C-TIME-VOLUME); i polpacci
      // tornano da 75 minuti.
      expect(three['shoulders'], greaterThanOrEqualTo(3));
      expect(three['side_delts'], greaterThanOrEqualTo(3));
      final threeAt75 = _volume(
        _plan(_profile(goal: 'muscle_gain', gym: 'full', days: 3, minutes: 75)),
      );
      expect(threeAt75['calves'], greaterThanOrEqualTo(3));
      // Il finisher facoltativo non toglie tempo alle estensioni
      // (`countsTowardDuration: false`, `P-CORE-FINISHER`).
      expect(four['abs'], 4);
      expect(three['abs'], 4);
    });

    test('il finisher c\'è a ogni durata, ultimo, e non conta nel tempo', () {
      for (final goal in _goals) {
        for (final gym in _gyms.keys) {
          for (final days in const [3, 4, 5]) {
            for (final minutes in _durations) {
              final plan = _plan(
                _profile(goal: goal, gym: gym, days: days, minutes: minutes),
              );
              final where = '$goal $gym $days giorni $minutes min';
              var finishers = 0;
              for (final s in plan['sessions']! as List) {
                final exercises = [
                  for (final b in (s as Map)['blocks'] as List)
                    for (final e in (b as Map)['exercises'] as List)
                      (e as Map).cast<String, Object?>(),
                ];
                final optional = [
                  for (var k = 0; k < exercises.length; k++)
                    if (exercises[k]['optional'] == true) k,
                ];
                finishers += optional.length;
                if (optional.isNotEmpty) {
                  expect(optional, [exercises.length - 1], reason: where);
                }
                // La durata stimata conta solo gli esercizi non facoltativi,
                // con la stima per esercizio (P-TIME-ESTIMATE).
                expect(
                  s['estimatedDurationMin'],
                  _expectedMinutes(
                    s.cast<String, Object?>(),
                    kb.prescriptions.firstWhere(
                      (p) => p.appliesTo.contains(goal) && p.experience.isEmpty,
                    ),
                  ),
                  reason: where,
                );
              }
              expect(finishers, 2, reason: where);
            }
          }
        }
      }
    });

    test('le estensioni portano la regola e la motivazione, solo se usate', () {
      for (final minutes in _durations) {
        final plan = _plan(
          _profile(goal: 'muscle_gain', gym: 'full', days: 4, minutes: minutes),
        );
        final ids = [
          for (final r in plan['rationales']! as List) (r as Map)['ruleId'],
        ];
        expect(
          ids.contains(extensionRuleId),
          _extensions(plan) > 0,
          reason: '$minutes min',
        );
      }
    });

    test('con 45 minuti l\'alzata laterale garantita entra', () {
      final plan = _plan(
        _profile(goal: 'muscle_gain', gym: 'full', days: 4, minutes: 45),
      );
      // P-SIDE-DELTS-FLOOR: a 45 minuti un'alzata laterale (fillToMinimum);
      // le altre estensioni entrano solo in superset (P-SUPERSET-FILL), e può
      // starci anche lei (P-SUPERSET-TRIM).
      expect(_extensions(plan), greaterThanOrEqualTo(1));
    });
  });

  group('alzate laterali garantite (P-SIDE-DELTS-FLOOR)', () {
    double sideDelts(Map<String, Object?> plan) {
      var total = 0.0;
      for (final s in plan['sessions']! as List) {
        for (final b in (s as Map)['blocks'] as List) {
          for (final e in (b as Map)['exercises'] as List) {
            final m = (e as Map)['muscles'] as List;
            final n = (e['sets'] as num).toDouble();
            if (m.first == 'side_delts') total += n;
            if (m.skip(1).contains('side_delts')) total += n / 2;
          }
        }
      }
      return total;
    }

    int lateralRaises(Map<String, Object?> plan, {int minSets = 1}) => [
      for (final s in plan['sessions']! as List)
        for (final b in (s as Map)['blocks'] as List)
          for (final e in (b as Map)['exercises'] as List)
            if (kb.exercises[(e as Map)['exerciseId']]!.pattern ==
                    'lateral_raise' &&
                (e['sets'] as num) >= minSets)
              e,
    ].length;

    test('da 60 minuti il deltoide laterale è almeno al suo minimo', () {
      final min = kb.weeklyVolumeMinFor('side_delts')!;
      for (final days in const [3, 4, 5]) {
        for (final minutes in const [60, 75, 90]) {
          for (final gym in _gyms.keys) {
            final plan = _plan(
              _profile(
                goal: 'muscle_gain',
                gym: gym,
                days: days,
                minutes: minutes,
              ),
            );
            final where = '$days giorni $minutes min $gym';
            // Dalla KB 0.72.0 un'alzata laterale può diventare un'apertura
            // posteriore o la seconda seduta dei polpacci (P-REAR-DELTS).
            final shared = kb.shareIsolation
                .where((r) => r.from == 'side_delts')
                .map((r) => r.keepFrom)
                .reduce((a, b) => a < b ? a : b);
            expect(
              sideDelts(plan),
              greaterThanOrEqualTo(shared),
              reason: where,
            );
            if (sideDelts(plan) >= min) {
              expect(lateralRaises(plan), greaterThanOrEqualTo(2));
            } else {
              expect(lateralRaises(plan), greaterThanOrEqualTo(1));
            }
          }
        }
      }
    });

    // Con la forza l'alzata laterale entra solo se la quota di serie pesanti
    // resta (P-STRENGTH-REP-ZONE).
    test('a 45 minuti almeno un\'alzata laterale con massa o entrambi', () {
      for (final days in const [3, 4, 5]) {
        for (final goal in const ['muscle_gain', 'both']) {
          final plan = _plan(
            _profile(goal: goal, gym: 'full', days: days, minutes: 45),
          );
          expect(
            lateralRaises(plan),
            greaterThanOrEqualTo(1),
            reason: '$goal $days',
          );
        }
      }
    });
  });

  group('superset spinta e tirata a 45 minuti (P-SUPERSET-SHORT)', () {
    List<List<String>> supersetPatterns(Map<String, Object?> plan) => [
      for (final s in plan['sessions']! as List)
        for (final b in (s as Map)['blocks'] as List)
          if ((b as Map)['type'] == 'superset')
            [
              for (final e in b['exercises'] as List)
                kb.exercises[(e as Map)['exerciseId']]!.pattern,
            ],
    ];
    bool hasPushPull(List<String> patterns) =>
        patterns.any((p) => p.endsWith('_push')) &&
        patterns.any((p) => p.endsWith('_pull'));

    // Con 3 giorni la soglia è 60 minuti (KB 0.53.0): lì il full body senza
    // superset restava sotto la fascia per dorso e tricipiti.
    test('a 45 minuti panca e rematore in superset, oltre la soglia no', () {
      for (final days in const [3, 4]) {
        for (final experience in const ['under_6_months', '6_months_2_years']) {
          final short = _plan(
            _profile(
              goal: 'muscle_gain',
              gym: 'full',
              days: days,
              minutes: 45,
              experience: experience,
            ),
          );
          final long = _plan(
            _profile(
              goal: 'muscle_gain',
              gym: 'full',
              days: days,
              minutes: days == 3 ? 75 : 60,
              experience: experience,
            ),
          );
          final pairs = supersetPatterns(short).where(hasPushPull).length;
          final pairsLong = supersetPatterns(long).where(hasPushPull).length;
          expect(pairs, greaterThan(pairsLong), reason: '$days $experience');
          for (final s in short['sessions']! as List) {
            expect(
              (s as Map)['estimatedDurationMin'] as num,
              lessThanOrEqualTo(45),
            );
          }
        }
      }
    });

    test('con la forza un esercizio principale non va in superset', () {
      for (final days in const [3, 4, 5]) {
        final plan = _plan(
          _profile(goal: 'strength', gym: 'full', days: days, minutes: 45),
        );
        for (final s in plan['sessions']! as List) {
          for (final b in (s as Map)['blocks'] as List) {
            if ((b as Map)['type'] != 'superset') continue;
            for (final e in b['exercises'] as List) {
              final id = (e as Map)['exerciseId'] as String;
              expect(
                const {'squat', 'barbell_bench_press', 'deadlift'}.contains(id),
                isFalse,
                reason: '$days ${s['id']} $id',
              );
            }
          }
        }
      }
    });
  });

  group('serie di back-off della forza (P-STRENGTH-BACKOFF)', () {
    test('con tempo le alzate principali salgono fino a 5 serie', () {
      for (final minutes in const [60, 75, 90]) {
        final plan = _plan(
          _profile(goal: 'strength', gym: 'full', days: 4, minutes: minutes),
        );
        var more = 0;
        for (final s in plan['sessions']! as List) {
          expect(
            (s as Map)['estimatedDurationMin'] as num,
            lessThanOrEqualTo(minutes),
          );
          for (final b in s['blocks'] as List) {
            for (final e in (b as Map)['exercises'] as List) {
              final sets = ((e as Map)['sets'] as num).toInt();
              expect(sets, lessThanOrEqualTo(5));
              final ex = kb.exercises[e['exerciseId']]!;
              if (ex.heavyCompound && sets > 3) more++;
            }
          }
        }
        expect(more, greaterThan(0), reason: '$minutes min');
      }
    });

    test('con massa nessuna serie di back-off', () {
      final plan = _plan(
        _profile(goal: 'muscle_gain', gym: 'full', days: 4, minutes: 90),
      );
      for (final s in plan['sessions']! as List) {
        for (final b in (s as Map)['blocks'] as List) {
          for (final e in (b as Map)['exercises'] as List) {
            expect(((e as Map)['sets'] as num).toInt(), lessThanOrEqualTo(4));
          }
        }
      }
    });
  });

  group('riscaldamento sui multiarticolari', () {
    test('principale sempre; complementare solo il primo del pattern', () {
      for (final goal in _goals) {
        for (final days in const [3, 4, 5]) {
          final plan = _plan(
            _profile(goal: goal, gym: 'full', days: days, minutes: 60),
          );
          for (final s in plan['sessions']! as List) {
            final seen = <String>{};
            for (final b in (s as Map)['blocks'] as List) {
              for (final e in (b as Map)['exercises'] as List) {
                final ex = kb.exercises[(e as Map)['exerciseId']]!;
                final first = seen.add(ex.pattern);
                final rules = e['rules']! as List;
                final added =
                    rules.contains(extensionRuleId) ||
                    rules.contains(emphasisRuleId);
                final where = '$goal $days giorni ${s['id']} ${ex.id}';
                if (ex.loadedIsolation != null) {
                  // L'hip thrust con il bilanciere (P-HIP-THRUST-COMPOUND).
                  expect(e['warmup'], isTrue, reason: where);
                } else if (!ex.isCompound) {
                  expect(e['warmup'], isFalse, reason: where);
                } else if (!added) {
                  // Multiarticolare del template: il primo del pattern ha il
                  // riscaldamento (principale o complementare), i successivi no.
                  expect(e['warmup'], first, reason: where);
                }
              }
            }
          }
        }
      }
    });

    test('un complementare multiarticolare ha il riscaldamento', () {
      final plan = _plan(
        _profile(goal: 'muscle_gain', gym: 'full', days: 4, minutes: 60),
      );
      final withWarmup = _exercises(plan)
          .where((e) => e['warmup'] == true)
          .map((e) => e['exerciseId'])
          .toList();
      expect(withWarmup.length, greaterThan(4));
      expect(withWarmup, contains('barbell_bench_press'));
    });
  });

  group('principianti', () {
    test('il RIR non scende sotto 2 nelle settimane di carico', () {
      for (final goal in _goals) {
        final plan = _plan(
          _profile(
            goal: goal,
            gym: 'full',
            days: 4,
            minutes: 60,
            experience: 'under_6_months',
          ),
        );
        final rirs = [
          for (final w in (plan['mesocycle']! as Map)['weeks'] as List)
            (w as Map)['rirTarget'],
        ];
        expect(rirs, [3, 2, 2, 2, 4], reason: goal);
      }
    });

    test('chi ha più esperienza ha il mesociclo di prima', () {
      // over_2_years ha il mesociclo avanzato (weeksByExperience, KB 0.31.0).
      for (final level in const ['6_months_2_years']) {
        final plan = _plan(
          _profile(
            goal: 'muscle_gain',
            gym: 'full',
            days: 4,
            minutes: 60,
            experience: level,
          ),
        );
        final rirs = [
          for (final w in (plan['mesocycle']! as Map)['weeks'] as List)
            (w as Map)['rirTarget'],
        ];
        expect(rirs, [3, 2, 2, 1, 4], reason: level);
      }
    });

    test('bandMax del piano segue il livello di esperienza (KB 0.39.0)', () {
      for (final (level, cap) in const [
        ('6_months_2_years', 16),
        ('over_2_years', 20),
      ]) {
        final plan = _plan(
          _profile(
            goal: 'muscle_gain',
            gym: 'full',
            days: 4,
            minutes: 60,
            experience: level,
          ),
        );
        final band =
            (plan['parameters']! as Map)['belowBand']! as Map<String, Object?>;
        expect(band['bandMax'], cap, reason: level);
        expect(band.containsKey('bandMaxByExperience'), isFalse);
      }
    });

    test('gli avanzati non scendono sotto RIR 1 (KB 0.39.0)', () {
      // Il RIR della settimana vale per tutte le serie, anche degli esercizi
      // noFailure: il cedimento resta solo sull'ultima serie (lastSet).
      final plan = _plan(
        _profile(
          goal: 'muscle_gain',
          gym: 'full',
          days: 4,
          minutes: 60,
          experience: 'over_2_years',
        ),
      );
      final rirs = [
        for (final w in (plan['mesocycle']! as Map)['weeks'] as List)
          (w as Map)['rirTarget'],
      ];
      expect(rirs, [2, 1, 1, 1, 4]);
    });

    test('nessun esercizio impegnativo se l\'attrezzatura offre altro', () {
      for (final goal in _goals) {
        for (final gym in _gyms.keys) {
          for (final days in const [3, 4, 5]) {
            for (final minutes in _durations) {
              final plan = _plan(
                _profile(
                  goal: goal,
                  gym: gym,
                  days: days,
                  minutes: minutes,
                  experience: 'under_6_months',
                ),
              );
              final high = [
                for (final e in _exercises(plan))
                  // Con la forza lo stacco da terra si impara subito,
                  // leggero (P-STRENGTH-NOVICE).
                  if (!kb.suitsBeginner(kb.exercises[e['exerciseId']]!, goal))
                    e['exerciseId'],
              ];
              expect(
                high,
                isEmpty,
                reason: '$goal $gym $days giorni $minutes min',
              );
            }
          }
        }
      }
    });
  });
}
