/// Eval a matrice: ogni profilo valido dell'enum dello schema del profilo
/// (4 giorni x 4 durate x 3 obiettivi x 3 palestre x 3 livelli = 432, più i 6
/// giorni del solo livello avanzato: 4 x 3 x 3 = 36, in tutto 468) con la KB
/// vera dà o un piano che rispetta le proprietà attese o un rifiuto motivato,
/// mai un'eccezione. In più la dimensione enfasi (4 varianti per un livello:
/// 1008 profili, più 252 a 6 giorni del livello avanzato). Vedi `docs/eval-matrice.md`.
library;

import 'dart:convert';
import 'dart:io';

import 'package:barbl_engine/barbl_engine.dart';
import 'package:barbl_engine/src/bundle/bundle_builder.dart';
import 'package:barbl_engine/src/bundle/eval_runner.dart';
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

// Dimensioni della matrice: gli enum di kb/contract/profile.schema.json.
const List<int> _days = [2, 3, 4, 5];

/// Giorni ammessi solo con il livello avanzato (profilo 1.6): l'app non li
/// offre agli altri e il motore non li copre (`advanced_6d_test.dart`).
const List<int> _advancedOnlyDays = [6];
const List<int> _durations = [45, 60, 75, 90];
const List<String> _goals = ['muscle_gain', 'strength', 'both'];
const List<String> _gymTypes = ['full', 'home', 'dumbbells'];
const List<String> _experiences = [
  'under_6_months',
  '6_months_2_years',
  'over_2_years',
];

/// Carichi noti per livello (un valore `null` è «Non lo so»): il principiante
/// non ne ha, gli altri due sì.
const Map<String, List<Map<String, Object?>>> _knownLoadsByExperience = {
  'under_6_months': [],
  '6_months_2_years': [
    {'exerciseId': 'barbell_bench_press', 'kg': 80, 'reps': 8},
    {'exerciseId': 'squat', 'kg': null, 'reps': null},
  ],
  'over_2_years': [
    {'exerciseId': 'barbell_bench_press', 'kg': 100, 'reps': 6},
    {'exerciseId': 'dumbbell_row', 'kg': 40, 'reps': 10},
    {'exerciseId': 'military_press', 'kg': 60, 'reps': 7},
    {'exerciseId': 'squat', 'kg': 120, 'reps': 5},
  ],
};

/// Muscoli per cui la soglia di volume è una proprietà (stessi del caso d'oro).
/// Vale per gli obiettivi di [_bandGoals]: la fascia di `belowBand` è
/// dell'ipertrofia (`P-VOL-MIN-10`); per la forza il volume utile è molto più
/// basso (`P-VOL-DOSE-STR`) e il principale a 3 serie porta petto, dorso e
/// quadricipiti a 9 (`C-STRENGTH-VOLUME`).
const List<String> _volumeMuscles = [
  'chest',
  'back',
  'quadriceps',
  'biceps',
  'triceps',
];

/// Muscoli controllati in più per giorni a settimana: il template a 5 giorni
/// porta anche spalle, femorali e glutei alla soglia (Task 2 del piano del
/// template a 5 giorni); a 3 e 4 giorni restano sotto e non sono controllati.
const Map<int, List<String>> _extraVolumeMusclesByDays = {
  5: ['hamstrings', 'glutes'],
  6: ['hamstrings', 'glutes'],
};

/// Capi del deltoide che hanno una distensione o un'alzata in ogni piano da
/// 60 minuti in su (P-VOL-DELT-HEADS): nessuno a zero, per ogni obiettivo.
/// Dalla KB 0.42.0 il capo anteriore (shoulders) riceve lavoro da tutte le
/// spinte e non è mai a zero; il deltoide laterale ha le sue alzate laterali
/// garantite (P-SIDE-DELTS-FLOOR).
const List<String> _deltHeadsFrom60 = ['shoulders', 'side_delts'];

/// Minimo del deltoide laterale da 60 minuti in su con massa o entrambi
/// (P-SIDE-DELTS-FLOOR): il valore di `bandMinByMuscle`, letto dalla KB.
const String _sideDelts = 'side_delts';

/// Muscoli grandi che a 45 minuti possono restare a zero: nessuno dalla KB
/// 0.42.0 (a 45 minuti c'è almeno un'alzata laterale, P-SIDE-DELTS-FLOOR).
const Set<String> _zeroAllowedAt45 = {};

/// Profili in cui il controllo dei femorali (almeno metà dei quadricipiti) ha
/// un'eccezione nota, con il conflitto che la spiega.
const Map<String, String> _knownBalanceExceptions = {
  // Dalla KB 0.53.0 il full body da 60 minuti ha i superset brevi e l'enfasi
  // sui quadricipiti trova posto; con i soli manubri i femorali hanno un
  // esercizio per seduta e il tempo non ne regge un secondo.
  '3d-muscle_gain-60min-dumbbells-6_months_2_years-quadriceps': 'C-TIME-VOLUME',
  '3d-both-60min-dumbbells-6_months_2_years-quadriceps': 'C-TIME-VOLUME',
};

/// Obiettivi per cui si controlla la soglia di volume.
const Set<String> _bandGoals = {'muscle_gain', 'both'};

/// Muscoli in deficit noto, con il conflitto che li spiega. Non sono
/// controllati; ogni voce va tolta quando il conflitto si chiude.
const Map<String, String> _knownDeficits = {
  // Un solo esercizio da 3 serie a settimana nel template a 4 giorni, nessuno
  // slot in quello a 3 giorni, due esercizi (6 serie) in quello a 5 giorni.
  'calves': 'C-CALVES-BAND',
};

/// Combinazioni con una violazione nota: chiave del profilo -> motivo. Il test
/// di quella combinazione viene saltato. Vuota se la matrice è pulita.
const Map<String, String> _skipped = {};

/// Copertura attesa per (giorni, obiettivo, durata): `covered` oppure il nome di
/// `NotCoveredReason`. Vale per ogni palestra e livello. Va cambiata solo di
/// proposito, insieme alla KB.
const Map<(int, String, int), String> _expectedCoverage = {
  (2, 'muscle_gain', 45): 'covered',
  (2, 'muscle_gain', 60): 'covered',
  (2, 'muscle_gain', 75): 'covered',
  (2, 'muscle_gain', 90): 'covered',
  (2, 'strength', 45): 'covered',
  (2, 'strength', 60): 'covered',
  (2, 'strength', 75): 'covered',
  (2, 'strength', 90): 'covered',
  (2, 'both', 45): 'covered',
  (2, 'both', 60): 'covered',
  (2, 'both', 75): 'covered',
  (2, 'both', 90): 'covered',
  (3, 'muscle_gain', 45): 'covered',
  (3, 'muscle_gain', 60): 'covered',
  (3, 'muscle_gain', 75): 'covered',
  (3, 'muscle_gain', 90): 'covered',
  (3, 'strength', 45): 'covered',
  (3, 'strength', 60): 'covered',
  (3, 'strength', 75): 'covered',
  (3, 'strength', 90): 'covered',
  (3, 'both', 45): 'covered',
  (3, 'both', 60): 'covered',
  (3, 'both', 75): 'covered',
  (3, 'both', 90): 'covered',
  (4, 'muscle_gain', 45): 'covered',
  (4, 'muscle_gain', 60): 'covered',
  (4, 'muscle_gain', 75): 'covered',
  (4, 'muscle_gain', 90): 'covered',
  (4, 'strength', 45): 'covered',
  (4, 'strength', 60): 'covered',
  (4, 'strength', 75): 'covered',
  (4, 'strength', 90): 'covered',
  (4, 'both', 45): 'covered',
  (4, 'both', 60): 'covered',
  (4, 'both', 75): 'covered',
  (4, 'both', 90): 'covered',
  (5, 'muscle_gain', 45): 'covered',
  (5, 'muscle_gain', 60): 'covered',
  (5, 'muscle_gain', 75): 'covered',
  (5, 'muscle_gain', 90): 'covered',
  (5, 'strength', 45): 'covered',
  (5, 'strength', 60): 'covered',
  (5, 'strength', 75): 'covered',
  (5, 'strength', 90): 'covered',
  (5, 'both', 45): 'covered',
  (5, 'both', 60): 'covered',
  (5, 'both', 75): 'covered',
  (5, 'both', 90): 'covered',
  (6, 'muscle_gain', 45): 'covered',
  (6, 'muscle_gain', 60): 'covered',
  (6, 'muscle_gain', 75): 'covered',
  (6, 'muscle_gain', 90): 'covered',
  (6, 'strength', 45): 'covered',
  (6, 'strength', 60): 'covered',
  (6, 'strength', 75): 'covered',
  (6, 'strength', 90): 'covered',
  (6, 'both', 45): 'covered',
  (6, 'both', 60): 'covered',
  (6, 'both', 75): 'covered',
  (6, 'both', 90): 'covered',
};

/// Varianti di `emphasis` della matrice dell'enfasi (la variante «nessuna» è
/// la matrice di base): ciascuna delle sei e la coppia glutei e braccia.
const List<List<String>> _emphasisVariants = [
  ['glutes_hamstrings'],
  ['shoulders'],
  ['arms'],
  ['quadriceps'],
  ['chest'],
  ['back'],
  ['glutes_hamstrings', 'arms'],
];

/// Unico livello della matrice dell'enfasi: l'enfasi non dipende dal livello.
const String _emphasisExperience = '6_months_2_years';

class _Combo {
  _Combo(
    this.days,
    this.duration,
    this.goal,
    this.gym,
    this.experience, [
    this.emphasis = const [],
  ]);

  final int days;
  final int duration;
  final String goal;
  final String gym;
  final String experience;
  final List<String> emphasis;

  String get key =>
      '${days}d-$goal-${duration}min-$gym-$experience'
      '${emphasis.isEmpty ? '' : '-${emphasis.join('+')}'}';

  /// Lo stesso profilo senza enfasi.
  _Combo get base => _Combo(days, duration, goal, gym, experience);

  Map<String, int> get knownReps => {
    for (final l in _knownLoadsByExperience[experience]!)
      if (l['kg'] != null && l['reps'] != null)
        l['exerciseId']! as String: (l['reps']! as num).toInt(),
  };

  Map<String, double> get knownKg => {
    for (final l in _knownLoadsByExperience[experience]!)
      if (l['kg'] != null)
        l['exerciseId']! as String: (l['kg']! as num).toDouble(),
  };
}

// Costante di formato di Epley, solo per la verifica della conversione.
const int _epleyDivisor = 30;

final List<_Combo> _combos = [
  for (final d in _days)
    for (final dur in _durations)
      for (final g in _goals)
        for (final gym in _gymTypes)
          for (final x in _experiences) _Combo(d, dur, g, gym, x),
  for (final d in _advancedOnlyDays)
    for (final dur in _durations)
      for (final g in _goals)
        for (final gym in _gymTypes)
          _Combo(d, dur, g, gym, _advancedExperience),
];

final List<_Combo> _emphasisCombos = [
  for (final d in _days)
    for (final dur in _durations)
      for (final g in _goals)
        for (final gym in _gymTypes)
          for (final e in _emphasisVariants)
            _Combo(d, dur, g, gym, _emphasisExperience, e),
  // I 6 giorni esistono solo per il livello avanzato (profilo 1.6).
  for (final d in _advancedOnlyDays)
    for (final dur in _durations)
      for (final g in _goals)
        for (final gym in _gymTypes)
          for (final e in _emphasisVariants)
            _Combo(d, dur, g, gym, _advancedExperience, e),
];

late KnowledgeBase _kb;
late Map<String, List<String>> _equipmentByGym;
late num _bandMin;
late num _bandMinNovice;
late num _trialLimit;
final File _planSchema = File('../kb/contract/plan.schema.json');

/// Esito di un profilo: il risultato oppure l'errore lanciato.
final Map<String, Object> _outcomes = {};

Map<String, Object?> _profileJson(_Combo c) => {
  'schemaVersion': c.days == 2
      ? '1.9'
      : c.days == 6
      ? '1.6'
      : c.emphasis.isEmpty
      ? '1.0'
      : '1.2',
  'goal': c.goal,
  'gym': {
    'type': c.gym,
    'equipment': _equipmentByGym[c.gym],
    'barKg': 20,
    'platesKg': [25, 20, 15, 10, 5, 2.5, 1.25],
  },
  'daysPerWeek': c.days,
  'sessionDurationMin': c.duration,
  'experience': c.experience,
  'knownLoads': [
    for (final l in _knownLoadsByExperience[c.experience]!)
      Map<String, Object?>.of(l),
  ],
  if (c.emphasis.isNotEmpty) 'emphasis': c.emphasis,
};

/// Serie dei manubri provate dalla matrice del profilo 1.4.
const Map<String, List<double>> _dumbbellSeries = {
  'ogni 2 kg': [
    2,
    4,
    6,
    8,
    10,
    12,
    14,
    16,
    18,
    20,
    22,
    24,
    26,
    28,
    30,
    32,
    34,
    36,
    38,
    40,
    42,
    44,
    46,
    48,
    50,
  ],
  'ogni 2,5 kg': [
    2.5,
    5,
    7.5,
    10,
    12.5,
    15,
    17.5,
    20,
    22.5,
    25,
    27.5,
    30,
    32.5,
    35,
    37.5,
    40,
    42.5,
    45,
    47.5,
    50,
  ],
  'mista': [2, 3, 4, 5, 6, 8, 10, 12.5, 15, 17.5, 20, 22.5, 25, 30, 35, 40, 50],
};

Map<String, Object?> _profileJson14(_Combo c, List<double> series) {
  final json = _profileJson(c.base);
  json['schemaVersion'] = c.days == 2
      ? '1.9'
      : c.days == 6
      ? '1.6'
      : '1.4';
  (json['gym']! as Map<String, Object?>)['dumbbellsKg'] = series;
  return json;
}

Object _generate(_Combo c) {
  try {
    return generatePlan(_profileJson(c), _kb);
  } catch (e, st) {
    return 'eccezione: $e\n$st';
  }
}

String _label(Object outcome) {
  if (outcome is Generated) return 'covered';
  if (outcome is NotCovered) return outcome.reason.name;
  if (outcome is InvalidProfile) return 'invalid';
  return 'exception';
}

Iterable<Map<String, Object?>> _exercisesOf(Map<String, Object?> plan) sync* {
  for (final s in plan['sessions']! as List<Object?>) {
    for (final b in (s! as Map<String, Object?>)['blocks']! as List<Object?>) {
      for (final e
          in (b! as Map<String, Object?>)['exercises']! as List<Object?>) {
        yield e! as Map<String, Object?>;
      }
    }
  }
}

/// Violazioni delle proprietà di un piano generato per [c]; vuota se rispetta
/// tutto.
List<String> _planViolations(
  _Combo c,
  Map<String, Object?> plan, {
  List<double>? dumbbellsKg,
}) {
  final out = <String>[];

  for (final e in planSchemaErrors(plan, _planSchema)) {
    out.add('schema: $e');
  }
  // Contratto 3.10 in ogni piano.
  const version = '3.11';
  if (plan['schemaVersion'] != version) {
    out.add('schemaVersion ${plan['schemaVersion']} invece di $version');
  }
  if (c.experience == _advancedExperience) {
    out.addAll(_advancedViolations(c, plan));
  }

  final prescription = _prescriptionOf(c.goal, c.experience);
  for (final s in plan['sessions']! as List<Object?>) {
    final m = s! as Map<String, Object?>;
    final minutes = m['estimatedDurationMin']! as num;
    if (minutes > c.duration) {
      out.add('seduta ${m['id']}: $minutes min oltre il limite ${c.duration}');
    }
    // La durata scritta è la stima per esercizio ricalcolata dal piano
    // (P-TIME-ESTIMATE).
    final expected = _expectedMinutes(m, prescription);
    if (minutes != expected) {
      out.add('seduta ${m['id']}: $minutes min, ricalcolati $expected');
    }
    // Nessun esercizio ripetuto nella stessa seduta.
    final seen = <String>{};
    for (final b in m['blocks']! as List<Object?>) {
      for (final e
          in (b! as Map<String, Object?>)['exercises']! as List<Object?>) {
        final id = (e! as Map<String, Object?>)['exerciseId']! as String;
        if (!seen.add(id)) out.add('seduta ${m['id']}: $id ripetuto');
      }
    }
  }

  final equipment = _equipmentByGym[c.gym]!.toSet();
  final ruleIds = {
    for (final r in plan['rationales']! as List<Object?>)
      (r! as Map<String, Object?>)['ruleId']! as String,
  };
  final known = c.knownKg;
  final knownReps = c.knownReps;
  final loadsById = <String, String>{};
  final estimatesById = <String, List<(num, num)>>{};
  for (final e in _exercisesOf(plan)) {
    final id = e['exerciseId']! as String;
    final kbExercise = _kb.exercises[id];
    if (kbExercise == null) {
      out.add('$id: esercizio assente dalla KB');
      continue;
    }
    final missing = kbExercise.requires.where((r) => !equipment.contains(r));
    if (missing.isNotEmpty) {
      out.add('$id: richiede ${missing.join(', ')}, assente dalla palestra');
    }
    for (final rule in e['rules']! as List<Object?>) {
      if (!ruleIds.contains(rule)) {
        out.add('$id: regola $rule senza motivazione');
      }
    }
    final name = e['name'];
    if (name is! Map ||
        name['it'] is! String ||
        (name['it'] as String).isEmpty ||
        name['en'] is! String ||
        (name['en'] as String).isEmpty) {
      out.add('$id: nome senza it o en');
    }

    final load = e['initialLoad']! as Map<String, Object?>;
    final kg = load['kg'] as num?;
    final source = load['source'];
    // Le occorrenze hanno la stessa origine; il carico convertito
    // (`estimate`) può cambiare con le ripetizioni minime dell'occorrenza, e
    // la serie di prova vale solo dove le ripetizioni la reggono: altrove il
    // carico si digita.
    final loadKey = source == 'estimate'
        ? '$source'
        : '$kg/${source == 'trial_set' ? 'manual' : source}';
    loadsById.putIfAbsent(id, () => loadKey);
    if (loadsById[id] != loadKey) {
      out.add('$id: carichi iniziali diversi tra le occorrenze');
    }
    if (source == 'estimate' && kg != null) {
      // Più ripetizioni minime, carico non più alto.
      final repsMin = (e['reps']! as Map<String, Object?>)['min']! as num;
      for (final other in estimatesById[id] ?? const <(num, num)>[]) {
        if ((other.$1 < repsMin && other.$2 < kg) ||
            (other.$1 > repsMin && other.$2 > kg)) {
          out.add('$id: carico convertito non decrescente con le ripetizioni');
        }
      }
      (estimatesById[id] ??= []).add((repsMin, kg));
    }
    if (known.containsKey(id)) {
      final reps = knownReps[id];
      if (reps == null) {
        if (source != 'profile' || kg?.toDouble() != known[id]) {
          out.add('$id: carico noto ${known[id]} ma initialLoad $kg/$source');
        }
      } else {
        // Carico con ripetizioni: convertito. Mai oltre il massimale stimato
        // di quella serie, mai nullo; multiplo del passo, o un manubrio della
        // serie del profilo (1.4) per i manubri.
        final series = kbExercise.equipment == 'dumbbell' ? dumbbellsKg : null;
        final step = series == null ? kbExercise.stepKg : null;
        final e1rm = known[id]! * (1 + reps / _epleyDivisor);
        if (source != 'estimate' ||
            kg == null ||
            kg <= 0 ||
            kg > e1rm ||
            (step != null && (kg / step) % 1 != 0) ||
            (series != null && !series.contains(kg.toDouble()))) {
          out.add(
            '$id: carico noto ${known[id]} x $reps ma initialLoad '
            '$kg/$source',
          );
        }
      }
    } else if (kg != null) {
      out.add('$id: kg $kg senza un carico noto nel profilo');
    } else if (source != 'trial_set' && source != 'manual') {
      out.add('$id: kg nullo con source $source');
    }
    if (source == 'trial_set' && kbExercise.whenLoadUnknown != 'trial_set') {
      out.add(
        '$id: prova non ammessa dalla KB (${kbExercise.whenLoadUnknown})',
      );
    }
    if (e['askLoad'] == true && source == null) {
      out.add('$id: askLoad senza source');
    }
    // Stacco da terra e sumo restano entro il loro intervallo (P-HINGE-FLOOR).
    final ceiling = kbExercise.repsCeiling;
    final repsMax = (e['reps']! as Map<String, Object?>)['max']! as num;
    if (ceiling != null && repsMax > ceiling.max) {
      out.add('$id: $repsMax ripetizioni oltre il tetto ${ceiling.max}');
    }
    // Piegamenti, nordic e simili solo se la palestra non offre un esercizio
    // dello stesso schema con il carico regolabile (loadFallback,
    // P-PUSH-UP-LOW-LOAD, P-LOAD-REGULATED).
    if (kbExercise.loadFallback &&
        _kb.exercises.values.any(
          (o) =>
              !o.loadFallback &&
              o.pattern == kbExercise.pattern &&
              o.primaryMuscle == kbExercise.primaryMuscle &&
              o.requires.every(equipment.contains),
        )) {
      out.add('$id: esercizio di riserva con attrezzi a disposizione');
    }
  }
  // Affondi, bulgari e lat machine mai sotto il loro minimo (P-REPS-FLOOR).
  for (final e in _exercisesOf(plan)) {
    final floor = _kb.exercises[e['exerciseId']! as String]?.repsFloor;
    final repsMin = (e['reps']! as Map<String, Object?>)['min']! as num;
    if (floor != null && repsMin < floor.min) {
      out.add('${e['exerciseId']}: $repsMin ripetizioni sotto il minimo');
    }
  }
  if (c.goal == 'strength') out.addAll(_strengthViolations(c, plan));
  // Uno stesso stacco da terra al più una volta a settimana (P-HINGE-FLOOR).
  final heavyFloor = <String, int>{};
  for (final e in _exercisesOf(plan)) {
    final id = e['exerciseId']! as String;
    if (_kb.exercises[id]?.repsCeiling != null) {
      heavyFloor[id] = (heavyFloor[id] ?? 0) + 1;
    }
  }
  for (final entry in heavyFloor.entries) {
    if (entry.value > 1) out.add('${entry.key}: ${entry.value} volte');
  }

  // Serie di prova solo se ripetizioni minime + RIR più alto delle settimane
  // di carico restano entro `maxRepsPlusRir` (stessa regola del motore).
  final weeks = [
    for (final w
        in (plan['mesocycle']! as Map<String, Object?>)['weeks']!
            as List<Object?>)
      w! as Map<String, Object?>,
  ];
  final loadRirs = [
    for (final w in weeks)
      if (w['type'] == 'load') w['rirTarget']! as num,
  ];
  final maxLoadRir = loadRirs.reduce((a, b) => a > b ? a : b);
  for (final e in _exercisesOf(plan)) {
    final load = e['initialLoad']! as Map<String, Object?>;
    if (load['source'] != 'trial_set') continue;
    final repsMin = (e['reps']! as Map<String, Object?>)['min']! as num;
    if (repsMin + maxLoadRir > _trialLimit) {
      out.add(
        '${e['exerciseId']}: prova con $repsMin + $maxLoadRir oltre '
        '$_trialLimit',
      );
    }
  }

  final totals = _weeklySets(plan);
  // La rampa del volume non porta un muscolo oltre il tetto della fascia nella
  // settimana più carica (P-VOL-RAMP); i muscoli che cedono per primi non
  // contano.
  final cap = _kb.weeklyVolumeCapFor(c.experience)!;
  final ramped = _weeklySets(plan, includeRamp: true);
  for (final m in ramped.keys) {
    if (_kb.cedeFirstMuscles.contains(m)) continue;
    if (ramped[m]! > cap + 1e-9 && ramped[m]! > (totals[m] ?? 0) + 1e-9) {
      out.add('rampa: $m a ${ramped[m]} oltre il tetto $cap');
    }
  }
  // Equilibrio (P-TIME-TRIM): nessun muscolo grande a zero, femorali almeno
  // metà dei quadricipiti da 60 minuti in su.
  for (final m in _kb.trimProtectedMuscles) {
    if (c.duration == _durations.first && _zeroAllowedAt45.contains(m)) {
      continue;
    }
    if ((totals[m] ?? 0) <= 0) out.add('equilibrio: $m a zero');
  }
  if (c.duration > _durations.first) {
    for (final m in _deltHeadsFrom60) {
      if ((totals[m] ?? 0) <= 0) out.add('deltoide: $m a zero');
    }
    // Il deltoide laterale al suo minimo con massa o entrambi
    // (P-SIDE-DELTS-FLOOR).
    final sideMin = _kb.weeklyVolumeMinFor(_sideDelts)!;
    // Può scendere fino al minimo di fondo quando cede serie ai muscoli grandi o
    // ai polpacci rimasti sotto la fascia (P-SMALL-YIELD).
    final rule = _kb.yieldSets!;
    final yielding = [...rule.to, ...rule.then].any(
      (m) =>
          (totals[m] ?? 0) + 1e-9 <
          _kb.weeklyVolumeMinFor(m, c.goal, c.experience)!,
    );
    // Un'alzata laterale può essere diventata un'apertura posteriore o la
    // seconda seduta dei polpacci (P-REAR-DELTS, P-CALVES-SPREAD): allora il
    // muscolo che l'ha presa ha più di quanto fa scattare lo scambio.
    final shared = _kb.shareIsolation.any(
      (r) => r.from == _sideDelts && (totals[r.to] ?? 0) > r.toAtMost,
    );
    if (_bandGoals.contains(c.goal) &&
        (totals[_sideDelts] ?? 0) + 1e-9 <
            (yielding || shared ? _kb.weeklyVolumeFloor! : sideMin)) {
      out.add('deltoide laterale: ${totals[_sideDelts]} sotto $sideMin');
    }
  }
  // A 45 minuti con tre multiarticolari riscaldati per seduta il tempo non
  // basta sempre (C-TIME-VOLUME).
  // Con l'enfasi sui quadricipiti la persona chiede più lavoro proprio lì:
  // con la forza le serie di back-off degli squat (P-STRENGTH-BACKOFF) e
  // l'enfasi insieme portano i quadricipiti oltre il doppio dei femorali.
  // Con due giorni e la forza i tre principali (squat, panca, stacco) prendono
  // quasi tutto il tempo e lo stacco rumeno di Full A cede per primo
  // (C-TWO-DAYS-VOLUME).
  final quadEmphasis =
      (c.goal == 'strength' && c.emphasis.contains('quadriceps')) ||
      (c.goal == 'strength' && c.days == 2);
  if (c.duration > _durations.first &&
      !quadEmphasis &&
      !_knownBalanceExceptions.containsKey(c.key) &&
      (totals['hamstrings'] ?? 0) + 1e-9 < (totals['quadriceps'] ?? 0) / 2) {
    out.add(
      'equilibrio: femorali ${totals['hamstrings']} sotto metà dei '
      'quadricipiti ${totals['quadriceps']}',
    );
  }
  if (!_bandGoals.contains(c.goal)) return out;
  // Una seduta accorciata per la durata (P-TIME-TRIM) può lasciare un muscolo
  // sotto la soglia: il compromesso è dichiarato in C-TIME-VOLUME.
  if (_trimmed(c, plan)) return out;
  // Con due sedute a settimana il minimo della fascia non entra per ogni
  // muscolo grande nemmeno a 90 minuti: il compromesso è dichiarato in
  // C-TWO-DAYS-VOLUME.
  if (c.days == 2) return out;
  // Con i recuperi corti il tempo era già finito (P-REST-SHORT): al più una
  // serie sotto il minimo.
  final slack =
      _exercisesOf(plan)
          .any((e) => (e['rules']! as List<Object?>).contains('REST-SHORT'))
      ? 1
      : 0;
  for (final muscle in [
    ..._volumeMuscles,
    ...?_extraVolumeMusclesByDays[c.days],
  ]) {
    final sets = totals[muscle] ?? 0;
    // Il minimo dipende dal livello (P-VOL-NOVICE).
    final min = c.experience == 'under_6_months' ? _bandMinNovice : _bandMin;
    if (sets + slack + 1e-9 < min) {
      out.add('volume $muscle: $sets serie frazionarie sotto la soglia $min');
    }
  }
  return out;
}

/// Esercizi che contano come squat e panca con il bilanciere per la
/// frequenza della forza (P-STRENGTH-STRUCTURE): nomi della KB.
/// Con le varianti della seconda seduta (P-STRENGTH-VARIATION): squat con
/// fermo e Larsen press contano come squat e panca.
const Set<String> _barbellSquats = {'squat', 'front_squat', 'pause_squat'};
const Set<String> _barbellBench = {'barbell_bench_press', 'larsen_press'};

/// Quota minima di serie pesanti controllata nei piani forza: sotto i due
/// terzi di `heavySetShare` perché i template della forza tengono isolamenti
/// a 8-12 ripetizioni per i muscoli piccoli (C-STRENGTH-VOLUME).
const double _strengthHeavyFloor = 0.45;

/// Proprietà dei piani forza: con bilanciere, rack e panca squat e panca
/// almeno due volte a settimana e uno stacco da principale; fuori dai soli
/// manubri, quota di serie pesanti almeno [_strengthHeavyFloor].
List<String> _strengthViolations(_Combo c, Map<String, Object?> plan) {
  final out = <String>[];
  final equipment = _equipmentByGym[c.gym]!.toSet();
  if (equipment.containsAll(const ['barbell', 'rack', 'bench'])) {
    var squat = 0, bench = 0, hinge = 0;
    for (final s in plan['sessions']! as List<Object?>) {
      final ids = <String>{};
      var heavyHinge = false;
      for (final b
          in (s! as Map<String, Object?>)['blocks']! as List<Object?>) {
        for (final e
            in (b! as Map<String, Object?>)['exercises']! as List<Object?>) {
          final ex = e! as Map<String, Object?>;
          final id = ex['exerciseId']! as String;
          ids.add(id);
          final max = (ex['reps']! as Map<String, Object?>)['max']! as num;
          // Chi comincia ha le alzate a 6-8 (P-STRENGTH-NOVICE).
          final heavyMax = c.experience == 'under_6_months' ? 8 : 5;
          if (_kb.exercises[id]!.pattern == 'hinge' && max <= heavyMax) {
            heavyHinge = true;
          }
        }
      }
      if (ids.any(_barbellSquats.contains)) squat++;
      if (ids.any(_barbellBench.contains)) bench++;
      if (heavyHinge) hinge++;
    }
    // Con due giorni il secondo squat è un complementare di Full B, che il
    // taglio per la durata può togliere (C-TWO-DAYS-VOLUME): resta almeno lo
    // squat principale di Full A.
    // A 3 giorni da 45 minuti anche lo squat leggero di Full C
    // (P-STRENGTH-ORDER) può cadere.
    final squatMin = c.days == 2 || (c.days == 3 && c.duration == 45) ? 1 : 2;
    if (squat < squatMin) out.add('forza: squat $squat volte a settimana');
    if (bench < 2) out.add('forza: panca $bench volte a settimana');
    // Lo stacco da terra (per chi comincia lo stacco rumeno,
    // P-BEGINNER-SIMPLER) come principale; lo stesso stacco da terra mai due
    // volte a settimana lo controlla P-HINGE-FLOOR.
    if (hinge < 1) out.add('forza: nessuno stacco da principale');
  }
  // Con i soli manubri il carico non basta per lavorare a 1-6 ripetizioni
  // su tutto (goblet squat, affondi): la quota non si controlla.
  if (c.gym == 'dumbbells') return out;
  var heavy = 0, total = 0;
  final share = _prescriptionOf(c.goal, c.experience).heavySetShare!;
  for (final e in _exercisesOf(plan)) {
    // Il facoltativo e gli esercizi dell'enfasi (scelta della persona) non
    // contano nella quota.
    if (e['optional'] == true) continue;
    if ((e['rules']! as List<Object?>).contains(emphasisRuleId)) continue;
    final sets = (e['sets']! as num).toInt();
    total += sets;
    final max = (e['reps']! as Map<String, Object?>)['max']! as num;
    // I manubri al loro intervallo più basso contano (P-DUMBBELL-REPS).
    final dumbbell = e['equipment'] == 'dumbbell';
    final lowest = c.experience == 'under_6_months' ? 12 : 10;
    final compound = _kb.exercises[e['exerciseId']]!.isCompound;
    if (max <= (dumbbell && compound ? lowest : share.repsMax)) heavy += sets;
  }
  if (heavy < _strengthHeavyFloor * total) {
    out.add('forza: $heavy serie pesanti su $total');
  }
  return out;
}

/// Durata di una seduta del piano ricalcolata dal JSON con la stima per
/// esercizio della prescrizione (P-TIME-ESTIMATE): blocco singolo serie ×
/// (esecuzione + recupero) + cambio + riscaldamento; superset con il recupero
/// del blocco per giro; per eccesso al minuto, più i minuti delle tecniche.
/// Gli esercizi facoltativi (il finisher) non contano.
int _expectedMinutes(Map<String, Object?> session, KbPrescription p) {
  final model = p.perExercise!;
  var seconds = 0;
  var technique = 0;
  for (final b in session['blocks']! as List<Object?>) {
    final block = b! as Map<String, Object?>;
    final superset = block['type'] == 'superset';
    var rounds = 0;
    for (final e in block['exercises']! as List<Object?>) {
      final ex = e! as Map<String, Object?>;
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
                perSide: _kb.exercises[ex['exerciseId']]?.perSide ?? false,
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

/// Vero se il motore ha tolto slot per far stare le sedute nella durata: il
/// piano ha meno esercizi dello stesso profilo con la durata massima.
bool _trimmed(_Combo c, Map<String, Object?> plan) {
  final now = _generate(c.base);
  final long = _generate(
    _Combo(c.days, _durations.last, c.goal, c.gym, c.experience),
  );
  if (now is! Generated || long is! Generated) return false;
  return _exercisesOf(now.plan).length < _exercisesOf(long.plan).length;
}

/// Serie frazionarie settimanali per muscolo (primario 1, secondari 0,5 dalla KB).
/// Con [includeRamp] contano anche le serie della rampa (la settimana più
/// carica).
Map<String, double> _weeklySets(
  Map<String, Object?> plan, {
  bool includeRamp = false,
}) {
  final totals = <String, double>{};
  for (final e in _exercisesOf(plan)) {
    final sets =
        (e['sets']! as num) + (includeRamp ? (e['rampSets'] as num?) ?? 0 : 0);
    final muscles = e['muscles']! as List<Object?>;
    for (var i = 0; i < muscles.length; i++) {
      final weight = i == 0 ? _kb.primaryWeight : _kb.secondaryWeight;
      final m = muscles[i]! as String;
      totals[m] = (totals[m] ?? 0) + sets * weight;
    }
  }
  return totals;
}

/// Id del template di un piano (`id` = template e tipo di palestra).
String _templateOf(_Combo c, Map<String, Object?> plan) {
  final id = plan['id']! as String;
  return id.substring(0, id.length - c.gym.length - 1);
}

/// Esercizi aggiunti per enfasi (regola `EMPHASIS`) per seduta.
Map<String, int> _emphasisCounts(Map<String, Object?> plan) {
  final out = <String, int>{};
  for (final s in plan['sessions']! as List<Object?>) {
    final m = s! as Map<String, Object?>;
    for (final b in m['blocks']! as List<Object?>) {
      for (final e
          in (b! as Map<String, Object?>)['exercises']! as List<Object?>) {
        final rules = (e! as Map<String, Object?>)['rules']! as List<Object?>;
        if (rules.contains(emphasisRuleId)) {
          out.update(m['id']! as String, (n) => n + 1, ifAbsent: () => 1);
        }
      }
    }
  }
  return out;
}

/// Posti delle enfasi del profilo nel template, per seduta.
Map<String, int> _placementCounts(_Combo c, String template) {
  final out = <String, int>{};
  for (final e in c.emphasis) {
    for (final p in _kb.emphases[e]!.placements[template] ?? const []) {
      out.update(p.session, (n) => n + 1, ifAbsent: () => 1);
    }
  }
  return out;
}

/// Violazioni proprie dell'enfasi: volume del distretto non sotto il piano
/// senza enfasi; esercizi aggiunti non oltre i posti; un posto non applicato
/// solo se la seduta non ha spazio per le sue serie (durata).
List<String> _emphasisViolations(
  _Combo c,
  Map<String, Object?> plan,
  Map<String, Object?> basePlan,
) {
  final out = <String>[];
  final withEmphasis = _weeklySets(plan);
  final withoutEmphasis = _weeklySets(basePlan);
  final cited = {
    for (final e in _exercisesOf(plan))
      for (final r in e['rules']! as List<Object?>) r! as String,
  };
  for (final e in c.emphasis) {
    var gained = 0.0;
    for (final m in _kb.emphases[e]!.muscles) {
      gained += (withEmphasis[m] ?? 0) - (withoutEmphasis[m] ?? 0);
      if ((withEmphasis[m] ?? 0) + 1e-9 < (withoutEmphasis[m] ?? 0)) {
        out.add(
          'enfasi $e, $m: ${withEmphasis[m]} serie sotto le ${withoutEmphasis[m]} '
          'senza enfasi',
        );
      }
    }
    // Il distretto scelto ha più serie che senza enfasi, oppure il piano dice
    // che non c'è posto (P-EMPHASIS-TRADE).
    final template = _templateOf(c, plan);
    final hasPlacements =
        (_kb.emphases[e]!.placements[template] ?? const []).isNotEmpty;
    if (hasPlacements &&
        gained <= 1e-9 &&
        !cited.contains(emphasisNoRoomRuleId) &&
        !cited.contains(emphasisAtCapRuleId)) {
      out.add('enfasi $e: nessuna serie in più e nessuna frase che lo dica');
    }
  }
  // Un esercizio con serie diverse dal suo ruolo è dell'enfasi o ha ceduto
  // serie all'enfasi, e lo dice; non scende sotto il minimo per esercizio.
  final minSets = _prescriptionOf(c.goal, c.experience).minSetsPerExercise!;
  for (final ex in _exercisesOf(plan)) {
    final rules = ex['rules']! as List<Object?>;
    final sets = ex['sets']! as int;
    if (sets < minSets) out.add('${ex['exerciseId']}: $sets serie');
    if (rules.contains(emphasisTradeRuleId) && rules.contains(emphasisRuleId)) {
      out.add('${ex['exerciseId']}: enfasi che cede serie all\'enfasi');
    }
  }
  // Nessun muscolo che ha ceduto serie scende sotto la soglia della fascia
  // se senza enfasi ci stava.
  for (final entry in withoutEmphasis.entries) {
    final m = entry.key;
    if (_kb.volumeExcludedMuscles.contains(m)) continue;
    // Il minimo del muscolo (`bandMinByMuscle`, P-SIDE-DELTS-FLOOR).
    final min = _kb.weeklyVolumeMinFor(m)!;
    // Con la forza la fascia non è un obiettivo (P-STRENGTH-REP-ZONE): una
    // serie frazionaria può mancare quando l'esercizio dell'enfasi ne sposta.
    // Anche tra il deltoide laterale e i muscoli grandi a cui cede serie
    // (P-SMALL-YIELD): con l'enfasi lo scambio può non trovare posto.
    final yields = {_sideDelts, ..._kb.yieldSets!.to};
    final slack = c.goal == 'strength' || yields.contains(m) ? 1 : 0;
    if (entry.value + 1e-9 >= min &&
        (withEmphasis[m] ?? 0) + slack + 1e-9 < min) {
      out.add('$m: ${withEmphasis[m]} sotto la soglia $min per l\'enfasi');
    }
  }
  // Un muscolo grande che ha ceduto serie all'enfasi non scende sotto il
  // muscolo piccolo (non scelto) che ne ha di più nel piano senza enfasi
  // (P-EMPHASIS-TRADE).
  final emphasised = {
    for (final id in c.emphasis) ...?_kb.emphases[id]?.muscles,
  };
  // (P-EMPHASIS-TRADE). Il motore confronta prima degli ultimi riempimenti:
  // qui vale il minore tra il piano senza enfasi e quello con.
  var largestSmall = 0.0;
  for (final e in withoutEmphasis.entries) {
    if (_kb.trimProtectedMuscles.contains(e.key) ||
        _kb.volumeExcludedMuscles.contains(e.key) ||
        emphasised.contains(e.key)) {
      continue;
    }
    final now = withEmphasis[e.key] ?? 0;
    final small = now < e.value ? now : e.value;
    if (small > largestSmall) largestSmall = small;
  }
  for (final ex in _exercisesOf(plan)) {
    final rules = ex['rules']! as List<Object?>;
    final m = (ex['muscles']! as List<Object?>).first! as String;
    if (!rules.contains(emphasisTradeRuleId) ||
        !_kb.trimProtectedMuscles.contains(m)) {
      continue;
    }
    // Il riempimento finale può dare una serie in più al piccolo (due esercizi
    // che lo allenano di riflesso).
    if ((withEmphasis[m] ?? 0) + 1 + 1e-9 < largestSmall) {
      out.add('$m: ${withEmphasis[m]} sotto i muscoli piccoli ($largestSmall)');
    }
  }
  final template = _templateOf(c, plan);
  final placed = _placementCounts(c, template);
  final added = _emphasisCounts(plan);
  final prescription = _prescriptionOf(c.goal, c.experience);
  // Minuti di uno slot complementare, per eccesso: serie × (esecuzione +
  // recupero più lungo) più il cambio, più un minuto per l'arrotondamento
  // della seduta (P-TIME-ESTIMATE).
  final accessory = prescription.roles['accessory']!;
  final model = prescription.perExercise!;
  final longestRest = accessory.restUpper > accessory.restLower
      ? accessory.restUpper
      : accessory.restLower;
  final slotMinutes =
      ((accessory.sets *
                      (model.executionSeconds(
                            accessory.repsMin,
                            accessory.repsMax,
                          ) +
                          longestRest) +
                  model.changeoverSeconds) /
              60)
          .ceil() +
      1;
  for (final s in plan['sessions']! as List<Object?>) {
    final m = s! as Map<String, Object?>;
    final id = m['id']! as String;
    final want = placed[id] ?? 0;
    final got = added[id] ?? 0;
    if (got > want) out.add('seduta $id: $got esercizi di enfasi, posti $want');
    final minutes = m['estimatedDurationMin']! as num;
    // Un posto i cui candidati disponibili sono già tutti nella seduta non si
    // applica: l'enfasi non ripete un esercizio, né uno quasi uguale.
    final inSession = {
      for (final b in m['blocks']! as List<Object?>)
        for (final e in (b! as Map)['exercises']! as List<Object?>)
          (e! as Map)['exerciseId']! as String,
    };
    final equipment = ((_profileJson(c)['gym']! as Map)['equipment']! as List)
        .cast<String>();
    var blocked = 0;
    for (final e in c.emphasis) {
      for (final pl in _kb.emphases[e]!.placements[template] ?? const []) {
        if (pl.session != id) continue;
        // Un posto `onlyBelowCap` resta vuoto se il muscolo, con le serie
        // minime in più, passerebbe il tetto (P-VOL-BAND-CAP).
        final muscle = _kb.exercises[pl.slot.candidates.first]!.primaryMuscle;
        final peak = _weeklySets(plan, includeRamp: true)[muscle] ?? 0;
        if ((pl.onlyBelowCap || cited.contains(emphasisAtCapRuleId)) &&
            peak + minSets > _kb.weeklyVolumeCapFor(c.experience)!) {
          blocked++;
          continue;
        }
        final available = [
          for (final x in pl.slot.candidates)
            // Una riserva con un altro schema entra solo se non c'è altro.
            if (_kb.exercises[x]!.pattern == pl.slot.pattern &&
                _kb.exercises[x]!.requires.every(equipment.contains))
              x,
        ];
        if (available.every(
          (x) => inSession.any((o) => _kb.sameFamily(x, o)),
        )) {
          blocked++;
        }
      }
    }
    // Un distretto che ha ricevuto serie al posto di un esercizio
    // (P-EMPHASIS-SETS) può aver liberato minuti togliendo un esercizio.
    if (cited.contains(emphasisSetsRuleId)) continue;
    if (got < want - blocked && minutes + slotMinutes <= c.duration) {
      out.add(
        'seduta $id: ${want - got} posti non applicati con $minutes '
        'min su ${c.duration}: la durata non lo spiega',
      );
    }
  }
  return out;
}

/// Prescrizione dell'obiettivo per il livello [experience], come il motore:
/// quella che dichiara il livello, altrimenti quella senza livello (la
/// matrice dell'enfasi usa `6_months_2_years`, e `over_2_years` a 6 giorni).
KbPrescription _prescriptionOf(String goal, String experience) {
  final byGoal = ([..._kb.prescriptions]..sort((a, b) => a.id.compareTo(b.id)))
      .where((p) => p.appliesTo.contains(goal))
      .toList();
  return byGoal.firstWhere(
    (p) => p.experience.contains(experience),
    orElse: () => byGoal.firstWhere((p) => p.experience.isEmpty),
  );
}

/// Livello con i template avanzati (KB 0.31.0).
const String _advancedExperience = 'over_2_years';

/// Proprietà del livello avanzato: nessuna tecnica dell'ultima serie su un
/// multiarticolare pesante; drop set e myo-reps solo fuori dai superset e al
/// più `maxTechniquesPerSession` per seduta; con la forza solo il cedimento;
/// le tecniche partono prima dello scarico; i multiarticolari pesanti hanno il
/// RIR minimo; da 60 minuti almeno un superset per seduta.
List<String> _advancedViolations(_Combo c, Map<String, Object?> plan) {
  final out = <String>[];
  final weeks = [
    for (final w
        in (plan['mesocycle']! as Map<String, Object?>)['weeks']!
            as List<Object?>)
      w! as Map<String, Object?>,
  ];
  final lastLoad =
      weeks.lastWhere((w) => w['type'] == 'load')['number']! as int;
  final techniques =
      (plan['parameters']! as Map<String, Object?>)['intensityTechniques']
          as Map<String, Object?>?;
  if (techniques != null && (techniques['fromWeek']! as int) > lastLoad) {
    out.add(
      'tecniche dalla settimana ${techniques['fromWeek']}, dopo il carico',
    );
  }
  final max = _kb.maxTechniquesPerSession!;
  for (final s in plan['sessions']! as List<Object?>) {
    final m = s! as Map<String, Object?>;
    var extended = 0;
    var supersets = 0;
    for (final b in m['blocks']! as List<Object?>) {
      final block = b! as Map<String, Object?>;
      if (block['type'] == 'superset') supersets++;
      for (final e in block['exercises']! as List<Object?>) {
        final ex = e! as Map<String, Object?>;
        final id = ex['exerciseId']! as String;
        final heavy = _kb.exercises[id]!.heavyCompound;
        final lastSet = ex['lastSet'] as String?;
        if (heavy && ex['rirFloor'] == null) {
          out.add('$id: pesante senza rirFloor');
        }
        if (lastSet == null) continue;
        final kbExercise = _kb.exercises[id]!;
        if (heavy) out.add('$id: $lastSet su un multiarticolare pesante');
        if (kbExercise.noFailure) {
          out.add('$id: $lastSet su un esercizio noFailure');
        }
        if (lastSet != 'failure' && !kbExercise.isIsolation) {
          out.add('$id: $lastSet su un esercizio non di isolamento');
        }
        for (final a in (ex['alternatives'] as List<Object?>?) ?? const []) {
          final altId = (a! as Map<String, Object?>)['exerciseId']! as String;
          final alt = _kb.exercises[altId]!;
          if (alt.heavyCompound ||
              alt.noFailure ||
              (lastSet != 'failure' && !alt.isIsolation)) {
            out.add('$id: alternativa $altId non adatta a $lastSet');
          }
        }
        if (c.goal == 'strength' && lastSet != 'failure') {
          out.add('$id: $lastSet con l\'obiettivo forza');
        }
        if (lastSet != 'failure') {
          extended++;
          if (block['type'] == 'superset') {
            out.add('$id: $lastSet in un superset');
          }
        }
      }
    }
    if (extended > max) {
      out.add('seduta ${m['id']}: $extended tecniche, al più $max');
    }
    // Con due giorni non c'è un template avanzato: vale il full body a 2
    // giorni di tutti i livelli, con i superset brevi fino a 60 minuti
    // (P-SPLIT-FULL-BODY-2D).
    // Nella forza una seduta può non averne: niente due stazioni insieme
    // (P-SUPERSET-NEARBY).
    if (c.duration >= 60 &&
        supersets == 0 &&
        c.days != 2 &&
        c.goal != 'strength') {
      out.add('seduta ${m['id']}: nessun superset a ${c.duration} minuti');
    }
  }
  return out;
}

/// Posti applicati e posti totali dell'enfasi per «template durata», sui
/// profili coperti della matrice dell'enfasi. Va cambiata solo di proposito,
/// insieme alla KB (`kb/emphasis/`, template o prescrizioni).
const Map<String, (int, int)> _expectedEmphasis = {
  // Dalla KB 0.40.0 le estensioni vengono prima e l'enfasi fa posto togliendo
  // serie solo a chi resta nella fascia (P-EMPHASIS-TRADE), con la stima del
  // tempo per esercizio (P-TIME-ESTIMATE): a 45 minuti entra di rado (nel full
  // body mai), e non prende il posto delle estensioni dei muscoli sotto la
  // fascia. Un posto non applicato è spiegato dalla durata o
  // dall'esercizio già nella seduta (controllato da _emphasisViolations), e un
  // distretto senza serie in più cita EMPHASIS-NO-ROOM. Dalla KB 0.41.0 le
  // alzate laterali e le distensioni sopra la testa non cedono più serie:
  // il deltoide laterale, contato a parte, è sotto la fascia
  // (P-VOL-DELT-HEADS, C-SIDE-DELTS-BAND), e nel full body da 75 minuti
  // entrano meno posti (da 84 a 56). Dalla KB 0.49.0 la stessa settimana
  // preferisce esercizi diversi tra quelli equivalenti (P-WEEK-VARIATION): in
  // qualche seduta l'esercizio dell'enfasi c'è già, e il posto non serve.
  // Dalla KB 0.50.0 gli isolamenti alternano 8-12 e 10-15 ripetizioni
  // (P-REPS-ROTATION): le sedute con la fascia 10-15 durano un po' di più e
  // nell'upper/lower da 60 minuti entrano meno posti (da 51 a 39), mentre le
  // serie totali della settimana non scendono in nessuna durata. Dalla KB
  // 0.51.0 i quattro esercizi nuovi con i manubri danno all'enfasi del piano a
  // 5 e 6 giorni qualche posto in più (a 5 giorni e 60 minuti due in meno).
  // Dalla KB 0.63.0 un'enfasi che lascerebbe il distretto con meno serie del
  // piano senza non entra (P-EMPHASIS-NO-LOSS): a 2, 3, 4 e 5 giorni qualche
  // posto in meno, e erano posti che non davano serie in più. A 6 giorni i
  // quadricipiti hanno due posti, solo sotto il tetto.
  // Dalla KB 0.64.0 un distretto senza posto per un esercizio riceve serie agli
  // esercizi che ha (P-EMPHASIS-SETS): contano meno posti a 45 e 60 minuti, ma
  // le enfasi con almeno una serie in più passano dal 53% al 70% dei piani.
  // Dalla KB 0.65.0 un posto con solo esercizi quasi uguali a quelli della seduta
  // diventa serie in più (P-VARIANT-FAMILY): contano meno posti da 75 minuti, ma
  // le serie in più del distretto restano quelle di prima.
  // Dalla KB 0.66.0 gli esercizi a un lato alla volta contano il tempo dei due
  // lati (P-TIME-ESTIMATE): a 2 giorni e 75 minuti il tempo che sembrava libero
  // non c'era e l'enfasi dà serie agli esercizi che ci sono.
  // Dalla KB 0.72.0 i superset stanno in un solo posto (P-SUPERSET-NEARBY) e
  // liberano meno tempo: a 2 e 4 giorni entrano meno posti, a 3 di più.
  // Dalla KB 0.69.0 il taglio tiene la seconda seduta dei muscoli grandi e le
  // tirate della forza hanno un secondo multiarticolare (P-TIME-TRIM,
  // P-STRENGTH-TIME): resta meno da cedere, e i posti scendono da 996 a 960.
  // Dalla KB 0.70.0 il leg curl scivolato è una riserva (P-LOAD-REGULATED): a
  // 2 giorni da 45 minuti in casa, con ogni muscolo sotto il minimo, l'enfasi
  // non trova più posto.
  'advanced_ppl_6d 45': (39, 144),
  'advanced_ppl_6d 60': (54, 144),
  'advanced_ppl_6d 75': (51, 144),
  'advanced_ppl_6d 90': (62, 144),
  // Dalla KB 0.58.0 il piano a 2 giorni (full_body_2d): due full body con
  // le estensioni dei muscoli sotto la fascia prima dell'enfasi
  // (C-TWO-DAYS-VOLUME), quindi l'enfasi entra di rado a ogni durata.
  'full_body_2d 45': (0, 144),
  'full_body_2d 60': (0, 144),
  'full_body_2d 75': (12, 144),
  'full_body_2d 90': (9, 144),
  'full_body_3d 45': (9, 144),
  'full_body_3d 60': (0, 144),
  'full_body_3d 75': (42, 144),
  'full_body_3d 90': (119, 144),
  'upper_lower_4d 45': (3, 126),
  'upper_lower_4d 60': (43, 126),
  'upper_lower_4d 75': (91, 126),
  'upper_lower_4d 90': (94, 126),
  'ppl_ul_5d 45': (40, 126),
  'ppl_ul_5d 60': (77, 126),
  'ppl_ul_5d 75': (80, 126),
  'ppl_ul_5d 90': (84, 126),
};

/// Conteggi dell'enfasi: posti applicati e totali per «template durata», e
/// profili coperti con tutti, alcuni o nessun posto applicato.
({Map<String, (int, int)> byKey, int all, int some, int none})
_emphasisStats() {
  final byKey = <String, (int, int)>{};
  var all = 0, some = 0, none = 0;
  for (final c in _emphasisCombos) {
    final outcome = _outcomes[c.key];
    if (outcome is! Generated) continue;
    final template = _templateOf(c, outcome.plan);
    final k = '$template ${c.duration}';
    final a = _emphasisCounts(outcome.plan).values.fold(0, (x, y) => x + y);
    final t = _placementCounts(c, template).values.fold(0, (x, y) => x + y);
    final prev = byKey[k] ?? (0, 0);
    byKey[k] = (prev.$1 + a, prev.$2 + t);
    if (a == t) {
      all++;
    } else if (a == 0) {
      none++;
    } else {
      some++;
    }
  }
  return (byKey: byKey, all: all, some: some, none: none);
}

String _emphasisReport() {
  final stats = _emphasisStats();
  final keys = stats.byKey.keys.toList()..sort();
  return [
    'Enfasi (${_emphasisCombos.length} profili, livello $_emphasisExperience; '
        '6 giorni con $_advancedExperience):',
    for (final k in keys)
      '  ${k.padRight(20)} posti applicati '
          '${stats.byKey[k]!.$1}/${stats.byKey[k]!.$2}',
    '  profili coperti: ${stats.all} con tutti i posti, ${stats.some} con '
        'alcuni, ${stats.none} con nessuno (durata)',
  ].join('\n');
}

String _coverageTable() {
  final lines = <String>[];
  final counts = <String, int>{};
  for (final c in _combos) {
    counts.update(_label(_outcomes[c.key]!), (n) => n + 1, ifAbsent: () => 1);
  }
  lines.add('Copertura della matrice (${_combos.length} profili):');
  for (final d in [..._days, ..._advancedOnlyDays]) {
    for (final g in _goals) {
      final x = d > _days.last ? _advancedExperience : _experiences.first;
      final cells = [
        for (final dur in _durations)
          '$dur:${_label(_outcomes[_Combo(d, dur, g, 'full', x).key]!)}',
      ];
      lines.add('  $d giorni, ${g.padRight(11)} ${cells.join('  ')}');
    }
  }
  lines.add('Totali per esito:');
  for (final e
      in (counts.entries.toList()..sort((a, b) => a.key.compareTo(b.key)))) {
    lines.add('  ${e.key.padRight(10)} ${e.value}');
  }
  return lines.join('\n');
}

void main() {
  setUpAll(() {
    final built = buildBundle(Directory('../kb'));
    expect(built.errors, isEmpty);
    _kb = KnowledgeBase.fromJson(built.json);

    final vocab = loadYaml(
      File('../kb/vocab/equipment.yaml').readAsStringSync(),
    ) as YamlMap;
    final gymTypes = vocab['gymTypes'] as YamlMap;
    _equipmentByGym = {
      for (final e in gymTypes.entries)
        e.key as String: [for (final x in e.value as YamlList) x as String],
    };
    expect(_equipmentByGym.keys.toSet(), _gymTypes.toSet());

    // Soglia del principio P-VOL-MIN-10, come la espone il gruppo belowBand.
    final band = _kb.parameterGroups['belowBand']!;
    expect(band.principles, contains('P-VOL-MIN-10'));
    _bandMin = band.values['bandMin']! as num;
    _bandMinNovice = _kb.weeklyVolumeMinFor(
      'chest',
      'muscle_gain',
      'under_6_months',
    )!;
    _trialLimit =
        _kb.parameterGroups['trialLoad']!.engineConstraints['maxRepsPlusRir']!
            as num;

    for (final c in [..._combos, ..._emphasisCombos]) {
      _outcomes[c.key] = _generate(c);
    }
  });

  test('la matrice ha 468 profili', () {
    expect(_combos, hasLength(468));
    expect(_combos.map((c) => c.key).toSet(), hasLength(468));
  });

  group('profili', () {
    for (final c in _combos) {
      test(c.key, () {
        final outcome = _outcomes[c.key]!;
        expect(outcome, isNot(isA<String>()), reason: '$outcome');
        expect(outcome, isNot(isA<InvalidProfile>()));
        if (outcome is NotCovered) {
          expect(outcome.detail.trim(), isNotEmpty);
          expect(NotCoveredReason.values, contains(outcome.reason));
          return;
        }
        final plan = (outcome as Generated).plan;
        final violations = _planViolations(c, plan);
        expect(violations, isEmpty, reason: violations.join('\n'));

        // Determinismo: stesso profilo (costruito da capo), stesso JSON.
        final again = generatePlan(_profileJson(c), _kb);
        expect(again, isA<Generated>());
        expect(jsonEncode((again as Generated).plan), jsonEncode(plan));
      }, skip: _skipped[c.key]);
    }
  });

  test('la matrice dell\'enfasi ha 1260 profili', () {
    expect(_emphasisCombos, hasLength(1260));
    expect(_emphasisCombos.map((c) => c.key).toSet(), hasLength(1260));
    expect(
      _emphasisCombos
          .map((c) => c.key)
          .toSet()
          .intersection(_combos.map((c) => c.key).toSet()),
      isEmpty,
    );
  });

  group('profili con enfasi', () {
    for (final c in _emphasisCombos) {
      test(c.key, () {
        final outcome = _outcomes[c.key]!;
        expect(outcome, isNot(isA<String>()), reason: '$outcome');
        expect(outcome, isNot(isA<InvalidProfile>()));
        // L'enfasi non cambia la copertura.
        final base = _outcomes[c.base.key]!;
        expect(_label(outcome), _label(base));
        if (outcome is NotCovered) {
          expect(outcome.reason, (base as NotCovered).reason);
          return;
        }
        final plan = (outcome as Generated).plan;
        final violations = [
          ..._planViolations(c, plan),
          ..._emphasisViolations(c, plan, (base as Generated).plan),
        ];
        expect(violations, isEmpty, reason: violations.join('\n'));

        final again = generatePlan(_profileJson(c), _kb);
        expect(again, isA<Generated>());
        expect(jsonEncode((again as Generated).plan), jsonEncode(plan));
      });
    }
  });

  group('profilo 1.4: serie dei manubri', () {
    for (final entry in _dumbbellSeries.entries) {
      test('serie ${entry.key}: ogni profilo, carichi sulla serie', () {
        final bad = <String>[];
        for (final c in _combos) {
          final base = _outcomes[c.key]!;
          final outcome = generatePlan(_profileJson14(c, entry.value), _kb);
          if (_label(outcome) != _label(base)) {
            bad.add(
              '${c.key}: copertura ${_label(outcome)} invece di '
              '${_label(base)}',
            );
            continue;
          }
          if (outcome is! Generated) continue;
          final plan = outcome.plan;
          bad.addAll(
            _planViolations(
              c,
              plan,
              dumbbellsKg: entry.value,
            ).map((v) => '${c.key}: $v'),
          );
          // La serie cambia solo i carichi stimati dei manubri: tutto il
          // resto del piano è quello del profilo senza serie.
          Map<String, Object?> withoutDumbbellEstimates(
            Map<String, Object?> p,
          ) {
            final copy = jsonDecode(jsonEncode(p)) as Map<String, Object?>;
            for (final e in _exercisesOf(copy)) {
              if (e['equipment'] == 'dumbbell') {
                (e['initialLoad']! as Map<String, Object?>)['kg'] = null;
              }
            }
            return copy;
          }

          final without = withoutDumbbellEstimates((base as Generated).plan);
          if (jsonEncode(withoutDumbbellEstimates(plan)) !=
              jsonEncode(without)) {
            bad.add('${c.key}: il piano cambia oltre ai carichi dei manubri');
          }
        }
        expect(bad, isEmpty, reason: bad.take(10).join('\n'));
      });
    }
  });

  test('conteggi dell\'enfasi', () {
    // ignore: avoid_print
    print(_emphasisReport());
    final stats = _emphasisStats();
    expect(stats.byKey, _expectedEmphasis);
    expect(
      stats.all + stats.some + stats.none,
      _emphasisCombos.where((c) => _outcomes[c.key] is Generated).length,
    );
    // Dalla KB 0.69.0 le enfasi doppie entrano più spesso a metà. Dalla KB
    // 0.72.0 entrano con un esercizio in meno piani: i superset in un solo
    // posto liberano meno tempo. Dalla KB 0.73.0 in qualcuno di più: i
    // riempitivi aspettano (P-FILL-LAST).
    expect((stats.all, stats.some, stats.none), (255, 321, 684));
  });

  test('nessuno slot main dei template ha una tecnica dell\'ultima serie', () {
    final found = [
      for (final t in _kb.templates)
        for (final s in t.sessions)
          for (final b in s.blocks)
            for (final slot in b.slots)
              if (slot.role == roleMain && slot.lastSet != null)
                '${t.id}.${s.id}: ${slot.pattern}',
    ];
    expect(found, isEmpty);
  });

  test('la copertura coincide con la mappa attesa', () {
    // ignore: avoid_print
    print(_coverageTable());
    final diffs = <String>[];
    for (final c in _combos) {
      final expected = _expectedCoverage[(c.days, c.goal, c.duration)];
      final actual = _label(_outcomes[c.key]!);
      if (actual != expected) {
        diffs.add('${c.key}: atteso $expected, ottenuto $actual');
      }
    }
    expect(
      _expectedCoverage,
      hasLength(
        (_days.length + _advancedOnlyDays.length) *
            _goals.length *
            _durations.length,
      ),
    );
    expect(diffs, isEmpty, reason: diffs.join('\n'));
  });

  test('la mappa dei deficit noti cita conflitti della KB', () {
    final text = File('../kb/conflicts.yaml').readAsStringSync();
    for (final e in {..._knownDeficits, ..._knownBalanceExceptions}.entries) {
      expect(text, contains('id: ${e.value}'), reason: e.key);
    }
  });
}
