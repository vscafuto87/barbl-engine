import '../contract/profile.dart';
import '../kb/knowledge_base.dart';
import '../kb/models.dart';
import 'choose_exercises.dart';
import 'result.dart';
import 'select_template.dart' show pickForExperience;
import 'session_time.dart';

/// Esercizio con la prescrizione applicata.
class PrescribedExercise {
  PrescribedExercise({
    required this.exercise,
    required this.role,
    required this.sets,
    required this.repsMin,
    required this.repsMax,
    required this.restSeconds,
    required this.warmup,
    required this.rirFollowsMesocycle,
    required this.askLoad,
    this.fromEmphasis = false,
    this.fromExtension = false,
    this.optional = false,
    this.ruleIds = const [],
    this.lastSet,
    this.rampSets,
  });

  final KbExercise exercise;
  final String role;
  final int sets;
  final int repsMin;
  final int repsMax;

  /// Nullo per gli esercizi di un superset: il recupero è del blocco.
  final int? restSeconds;
  final bool warmup;
  final bool rirFollowsMesocycle;
  final bool askLoad;

  /// Vero per gli esercizi aggiunti dall'enfasi del profilo.
  final bool fromEmphasis;

  /// Vero per gli esercizi aggiunti per usare il tempo che resta.
  final bool fromExtension;

  /// Facoltativo per il ruolo (`optional` del piano 3.1).
  final bool optional;

  /// Regole del ruolo da citare nell'esercizio.
  final List<String> ruleIds;

  /// Tecnica dell'ultima serie (`lastSet` del piano 3.2), nulla se non c'è.
  final String? lastSet;

  /// Serie in più della rampa del volume (`rampSets` del piano 3.5).
  final int? rampSets;
}

/// Blocco con la prescrizione applicata.
class PrescribedBlock {
  PrescribedBlock(this.type, this.label, this.restSeconds, this.exercises);

  final String type;
  final String? label;

  /// Solo per i superset.
  final int? restSeconds;
  final List<PrescribedExercise> exercises;
}

/// Seduta con la prescrizione applicata e la durata stimata.
class PrescribedSession {
  PrescribedSession({
    required this.id,
    required this.nameIt,
    required this.focus,
    required this.estimatedDurationMin,
    required this.blocks,
  });

  final String id;
  final String nameIt;
  final String focus;
  final int estimatedDurationMin;
  final List<PrescribedBlock> blocks;
}

/// La prima prescrizione (per `id`) che vale per l'obiettivo del profilo,
/// con la stessa regola dei template per l'esperienza: prima quella che
/// dichiara l'esperienza del profilo, poi quella senza `experience`.
Result<KbPrescription> selectPrescription(Profile profile, KnowledgeBase kb) {
  final ordered = [
    for (final p in kb.prescriptions)
      if (p.appliesTo.contains(profile.goal)) p,
  ]..sort((a, b) => a.id.compareTo(b.id));
  final chosen = pickForExperience(ordered, profile, (p) => p.experience);
  if (chosen != null) {
    return Ok(
      chosen
          .forGoal(profile.goal)
          .forExperience(profile.experience)
          .forEquipment(profile.equipment),
    );
  }
  return Rejected(
    NotCovered(
      NotCoveredReason.goal,
      'no prescription for goal=${profile.goal}',
    ),
  );
}

/// Passo 3: serie, ripetizioni e recuperi dalla prescrizione dell'obiettivo,
/// poi controllo della durata (limite incluso). Le serie non si toccano: gli
/// slot in eccesso li ha già tolti `fitToDuration`. Con [short] le sedute che
/// con i recuperi di sempre superano il tempo hanno quelli corti
/// (`P-REST-SHORT`).
Result<List<PrescribedSession>> prescribe(
  List<ChosenSession> chosen,
  Profile profile,
  KnowledgeBase kb, {
  KbPrescription? short,
}) {
  final selected = selectPrescription(profile, kb);
  if (selected is Rejected<KbPrescription>) return Rejected(selected.reason);
  final normal = (selected as Ok<KbPrescription>).value;
  final citeShort =
      short != null &&
      kb.rationales.any((r) => r.ruleId == restShortRuleId && r.inPlan);

  final sessions = <PrescribedSession>[];
  for (final cs in chosen) {
    final focus = cs.session.focus;
    // Il focus dipende solo dal template, che `bundle` ha già validato: un
    // valore sconosciuto è un errore di programmazione, non un profilo.
    if (!supportedFocuses.contains(focus)) {
      throw StateError('unsupported focus: $focus');
    }
    // I recuperi corti solo nelle sedute che senza non stanno nel tempo.
    final prescription =
        short != null &&
            cs.blocks.every(
              (b) => b.slots.every((s) => normal.roles[s.slot.role] != null),
            ) &&
            sessionMinutes(focus, cs.blocks, profile, normal, kb) >
                profile.sessionDurationMin
        ? short
        : normal;
    final blocks = <PrescribedBlock>[];
    // Pattern già incontrati nella seduta, per il riscaldamento del primo
    // multiarticolare di ogni pattern.
    final seenPatterns = <String>{};
    for (final cb in relabelSupersets(cs.blocks)) {
      final isSuperset = cb.type == 'superset';
      final exercises = <PrescribedExercise>[];
      for (final chosenSlot in cb.slots) {
        final slot = chosenSlot.slot;
        final role = prescription.roles[slot.role];
        if (role == null) {
          // Dipende dall'obiettivo del profilo: è un rifiuto, non un'eccezione.
          return Rejected(
            NotCovered(
              NotCoveredReason.goal,
              'role ${slot.role} missing in prescription ${prescription.id} '
              '(session ${cs.session.id})',
            ),
          );
        }
        final reps = slotReps(chosenSlot, role);
        final int? rest = isSuperset
            ? null
            : restFor(focus, role, chosenSlot.exercise, kb);
        final shorter =
            citeShort &&
            (isSuperset
                ? supersetRestFor(cb, prescription) <
                      supersetRestFor(cb, normal)
                : rest! <
                      restFor(
                        focus,
                        normal.roles[slot.role]!,
                        chosenSlot.exercise,
                        kb,
                      ));
        final warmup = warmupOf(role, chosenSlot, seenPatterns);
        exercises.add(
          PrescribedExercise(
            exercise: chosenSlot.exercise,
            role: slot.role,
            sets: chosenSlot.sets ?? role.sets,
            repsMin: reps.min,
            repsMax: reps.max,
            restSeconds: rest,
            warmup: warmup,
            rirFollowsMesocycle: role.rirFollowsMesocycle,
            askLoad: slot.askLoad,
            fromEmphasis: chosenSlot.fromEmphasis,
            fromExtension: chosenSlot.fromExtension,
            optional: role.optional,
            ruleIds: [
              ...role.ruleIds,
              ...chosenSlot.rules,
              if (shorter) restShortRuleId,
            ],
            lastSet: effectiveLastSet(slot, chosenSlot.exercise, profile),
            rampSets: chosenSlot.rampSets,
          ),
        );
      }
      blocks.add(
        PrescribedBlock(
          cb.type,
          cb.label,
          isSuperset ? supersetRestFor(cb, prescription) : null,
          exercises,
        ),
      );
    }
    final minutes = sessionMinutes(focus, cs.blocks, profile, prescription, kb);
    if (minutes > profile.sessionDurationMin) {
      return Rejected(
        NotCovered(
          NotCoveredReason.duration,
          'session=${cs.session.id} estimated=$minutes min '
          'exceeds limit=${profile.sessionDurationMin} min',
        ),
      );
    }
    sessions.add(
      PrescribedSession(
        id: cs.session.id,
        nameIt: cs.session.nameIt,
        focus: focus,
        estimatedDurationMin: minutes,
        blocks: blocks,
      ),
    );
  }
  return Ok(sessions);
}
