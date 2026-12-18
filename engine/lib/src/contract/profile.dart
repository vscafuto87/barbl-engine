/// Lettura del profilo del contratto (`kb/contract/profile.schema.json`).
library;

// ---------------------------------------------------------------------------
// Costanti di formato del contratto, copiate dallo schema del profilo.
// Non sono numeri di dominio: si aggiornano solo insieme allo schema.
// ---------------------------------------------------------------------------
const Set<String> _profileSchemaVersions = {
  '1.0',
  '1.1',
  '1.2',
  '1.3',
  '1.4',
  '1.5',
  '1.6',
  '1.7',
  '1.8',
  '1.9',
  '1.10',
};
const Set<String> _equipmentValues = {
  'barbell',
  'rack',
  'bench',
  'dumbbells',
  'machines',
  'cables',
  'smith_machine',
  'pull_up_bar',
  'dip_station',
};
const Set<String> _goalValues = {
  'muscle_gain',
  'strength',
  'both',
  'general_fitness',
  'fat_loss',
};
const Set<String> _gymTypeValues = {'full', 'home', 'dumbbells'};
const Set<int> _daysPerWeekValues = {2, 3, 4, 5, 6};
const Set<int> _sessionDurationValues = {45, 60, 75, 90};
const Set<String> _experienceValues = {
  'under_6_months',
  '6_months_2_years',
  'over_2_years',
};
const Set<String> _emphasisValues = {
  'glutes_hamstrings',
  'quadriceps',
  'chest',
  'back',
  'shoulders',
  'arms',
};
const int _emphasisMaxItems = 2;
const List<String> _protectedAreaValues = [
  'shoulder',
  'elbow',
  'wrist',
  'lower_back',
  'hip',
  'knee',
];
const int _excludedExercisesMaxItems = 60;

/// Zone di `protectedAreas` ammesse dallo schema del profilo, in ordine.
const List<String> protectedAreaValues = _protectedAreaValues;

/// Valori di `emphasis` ammessi dallo schema del profilo.
const Set<String> emphasisValues = _emphasisValues;

/// Quanti distretti al massimo ammette `emphasis` nello schema del profilo.
const int emphasisMaxItems = _emphasisMaxItems;
const List<String> _weekdayValues = [
  'mon',
  'tue',
  'wed',
  'thu',
  'fri',
  'sat',
  'sun',
];
const double _defaultBarKg = 20;
const List<double> _defaultPlatesKg = <double>[25, 20, 15, 10, 5, 2.5, 1.25];

const Set<String> _topKeys = {
  'schemaVersion',
  'goal',
  'gym',
  'daysPerWeek',
  'sessionDurationMin',
  'experience',
  'knownLoads',
};
const Set<String> _optionalTopKeys = {
  'emphasis',
  'variantSeed',
  'weekdays',
  'previousCycle',
  'protectedAreas',
  'excludedExercises',
};
const Set<String> _previousCycleKeys = {'keep', 'avoid'};
const int _variantSeedMax = 2147483647;
const Set<String> _gymKeys = {
  'type',
  'equipment',
  'barKg',
  'platesKg',
  'dumbbellsKg',
};
const Set<String> _knownLoadKeys = {'exerciseId', 'kg', 'reps'};

/// Esito del mesociclo precedente (`previousCycle`, profilo 1.7): esercizi
/// da tenere e da evitare nella scelta del ciclo nuovo.
class PreviousCycle {
  const PreviousCycle({required this.keep, required this.avoid});

  /// Id degli esercizi saliti, in ordine di profilo.
  final List<String> keep;

  /// Id degli esercizi fermi, in ordine di profilo.
  final List<String> avoid;
}

/// Profilo dell'utente, già validato.
class Profile {
  const Profile({
    required this.goal,
    required this.gymType,
    required this.equipment,
    required this.barKg,
    required this.platesKg,
    this.dumbbellsKg,
    required this.daysPerWeek,
    required this.sessionDurationMin,
    required this.experience,
    required this.knownLoads,
    this.knownReps = const {},
    this.emphasis = const [],
    this.variantSeed,
    this.weekdays = const [],
    this.previousCycle,
    this.protectedAreas = const [],
    this.excludedExercises = const {},
  });

  final String goal;
  final String gymType;
  final Set<String> equipment;
  final double barKg;
  final List<double> platesKg;

  /// Serie dei manubri (kg di un manubrio), crescente. Assente (`null`) =
  /// il profilo non la dichiara: i carichi dei manubri si arrotondano al
  /// `stepKg` dell'esercizio, come prima del profilo 1.4.
  final List<double>? dumbbellsKg;
  final int daysPerWeek;
  final int sessionDurationMin;
  final String experience;

  /// `exerciseId` -> kg; `null` = «Non lo so».
  final Map<String, double?> knownLoads;

  /// `exerciseId` -> ripetizioni con cui l'utente ha fatto quel carico; solo
  /// per gli esercizi con un carico. Assente = il carico vale com'è.
  final Map<String, int> knownReps;

  /// Distretti da privilegiare, nell'ordine del profilo (al massimo due);
  /// vuota = nessuna enfasi.
  final List<String> emphasis;

  /// Seme facoltativo: a parità di profilo sceglie un altro piano valido.
  /// Assente = scelta deterministica dal solo profilo.
  final int? variantSeed;

  /// Giorni scelti dall'utente, in ordine di settimana (tanti quanti
  /// `daysPerWeek`); vuota = il motore usa il calendario predefinito del
  /// template.
  final List<String> weekdays;

  /// Esito del mesociclo precedente; assente = scelta come al primo ciclo.
  final PreviousCycle? previousCycle;

  /// Zone da proteggere (`P-PROTECT-AREA`), nell'ordine dello schema; vuota =
  /// nessuna.
  final List<String> protectedAreas;

  /// Esercizi da non proporre mai (`P-EXCLUDED-EXERCISE`); vuoto = nessuno.
  final Set<String> excludedExercises;

  /// Vero se il profilo ha zone protette o esercizi esclusi.
  bool get hasLimitations =>
      protectedAreas.isNotEmpty || excludedExercises.isNotEmpty;

  /// Lo stesso profilo senza zone protette né esercizi esclusi (per sapere
  /// quale sarebbe stata la scelta senza le limitazioni).
  Profile withoutLimitations() => Profile(
    goal: goal,
    gymType: gymType,
    equipment: equipment,
    barKg: barKg,
    platesKg: platesKg,
    dumbbellsKg: dumbbellsKg,
    daysPerWeek: daysPerWeek,
    sessionDurationMin: sessionDurationMin,
    experience: experience,
    knownLoads: knownLoads,
    knownReps: knownReps,
    emphasis: emphasis,
    variantSeed: variantSeed,
    weekdays: weekdays,
    previousCycle: previousCycle,
  );

  /// Lo stesso profilo con `emphasis` sostituita (per provare una scelta).
  Profile withEmphasis(List<String> emphasis) => Profile(
    goal: goal,
    gymType: gymType,
    equipment: equipment,
    barKg: barKg,
    platesKg: platesKg,
    dumbbellsKg: dumbbellsKg,
    daysPerWeek: daysPerWeek,
    sessionDurationMin: sessionDurationMin,
    experience: experience,
    knownLoads: knownLoads,
    knownReps: knownReps,
    emphasis: emphasis,
    variantSeed: variantSeed,
    weekdays: weekdays,
    previousCycle: previousCycle,
    protectedAreas: protectedAreas,
    excludedExercises: excludedExercises,
  );
}

sealed class ProfileRead {
  const ProfileRead();
}

final class ProfileOk extends ProfileRead {
  const ProfileOk(this.profile);
  final Profile profile;
}

final class ProfileErrors extends ProfileRead {
  const ProfileErrors(this.errors);

  /// Ogni voce: percorso e motivo.
  final List<String> errors;
}

String _join(String path, String key) => path.isEmpty ? key : '$path.$key';

String _describe(Object? value) => value == null ? 'null' : '$value';

void _checkKeys(
  Map<Object?, Object?> map,
  Set<String> allowed,
  String path,
  List<String> errors,
) {
  for (final key in map.keys) {
    if (key is! String || !allowed.contains(key)) {
      errors.add('${_join(path, '$key')}: campo sconosciuto');
    }
  }
}

bool _isFiniteNum(Object? v) => v is num && v.isFinite;

/// Un intero (anche scritto come 4.0), altrimenti null.
int? _asInt(Object? v) {
  if (v is int) return v;
  if (v is double && v.isFinite && v == v.truncateToDouble()) {
    return v.toInt();
  }
  return null;
}

/// Legge il profilo raccogliendo tutti gli errori. Non lancia mai.
ProfileRead readProfile(Map<String, Object?> json) {
  final errors = <String>[];
  _checkKeys(json, {..._topKeys, ..._optionalTopKeys}, '', errors);

  for (final key in _topKeys) {
    if (!json.containsKey(key)) {
      errors.add('$key: campo obbligatorio mancante');
    }
  }

  if (json.containsKey('schemaVersion') &&
      !_profileSchemaVersions.contains(json['schemaVersion'])) {
    errors.add(
      'schemaVersion: deve essere "1.0", "1.1", "1.2", "1.3", "1.4", "1.5", '
      '"1.6", "1.7", "1.8", "1.9" o "1.10", '
      'trovato ${_describe(json['schemaVersion'])}',
    );
  }

  String? goal;
  if (json.containsKey('goal')) {
    final v = json['goal'];
    if (v is String && _goalValues.contains(v)) {
      goal = v;
    } else {
      errors.add('goal: valore non ammesso (${_describe(v)})');
    }
  }

  String? gymType;
  final equipment = <String>{};
  double barKg = _defaultBarKg;
  List<double> platesKg = _defaultPlatesKg;
  List<double>? dumbbellsKg;
  if (json.containsKey('gym')) {
    final gym = json['gym'];
    if (gym is! Map) {
      errors.add('gym: deve essere un oggetto');
    } else {
      _checkKeys(gym, _gymKeys, 'gym', errors);
      if (!gym.containsKey('type')) {
        errors.add('gym.type: campo obbligatorio mancante');
      } else {
        final v = gym['type'];
        if (v is String && _gymTypeValues.contains(v)) {
          gymType = v;
        } else {
          errors.add('gym.type: valore non ammesso (${_describe(v)})');
        }
      }
      if (!gym.containsKey('equipment')) {
        errors.add('gym.equipment: campo obbligatorio mancante');
      } else {
        final v = gym['equipment'];
        if (v is! List) {
          errors.add('gym.equipment: deve essere una lista');
        } else {
          for (var i = 0; i < v.length; i++) {
            final item = v[i];
            if (item is String && _equipmentValues.contains(item)) {
              equipment.add(item);
            } else if (item is String) {
              errors.add(
                'gym.equipment[$i]: valore non ammesso (${_describe(item)})',
              );
            } else {
              errors.add('gym.equipment[$i]: deve essere una stringa');
            }
          }
        }
      }
      if (gym.containsKey('barKg')) {
        final v = gym['barKg'];
        if (_isFiniteNum(v) && (v as num) > 0) {
          barKg = v.toDouble();
        } else {
          errors.add('gym.barKg: deve essere un numero positivo');
        }
      }
      if (gym.containsKey('platesKg')) {
        final v = gym['platesKg'];
        if (v is! List) {
          errors.add('gym.platesKg: deve essere una lista di numeri');
        } else {
          final plates = <double>[];
          for (var i = 0; i < v.length; i++) {
            final item = v[i];
            if (_isFiniteNum(item) && (item as num) > 0) {
              plates.add(item.toDouble());
            } else {
              errors.add('gym.platesKg[$i]: deve essere un numero positivo');
            }
          }
          platesKg = plates;
        }
      }
      if (gym.containsKey('dumbbellsKg')) {
        final v = gym['dumbbellsKg'];
        if (v is! List) {
          errors.add('gym.dumbbellsKg: deve essere una lista di numeri');
        } else if (v.isEmpty) {
          errors.add('gym.dumbbellsKg: deve avere almeno un elemento');
        } else {
          final series = <double>[];
          for (var i = 0; i < v.length; i++) {
            final item = v[i];
            if (_isFiniteNum(item) && (item as num) > 0) {
              series.add(item.toDouble());
            } else {
              errors.add('gym.dumbbellsKg[$i]: deve essere un numero positivo');
            }
          }
          dumbbellsKg = (series.toSet().toList()..sort());
        }
      }
    }
  }

  int? daysPerWeek;
  if (json.containsKey('daysPerWeek')) {
    final v = _asInt(json['daysPerWeek']);
    if (v != null && _daysPerWeekValues.contains(v)) {
      daysPerWeek = v;
    } else {
      errors.add(
        'daysPerWeek: valore non ammesso (${_describe(json['daysPerWeek'])})',
      );
    }
  }

  int? sessionDurationMin;
  if (json.containsKey('sessionDurationMin')) {
    final v = _asInt(json['sessionDurationMin']);
    if (v != null && _sessionDurationValues.contains(v)) {
      sessionDurationMin = v;
    } else {
      errors.add(
        'sessionDurationMin: valore non ammesso '
        '(${_describe(json['sessionDurationMin'])})',
      );
    }
  }

  String? experience;
  if (json.containsKey('experience')) {
    final v = json['experience'];
    if (v is String && _experienceValues.contains(v)) {
      experience = v;
    } else {
      errors.add('experience: valore non ammesso (${_describe(v)})');
    }
  }

  final knownLoads = <String, double?>{};
  final knownReps = <String, int>{};
  if (json.containsKey('knownLoads')) {
    final v = json['knownLoads'];
    if (v is! List) {
      errors.add('knownLoads: deve essere una lista');
    } else {
      for (var i = 0; i < v.length; i++) {
        final path = 'knownLoads[$i]';
        final item = v[i];
        if (item is! Map) {
          errors.add('$path: deve essere un oggetto');
          continue;
        }
        _checkKeys(item, _knownLoadKeys, path, errors);
        String? id;
        if (!item.containsKey('exerciseId')) {
          errors.add('$path.exerciseId: campo obbligatorio mancante');
        } else if (item['exerciseId'] is! String) {
          errors.add('$path.exerciseId: deve essere una stringa');
        } else {
          id = item['exerciseId'] as String;
        }
        double? kg;
        var kgOk = true;
        if (item.containsKey('kg') && item['kg'] != null) {
          final k = item['kg'];
          if (_isFiniteNum(k) && (k as num) > 0) {
            kg = k.toDouble();
          } else {
            kgOk = false;
            errors.add('$path.kg: deve essere un numero positivo o null');
          }
        }
        int? reps;
        if (item.containsKey('reps') && item['reps'] != null) {
          reps = _asInt(item['reps']);
          if (reps == null) {
            errors.add('$path.reps: deve essere un intero o null');
          } else if (reps <= 0) {
            errors.add('$path.reps: deve essere positivo');
            reps = null;
          }
        }
        if (id != null) {
          if (knownLoads.containsKey(id)) {
            errors.add('$path.exerciseId: duplicato ($id)');
          } else if (kgOk) {
            knownLoads[id] = kg;
            if (kg != null && reps != null) knownReps[id] = reps;
          }
        }
      }
    }
  }

  final emphasis = <String>[];
  if (json.containsKey('emphasis')) {
    final v = json['emphasis'];
    if (v is! List) {
      errors.add('emphasis: deve essere una lista');
    } else {
      for (var i = 0; i < v.length; i++) {
        final item = v[i];
        if (item is String && _emphasisValues.contains(item)) {
          if (emphasis.contains(item)) {
            errors.add('emphasis[$i]: duplicato ($item)');
          } else {
            emphasis.add(item);
          }
        } else {
          errors.add('emphasis[$i]: valore non ammesso (${_describe(item)})');
        }
      }
      if (v.length > _emphasisMaxItems) {
        errors.add(
          'emphasis: al massimo $_emphasisMaxItems valori, '
          'trovati ${v.length}',
        );
      }
    }
  }

  int? variantSeed;
  if (json.containsKey('variantSeed')) {
    final v = json['variantSeed'];
    if (v is int && v >= 0 && v <= _variantSeedMax) {
      variantSeed = v;
    } else {
      errors.add(
        'variantSeed: deve essere un intero tra 0 e '
        '$_variantSeedMax, trovato ${_describe(v)}',
      );
    }
  }

  final weekdays = <String>[];
  if (json.containsKey('weekdays')) {
    final v = json['weekdays'];
    if (v is! List) {
      errors.add('weekdays: deve essere una lista');
    } else {
      final chosen = <String>{};
      for (var i = 0; i < v.length; i++) {
        final item = v[i];
        if (item is String && _weekdayValues.contains(item)) {
          if (!chosen.add(item)) {
            errors.add('weekdays[$i]: duplicato ($item)');
          }
        } else {
          errors.add('weekdays[$i]: valore non ammesso (${_describe(item)})');
        }
      }
      if (daysPerWeek != null && v.length != daysPerWeek) {
        errors.add(
          'weekdays: deve avere $daysPerWeek valori (daysPerWeek), '
          'trovati ${v.length}',
        );
      }
      weekdays.addAll([
        for (final d in _weekdayValues)
          if (chosen.contains(d)) d,
      ]);
    }
  }

  PreviousCycle? previousCycle;
  if (json.containsKey('previousCycle')) {
    final v = json['previousCycle'];
    if (v is! Map) {
      errors.add('previousCycle: deve essere un oggetto');
    } else {
      _checkKeys(v, _previousCycleKeys, 'previousCycle', errors);
      List<String> ids(String key) {
        final path = 'previousCycle.$key';
        final out = <String>[];
        if (!v.containsKey(key)) {
          errors.add('$path: campo obbligatorio mancante');
          return out;
        }
        final list = v[key];
        if (list is! List) {
          errors.add('$path: deve essere una lista');
          return out;
        }
        for (var i = 0; i < list.length; i++) {
          final item = list[i];
          if (item is! String) {
            errors.add('$path[$i]: deve essere una stringa');
          } else if (out.contains(item)) {
            errors.add('$path[$i]: duplicato ($item)');
          } else {
            out.add(item);
          }
        }
        return out;
      }

      final keep = ids('keep');
      final avoid = ids('avoid');
      previousCycle = PreviousCycle(
        keep: List.unmodifiable(keep),
        avoid: List.unmodifiable(avoid),
      );
    }
  }

  final protectedChosen = <String>{};
  if (json.containsKey('protectedAreas')) {
    final v = json['protectedAreas'];
    if (v is! List) {
      errors.add('protectedAreas: deve essere una lista');
    } else {
      for (var i = 0; i < v.length; i++) {
        final item = v[i];
        if (item is String && _protectedAreaValues.contains(item)) {
          if (!protectedChosen.add(item)) {
            errors.add('protectedAreas[$i]: duplicato ($item)');
          }
        } else {
          errors.add(
            'protectedAreas[$i]: valore non ammesso (${_describe(item)})',
          );
        }
      }
    }
  }
  final protectedAreas = [
    for (final a in _protectedAreaValues)
      if (protectedChosen.contains(a)) a,
  ];

  final excludedExercises = <String>{};
  if (json.containsKey('excludedExercises')) {
    final v = json['excludedExercises'];
    if (v is! List) {
      errors.add('excludedExercises: deve essere una lista');
    } else {
      for (var i = 0; i < v.length; i++) {
        final item = v[i];
        if (item is! String || item.isEmpty) {
          errors.add(
            'excludedExercises[$i]: deve essere una stringa non vuota',
          );
        } else if (!excludedExercises.add(item)) {
          errors.add('excludedExercises[$i]: duplicato ($item)');
        }
      }
      if (v.length > _excludedExercisesMaxItems) {
        errors.add(
          'excludedExercises: al massimo $_excludedExercisesMaxItems valori, '
          'trovati ${v.length}',
        );
      }
    }
  }

  if (errors.isNotEmpty) return ProfileErrors(List.unmodifiable(errors));

  return ProfileOk(
    Profile(
      goal: goal!,
      gymType: gymType!,
      equipment: Set.unmodifiable(equipment),
      barKg: barKg,
      platesKg: List.unmodifiable(platesKg),
      dumbbellsKg: dumbbellsKg == null ? null : List.unmodifiable(dumbbellsKg),
      daysPerWeek: daysPerWeek!,
      sessionDurationMin: sessionDurationMin!,
      experience: experience!,
      knownLoads: Map.unmodifiable(knownLoads),
      knownReps: Map.unmodifiable(knownReps),
      emphasis: List.unmodifiable(emphasis),
      variantSeed: variantSeed,
      weekdays: List.unmodifiable(weekdays),
      previousCycle: previousCycle,
      protectedAreas: List.unmodifiable(protectedAreas),
      excludedExercises: Set.unmodifiable(excludedExercises),
    ),
  );
}
