import 'kb_format_exception.dart';
import 'reader.dart';

/// Focus di seduta che la generazione sa trattare (colonna di recupero).
const Set<String> supportedFocuses = {'upper_body', 'legs', 'full_body'};

/// Regioni dei pattern (`kb/vocab/patterns.yaml`) che scelgono la colonna di
/// recupero di una seduta full body.
const String regionUpper = 'upper';
const String regionLower = 'lower';

/// Regola che il motore cita negli esercizi aggiunti per enfasi.
const String emphasisRuleId = 'EMPHASIS';

/// Motivazione di un esercizio del piano che riceve le serie di un'enfasi senza
/// posto per un esercizio in più (`P-EMPHASIS-SETS`).
const String emphasisSetsRuleId = 'EMPHASIS-SETS';

/// Regola che il motore cita negli esercizi aggiunti per usare il tempo che
/// resta (estensioni dei template).
const String extensionRuleId = 'TIME-EXTEND';

/// Regola citata negli esercizi a cui l'enfasi ha tolto serie per far posto
/// al distretto scelto (`P-EMPHASIS-TRADE`).
const String emphasisTradeRuleId = 'EMPHASIS-TRADE';

/// Regola citata quando l'enfasi di un distretto non trova posto in nessuna
/// seduta (`P-EMPHASIS-TRADE`).
const String emphasisNoRoomRuleId = 'EMPHASIS-NO-ROOM';

/// Motivazione citata quando un'enfasi non aggiunge nulla perché il distretto è
/// già al tetto di serie della settimana (`onlyBelowCap`, `P-VOL-BAND-CAP`).
const String emphasisAtCapRuleId = 'EMPHASIS-AT-CAP';

/// Regola citata negli esercizi di un superset che il motore forma per far
/// entrare un'estensione di isolamento nel tempo della seduta
/// (`P-SUPERSET-FILL`).
const String supersetFillRuleId = 'SUPERSET-FILL';

/// Regola citata negli esercizi con il recupero più corto, quando serve a far
/// entrare le serie che mancano (`P-REST-SHORT`).
const String restShortRuleId = 'REST-SHORT';

/// Valori di `mechanics` e `technicalDemand` degli esercizi (formato della KB).
const String mechanicsCompound = 'compound';
const String mechanicsIsolation = 'isolation';
const String technicalDemandHighValue = 'high';

/// Gruppo di parametri e campo che dicono il volume massimo per muscolo.
const String bandGroup = 'belowBand';
const String bandMaxKey = 'bandMax';
const String bandMaxByExperienceKey = 'bandMaxByExperience';
const String bandMinKey = 'bandMin';
const String excludedMusclesKey = 'excludedMuscles';
const String emphasisTradeKey = 'emphasisTrade';

/// Livello di esperienza del profilo a cui si applicano le regole per chi
/// comincia (formato del contratto del profilo).
const String experienceBeginner = 'under_6_months';

/// Livello di chi si allena da più di due anni (valore del profilo).
const String experienceAdvanced = 'over_2_years';

/// Tecniche dell'ultima serie (`lastSet` dello slot e del contratto 3.2).
const String lastSetFailure = 'failure';
const String lastSetDropSet = 'drop_set';
const String lastSetMyoReps = 'myo_reps';
const String lastSetLengthenedPartials = 'lengthened_partials';
const Set<String> lastSetValues = {
  lastSetFailure,
  lastSetDropSet,
  lastSetMyoReps,
  lastSetLengthenedPartials,
};

/// Tecniche che allungano la serie (drop set, myo-reps e parziali in
/// allungamento): solo su `accessory`, in blocchi `single`, al più
/// `maxTechniquesPerSession` per seduta.
const Set<String> extendedLastSets = {
  lastSetDropSet,
  lastSetMyoReps,
  lastSetLengthenedPartials,
};

/// Ruoli degli slot (formato della KB).
const String roleMain = 'main';
const String roleAccessory = 'accessory';

/// Tipo di blocco con un solo slot.
const String blockSingle = 'single';

/// Gruppo di parametri delle tecniche e vincolo del motore con il tetto di
/// drop set e myo-reps per seduta (valore della KB, non scritto nel piano).
const String intensityTechniquesGroup = 'intensityTechniques';

/// Gruppo `volumeRamp` (serie in più dalla settimana `fromWeek`, contratto 3.5)
/// e la chiave del suo valore.
const String volumeRampGroup = 'volumeRamp';
const String volumeRampFromWeekKey = 'fromWeek';
const String maxTechniquesPerSessionKey = 'maxTechniquesPerSession';

/// Esercizio della KB.
class KbExercise {
  const KbExercise({
    required this.id,
    required this.nameIt,
    required this.nameEn,
    required this.equipment,
    required this.requires,
    required this.pattern,
    required this.primaryMuscle,
    required this.secondaryMuscles,
    required this.stepKg,
    this.barKg,
    this.assisted = false,
    required this.whenLoadUnknown,
    this.substitutes = const [],
    this.technique,
    this.mechanics,
    this.technicalDemandHigh = false,
    this.heavyCompound = false,
    this.noFailure = false,
    this.lengthenedPartials = false,
    this.perSide = false,
    this.loadFallback = false,
    this.repsCeiling,
    this.repsFloor,
    this.jointStress = const [],
    this.loadedIsolation,
  });

  factory KbExercise.fromJson(Map<String, Object?> json, String path) {
    final muscles = mapAt(json, 'muscles', path);
    final loading = mapAt(json, 'loading', path);
    return KbExercise(
      id: stringAt(json, 'id', path),
      nameIt: stringAt(mapAt(json, 'name', path), 'it', '$path.name'),
      nameEn: stringAt(mapAt(json, 'name', path), 'en', '$path.name'),
      equipment: stringAt(json, 'equipment', path),
      requires: stringsAt(json, 'requires', path),
      pattern: stringAt(json, 'pattern', path),
      primaryMuscle: stringAt(muscles, 'primary', '$path.muscles'),
      secondaryMuscles: stringsOrEmpty(muscles, 'secondary', '$path.muscles'),
      stepKg: doubleOrNull(loading, 'stepKg', '$path.loading'),
      barKg: doubleOrNull(loading, 'barKg', '$path.loading'),
      assisted: boolOr(loading, 'assisted', '$path.loading', false),
      whenLoadUnknown: stringAt(loading, 'whenLoadUnknown', '$path.loading'),
      substitutes: stringsOrEmpty(json, 'substitutes', path),
      mechanics: stringOrNull(json, 'mechanics', path),
      technicalDemandHigh:
          stringOrNull(json, 'technicalDemand', path) ==
          technicalDemandHighValue,
      heavyCompound: boolOr(json, 'heavyCompound', path, false),
      noFailure: boolOr(json, 'noFailure', path, false),
      lengthenedPartials: boolOr(json, 'lengthenedPartials', path, false),
      perSide: boolOr(json, 'perSide', path, false),
      loadFallback: boolOr(json, 'loadFallback', path, false),
      jointStress: stringsOrEmpty(json, 'jointStress', path),
      loadedIsolation: json['loadedIsolation'] == null
          ? null
          : (
              restSeconds: intAt(
                mapAt(json, 'loadedIsolation', path),
                'restSeconds',
                '$path.loadedIsolation',
              ),
            ),
      repsCeiling: json['repsCeiling'] == null
          ? null
          : (
              min: intAt(
                mapAt(json, 'repsCeiling', path),
                'min',
                '$path.repsCeiling',
              ),
              max: intAt(
                mapAt(json, 'repsCeiling', path),
                'max',
                '$path.repsCeiling',
              ),
            ),
      repsFloor: json['repsFloor'] == null
          ? null
          : (
              min: intAt(
                mapAt(json, 'repsFloor', path),
                'min',
                '$path.repsFloor',
              ),
              max: intAt(
                mapAt(json, 'repsFloor', path),
                'max',
                '$path.repsFloor',
              ),
            ),
      technique: json['technique'] == null
          ? null
          : KbTechnique.fromJson(
              mapAt(json, 'technique', path),
              '$path.technique',
            ),
    );
  }

  /// Isolamento con un carico da multiarticolare (l'hip thrust con il
  /// bilanciere, `P-HIP-THRUST-COMPOUND`): fa il riscaldamento, recupera almeno
  /// `restSeconds` e viene prima degli altri isolamenti; nullo per gli altri.
  final ({int restSeconds})? loadedIsolation;

  /// Scheda tecnica (setup, cue, errori comuni); nulla se la KB non la ha.
  final KbTechnique? technique;

  /// `compound` o `isolation`; nulla se il pacchetto non lo dice.
  final String? mechanics;

  /// Vero se l'esercizio è tecnicamente impegnativo: chi comincia lo riceve
  /// solo se l'attrezzatura non offre altro (`P-BEGINNER-SIMPLER`).
  final bool technicalDemandHigh;

  bool get isCompound => mechanics == mechanicsCompound;

  /// Vero solo se la KB dice `isolation`: drop set e myo-reps solo qui.
  bool get isIsolation => mechanics == mechanicsIsolation;

  /// Multiarticolare pesante: non riceve una tecnica dell'ultima serie.
  final bool heavyCompound;

  /// Esercizio rischioso vicino al cedimento (eccentrici a corpo libero,
  /// monopodalici in equilibrio, bilanciere sopra il viso): non riceve nessuna
  /// tecnica dell'ultima serie (`P-ADV-FAILURE-LAST-SET`).
  final bool noFailure;

  /// Isolamento che regge i parziali in allungamento dopo il cedimento
  /// (`P-LENGTHENED-PARTIALS`): senza, la tecnica diventa il cedimento.
  final bool lengthenedPartials;

  /// Vero se si lavora un lato alla volta e le ripetizioni valgono per lato: una
  /// serie dura il doppio delle ripetizioni (`P-TIME-ESTIMATE`).
  final bool perSide;

  /// Esercizio senza carico esterno che si sceglie solo se lo slot non offre,
  /// con l'attrezzatura del profilo, un candidato che non lo è (i piegamenti
  /// quando ci sono panca, manubri o macchine, `P-PUSH-UP-LOW-LOAD`).
  final bool loadFallback;

  /// Intervallo di ripetizioni che prende il posto di quello del ruolo, o
  /// dello slot, quando quello arriva oltre `max` (lo stacco da terra a 5-8
  /// anche come complementare della massa, `P-HINGE-FLOOR`); nullo se la KB
  /// non lo dà.
  final ({int min, int max})? repsCeiling;

  /// Intervallo di ripetizioni che prende il posto di quello del ruolo, o
  /// dello slot, quando quello scende sotto `min` (affondi, bulgari e lat
  /// machine a 8-12 anche con l'obiettivo forza, `P-REPS-FLOOR`); nullo se la
  /// KB non lo dà.
  final ({int min, int max})? repsFloor;

  /// Zone che l'esercizio carica in modo importante rispetto agli equivalenti
  /// (valori di `protectedAreas` del profilo); vuota = nessuna
  /// (`P-PROTECT-AREA`).
  final List<String> jointStress;

  final String id;
  final String nameIt;
  final String nameEn;
  final String equipment;
  final List<String> requires;
  final String pattern;
  final String primaryMuscle;
  final List<String> secondaryMuscles;

  /// Esercizi che possono sostituirlo, in ordine di preferenza.
  final List<String> substitutes;

  /// Passo di carico in kg; nullo per gli esercizi a corpo libero.
  final double? stepKg;

  /// Peso della sua barra quando non è quella della palestra
  /// (`P-EXERCISE-BAR`).
  final double? barKg;

  /// Il carico è un contrappeso che aiuta: più chili, più facile
  /// (`P-ASSISTED-LOAD`).
  final bool assisted;
  final String whenLoadUnknown;
}

/// Testo per l'utente in italiano e inglese.
class KbText {
  const KbText({required this.it, required this.en});

  factory KbText.fromJson(Map<String, Object?> json, String path) =>
      KbText(it: stringAt(json, 'it', path), en: stringAt(json, 'en', path));

  final String it;
  final String en;
}

/// Errore comune di esecuzione: cosa succede e come si corregge.
class KbMistake {
  const KbMistake({required this.what, required this.fix, this.figure});

  factory KbMistake.fromJson(Map<String, Object?> json, String path) {
    final figure = json['figure'];
    KbMistakeFigure? kind;
    if (figure != null) {
      kind = KbMistakeFigure.values.where((v) => v.code == figure).firstOrNull;
      if (kind == null) {
        throw KbFormatException('$path.figure: valore sconosciuto «$figure»');
      }
    }
    return KbMistake(
      what: KbText.fromJson(mapAt(json, 'what', path), '$path.what'),
      fix: KbText.fromJson(mapAt(json, 'fix', path), '$path.fix'),
      figure: kind,
    );
  }

  final KbText what;
  final KbText fix;

  /// Come il disegno del movimento mostra l'errore, o null se non si vede.
  final KbMistakeFigure? figure;
}

/// Come il disegno del movimento mostra un errore (`mistakes[].figure`).
enum KbMistakeFigure {
  halfRange('half_range'),
  torsoForward('torso_forward'),
  torsoBack('torso_back'),
  hipsSag('hips_sag'),
  hipsPike('hips_pike'),
  behindHead('behind_head');

  const KbMistakeFigure(this.code);

  /// Il valore scritto nella KB.
  final String code;
}

/// Parte del corpo a cui si riferisce una frase della scheda.
enum KbBodyPart {
  head,
  chest,
  back,
  core,
  shoulder,
  elbow,
  hand,
  hip,
  knee,
  foot,
}

/// Momento della ripetizione di una frase: muscolo allungato, accorciato o
/// tutta la ripetizione.
enum KbCueMoment { stretched, contracted, whole }

/// Dove si guarda una frase sul disegno del movimento (`cues[].focus`).
class KbCueFocus {
  const KbCueFocus({required this.part, required this.at});

  factory KbCueFocus.fromJson(Map<String, Object?> json, String path) {
    T pick<T extends Enum>(List<T> values, String key) {
      final name = stringAt(json, key, path);
      for (final v in values) {
        if (v.name == name) return v;
      }
      throw KbFormatException('$path.$key: valore sconosciuto «$name»');
    }

    return KbCueFocus(
      part: pick(KbBodyPart.values, 'part'),
      at: pick(KbCueMoment.values, 'at'),
    );
  }

  final KbBodyPart part;
  final KbCueMoment at;
}

/// Scheda tecnica di un esercizio (`technique` in `kb/exercises/`).
class KbTechnique {
  const KbTechnique({
    required this.setup,
    required this.cues,
    this.cueFocus = const [],
    required this.mistakes,
    required this.sourceIds,
    required this.confirmed,
  });

  factory KbTechnique.fromJson(Map<String, Object?> json, String path) {
    List<KbText> texts(String key) {
      final l = listAt(json, key, path);
      return [
        for (var i = 0; i < l.length; i++)
          KbText.fromJson(asMap(l[i], '$path.$key[$i]'), '$path.$key[$i]'),
      ];
    }

    final mistakes = listAt(json, 'mistakes', path);
    final sources = listAt(json, 'sources', path);
    final cues = listAt(json, 'cues', path);
    return KbTechnique(
      setup: texts('setup'),
      cues: texts('cues'),
      cueFocus: [
        for (var i = 0; i < cues.length; i++)
          switch (asMap(cues[i], '$path.cues[$i]')['focus']) {
            null => null,
            final Object focus => KbCueFocus.fromJson(
              asMap(focus, '$path.cues[$i].focus'),
              '$path.cues[$i].focus',
            ),
          },
      ],
      mistakes: [
        for (var i = 0; i < mistakes.length; i++)
          KbMistake.fromJson(
            asMap(mistakes[i], '$path.mistakes[$i]'),
            '$path.mistakes[$i]',
          ),
      ],
      sourceIds: [
        for (var i = 0; i < sources.length; i++)
          stringAt(
            asMap(sources[i], '$path.sources[$i]'),
            'id',
            '$path.sources[$i]',
          ),
      ],
      confirmed: stringAt(json, 'status', path) == 'confirmed',
    );
  }

  /// Passi di setup, nell'ordine in cui si fanno.
  final List<KbText> setup;

  /// Frasi brevi da ricordare durante la serie.
  final List<KbText> cues;

  /// Per ogni frase di [cues], nello stesso ordine, dove si guarda sul
  /// disegno; null per una frase generale. Vuota in una scheda costruita a
  /// mano senza.
  final List<KbCueFocus?> cueFocus;
  final List<KbMistake> mistakes;

  /// Fonti della scheda (id di `kb/sources/`).
  final List<String> sourceIds;

  /// Vero solo se la scheda è stata rivista da un coach.
  final bool confirmed;
}

/// Slot di un blocco: un pattern, un ruolo e i candidati in ordine di preferenza.
class KbSlot {
  const KbSlot({
    required this.pattern,
    required this.role,
    required this.candidates,
    required this.askLoad,
    required this.repsOverride,
    this.equivalent = 1,
    this.lastSet,
    this.byGoal = const {},
  });

  factory KbSlot.fromJson(Map<String, Object?> json, String path) {
    final rawByGoal = json['byGoal'] == null
        ? const <String, Object?>{}
        : mapAt(json, 'byGoal', path);
    final byGoal = <String, KbSlot>{};
    for (final e in rawByGoal.entries) {
      final gpath = '$path.byGoal.${e.key}';
      final override = asMap(e.value, gpath);
      if (override.containsKey('byGoal')) {
        throw KbFormatException('$gpath: byGoal annidato');
      }
      // I campi dell'obiettivo sostituiscono quelli dello slot; un campo
      // presente con null (repsOverride, lastSet) toglie il valore.
      final merged = <String, Object?>{...json, ...override}..remove('byGoal');
      merged.removeWhere((k, v) => v == null);
      byGoal[e.key] = KbSlot.fromJson(merged, gpath);
    }
    final override = json['repsOverride'];
    ({int min, int max})? repsOverride;
    if (override != null) {
      final m = asMap(override, '$path.repsOverride');
      repsOverride = (
        min: intAt(m, 'min', '$path.repsOverride'),
        max: intAt(m, 'max', '$path.repsOverride'),
      );
    }
    final lastSet = stringOrNull(json, 'lastSet', path);
    if (lastSet != null && !lastSetValues.contains(lastSet)) {
      throw KbFormatException(
        '$path.lastSet: valore $lastSet sconosciuto (ammessi '
        '${(lastSetValues.toList()..sort()).join(', ')})',
      );
    }
    return KbSlot(
      lastSet: lastSet,
      pattern: stringAt(json, 'pattern', path),
      role: stringAt(json, 'role', path),
      candidates: stringsAt(json, 'candidates', path),
      askLoad: boolOr(json, 'askLoad', path, false),
      repsOverride: repsOverride,
      equivalent: json['equivalent'] == null
          ? 1
          : intAt(json, 'equivalent', path),
      byGoal: byGoal,
    );
  }

  /// Lo slot per l'obiettivo [goal] del profilo: con una voce in `byGoal` i
  /// campi di quella voce sostituiscono quelli dello slot
  /// (`P-STRENGTH-STRUCTURE`), altrimenti lo slot com'è.
  KbSlot forGoal(String goal) => byGoal[goal] ?? this;

  /// Lo stesso slot con altri candidati (le riserve delle limitazioni).
  KbSlot withCandidates(List<String> candidates) => KbSlot(
    pattern: pattern,
    role: role,
    candidates: candidates,
    askLoad: askLoad,
    repsOverride: repsOverride,
    equivalent: equivalent,
    lastSet: lastSet,
  );

  /// Lo stesso slot con la tecnica [lastSet] sull'ultima serie.
  KbSlot withLastSet(String? lastSet) => KbSlot(
    pattern: pattern,
    role: role,
    candidates: candidates,
    askLoad: askLoad,
    repsOverride: repsOverride,
    equivalent: equivalent,
    lastSet: lastSet,
  );

  /// Lo stesso slot con un altro ruolo e un altro movimento, senza ripetizioni
  /// né tecnica proprie.
  KbSlot withRole(String role, String pattern) => KbSlot(
    pattern: pattern,
    role: role,
    candidates: candidates,
    askLoad: false,
    repsOverride: null,
  );

  /// Varianti dello slot per obiettivo (`byGoal` del template), già unite con
  /// i campi dello slot.
  final Map<String, KbSlot> byGoal;

  /// Quanti dei primi candidati disponibili sono intercambiabili: tra questi
  /// il motore ne assegna uno in modo deterministico (vedi `chooseExercises`).
  /// 1 = vale il primo disponibile.
  final int equivalent;

  /// Tecnica dell'ultima serie (`failure`, `drop_set`, `myo_reps`); nulla se
  /// lo slot non ne ha.
  final String? lastSet;

  final String pattern;
  final String role;
  final List<String> candidates;
  final bool askLoad;
  final ({int min, int max})? repsOverride;
}

/// Blocco di una seduta: `single` o `superset`.
class KbBlock {
  const KbBlock({required this.type, required this.label, required this.slots});

  factory KbBlock.fromJson(Map<String, Object?> json, String path) {
    final slots = listAt(json, 'slots', path);
    return KbBlock(
      type: stringAt(json, 'type', path),
      label: stringOrNull(json, 'label', path),
      slots: [
        for (var i = 0; i < slots.length; i++)
          KbSlot.fromJson(
            asMap(slots[i], '$path.slots[$i]'),
            '$path.slots[$i]',
          ),
      ],
    );
  }

  final String type;
  final String? label;
  final List<KbSlot> slots;
}

/// Seduta di un template.
class KbSession {
  const KbSession({
    required this.id,
    required this.nameIt,
    required this.focus,
    required this.blocks,
  });

  factory KbSession.fromJson(Map<String, Object?> json, String path) {
    final blocks = listAt(json, 'blocks', path);
    return KbSession(
      id: stringAt(json, 'id', path),
      nameIt: stringAt(mapAt(json, 'name', path), 'it', '$path.name'),
      focus: stringAt(json, 'focus', path),
      blocks: [
        for (var i = 0; i < blocks.length; i++)
          KbBlock.fromJson(
            asMap(blocks[i], '$path.blocks[$i]'),
            '$path.blocks[$i]',
          ),
      ],
    );
  }

  final String id;
  final String nameIt;
  final String focus;
  final List<KbBlock> blocks;
}

/// Split con le sue sedute.
class KbTemplate {
  const KbTemplate({
    required this.id,
    required this.split,
    required this.daysPerWeek,
    required this.goals,
    required this.defaultSchedule,
    required this.sessions,
    this.extensions = const [],
    this.experience = const [],
    this.shortSupersets,
  });

  factory KbTemplate.fromJson(Map<String, Object?> json, String path) {
    final schedule = mapAt(json, 'defaultSchedule', path);
    final short = json['shortSupersets'] == null
        ? null
        : mapAt(json, 'shortSupersets', path);
    final spath = '$path.shortSupersets';
    final pairs = short == null
        ? const <Object?>[]
        : listAt(short, 'pairs', spath);
    final sessions = listAt(json, 'sessions', path);
    final extensions = json['extensions'] == null
        ? const <Object?>[]
        : listAt(json, 'extensions', path);
    return KbTemplate(
      shortSupersets: short == null
          ? null
          : KbShortSupersets(
              upToDurationMin: intAt(short, 'upToDurationMin', spath),
              pairs: [
                for (var i = 0; i < pairs.length; i++)
                  (
                    session: stringAt(
                      asMap(pairs[i], '$spath.pairs[$i]'),
                      'session',
                      '$spath.pairs[$i]',
                    ),
                    patterns: stringsAt(
                      asMap(pairs[i], '$spath.pairs[$i]'),
                      'patterns',
                      '$spath.pairs[$i]',
                    ),
                    ifEquipment: _setOf(pairs[i], 'ifEquipment'),
                    unlessEquipment: _setOf(pairs[i], 'unlessEquipment'),
                  ),
              ],
            ),
      extensions: [
        for (var i = 0; i < extensions.length; i++)
          KbEmphasisPlacement.fromJson(
            asMap(extensions[i], '$path.extensions[$i]'),
            '$path.extensions[$i]',
          ),
      ],
      id: stringAt(json, 'id', path),
      split: stringAt(json, 'split', path),
      daysPerWeek: intAt(json, 'daysPerWeek', path),
      goals: stringsAt(json, 'goals', path),
      experience: stringsOrEmpty(json, 'experience', path),
      defaultSchedule: {
        for (final e in schedule.entries)
          e.key: asString(e.value, '$path.defaultSchedule.${e.key}'),
      },
      sessions: [
        for (var i = 0; i < sessions.length; i++)
          KbSession.fromJson(
            asMap(sessions[i], '$path.sessions[$i]'),
            '$path.sessions[$i]',
          ),
      ],
    );
  }

  final String id;
  final String split;
  final int daysPerWeek;
  final List<String> goals;

  /// Livelli di esperienza del profilo a cui vale il template; vuota = tutti.
  final List<String> experience;
  final Map<String, String> defaultSchedule;
  final List<KbSession> sessions;

  /// Slot da aggiungere, in ordine di priorità, quando la seduta ha ancora
  /// tempo e il muscolo ha ancora posto (`extendToDuration`). Stesso formato
  /// dei posti di un'enfasi: la seduta e lo slot.
  final List<KbEmphasisPlacement> extensions;

  /// Coppie di slot che diventano un superset quando le sedute sono corte
  /// (`shortSupersets`, `P-SUPERSET-SHORT`); null = nessuna.
  final KbShortSupersets? shortSupersets;
}

/// Superset delle sedute corte (`shortSupersets` del template,
/// `P-SUPERSET-SHORT`): con sedute fino a [upToDurationMin] minuti, in ogni
/// seduta di [pairs] i due blocchi singoli con i due pattern diventano un
/// superset.
class KbShortSupersets {
  const KbShortSupersets({required this.upToDurationMin, required this.pairs});

  final int upToDurationMin;
  final List<ShortPair> pairs;
}

/// Coppia di pattern di una seduta che nelle sedute corte va in superset, se
/// il profilo ha una delle attrezzature di `ifEquipment` (vuoto = sempre) e
/// nessuna di `unlessEquipment`.
typedef ShortPair = ({
  String session,
  List<String> patterns,
  Set<String> ifEquipment,
  Set<String> unlessEquipment,
});

Set<String> _setOf(Object? json, String key) {
  final v = json is Map ? json[key] : null;
  return v is List ? {for (final e in v) '$e'} : const {};
}

/// Un rematore di troppo diventa un pullover quando non c'è una tirata
/// dall'alto (`latWork` di `parameters/belowBand`, `P-LAT-WITHOUT-PULLDOWN`).
class KbLatWork {
  const KbLatWork({
    required this.from,
    required this.without,
    required this.minSessions,
    required this.pattern,
    required this.role,
    required this.maxSets,
    required this.maxShortfall,
    required this.candidates,
  });

  /// Pattern dell'esercizio che lascia il posto.
  final String from;

  /// Pattern che rendono inutile lo scambio.
  final Set<String> without;

  /// Sedute con [from] da cui vale lo scambio.
  final int minSessions;

  /// Pattern, ruolo e serie massime dell'esercizio che entra.
  final String pattern;
  final String role;
  final int maxSets;

  /// Serie in più che possono mancare alla fascia, in tutto, dopo lo scambio.
  final double maxShortfall;

  /// Esercizi che entrano, in ordine.
  final List<String> candidates;
}

/// Un rematore che diventa una tirata dall'alto quando la settimana ne ha poche
/// (`verticalPull` di `parameters/belowBand`, `P-VERTICAL-PULL-TWICE`).
class KbVerticalPull {
  const KbVerticalPull({
    required this.from,
    required this.pattern,
    required this.counts,
    required this.minWeekSessions,
    required this.minSets,
    required this.minSessions,
    required this.orIsolationOf,
    required this.candidates,
  });

  /// Pattern dell'esercizio che lascia il posto e di quello che entra.
  final String from;
  final String pattern;

  /// Pattern che contano come tirata per il gran dorsale.
  final Set<String> counts;

  /// Sedute della settimana e serie di [from] da cui vale lo scambio.
  final int minWeekSessions;
  final int minSets;

  /// Sedute con una tirata di [counts] che bastano.
  final int minSessions;

  /// Muscoli il cui isolamento lascia il posto se nessun rematore può.
  final Set<String> orIsolationOf;

  /// Esercizi che entrano, in ordine.
  final List<String> candidates;
}

/// Una spinta con un'altra inclinazione al posto di una delle tante uguali
/// (`pressAngle` di `parameters/exerciseChoice`, `P-CHEST-ANGLES`).
class KbPressAngle {
  const KbPressAngle({
    required this.pattern,
    required this.minExercises,
    required this.experiences,
    required this.goals,
    required this.enough,
    required this.candidates,
    required this.mates,
  });

  /// Pattern delle spinte e quante diverse ne servono perché valga la regola.
  final String pattern;
  final int minExercises;

  /// Livelli e obiettivi a cui si applica.
  final Set<String> experiences;
  final Set<String> goals;

  /// Esercizi che bastano da soli: con uno di questi nella settimana non cambia
  /// nulla.
  final Set<String> enough;

  /// Esercizi che entrano, in ordine.
  final List<String> candidates;

  /// Esercizi che prendono il posto del compagno di superset quando il suo non
  /// si fa sulla panca inclinata.
  final List<String> mates;
}

/// Pattern di spinta e di tirata, il muscolo che dice chi è indietro e quante
/// serie di spinta per ogni serie di tirata sono troppe (`P-PUSH-PULL`).
class KbPushPull {
  const KbPushPull({
    required this.maxRatio,
    required this.push,
    required this.pull,
    required this.pushMuscle,
    required this.pullMuscle,
  });

  final double maxRatio;
  final Set<String> push;
  final Set<String> pull;
  final String pushMuscle;
  final String pullMuscle;
}

/// Posto di un'enfasi (o di un'estensione) in un template: la seduta e lo
/// slot da aggiungere in coda.
class KbEmphasisPlacement {
  const KbEmphasisPlacement({
    required this.session,
    required this.slot,
    this.allowRepeatPattern = false,
    this.onlyBelowCap = false,
    this.fillToMinimum,
  });

  factory KbEmphasisPlacement.fromJson(Map<String, Object?> json, String path) {
    final fill = json['fillToMinimum'] == null
        ? null
        : mapAt(json, 'fillToMinimum', path);
    final fpath = '$path.fillToMinimum';
    return KbEmphasisPlacement(
      session: stringAt(json, 'session', path),
      slot: KbSlot.fromJson(mapAt(json, 'slot', path), '$path.slot'),
      allowRepeatPattern: boolOr(json, 'allowRepeatPattern', path, false),
      onlyBelowCap: boolOr(json, 'onlyBelowCap', path, false),
      fillToMinimum: fill == null
          ? null
          : KbFillToMinimum(
              fromDurationMin: intAt(fill, 'fromDurationMin', fpath),
              sets: fill['sets'] == null ? null : intAt(fill, 'sets', fpath),
              minSessions: fill['minSessions'] == null
                  ? 0
                  : intAt(fill, 'minSessions', fpath),
            ),
    );
  }

  final String session;
  final KbSlot slot;

  /// Solo per le estensioni: entra anche se la seduta ha già il pattern dello
  /// slot, con un esercizio diverso (`P-EXTEND-REPEAT-PATTERN`).
  final bool allowRepeatPattern;

  /// Solo per l'enfasi: il posto vale finché il muscolo dell'esercizio, con le
  /// serie minime in più, resta entro il tetto della fascia (`P-VOL-BAND-CAP`).
  final bool onlyBelowCap;

  /// Solo per le estensioni: estensione garantita finché il suo muscolo è
  /// sotto il minimo della fascia (`P-SIDE-DELTS-FLOOR`); null = normale.
  final KbFillToMinimum? fillToMinimum;
}

/// Estensione garantita (`fillToMinimum`): da [fromDurationMin] minuti in su
/// entra prima delle altre, anche prendendo serie ai muscoli piccoli della
/// seduta, finché il suo muscolo primario è sotto il minimo della fascia o
/// la settimana ha meno di [minSessions] esercizi del suo pattern con [sets]
/// serie (null = quelle del ruolo).
class KbFillToMinimum {
  const KbFillToMinimum({
    required this.fromDurationMin,
    this.sets,
    this.minSessions = 0,
  });

  final int fromDurationMin;
  final int? sets;
  final int minSessions;
}

/// Lavoro mirato su un distretto (`emphasis` del profilo): per id di template
/// i posti, nell'ordine della KB. Un template senza voce non cambia.
class KbEmphasis {
  const KbEmphasis({
    required this.id,
    required this.muscles,
    required this.placements,
  });

  factory KbEmphasis.fromJson(Map<String, Object?> json, String path) {
    final raw = mapAt(json, 'placements', path);
    final placements = <String, List<KbEmphasisPlacement>>{};
    for (final e in raw.entries) {
      final tpath = '$path.placements.${e.key}';
      final list = asList(e.value, tpath);
      placements[e.key] = [
        for (var i = 0; i < list.length; i++)
          KbEmphasisPlacement.fromJson(
            asMap(list[i], '$tpath[$i]'),
            '$tpath[$i]',
          ),
      ];
    }
    return KbEmphasis(
      id: stringAt(json, 'id', path),
      muscles: stringsAt(json, 'muscles', path),
      placements: placements,
    );
  }

  final String id;

  /// Muscoli del distretto.
  final List<String> muscles;

  /// Id di template -> posti.
  final Map<String, List<KbEmphasisPlacement>> placements;
}

/// Quando un esercizio di un ruolo ha il riscaldamento specifico.
enum KbWarmupMode {
  /// Sempre (esercizio principale).
  always,

  /// Solo per il primo esercizio multiarticolare di ogni pattern della seduta.
  firstCompoundOfPattern,

  /// Mai.
  never,
}

KbWarmupMode _warmupModeOf(Object? v, String path) {
  if (v == null) return KbWarmupMode.never;
  if (v is bool) return v ? KbWarmupMode.always : KbWarmupMode.never;
  if (v is String) {
    for (final m in KbWarmupMode.values) {
      if (m.name == v) return m;
    }
  }
  throw KbFormatException(
    '$path: atteso un booleano o uno tra '
    '${KbWarmupMode.values.map((m) => m.name).join(', ')}',
  );
}

/// Prescrizione di un ruolo: serie, ripetizioni e recuperi.
class KbRole {
  const KbRole({
    required this.sets,
    required this.repsMin,
    required this.repsMax,
    required this.restUpper,
    required this.restLower,
    required this.rirFollowsMesocycle,
    required this.warmupMode,
    this.optional = false,
    this.countsTowardDuration = true,
    this.ruleIds = const [],
    this.repsByMuscle = const {},
    this.repsRotation = const [],
    this.repsFloorByEquipment = const {},
    this.repsFloorByExperience = const {},
    this.repsByGoal = const {},
    this.perSideRest,
    this.maxRestByEquipment = const {},
  });

  /// Recupero massimo di un multiarticolare per attrezzo (`P-DUMBBELL-REST`):
  /// i manubri pesano meno del bilanciere. Vuota = quello del ruolo.
  final Map<String, int> maxRestByEquipment;

  /// Recupero massimo di un multiarticolare a un lato alla volta
  /// (`P-UNILATERAL-MAIN`): mentre lavora una gamba l'altra riposa. Nullo =
  /// quello del ruolo.
  final int? perSideRest;

  /// Lo stesso ruolo con altri recuperi.
  KbRole withRest(int upper, int lower) =>
      _copy(repsMin, repsMax, upper, lower);

  /// Lo stesso ruolo con le ripetizioni di [goal], se `repsByGoal` le dà.
  KbRole forGoal(String goal) {
    final reps = repsByGoal[goal];
    return reps == null
        ? this
        : _copy(reps.min, reps.max, restUpper, restLower);
  }

  /// Lo stesso ruolo con gli intervalli minimi per attrezzo del livello
  /// [experience], se `repsFloorByExperience` li dà.
  KbRole forExperience(String experience) {
    final floor = repsFloorByExperience[experience];
    return floor == null
        ? this
        : _copy(
            repsMin,
            repsMax,
            restUpper,
            restLower,
            floor: {...repsFloorByEquipment, ...floor},
          );
  }

  KbRole _copy(
    int min,
    int max,
    int upper,
    int lower, {
    Map<String, ({int min, int max})>? floor,
  }) => KbRole(
    sets: sets,
    repsMin: min,
    repsMax: max,
    restUpper: upper,
    restLower: lower,
    rirFollowsMesocycle: rirFollowsMesocycle,
    warmupMode: warmupMode,
    optional: optional,
    countsTowardDuration: countsTowardDuration,
    ruleIds: ruleIds,
    repsByMuscle: repsByMuscle,
    repsRotation: repsRotation,
    repsFloorByEquipment: floor ?? repsFloorByEquipment,
    repsFloorByExperience: repsFloorByExperience,
    repsByGoal: repsByGoal,
    perSideRest: perSideRest,
    maxRestByEquipment: maxRestByEquipment,
  );

  factory KbRole.fromJson(Map<String, Object?> json, String path) {
    final reps = mapAt(json, 'reps', path);
    final rest = mapAt(json, 'restSeconds', path);
    ({int min, int max}) range(Object? raw, String at) {
      final m = asMap(raw, at);
      return (min: intAt(m, 'min', at), max: intAt(m, 'max', at));
    }

    final byMuscle = mapOrEmpty(json, 'repsByMuscle', path);
    Map<String, ({int min, int max})> rangesOf(
      Map<String, Object?> raw,
      String at,
    ) => {for (final e in raw.entries) e.key: range(e.value, '$at.${e.key}')};
    Map<String, ({int min, int max})> ranges(String key) =>
        rangesOf(mapOrEmpty(json, key, path), '$path.$key');
    final rotation = json['repsRotation'] == null
        ? const <Object?>[]
        : listAt(json, 'repsRotation', path);
    return KbRole(
      sets: intAt(json, 'sets', path),
      repsMin: intAt(reps, 'min', '$path.reps'),
      repsMax: intAt(reps, 'max', '$path.reps'),
      restUpper: intAt(rest, 'upper', '$path.restSeconds'),
      restLower: intAt(rest, 'lower', '$path.restSeconds'),
      rirFollowsMesocycle: boolOr(json, 'rirFollowsMesocycle', path, false),
      warmupMode: _warmupModeOf(json['warmup'], '$path.warmup'),
      optional: boolOr(json, 'optional', path, false),
      countsTowardDuration: boolOr(json, 'countsTowardDuration', path, true),
      ruleIds: json.containsKey('rules')
          ? stringsAt(json, 'rules', path)
          : const [],
      repsByMuscle: {
        for (final e in byMuscle.entries)
          e.key: range(e.value, '$path.repsByMuscle.${e.key}'),
      },
      repsRotation: [
        for (var i = 0; i < rotation.length; i++)
          range(rotation[i], '$path.repsRotation[$i]'),
      ],
      repsFloorByEquipment: ranges('repsFloorByEquipment'),
      repsFloorByExperience: {
        for (final e in mapOrEmpty(json, 'repsFloorByExperience', path).entries)
          e.key: rangesOf(
            asMap(e.value, '$path.repsFloorByExperience.${e.key}'),
            '$path.repsFloorByExperience.${e.key}',
          ),
      },
      repsByGoal: ranges('repsByGoal'),
      perSideRest: json['perSideRestSeconds'] == null
          ? null
          : intAt(json, 'perSideRestSeconds', path),
      maxRestByEquipment: {
        for (final e in mapOrEmpty(json, 'maxRestByEquipment', path).keys)
          e: intAt(
            mapOrEmpty(json, 'maxRestByEquipment', path),
            e,
            '$path.maxRestByEquipment',
          ),
      },
    );
  }

  final int sets;
  final int repsMin;
  final int repsMax;
  final int restUpper;
  final int restLower;
  final bool rirFollowsMesocycle;
  final KbWarmupMode warmupMode;

  /// Gli esercizi di questo ruolo sono facoltativi (`optional` del piano 3.1).
  final bool optional;

  /// Le serie di questo ruolo contano nella durata stimata della seduta. Il
  /// finisher facoltativo (`P-CORE-FINISHER`) non conta: non toglie tempo agli
  /// altri esercizi e non entra in `estimatedDurationMin`.
  final bool countsTowardDuration;

  /// Serie che contano nella durata stimata.
  int get timedSets => countsTowardDuration ? sets : 0;

  /// Regole che il piano aggiunge agli esercizi di questo ruolo.
  final List<String> ruleIds;

  /// Ripetizioni per muscolo primario dell'esercizio, al posto di quelle del
  /// ruolo (`P-REPS-BY-MUSCLE`); vuota = quelle del ruolo per tutti.
  final Map<String, ({int min, int max})> repsByMuscle;

  /// Fasce che gli isolamenti senza [repsByMuscle] alternano nella settimana
  /// (`P-REPS-ROTATION`); vuota = quelle del ruolo.
  final List<({int min, int max})> repsRotation;

  /// Intervallo che prende il posto di quello del ruolo, o dello slot, quando
  /// scende sotto il suo minimo o ci sta dentro ma è più stretto, per attrezzo
  /// dell'esercizio (i manubri, `P-DUMBBELL-REPS`); vuota = nessun minimo.
  final Map<String, ({int min, int max})> repsFloorByEquipment;

  /// Come [repsFloorByEquipment], per livello di esperienza.
  final Map<String, Map<String, ({int min, int max})>> repsFloorByExperience;

  /// Ripetizioni del ruolo per un obiettivo del profilo che condivide la
  /// prescrizione (`repsByGoal`, `P-BOTH-HEAVY`); vuota = le stesse per tutti.
  final Map<String, ({int min, int max})> repsByGoal;
}

/// Tempi della stima per esercizio della durata (`timeBudget.perExercise`).
class KbTimeModel {
  const KbTimeModel({
    required this.setSeconds,
    required this.warmupSeconds,
    required this.changeoverSeconds,
    this.repSeconds = 0,
  });

  factory KbTimeModel.fromJson(Map<String, Object?> json, String path) =>
      KbTimeModel(
        setSeconds: intAt(json, 'setSeconds', path),
        warmupSeconds: intAt(json, 'warmupSeconds', path),
        changeoverSeconds: intAt(json, 'changeoverSeconds', path),
        repSeconds: json['repSeconds'] == null
            ? 0
            : intAt(json, 'repSeconds', path),
      );

  /// Parte fissa dell'esecuzione di una serie di lavoro (prendere e posare il
  /// carico, mettersi in posizione).
  final int setSeconds;

  /// Secondi per ripetizione: l'esecuzione di una serie è [setSeconds] più
  /// [repSeconds] per la media delle ripetizioni prescritte (0 = non conta).
  final int repSeconds;

  /// Esecuzione di una serie con le ripetizioni da [repsMin] a [repsMax]; con
  /// [perSide] le ripetizioni si fanno due volte, una per lato.
  int executionSeconds(int repsMin, int repsMax, {bool perSide = false}) {
    final reps = repSeconds * (repsMin + repsMax) ~/ 2;
    return setSeconds + (perSide ? reps + reps : reps);
  }

  /// Serie di riscaldamento di un esercizio che le fa.
  final int warmupSeconds;

  /// Passaggio da un esercizio al successivo (attrezzo, carico, posizione).
  final int changeoverSeconds;
}

// Nome del ruolo degli isolamenti nelle prescrizioni (formato della KB).
const String _roleAccessory = 'accessory';

/// Prescrizione per obiettivo.
class KbPrescription {
  const KbPrescription({
    required this.id,
    required this.appliesTo,
    required this.roles,
    required this.supersetRestSeconds,
    required this.minutesPerSet,
    this.perExercise,
    this.minSetsPerExercise,
    this.minSetsMain,
    this.heavySetShare,
    this.minShareWithoutBarbell,
    this.experience = const [],
    this.techniqueMinutes = const {},
    this.backOffSets,
    this.rampRoles = const {},
    this.rampSets,
    this.compoundSupersetRestSeconds,
    this.uniqueCompoundsInWeek = false,
    this.shortRest,
    this.supersetRestShort,
    this.heavyFirst = false,
  });

  factory KbPrescription.fromJson(Map<String, Object?> json, String path) {
    final roles = mapAt(json, 'roles', path);
    final budget = mapAt(json, 'timeBudget', path);
    final techniques = mapOrEmpty(
      budget,
      'techniqueMinutes',
      '$path.timeBudget',
    );
    final backOff = json['backOffSets'] == null
        ? null
        : mapAt(json, 'backOffSets', path);
    final bpath = '$path.backOffSets';
    final short = json['shortRest'] == null
        ? null
        : mapAt(json, 'shortRest', path);
    final prescription = KbPrescription(
      shortRest: short == null
          ? null
          : (
              accessory: intAt(short, 'accessorySeconds', '$path.shortRest'),
              superset: intAt(short, 'supersetSeconds', '$path.shortRest'),
            ),
      backOffSets: backOff == null
          ? null
          : KbBackOffSets(
              secondaryPatterns: stringsOrEmpty(
                backOff,
                'secondaryPatterns',
                bpath,
              ),
              secondaryMaxSets: backOff['secondaryMaxSets'] == null
                  ? null
                  : intAt(backOff, 'secondaryMaxSets', bpath),
              maxSets: intAt(backOff, 'maxSets', bpath),
              roles: stringsAt(backOff, 'roles', bpath),
              patterns: stringsOrEmpty(backOff, 'patterns', bpath),
              extraPatterns: stringsOrEmpty(backOff, 'extraPatterns', bpath),
              twicePatterns: stringsOrEmpty(backOff, 'twicePatterns', bpath),
            ),
      rampRoles: stringsOrEmpty(json, 'rampRoles', path).toSet(),
      rampSets: json['rampSets'] == null ? null : intAt(json, 'rampSets', path),
      uniqueCompoundsInWeek: boolOr(json, 'uniqueCompoundsInWeek', path, false),
      heavyFirst: boolOr(json, 'heavyFirst', path, false),
      compoundSupersetRestSeconds: json['compoundSupersetRestSeconds'] == null
          ? null
          : intAt(json, 'compoundSupersetRestSeconds', path),
      id: stringAt(json, 'id', path),
      appliesTo: stringsAt(json, 'appliesTo', path),
      experience: stringsOrEmpty(json, 'experience', path),
      techniqueMinutes: {
        for (final k in techniques.keys)
          k: intAt(techniques, k, '$path.timeBudget.techniqueMinutes'),
      },
      roles: {
        for (final e in roles.entries)
          e.key: KbRole.fromJson(
            asMap(e.value, '$path.roles.${e.key}'),
            '$path.roles.${e.key}',
          ),
      },
      supersetRestSeconds: intAt(json, 'supersetRestSeconds', path),
      minutesPerSet: budget['minutesPerSet'] == null
          ? null
          : intAt(budget, 'minutesPerSet', '$path.timeBudget'),
      heavySetShare: json['heavySetShare'] == null
          ? null
          : (
              repsMax: intAt(
                mapAt(json, 'heavySetShare', path),
                'repsMax',
                '$path.heavySetShare',
              ),
              minShare: doubleOrNull(
                mapAt(json, 'heavySetShare', path),
                'minShare',
                '$path.heavySetShare',
              )!,
            ),
      minShareWithoutBarbell: json['heavySetShare'] == null
          ? null
          : doubleOrNull(
              mapAt(json, 'heavySetShare', path),
              'minShareWithoutBarbell',
              '$path.heavySetShare',
            ),
      minSetsPerExercise: budget['minSetsPerExercise'] == null
          ? null
          : intAt(budget, 'minSetsPerExercise', '$path.timeBudget'),
      minSetsMain: budget['minSetsMain'] == null
          ? null
          : intAt(budget, 'minSetsMain', '$path.timeBudget'),
      perExercise: budget['perExercise'] == null
          ? null
          : KbTimeModel.fromJson(
              mapAt(budget, 'perExercise', '$path.timeBudget'),
              '$path.timeBudget.perExercise',
            ),
    );
    if (prescription.minutesPerSet == null &&
        prescription.perExercise == null) {
      throw KbFormatException(
        '$path.timeBudget: serve minutesPerSet o perExercise',
      );
    }
    return prescription;
  }

  final String id;
  final List<String> appliesTo;

  /// Livelli di esperienza a cui vale la prescrizione; vuota = tutti.
  final List<String> experience;
  final Map<String, KbRole> roles;
  final int supersetRestSeconds;

  /// Minuti per serie della stima piatta (`timeBudget.minutesPerSet`); null se
  /// la prescrizione ha la stima per esercizio.
  final int? minutesPerSet;

  /// Stima per esercizio (`timeBudget.perExercise`, `P-TIME-ESTIMATE`); null =
  /// stima piatta con [minutesPerSet].
  final KbTimeModel? perExercise;

  /// Serie minime di un esercizio quando la seduta si accorcia o cede serie
  /// all'enfasi (`timeBudget.minSetsPerExercise`, `P-SETS-MIN-2`); null = gli
  /// esercizi non perdono serie.
  final int? minSetsPerExercise;

  /// Serie fino a cui scende un esercizio principale quando la seduta è troppo
  /// lunga e l'alternativa sarebbe togliere un esercizio intero
  /// (`timeBudget.minSetsMain`, `P-TIME-TRIM`); nullo = i principali restano
  /// interi.
  final int? minSetsMain;

  /// Quota minima di serie pesanti della settimana (`heavySetShare`,
  /// `P-STRENGTH-REP-ZONE`): una serie è pesante se il massimo delle sue
  /// ripetizioni non supera `repsMax`. Nulla = nessuna quota.
  final ({int repsMax, double minShare})? heavySetShare;

  /// `heavySetShare.minShareWithoutBarbell`; nullo = la stessa quota.
  final double? minShareWithoutBarbell;

  /// Minuti in più per la tecnica dell'ultima serie di un esercizio, per
  /// valore di `lastSet` (`timeBudget.techniqueMinutes`); vuota se assente.
  final Map<String, int> techniqueMinutes;

  /// Serie di back-off delle alzate principali (`backOffSets`,
  /// `P-STRENGTH-BACKOFF`); null = nessuna.
  final KbBackOffSets? backOffSets;

  /// Ruoli che possono ricevere le serie in più della rampa del volume
  /// (`rampRoles`, `P-VOL-RAMP`); vuoto = nessuna rampa.
  final Set<String> rampRoles;

  /// Serie in più di uno slot con la rampa (`rampSets`); null = nessuna.
  final int? rampSets;

  /// Recupero, in secondi, di un superset di soli slot `secondary`
  /// (`compoundSupersetRestSeconds`): al posto di [supersetRestSeconds] quando
  /// il blocco accoppia multiarticolari; null = vale [supersetRestSeconds].
  final int? compoundSupersetRestSeconds;

  /// Recuperi più corti di isolamenti e superset con un isolamento
  /// (`shortRest`, `P-REST-SHORT`), per i piani in cui altrimenti un muscolo
  /// resta sotto il minimo; null = mai.
  final ({int accessory, int superset})? shortRest;

  /// Recupero dei superset con un isolamento quando valgono i recuperi corti
  /// (vedi [withShortRest]); null = quelli di sempre.
  final int? supersetRestShort;

  /// La stessa prescrizione con i recuperi di [shortRest]; null se la KB non
  /// li dà.
  KbPrescription? withShortRest() {
    final short = shortRest;
    if (short == null) return null;
    int least(int a, int b) => a < b ? a : b;
    return _with({
      for (final e in roles.entries)
        e.key: e.key == _roleAccessory
            ? e.value.withRest(
                least(e.value.restUpper, short.accessory),
                least(e.value.restLower, short.accessory),
              )
            : e.value,
    }, supersetRestShort: least(supersetRestSeconds, short.superset));
  }

  /// La stessa prescrizione con le ripetizioni di [goal] (`repsByGoal` dei
  /// ruoli, `P-BOTH-HEAVY`).
  KbPrescription forGoal(String goal) =>
      roles.values.every((r) => !r.repsByGoal.containsKey(goal))
      ? this
      : _with({for (final e in roles.entries) e.key: e.value.forGoal(goal)});

  /// La stessa prescrizione con gli intervalli minimi per attrezzo del livello
  /// [experience] (`repsFloorByExperience` dei ruoli, `P-DUMBBELL-REPS`).
  KbPrescription forExperience(String experience) =>
      roles.values.every(
        (r) => !r.repsFloorByExperience.containsKey(experience),
      )
      ? this
      : _with({
          for (final e in roles.entries)
            e.key: e.value.forExperience(experience),
        });

  /// La stessa con la quota di serie pesanti di chi non ha un bilanciere
  /// (`heavySetShare.minShareWithoutBarbell`, `P-STRENGTH-REP-ZONE`): lo squat
  /// con i manubri resta a 8-12 ripetizioni.
  KbPrescription forEquipment(Set<String> equipment) {
    final own = minShareWithoutBarbell;
    final share = heavySetShare;
    return own == null || share == null || equipment.contains('barbell')
        ? this
        : _with(roles, share: (repsMax: share.repsMax, minShare: own));
  }

  KbPrescription _with(
    Map<String, KbRole> roles, {
    int? supersetRestShort,
    ({int repsMax, double minShare})? share,
  }) => KbPrescription(
    id: id,
    appliesTo: appliesTo,
    experience: experience,
    roles: roles,
    supersetRestSeconds: supersetRestSeconds,
    minutesPerSet: minutesPerSet,
    perExercise: perExercise,
    minSetsPerExercise: minSetsPerExercise,
    minSetsMain: minSetsMain,
    heavySetShare: share ?? heavySetShare,
    minShareWithoutBarbell: minShareWithoutBarbell,
    techniqueMinutes: techniqueMinutes,
    backOffSets: backOffSets,
    rampRoles: rampRoles,
    rampSets: rampSets,
    compoundSupersetRestSeconds: compoundSupersetRestSeconds,
    uniqueCompoundsInWeek: uniqueCompoundsInWeek,
    shortRest: shortRest,
    heavyFirst: heavyFirst,
    supersetRestShort: supersetRestShort,
  );

  /// Vero se un multiarticolare non torna in due slot multiarticolari della
  /// settimana finché c'è un equivalente (`uniqueCompoundsInWeek`,
  /// `P-WEEK-VARIATION`); falso se assente.
  final bool uniqueCompoundsInWeek;

  /// Vero se la seduta si apre con la sua alzata pesante (`heavyFirst`,
  /// `P-STRENGTH-ORDER`); falso se assente.
  final bool heavyFirst;
}

/// Serie in più alle alzate principali quando la seduta ha tempo
/// (`backOffSets` della prescrizione, `P-STRENGTH-BACKOFF`).
class KbBackOffSets {
  const KbBackOffSets({
    required this.maxSets,
    required this.roles,
    this.patterns = const [],
    this.extraPatterns = const [],
    this.twicePatterns = const [],
    this.secondaryMaxSets,
    this.secondaryPatterns = const [],
  });

  final int maxSets;
  final List<String> roles;
  final List<String> patterns;

  /// Pattern che ricevono le serie in più senza essere alzate principali (i
  /// rematori): il taglio per la durata li può togliere.
  final List<String> extraPatterns;

  /// Pattern che restano in due sedute a settimana finché c'è altro da togliere
  /// per la durata, dal più importante (`P-STRENGTH-EXPOSURE`).
  final List<String> twicePatterns;

  /// Serie a cui arrivano anche gli altri multiarticolari pesanti e, per i
  /// complementari, il ritorno alle serie del ruolo, quando dopo tutto il resto
  /// la seduta ha ancora tempo (`P-STRENGTH-TIME`); nulla = mai.
  final int? secondaryMaxSets;

  /// Pattern degli altri multiarticolari pesanti che crescono fino a
  /// [secondaryMaxSets].
  final List<String> secondaryPatterns;
}

/// Gruppo del blocco `parameters` del contratto (o il mesociclo).
class KbParameterGroup {
  const KbParameterGroup({
    required this.group,
    required this.target,
    required this.ruleId,
    required this.values,
    required this.provisional,
    required this.principles,
    required this.engineConstraints,
  });

  factory KbParameterGroup.fromJson(Map<String, Object?> json, String path) {
    return KbParameterGroup(
      group: stringAt(json, 'group', path),
      target: stringAt(json, 'target', path),
      ruleId: stringOrNull(json, 'ruleId', path),
      values: mapAt(json, 'values', path),
      provisional: boolAt(json, 'provisional', path),
      principles: stringsOrEmpty(json, 'principles', path),
      engineConstraints: mapOrEmpty(json, 'engineConstraints', path),
    );
  }

  final String group;
  final String target;
  final String? ruleId;
  final Map<String, Object?> values;
  final bool provisional;
  final List<String> principles;
  final Map<String, Object?> engineConstraints;
}

/// Testo del «Perché?» per una regola.
class KbRationale {
  const KbRationale({
    required this.ruleId,
    required this.key,
    required this.level,
    required this.textIt,
    required this.textEn,
    required this.exampleValues,
    required this.sourcesFrom,
    required this.principles,
    required this.everyExercise,
    this.inPlan = true,
  });

  factory KbRationale.fromJson(Map<String, Object?> json, String path) {
    final text = mapAt(json, 'text', path);
    return KbRationale(
      ruleId: stringAt(json, 'ruleId', path),
      key: stringAt(json, 'key', path),
      level: stringOrNull(json, 'level', path) ?? 'set',
      textIt: stringAt(text, 'it', '$path.text'),
      textEn: stringAt(text, 'en', '$path.text'),
      exampleValues: mapOrEmpty(json, 'exampleValues', path),
      sourcesFrom: stringOrNull(json, 'sourcesFrom', path),
      principles: stringsOrEmpty(json, 'principles', path),
      everyExercise: boolOr(json, 'everyExercise', path, false),
      inPlan: (stringOrNull(json, 'scope', path) ?? 'plan') != 'suggestion',
    );
  }

  /// Falso per le motivazioni di `scope: suggestion`, che usa solo
  /// `suggestEmphasis` e non entrano mai in un piano.
  final bool inPlan;

  final String ruleId;
  final String key;
  final String level;
  final String textIt;
  final String textEn;
  final Map<String, Object?> exampleValues;
  final String? sourcesFrom;
  final List<String> principles;
  final bool everyExercise;
}

/// Riferimento di un principio a una fonte.
class KbSourceRef {
  const KbSourceRef({
    required this.id,
    required this.pages,
    required this.access,
  });

  factory KbSourceRef.fromJson(Map<String, Object?> json, String path) {
    final pages = json['pages'];
    return KbSourceRef(
      id: stringAt(json, 'id', path),
      pages: pages == null
          ? const []
          : [
              for (final p in asList(pages, '$path.pages'))
                p is num ? p.toString() : asString(p, '$path.pages'),
            ],
      access: stringOrNull(json, 'access', path),
    );
  }

  final String id;
  final List<String> pages;
  final String? access;
}

/// Principio: serve al «Perché?» per risalire alle fonti.
class KbPrinciple {
  const KbPrinciple({
    required this.id,
    required this.sources,
    required this.refs,
  });

  factory KbPrinciple.fromJson(Map<String, Object?> json, String path) {
    final raw = json['sources'] == null
        ? const <Object?>[]
        : listAt(json, 'sources', path);
    final refs = [
      for (var i = 0; i < raw.length; i++)
        KbSourceRef.fromJson(
          asMap(raw[i], '$path.sources[$i]'),
          '$path.sources[$i]',
        ),
    ];
    return KbPrinciple(
      id: stringAt(json, 'id', path),
      sources: [for (final r in refs) r.id],
      refs: refs,
    );
  }

  final String id;

  /// Identificativi delle fonti, nell'ordine del principio.
  final List<String> sources;

  /// Riferimenti completi (fonte, pagine, accesso).
  final List<KbSourceRef> refs;
}

/// Fonte bibliografica.
class KbSource {
  const KbSource({
    required this.id,
    required this.tier,
    required this.title,
    required this.reference,
    required this.url,
    required this.use,
    required this.type,
  });

  factory KbSource.fromJson(Map<String, Object?> json, String path) {
    return KbSource(
      id: stringAt(json, 'id', path),
      tier: intAt(json, 'tier', path),
      title: stringAt(json, 'title', path),
      reference: stringOrNull(json, 'reference', path) ?? '',
      url: stringOrNull(json, 'url', path),
      use: stringAt(json, 'use', path),
      type: stringAt(json, 'type', path),
    );
  }

  final String id;
  final int tier;
  final String title;
  final String reference;
  final String? url;
  final String use;
  final String type;
}
