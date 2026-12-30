import 'kb_format_exception.dart';
import 'models.dart';
import 'reader.dart';

/// Knowledge base letta dal pacchetto JSON (stessa forma che scrive `bundle`).
// Valore di `equipment` delle macchine (formato del contratto).
const String _machine = 'machine';
// Valore di `requires` della panca (formato del profilo).
const String _bench = 'bench';

class KnowledgeBase {
  KnowledgeBase._({
    required this.rulesVersion,
    required this.kbCommit,
    required this.primaryWeight,
    required this.secondaryWeight,
    required this.exercises,
    required this.templates,
    required this.prescriptions,
    required this.parameterGroups,
    required this.rationales,
    required this.principles,
    required this.sources,
    required this.patternRegions,
    required this.emphases,
    required this.gymTypes,
    this.supersetPortableRequires = const {},
    this.supersetSharedStation = const {},
    this.supersetLeavesStation = const {},
    this.supersetSharedMachines = const [],
    this.supersetCrowdedRequires = const {},
    this._cableStationOf = const {},
    this._benchPositionOf = const {},
  });

  /// Formato del pacchetto che questa versione del motore sa leggere.
  static const int supportedBundleFormat = 1;

  factory KnowledgeBase.fromJson(Map<String, Object?> json) {
    const root = r'$';
    final format = intAt(json, 'bundleFormat', root);
    if (format != supportedBundleFormat) {
      throw KbFormatException(
        '$root.bundleFormat: formato $format non supportato '
        '(atteso $supportedBundleFormat)',
      );
    }
    final weights = mapAt(json, 'setWeights', root);

    Map<String, T> collection<T>(
      String key,
      T Function(Map<String, Object?>, String) read,
    ) {
      final m = mapAt(json, key, root);
      return {
        for (final e in m.entries)
          e.key: read(asMap(e.value, '$key.${e.key}'), '$key.${e.key}'),
      };
    }

    List<T> sortedList<T>(
      String key,
      T Function(Map<String, Object?>, String) read,
    ) {
      final m = mapAt(json, key, root);
      final ids = m.keys.toList()..sort();
      return [for (final id in ids) read(asMap(m[id], '$key.$id'), '$key.$id')];
    }

    final rationaleMap = collection('rationales', KbRationale.fromJson);
    final ruleIds = rationaleMap.keys.toList()..sort();

    final patternList = listAt(json, 'patterns', root);
    final patternRegions = <String, String>{};
    for (var i = 0; i < patternList.length; i++) {
      final path = 'patterns[$i]';
      final p = asMap(patternList[i], path);
      patternRegions[stringAt(p, 'id', path)] = stringAt(p, 'region', path);
    }

    // `emphasis` è facoltativo: un pacchetto senza la chiave non ha enfasi.
    final emphasisRaw = json['emphasis'] == null
        ? const <String, Object?>{}
        : mapAt(json, 'emphasis', root);
    final emphasisIds = emphasisRaw.keys.toList()..sort();
    final emphases = <String, KbEmphasis>{
      for (final id in emphasisIds)
        id: KbEmphasis.fromJson(
          asMap(emphasisRaw[id], 'emphasis.$id'),
          'emphasis.$id',
        ),
    };

    // `equipment.gymTypes` è facoltativo: senza, nessuna palestra è nota.
    final equipment = json['equipment'] == null
        ? const <String, Object?>{}
        : mapAt(json, 'equipment', root);
    final gymRaw = equipment['gymTypes'] == null
        ? const <String, Object?>{}
        : mapAt(equipment, 'gymTypes', 'equipment');
    final gymTypes = <String, List<String>>{
      for (final id in gymRaw.keys.toList()..sort())
        id: stringsAt(gymRaw, id, 'equipment.gymTypes'),
    };

    // `equipment.supersetProximity` è facoltativo: senza, i superset non
    // guardano la vicinanza degli attrezzi (P-SUPERSET-NEARBY).
    final proximity = equipment['supersetProximity'] == null
        ? const <String, Object?>{}
        : mapAt(equipment, 'supersetProximity', 'equipment');
    Set<String> proximityGroup(String key) => proximity[key] == null
        ? const <String>{}
        : stringsAt(proximity, key, 'equipment.supersetProximity').toSet();
    // Gruppo di ogni esercizio elencato sotto `key`.
    Map<String, String> proximityOf(String key) => {
      if (proximity[key] case final Map<Object?, Object?> groups)
        for (final g in groups.entries)
          if (g.value case final List<Object?> ids)
            for (final id in ids) '$id': '${g.key}',
    };

    final kb = KnowledgeBase._(
      rulesVersion: stringAt(json, 'rulesVersion', root),
      kbCommit: stringOrNull(json, 'kbCommit', root),
      primaryWeight: doubleAt(weights, 'primary', 'setWeights'),
      secondaryWeight: doubleAt(weights, 'secondary', 'setWeights'),
      exercises: collection('exercises', KbExercise.fromJson),
      templates: sortedList('templates', KbTemplate.fromJson),
      prescriptions: sortedList('prescriptions', KbPrescription.fromJson),
      parameterGroups: collection('parameters', KbParameterGroup.fromJson),
      rationales: [for (final id in ruleIds) rationaleMap[id]!],
      principles: collection('principles', KbPrinciple.fromJson),
      sources: collection('sources', KbSource.fromJson),
      patternRegions: patternRegions,
      emphases: emphases,
      gymTypes: gymTypes,
      supersetPortableRequires: proximityGroup('portableRequires'),
      supersetSharedStation: proximityGroup('sharedStation'),
      supersetLeavesStation: proximityGroup('leavesStation'),
      supersetSharedMachines: [
        if (proximity['sharedMachines'] case final List<Object?> groups)
          for (final g in groups)
            if (g is List) {for (final p in g) '$p'},
      ],
      supersetCrowdedRequires: proximityGroup('crowdedRequires'),
      cableStationOf: proximityOf('cableStations'),
      benchPositionOf: proximityOf('benchPositions'),
    );
    _checkInvariants(kb);
    return kb;
  }

  /// Invarianti su cui si regge la generazione: il confine di fiducia è qui,
  /// non nel costruttore del pacchetto.
  static void _checkInvariants(KnowledgeBase kb) {
    for (final t in kb.templates) {
      final sessionIds = {for (final s in t.sessions) s.id};
      for (final e in t.defaultSchedule.entries) {
        if (!sessionIds.contains(e.value)) {
          throw KbFormatException(
            'templates.${t.id}.defaultSchedule.${e.key}: la seduta '
            '${e.value} non esiste nel template',
          );
        }
      }
      for (final s in t.sessions) {
        if (!supportedFocuses.contains(s.focus)) {
          throw KbFormatException(
            'templates.${t.id}.${s.id}: focus ${s.focus} non gestito '
            '(ammessi ${(supportedFocuses.toList()..sort()).join(', ')})',
          );
        }
        for (final b in s.blocks) {
          if (s.focus == 'full_body') {
            // La colonna di recupero di una seduta full body viene dalla
            // regione del pattern di ogni esercizio che può essere scelto.
            for (final slot in [
              for (final base in b.slots) ...[base, ...base.byGoal.values],
            ]) {
              for (final id in slot.candidates) {
                final ex = kb.exercises[id];
                if (ex == null) continue;
                final region = kb.patternRegions[ex.pattern];
                if (region != regionUpper && region != regionLower) {
                  throw KbFormatException(
                    'templates.${t.id}.${s.id}: il pattern ${ex.pattern} di '
                    '$id non ha una regione ($regionUpper o $regionLower) '
                    'in patterns',
                  );
                }
              }
            }
          }
          if (b.type == 'superset' && b.label == null) {
            throw KbFormatException(
              'templates.${t.id}.${s.id}: un blocco superset senza label',
            );
          }
        }
      }
    }
    _checkEmphases(kb);
    _checkExtensions(kb);
    _checkLastSets(kb);
    final meso = kb.parameterGroups['mesocycle'];
    if (meso == null) {
      throw KbFormatException('parameters.mesocycle: gruppo mancante');
    }
    final weeks = meso.values['weeks'];
    if (weeks is! List) {
      throw KbFormatException(
        'parameters.mesocycle.values.weeks: deve essere una lista',
      );
    }
    for (var i = 0; i < weeks.length; i++) {
      final w = weeks[i];
      final path = 'parameters.mesocycle.values.weeks[$i]';
      if (w is! Map) {
        throw KbFormatException('$path: deve essere una mappa');
      }
      if (w['number'] is! int) {
        throw KbFormatException('$path.number: deve essere un intero');
      }
      if (w['type'] != 'load' && w['type'] != 'deload') {
        throw KbFormatException('$path.type: deve essere load o deload');
      }
      final rir = w['rirTarget'];
      if (rir != null && rir is! int) {
        throw KbFormatException('$path.rirTarget: deve essere intero o nullo');
      }
    }
    if (kb.parameterGroups.containsKey('trialLoad') &&
        !kb.rationales.any((r) => r.ruleId == 'TRIAL-LOAD')) {
      throw KbFormatException(
        'rationales.TRIAL-LOAD: manca ma esiste il gruppo trialLoad',
      );
    }
  }

  /// Enfasi: le sedute esistono, al massimo un posto per seduta, e nelle
  /// sedute full body ogni candidato ha una regione; serve la motivazione.
  static void _checkEmphases(KnowledgeBase kb) {
    if (kb.emphases.isEmpty) return;
    if (!kb.rationales.any((r) => r.ruleId == emphasisRuleId)) {
      throw KbFormatException(
        'rationales.$emphasisRuleId: manca ma esistono enfasi',
      );
    }
    final templates = {for (final t in kb.templates) t.id: t};
    for (final em in kb.emphases.values) {
      for (final e in em.placements.entries) {
        final t = templates[e.key];
        if (t == null) {
          throw KbFormatException(
            'emphasis.${em.id}.placements.${e.key}: template inesistente',
          );
        }
        final sessions = {for (final s in t.sessions) s.id: s};
        final seen = <String>{};
        for (final p in e.value) {
          final path = 'emphasis.${em.id}.placements.${e.key}.${p.session}';
          final session = sessions[p.session];
          if (session == null) {
            throw KbFormatException('$path: seduta inesistente');
          }
          if (!seen.add(p.session)) {
            throw KbFormatException('$path: più di un posto nella seduta');
          }
          if (session.focus != 'full_body') continue;
          for (final id in p.slot.candidates) {
            final ex = kb.exercises[id];
            if (ex == null) continue;
            final region = kb.patternRegions[ex.pattern];
            if (region != regionUpper && region != regionLower) {
              throw KbFormatException(
                '$path: il pattern ${ex.pattern} di $id non ha una regione '
                '($regionUpper o $regionLower) in patterns',
              );
            }
          }
        }
      }
    }
  }

  /// Estensioni: le sedute esistono, i pattern dei candidati di una seduta full
  /// body hanno una regione; servono la motivazione e il tetto di volume.
  static void _checkExtensions(KnowledgeBase kb) {
    if (kb.templates.every((t) => t.extensions.isEmpty)) return;
    if (!kb.rationales.any((r) => r.ruleId == extensionRuleId)) {
      throw KbFormatException(
        'rationales.$extensionRuleId: manca ma esistono estensioni',
      );
    }
    final band = kb.parameterGroups[bandGroup];
    if (band == null || band.values[bandMaxKey] is! num) {
      throw KbFormatException(
        'parameters.$bandGroup.values.$bandMaxKey: manca ma esistono '
        'estensioni',
      );
    }
    for (final t in kb.templates) {
      final sessions = {for (final s in t.sessions) s.id: s};
      for (var i = 0; i < t.extensions.length; i++) {
        final e = t.extensions[i];
        final path = 'templates.${t.id}.extensions[$i]';
        final session = sessions[e.session];
        if (session == null) {
          throw KbFormatException('$path: seduta ${e.session} inesistente');
        }
        if (session.focus != 'full_body') continue;
        for (final id in e.slot.candidates) {
          final ex = kb.exercises[id];
          if (ex == null) continue;
          final region = kb.patternRegions[ex.pattern];
          if (region != regionUpper && region != regionLower) {
            throw KbFormatException(
              '$path: il pattern ${ex.pattern} di $id non ha una regione '
              '($regionUpper o $regionLower) in patterns',
            );
          }
        }
      }
    }
  }

  /// Tecniche dell'ultima serie negli slot dei template: mai su `main`;
  /// `drop_set` e `myo_reps` solo su `accessory` in un blocco `single` e al più
  /// `maxTechniquesPerSession` per seduta (vincolo del gruppo
  /// `intensityTechniques`); mai se per una palestra il primo candidato
  /// disponibile è un multiarticolare pesante.
  static void _checkLastSets(KnowledgeBase kb) {
    for (final t in kb.templates) {
      for (final s in t.sessions) {
        final sessionPath = 'templates.${t.id}.${s.id}';
        var extended = 0;
        for (var bi = 0; bi < s.blocks.length; bi++) {
          final b = s.blocks[bi];
          for (var si = 0; si < b.slots.length; si++) {
            final slot = b.slots[si];
            final lastSet = slot.lastSet;
            if (lastSet == null) continue;
            final path = '$sessionPath.blocks[$bi].slots[$si].lastSet';
            if (slot.role == roleMain) {
              throw KbFormatException('$path: vietato su role $roleMain');
            }
            if (extendedLastSets.contains(lastSet)) {
              if (slot.role != roleAccessory) {
                throw KbFormatException(
                  '$path: $lastSet solo su role $roleAccessory',
                );
              }
              if (b.type != blockSingle) {
                throw KbFormatException(
                  '$path: $lastSet solo in un blocco $blockSingle',
                );
              }
              extended++;
            }
            _checkNotHeavy(kb, slot, path);
          }
        }
        if (extended == 0) continue;
        final max = kb.maxTechniquesPerSession;
        if (max == null) {
          throw KbFormatException(
            'parameters.$intensityTechniquesGroup.engineConstraints.'
            '$maxTechniquesPerSessionKey: manca ma $sessionPath ha slot con '
            '${extendedLastSets.join(' o ')}',
          );
        }
        if (extended > max) {
          throw KbFormatException(
            '$sessionPath: $extended slot con ${extendedLastSets.join(' o ')}, '
            'al più $max',
          );
        }
      }
    }
  }

  /// Per ogni palestra, il primo candidato disponibile di [slot] non è un
  /// multiarticolare pesante. Senza palestre note vale il primo candidato.
  static void _checkNotHeavy(KnowledgeBase kb, KbSlot slot, String path) {
    final gyms = kb.gymTypes.isEmpty
        ? const {'': null}
        : {for (final e in kb.gymTypes.entries) e.key: e.value};
    for (final gym in gyms.entries) {
      KbExercise? first;
      for (final id in slot.candidates) {
        final ex = kb.exercises[id];
        if (ex == null) continue;
        final equipment = gym.value;
        if (equipment == null || ex.requires.every(equipment.contains)) {
          first = ex;
          break;
        }
      }
      if (first != null && first.heavyCompound) {
        final where = gym.key.isEmpty ? '' : ' per la palestra ${gym.key}';
        throw KbFormatException(
          '$path: il primo candidato$where (${first.id}) è heavyCompound',
        );
      }
    }
  }

  /// Prima settimana del mesociclo con le serie in più
  /// (`parameters/volumeRamp`, `fromWeek`); nulla se la KB non ha il gruppo.
  int? get volumeRampFromWeek {
    final v = parameterGroups[volumeRampGroup]?.values[volumeRampFromWeekKey];
    return v is int ? v : null;
  }

  /// Tetto di drop set e myo-reps per seduta
  /// (`parameters/intensityTechniques`, `engineConstraints`); nullo se manca.
  int? get maxTechniquesPerSession {
    final v = parameterGroups[intensityTechniquesGroup]
        ?.engineConstraints[maxTechniquesPerSessionKey];
    return v is int ? v : null;
  }

  /// Tetto di serie settimanali per muscolo oltre cui le estensioni non
  /// aggiungono lavoro (`parameters/belowBand`, `bandMax`); nullo se manca.
  double? get weeklyVolumeCap {
    final v = parameterGroups[bandGroup]?.values[bandMaxKey];
    return v is num ? v.toDouble() : null;
  }

  /// Soglia minima della fascia di volume (`parameters/belowBand`,
  /// `bandMin`); nulla se manca.
  double? get weeklyVolumeMin {
    final v = parameterGroups[bandGroup]?.values[bandMinKey];
    return v is num ? v.toDouble() : null;
  }

  /// Minimo della fascia per il muscolo [muscle]: `engineConstraints.
  /// bandMinByMuscle` di `parameters/belowBand` se ne dà uno, altrimenti
  /// [weeklyVolumeMin] (`P-SIDE-DELTS-FLOOR`). Solo il motore lo usa: il piano
  /// ha un solo `bandMin`.
  double? weeklyVolumeMinFor(String muscle, [String? goal]) {
    final forGoal = goalBandMin(goal);
    if (forGoal != null) return forGoal;
    final byMuscle =
        parameterGroups[bandGroup]?.engineConstraints['bandMinByMuscle'];
    if (byMuscle is Map) {
      final v = byMuscle[muscle];
      if (v is num) return v.toDouble();
    }
    return weeklyVolumeMin;
  }

  /// Muscoli fuori dalla fascia di volume (`parameters/belowBand`,
  /// `excludedMuscles`).
  Set<String> get volumeExcludedMuscles {
    final v = parameterGroups[bandGroup]?.values[excludedMusclesKey];
    return v is List ? {for (final m in v) '$m'} : const {};
  }

  /// Muscoli di [volumeExcludedMuscles] fuori dal minimo della fascia ma non
  /// dal tetto (`parameters/belowBand`, `engineConstraints.capOnlyMuscles`,
  /// `P-VOL-FRONT-DELTS`): per il motore contano con il loro volume vero.
  Set<String> get capOnlyMuscles {
    final v = parameterGroups[bandGroup]?.engineConstraints['capOnlyMuscles'];
    return v is List ? {for (final m in v) '$m'} : const {};
  }

  /// Muscoli fuori dalla fascia che cedono per primi al taglio per la durata,
  /// all'enfasi e alle estensioni dei muscoli grandi: [volumeExcludedMuscles]
  /// senza [capOnlyMuscles].
  Set<String> get cedeFirstMuscles =>
      volumeExcludedMuscles.difference(capOnlyMuscles);

  /// Muscoli grandi protetti dal taglio per la durata (`parameters/belowBand`,
  /// `engineConstraints.trimProtectedMuscles`, `P-TIME-TRIM`); vuoto se manca.
  Set<String> get trimProtectedMuscles {
    final v =
        parameterGroups[bandGroup]?.engineConstraints['trimProtectedMuscles'];
    return v is List ? {for (final m in v) '$m'} : const {};
  }

  /// Serie frazionarie a settimana sotto le quali un muscolo della fascia è
  /// trascurato (`parameters/belowBand`, `engineConstraints.weeklyFloor`,
  /// `P-VOL-FLOOR`); nullo = il passo non c'è.
  double? get weeklyVolumeFloor {
    final v = parameterGroups[bandGroup]?.engineConstraints['weeklyFloor'];
    return v is num ? v.toDouble() : null;
  }

  /// Con la forza un muscolo grande non scende sotto queste serie quando i
  /// complementari escono per la quota pesante, finché può uscire altro
  /// (`parameters/belowBand`, `engineConstraints.strengthLargeFloor`,
  /// `P-STRENGTH-SETTLE`); nullo se manca.
  double? get strengthLargeFloor {
    final v =
        parameterGroups[bandGroup]?.engineConstraints['strengthLargeFloor'];
    return v is num ? v.toDouble() : null;
  }

  /// Le tirate dietro alle spinte (`parameters/belowBand`,
  /// `engineConstraints.pushPull`, `P-PUSH-PULL`); nullo se manca.
  KbPushPull? get pushPull {
    final v = parameterGroups[bandGroup]?.engineConstraints['pushPull'];
    if (v is! Map) return null;
    const path = 'parameters.belowBand.engineConstraints.pushPull';
    final map = asMap(v, path);
    return KbPushPull(
      maxRatio: (map['maxRatio']! as num).toDouble(),
      push: stringsAt(map, 'push', path).toSet(),
      pull: stringsAt(map, 'pull', path).toSet(),
      pushMuscle: stringAt(map, 'pushMuscle', path),
      pullMuscle: stringAt(map, 'pullMuscle', path),
    );
  }

  /// Il pullover al posto di un rematore di troppo, senza tirate dall'alto
  /// (`engineConstraints.latWork`, `P-LAT-WITHOUT-PULLDOWN`); nullo se manca.
  KbLatWork? get latWork {
    final v = parameterGroups[bandGroup]?.engineConstraints['latWork'];
    if (v is! Map) return null;
    const path = 'parameters.belowBand.engineConstraints.latWork';
    final map = asMap(v, path);
    return KbLatWork(
      from: stringAt(map, 'from', path),
      without: stringsAt(map, 'without', path).toSet(),
      minSessions: intAt(map, 'minSessions', path),
      pattern: stringAt(map, 'pattern', path),
      role: stringAt(map, 'role', path),
      maxSets: intAt(map, 'maxSets', path),
      maxShortfall: (map['maxShortfall']! as num).toDouble(),
      candidates: stringsAt(map, 'candidates', path),
    );
  }

  /// La tirata dall'alto al posto di un rematore di troppo
  /// (`engineConstraints.verticalPull`, `P-VERTICAL-PULL-TWICE`); nullo se
  /// manca.
  KbVerticalPull? get verticalPull {
    final v = parameterGroups[bandGroup]?.engineConstraints['verticalPull'];
    if (v is! Map) return null;
    const path = 'parameters.belowBand.engineConstraints.verticalPull';
    final map = asMap(v, path);
    return KbVerticalPull(
      from: stringAt(map, 'from', path),
      pattern: stringAt(map, 'pattern', path),
      counts: stringsAt(map, 'counts', path).toSet(),
      minWeekSessions: intAt(map, 'minWeekSessions', path),
      minSets: intAt(map, 'minSets', path),
      minSessions: intAt(map, 'minSessions', path),
      orIsolationOf: map['orIsolationOf'] == null
          ? const {}
          : stringsAt(map, 'orIsolationOf', path).toSet(),
      candidates: stringsAt(map, 'candidates', path),
    );
  }

  /// Muscoli opposti da tenere in equilibrio (`parameters/belowBand`,
  /// `engineConstraints.balancedMuscles`, `P-VOL-FLOOR`): per ogni muscolo, il
  /// suo opposto; vuoto se manca.
  Map<String, String> get oppositeMuscles {
    final v = parameterGroups[bandGroup]?.engineConstraints['balancedMuscles'];
    return {
      if (v is List)
        for (final pair in v)
          if (pair is List && pair.length == 2) ...{
            '${pair.first}': '${pair.last}',
            '${pair.last}': '${pair.first}',
          },
    };
  }

  /// Quota minima delle serie di un muscolo rispetto al suo opposto della coppia
  /// indicata (`engineConstraints.balancedMinShare`, `P-PATTERNS`); vuota se manca.
  List<({String a, String b, double share})> get balancedMinShares {
    final v = parameterGroups[bandGroup]?.engineConstraints['balancedMinShare'];
    return [
      if (v is List)
        for (final r in v)
          if (r is Map && r['minShare'] is num)
            (
              a: '${(r['muscles'] as List).first}',
              b: '${(r['muscles'] as List).last}',
              share: (r['minShare'] as num).toDouble(),
            ),
    ];
  }

  /// Serie frazionarie per muscolo in una seduta oltre le quali il motore non
  /// aggiunge lavoro a quel muscolo (`parameters/belowBand`,
  /// `engineConstraints.sessionMaxPerMuscle`, `P-VOL-SESSION-CAP`); nullo se
  /// manca.
  double? get sessionMaxPerMuscle {
    final v =
        parameterGroups[bandGroup]?.engineConstraints['sessionMaxPerMuscle'];
    return v is num ? v.toDouble() : null;
  }

  /// Muscoli piccoli che cedono serie ai grandi (`engineConstraints.yieldSets`,
  /// `P-SMALL-YIELD`): chi cede, i grandi e chi viene dopo di loro; nullo se la
  /// KB non lo dice.
  ({List<String> from, List<String> to, List<String> then})? get yieldSets {
    final v = parameterGroups[bandGroup]?.engineConstraints['yieldSets'];
    if (v is! Map) return null;
    List<String> list(String k) => [
      if (v[k] case final List<Object?> l)
        for (final m in l) '$m',
    ];
    return (from: list('from'), to: list('to'), then: list('then'));
  }

  /// Muscoli che senza un'enfasi non hanno più serie di tutti gli altri
  /// (`engineConstraints.neverHighest`, `P-GLUTES-CAP`).
  List<String> get neverHighestMuscles => [
    if (parameterGroups[bandGroup]?.engineConstraints['neverHighest']
        case final List<Object?> muscles)
      for (final m in muscles) '$m',
  ];

  /// Isolamenti che passano da un muscolo a un altro (`engineConstraints
  /// .shareIsolation`, `P-REAR-DELTS`, `P-CALVES-SPREAD`), in ordine.
  List<
    ({
      String from,
      String to,
      double fromAtLeast,
      double toAtMost,
      double keepFrom,
      double leadAtLeast,
      int? toMaxSessions,
      List<String> candidates,
    })
  >
  get shareIsolation {
    final all = parameterGroups[bandGroup]?.engineConstraints['shareIsolation'];
    if (all is! List) return const [];
    return [
      for (final v in all.cast<Map<Object?, Object?>>())
        (
          from: '${v['from']}',
          to: '${v['to']}',
          fromAtLeast: (v['fromAtLeast']! as num).toDouble(),
          toAtMost: (v['toAtMost']! as num).toDouble(),
          keepFrom: (v['keepFrom']! as num).toDouble(),
          leadAtLeast: (v['leadAtLeast'] as num? ?? 0).toDouble(),
          toMaxSessions: (v['toMaxSessions'] as num?)?.toInt(),
          candidates: [for (final id in v['candidates']! as List) '$id'],
        ),
    ];
  }

  /// Tetto per seduta di [muscle]: quello proprio
  /// (`engineConstraints.sessionMaxByMuscle`), se c'è, poi quello di [goal]
  /// (`sessionMaxByGoal`: la forza), infine [sessionMaxPerMuscle].
  double? sessionMaxFor(String muscle, [String? goal]) {
    final v =
        parameterGroups[bandGroup]?.engineConstraints['sessionMaxByMuscle'];
    final own = v is Map ? v[muscle] : null;
    if (own is num) return own.toDouble();
    final goals =
        parameterGroups[bandGroup]?.engineConstraints['sessionMaxByGoal'];
    final forGoal = goals is Map ? goals[goal] : null;
    return forGoal is num ? forGoal.toDouble() : sessionMaxPerMuscle;
  }

  Object? _fill(String key) => parameterGroups['sessionFill']?.values[key];

  /// Serie fino a cui un esercizio già nel piano cresce per un muscolo sotto
  /// il minimo della fascia (`parameters/sessionFill`, `P-VOL-RAISE`); nullo =
  /// il passo non c'è.
  int? get raiseMaxSets => switch (_fill('raiseMaxSets')) {
    final num v => v.toInt(),
    _ => null,
  };

  /// [raiseMaxSets] per gli esercizi di [muscle] (`raiseMaxSetsByMuscle`): i
  /// polpacci in due sole sedute ne fanno una in più (`P-CALVES-SPREAD`).
  int? raiseMaxSetsFor(String muscle) {
    final v = _fill('raiseMaxSetsByMuscle');
    final own = v is Map ? v[muscle] : null;
    return own is num ? own.toInt() : raiseMaxSets;
  }

  /// Superset della seduta fino a cui il taglio per la durata accoppia due
  /// esercizi leggeri prima di togliere serie (`P-SUPERSET-TRIM`); nullo = mai.
  int? get trimMaxSupersets => switch (_fill('trimMaxSupersets')) {
    final num v => v.toInt(),
    _ => null,
  };

  /// Serie della seduta che caricano [axialArea] oltre le quali le serie di
  /// back-off non ne aggiungono altre (`P-AXIAL-SESSION-CAP`); nullo = nessun
  /// limite.
  int? get axialMaxSets => switch (_fill('axialMaxSets')) {
    final num v => v.toInt(),
    _ => null,
  };

  /// Esercizi di una seduta oltre i quali il motore non ne aggiunge altri, per
  /// livello di esperienza (`maxExercises`, `P-SESSION-MAX-EXERCISES`); nullo =
  /// nessun limite.
  int? maxExercisesFor(String experience) {
    final v = _fill('maxExercises');
    if (v is! Map) return null;
    final n = v[experience] ?? v['default'];
    return n is num ? n.toInt() : null;
  }

  /// Come [maxExercisesFor], per un esercizio di un muscolo ancora sotto il
  /// minimo della fascia (`maxExercisesNeeded`, `P-NOVICE-SESSION`).
  int? maxExercisesNeededFor(String experience) {
    final v = _fill('maxExercisesNeeded');
    final n = v is Map ? v[experience] : null;
    return n is num ? n.toInt() : maxExercisesFor(experience);
  }

  /// Serie di una seduta oltre le quali il motore ne toglie, per livello di
  /// esperienza (`maxSets`, `P-NOVICE-SESSION`); nullo = nessun limite.
  int? maxSetsFor(String experience) {
    final v = _fill('maxSets');
    final n = v is Map ? v[experience] : null;
    return n is num ? n.toInt() : null;
  }

  /// Alternative di riserva di «Sostituisci» quando nessun sostituto
  /// dichiarato si può fare (`P-SWAP-FALLBACK`); 0 = nessuna.
  int get swapFallbackMax => switch (_fill('swapFallbackMax')) {
    final num v => v.toInt(),
    _ => 0,
  };

  /// Pattern limitati dalla presa: due non vanno nello stesso superset di
  /// riempimento (`P-SUPERSET-TRIM`).
  Set<String> get gripPatterns => switch (_fill('gripPatterns')) {
    final List<Object?> v => {for (final p in v) '$p'},
    _ => const {},
  };

  /// Esercizi sotto i quali una seduta non perde un isolamento per la quota di
  /// serie pesanti (`heavyShareMinExercises`, `P-STRENGTH-REP-ZONE`); nullo se
  /// il pacchetto non lo ha: gli esercizi non escono.
  int? get heavyShareMinExercises => switch (_fill('heavyShareMinExercises')) {
    final num n => n.toInt(),
    _ => null,
  };

  Set<String> _fillPatterns(String key) => switch (_fill(key)) {
    final List<Object?> v => {for (final p in v) '$p'},
    _ => const {},
  };

  /// Vero se [host] ed [extension], un isolamento, si possono alternare
  /// davvero in palestra (`P-SUPERSET-TRIM`, `P-SUPERSET-PRACTICAL`): mai due
  /// esercizi limitati dalla presa, mai un pattern di `soloPatterns` (per
  /// [beginner] anche di `beginnerSoloPatterns`), mai un multiarticolare
  /// legato a una stazione con un isolamento dell'altra metà del corpo.
  bool practicalPair(
    KbExercise host,
    KbExercise extension, {
    required bool beginner,
  }) {
    final patterns = {host.pattern, extension.pattern};
    if (gripPatterns.contains(host.pattern) &&
        gripPatterns.contains(extension.pattern)) {
      return false;
    }
    final solo = {
      ..._fillPatterns('soloPatterns'),
      if (beginner) ..._fillPatterns('beginnerSoloPatterns'),
    };
    if (patterns.any(solo.contains)) return false;
    return !(_fill('stationCompoundSameRegion') == true &&
        host.isCompound &&
        !portable(host) &&
        patternRegions[host.pattern] != patternRegions[extension.pattern]);
  }

  Object? _choice(String key) => parameterGroups['exerciseChoice']?.values[key];

  /// Famiglia di ogni isolamento (`parameters/exerciseChoice`, `families`,
  /// `P-VARIANT-FAMILY`): due della stessa famiglia sono quasi lo stesso
  /// esercizio.
  late final Map<String, String> _familyOf = {
    if (_choice('families') case final Map<Object?, Object?> families)
      for (final f in families.entries)
        for (final id in f.value! as List<Object?>) '$id': '${f.key}',
  };

  /// Vero se [a] e [b] sono lo stesso esercizio o della stessa famiglia.
  bool sameFamily(String a, String b) =>
      a == b || (_familyOf[a] != null && _familyOf[a] == _familyOf[b]);

  /// Una spinta inclinata quando la settimana ne ha più di una dello stesso
  /// schema (`parameters/exerciseChoice`, `pressAngle`, `P-CHEST-ANGLES`);
  /// nullo se manca.
  KbPressAngle? get pressAngle {
    final v = _choice('pressAngle');
    if (v is! Map) return null;
    const path = 'parameters.exerciseChoice.pressAngle';
    final map = asMap(v, path);
    return KbPressAngle(
      pattern: stringAt(map, 'pattern', path),
      minExercises: intAt(map, 'minExercises', path),
      experiences: stringsAt(map, 'experiences', path).toSet(),
      goals: stringsAt(map, 'goals', path).toSet(),
      enough: stringsAt(map, 'enough', path).toSet(),
      candidates: stringsAt(map, 'candidates', path),
      mates: map.containsKey('mates')
          ? stringsAt(map, 'mates', path)
          : const [],
    );
  }

  /// Muscoli i cui isolamenti non stanno in due giorni di fila (`spreadDays`,
  /// `P-SIDE-DELTS-SPREAD`); vuoto se manca.
  List<String> get spreadDayMuscles => switch (_choice('spreadDays')) {
    final List<Object?> v => [for (final m in v) '$m'],
    _ => const [],
  };

  /// Vero se due sedute che allenano un muscolo con varianti della stessa
  /// famiglia usano lo stesso isolamento (`P-ISOLATION-REPEAT`).
  bool get repeatFamilyInWeek => _choice('repeatFamilyInWeek') == true;

  /// Serie che un isolamento deve avere prima che la seduta ne riceva un altro
  /// per lo stesso movimento (`secondExerciseFromSets`); nullo senza il valore.
  int? get secondExerciseFromSets =>
      switch (_choice('secondExerciseFromSets')) {
        final num n => n.toInt(),
        _ => null,
      };

  /// Durata della seduta, in minuti, fino a cui tra isolamenti equivalenti si
  /// preferisce quello che allena i due lati insieme (`bothSidesUpToMin`,
  /// `P-TIME-BOTH-SIDES`); nulla senza il valore.
  int? get bothSidesUpToMin => switch (_choice('bothSidesUpToMin')) {
    final num n => n.toInt(),
    _ => null,
  };

  /// Varianti che chi comincia riceve solo se non c'è altro (`uncommon`,
  /// `P-BEGINNER-FAMILIAR`).
  late final Set<String> uncommonExercises = {
    if (_choice('uncommon') case final List<Object?> ids)
      for (final id in ids) '$id',
  };

  /// Esercizi di riserva e quelli che ne prendono il posto (`reserves`,
  /// `P-LEG-CURL-MACHINE`): la riserva si propone solo se nessuno degli altri si
  /// può fare.
  late final Map<String, List<String>> reserveExercises = {
    if (_choice('reserves') case final Map<Object?, Object?> all)
      for (final e in all.entries)
        '${e.key}': [for (final id in e.value! as List<Object?>) '$id'],
  };

  /// Riserve che valgono solo per un livello di esperienza
  /// (`reservesByExperience`, `P-GOBLET-LIMIT`).
  late final Map<String, Map<String, List<String>>> _reservesByExperience = {
    if (_choice('reservesByExperience') case final Map<Object?, Object?> all)
      for (final level in all.entries)
        '${level.key}': {
          for (final e in (level.value! as Map<Object?, Object?>).entries)
            '${e.key}': [for (final id in e.value! as List<Object?>) '$id'],
        },
  };

  /// Gli esercizi che prendono il posto di [id] per chi ha il livello
  /// [experience]; vuota se [id] non è una riserva.
  List<String> replacementsOf(String id, String experience) => [
    ...?reserveExercises[id],
    ...?_reservesByExperience[experience]?[id],
  ];

  /// Vero se chi comincia può fare [e] con l'obiettivo [goal]: non è
  /// impegnativo (`P-BEGINNER-SIMPLER`), o è un'alzata che quell'obiettivo
  /// insegna subito (`learnedByGoal`, `P-STRENGTH-NOVICE`).
  bool suitsBeginner(KbExercise e, String goal) =>
      !e.technicalDemandHigh || (_learnedByGoal[goal]?.contains(e.id) ?? false);

  late final Map<String, Set<String>> _learnedByGoal = {
    if (_choice('learnedByGoal') case final Map<Object?, Object?> all)
      for (final e in all.entries)
        '${e.key}': {for (final id in e.value! as List<Object?>) '$id'},
  };

  /// Livelli che ripetono gli stessi esercizi tra le sedute (`repeatInWeek`,
  /// `P-BEGINNER-REPEAT`).
  late final Set<String> repeatInWeek = {
    if (_choice('repeatInWeek') case final List<Object?> levels)
      for (final l in levels) '$l',
  };

  /// Ripetizioni massime di un'alzata per cui i manubri vanno in fondo alle
  /// alternative (`P-SWAP-HEAVY`); nullo = nessun ordine.
  int? get swapHeavyRepsMax => switch (_fill('swapHeavyRepsMax')) {
    final num v => v.toInt(),
    _ => null,
  };

  /// Zona (`jointStress`) di [axialMaxSets].
  String? get axialArea => _fill('axialArea') as String?;

  /// Quota della fascia sotto cui un muscolo non cede serie all'enfasi
  /// (`parameters/belowBand`, `engineConstraints.emphasisTrade.donorFloorShare`,
  /// `P-EMPHASIS-TRADE`): la soglia è bandMin + quota × (tetto − bandMin).
  /// Nulla se manca (l'enfasi non scambia).
  double? get emphasisDonorFloorShare {
    final v = parameterGroups[bandGroup]?.engineConstraints[emphasisTradeKey];
    if (v is! Map) return null;
    final share = v['donorFloorShare'];
    return share is num ? share.toDouble() : null;
  }

  /// Fascia propria dell'obiettivo [goal] (`engineConstraints.bandByGoal` di
  /// `parameters/belowBand`, `P-VOL-GENERAL`), o null.
  Map<Object?, Object?>? _goalBand(String? goal) {
    if (goal == null) return null;
    final byGoal = parameterGroups[bandGroup]?.engineConstraints['bandByGoal'];
    if (byGoal is! Map) return null;
    final band = byGoal[goal];
    return band is Map ? band : null;
  }

  /// Vero se [exercise] è un riempitivo che deve ancora aspettare
  /// (`engineConstraints.fillLast` di `parameters/belowBand`, `P-FILL-LAST`):
  /// con le serie [volume] della settimana un muscolo che viene prima è sotto il
  /// suo minimo.
  bool fillerMustWait(
    KbExercise exercise,
    Map<String, double> volume, [
    String? goal,
    String? experience,
  ]) {
    final v = _fillLast;
    if (v == null || !isFiller(exercise)) return false;
    final sets = v['afterSets'];
    return [
      if (v['after'] is List)
        for (final m in v['after'] as List)
          ('$m', weeklyVolumeMinFor('$m', goal) ?? 0),
      if (sets is Map)
        for (final e in sets.entries)
          if (e.value case final num n) ('${e.key}', n.toDouble()),
    ].any((m) => (volume[m.$1] ?? 0) + 1e-9 < m.$2);
  }

  Map<Object?, Object?>? get _fillLast {
    final v = parameterGroups[bandGroup]?.engineConstraints['fillLast'];
    return v is Map ? v : null;
  }

  /// Vero se [exercise] è un riempitivo (`fillLast`, `P-FILL-LAST`).
  bool isFiller(KbExercise exercise) {
    bool lists(String key, String value) => switch (_fillLast?[key]) {
      final List<Object?> all => all.contains(value),
      _ => false,
    };
    return lists('muscles', exercise.primaryMuscle) ||
        lists('patterns', exercise.pattern);
  }

  /// Serie a settimana sotto le quali [muscle] manca di lavoro: il minimo della
  /// fascia o, per un muscolo che non ne ha uno, quello di `fillLast`
  /// (`afterSets`); 0 se nessuno dei due.
  double weeklyTargetFor(String muscle, [String? goal]) {
    if (_fillLast?['afterSets'] case final Map<Object?, Object?> own) {
      if (own[muscle] case final num n) return n.toDouble();
    }
    return volumeExcludedMuscles.contains(muscle)
        ? 0
        : weeklyVolumeMinFor(muscle, goal) ?? 0;
  }

  /// Muscoli che ogni settimana hanno almeno un isolamento
  /// (`engineConstraints.directMuscles` di `parameters/belowBand`,
  /// `P-ARMS-DIRECT`).
  Set<String> get directMuscles {
    final v = parameterGroups[bandGroup]?.engineConstraints['directMuscles'];
    return {
      if (v is List)
        for (final m in v) '$m',
    };
  }

  /// Minimo della fascia propria dell'obiettivo [goal], per ogni muscolo e
  /// ogni livello; nullo se l'obiettivo non ha una fascia sua.
  double? goalBandMin(String? goal) {
    final v = _goalBand(goal)?[bandMinKey];
    return v is num ? v.toDouble() : null;
  }

  /// Minimo della fascia per l'obiettivo [goal]: [goalBandMin] se c'è,
  /// altrimenti [weeklyVolumeMin].
  double? weeklyVolumeMinOf(String? goal) =>
      goalBandMin(goal) ?? weeklyVolumeMin;

  /// Tetto di volume per il livello di esperienza [experience]: la fascia
  /// dell'obiettivo [goal] se ne ha una (`bandByGoal`), poi
  /// `engineConstraints.bandMaxByExperience` di `parameters/belowBand` se ne
  /// dà uno, altrimenti [weeklyVolumeCap] (`P-VOL-BAND-CAP`).
  double? weeklyVolumeCapFor(String experience, [String? goal]) {
    final forGoal = _goalBand(goal)?[bandMaxKey];
    if (forGoal is num) return forGoal.toDouble();
    final byExperience =
        parameterGroups[bandGroup]?.engineConstraints[bandMaxByExperienceKey];
    if (byExperience is Map) {
      final v = byExperience[experience];
      if (v is num) return v.toDouble();
    }
    return weeklyVolumeCap;
  }

  final String rulesVersion;
  final String? kbCommit;
  final double primaryWeight;
  final double secondaryWeight;
  final Map<String, KbExercise> exercises;
  final List<KbTemplate> templates;
  final List<KbPrescription> prescriptions;
  final Map<String, KbParameterGroup> parameterGroups;
  final List<KbRationale> rationales;
  final Map<String, KbPrinciple> principles;
  final Map<String, KbSource> sources;

  /// Regione (`upper` o `lower`) di ogni pattern di movimento.
  final Map<String, String> patternRegions;

  /// Enfasi per id (valore di `emphasis` del profilo).
  final Map<String, KbEmphasis> emphases;

  /// Attrezzatura di ogni tipo di palestra (`equipment.gymTypes`); vuota se
  /// il pacchetto non la ha.
  final Map<String, List<String>> gymTypes;

  /// Attrezzatura del profilo che si porta accanto a qualunque altro attrezzo
  /// (`equipment.supersetProximity.portableRequires`): un esercizio che
  /// richiede solo queste cose, o niente, sta vicino a tutti.
  final Set<String> supersetPortableRequires;

  bool portable(KbExercise e) =>
      e.requires.every(supersetPortableRequires.contains);

  /// Valori di `equipment` con cui due esercizi si fanno nella stessa
  /// stazione (`equipment.supersetProximity.sharedStation`).
  final Set<String> supersetSharedStation;

  /// Esercizi che si fanno camminando: l'altro del superset non può volere
  /// niente che loro non portino con sé (`P-SUPERSET-NEARBY`).
  final Set<String> supersetLeavesStation;

  /// Schemi le cui macchine stanno una accanto all'altra (leg extension e leg
  /// curl).
  final List<Set<String>> supersetSharedMachines;

  /// Attrezzatura del profilo che dice una palestra con altre persone
  /// (`crowdedRequires`): lì anche una panca è un posto da tenere.
  final Set<String> supersetCrowdedRequires;

  /// Stazione propria degli esercizi ai cavi che non usano la colonna
  /// regolabile (lat machine, pulley).
  final Map<String, String> _cableStationOf;

  /// Inclinazione della panca di ogni esercizio che ne vuole una precisa.
  final Map<String, String> _benchPositionOf;

  /// Vero se [a] e [b] si fanno nello stesso posto della palestra
  /// (P-SUPERSET-NEARBY) con l'attrezzatura [equipment] del profilo: uno dei
  /// due è portatile, o hanno lo stesso attrezzo e quell'attrezzo è una
  /// stazione condivisa. Mai due inclinazioni diverse della panca, e in una
  /// palestra affollata mai una stazione più una panca accanto.
  /// Senza `supersetProximity` nel pacchetto tutto è vicino: la scelta non
  /// cambia.
  bool nearby(KbExercise a, KbExercise b, {required Set<String> equipment}) {
    if (supersetPortableRequires.isEmpty && supersetSharedStation.isEmpty) {
      return true;
    }
    bool leaves(KbExercise x, KbExercise other) =>
        supersetLeavesStation.contains(x.id) &&
        !other.requires.every(x.requires.contains);
    if (leaves(a, b) || leaves(b, a)) return false;
    final pa = portable(a), pb = portable(b);
    if (!pa &&
        !pb &&
        !(a.equipment == b.equipment &&
            _cableStationOf[a.id] == _cableStationOf[b.id] &&
            (supersetSharedStation.contains(a.equipment) ||
                (a.equipment == _machine &&
                    a.pattern != b.pattern &&
                    supersetSharedMachines.any(
                      (g) => g.contains(a.pattern) && g.contains(b.pattern),
                    ))))) {
      return false;
    }
    final benchA = a.requires.contains(_bench);
    final benchB = b.requires.contains(_bench);
    if (benchA && benchB) {
      final x = _benchPositionOf[a.id], y = _benchPositionOf[b.id];
      return x == null || y == null || x == y;
    }
    return !(equipment.any(supersetCrowdedRequires.contains) &&
        (!pa && benchB || !pb && benchA));
  }
}
