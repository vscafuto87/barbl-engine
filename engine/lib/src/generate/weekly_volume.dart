import '../kb/knowledge_base.dart';
import '../kb/models.dart';
import 'choose_exercises.dart';

/// Serie settimanali per muscolo delle [sessions] con la prescrizione data,
/// contate in modo frazionario (`setWeights` della KB, `P-VOL-FRACTIONAL`): il
/// muscolo primario conta per intero, i secondari a metà. Uno slot il cui
/// ruolo manca nella prescrizione non conta (la prescrizione rifiuterà il
/// profilo). Con [skipEmphasis] gli slot aggiunti dall'enfasi non contano. Con
/// [includeRamp] contano anche le serie in più della rampa (la settimana più
/// carica del mesociclo).
Map<String, double> weeklyVolume(
  Iterable<ChosenSession> sessions,
  KbPrescription prescription,
  KnowledgeBase kb, {
  bool skipEmphasis = false,
  bool includeRamp = false,
}) {
  final totals = <String, double>{};
  for (final session in sessions) {
    for (final block in session.blocks) {
      for (final slot in block.slots) {
        final role = prescription.roles[slot.slot.role];
        if (role == null || (skipEmphasis && slot.fromEmphasis)) continue;
        addSets(
          totals,
          slot.exercise,
          (slot.sets ?? role.sets) + (includeRamp ? slot.rampSets ?? 0 : 0),
          kb,
        );
      }
    }
  }
  return totals;
}

/// Aggiunge a [totals] le serie frazionarie di [sets] serie di [exercise].
void addSets(
  Map<String, double> totals,
  KbExercise exercise,
  int sets,
  KnowledgeBase kb,
) {
  totals[exercise.primaryMuscle] =
      (totals[exercise.primaryMuscle] ?? 0) + sets * kb.primaryWeight;
  for (final m in exercise.secondaryMuscles) {
    totals[m] = (totals[m] ?? 0) + sets * kb.secondaryWeight;
  }
}

/// Serie frazionarie per muscolo di una seduta fatta dei blocchi [blocks]
/// (come [weeklyVolume]); con [includeRamp] contano anche le serie della
/// rampa.
Map<String, double> sessionVolume(
  Iterable<ChosenBlock> blocks,
  KbPrescription prescription,
  KnowledgeBase kb, {
  bool includeRamp = false,
}) {
  final totals = <String, double>{};
  for (final block in blocks) {
    for (final slot in block.slots) {
      final role = prescription.roles[slot.slot.role];
      if (role == null) continue;
      addSets(
        totals,
        slot.exercise,
        (slot.sets ?? role.sets) + (includeRamp ? slot.rampSets ?? 0 : 0),
        kb,
      );
    }
  }
  return totals;
}

// Valore dell'obiettivo del profilo (formato del contratto).
const String _goalStrength = 'strength';

/// Vero se [sets] serie in più di [exercise] in una seduta con il volume
/// [session] (vedi [sessionVolume]) portano un muscolo della fascia oltre il
/// tetto per seduta (`engineConstraints.sessionMaxPerMuscle` di
/// `parameters/belowBand`, `P-VOL-SESSION-CAP`). Vale solo per l'ipertrofia
/// (non con l'obiettivo forza) e non per i muscoli fuori dalla fascia
/// (`excludedMuscles`); falso se la KB non dà il tetto.
bool overSessionCap(
  Map<String, double> session,
  KbExercise exercise,
  int sets,
  String goal,
  KnowledgeBase kb,
) {
  if (kb.sessionMaxPerMuscle == null || goal == _goalStrength) return false;
  final next = Map<String, double>.of(session);
  addSets(next, exercise, sets, kb);
  final excluded = kb.volumeExcludedMuscles;
  return [exercise.primaryMuscle, ...exercise.secondaryMuscles].any(
    (m) =>
        !excluded.contains(m) && (next[m] ?? 0) > kb.sessionMaxFor(m)! + 1e-9,
  );
}

/// Vero se [exercise] è un multiarticolare che carica la zona di
/// `P-AXIAL-SESSION-CAP` (la zona lombare).
bool loadsAxially(KbExercise exercise, KnowledgeBase kb) =>
    exercise.isCompound && exercise.jointStress.contains(kb.axialArea);

/// Serie di [blocks] che caricano quella zona.
int axialSets(
  Iterable<ChosenBlock> blocks,
  KbPrescription prescription,
  KnowledgeBase kb,
) {
  var total = 0;
  for (final b in blocks) {
    for (final s in b.slots) {
      if (loadsAxially(s.exercise, kb)) {
        total += s.sets ?? prescription.roles[s.slot.role]?.sets ?? 0;
      }
    }
  }
  return total;
}

/// Vero se [sets] serie in più di [exercise] portano la seduta [blocks] oltre il
/// tetto di `P-AXIAL-SESSION-CAP`.
bool overAxialCap(
  Iterable<ChosenBlock> blocks,
  KbExercise exercise,
  int sets,
  KbPrescription prescription,
  KnowledgeBase kb,
) {
  final max = kb.axialMaxSets;
  return max != null &&
      loadsAxially(exercise, kb) &&
      axialSets(blocks, prescription, kb) + sets > max;
}
