import 'dart:convert';
import 'dart:io';

import 'package:json_schema/json_schema.dart';
import 'package:yaml/yaml.dart';

import '../contract/profile.dart';
import '../generate/choose_exercises.dart' show sessionLayout;
import '../generate/generate_plan.dart';
import '../generate/prescribe.dart' show selectPrescription;
import '../generate/result.dart';
import '../generate/select_template.dart';
import '../kb/knowledge_base.dart';
import '../kb/models.dart'
    show
        KbPrescription,
        KbSlot,
        KbTemplate,
        emphasisRuleId,
        lastSetFailure,
        supersetFillRuleId,
        volumeRampGroup;
import 'bundle_builder.dart';

/// Esito di un caso d'oro.
class EvalCase {
  EvalCase(this.id, this.failures);

  final String id;
  final List<String> failures;

  bool get passed => failures.isEmpty;
}

Object? _toPlain(Object? v) {
  if (v is Map) {
    return <String, Object?>{
      for (final e in v.entries) e.key.toString(): _toPlain(e.value),
    };
  }
  if (v is List) {
    return <Object?>[for (final e in v) _toPlain(e)];
  }
  return v;
}

/// Errori di validazione di [plan] rispetto allo schema in [schemaFile];
/// lista vuota se il piano è valido.
List<String> planSchemaErrors(Object? plan, File schemaFile) {
  final schemaJson = jsonDecode(schemaFile.readAsStringSync());
  final schema = JsonSchema.create(schemaJson);
  final instance = jsonDecode(jsonEncode(plan));
  final results = schema.validate(instance);
  if (results.isValid) return <String>[];
  return <String>[for (final e in results.errors) e.toString()];
}

num? _num(Object? v) => v is num ? v : null;

String _describe(Object? v) => v == null ? 'null' : '$v';

void _checkSplit(
  Map<String, Object?> plan,
  Map<String, Object?> expect,
  List<String> failures,
) {
  if (expect.containsKey('split') && plan['split'] != expect['split']) {
    failures.add('split: atteso ${expect['split']}, ottenuto ${plan['split']}');
  }
  if (expect.containsKey('sessions')) {
    final actual = (plan['sessions'] as List).length;
    if (actual != _num(expect['sessions'])) {
      failures.add('sessions: atteso ${expect['sessions']}, ottenuto $actual');
    }
  }
  if (expect.containsKey('scheduleDays')) {
    final actual = <String>[
      for (final s in plan['schedule'] as List) (s as Map)['day'] as String,
    ];
    final wanted = <String>[
      for (final d in expect['scheduleDays'] as List) d.toString(),
    ];
    if (actual.join(',') != wanted.join(',')) {
      failures.add(
        'scheduleDays: atteso ${wanted.join(',')}, ottenuto ${actual.join(',')}',
      );
    }
  }
}

void _unknownKeys(
  Map<Object?, Object?> map,
  Set<String> allowed,
  String path,
  List<String> failures,
) {
  for (final k in map.keys) {
    if (!allowed.contains(k.toString())) {
      failures.add('$path.$k: chiave non gestita');
    }
  }
}

void _checkMesocycle(
  Map<String, Object?> plan,
  Map<String, Object?> expect,
  List<String> failures,
) {
  if (!expect.containsKey('mesocycle')) return;
  final wanted = expect['mesocycle'];
  if (wanted is! Map) {
    failures.add('expect.mesocycle: forma non valida');
    return;
  }
  _unknownKeys(
    wanted,
    const {'weeks', 'lastWeekType', 'rirTargetByWeek'},
    'expect.mesocycle',
    failures,
  );
  final weeks = <Map>[
    for (final w in (plan['mesocycle'] as Map)['weeks'] as List) w as Map,
  ];
  if (wanted.containsKey('weeks') && weeks.length != _num(wanted['weeks'])) {
    failures.add(
      'mesocycle.weeks: atteso ${wanted['weeks']}, ottenuto ${weeks.length}',
    );
  }
  if (wanted.containsKey('lastWeekType')) {
    final actual = weeks.isEmpty ? null : weeks.last['type'];
    if (actual != wanted['lastWeekType']) {
      failures.add(
        'mesocycle.lastWeekType: atteso ${wanted['lastWeekType']}, '
        'ottenuto ${_describe(actual)}',
      );
    }
  }
  if (!wanted.containsKey('rirTargetByWeek')) return;
  final rirRaw = wanted['rirTargetByWeek'];
  if (rirRaw is! Map) {
    failures.add('expect.mesocycle.rirTargetByWeek: forma non valida');
    return;
  }
  for (final e in rirRaw.entries) {
    final number = int.tryParse(e.key.toString());
    if (number == null) {
      failures.add(
        'expect.mesocycle.rirTargetByWeek.${e.key}: settimana non numerica',
      );
      continue;
    }
    Map? week;
    for (final w in weeks) {
      if (w['number'] == number) week = w;
    }
    if (week == null) {
      failures.add('mesocycle.rirTargetByWeek: settimana ${e.key} assente');
    } else if (_num(week['rirTarget']) != _num(e.value) ||
        (week['rirTarget'] == null) != (e.value == null)) {
      failures.add(
        'mesocycle.rirTargetByWeek.${e.key}: atteso ${_describe(e.value)}, '
        'ottenuto ${_describe(week['rirTarget'])}',
      );
    }
  }
}

void _checkInitialLoad(
  Map<String, Object?> plan,
  Map<String, Object?> expect,
  List<String> failures,
) {
  if (!expect.containsKey('initialLoad')) return;
  final raw = expect['initialLoad'];
  if (raw is! Map) {
    failures.add('expect.initialLoad: forma non valida');
    return;
  }
  final byId = <String, List<Map>>{};
  for (final s in plan['sessions'] as List) {
    for (final b in (s as Map)['blocks'] as List) {
      for (final e in (b as Map)['exercises'] as List) {
        final m = e as Map;
        final initial = m['initialLoad'];
        if (initial is Map) {
          byId
              .putIfAbsent(m['exerciseId'] as String, () => <Map>[])
              .add(initial);
        }
      }
    }
  }
  for (final entry in raw.entries) {
    final id = entry.key.toString();
    final want = entry.value;
    if (want is! Map) {
      failures.add('expect.initialLoad.$id: forma non valida');
      continue;
    }
    _unknownKeys(
      want,
      const {'kg', 'source'},
      'expect.initialLoad.$id',
      failures,
    );
    if (!want.containsKey('kg') || !want.containsKey('source')) {
      failures.add('expect.initialLoad.$id: servono kg e source');
      continue;
    }
    final occurrences = byId[id];
    if (occurrences == null) {
      failures.add('initialLoad.$id: esercizio assente dal piano');
      continue;
    }
    // La prima della settimana: le altre possono avere ripetizioni diverse, che
    // non reggono la serie di prova.
    for (final actual in occurrences.take(1)) {
      if (_num(actual['kg']) != _num(want['kg']) ||
          (actual['kg'] == null) != (want['kg'] == null)) {
        failures.add(
          'initialLoad.$id.kg: atteso ${_describe(want['kg'])}, '
          'ottenuto ${_describe(actual['kg'])}',
        );
      }
      if (actual['source'] != want['source']) {
        failures.add(
          'initialLoad.$id.source: atteso ${_describe(want['source'])}, '
          'ottenuto ${_describe(actual['source'])}',
        );
      }
    }
  }
}

void _checkWeeklySets(
  Map<String, Object?> plan,
  Map<String, Object?> expect,
  KnowledgeBase kb,
  List<String> failures,
) {
  if (!expect.containsKey('weeklySetsAtLeast')) return;
  final raw = expect['weeklySetsAtLeast'];
  if (raw is! Map) {
    failures.add('expect.weeklySetsAtLeast: forma non valida');
    return;
  }
  _unknownKeys(
    raw,
    const {'counting', 'values'},
    'expect.weeklySetsAtLeast',
    failures,
  );
  final counting = raw['counting'];
  if (counting != 'fractional') {
    failures.add('weeklySetsAtLeast.counting: $counting non supportato');
    return;
  }
  final values = raw['values'];
  if (values is! Map || values.isEmpty) {
    failures.add('expect.weeklySetsAtLeast.values: forma non valida');
    return;
  }
  final totals = <String, double>{};
  for (final s in plan['sessions'] as List) {
    for (final b in (s as Map)['blocks'] as List) {
      for (final e in (b as Map)['exercises'] as List) {
        final m = e as Map;
        final sets = _num(m['sets']);
        if (sets == null) continue;
        final muscles = m['muscles'] as List;
        for (var i = 0; i < muscles.length; i++) {
          final weight = i == 0 ? kb.primaryWeight : kb.secondaryWeight;
          final key = muscles[i].toString();
          totals[key] = (totals[key] ?? 0) + sets * weight;
        }
      }
    }
  }
  for (final e in values.entries) {
    final muscle = e.key.toString();
    final minimum = _num(e.value);
    final actual = totals[muscle] ?? 0;
    if (minimum == null || actual + 1e-9 < minimum) {
      failures.add(
        'weeklySetsAtLeast.$muscle: atteso almeno ${_describe(e.value)}, '
        'ottenuto $actual',
      );
    }
  }
}

/// Esercizi aggiunti per enfasi (con la regola `EMPHASIS`), per seduta e in
/// ordine: devono coincidere con `expect.emphasisExercises`; senza la chiave
/// il piano non ne deve avere.
void _checkEmphasisExercises(
  Map<String, Object?> plan,
  Map<String, Object?> expect,
  List<String> failures,
) {
  final actual = <String, List<String>>{};
  for (final s in plan['sessions'] as List) {
    final session = s as Map;
    for (final b in session['blocks'] as List) {
      for (final e in (b as Map)['exercises'] as List) {
        final m = e as Map;
        if ((m['rules'] as List).contains(emphasisRuleId)) {
          actual
              .putIfAbsent(session['id'] as String, () => <String>[])
              .add(m['exerciseId'] as String);
        }
      }
    }
  }
  final raw = expect['emphasisExercises'];
  if (raw == null) {
    if (actual.isNotEmpty) {
      failures.add('emphasisExercises: atteso nessuno, ottenuto $actual');
    }
    return;
  }
  if (raw is! Map) {
    failures.add('expect.emphasisExercises: forma non valida');
    return;
  }
  final wanted = <String, List<String>>{};
  for (final e in raw.entries) {
    final list = e.value;
    if (list is! List) {
      failures.add('expect.emphasisExercises.${e.key}: forma non valida');
      return;
    }
    wanted[e.key.toString()] = [for (final x in list) x.toString()];
  }
  final sessions = {...actual.keys, ...wanted.keys}.toList()..sort();
  for (final id in sessions) {
    final a = (actual[id] ?? const <String>[]).join(',');
    final w = (wanted[id] ?? const <String>[]).join(',');
    if (a != w) {
      failures.add('emphasisExercises.$id: atteso [$w], ottenuto [$a]');
    }
  }
}

/// `nextCycleExercises: {keep: {seduta: [id]}, swap: {seduta: [id]}}`: gli
/// esercizi che citano le regole del mesociclo successivo (`keepRuleId` e
/// `swapRuleId` di `parameters.nextCycle`), seduta per seduta e in ordine.
/// Senza la chiave nessun esercizio le cita.
void _checkNextCycleExercises(
  Map<String, Object?> plan,
  Map<String, Object?> expect,
  List<String> failures,
) {
  final group = (plan['parameters'] as Map)['nextCycle'];
  final rules = <String, String>{
    if (group is Map && group['keepRuleId'] is String)
      'keep': group['keepRuleId'] as String,
    if (group is Map && group['swapRuleId'] is String)
      'swap': group['swapRuleId'] as String,
  };
  Map<String, List<String>> actualFor(String rule) {
    final out = <String, List<String>>{};
    for (final s in plan['sessions'] as List) {
      final session = s as Map;
      for (final b in session['blocks'] as List) {
        for (final e in (b as Map)['exercises'] as List) {
          final m = e as Map;
          if ((m['rules'] as List).contains(rule)) {
            out
                .putIfAbsent(session['id'] as String, () => <String>[])
                .add(m['exerciseId'] as String);
          }
        }
      }
    }
    return out;
  }

  final raw = expect['nextCycleExercises'];
  if (raw != null && raw is! Map) {
    failures.add('expect.nextCycleExercises: forma non valida');
    return;
  }
  if (raw is Map) {
    _unknownKeys(
      raw,
      const {'keep', 'swap'},
      'expect.nextCycleExercises',
      failures,
    );
  }
  for (final kind in const ['keep', 'swap']) {
    final rule = rules[kind];
    final actual = rule == null ? <String, List<String>>{} : actualFor(rule);
    final wantedRaw = raw is Map ? raw[kind] : null;
    if (wantedRaw != null && wantedRaw is! Map) {
      failures.add('expect.nextCycleExercises.$kind: forma non valida');
      continue;
    }
    final wanted = <String, List<String>>{
      if (wantedRaw is Map)
        for (final e in wantedRaw.entries)
          e.key.toString(): [
            if (e.value is List)
              for (final x in e.value as List) x.toString(),
          ],
    };
    final sessions = {...actual.keys, ...wanted.keys}.toList()..sort();
    for (final id in sessions) {
      final a = (actual[id] ?? const <String>[]).join(',');
      final w = (wanted[id] ?? const <String>[]).join(',');
      if (a != w) {
        failures.add(
          'nextCycleExercises.$kind.$id: atteso [$w], ottenuto [$a]',
        );
      }
    }
  }
}

/// `sessionExercises: {seduta: [id]}`: gli esercizi di quelle sedute, in
/// ordine.
void _checkSessionExercises(
  Map<String, Object?> plan,
  Map<String, Object?> expect,
  List<String> failures,
) {
  final raw = expect['sessionExercises'];
  if (raw == null) return;
  if (raw is! Map) {
    failures.add('expect.sessionExercises: forma non valida');
    return;
  }
  final byId = {
    for (final s in plan['sessions'] as List)
      (s as Map)['id'] as String: [
        for (final b in s['blocks'] as List)
          for (final e in (b as Map)['exercises'] as List)
            (e as Map)['exerciseId'] as String,
      ],
  };
  for (final e in raw.entries) {
    final wanted = e.value is List
        ? [for (final x in e.value as List) x.toString()].join(',')
        : null;
    final actual = byId[e.key.toString()]?.join(',');
    if (wanted != actual) {
      failures.add(
        'sessionExercises.${e.key}: atteso [$wanted], ottenuto [$actual]',
      );
    }
  }
}

int? _int(Object? v) => v is int ? v : null;

/// `notCovered: <motivo>`: il profilo non è coperto, con quel
/// `NotCoveredReason` (per nome). Le altre chiavi del caso non si controllano.
void _checkNotCovered(
  Object result,
  Map<String, Object?> expect,
  List<String> failures,
) {
  final want = expect['notCovered'];
  final names = {for (final r in NotCoveredReason.values) r.name};
  if (want is! String || !names.contains(want)) {
    failures.add('expect.notCovered: motivo non valido (${_describe(want)})');
    return;
  }
  if (result is! NotCovered) {
    failures.add('notCovered: atteso non coperto ($want), ottenuto un piano');
    return;
  }
  if (result.reason.name != want) {
    failures.add(
      'notCovered: atteso $want, ottenuto ${result.reason.name} '
      '(${result.detail})',
    );
  }
}

const List<String> _weekDayOrder = [
  'mon',
  'tue',
  'wed',
  'thu',
  'fri',
  'sat',
  'sun',
];

/// `noPrimaryMuscleOnConsecutiveDays: true`: due sedute del calendario in
/// giorni consecutivi (domenica e lunedì compresi: la settimana si ripete) non
/// hanno un muscolo primario in comune.
void _checkConsecutiveDays(
  Map<String, Object?> plan,
  Map<String, Object?> expect,
  List<String> failures,
) {
  if (expect['noPrimaryMuscleOnConsecutiveDays'] != true) return;
  final primaries = <String, Set<String>>{};
  for (final s in plan['sessions'] as List) {
    final m = s as Map;
    primaries[m['id'] as String] = {
      for (final b in m['blocks'] as List)
        for (final e in (b as Map)['exercises'] as List)
          ((e as Map)['muscles'] as List).first.toString(),
    };
  }
  final byDay = <int, String>{
    for (final e in plan['schedule'] as List)
      _weekDayOrder.indexOf((e as Map)['day'] as String):
          e['sessionId'] as String,
  };
  for (final entry in byDay.entries) {
    final next = byDay[(entry.key + 1) % _weekDayOrder.length];
    if (next == null) continue;
    final shared = (primaries[entry.value] ?? const <String>{}).intersection(
      primaries[next] ?? const <String>{},
    );
    if (shared.isNotEmpty) {
      failures.add(
        'noPrimaryMuscleOnConsecutiveDays: ${entry.value} e $next in giorni '
        'consecutivi con ${(shared.toList()..sort()).join(', ')}',
      );
    }
  }
}

/// Proprietà del livello avanzato (KB 0.31.0):
/// - `durationWithinProfile: true`: ogni seduta sta nella durata del profilo;
/// - `supersetsPerSessionAtLeast: N`: ogni seduta ha almeno N superset;
/// - `techniques`: `atLeast` (esercizi con `lastSet` nel piano),
///   `noneOnHeavyCompound` (nessun `lastSet` su un esercizio `heavyCompound`
///   della KB), `onlySafe` (nessun `lastSet` su un esercizio `noFailure`,
///   drop set e myo-reps solo sugli isolamenti, e le alternative di un
///   esercizio con una tecnica la ricevono uguale), `beforeDeload`
///   (`intensityTechniques.fromWeek` non oltre l'ultima settimana di carico,
///   quindi mai nello scarico);
/// - `differsWithVariantSeed: N`: con `variantSeed` N gli esercizi cambiano.
void _checkAdvanced(
  Map<String, Object?> plan,
  Map<String, Object?> expect,
  Map<String, Object?> profileJson,
  KnowledgeBase kb,
  List<String> failures,
) {
  final sessions = [
    for (final s in plan['sessions'] as List) s as Map<String, Object?>,
  ];
  if (expect['durationWithinProfile'] == true) {
    final limit = _num(profileJson['sessionDurationMin']);
    for (final s in sessions) {
      final minutes = _num(s['estimatedDurationMin']);
      if (limit == null || minutes == null || minutes > limit) {
        failures.add(
          'durationWithinProfile: seduta ${s['id']} di $minutes minuti, '
          'limite $limit',
        );
      }
    }
  }
  if (expect.containsKey('supersetsPerSessionAtLeast')) {
    final minimum = _int(expect['supersetsPerSessionAtLeast']);
    if (minimum == null) {
      failures.add('expect.supersetsPerSessionAtLeast: forma non valida');
    } else {
      for (final s in sessions) {
        final n = (s['blocks'] as List)
            .where((b) => (b as Map)['type'] == 'superset')
            .length;
        if (n < minimum) {
          failures.add(
            'supersetsPerSessionAtLeast: seduta ${s['id']} con $n superset, '
            'attesi almeno $minimum',
          );
        }
      }
    }
  }
  if (expect.containsKey('techniques')) {
    final raw = expect['techniques'];
    if (raw is! Map) {
      failures.add('expect.techniques: forma non valida');
    } else {
      _unknownKeys(
        raw,
        const {'atLeast', 'noneOnHeavyCompound', 'onlySafe', 'beforeDeload'},
        'expect.techniques',
        failures,
      );
      final withLastSet = <Map>[
        for (final s in sessions)
          for (final b in s['blocks'] as List)
            for (final e in (b as Map)['exercises'] as List)
              if ((e as Map)['lastSet'] != null) e,
      ];
      final atLeast = _int(raw['atLeast']);
      if (raw.containsKey('atLeast') &&
          (atLeast == null || withLastSet.length < atLeast)) {
        failures.add(
          'techniques.atLeast: attesi almeno ${raw['atLeast']}, '
          'ottenuti ${withLastSet.length}',
        );
      }
      if (raw['noneOnHeavyCompound'] == true) {
        for (final e in withLastSet) {
          final id = e['exerciseId'] as String;
          if (kb.exercises[id]?.heavyCompound ?? false) {
            failures.add(
              'techniques.noneOnHeavyCompound: $id ha ${e['lastSet']}',
            );
          }
        }
      }
      if (raw['onlySafe'] == true) {
        bool fits(String id, String lastSet) {
          final ex = kb.exercises[id];
          if (ex == null || ex.heavyCompound || ex.noFailure) return false;
          return lastSet == lastSetFailure || ex.isIsolation;
        }

        for (final e in withLastSet) {
          final id = e['exerciseId'] as String;
          final lastSet = e['lastSet'] as String;
          if (!fits(id, lastSet)) {
            failures.add('techniques.onlySafe: $id ha $lastSet');
          }
          for (final a in (e['alternatives'] as List?) ?? const []) {
            final altId = (a as Map)['exerciseId'] as String;
            if (!fits(altId, lastSet)) {
              failures.add(
                'techniques.onlySafe: alternativa $altId di $id non adatta '
                'a $lastSet',
              );
            }
          }
        }
      }
      if (raw['beforeDeload'] == true) {
        final weeks = (plan['mesocycle'] as Map)['weeks'] as List;
        final loads = [
          for (final w in weeks)
            if ((w as Map)['type'] == 'load') _num(w['number']),
        ];
        final params = plan['parameters'] as Map;
        final techniques = params['intensityTechniques'];
        final fromWeek = techniques is Map
            ? _num(techniques['fromWeek'])
            : null;
        final lastLoad = loads.isEmpty ? null : loads.last;
        if (fromWeek == null || lastLoad == null || fromWeek > lastLoad) {
          failures.add(
            'techniques.beforeDeload: fromWeek ${_describe(fromWeek)}, '
            'ultima settimana di carico ${_describe(lastLoad)}',
          );
        }
      }
    }
  }
  if (expect.containsKey('differsWithVariantSeed')) {
    final seed = _int(expect['differsWithVariantSeed']);
    if (seed == null) {
      failures.add('expect.differsWithVariantSeed: forma non valida');
      return;
    }
    final other = generatePlan({...profileJson, 'variantSeed': seed}, kb);
    if (other is! Generated) {
      failures.add('differsWithVariantSeed: nessun piano con il seme $seed');
      return;
    }
    List<String> ids(Map<String, Object?> p) => [
      for (final s in p['sessions'] as List)
        for (final b in (s as Map)['blocks'] as List)
          for (final e in (b as Map)['exercises'] as List)
            (e as Map)['exerciseId'] as String,
    ];
    if (ids(other.plan).join(',') == ids(plan).join(',')) {
      failures.add('differsWithVariantSeed: stessi esercizi con il seme $seed');
    }
  }
}

/// Settimana di carico più alta del mesociclo del piano (nulla senza
/// settimane di carico).
int? _lastLoadWeek(Map<String, Object?> plan) {
  int? last;
  for (final w in (plan['mesocycle'] as Map)['weeks'] as List) {
    final m = w as Map;
    if (m['type'] == 'load') last = _int(m['number']);
  }
  return last;
}

/// Serie di un esercizio del piano nella settimana di carico più lunga: con
/// `rampSets` se il piano ha il gruppo `volumeRamp` e la sua `fromWeek` cade
/// in una settimana di carico.
int _longestWeekSets(Map<String, Object?> plan, Map exercise) {
  final sets = _int(exercise['sets']) ?? 0;
  final group = (plan['parameters'] as Map)[volumeRampGroup];
  final fromWeek = group is Map ? _int(group['fromWeek']) : null;
  final lastLoad = _lastLoadWeek(plan);
  if (fromWeek == null || lastLoad == null || fromWeek > lastLoad) {
    return sets;
  }
  return sets + (_int(exercise['rampSets']) ?? 0);
}

/// Minuti di una seduta del piano ricalcolati dal JSON con il modello del
/// tempo della prescrizione, sulla settimana più lunga (vedi
/// [_longestWeekSets]): un controllo indipendente da `sessionMinutes`, che
/// lavora sugli slot. [kb] dice quali esercizi si fanno a un lato alla volta.
/// Gli esercizi facoltativi (il finisher) non contano.
int planSessionMinutes(
  Map<String, Object?> plan,
  Map session,
  KbPrescription prescription, [
  KnowledgeBase? kb,
]) {
  final model = prescription.perExercise;
  var seconds = 0;
  var flatSets = 0;
  var techniqueMinutes = 0;
  for (final b in session['blocks'] as List) {
    final block = b as Map;
    final superset = block['type'] == 'superset';
    var rounds = 0;
    for (final e in block['exercises'] as List) {
      final ex = e as Map;
      if (ex['optional'] == true) continue;
      final sets = _longestWeekSets(plan, ex);
      final lastSet = ex['lastSet'];
      if (lastSet is String) {
        techniqueMinutes += prescription.techniqueMinutes[lastSet] ?? 0;
      }
      if (model == null) {
        flatSets += sets;
        continue;
      }
      final reps = ex['reps'] as Map;
      seconds +=
          sets *
              model.executionSeconds(
                reps['min'] as int,
                reps['max'] as int,
                perSide: kb?.exercises[ex['exerciseId']]?.perSide ?? false,
              ) +
          model.changeoverSeconds;
      if (ex['warmup'] == true) seconds += model.warmupSeconds;
      if (superset) {
        if (sets > rounds) rounds = sets;
      } else {
        seconds += sets * ((_int(ex['restSeconds'])) ?? 0);
      }
    }
    if (superset) seconds += rounds * (_int(block['restSeconds']) ?? 0);
  }
  if (model == null) {
    return flatSets * (prescription.minutesPerSet ?? 0) + techniqueMinutes;
  }
  return (seconds + _secondsPerMinute - 1) ~/ _secondsPerMinute +
      techniqueMinutes;
}

// Costante di formato: secondi in un minuto.
const int _secondsPerMinute = 60;

/// Chiavi della rampa del volume (KB 0.52.0, `P-VOL-RAMP`):
/// - `rampSetsAtLeast: N`: il piano ha il gruppo `volumeRamp` e almeno N
///   esercizi con `rampSets`, ognuno con la regola del gruppo in `rules`;
/// - `noRampSets: true`: nessun esercizio ha `rampSets` (principianti e
///   intermedi);
/// - `durationWithRampWithinProfile: true`: ogni seduta, ricalcolata dal
///   piano sulla settimana più lunga (con le serie della rampa), sta nella
///   durata del profilo e non supera `estimatedDurationMin`;
/// - `rampWithinBandMax: true`: nella settimana più lunga nessun muscolo che
///   conta nella fascia (fuori dai `cedeFirstMuscles` della KB) supera il
///   tetto del livello se la rampa ha aumentato le sue serie (un muscolo sopra
///   il tetto le cui serie la rampa non ha toccato non è segnalato).
///
/// Pubblica perché i test la provano su un piano modificato a mano.
void checkVolumeRamp(
  Map<String, Object?> plan,
  Map<String, Object?> expect,
  Map<String, Object?> profileJson,
  Profile profile,
  KnowledgeBase kb,
  List<String> failures,
) {
  final exercises = <Map>[
    for (final s in plan['sessions'] as List)
      for (final b in (s as Map)['blocks'] as List)
        for (final e in (b as Map)['exercises'] as List) e as Map,
  ];
  final ramped = [
    for (final e in exercises)
      if (e['rampSets'] != null) e,
  ];
  if (expect.containsKey('rampSetsAtLeast')) {
    final minimum = _int(expect['rampSetsAtLeast']);
    final group = (plan['parameters'] as Map)[volumeRampGroup];
    if (minimum == null || minimum < 1) {
      failures.add('expect.rampSetsAtLeast: forma non valida');
    } else if (group is! Map) {
      failures.add('rampSetsAtLeast: il piano non ha parameters.volumeRamp');
    } else {
      if (ramped.length < minimum) {
        failures.add(
          'rampSetsAtLeast: attesi almeno $minimum esercizi con rampSets, '
          'ottenuti ${ramped.length}',
        );
      }
      final rule = group['ruleId'];
      for (final e in ramped) {
        if (!(e['rules'] as List).contains(rule)) {
          failures.add(
            'rampSetsAtLeast: ${e['exerciseId']} ha rampSets senza la regola '
            '$rule',
          );
        }
      }
    }
  }
  if (expect['noRampSets'] == true && ramped.isNotEmpty) {
    failures.add(
      'noRampSets: esercizi con rampSets '
      '${[for (final e in ramped) e['exerciseId']].join(', ')}',
    );
  }
  if (expect['durationWithRampWithinProfile'] == true) {
    final selected = selectPrescription(profile, kb);
    final limit = _num(profileJson['sessionDurationMin']);
    if (selected is! Ok<KbPrescription> || limit == null) {
      failures.add(
        'durationWithRampWithinProfile: prescrizione o limite assenti',
      );
    } else {
      for (final s in plan['sessions'] as List) {
        final session = s as Map;
        final minutes = planSessionMinutes(plan, session, selected.value, kb);
        final estimate = _num(session['estimatedDurationMin']);
        if (minutes > limit) {
          failures.add(
            'durationWithRampWithinProfile: seduta ${session['id']} di '
            '$minutes minuti con la rampa, limite $limit',
          );
        }
        if (estimate == null || minutes > estimate) {
          failures.add(
            'durationWithRampWithinProfile: seduta ${session['id']} stimata '
            '$estimate minuti, $minutes con la rampa',
          );
        }
      }
    }
  }
  if (expect['rampWithinBandMax'] == true) {
    final cap = kb.weeklyVolumeCapFor(profile.experience, profile.goal);
    if (cap == null) {
      failures.add('rampWithinBandMax: la KB non ha il tetto della fascia');
    } else {
      final base = <String, double>{};
      final longest = <String, double>{};
      for (final e in exercises) {
        final muscles = e['muscles'] as List;
        for (var i = 0; i < muscles.length; i++) {
          final w = i == 0 ? kb.primaryWeight : kb.secondaryWeight;
          final key = muscles[i].toString();
          base[key] = (base[key] ?? 0) + (_int(e['sets']) ?? 0) * w;
          longest[key] = (longest[key] ?? 0) + _longestWeekSets(plan, e) * w;
        }
      }
      final cedeFirst = kb.cedeFirstMuscles;
      for (final m in longest.keys.toList()..sort()) {
        if (cedeFirst.contains(m)) continue;
        final value = longest[m]!;
        final before = base[m] ?? 0;
        if (value > before + 1e-9 && value > cap + 1e-9) {
          failures.add(
            'rampWithinBandMax: $m a $value serie con la rampa, tetto $cap',
          );
        }
      }
    }
  }
}

/// `supersetsWithout: {roles: [...], twoOfPatterns: [...]}`: nei blocchi
/// della struttura del piano (template scelto, con i superset delle sedute
/// corte, `sessionLayout`) nessun superset ha uno slot di un ruolo di `roles`
/// né due slot con pattern di `twoOfPatterns`; e ogni superset del piano
/// prende i suoi esercizi dai candidati del superset corrispondente (stesso
/// posto tra i superset della seduta). I superset di riempimento
/// (`SUPERSET-FILL`) restano fuori dal confronto, ma senza multiarticolari
/// pesanti. Restano fuori anche una tirata con una distensione sopra la testa
/// (`P-PUSH-PULL`), se tutte e due vengono da slot di altri ruoli.
void _checkSupersetsWithout(
  Map<String, Object?> plan,
  Map<String, Object?> expect,
  Profile profile,
  KnowledgeBase kb,
  List<String> failures,
) {
  final raw = expect['supersetsWithout'];
  if (raw == null) return;
  if (raw is! Map) {
    failures.add('expect.supersetsWithout: forma non valida');
    return;
  }
  _unknownKeys(
    raw,
    const {'roles', 'twoOfPatterns'},
    'expect.supersetsWithout',
    failures,
  );
  final roles = {
    if (raw['roles'] is List)
      for (final r in raw['roles'] as List) r.toString(),
  };
  final patterns = {
    if (raw['twoOfPatterns'] is List)
      for (final p in raw['twoOfPatterns'] as List) p.toString(),
  };
  final selected = selectTemplate(profile, kb);
  if (selected is! Ok<KbTemplate>) {
    failures.add('supersetsWithout: nessun template per il profilo');
    return;
  }
  final template = selected.value;
  final planSessions = {
    for (final s in plan['sessions'] as List) (s as Map)['id'] as String: s,
  };
  for (final session in template.sessions) {
    final layout = [
      for (final b in sessionLayout(template, session, profile))
        if (b.type == 'superset') b,
    ];
    for (final b in layout) {
      final slots = [for (final s in b.slots) s.$1.forGoal(profile.goal)];
      for (final slot in slots) {
        if (roles.contains(slot.role)) {
          failures.add(
            'supersetsWithout: ${session.id} ha un superset con uno slot '
            '${slot.role} (${slot.pattern})',
          );
        }
      }
      final heavy = [
        for (final slot in slots)
          if (patterns.contains(slot.pattern)) slot.pattern,
      ];
      if (heavy.length >= 2) {
        failures.add(
          'supersetsWithout: ${session.id} ha un superset tra ${heavy.join(' e ')}',
        );
      }
    }
    final planSession = planSessions[session.id];
    if (planSession == null) continue;
    // I superset di riempimento (P-SUPERSET-FILL) non vengono dalla
    // struttura: si controlla solo che non abbiano multiarticolari pesanti.
    bool fill(Map b) => (b['exercises'] as List).every(
      (e) => ((e as Map)['rules'] as List).contains(supersetFillRuleId),
    );
    for (final b in planSession['blocks'] as List) {
      if ((b as Map)['type'] != 'superset' || !fill(b)) continue;
      for (final e in b['exercises'] as List) {
        final id = (e as Map)['exerciseId'] as String;
        if (kb.exercises[id]?.heavyCompound ?? false) {
          failures.add(
            'supersetsWithout: ${session.id}, superset di riempimento con '
            'il multiarticolare pesante $id',
          );
        }
      }
    }
    final free = {
      for (final b in sessionLayout(template, session, profile))
        for (final s in b.slots)
          if (!roles.contains(s.$1.forGoal(profile.goal).role))
            ...s.$1.forGoal(profile.goal).candidates,
    };
    // Gli isolamenti che la struttura prevede in una seduta con lo stesso
    // focus: il motore li può spostare qui (P-VOL-FLOOR).
    final extra = {
      for (final x in <(String, KbSlot)>[
        for (final s in template.sessions)
          for (final b in s.blocks)
            for (final slot in b.slots) (s.id, slot),
        for (final e in template.extensions) (e.session, e.slot),
      ])
        if (template.sessions.any(
          (s) => s.id == x.$1 && s.focus == session.focus,
        ))
          for (final id in x.$2.forGoal(profile.goal).candidates)
            if (kb.exercises[id]?.isIsolation ?? false) id,
    };
    final fromLayout = [
      for (final b in layout)
        {for (final s in b.slots) ...s.$1.forGoal(profile.goal).candidates},
    ];
    bool pullWithPress(Map b) {
      final rule = kb.pushPull;
      final ids = [
        for (final e in b['exercises'] as List)
          (e as Map)['exerciseId'] as String,
      ];
      if (rule == null ||
          ids.length != 2 ||
          !ids.every(free.contains) ||
          fromLayout.any((c) => ids.every(c.contains))) {
        return false;
      }
      final pair = [for (final id in ids) kb.exercises[id]!];
      return pair.any((e) => rule.pull.contains(e.pattern)) &&
          pair.any(
            (e) =>
                rule.push.contains(e.pattern) &&
                e.primaryMuscle != rule.pushMuscle,
          );
    }

    final planSupersets = [
      for (final b in planSession['blocks'] as List)
        if ((b as Map)['type'] == 'superset' && !fill(b) && !pullWithPress(b))
          b,
    ];
    if (planSupersets.length > layout.length) {
      failures.add(
        'supersetsWithout: ${session.id} ha ${planSupersets.length} superset, '
        'la struttura ${layout.length}',
      );
      continue;
    }
    // Nell'ordine della struttura, ma uno può mancare: con la forza un
    // isolamento doppio esce e l'altro resta da solo (P-STRENGTH-HEAVY-FIRST).
    var next = 0;
    for (var i = 0; i < planSupersets.length; i++) {
      final ids = [
        for (final e in planSupersets[i]['exercises'] as List)
          (e as Map)['exerciseId'] as String,
      ];
      var candidates = <String>{};
      for (var k = next; k < layout.length; k++) {
        final slots = [
          for (final s in layout[k].slots) s.$1.forGoal(profile.goal),
        ];
        // Dove la struttura ha una spinta orizzontale può entrare quella
        // inclinata, con un compagno per la stessa panca (P-CHEST-ANGLES).
        final angle = kb.pressAngle;
        candidates = {
          for (final s in slots) ...s.candidates,
          if (angle != null &&
              angle.goals.contains(profile.goal) &&
              angle.experiences.contains(profile.experience) &&
              slots.any((s) => s.pattern == angle.pattern)) ...[
            ...angle.candidates,
            ...angle.mates,
          ],
        };
        // Un esercizio può essere arrivato da un altro slot ([extra]); almeno uno
        // dei due è di questo superset.
        if (ids.any(candidates.contains) &&
            ids.every((id) => candidates.contains(id) || extra.contains(id))) {
          next = k + 1;
          break;
        }
      }
      for (final e in planSupersets[i]['exercises'] as List) {
        final id = (e as Map)['exerciseId'] as String;
        // Un isolamento della seduta può passare in un superset della
        // struttura al posto di uno che ha già le sue serie (P-VOL-FLOOR).
        if (!candidates.contains(id) && !extra.contains(id)) {
          failures.add(
            'supersetsWithout: ${session.id}, superset ${i + 1}: $id non è '
            'tra i candidati della struttura',
          );
        }
      }
    }
  }
}

const Set<String> _knownKeys = {
  'notCovered',
  'noPrimaryMuscleOnConsecutiveDays',
  'durationWithinProfile',
  'supersetsPerSessionAtLeast',
  'techniques',
  'differsWithVariantSeed',
  'rampSetsAtLeast',
  'noRampSets',
  'durationWithRampWithinProfile',
  'rampWithinBandMax',
  'supersetsWithout',
  'split',
  'sessions',
  'scheduleDays',
  'mesocycle',
  'initialLoad',
  'weeklySetsAtLeast',
  'emphasisExercises',
  'nextCycleExercises',
  'sessionExercises',
  'validAgainst',
};

EvalCase _runCase(File file, Directory kbDir, KnowledgeBase kb) {
  final name = file.uri.pathSegments.last;
  final failures = <String>[];
  var id = name;
  try {
    final data = _toPlain(loadYaml(file.readAsStringSync()));
    if (data is! Map<String, Object?>) {
      return EvalCase(id, <String>['$name: il file non contiene una mappa']);
    }
    id = data['id'] is String ? data['id']! as String : name;
    final profilePath = data['profile'];
    final expectRaw = data['expect'];
    if (profilePath is! String || expectRaw is! Map<String, Object?>) {
      return EvalCase(id, <String>['profile o expect mancanti']);
    }
    for (final k in expectRaw.keys) {
      if (!_knownKeys.contains(k)) {
        failures.add('expect.$k: chiave non gestita');
      }
    }
    final profileFile = File('${kbDir.path}/$profilePath');
    if (!profileFile.existsSync()) {
      return EvalCase(id, <String>['profilo non trovato: $profilePath']);
    }
    final profileJson = jsonDecode(profileFile.readAsStringSync());
    if (profileJson is! Map<String, Object?>) {
      return EvalCase(id, <String>['il profilo non è un oggetto JSON']);
    }
    final result = generatePlan(profileJson, kb);
    if (result is InvalidProfile) {
      failures.add('profilo non valido: ${result.errors.join('; ')}');
      return EvalCase(id, failures);
    }
    if (expectRaw.containsKey('notCovered')) {
      _checkNotCovered(result, expectRaw, failures);
      return EvalCase(id, failures);
    }
    if (result is NotCovered) {
      failures.add('non coperto (${result.reason.name}): ${result.detail}');
      return EvalCase(id, failures);
    }
    final plan = (result as Generated).plan;
    _checkSplit(plan, expectRaw, failures);
    _checkMesocycle(plan, expectRaw, failures);
    _checkInitialLoad(plan, expectRaw, failures);
    _checkWeeklySets(plan, expectRaw, kb, failures);
    _checkEmphasisExercises(plan, expectRaw, failures);
    _checkNextCycleExercises(plan, expectRaw, failures);
    _checkSessionExercises(plan, expectRaw, failures);
    _checkAdvanced(plan, expectRaw, profileJson, kb, failures);
    _checkConsecutiveDays(plan, expectRaw, failures);
    final profile = (readProfile(profileJson) as ProfileOk).profile;
    checkVolumeRamp(plan, expectRaw, profileJson, profile, kb, failures);
    _checkSupersetsWithout(plan, expectRaw, profile, kb, failures);
    final schemaPath = expectRaw['validAgainst'];
    if (schemaPath is String) {
      final schemaFile = File('${kbDir.path}/$schemaPath');
      if (!schemaFile.existsSync()) {
        failures.add('validAgainst: schema non trovato: $schemaPath');
      } else {
        for (final e in planSchemaErrors(plan, schemaFile)) {
          failures.add('validAgainst: $e');
        }
      }
    }
  } catch (e) {
    failures.add('errore imprevisto: $e');
  }
  return EvalCase(id, failures);
}

/// Genera il piano di ogni caso d'oro in `kb/golden/*.yaml` e controlla le
/// chiavi `expect`.
List<EvalCase> runEval(Directory kbDir) {
  final built = buildBundle(kbDir);
  if (built.errors.isNotEmpty) {
    return <EvalCase>[EvalCase('bundle', built.errors)];
  }
  final KnowledgeBase kb;
  try {
    kb = KnowledgeBase.fromJson(built.json);
  } catch (e) {
    return <EvalCase>[
      EvalCase('bundle', <String>['pacchetto illeggibile: $e']),
    ];
  }
  final goldenDir = Directory('${kbDir.path}/golden');
  if (!goldenDir.existsSync()) {
    return <EvalCase>[
      EvalCase('golden', <String>['cartella golden mancante']),
    ];
  }
  final files = <File>[
    for (final e in goldenDir.listSync(followLinks: false))
      if (e is File && e.path.endsWith('.yaml')) e,
  ]..sort((a, b) => a.path.compareTo(b.path));
  if (files.isEmpty) {
    return <EvalCase>[
      EvalCase('golden', <String>['nessun caso in kb/golden']),
    ];
  }
  return <EvalCase>[for (final f in files) _runCase(f, kbDir, kb)];
}
