import '../contract/profile.dart';
import '../kb/knowledge_base.dart';
import '../kb/models.dart';
import 'choose_exercises.dart';
import 'session_time.dart';
import 'weekly_volume.dart';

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
/// [sessionMinutes], la accorcia finché ci sta (`P-TIME-TRIM`). A ogni passo,
/// tra gli slot non principali delle sedute ancora troppo lunghe, sceglie
/// quello il cui muscolo primario ha più serie frazionarie nella settimana (un
/// muscolo fuori dalla fascia, `excludedMuscles`, prima di tutti): così il
/// taglio pesa sui muscoli che hanno già più lavoro, spesso le braccia che
/// ricevono anche volume indiretto dai multiarticolari, e non lascia senza
/// lavoro un muscolo grande. A parità di volume vale l'ordine dei ruoli (prima
/// il finisher facoltativo che conta nel tempo, poi gli isolamenti, poi i
/// complementari) e poi l'ultimo della seduta. Allo slot scelto toglie una
/// serie se ne ha più di `timeBudget.minSetsPerExercise` (`P-SETS-MIN-2`),
/// altrimenti lo toglie. Gli esercizi principali restano interi. Un superset
/// che resta con un solo slot diventa un blocco singolo; un blocco vuoto
/// sparisce. Se una seduta non ci sta nemmeno così, resta com'è e la
/// prescrizione rifiuta il profilo per la durata.
List<ChosenSession> fitToDuration(
  List<ChosenSession> sessions,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb,
) {
  bool missingRole(ChosenSession s) => s.blocks.any(
    (b) => b.slots.any((x) => prescription.roles[x.slot.role] == null),
  );
  final work = [
    for (final s in sessions)
      ChosenSession(s.session, [
        for (final b in s.blocks) ChosenBlock(b.type, b.label, [...b.slots]),
      ]),
  ];
  final touched = <int>{};
  final stuck = <int>{};
  final excluded = kb.volumeExcludedMuscles;
  final minSets = prescription.minSetsPerExercise;
  bool over(int i) =>
      !missingRole(work[i]) &&
      !stuck.contains(i) &&
      sessionMinutes(
            work[i].session.focus,
            work[i].blocks,
            profile,
            prescription,
            kb,
          ) >
          profile.sessionDurationMin;

  while (true) {
    final overIdx = [
      for (var i = 0; i < work.length; i++)
        if (over(i)) i,
    ];
    if (overIdx.isEmpty) break;
    final volume = weeklyVolume(work, prescription, kb);
    ({int s, int b, int j})? best;
    var bestVolume = double.negativeInfinity;
    var bestRank = 1 << 30;
    for (final i in overIdx) {
      final blocks = work[i].blocks;
      for (var b = 0; b < blocks.length; b++) {
        for (var j = 0; j < blocks[b].slots.length; j++) {
          final slot = blocks[b].slots[j];
          final rank = _removalOrder[slot.slot.role];
          final role = prescription.roles[slot.slot.role];
          // Uno slot che non conta nella durata non si toglie per il tempo.
          if (rank == null || role == null || !role.countsTowardDuration) {
            continue;
          }
          final m = slot.exercise.primaryMuscle;
          final v = excluded.contains(m) ? double.infinity : (volume[m] ?? 0);
          final better =
              v > bestVolume ||
              (v == bestVolume && rank < bestRank) ||
              (v == bestVolume && rank == bestRank);
          if (better) {
            bestVolume = v;
            bestRank = rank;
            best = (s: i, b: b, j: j);
          }
        }
      }
    }
    final at = best;
    if (at == null) {
      // Nessuno slot da accorciare nelle sedute troppo lunghe: restano come
      // sono (la prescrizione rifiuterà il profilo).
      for (final i in overIdx) {
        stuck.add(i);
      }
      continue;
    }
    touched.add(at.s);
    final blocks = work[at.s].blocks;
    final slot = blocks[at.b].slots[at.j];
    final sets = slot.sets ?? prescription.roles[slot.slot.role]!.sets;
    if (minSets != null && sets > minSets) {
      blocks[at.b].slots[at.j] = slot.withSets(sets - 1);
      continue;
    }
    blocks[at.b].slots.removeAt(at.j);
    if (blocks[at.b].slots.isEmpty) {
      blocks.removeAt(at.b);
    } else if (blocks[at.b].type == 'superset' &&
        blocks[at.b].slots.length == 1) {
      final only = blocks[at.b];
      blocks[at.b] = ChosenBlock('single', null, only.slots);
    }
  }
  return [
    for (var i = 0; i < work.length; i++)
      if (stuck.contains(i) || !touched.contains(i)) sessions[i] else work[i],
  ];
}
