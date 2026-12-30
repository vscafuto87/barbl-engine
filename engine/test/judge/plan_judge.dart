/// Giudice dei piani: legge un piano generato come lo leggerebbe un coach e
/// conta i difetti per criterio. Ogni criterio cita il principio della KB da
/// cui viene; le soglie vengono dalla KB (`parameters/belowBand` e i suoi
/// `engineConstraints`) o, dove la KB non ha un numero, sono scritte qui con
/// il principio accanto. Vedi `docs/giudice-dei-piani.md`.
library;

import 'package:barbl_engine/barbl_engine.dart';

import 'coach_checks.dart';
import 'coach_checks_next.dart';
import 'coach_checks_third.dart';
import 'plan_details.dart';

/// Quanto pesa un difetto: [error] non è mai accettabile (il test vuole zero),
/// [warning] è un compromesso che la baseline tiene fermo.
enum Severity { error, warning }

/// Parte della scheda a punti a cui appartiene un criterio.
enum Area { safety, volume, balance, recovery, structure, time, variety }

/// Un criterio del giudice: gravità, area del punteggio, punti tolti da ogni
/// difetto (se il difetto non dice i suoi) e cosa controlla.
class Criterion {
  const Criterion(this.area, this.points, this.about)
    : severity = Severity.warning;
  const Criterion.error(this.about)
    : severity = Severity.error,
      area = Area.safety,
      points = 100;

  final Severity severity;
  final Area area;
  final double points;
  final String about;
}

/// Un difetto trovato in un piano.
class Finding {
  const Finding(this.criterion, this.detail, [this.points]);

  /// Identificativo del criterio (chiave di [criteria]).
  final String criterion;

  /// Dove e perché, in poche parole.
  final String detail;

  /// Punti tolti alla sua area; nullo = quelli del criterio.
  final double? points;

  double get cost => points ?? criteria[criterion]!.points;

  @override
  String toString() => '$criterion: $detail';
}

/// Criteri del giudice, con il principio da cui vengono.
const Map<String, Criterion> criteria = {
  // Volume.
  'volume_below_band': Criterion(
    Area.volume,
    10,
    'P-VOL-MIN-10: un muscolo della fascia sotto il minimo nella settimana 1 '
    '(tutti gli obiettivi tranne la forza)',
  ),
  'muscle_neglected': Criterion(
    Area.volume,
    15,
    'P-VOL-MIN-10: un muscolo della fascia a meno di metà del minimo',
  ),
  'volume_over_cap': Criterion(
    Area.volume,
    10,
    'P-VOL-BAND-CAP: un muscolo sopra il tetto della fascia nella settimana '
    'più carica',
  ),
  'session_volume_over': Criterion(
    Area.volume,
    20,
    'P-VOL-SESSION-CAP: più serie frazionarie di quante ne rendono in una '
    'sola seduta per lo stesso muscolo (non per la forza)',
  ),
  'strength_session_volume': Criterion(
    Area.volume,
    15,
    'P-VOL-SESSION-CAP: con la forza, troppe serie frazionarie per lo stesso '
    'muscolo nella stessa seduta (quattro tirate di fila)',
  ),
  'strength_muscle_low': Criterion(
    Area.volume,
    20,
    'P-VOL-FLOOR: con la forza, un grande gruppo muscolare sotto le 4 serie '
    'frazionarie a settimana',
  ),
  'muscle_absent': Criterion(
    Area.volume,
    20,
    'P-VOL-MIN-10: un muscolo della fascia senza nessuna serie nella settimana',
  ),
  'priority_inversion': Criterion(
    Area.volume,
    20,
    'P-TIME-TRIM: un muscolo grande è sotto il minimo di almeno 2 serie mentre '
    'il piano dà lavoro diretto a trapezi, avambracci o adduttori, o più di 2 '
    'serie sopra il minimo a braccia o polpacci',
  ),
  // Equilibrio.
  'push_pull_imbalance': Criterion(
    Area.balance,
    40,
    'P-PATTERNS: serie di spinta e di tirata della settimana oltre 1,6 a 1, '
    'con il muscolo dalla parte debole che ha anche meno volume',
  ),
  'quad_ham_imbalance': Criterion(
    Area.balance,
    40,
    'P-PATTERNS: femorali a meno di metà dei quadricipiti, o il contrario',
  ),
  'pattern_missing': Criterion(
    Area.balance,
    40,
    'P-PATTERNS: la settimana non ha spinta e tirata orizzontali e verticali, '
    'uno squat o affondo e uno stacco',
  ),
  'frequency_below_2': Criterion(
    Area.balance,
    20,
    'P-FREQ-MIN-2: un grande gruppo muscolare allenato in meno di due sedute',
  ),
  'strength_frequency': Criterion(
    Area.balance,
    40,
    'P-FREQ-STR: con la forza e il bilanciere, spinta e squat pesanti in meno '
    'di due sedute o nessuno stacco pesante',
  ),
  'main_lift_behind': Criterion(
    Area.balance,
    10,
    'P-STRENGTH-BACKOFF: con la forza, un’alzata principale con meno serie del '
    'rematore della sua seduta o di una variante dello stesso schema',
  ),
  'strength_heavy_share': Criterion(
    Area.balance,
    30,
    'P-STRENGTH-REP-ZONE: quota di serie pesanti sotto quella della '
    'prescrizione',
  ),
  // Recupero.
  'lower_back_to_back': Criterion(
    Area.recovery,
    40,
    'P-RECOVERY-48H: lo stesso muscolo della parte bassa allenato con molte '
    'serie in due giorni di fila (calendario predefinito)',
  ),
  'upper_back_to_back': Criterion(
    Area.recovery,
    25,
    'P-RECOVERY-48H: petto, dorso o spalle con almeno 6 serie dirette in due '
    'giorni di fila (calendario predefinito)',
  ),
  'axial_session': Criterion(
    Area.recovery,
    30,
    'P-AXIAL-SESSION-CAP: più di 9 serie che caricano la zona lombare nella stessa '
    'seduta',
  ),
  'axial_back_to_back': Criterion(
    Area.recovery,
    25,
    'P-AXIAL-DAY-BEFORE: zona lombare caricata in due giorni di fila, almeno 3 '
    'serie ciascuno e 9 in tutto (calendario predefinito)',
  ),
  // Struttura.
  'isolation_before_compound': Criterion(
    Area.structure,
    25,
    'P-EXERCISE-ORDER: un isolamento prima di un multiarticolare che allena '
    'lo stesso muscolo come primario',
  ),
  'same_muscle_adjacent': Criterion(
    Area.structure,
    10,
    'P-ISOLATION-SPREAD: due isolamenti per lo stesso muscolo uno dopo l\'altro '
    'quando un altro esercizio della seduta li poteva separare',
  ),
  'pattern_overload': Criterion(
    Area.structure,
    15,
    'P-WEEK-VARIATION: tre o più esercizi dello stesso pattern nella seduta',
  ),
  'superset_far': Criterion(
    Area.structure,
    10,
    'P-SUPERSET-NEARBY: superset tra esercizi in posti diversi della palestra',
  ),
  'superset_grip': Criterion(
    Area.structure,
    10,
    'P-SUPERSET-TRIM: superset tra due esercizi limitati dalla presa',
  ),
  'superset_shared_muscle': Criterion(
    Area.structure,
    15,
    'P-SUPERSET-ANTAGONIST: il muscolo primario di un esercizio del superset '
    'lavora anche nell\'altro',
  ),
  'superset_awkward': Criterion(
    Area.structure,
    10,
    'P-SUPERSET-PRACTICAL: avambracci in superset, uno stacco in superset per '
    'chi comincia, o un multiarticolare a cavi, macchina o bilanciere con un '
    'isolamento dell\'altra metà del corpo',
  ),
  'near_duplicate_in_session': Criterion(
    Area.structure,
    15,
    'P-VARIANT-FAMILY: due esercizi quasi uguali nella stessa seduta',
  ),
  'secondary_first': Criterion(
    Area.structure,
    20,
    'P-SCHEDULE-A-FIRST: la settimana comincia dalla seduta B di una coppia '
    'A e B',
  ),
  'unregulated_load': Criterion(
    Area.structure,
    15,
    'P-LOAD-REGULATED: un esercizio a corpo libero senza carico regolabile (nordic, '
    'leg curl scivolato, sissy squat, piegamenti) quando la palestra ne offre uno con il carico '
    'per lo stesso schema',
  ),
  'superset_uneven': Criterion(
    Area.structure,
    5,
    'P-SUPERSET-FILL: le serie dei due esercizi differiscono di 2 o più',
  ),
  // Tempo.
  'session_underused': Criterion(
    Area.time,
    25,
    'P-TIME-EXTEND: meno di tre quarti del tempo scelto, con un muscolo sotto '
    'il minimo o con l\'obiettivo forza',
  ),
  'too_many_exercises': Criterion(
    Area.time,
    15,
    'P-SESSION-MAX-EXERCISES: più di 10 esercizi non facoltativi (9 per chi comincia)',
  ),
  'too_few_exercises': Criterion(
    Area.time,
    25,
    'P-TIME-TRIM: meno di 4 esercizi non facoltativi',
  ),
  // Varietà.
  'duplicate_in_week': Criterion(
    Area.variety,
    15,
    'P-WEEK-VARIATION: lo stesso esercizio in due sedute della settimana '
    '(fuori dagli slot di forza) con un equivalente libero',
  ),
  'beginner_uncommon': Criterion(
    Area.variety,
    10,
    'P-BEGINNER-FAMILIAR: variante poco comune per chi comincia quando la '
    'palestra offre quella comune',
  ),
  'no_alternatives': Criterion(
    Area.variety,
    8,
    '«Sostituisci» senza alternative per un esercizio non facoltativo',
  ),
  'alternative_off_target': Criterion(
    Area.variety,
    3,
    'un\'alternativa allena un altro muscolo primario',
  ),
  // Dal parere cieco del coach (`coach_checks.dart`).
  'strength_reps_too_low': Criterion(
    Area.structure,
    10,
    'P-DUMBBELL-REPS, P-STRENGTH-NOVICE: con la forza, un '
    'multiarticolare con manubri sotto le 6 ripetizioni (8 per chi comincia) '
    'o, per chi comincia, un\'alzata con carico sotto le 6',
  ),
  'heavy_not_first': Criterion(
    Area.structure,
    15,
    'P-STRENGTH-ORDER: con la forza, la seduta non si apre con la sua '
    'alzata pesante',
  ),
  'heavy_after_deadlift': Criterion(
    Area.recovery,
    20,
    'P-STRENGTH-ORDER: un\'altra alzata pesante per le gambe, a 5 ripetizioni '
    'o meno e 3 o più serie, dopo lo stacco pesante',
  ),
  'dumbbell_leg_curl': Criterion(
    Area.structure,
    15,
    'P-LEG-CURL-MACHINE: leg curl con il manubrio dove c\'è la macchina, o con '
    'una tecnica sull\'ultima serie',
  ),
  'floor_press_with_bench': Criterion(
    Area.structure,
    10,
    'P-FLOOR-PRESS-FALLBACK: floor press con manubri dove si può fare la panca '
    'con manubri',
  ),
  'hip_thrust_filler': Criterion(
    Area.structure,
    10,
    'P-HIP-THRUST-COMPOUND: hip thrust con il bilanciere con meno di 90 s di '
    'recupero, senza riscaldamento o dopo polpacci e alzate laterali',
  ),
  'superset_two_barbells': Criterion(
    Area.structure,
    15,
    'P-SUPERSET-ONE-BARBELL: superset tra due esercizi con il bilanciere',
  ),
  'good_morning_after_squat': Criterion(
    Area.recovery,
    10,
    'P-AXIAL-SESSION-CAP: good morning subito dopo lo squat pesante',
  ),
  'calves_session': Criterion(
    Area.volume,
    5,
    'P-VOL-SESSION-CAP: più di 6 serie di polpacci in un giorno',
  ),
  'side_delts_first': Criterion(
    Area.volume,
    15,
    'P-SMALL-YIELD: più serie ai deltoidi laterali che al più indietro '
    'tra petto, dorso e quadricipiti, quando questo è sotto la fascia',
  ),
  'calves_behind_delts': Criterion(
    Area.volume,
    5,
    'P-SMALL-YIELD: polpacci sotto la fascia e almeno 3 serie dietro ai '
    'deltoidi laterali',
  ),
  'beginner_not_repeated': Criterion(
    Area.variety,
    15,
    'P-BEGINNER-REPEAT: per chi comincia, uno schema multiarticolare in più '
    'sedute senza mai ripetere un esercizio',
  ),
  'beginner_too_many_different': Criterion(
    Area.variety,
    15,
    'P-BEGINNER-REPEAT: per chi comincia, più di 18 esercizi diversi a '
    'settimana (14 con due sedute)',
  ),
  'both_without_heavy': Criterion(
    Area.balance,
    15,
    'P-BOTH-HEAVY: «massa e forza» con il bilanciere e nessun multiarticolare '
    'sotto le 6 ripetizioni',
  ),
  // Il secondo parere di un coach (`coach_checks_next.dart`).
  'beginner_reps_low': Criterion(
    Area.structure,
    8,
    'P-STRENGTH-NOVICE: chi comincia sotto 6 ripetizioni, con qualunque obiettivo',
  ),
  'goblet_after_two_years': Criterion(
    Area.structure,
    10,
    'P-GOBLET-LIMIT: oltre i due anni, goblet squat con il bilanciere o le macchine a disposizione, o prima di un unilaterale con i manubri',
  ),
  'superset_two_places': Criterion(
    Area.structure,
    8,
    'P-SUPERSET-NEARBY: superset che occupa due stazioni, o una panca con due inclinazioni',
  ),
  'rear_delts_forgotten': Criterion(
    Area.balance,
    10,
    'P-REAR-DELTS: deltoidi posteriori a non più di 3,5 serie con i laterali ad almeno 7',
  ),
  'hinge_before_deadlift': Criterion(
    Area.recovery,
    20,
    'P-STRENGTH-HINGE-SPACING: stacco rumeno pesante nei due giorni prima dello stacco',
  ),
  'deadlift_after_squat': Criterion(
    Area.recovery,
    15,
    'P-AXIAL-SESSION-CAP: fuori dalla forza, stacco da terra dopo lo squat',
  ),
  'hip_thrust_station': Criterion(
    Area.structure,
    5,
    'P-HIP-THRUST-COMPOUND: hip thrust a macchina o multipower sotto i 90 s o senza riscaldamento',
  ),
  'hip_thrust_dumbbell': Criterion(
    Area.structure,
    10,
    'P-HIP-THRUST-COMPOUND: hip thrust con manubrio dove ci sono bilanciere o macchina',
  ),
  'dumbbell_reps': Criterion(
    Area.structure,
    8,
    'P-DUMBBELL-REPS: multiarticolare con manubri sotto 6 ripetizioni (8 per chi comincia) o con un intervallo più stretto di 4',
  ),
  'swap_light_first': Criterion(
    Area.structure,
    3,
    'P-SWAP-HEAVY: la prima alternativa di un’alzata a 3-5 è con i manubri',
  ),
  'calves_spread': Criterion(
    Area.recovery,
    5,
    'P-CALVES-SPREAD: polpacci in giorni consecutivi o in più di tre sedute',
  ),
  'side_delts_spread': Criterion(
    Area.recovery,
    5,
    'P-SIDE-DELTS-SPREAD: alzate laterali in due giorni consecutivi',
  ),
  'calves_once': Criterion(
    Area.balance,
    5,
    'P-FREQ-MIN-2: polpacci in meno di due sedute, da 60 minuti in su',
  ),
  'variants_not_repeated': Criterion(
    Area.variety,
    20,
    'P-ISOLATION-REPEAT: più di due famiglie di isolamenti cambiano variante nella settimana',
  ),
  'kickback_only': Criterion(
    Area.structure,
    10,
    'P-TRICEPS-KICKBACK: il kickback è l’unico isolamento dei tricipiti',
  ),
  'glutes_highest': Criterion(
    Area.balance,
    10,
    'P-GLUTES-CAP: senza enfasi, i glutei sono il muscolo con più serie',
  ),
  'strength_no_deadlift': Criterion(
    Area.balance,
    20,
    'P-STRENGTH-NOVICE: forza con il bilanciere senza stacco da terra',
  ),
  'bench_behind_press': Criterion(
    Area.balance,
    15,
    'P-STRENGTH-STRUCTURE: forza con meno serie di panca che di distensioni sopra la testa',
  ),
  'strength_time_unused': Criterion(
    Area.time,
    15,
    'P-STRENGTH-TIME: almeno 20 minuti liberi a seduta con un grande gruppo sotto 8 serie',
  ),
  'strength_press_light': Criterion(
    Area.structure,
    5,
    'P-STRENGTH-STRUCTURE: con il bilanciere, nessun military press nella forza',
  ),
  // Il terzo parere (`coach_checks_third.dart`).
  'goblet_only': Criterion(
    Area.structure,
    20,
    'P-GOBLET-LIMIT: tra sei mesi e due anni il goblet squat apre le gambe in ogni seduta',
  ),
  'goblet_with_barbell': Criterion(
    Area.structure,
    8,
    'P-GOBLET-LIMIT: goblet squat come primo lavoro per le gambe con il bilanciere a disposizione, dai sei mesi in su',
  ),
  'novice_strength_light': Criterion(
    Area.structure,
    20,
    'P-STRENGTH-NOVICE: forza con i manubri e tutte le alzate da 8 ripetizioni in su',
  ),
  'dumbbell_long_rest': Criterion(
    Area.time,
    5,
    'P-DUMBBELL-REST: con la forza, più di 180 secondi di recupero con i manubri',
  ),
  'strength_lift_once': Criterion(
    Area.balance,
    20,
    'P-STRENGTH-EXPOSURE: con la forza squat o stacco in meno di due sedute (meno di 4 serie con 2 giorni)',
  ),
  'no_direct_arms': Criterion(
    Area.volume,
    20,
    'P-ARMS-DIRECT: fuori dalla forza nessuna serie diretta per bicipiti o tricipiti',
  ),
  'minor_filler': Criterion(
    Area.volume,
    5,
    'P-FILL-LAST: trapezi, avambracci, abduttori o adduttori con un altro muscolo ancora sotto la fascia',
  ),
  'novice_volume': Criterion(
    Area.volume,
    5,
    'P-NOVICE-SESSION: chi comincia con più di 22 serie o di 7 esercizi in una seduta',
  ),
  'no_lat_work': Criterion(
    Area.balance,
    5,
    'P-LAT-WITHOUT-PULLDOWN: senza una tirata verticale il dorso ha solo rematori',
  ),
  'vertical_pull_once': Criterion(
    Area.balance,
    5,
    'P-VERTICAL-PULL-TWICE: una sola tirata verticale a settimana e almeno 7 serie di rematore, da 4 giorni in su',
  ),
  'no_incline': Criterion(
    Area.balance,
    5,
    'P-CHEST-ANGLES: dai sei mesi in su due o più spinte orizzontali e nessuna inclinata',
  ),
  'lateral_before_press': Criterion(
    Area.structure,
    5,
    'P-EXERCISE-ORDER: alzate laterali prima di una distensione sopra la testa',
  ),
  'superset_walking': Criterion(
    Area.structure,
    5,
    'P-SUPERSET-NEARBY: affondi camminati in superset con una stazione',
  ),
  'superset_reload': Criterion(
    Area.structure,
    5,
    'P-SUPERSET-ONE-BARBELL: due esercizi con lo stesso bilanciere o multipower, da ricaricare a ogni giro',
  ),
  // Errori: mai accettabili.
  'contract_invalid': Criterion.error('il piano non rispetta lo schema'),
  'duration_over': Criterion.error('la seduta stimata supera il tempo scelto'),
  'duration_mismatch': Criterion.error(
    'P-TIME-ESTIMATE: la durata scritta non è quella dei suoi blocchi',
  ),
  'duplicate_in_session': Criterion.error(
    'lo stesso esercizio due volte nella seduta',
  ),
  'equipment_missing': Criterion.error(
    'un esercizio o un\'alternativa chiede attrezzi che non ci sono',
  ),
  'excluded_used': Criterion.error(
    'P-EXCLUDED-EXERCISE: un esercizio escluso nel piano o tra le alternative',
  ),
  'kb_mismatch': Criterion.error(
    'muscoli, nome o attrezzo diversi da quelli della KB',
  ),
  'alternative_invalid': Criterion.error(
    'un\'alternativa è l\'esercizio stesso, è già nella seduta, è ripetuta o non '
    'regge le ripetizioni dello slot',
  ),
  'reps_unsuitable': Criterion.error(
    'P-REPS-FLOOR, P-HINGE-FLOOR: ripetizioni fuori da quelle che '
    'l\'esercizio regge',
  ),
  'sets_out_of_range': Criterion.error(
    'P-SETS-MIN-2: meno serie del minimo o più di 6 per esercizio',
  ),
  'unsafe_technique': Criterion.error(
    'P-ADV-FAILURE-LAST-SET: tecnica dell\'ultima serie su un esercizio che '
    'non la regge, o diversa dal cedimento in un superset',
  ),
  'warmup_missing': Criterion.error(
    'P-WARMUP-FIRST-COMPOUND: il primo multiarticolare della seduta senza '
    'riscaldamento',
  ),
  'rir_invalid': Criterion.error(
    'P-RIR-SEQUENCE: RIR che risale nelle settimane di carico, sotto il minimo '
    'del livello, o nessuno scarico alla fine',
  ),
  'schedule_invalid': Criterion.error(
    'il calendario non ha ogni seduta una volta, o non nei giorni scelti',
  ),
  'load_invalid': Criterion.error(
    'P-KNOWN-LOAD-RIR: carico iniziale nullo o negativo, sopra il massimale '
    'stimato, fuori dai manubri della palestra, o prova dove non si può fare',
  ),
  'rationale_invalid': Criterion.error(
    'una regola senza motivazione, un testo vuoto in una lingua o un '
    'segnaposto senza valore',
  ),
  'rationale_conflict': Criterion.error(
    'lo stesso esercizio dice che la seduta ha ancora tempo e che non c\'è '
    'posto per l\'enfasi',
  ),
  'superset_same_primary': Criterion.error(
    'P-SUPERSET-ANTAGONIST: superset tra due esercizi per lo stesso muscolo',
  ),
  'superset_main_strength': Criterion.error(
    'P-SUPERSET-COMPOUND: alzata principale in superset con la forza',
  ),
  'beginner_too_technical': Criterion.error(
    'P-BEGINNER-SIMPLER: esercizio impegnativo per chi comincia quando la '
    'palestra ne offre uno semplice per lo stesso schema',
  ),
  'emphasis_loss': Criterion.error(
    'P-EMPHASIS-NO-LOSS: un distretto scelto con meno serie che senza enfasi',
  ),
  'not_deterministic': Criterion.error(
    'lo stesso profilo dà due piani diversi',
  ),
};

/// Grandi gruppi muscolari per la frequenza (`P-FREQ-MIN-2`): quelli che i
/// template allenano come primari in più sedute.
const Set<String> majorMuscles = {
  'chest',
  'back',
  'quadriceps',
  'hamstrings',
  'glutes',
};

/// Muscoli della parte bassa per il recupero di 48-72 ore (`P-RECOVERY-48H`).
const Set<String> lowerMuscles = {'quadriceps', 'hamstrings', 'glutes'};

/// Serie frazionarie che contano come «allenato in quella seduta» per la
/// frequenza: tre serie da secondario (uno squat per i glutei) o due da
/// primario. Scelta
/// di lettura del giudice, non una regola del motore.
const double frequencyMinSets = 1.5;

/// Serie frazionarie oltre le quali un muscolo della parte bassa si considera
/// «allenato con molte serie» in una seduta per il recupero: un esercizio da
/// 3 serie come primario. Scelta di lettura del giudice.
const double recoveryHeavySets = 3;

/// Serie frazionarie per muscolo in una seduta oltre le quali le serie in più
/// non danno più un vantaggio rilevabile per l'ipertrofia (`P-VOL-SESSION-CAP`,
/// Remmert 2025: circa 11). Se la KB lo porta in `belowBand.engineConstraints.
/// sessionMaxPerMuscle` vale quello.
const double sessionCapFallback = 11;

/// Lo stesso tetto con la forza, dove le serie di back-off delle alzate
/// principali ne valgono una in più (`sessionMaxByGoal.strength`).
const double strengthSessionCapFallback = 12;

/// Coppie di pattern che coprono la settimana (`P-PATTERNS`): basta uno dei
/// pattern di ogni gruppo.
const Map<String, Set<String>> requiredPatterns = {
  'squat_or_lunge': {'squat', 'lunge'},
  'hinge': {'hinge'},
  'horizontal_push': {'horizontal_push'},
  'horizontal_pull': {'horizontal_pull'},
  'vertical_push': {'vertical_push'},
  'vertical_pull': {'vertical_pull'},
};

const List<String> _week = ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'];

/// Giudica [plan], generato per una palestra con [equipment] (valori del
/// profilo) e il livello [experience]. Gli esercizi chiave (`askLoad`) e i
/// piani di forza non contano tra i doppioni: tengono lo stesso esercizio di
/// proposito (`P-STRENGTH-SPECIFICITY`).
List<Finding> judgePlan(
  Map<String, Object?> plan,
  KnowledgeBase kb, {
  required Set<String> equipment,
  required String experience,
  Map<String, Object?>? profile,
}) {
  final findings = <Finding>[
    if (profile != null) ...judgeDetails(plan, kb, profile),
    if (profile != null) ...judgeAsCoach(plan, kb, profile),
    if (profile != null) ...judgeAsSecondCoach(plan, kb, profile),
    if (profile != null) ...judgeAsThirdCoach(plan, kb, profile),
  ];
  final chosenDays = ((profile?['weekdays'] as List?) ?? const []).isNotEmpty;
  final goal = plan['goal'] as String;
  // Un esercizio che la persona ha escluso, o che carica una zona da
  // proteggere, non è un'alternativa libera.
  final banned = {...(profile?['excludedExercises'] as List?) ?? const []};
  final avoidedLastCycle = {
    ...?((profile?['previousCycle'] as Map?)?['avoid'] as List?),
  };
  final areas = {...(profile?['protectedAreas'] as List?) ?? const []};
  bool feasible(KbExercise x) =>
      !banned.contains(x.id) &&
      !x.jointStress.any(areas.contains) &&
      equipment.containsAll(x.requires) &&
      !(experience == 'under_6_months' && x.technicalDemandHigh);
  final hypertrophy = goal != 'strength';
  final params = plan['parameters']! as Map<String, Object?>;
  final band = params['belowBand'] as Map<String, Object?>?;
  final excluded = {
    for (final m in (band?['excludedMuscles'] as List?) ?? const []) '$m',
  };
  final bandMax = (band?['bandMax'] as num?)?.toDouble();
  final rampFrom = ((params['volumeRamp'] as Map?)?['fromWeek'] as num?);
  final sessionCap = _sessionCap(kb);
  // I muscoli dell'enfasi, scelta della persona, vanno oltre il tetto per seduta
  // e oltre quello del livello, mai oltre il tetto più alto della KB.
  final chosen = {
    for (final id in (profile?['emphasis'] as List?) ?? const [])
      ...?kb.emphases[id]?.muscles,
  };
  final highest = kb.weeklyVolumeCapFor('over_2_years') ?? 0;

  final sessions = [
    for (final s in plan['sessions']! as List) s as Map<String, Object?>,
  ];
  final byId = {for (final s in sessions) s['id'] as String: s};

  // Volume settimanale (settimana 1 e settimana più carica con la rampa).
  final week1 = <String, double>{};
  final peak = <String, double>{};
  final perSession = <String, Map<String, double>>{};
  final patterns = <String>{};
  final seen = <String, String>{};
  final used = <String>{};
  final duplicates = <(String, String, String)>[];
  for (final s in sessions) {
    final sid = s['id'] as String;
    final vol = perSession[sid] = <String, double>{};
    final ordered = <Map<String, Object?>>[];
    for (final b in s['blocks']! as List) {
      for (final e in (b as Map)['exercises']! as List) {
        ordered.add(e as Map<String, Object?>);
      }
    }
    for (final e in ordered) {
      final id = e['exerciseId'] as String;
      final sets = (e['sets'] as num).toDouble();
      final ramp = rampFrom == null ? 0.0 : ((e['rampSets'] as num?) ?? 0);
      final muscles = [for (final m in e['muscles']! as List) '$m'];
      for (var i = 0; i < muscles.length; i++) {
        final w = i == 0 ? kb.primaryWeight : kb.secondaryWeight;
        week1[muscles[i]] = (week1[muscles[i]] ?? 0) + sets * w;
        peak[muscles[i]] = (peak[muscles[i]] ?? 0) + (sets + ramp) * w;
        vol[muscles[i]] = (vol[muscles[i]] ?? 0) + sets * w;
      }
      final ex = kb.exercises[id];
      if (ex != null) patterns.add(ex.pattern);
      used.add(id);
      if (e['optional'] != true) {
        final prev = seen[id];
        if (prev != null &&
            prev != sid &&
            hypertrophy &&
            // Chi comincia ripete i multiarticolari di proposito
            // (`P-BEGINNER-REPEAT`).
            !(experience == 'under_6_months' && (ex?.isCompound ?? false)) &&
            e['askLoad'] != true) {
          duplicates.add((id, prev, sid));
        }
        seen[id] ??= sid;
      }
    }

    // Doppioni quasi uguali nella seduta, e varianti rare per chi comincia.
    final here = [
      for (final e in ordered)
        if (e['optional'] != true) e['exerciseId'] as String,
    ];
    for (var i = 0; i < here.length; i++) {
      for (var j = i + 1; j < here.length; j++) {
        if (here[i] != here[j] && kb.sameFamily(here[i], here[j])) {
          findings.add(
            Finding(
              'near_duplicate_in_session',
              '$sid: ${here[i]} e ${here[j]}',
            ),
          );
        }
      }
      final x = kb.exercises[here[i]];
      if (experience == 'under_6_months' &&
          x != null &&
          kb.uncommonExercises.contains(x.id)) {
        final common = kb.exercises.values
            .where(
              (c) =>
                  c.pattern == x.pattern &&
                  c.primaryMuscle == x.primaryMuscle &&
                  !kb.uncommonExercises.contains(c.id) &&
                  !c.loadFallback &&
                  !here.contains(c.id) &&
                  !avoidedLastCycle.contains(c.id) &&
                  _proposed(kb).contains(c.id) &&
                  feasible(c),
            )
            .firstOrNull;
        if (common != null) {
          findings.add(
            Finding('beginner_uncommon', '$sid: ${x.id} (c\'è ${common.id})'),
          );
        }
      }
    }

    // Ordine: un isolamento prima di un multiarticolare con lo stesso primario.
    for (var i = 0; i < ordered.length; i++) {
      final a = kb.exercises[ordered[i]['exerciseId']];
      if (a == null || a.mechanics != 'isolation') continue;
      for (var j = i + 1; j < ordered.length; j++) {
        final b = kb.exercises[ordered[j]['exerciseId']];
        if (b == null || b.mechanics != 'compound') continue;
        if (b.primaryMuscle == a.primaryMuscle) {
          findings.add(
            Finding(
              'isolation_before_compound',
              '$sid: ${a.id} prima di ${b.id}',
            ),
          );
        }
      }
    }

    final most = hypertrophy ? sessionCap : _strengthSessionCap(kb);
    for (final m in vol.entries) {
      if (excluded.contains(m.key) || chosen.contains(m.key)) continue;
      if (m.value > most + 1e-9) {
        findings.add(
          Finding(
            hypertrophy ? 'session_volume_over' : 'strength_session_volume',
            '$sid: ${m.key} ${_fmt(m.value)} > ${_fmt(most)}',
          ),
        );
      }
    }
  }

  if (hypertrophy) {
    // Anche i muscoli che il piano non allena affatto (zero serie).
    final bandMuscles = week1.keys.toSet()
      ..addAll([for (final e in kb.exercises.values) e.primaryMuscle]);
    final bandCount = bandMuscles.where((m) => !excluded.contains(m)).length;
    for (final m in bandMuscles) {
      if (excluded.contains(m)) continue;
      final min = kb.weeklyVolumeMinFor(m, goal);
      final v = week1[m] ?? 0;
      if (min != null && v + 1e-9 < min) {
        final share = (min - v) / min;
        findings.add(
          Finding(
            'volume_below_band',
            '$m ${_fmt(v)} < ${_fmt(min)}',
            // Il deficit pesa in proporzione: tutti i muscoli a zero = 0 punti.
            100 * share / bandCount,
          ),
        );
        if (v <= 0) findings.add(Finding('muscle_absent', m));
        if (v < min / 2) {
          findings.add(
            Finding('muscle_neglected', '$m ${_fmt(v)} su ${_fmt(min)}'),
          );
        }
      }
    }
  }
  final strengthFloor = kb.weeklyVolumeFloor;
  if (!hypertrophy && strengthFloor != null) {
    for (final m in majorMuscles) {
      final v = week1[m] ?? 0;
      if (v + 1e-9 < strengthFloor) {
        findings.add(
          Finding(
            'strength_muscle_low',
            '$m ${_fmt(v)} < ${_fmt(strengthFloor)}',
          ),
        );
      }
    }
  }
  if (bandMax != null) {
    for (final m in peak.entries) {
      final top = chosen.contains(m.key) ? highest : bandMax;
      if (m.value > top + 1e-9) {
        findings.add(
          Finding(
            'volume_over_cap',
            '${m.key} ${_fmt(m.value)} > ${_fmt(top)}',
          ),
        );
      }
    }
  }

  for (final m in majorMuscles) {
    final n = perSession.values
        .where((v) => (v[m] ?? 0) >= frequencyMinSets - 1e-9)
        .length;
    if (n < 2) findings.add(Finding('frequency_below_2', '$m in $n sedute'));
  }

  // Un esercizio impegnativo (le trazioni alla sbarra) non si pretende da chi
  // comincia (`P-BEGINNER-SIMPLER`).
  bool suitable(KbExercise x) =>
      !(x.technicalDemandHigh && profile?['experience'] == 'under_6_months');
  final previous = profile?['previousCycle'] as Map?;
  final avoided = {...?(previous?['avoid'] as List?)};
  // Un doppione conta solo se c'era un sostituto fattibile non usato.
  for (final (id, a, b) in duplicates) {
    final ex = kb.exercises[id];
    final fresh = [
      for (final s in ex?.substitutes ?? const <String>[])
        if (kb.exercises[s] case final x?)
          // Un esercizio che nessun template propone arriva solo da
          // «Sostituisci» per scelta.
          if (_proposed(kb).contains(s) &&
              !used.contains(s) &&
              !avoided.contains(s) &&
              suitable(x) &&
              feasible(x) &&
              // Una riserva senza carico regolabile non vale chi ce l'ha
              // (`P-LOAD-REGULATED`).
              !(x.loadFallback && !ex!.loadFallback) &&
              !(experience == 'under_6_months' &&
                  kb.uncommonExercises.contains(s)) &&
              x.pattern == ex!.pattern &&
              x.primaryMuscle == ex.primaryMuscle)
            s,
    ];
    // Chi comincia ripete di proposito (`P-BEGINNER-REPEAT`).
    // Un isolamento ripetuto due volte a settimana va bene
    // (`P-ISOLATION-REPEAT`).
    if (fresh.isNotEmpty && ex!.isCompound && experience != 'under_6_months') {
      findings.add(
        Finding('duplicate_in_week', '$id in $a e $b (libero: ${fresh.first})'),
      );
    }
  }

  for (final req in requiredPatterns.entries) {
    final possible = kb.exercises.values.any(
      (x) => req.value.contains(x.pattern) && feasible(x) && suitable(x),
    );
    if (possible && patterns.intersection(req.value).isEmpty) {
      findings.add(Finding('pattern_missing', req.key));
    }
  }

  // Recupero: giorni consecutivi del calendario (la settimana si ripete).
  final byDay = <int, String>{};
  for (final d in plan['schedule']! as List) {
    final m = d as Map;
    byDay[_week.indexOf(m['day'] as String)] = m['sessionId'] as String;
  }
  // La seduta A viene prima della B.
  final dayOf = {for (final e in byDay.entries) e.value: e.key};
  for (final e in dayOf.entries) {
    if (!e.key.endsWith('_a')) continue;
    final b = '${e.key.substring(0, e.key.length - 1)}b';
    if ((dayOf[b] ?? 7) < e.value) {
      findings.add(Finding('secondary_first', '$b prima di ${e.key}'));
    }
  }
  // Con i giorni scelti dalla persona il recupero è suo: lo avvisa l'app.
  if (chosenDays) return findings;
  for (final e in byDay.entries) {
    final next = byDay[(e.key + 1) % 7];
    if (next == null || byId[next] == null) continue;
    final a = perSession[e.value]!;
    final b = perSession[next]!;
    for (final m in lowerMuscles) {
      if ((a[m] ?? 0) >= recoveryHeavySets &&
          (b[m] ?? 0) >= recoveryHeavySets) {
        findings.add(
          Finding(
            'lower_back_to_back',
            '$m: ${_week[e.key]} ${e.value} (${_fmt(a[m]!)}) e '
                '${_week[(e.key + 1) % 7]} $next (${_fmt(b[m]!)})',
          ),
        );
      }
    }
  }
  return findings;
}

final Map<KnowledgeBase, Set<String>> _proposedBy = {};

/// Esercizi candidati in almeno uno slot dei template.
Set<String> _proposed(KnowledgeBase kb) => _proposedBy.putIfAbsent(kb, () {
  final templates = kb.templates;
  return {
    for (final t in templates) ...[
      for (final s in t.sessions)
        for (final b in s.blocks)
          for (final slot in b.slots) ...slot.candidates,
      for (final e in t.extensions) ...e.slot.candidates,
    ],
  };
});

double _sessionCap(KnowledgeBase kb) {
  final v =
      kb.parameterGroups['belowBand']?.engineConstraints['sessionMaxPerMuscle'];
  return v is num ? v.toDouble() : sessionCapFallback;
}

double _strengthSessionCap(KnowledgeBase kb) {
  final v =
      kb.parameterGroups['belowBand']?.engineConstraints['sessionMaxByGoal'];
  final own = v is Map ? v['strength'] : null;
  return own is num ? own.toDouble() : strengthSessionCapFallback;
}

String _fmt(double v) =>
    v == v.roundToDouble() ? '${v.toInt()}' : v.toStringAsFixed(1);
