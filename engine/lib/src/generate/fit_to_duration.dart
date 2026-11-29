import '../contract/profile.dart';
import '../kb/knowledge_base.dart';
import '../kb/models.dart';
import 'choose_exercises.dart';
import 'session_time.dart';

/// Priorità di rimozione per ruolo: il numero più basso si toglie per primo.
/// I ruoli `main` non si tolgono mai; il finisher facoltativo (`core`) è il
/// primo a saltare se il suo ruolo conta nella durata (con
/// `countsTowardDuration: false` non si toglie mai, `P-CORE-FINISHER`). Sono nomi di ruolo del formato del
/// template, non numeri di dominio.
const Map<String, int> _removalOrder = {
  'core': 0,
  'accessory': 1,
  'secondary': 2,
};

/// Passo 2b: se una seduta supera `sessionDurationMin` secondo
/// [sessionMinutes], la accorcia finché ci sta (`P-TIME-TRIM`): prima toglie
/// serie, una alla volta, agli esercizi non principali fino a
/// `timeBudget.minSetsPerExercise` (`P-SETS-MIN-2`; senza il campo non ne
/// toglie), poi toglie slot. In entrambi i casi nell'ordine dei ruoli: prima il
/// finisher facoltativo, poi gli isolamenti, poi i complementari, sempre
/// l'ultimo della seduta; gli esercizi principali restano interi. Un superset che resta con un solo slot diventa un
/// blocco singolo; un blocco vuoto sparisce. Se anche così la seduta non ci
/// sta, resta com'è e la prescrizione rifiuta il profilo per la durata.
List<ChosenSession> fitToDuration(
  List<ChosenSession> sessions,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb,
) {
  return [for (final s in sessions) _fit(s, profile, prescription, kb)];
}

ChosenSession _fit(
  ChosenSession session,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb,
) {
  final blocks = [
    for (final b in session.blocks) ChosenBlock(b.type, b.label, [...b.slots]),
  ];
  // Un ruolo assente: la prescrizione rifiuterà il profilo.
  if (blocks.any(
    (b) => b.slots.any((s) => prescription.roles[s.slot.role] == null),
  )) {
    return session;
  }
  while (true) {
    // Le tecniche dell'ultima serie seguono lo slot: se lo slot salta, salta
    // anche il loro tempo.
    final minutes = sessionMinutes(
      session.session.focus,
      blocks,
      profile,
      prescription,
      kb,
    );
    if (minutes <= profile.sessionDurationMin) break;
    // Prima una serie in meno all'ultimo slot, nell'ordine della seduta, del
    // ruolo più sacrificabile che ha ancora serie sopra il minimo.
    final minSets = prescription.minSetsPerExercise;
    if (minSets != null) {
      int? lowBlock;
      int? lowSlot;
      var lowRank = 1 << 30;
      for (var i = 0; i < blocks.length; i++) {
        for (var j = 0; j < blocks[i].slots.length; j++) {
          final slot = blocks[i].slots[j];
          final rank = _removalOrder[slot.slot.role];
          final role = prescription.roles[slot.slot.role];
          if (rank == null || role == null || !role.countsTowardDuration) {
            continue;
          }
          if ((slot.sets ?? role.sets) <= minSets) continue;
          if (rank <= lowRank) {
            lowRank = rank;
            lowBlock = i;
            lowSlot = j;
          }
        }
      }
      if (lowBlock != null && lowSlot != null) {
        final slot = blocks[lowBlock].slots[lowSlot];
        final sets = slot.sets ?? prescription.roles[slot.slot.role]!.sets;
        blocks[lowBlock].slots[lowSlot] = slot.withSets(sets - 1);
        continue;
      }
    }
    // Poi l'ultimo slot, nell'ordine della seduta, del ruolo più sacrificabile.
    int? bestBlock;
    int? bestSlot;
    var bestRank = 1 << 30;
    for (var i = 0; i < blocks.length; i++) {
      for (var j = 0; j < blocks[i].slots.length; j++) {
        final roleId = blocks[i].slots[j].slot.role;
        final rank = _removalOrder[roleId];
        if (rank == null) continue;
        // Uno slot che non conta nella durata non si toglie per il tempo.
        if (!(prescription.roles[roleId]?.countsTowardDuration ?? true)) {
          continue;
        }
        if (rank <= bestRank) {
          bestRank = rank;
          bestBlock = i;
          bestSlot = j;
        }
      }
    }
    if (bestBlock == null || bestSlot == null) return session;
    blocks[bestBlock].slots.removeAt(bestSlot);
    if (blocks[bestBlock].slots.isEmpty) {
      blocks.removeAt(bestBlock);
    } else if (blocks[bestBlock].type == 'superset' &&
        blocks[bestBlock].slots.length == 1) {
      final only = blocks[bestBlock];
      blocks[bestBlock] = ChosenBlock('single', null, only.slots);
    }
  }
  return ChosenSession(session.session, blocks);
}
