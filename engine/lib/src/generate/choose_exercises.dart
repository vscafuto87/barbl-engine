import '../contract/profile.dart';
import '../kb/knowledge_base.dart';
import '../kb/models.dart';
import 'prescribe.dart' show selectPrescription;
import 'result.dart';
import 'session_time.dart' show slotReps;

/// Slot con l'esercizio scelto.
class ChosenSlot {
  ChosenSlot(
    this.slot,
    this.exercise, {
    this.fromEmphasis = false,
    this.fromExtension = false,
    this.guaranteed = false,
    this.sets,
    this.rampSets,
    this.rules = const [],
    this.rotation = 0,
  });

  final KbSlot slot;
  final KbExercise exercise;

  /// Serie dello slot quando l'enfasi ne ha tolte per far posto al distretto
  /// scelto (`P-EMPHASIS-TRADE`); null = le serie del ruolo.
  final int? sets;

  /// Serie in più della rampa del volume (dalla settimana `fromWeek`, mai nello
  /// scarico); null = nessuna. Si somma a [sets] o alle serie del ruolo.
  final int? rampSets;

  /// Regole in più da citare nell'esercizio (per esempio `EMPHASIS-TRADE`).
  final List<String> rules;

  /// Lo stesso slot con [sets] serie.
  ChosenSlot withSets(int sets) => ChosenSlot(
    slot,
    exercise,
    fromEmphasis: fromEmphasis,
    fromExtension: fromExtension,
    guaranteed: guaranteed,
    sets: sets,
    rampSets: rampSets,
    rules: rules,
    rotation: rotation,
  );

  /// Lo stesso slot con un altro esercizio.
  /// [among]: lo slot che lo prevede, se non è questo.
  ChosenSlot withExercise(KbExercise exercise, {KbSlot? among}) => ChosenSlot(
    among ?? slot,
    exercise,
    fromEmphasis: fromEmphasis,
    fromExtension: fromExtension,
    guaranteed: guaranteed,
    sets: sets,
    rampSets: rampSets,
    rules: rules,
    rotation: rotation,
  );

  /// Lo stesso esercizio con la tecnica [lastSet] sull'ultima serie.
  ChosenSlot withLastSet(String? lastSet) => ChosenSlot(
    slot.withLastSet(lastSet),
    exercise,
    fromEmphasis: fromEmphasis,
    fromExtension: fromExtension,
    guaranteed: guaranteed,
    sets: sets,
    rampSets: rampSets,
    rules: rules,
    rotation: rotation,
  );

  /// Lo stesso slot con [rampSets] serie in più.
  ChosenSlot withRampSets(int rampSets) => ChosenSlot(
    slot,
    exercise,
    fromEmphasis: fromEmphasis,
    fromExtension: fromExtension,
    guaranteed: guaranteed,
    sets: sets,
    rampSets: rampSets,
    rules: rules,
    rotation: rotation,
  );

  /// Lo stesso slot senza le serie della rampa.
  ChosenSlot withoutRamp() => ChosenSlot(
    slot,
    exercise,
    fromEmphasis: fromEmphasis,
    fromExtension: fromExtension,
    guaranteed: guaranteed,
    sets: sets,
    rules: rules,
    rotation: rotation,
  );

  /// Volte che il muscolo primario dell'esercizio è già comparso in un
  /// isolamento delle sedute precedenti della settimana, per la rotazione delle
  /// ripetizioni (`P-REPS-ROTATION`); 0 per gli slot aggiunti dopo la scelta.
  final int rotation;

  /// Vero per gli slot aggiunti dall'enfasi del profilo.
  final bool fromEmphasis;

  /// Vero per gli slot aggiunti per usare il tempo che resta (estensioni).
  final bool fromExtension;

  /// Vero per le estensioni garantite (`fillToMinimum`, `P-SIDE-DELTS-FLOOR`):
  /// il taglio per la durata non le tocca.
  final bool guaranteed;
}

/// Blocco con gli esercizi scelti.
class ChosenBlock {
  ChosenBlock(this.type, this.label, this.slots);

  final String type;
  final String? label;
  final List<ChosenSlot> slots;
}

/// Seduta con gli esercizi scelti.
class ChosenSession {
  ChosenSession(this.session, this.blocks);

  final KbSession session;
  final List<ChosenBlock> blocks;
}

/// Il primo candidato di [slot] (nell'ordine) le cui attrezzature richieste
/// sono tutte nel profilo, o null. I valori sconosciuti del profilo non
/// corrispondono a nessuna richiesta e sono ignorati.
KbExercise? firstAvailable(KbSlot slot, Profile profile, KnowledgeBase kb) {
  final pool = availableCandidates(slot, profile, kb);
  return pool.isEmpty ? null : pool.first;
}

/// Candidati disponibili di [slot], nell'ordine del template. Un esercizio
/// `loadFallback` resta solo se non c'è altro dello stesso schema
/// (`P-PUSH-UP-LOW-LOAD`, `P-LOAD-REGULATED`). Per chi comincia
/// (`under_6_months`) gli esercizi tecnicamente impegnativi si escludono, a
/// meno che l'attrezzatura non offra altro: allora restano tutti
/// (`P-BEGINNER-SIMPLER`). Gli id in [exclude] (gli esercizi già scelti nella
/// seduta) si tolgono finché resta qualcosa: un doppione vale solo se non c'è
/// alternativa, e per chi comincia un esercizio semplice ripetuto vale più di
/// uno impegnativo nuovo.
// Ruolo del finisher facoltativo (formato del template).
const String _roleCore = 'core';

List<KbExercise> availableCandidates(
  KbSlot slot,
  Profile profile,
  KnowledgeBase kb, {
  Set<String> exclude = const {},
}) {
  // Gli esercizi esclusi dal profilo non si propongono mai
  // (`P-EXCLUDED-EXERCISE`).
  final allowed = [
    for (final e in equippedCandidates(slot, profile, kb))
      if (!profile.excludedExercises.contains(e.id)) e,
  ];
  // Una riserva (il leg curl con il manubrio) solo se nessuno di quelli che ne
  // prendono il posto si può fare (`P-LEG-CURL-MACHINE`).
  final better = [
    for (final e in allowed)
      if (!isReplaced(e, profile, kb)) e,
  ];
  final equipped = better.isNotEmpty ? better : allowed;
  // Gli esercizi di riserva senza carico esterno (`loadFallback`, i
  // piegamenti, i nordic) restano solo se lo slot non offre altro dello stesso
  // schema con l'attrezzatura del profilo (`P-PUSH-UP-LOW-LOAD`,
  // `P-LOAD-REGULATED`): un affondo non prende il posto dell'unica estensione
  // del ginocchio.
  final unprotected = [
    for (final e in equipped)
      if (!e.loadFallback ||
          !equipped.any((o) => !o.loadFallback && o.pattern == e.pattern))
        e,
  ];
  // Con zone protette nel profilo si tolgono gli esercizi che le caricano
  // (`jointStress`) finché ne resta uno (`P-PROTECT-AREA`).
  final gentle = [
    for (final e in unprotected)
      if (!stressesProtectedArea(e, profile)) e,
  ];
  final all = gentle.isNotEmpty ? gentle : unprotected;
  List<KbExercise> fresh(List<KbExercise> pool) {
    final out = [
      for (final e in pool)
        if (!exclude.contains(e.id)) e,
    ];
    return out.isNotEmpty ? out : pool;
  }

  // Una riserva con un altro schema (uno stacco in uno slot per la flessione del
  // ginocchio) entra solo se non resta nessun esercizio dello schema dello
  // slot (`P-PATTERNS`). Il finisher mescola gli schemi di proposito.
  List<KbExercise> ownPattern(List<KbExercise> pool) {
    if (slot.role == _roleCore) return pool;
    final own = [
      for (final e in pool)
        if (e.pattern == slot.pattern) e,
    ];
    return own.isNotEmpty ? own : pool;
  }

  if (profile.experience != experienceBeginner) return fresh(ownPattern(all));
  final simple = [
    for (final e in all)
      if (kb.suitsBeginner(e, profile.goal)) e,
  ];
  final pool = ownPattern(simple.isNotEmpty ? simple : all);
  // E le varianti poco comuni quando c'è quella comune con lo stesso schema
  // (`P-BEGINNER-FAMILIAR`).
  return fresh([
    for (final e in pool)
      if (!kb.uncommonExercises.contains(e.id) ||
          !pool.any(
            (o) =>
                o.pattern == e.pattern &&
                o.primaryMuscle == e.primaryMuscle &&
                !kb.uncommonExercises.contains(o.id),
          ))
        e,
  ]);
}

/// Vero se [exercise] è una riserva (`reserves` di `parameters/exerciseChoice`)
/// e il profilo può fare uno degli esercizi che ne prendono il posto.
bool isReplaced(KbExercise exercise, Profile profile, KnowledgeBase kb) =>
    kb.replacementsOf(exercise.id, profile.experience).any((id) {
      final other = kb.exercises[id];
      return other != null &&
          other.requires.every(profile.equipment.contains) &&
          !profile.excludedExercises.contains(id) &&
          !stressesProtectedArea(other, profile);
    });

/// L'esercizio che la settimana usa già per lo schema di [pool], per chi ripete
/// gli esercizi tra le sedute (`repeatInWeek`, `P-BEGINNER-REPEAT`): il
/// primo di [usedInWeek] con lo stesso schema e lo stesso muscolo, che la seduta
/// non ha, che [suits] accetta e che le limitazioni permettono. Nullo se non
/// c'è: vale la scelta di sempre.
KbExercise? repeatedExercise(
  List<KbExercise> pool,
  Iterable<String> usedInWeek,
  Set<String> inSession,
  Profile profile,
  KnowledgeBase kb, {
  bool Function(KbExercise)? suits,
}) {
  if (pool.isEmpty || !kb.repeatInWeek.contains(profile.experience)) {
    return null;
  }
  final first = pool.first;
  for (final id in usedInWeek) {
    final e = kb.exercises[id];
    if (e != null &&
        e.pattern == first.pattern &&
        e.primaryMuscle == first.primaryMuscle &&
        !(e.loadFallback && !first.loadFallback) &&
        !(stressesProtectedArea(e, profile) &&
            !stressesProtectedArea(first, profile)) &&
        !inSession.any((o) => kb.sameFamily(o, id)) &&
        !(profile.previousCycle?.avoid.contains(id) ?? false) &&
        (suits == null || suits(e))) {
      return e;
    }
  }
  return null;
}

/// I candidati di [slot] per un esercizio in più (estensioni, enfasi, minimo di
/// esercizi e di serie): [availableCandidates], ma quando le limitazioni del
/// profilo lasciano solo riserve senza carico regolabile valgono prima gli
/// esercizi con il carico dello stesso schema da tutta la KB
/// (`P-LOAD-REGULATED`), come per gli slot del template.
List<KbExercise> extraCandidates(
  KbSlot slot,
  Profile profile,
  KnowledgeBase kb,
) {
  final pool = availableCandidates(slot, profile, kb);
  if (!profile.hasLimitations ||
      slot.role == _roleCore ||
      !pool.every((e) => e.loadFallback)) {
    return pool;
  }
  final loaded = _samePatternInKb(slot, pool, profile, kb);
  return loaded.isNotEmpty ? loaded : pool;
}

/// [pool] senza gli isolamenti della stessa famiglia di un esercizio di
/// [inSession] (`P-VARIANT-FAMILY`).
List<KbExercise> withoutFamily(
  List<KbExercise> pool,
  Iterable<String> inSession,
  KnowledgeBase kb,
) => [
  for (final e in pool)
    if (!inSession.any((id) => kb.sameFamily(id, e.id))) e,
];

/// [pool] senza gli isolamenti a un lato alla volta, se la seduta è breve e ne
/// resta un altro (`P-TIME-BOTH-SIDES`): a un lato alla volta la serie dura il
/// doppio. Lo stesso per un isolamento con un carico da multiarticolare, che
/// vuole riscaldamento e recupero lungo (`P-HIP-THRUST-COMPOUND`).
List<KbExercise> preferBothSides(
  List<KbExercise> pool,
  Profile profile,
  KnowledgeBase kb,
) {
  final upTo = kb.bothSidesUpToMin;
  if (upTo == null || profile.sessionDurationMin > upTo) return pool;
  final both = [
    for (final e in pool)
      if ((!e.perSide || !e.isIsolation) && e.loadedIsolation == null) e,
  ];
  return both.isEmpty ? pool : both;
}

/// Candidati di [slot] eseguibili con l'attrezzatura del profilo, nell'ordine
/// del template, senza altri filtri.
List<KbExercise> equippedCandidates(
  KbSlot slot,
  Profile profile,
  KnowledgeBase kb,
) => [
  for (final id in slot.candidates)
    if (kb.exercises[id] case final exercise?)
      if (exercise.requires.every(profile.equipment.contains)) exercise,
];

/// Vero se [exercise] carica una zona protetta del profilo
/// (`P-PROTECT-AREA`).
bool stressesProtectedArea(KbExercise exercise, Profile profile) =>
    exercise.jointStress.any(profile.protectedAreas.contains);

/// Gruppo dei parametri delle limitazioni e i suoi campi (`target: engine`).
const String limitationsGroup = 'limitations';
const String _protectRuleIdKey = 'protectRuleId';
const String _excludedRuleIdKey = 'excludedRuleId';
const String _reservesKey = 'reservesByPattern';

/// Riserve di [slot] quando le limitazioni del profilo lo lasciano senza
/// esercizi (`reservesByPattern` del gruppo `limitations`, `P-SQUAT-RESERVE`):
/// esercizi di un altro pattern per gli stessi muscoli, per esempio gli affondi
/// al posto dello squat. Valgono gli stessi filtri degli altri candidati. Senza
/// limitazioni non servono mai, quindi non cambiano gli altri piani.
List<KbExercise> limitationReserves(
  KbSlot slot,
  Profile profile,
  KnowledgeBase kb,
) {
  final byPattern = kb.parameterGroups[limitationsGroup]?.values[_reservesKey];
  final ids = byPattern is Map ? byPattern[slot.pattern] : null;
  if (ids is! List) return const [];
  return availableCandidates(
    slot.withCandidates([for (final id in ids) '$id']),
    profile,
    kb,
  );
}

/// Esercizi di tutta la KB con il pattern di [slot] e il muscolo primario di
/// [pool], con gli stessi filtri degli altri candidati.
List<KbExercise> _samePatternInKb(
  KbSlot slot,
  List<KbExercise> pool,
  Profile profile,
  KnowledgeBase kb,
) {
  if (pool.isEmpty) return const [];
  final muscle = pool.first.primaryMuscle;
  final found = availableCandidates(
    slot.withCandidates([
      for (final e in kb.exercises.values)
        if (e.pattern == slot.pattern && e.primaryMuscle == muscle) e.id,
    ]),
    profile,
    kb,
  );
  // Mai una riserva peggiore di un doppione: niente esercizi senza carico, su
  // una zona protetta o impegnativi per chi comincia.
  return [
    for (final e in found)
      if (!e.loadFallback &&
          !stressesProtectedArea(e, profile) &&
          !(profile.experience == experienceBeginner && e.technicalDemandHigh))
        e,
  ];
}

/// Vero se il muscolo primario di uno dei due esercizi lavora anche
/// nell'altro.
bool shareMuscle(KbExercise a, KbExercise b) =>
    a.primaryMuscle == b.primaryMuscle ||
    a.secondaryMuscles.contains(b.primaryMuscle) ||
    b.secondaryMuscles.contains(a.primaryMuscle);

/// Le motivazioni delle limitazioni da citare per [chosen] in [slot]: tra i
/// candidati equivalenti che lo slot avrebbe avuto senza limitazioni c'era un
/// esercizio escluso (`excludedRuleId`), o uno che carica una zona protetta
/// mentre [chosen] non la carica (`protectRuleId`). Identificativi dal gruppo
/// `limitations`, solo se la KB ha la motivazione.
List<String> limitationRules(
  KbSlot slot,
  Profile profile,
  KnowledgeBase kb,
  KbExercise chosen,
) {
  if (!profile.hasLimitations) return const [];
  final group = kb.parameterGroups[limitationsGroup];
  String? rule(String key) {
    final v = group?.values[key];
    return v is String && kb.rationales.any((r) => r.ruleId == v && r.inPlan)
        ? v
        : null;
  }

  final free = availableCandidates(slot, profile.withoutLimitations(), kb);
  final window = free.take(equivalentWidth(slot, profile, free.length));
  final excluded = window.any((e) => profile.excludedExercises.contains(e.id));
  final protect =
      !stressesProtectedArea(chosen, profile) &&
      window.any((e) => stressesProtectedArea(e, profile));
  return [
    if (excluded) ?rule(_excludedRuleIdKey),
    if (protect) ?rule(_protectRuleIdKey),
  ];
}

/// Quanti candidati di uno slot sono intercambiabili, secondo l'obiettivo: per
/// la forza la specificità vince (principale e complementari non si scambiano,
/// `P-STRENGTH-SPECIFICITY`), l'isolamento sì.
int equivalentWidth(KbSlot slot, Profile profile, int poolLength) {
  final allowed =
      profile.goal == 'strength' &&
          (slot.role == 'main' || slot.role == 'secondary')
      ? 1
      : slot.equivalent;
  return allowed < poolLength ? allowed : poolLength;
}

/// Uno dei primi [width] candidati di [pool], scelto in modo deterministico
/// da [hashKey] (`stableHash`); [pool] non è vuoto.
KbExercise pickFromPool(List<KbExercise> pool, int width, String hashKey) =>
    pool[width <= 1 ? 0 : stableHash(hashKey) % width];

/// Come [pickFromPool], ma tra i primi [width] candidati (equivalenti per il
/// template) preferisce quelli che la settimana non usa ancora ([usedInWeek]):
/// lo stesso muscolo allenato in due sedute riceve due esercizi diversi quando
/// il template li dichiara equivalenti (`P-WEEK-VARIATION`). Se tutti sono già
/// usati, o se [width] è 1, la scelta è quella di [pickFromPool].
KbExercise pickFresh(
  List<KbExercise> pool,
  int width,
  String hashKey,
  Set<String> usedInWeek,
) {
  if (width <= 1) return pickFromPool(pool, width, hashKey);
  final window = pool.take(width).toList();
  final fresh = [
    for (final e in window)
      if (!usedInWeek.contains(e.id)) e,
  ];
  if (fresh.isEmpty || fresh.length == window.length) {
    return pickFromPool(pool, width, hashKey);
  }
  return pickFromPool(fresh, fresh.length, hashKey);
}

/// Chiave stabile del profilo per l'assegnazione della variante. Non include
/// i carichi noti (l'onboarding genera il piano prima e dopo averli chiesti e
/// gli esercizi devono restare gli stessi), né l'obiettivo né l'enfasi: chi
/// cambia obiettivo o enfasi riceve gli stessi esercizi di isolamento, così il
/// confronto tra piani dello stesso profilo riguarda solo ciò che è cambiato.
String variantKey(Profile profile, {bool withDuration = true}) {
  final equipment = profile.equipment.toList()..sort();
  return [
    profile.gymType,
    equipment.join(','),
    profile.daysPerWeek,
    if (withDuration) profile.sessionDurationMin,
    profile.experience,
    if (profile.variantSeed != null) 'seed=${profile.variantSeed}',
  ].join('|');
}

/// FNV-1a a 32 bit più il finalizzatore di MurmurHash3 (i bit bassi di
/// FNV-1a da soli sono quasi solo la parità dei caratteri): deterministico e
/// uguale su ogni piattaforma.
int stableHash(String text) {
  var hash = 0x811c9dc5;
  for (final unit in text.codeUnits) {
    hash = ((hash ^ unit) * 0x01000193) & 0xffffffff;
  }
  hash ^= hash >> 16;
  hash = (hash * 0x85ebca6b) & 0xffffffff;
  hash ^= hash >> 13;
  hash = (hash * 0xc2b2ae35) & 0xffffffff;
  hash ^= hash >> 16;
  return hash;
}

/// Passo 2: in ogni slot il primo candidato disponibile ([firstAvailable]);
/// se lo slot dichiara `equivalent` N > 1, uno dei primi N disponibili, scelto
/// da `stableHash` di profilo, seduta e posizione: stesso profilo, stesso
/// piano; profili diversi, piani diversi. I candidati già scelti nella seduta
/// si saltano, finché ne resta un altro.
///
/// Con `previousCycle` nel profilo (mesociclo successivo) la scelta tiene conto
/// del ciclo concluso ([_NextCycle]); senza, è quella di sempre.
Result<List<ChosenSession>> chooseExercises(
  KbTemplate template,
  Profile profile,
  KnowledgeBase kb,
) {
  final nextCycle = _NextCycle.of(template, profile, kb);
  // Con `uniqueCompoundsInWeek` (prescrizioni avanzate, `P-WEEK-VARIATION`) un
  // multiarticolare non torna in due slot multiarticolari della settimana
  // finché c'è un equivalente; senza, la scelta è quella di sempre.
  final prescription = selectPrescription(profile, kb);
  final uniqueCompounds =
      prescription is Ok<KbPrescription> &&
      prescription.value.uniqueCompoundsInWeek;
  final prescribesHeavyFirst =
      prescription is Ok<KbPrescription> && prescription.value.heavyFirst;
  final reserved = uniqueCompounds
      ? _reservedCompounds(template, profile, kb)
      : const <String, Set<String>>{};
  final compoundsInWeek = <String>{};
  final sessions = <ChosenSession>[];
  final chosenInWeek = <String>{};
  // Isolamenti per muscolo primario già scelti nella settimana (P-REPS-ROTATION).
  final isolationsInWeek = <String, int>{};
  for (final session in template.sessions) {
    final blocks = <ChosenBlock>[];
    final chosenInSession = <String>{};
    var skipped = false;
    for (final block in sessionLayout(template, session, profile)) {
      final slots = <ChosenSlot>[];
      for (final (templateSlot, slotIndex) in block.slots) {
        // Lo slot dell'obiettivo del profilo (`byGoal`, P-STRENGTH-STRUCTURE).
        // Se quello slot porterebbe solo un esercizio già nella seduta (il
        // secondo rematore con i soli manubri), resta quello del template.
        final goalSlot = templateSlot.forGoal(profile.goal);
        final slot =
            goalSlot.pattern != templateSlot.pattern &&
                availableCandidates(
                  goalSlot,
                  profile,
                  kb,
                ).every((e) => chosenInSession.contains(e.id))
            ? templateSlot
            : goalSlot;
        // Un candidato già scelto nella seduta (di solito una riserva di un
        // altro pattern, come il goblet squat per la leg extension) si salta:
        // la stessa seduta non ripete un esercizio. Se non resta altro, vale
        // il pool intero, perché un doppione è meglio di un piano rifiutato.
        var pool = availableCandidates(
          slot,
          profile,
          kb,
          exclude: chosenInSession,
        );
        var usedReserve = false;
        if (profile.hasLimitations &&
            pool.every((e) => chosenInSession.contains(e.id)) &&
            equippedCandidates(slot, profile, kb).isNotEmpty) {
          // Le limitazioni non lasciano nulla, o solo esercizi già nella
          // seduta (anche quando è stata un'esclusione a spostarli lì): si
          // prova con le riserve del pattern; senza riserve lo slot si salta
          // (`P-EXCLUDED-EXERCISE`). Un secondo esercizio uguale non aggiunge
          // nulla, e il volume si recupera con le estensioni.
          pool = [
            for (final e in limitationReserves(slot, profile, kb))
              if (!chosenInSession.contains(e.id)) e,
          ];
          if (pool.isEmpty) {
            skipped = true;
            continue;
          }
          usedReserve = true;
        } else if (profile.hasLimitations &&
            pool.every((e) => e.loadFallback)) {
          // Le esclusioni lasciano solo i piegamenti: vale un esercizio con il
          // carico dello stesso schema da tutta la KB (`P-LOAD-REGULATED`).
          final loaded = [
            for (final e in _samePatternInKb(slot, pool, profile, kb))
              if (!chosenInSession.contains(e.id)) e,
          ];
          if (loaded.isNotEmpty) {
            pool = loaded;
            usedReserve = true;
          }
        } else if (profile.hasLimitations &&
            profile.experience == experienceBeginner &&
            pool.every((e) => !kb.suitsBeginner(e, profile.goal))) {
          // Per chi comincia una riserva semplice vale più dell'unico
          // candidato rimasto, se è impegnativo (`P-BEGINNER-SIMPLER`).
          final simple = [
            for (final e in {
              ...limitationReserves(slot, profile, kb),
              ..._samePatternInKb(slot, pool, profile, kb),
            })
              if (!e.technicalDemandHigh && !chosenInSession.contains(e.id)) e,
          ];
          if (simple.isNotEmpty) {
            pool = simple;
            usedReserve = true;
          }
        }
        if (profile.hasLimitations &&
            slot.role != _roleMain &&
            pool.every((e) => chosenInWeek.contains(e.id))) {
          // Con molti esclusi il gruppo dello slot può essere finito: prima di
          // ripetere un esercizio della settimana, un altro della KB con lo
          // stesso schema e lo stesso muscolo (`P-WEEK-VARIATION`).
          final wider = [
            for (final e in _samePatternInKb(slot, pool, profile, kb))
              if (!chosenInWeek.contains(e.id)) e,
          ];
          if (wider.isNotEmpty) {
            pool = wider;
            usedReserve = true;
          }
        }
        // Un secondo isolamento quasi uguale nella seduta non entra: prima gli
        // equivalenti di un'altra famiglia, poi le riserve con lo stesso
        // schema; se la settimana li ha già tutti lo slot si salta e il volume
        // si recupera con le serie (`P-VARIANT-FAMILY`).
        if (!compoundRoles.contains(slot.role) && pool.isNotEmpty) {
          final window = pool
              .take(equivalentWidth(slot, profile, pool.length))
              .toList();
          if (withoutFamily(window, chosenInSession, kb).length <
              window.length) {
            var other = withoutFamily(window, chosenInSession, kb);
            if (other.isEmpty) {
              other = [
                for (final e in withoutFamily(pool, chosenInSession, kb))
                  if (e.pattern == slot.pattern) e,
              ];
            }
            if (other.every((e) => chosenInWeek.contains(e.id))) {
              skipped = true;
              continue;
            }
            pool = other;
          }
        }
        // Un secondo multiarticolare quasi uguale (due distensioni con lo stesso
        // angolo) cede il posto a uno diverso dello stesso schema
        // (`P-VARIANT-FAMILY`).
        if (compoundRoles.contains(slot.role) && pool.isNotEmpty) {
          final window = pool
              .take(equivalentWidth(slot, profile, pool.length))
              .toList();
          var other = withoutFamily(window, chosenInSession, kb);
          if (other.length < window.length) {
            if (other.isEmpty) {
              other = [
                for (final e in withoutFamily(pool, chosenInSession, kb))
                  if (e.pattern == window.first.pattern) e,
              ];
            }
            if (other.isNotEmpty) {
              pool = other;
            } else if (slot.role != _roleMain) {
              // Solo un doppione: lo slot si salta e il tempo va alle serie
              // degli altri esercizi.
              skipped = true;
              continue;
            }
          }
        }
        // Per la forza la specificità vince: gli esercizi principali e
        // secondari non si scambiano (P-STRENGTH-SPECIFICITY); l'isolamento sì.
        // Tra le riserve tutte valgono: si preferisce quella che la settimana
        // non usa ancora.
        var width = usedReserve
            ? pool.length
            : equivalentWidth(slot, profile, pool.length);
        if (!usedReserve && compoundRoles.contains(slot.role)) {
          // Con poca attrezzatura gli equivalenti possono arrivare alle riserve
          // di un altro schema (i rematori al posto delle trazioni): valgono
          // solo se quello dello slot non c'è (`P-PATTERNS`).
          final own = pool
              .take(width)
              .takeWhile((e) => e.pattern == slot.pattern)
              .length;
          if (own > 0) width = own;
        }
        final slotKey = '${session.id}|$slotIndex';
        final hashKey = '${variantKey(profile)}|$slotKey';
        final compound = compoundRoles.contains(slot.role);
        if (uniqueCompounds && compound && width > 1) {
          // Tra gli equivalenti si tolgono i multiarticolari già scelti in
          // un altro slot multiarticolare della settimana e quelli che uno
          // slot multiarticolare con un solo equivalente prenderà, finché ne
          // resta uno.
          final window = pool.take(width).toList();
          final kept = [
            for (final e in window)
              if (!compoundsInWeek.contains(e.id) &&
                  !(reserved[e.id]?.any((k) => k != slotKey) ?? false))
                e,
          ];
          if (kept.isNotEmpty && kept.length < window.length) {
            pool = [
              ...kept,
              for (final e in pool)
                if (!kept.contains(e)) e,
            ];
            width = kept.length;
          }
        }
        if (!compound && width > 1) {
          // Con poco tempo, tra gli equivalenti nuovi per la settimana prima
          // quelli che allenano i due lati insieme (`P-TIME-BOTH-SIDES`).
          final fresh = [
            for (final e in pool.take(width))
              if (!chosenInWeek.contains(e.id)) e,
          ];
          final both = preferBothSides(fresh, profile, kb);
          if (both.length < fresh.length) {
            pool = [
              ...both,
              for (final e in pool)
                if (!both.contains(e)) e,
            ];
            width = both.length;
          }
        }
        // Il compagno di un superset ha tra gli equivalenti un attrezzo vicino.
        bool partnerNear(KbExercise e) {
          if (block.type != _supersetBlock ||
              slots.isNotEmpty ||
              block.slots.length < 2) {
            return true;
          }
          final partner = block.slots[1].$1.forGoal(profile.goal);
          final others = availableCandidates(partner, profile, kb);
          return others
              .take(equivalentWidth(partner, profile, others.length))
              .any((o) => kb.nearby(e, o, equipment: profile.equipment));
        }

        // Chi comincia ripete gli esercizi della settimana (`P-BEGINNER-REPEAT`).
        // Un principale lo ripete solo se è tra i suoi candidati, e mai con
        // l'obiettivo forza, dove l'alzata è quella del giorno.
        final main = slot.role == _roleMain;
        if (!(main && prescribesHeavyFirst)) {
          final again = repeatedExercise(
            pool,
            chosenInWeek,
            chosenInSession,
            profile,
            kb,
            suits: (e) =>
                // Con la forza la distensione con il bilanciere che si
                // impara resta (`P-STRENGTH-STRUCTURE`): i manubri di un
                // superset della settimana non prendono il suo posto.
                !(prescribesHeavyFirst &&
                    slot.askLoad &&
                    pool.first.equipment != e.equipment &&
                    e.equipment == _dumbbell) &&
                slots.every(
                  (s) => kb.nearby(s.exercise, e, equipment: profile.equipment),
                ) &&
                partnerNear(e),
          );
          if (again != null) {
            pool = [
              again,
              for (final e in pool)
                if (e.id != again.id) e,
            ];
            width = 1;
          }
        }
        // Il primo esercizio di un superset lascia al compagno un attrezzo
        // vicino, se può (P-SUPERSET-NEARBY): un rematore con i manubri accanto
        // al lento avanti, non il cavo dall'altra parte della sala.
        if (block.type == _supersetBlock &&
            slots.isEmpty &&
            block.slots.length > 1 &&
            !pool
                .take(width)
                .every((e) => partnerNear(e) && !chosenInWeek.contains(e.id))) {
          final near = [
            for (final e in pool.take(width))
              if (partnerNear(e)) e,
          ];
          final open = [
            for (final e in near)
              if (!chosenInWeek.contains(e.id)) e,
          ];
          final chosen = open.isNotEmpty
              ? open
              : near.isNotEmpty
              ? near
              : [
                  for (final e in pool.skip(width))
                    if (e.pattern == pool.first.pattern &&
                        !e.loadFallback &&
                        partnerNear(e))
                      e,
                ].take(1).toList();
          if (chosen.isNotEmpty) {
            pool = [
              ...chosen,
              for (final e in pool)
                if (!chosen.contains(e)) e,
            ];
            width = chosen.length;
          }
        }
        // Mai due bilancieri nello stesso superset, se lo slot offre altro anche
        // tra le riserve (`P-SUPERSET-ONE-BARBELL`).
        if (block.type == _supersetBlock &&
            slots.any((s) => s.exercise.equipment == _barbell) &&
            pool.take(width).every((e) => e.equipment == _barbell)) {
          final other = [
            for (final e in pool)
              if (e.equipment != _barbell && e.pattern == slot.pattern) e,
          ];
          if (other.isNotEmpty) {
            pool = other;
            width = 1;
          }
        }
        // In un superset, tra i candidati equivalenti si preferiscono quelli
        // vicini agli esercizi già scelti del blocco (P-SUPERSET-NEARBY); se
        // nessuno lo è, la scelta resta quella di sempre.
        // Se tra gli equivalenti nessuno è vicino, vale una riserva dello stesso
        // schema: il lento con i manubri in piedi accanto alla lat machine.
        List<KbExercise> besides(Iterable<KbExercise> candidates) => [
          for (final e in candidates)
            if (slots.every(
              (s) => kb.nearby(s.exercise, e, equipment: profile.equipment),
            ))
              e,
        ];
        final inSuperset = block.type == _supersetBlock && slots.isNotEmpty;
        var closest = inSuperset
            ? besides(pool.take(width))
            : const <KbExercise>[];
        if (inSuperset && closest.isEmpty) {
          final reserves = besides([
            for (final e in pool.skip(width))
              if (e.pattern == pool.first.pattern && !e.loadFallback) e,
          ]);
          // Prima una riserva che la settimana non usa (`P-WEEK-VARIATION`).
          closest = [
            ...reserves.where((e) => !chosenInWeek.contains(e.id)),
            ...reserves,
          ].take(1).toList();
        }
        // Tra i vicini, prima quelli che non allenano un muscolo del compagno
        // (`P-SUPERSET-ANTAGONIST`).
        final apart = [
          for (final e in closest)
            if (slots.every((s) => !shareMuscle(s.exercise, e))) e,
        ];
        final near = apart.isNotEmpty ? apart : closest;
        // Gli esercizi tenuti che hanno il loro posto in un altro slot valgono
        // come già usati: qui si preferisce un equivalente.
        final taken = nextCycle == null
            ? chosenInWeek
            : {...chosenInWeek, ...nextCycle.keptElsewhere(slotKey)};
        final usual = pool.isEmpty
            ? null
            : near.isNotEmpty
            ? pickFresh(near, near.length, hashKey, taken)
            : pickFresh(pool, width, hashKey, taken);
        final next = nextCycle == null || usual == null
            ? null
            : nextCycle.choose(
                slot: slot,
                slotKey: slotKey,
                pool: pool,
                usual: usual,
                pick: (candidates) {
                  // Mai oltre gli equivalenti dello slot ([width]).
                  final all = usedReserve
                      ? candidates.length
                      : equivalentWidth(slot, profile, candidates.length);
                  final w = all < width ? all : width;
                  final nearby = block.type == 'superset' && slots.isNotEmpty
                      ? [
                          for (final e in candidates.take(w))
                            if (slots.every(
                              (s) => kb.nearby(
                                s.exercise,
                                e,
                                equipment: profile.equipment,
                              ),
                            ))
                              e,
                        ]
                      : const <KbExercise>[];
                  return nearby.isNotEmpty
                      ? pickFresh(nearby, nearby.length, hashKey, taken)
                      : pickFresh(candidates, w, hashKey, taken);
                },
              );
        final found = next?.exercise ?? usual;
        if (found == null) {
          return Rejected(
            NotCovered(
              NotCoveredReason.equipment,
              'no exercise available for session=${session.id} '
              'pattern=${slot.pattern}',
            ),
          );
        }
        var rotation = 0;
        if (found.isIsolation) {
          rotation = isolationsInWeek[found.primaryMuscle] ?? 0;
          isolationsInWeek[found.primaryMuscle] = rotation + 1;
        }
        slots.add(
          ChosenSlot(
            slot,
            found,
            rules: [
              ...?next?.rules,
              ...limitationRules(slot, profile, kb, found),
            ],
            rotation: rotation,
          ),
        );
        chosenInSession.add(found.id);
        chosenInWeek.add(found.id);
        if (compound) compoundsInWeek.add(found.id);
      }
      if (slots.isEmpty) continue;
      blocks.add(
        slots.length < block.slots.length && slots.length == 1
            ? ChosenBlock(_singleBlock, null, slots)
            : ChosenBlock(block.type, block.label, slots),
      );
    }
    sessions.add(
      ChosenSession(
        session,
        heavyFirst(
          compoundsFirst(skipped ? relabelSupersets(blocks) : blocks),
          prescription is Ok<KbPrescription> ? prescription.value : null,
        ),
      ),
    );
  }
  return Ok(sessions);
}

const String _singleBlock = 'single';
const String _supersetBlock = 'superset';
// Valore di `equipment` del bilanciere (formato del contratto).
const String _barbell = 'barbell';

/// [blocks] con i superset rinominati A, B, … nell'ordine: uno slot saltato,
/// un taglio per la durata o un superset di riempimento lasciano buchi o
/// lettere fuori ordine. Con le lettere già in ordine, [blocks] com'è.
List<ChosenBlock> relabelSupersets(List<ChosenBlock> blocks) {
  final first = 'A'.codeUnitAt(0);
  var i = 0;
  final inOrder = blocks
      .where((b) => b.type == _supersetBlock)
      .every((b) => b.label == String.fromCharCode(first + i++));
  if (inOrder) return blocks;
  var letter = first;
  return [
    for (final b in blocks)
      b.type == _supersetBlock
          ? ChosenBlock(b.type, String.fromCharCode(letter++), b.slots)
          : b,
  ];
}

/// [blocks] con i blocchi multiarticolari (tutti gli slot con un ruolo di
/// [compoundRoles]) prima degli altri, nell'ordine in cui stavano
/// (P-EXERCISE-ORDER). Serve quando `byGoal` trasforma un isolamento in un
/// multiarticolare dopo un altro isolamento, come lo stacco rumeno della forza
/// dopo il leg curl; con l'ordine del template già giusto non cambia nulla.
List<ChosenBlock> compoundsFirst(List<ChosenBlock> blocks) {
  bool isCompound(ChosenBlock b) =>
      b.slots.isNotEmpty &&
      b.slots.every((s) => compoundRoles.contains(s.slot.role));
  final firstOther = blocks.indexWhere((b) => !isCompound(b));
  if (firstOther < 0) return blocks;
  final late = [
    for (final b in blocks.skip(firstOther))
      if (isCompound(b)) b,
  ];
  if (late.isEmpty) return blocks;
  return [
    ...blocks.take(firstOther),
    ...late,
    for (final b in blocks.skip(firstOther))
      if (!isCompound(b)) b,
  ];
}

/// [blocks] con le alzate pesanti della seduta in testa, nell'ordine in cui
/// stavano, se la prescrizione lo chiede (`heavyFirst`, `P-STRENGTH-ORDER`): un
/// principale multiarticolare pesante alle ripetizioni del suo ruolo. Un'alzata
/// leggera della stessa seduta (`repsOverride`) resta dov'è.
List<ChosenBlock> heavyFirst(
  List<ChosenBlock> blocks,
  KbPrescription? prescription,
) {
  final main = prescription?.roles[_roleMain];
  if (main == null || !prescription!.heavyFirst) return blocks;
  bool heavy(ChosenBlock b) =>
      b.type == _singleBlock &&
      b.slots.every(
        (s) =>
            s.slot.role == _roleMain &&
            s.exercise.heavyCompound &&
            slotReps(s, main).max <= main.repsMax,
      );
  final ordered = [...blocks.where(heavy), ...blocks.where((b) => !heavy(b))];
  return ordered;
}

/// Per ogni esercizio, gli slot multiarticolari (`seduta|posizione`) con un
/// solo equivalente che lo sceglieranno: il primo candidato disponibile.
Map<String, Set<String>> _reservedCompounds(
  KbTemplate template,
  Profile profile,
  KnowledgeBase kb,
) {
  final reserved = <String, Set<String>>{};
  for (final session in template.sessions) {
    for (final block in sessionLayout(template, session, profile)) {
      for (final (templateSlot, slotIndex) in block.slots) {
        final slot = templateSlot.forGoal(profile.goal);
        if (!compoundRoles.contains(slot.role)) continue;
        final pool = availableCandidates(slot, profile, kb);
        if (pool.isEmpty || equivalentWidth(slot, profile, pool.length) > 1) {
          continue;
        }
        (reserved[pool.first.id] ??= {}).add('${session.id}|$slotIndex');
      }
    }
  }
  return reserved;
}

/// [pool] senza gli esercizi di `previousCycle.avoid` del profilo, finché ne
/// resta uno (`P-NEXT-CYCLE-STALE`); senza `previousCycle`, o se togliendoli
/// non resterebbe nulla, [pool] com'è. Lo usano estensioni, estensioni
/// garantite ed enfasi; gli slot del template passano da [_NextCycle].
List<KbExercise> withoutAvoided(List<KbExercise> pool, Profile profile) {
  final avoid = profile.previousCycle?.avoid;
  if (avoid == null || avoid.isEmpty) return pool;
  final kept = [
    for (final e in pool)
      if (!avoid.contains(e.id)) e,
  ];
  return kept.isEmpty ? pool : kept;
}

/// Gruppo dei parametri del mesociclo successivo e i suoi campi (formato del
/// contratto 3.4).
const String nextCycleGroup = 'nextCycle';
const String _keepRuleIdKey = 'keepRuleId';
const String _swapRuleIdKey = 'swapRuleId';

/// Scelta di uno slot nel mesociclo successivo: l'esercizio e le regole da
/// citare.
typedef NextCycleChoice = ({KbExercise exercise, List<String> rules});

/// Le regole di `previousCycle` (`P-NEXT-CYCLE-ROTATION`,
/// `P-NEXT-CYCLE-STALE`, `P-STRENGTH-SPECIFICITY`):
/// - slot `main` e `secondary`: ogni esercizio di `keep` ha un solo posto
///   nella settimana e ogni slot un solo esercizio tenuto ([_homes]). Il posto
///   è uno slot in cui sta più avanti nella lista dei candidati, anche fuori
///   dai primi `equivalent`, oppure uno in cui è tra gli equivalenti: la panca
///   tenuta non prende il posto della panca inclinata della seduta B, dove è
///   solo una riserva. Negli altri slot si tolgono gli esercizi di `avoid`
///   finché ne resta uno;
/// - altri slot (isolamento, finisher): si tolgono gli esercizi di `avoid`
///   finché ne resta uno, `keep` non vale;
/// - obiettivo forza: gli slot `main` e `secondary` non cambiano.
/// Un esercizio tenuto cita `keepRuleId`; uno scelto perché quello solito era
/// in `avoid` cita `swapRuleId` (identificativi da `parameters.nextCycle`).
class _NextCycle {
  _NextCycle._(
    this.profile,
    this.kb,
    this.avoid,
    this.keepRule,
    this.swapRule,
    this.keptIn,
  );

  final Profile profile;
  final KnowledgeBase kb;

  final Set<String> avoid;
  final String? keepRule;
  final String? swapRule;

  /// L'esercizio tenuto di uno slot (`seduta|posizione`), al più uno per
  /// slot e ogni esercizio in un solo slot.
  final Map<String, String> keptIn;

  /// Gli esercizi tenuti che stanno in uno slot diverso da [slotKey].
  Iterable<String> keptElsewhere(String slotKey) => [
    for (final e in keptIn.entries)
      if (e.key != slotKey) e.value,
  ];

  static _NextCycle? of(
    KbTemplate template,
    Profile profile,
    KnowledgeBase kb,
  ) {
    final previous = profile.previousCycle;
    if (previous == null) return null;
    final group = kb.parameterGroups[nextCycleGroup];
    String? rule(String key) {
      final v = group?.values[key];
      return v is String && kb.rationales.any((r) => r.ruleId == v && r.inPlan)
          ? v
          : null;
    }

    return _NextCycle._(
      profile,
      kb,
      previous.avoid.toSet(),
      rule(_keepRuleIdKey),
      rule(_swapRuleIdKey),
      _homes(template, profile, kb, previous.keep),
    );
  }

  /// Dà un posto a più esercizi di [keep] possibile: chi ne ha più di uno lo
  /// cede a chi ne ha uno solo (abbinamento con cammini alternanti). A parità
  /// valgono la posizione tra i candidati e l'ordine delle sedute.
  static Map<String, String> _homes(
    KbTemplate template,
    Profile profile,
    KnowledgeBase kb,
    List<String> keep,
  ) {
    // Per la forza gli slot multiarticolari non cambiano.
    if (profile.goal == _goalStrength) return const {};
    final places = <String, List<({String key, int at, bool equivalent})>>{};
    for (final session in template.sessions) {
      for (final block in sessionLayout(template, session, profile)) {
        for (final (templateSlot, slotIndex) in block.slots) {
          final slot = templateSlot.forGoal(profile.goal);
          if (!compoundRoles.contains(slot.role)) continue;
          final pool = availableCandidates(slot, profile, kb);
          final width = equivalentWidth(slot, profile, pool.length);
          for (var i = 0; i < pool.length; i++) {
            if (!keep.contains(pool[i].id)) continue;
            (places[pool[i].id] ??= []).add((
              key: '${session.id}|$slotIndex',
              at: i,
              equivalent: i < width,
            ));
          }
        }
      }
    }
    final best = {
      for (final e in places.entries)
        e.key: e.value.map((p) => p.at).reduce((a, b) => a < b ? a : b),
    };
    final options = {
      for (final e in places.entries)
        e.key: [
          // Prima i posti più avanti nella lista, poi l'ordine del template.
          for (final (_, p)
              in ([
                for (final (i, p) in e.value.indexed)
                  if (p.equivalent || p.at == best[e.key]) (i, p),
              ]..sort((a, b) {
                final byPlace = a.$2.at.compareTo(b.$2.at);
                return byPlace != 0 ? byPlace : a.$1.compareTo(b.$1);
              })))
            p.key,
        ],
    };
    final keptIn = <String, String>{};
    bool place(String id, Set<String> seen) {
      for (final key in options[id]!) {
        if (!seen.add(key)) continue;
        final other = keptIn[key];
        if (other == null || place(other, seen)) {
          keptIn[key] = id;
          return true;
        }
      }
      return false;
    }

    final order = [
      for (final id in keep.toSet())
        if (options.containsKey(id)) id,
    ];
    final rank = {for (final (i, id) in order.indexed) id: i};
    order.sort((a, b) {
      final byBest = best[a]!.compareTo(best[b]!);
      return byBest != 0 ? byBest : rank[a]!.compareTo(rank[b]!);
    });
    for (final id in order) {
      place(id, {});
    }
    return keptIn;
  }

  /// La scelta di [slot] dal suo [pool]; [usual] è la scelta di sempre e
  /// [pick] la ripete su un altro pool. Null = la scelta di sempre.
  NextCycleChoice? choose({
    required KbSlot slot,
    required String slotKey,
    required List<KbExercise> pool,
    required KbExercise usual,
    required KbExercise Function(List<KbExercise>) pick,
  }) {
    final compound = compoundRoles.contains(slot.role);
    // Per la forza principale e complementari non cambiano
    // (P-STRENGTH-SPECIFICITY): né tenuti né tolti.
    if (compound && profile.goal == _goalStrength) return null;
    if (compound) {
      final kept = keptIn[slotKey];
      for (final e in pool) {
        if (e.id == kept) return (exercise: e, rules: [?keepRule]);
      }
    }
    // SWAP solo quando la scelta solita (con il seme di questo profilo) è un
    // esercizio di `avoid`: se non lo è resta quella, perché togliere gli
    // altri candidati non deve spostare la scelta del seme.
    if (!avoid.contains(usual.id)) return null;
    final kept = [
      for (final e in pool)
        if (!avoid.contains(e.id)) e,
    ];
    if (kept.isEmpty) return null;
    return (exercise: pick(kept), rules: [?swapRule]);
  }
}

/// Blocco di una seduta prima della scelta degli esercizi: gli slot del
/// template con la loro posizione nella seduta (che entra nella chiave della
/// scelta, così un superset delle sedute corte sceglie gli stessi esercizi).
typedef LayoutBlock = ({String type, String? label, List<(KbSlot, int)> slots});

// Ruolo degli esercizi principali e obiettivo forza (formato del template e
// del contratto).
const String _roleMain = 'main';
const String _goalStrength = 'strength';

/// I blocchi di [session] per [profile]: quelli del template, salvo che con
/// sedute fino a `shortSupersets.upToDurationMin` minuti ogni coppia di
/// `shortSupersets.pairs` della seduta (due blocchi singoli con i due pattern,
/// dopo le varianti per obiettivo) diventa un superset al posto del primo dei
/// due (`P-SUPERSET-SHORT`). Con l'obiettivo forza una coppia con un esercizio
/// principale resta separata. Se una coppia si forma, i superset della seduta
/// si rinominano A, B, … nell'ordine.
List<LayoutBlock> sessionLayout(
  KbTemplate template,
  KbSession session,
  Profile profile,
) {
  var index = 0;
  final blocks = <LayoutBlock>[
    for (final b in session.blocks)
      (
        type: b.type,
        label: b.label,
        slots: [for (final s in b.slots) (s, index++)],
      ),
  ];
  final short = template.shortSupersets;
  if (short == null || profile.sessionDurationMin > short.upToDurationMin) {
    return blocks;
  }
  var merged = false;
  for (final pair in short.pairs) {
    if (pair.session != session.id || pair.patterns.length != 2) continue;
    if (pair.ifEquipment.isNotEmpty &&
            !profile.equipment.any(pair.ifEquipment.contains) ||
        profile.equipment.any(pair.unlessEquipment.contains)) {
      continue;
    }
    int? find(String pattern) {
      for (var i = 0; i < blocks.length; i++) {
        final b = blocks[i];
        if (b.type != 'single' || b.slots.length != 1) continue;
        if (b.slots.single.$1.forGoal(profile.goal).pattern == pattern) {
          return i;
        }
      }
      return null;
    }

    final a = find(pair.patterns[0]);
    final b = find(pair.patterns[1]);
    if (a == null || b == null) continue;
    final first = a < b ? a : b;
    final second = a < b ? b : a;
    if (profile.goal == _goalStrength &&
        [blocks[first], blocks[second]].any(
          (x) => x.slots.single.$1.forGoal(profile.goal).role == _roleMain,
        )) {
      continue;
    }
    blocks[first] = (
      type: 'superset',
      label: null,
      slots: [...blocks[first].slots, ...blocks[second].slots],
    );
    blocks.removeAt(second);
    merged = true;
  }
  if (!merged) return blocks;
  var letter = 'A'.codeUnitAt(0);
  return [
    for (final b in blocks)
      b.type == 'superset'
          ? (type: b.type, label: String.fromCharCode(letter++), slots: b.slots)
          : b,
  ];
}

/// Vero se ogni slot di [block] ha un ruolo facoltativo nella prescrizione
/// (il finisher dell'addome, `P-CORE-FINISHER`).
bool isOptionalBlock(ChosenBlock block, KbPrescription prescription) =>
    block.slots.isNotEmpty &&
    block.slots.every(
      (s) => prescription.roles[s.slot.role]?.optional ?? false,
    );

/// Quanti blocchi in coda a [blocks] sono facoltativi.
int optionalTailLength(List<ChosenBlock> blocks, KbPrescription prescription) {
  var n = 0;
  while (n < blocks.length &&
      isOptionalBlock(blocks[blocks.length - 1 - n], prescription)) {
    n++;
  }
  return n;
}

/// I blocchi di [blocks] con [extra] prima della coda facoltativa, così il
/// finisher resta l'ultimo della seduta. Con [dropTail] la coda si toglie.
List<ChosenBlock> insertBeforeOptionalTail(
  List<ChosenBlock> blocks,
  List<ChosenBlock> extra,
  KbPrescription prescription, {
  bool dropTail = false,
}) {
  final cut = blocks.length - optionalTailLength(blocks, prescription);
  return [
    ...blocks.sublist(0, cut),
    ...extra,
    if (!dropTail) ...blocks.sublist(cut),
  ];
}

/// Ruoli dei multiarticolari della seduta: un'estensione con uno di questi
/// ruoli va prima degli isolamenti (`P-EXERCISE-ORDER`).
const Set<String> compoundRoles = {'main', 'secondary'};

/// I blocchi di [blocks] con [compound] subito prima del primo blocco che ha
/// uno slot fuori da [compoundRoles] (isolamenti, accessori, finisher), e
/// [isolation] prima della coda facoltativa (`P-EXERCISE-ORDER`).
List<ChosenBlock> insertExtensions(
  List<ChosenBlock> blocks,
  List<ChosenBlock> compound,
  List<ChosenBlock> isolation,
  KbPrescription prescription,
) {
  final withIsolation = isolation.isEmpty
      ? blocks
      : insertBeforeOptionalTail(blocks, isolation, prescription);
  if (compound.isEmpty) return withIsolation;
  var cut = withIsolation.indexWhere(
    (b) => b.slots.any((s) => !compoundRoles.contains(s.slot.role)),
  );
  if (cut < 0) {
    cut =
        withIsolation.length - optionalTailLength(withIsolation, prescription);
  }
  return [
    ...withIsolation.sublist(0, cut),
    ...compound,
    ...withIsolation.sublist(cut),
  ];
}

/// Serie della coda facoltativa di [blocks] che contano nella durata.
int optionalTailSets(List<ChosenBlock> blocks, KbPrescription prescription) {
  var total = 0;
  final cut = blocks.length - optionalTailLength(blocks, prescription);
  for (final block in blocks.sublist(cut)) {
    for (final slot in block.slots) {
      total += prescription.roles[slot.slot.role]?.timedSets ?? 0;
    }
  }
  return total;
}

// Valore di `equipment` dei manubri (formato del contratto).
const String _dumbbell = 'dumbbell';
