import '../contract/profile.dart';
import '../kb/knowledge_base.dart';
import '../kb/models.dart';
import 'choose_exercises.dart';

/// Colonna di recupero di un esercizio: per `upper_body` e `legs` la decide la
/// seduta; per `full_body` la decide la regione del pattern dell'esercizio
/// scelto (`kb/vocab/patterns.yaml`).
///
/// Un isolamento con un carico da multiarticolare (`loadedIsolation`,
/// `P-HIP-THRUST-COMPOUND`) recupera almeno i suoi secondi.
int restFor(String focus, KbRole role, KbExercise exercise, KnowledgeBase kb) {
  var rest = _roleRest(focus, role, exercise, kb);
  final perSide = role.perSideRest;
  if (perSide != null &&
      exercise.perSide &&
      exercise.isCompound &&
      kb.patternRegions[exercise.pattern] == regionLower &&
      perSide < rest) {
    rest = perSide;
  }
  final most = role.maxRestByEquipment[exercise.equipment];
  if (most != null && exercise.isCompound && most < rest) rest = most;
  final least = exercise.loadedIsolation?.restSeconds ?? rest;
  return rest > least ? rest : least;
}

int _roleRest(
  String focus,
  KbRole role,
  KbExercise exercise,
  KnowledgeBase kb,
) {
  switch (focus) {
    case 'upper_body':
      return role.restUpper;
    case 'legs':
      return role.restLower;
    case 'full_body':
      final region = kb.patternRegions[exercise.pattern];
      if (region == regionUpper) return role.restUpper;
      if (region == regionLower) return role.restLower;
      // `KnowledgeBase.fromJson` lo esclude per costruzione.
      throw StateError('pattern ${exercise.pattern} senza regione');
  }
  throw StateError('unsupported focus: $focus');
}

/// Recupero tra i giri di un superset: `compoundSupersetRestSeconds` se ogni
/// slot del blocco è `secondary` (una coppia di multiarticolari,
/// `P-SUPERSET-COMPOUND`) e la prescrizione lo dà, altrimenti
/// `supersetRestSeconds` (anche per un secondary con un isolamento). Con i
/// recuperi corti (`P-REST-SHORT`) un superset con un isolamento ha il suo.
int supersetRestFor(ChosenBlock block, KbPrescription prescription) {
  final short = prescription.supersetRestShort;
  if (short != null && block.slots.any((s) => s.slot.role == _roleAccessory)) {
    return short;
  }
  final compound = prescription.compoundSupersetRestSeconds;
  if (compound != null &&
      block.slots.isNotEmpty &&
      block.slots.every((s) => s.slot.role == _roleSecondary)) {
    return compound;
  }
  return prescription.supersetRestSeconds;
}

// Nome del ruolo dei complementari nelle prescrizioni (formato della KB).
const String _roleSecondary = 'secondary';
// Nome del ruolo degli isolamenti.
const String _roleAccessory = 'accessory';

/// Serie di [slot] con la prescrizione data: quelle dello slot se le ha
/// cambiate l'enfasi (`ChosenSlot.sets`), altrimenti quelle del ruolo; null se
/// il ruolo manca.
int? slotSets(ChosenSlot slot, KbPrescription prescription) {
  final role = prescription.roles[slot.slot.role];
  if (role == null) return null;
  return slot.sets ?? role.sets;
}

/// Ripetizioni di [slot] con il ruolo [role]: quelle dello slot
/// (`repsOverride`), altrimenti quelle del muscolo primario dell'esercizio
/// (`repsByMuscle`, `P-REPS-BY-MUSCLE`), altrimenti, per un isolamento della
/// rotazione, la fascia `ChosenSlot.rotation` (modulo la lunghezza) di
/// `repsRotation` (`P-REPS-ROTATION`), altrimenti quelle del ruolo. Il
/// risultato è sostituito dall'intervallo dell'esercizio quando il massimo va
/// oltre `repsCeiling` (`P-HINGE-FLOOR`) o il minimo scende sotto `repsFloor`
/// (`P-REPS-FLOOR`), e poi da quello dell'attrezzo (`repsFloorByEquipment` del
/// ruolo, `P-DUMBBELL-REPS`). Le stesse ripetizioni valgono per il piano e per la stima
/// della durata.
({int min, int max}) slotReps(ChosenSlot slot, KbRole role) {
  final reps = _withinExercise(
    slot,
    slot.slot.repsOverride ??
        role.repsByMuscle[slot.exercise.primaryMuscle] ??
        (rotatesReps(slot, role)
            ? role.repsRotation[slot.rotation % role.repsRotation.length]
            : (min: role.repsMin, max: role.repsMax)),
  );
  final floor = role.repsFloorByEquipment[slot.exercise.equipment];
  if (floor == null) return reps;
  return reps.min < floor.min || reps.min == floor.min && reps.max < floor.max
      ? floor
      : reps;
}

/// Vero se le serie di [slot] contano come pesanti per la quota della forza
/// (`heavySetShare`, `P-STRENGTH-REP-ZONE`): il massimo delle ripetizioni entro
/// [repsMax], o l'intervallo più basso che il suo attrezzo permette
/// (`P-DUMBBELL-REPS`).
bool isHeavySlot(ChosenSlot slot, KbRole role, int repsMax) {
  final max = slotReps(slot, role).max;
  if (max <= repsMax) return true;
  final floor = role.repsFloorByEquipment[slot.exercise.equipment];
  return floor != null && max <= floor.max;
}

({int min, int max}) _withinExercise(
  ChosenSlot slot,
  ({int min, int max}) base,
) {
  final ceiling = slot.exercise.repsCeiling;
  final floor = slot.exercise.repsFloor;
  if (ceiling != null && base.max > ceiling.max) return ceiling;
  if (floor != null && base.min < floor.min) return floor;
  return base;
}

/// Vero se [exercise] si può fare a [min]-[max] ripetizioni: non oltre il suo
/// `repsCeiling` né sotto il suo `repsFloor` (`P-HINGE-FLOOR`,
/// `P-REPS-FLOOR`).
bool fitsReps(KbExercise exercise, int min, int max) {
  final ceiling = exercise.repsCeiling;
  final floor = exercise.repsFloor;
  return (ceiling == null || max <= ceiling.max) &&
      (floor == null || min >= floor.min);
}

/// Vero se [slot] alterna le ripetizioni con la rotazione di [role]: un
/// isolamento senza `repsOverride` né fascia del suo muscolo primario.
bool rotatesReps(ChosenSlot slot, KbRole role) =>
    role.repsRotation.isNotEmpty &&
    slot.exercise.isIsolation &&
    slot.slot.repsOverride == null &&
    !role.repsByMuscle.containsKey(slot.exercise.primaryMuscle);

/// Vero se l'esercizio di [slot] fa il riscaldamento specifico, con i pattern
/// già incontrati nella seduta in [seenPatterns] (che aggiorna): sempre per un
/// ruolo `always`, solo per il primo multiarticolare di ogni pattern per
/// `firstCompoundOfPattern`. Il primo multiarticolare della seduta lo fa in
/// ogni caso (`P-WARMUP-FIRST-COMPOUND`): quando le limitazioni del profilo
/// saltano il principale, la seduta non resta senza. Un ruolo che non conta
/// nella durata (il finisher facoltativo) non lo fa per questa via.
bool warmupOf(KbRole role, ChosenSlot slot, Set<String> seenPatterns) {
  final firstOfPattern = seenPatterns.add(slot.exercise.pattern);
  if (slot.exercise.isCompound &&
      seenPatterns.add(_compoundSeen) &&
      role.countsTowardDuration) {
    return true;
  }
  if (slot.exercise.loadedIsolation != null && role.countsTowardDuration) {
    return true;
  }
  return switch (role.warmupMode) {
    KbWarmupMode.always => true,
    KbWarmupMode.firstCompoundOfPattern =>
      firstOfPattern && slot.exercise.isCompound,
    KbWarmupMode.never => false,
  };
}

// Segno, tra i pattern incontrati, che la seduta ha già un multiarticolare
// (nessun pattern della KB è vuoto).
const String _compoundSeen = '';

/// Tecnica dell'ultima serie di [slot] con l'esercizio scelto [exercise]
/// (vedi [lastSetFor]).
String? effectiveLastSet(KbSlot slot, KbExercise exercise, Profile profile) =>
    lastSetFor(slot.lastSet, exercise, profile);

// Valore dell'obiettivo del profilo (formato del contratto).
const String _goalStrength = 'strength';

/// Tecnica [lastSet] dello slot applicata a [exercise]: tolta se l'esercizio è
/// un multiarticolare pesante (`heavyCompound`) o rischioso vicino al cedimento
/// (`noFailure`) e, con l'obiettivo forza, se non è il cedimento. Drop set e
/// myo-reps valgono solo sugli isolamenti: su un altro esercizio diventano il
/// cedimento; i parziali in allungamento valgono solo sugli esercizi con
/// `lengthenedPartials` e altrove diventano il cedimento. L'esercizio resta in
/// ogni caso.
String? lastSetFor(String? lastSet, KbExercise exercise, Profile profile) {
  if (lastSet == null || exercise.heavyCompound || exercise.noFailure) {
    return null;
  }
  if (profile.goal == _goalStrength && lastSet != lastSetFailure) return null;
  if (extendedLastSets.contains(lastSet) && !exercise.isIsolation) {
    return lastSetFailure;
  }
  if (lastSet == lastSetLengthenedPartials && !exercise.lengthenedPartials) {
    return lastSetFailure;
  }
  return lastSet;
}

/// Minuti in più della tecnica dell'ultima serie di [slot]
/// (`timeBudget.techniqueMinutes` della prescrizione; 0 se manca).
int slotTechniqueMinutes(
  ChosenSlot slot,
  Profile profile,
  KbPrescription prescription,
) {
  final lastSet = effectiveLastSet(slot.slot, slot.exercise, profile);
  if (lastSet == null) return 0;
  return prescription.techniqueMinutes[lastSet] ?? 0;
}

/// Durata stimata, in minuti, di una seduta con focus [focus] e i blocchi
/// [blocks], nell'ordine: è la stima scritta in `estimatedDurationMin` e
/// quella con cui ogni passo controlla il limite del profilo (limite
/// incluso). Contano solo gli slot il cui ruolo conta nella durata
/// (`countsTowardDuration`, `P-CORE-FINISHER`); un ruolo assente non conta.
///
/// Con `timeBudget.perExercise` della prescrizione (`P-TIME-ESTIMATE`):
///
/// - un blocco singolo costa, per esercizio, serie × (esecuzione + recupero
///   del ruolo; l'esecuzione è una parte fissa più i secondi per ripetizione
///   per la media delle ripetizioni), più il riscaldamento se l'esercizio lo fa e il cambio di
///   esercizio;
/// - un superset costa le esecuzioni di tutte le serie, il recupero del
///   blocco una volta per giro (i giri sono le serie dell'esercizio che ne ha
///   di più) e, per esercizio, il riscaldamento e il cambio;
///
/// il totale in secondi si arrotonda per eccesso al minuto, poi si sommano i
/// minuti delle tecniche dell'ultima serie. Senza `perExercise` vale la stima
/// piatta: serie × `minutesPerSet` più le tecniche.
int sessionMinutes(
  String focus,
  Iterable<ChosenBlock> blocks,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb,
) {
  final model = prescription.perExercise;
  var techniqueMinutes = 0;
  var flatSets = 0;
  var seconds = 0;
  final seenPatterns = <String>{};
  for (final block in blocks) {
    final superset = block.type == 'superset';
    var rounds = 0;
    for (final slot in block.slots) {
      final role = prescription.roles[slot.slot.role];
      if (role == null) continue;
      final warmup = warmupOf(role, slot, seenPatterns);
      if (!role.countsTowardDuration) continue;
      // La stima è sulla settimana più lunga: con le serie della rampa.
      final sets = (slot.sets ?? role.sets) + (slot.rampSets ?? 0);
      techniqueMinutes += slotTechniqueMinutes(slot, profile, prescription);
      if (model == null) {
        flatSets += sets;
        continue;
      }
      final reps = slotReps(slot, role);
      seconds +=
          sets *
              model.executionSeconds(
                reps.min,
                reps.max,
                perSide: slot.exercise.perSide,
              ) +
          model.changeoverSeconds;
      if (warmup) seconds += model.warmupSeconds;
      if (superset) {
        if (sets > rounds) rounds = sets;
      } else {
        seconds += sets * restFor(focus, role, slot.exercise, kb);
      }
    }
    if (model != null && superset) {
      seconds += rounds * supersetRestFor(block, prescription);
    }
  }
  if (model == null) {
    return flatSets * prescription.minutesPerSet! + techniqueMinutes;
  }
  return (seconds + secondsPerMinute - 1) ~/ secondsPerMinute +
      techniqueMinutes;
}

// Costante di formato: secondi in un minuto.
const int secondsPerMinute = 60;

/// Come [sessionMinutes] per una seduta scelta.
int chosenSessionMinutes(
  ChosenSession session,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb,
) => sessionMinutes(
  session.session.focus,
  session.blocks,
  profile,
  prescription,
  kb,
);

/// Vero se [blocks] hanno già il numero massimo di esercizi per il livello del
/// profilo (`parameters/sessionFill`, `P-SESSION-MAX-EXERCISES`); il finisher
/// facoltativo non conta.
bool sessionIsFull(
  Iterable<ChosenBlock> blocks,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb, {
  bool needed = false,
}) {
  final most = needed
      ? kb.maxExercisesNeededFor(profile.experience)
      : kb.maxExercisesFor(profile.experience);
  if (most == null) return false;
  var n = 0;
  for (final b in blocks) {
    for (final s in b.slots) {
      if (!(prescription.roles[s.slot.role]?.optional ?? false)) n++;
    }
  }
  return n >= most;
}
