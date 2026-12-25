import '../contract/profile.dart';
import '../kb/knowledge_base.dart';
import '../kb/models.dart';
import 'choose_exercises.dart';
import 'raise_to_band.dart';
import 'week_guard.dart';
import 'weekly_volume.dart';

/// Per chi comincia il tempo disponibile non diventa volume
/// (`P-NOVICE-SESSION`): una seduta con più esercizi di `maxExercises` ne perde
/// uno, un isolamento del muscolo che nella settimana resta più sopra il suo minimo; una
/// con più serie di `maxSets` ne perde una alla volta, dal muscolo che ne ha di
/// più. Un muscolo dell'enfasi, l'unico isolamento per le braccia
/// (`P-ARMS-DIRECT`) e il finisher facoltativo non si toccano; nessun esercizio
/// scende sotto il minimo di serie, né un principale sotto quelle del ruolo.
/// Senza i due valori per il livello del profilo restituisce [sessions].
List<ChosenSession> trimSessions(
  List<ChosenSession> sessions,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb,
) {
  final mostSets = kb.maxSetsFor(profile.experience);
  final mostExercises = kb.maxExercisesFor(profile.experience);
  final minSets = prescription.minSetsPerExercise;
  if (mostSets == null || mostExercises == null || minSets == null) {
    return sessions;
  }
  final spared = {
    for (final id in profile.emphasis) ...?kb.emphases[id]?.muscles,
  };
  final work = [...sessions];
  for (var i = 0; i < work.length; i++) {
    var stay = false;
    while (true) {
      final counted = [
        for (final (b, block) in work[i].blocks.indexed)
          for (final (j, slot) in block.slots.indexed)
            if (prescription.roles[slot.slot.role] case final role?)
              if (!role.optional)
                (b: b, j: j, slot: slot, sets: slot.sets ?? role.sets),
      ];
      final sets = counted.fold(0, (n, s) => n + s.sets);
      final whole = !stay && counted.length > mostExercises;
      if (!whole && sets <= mostSets) break;
      final volume = weeklyVolume(work, prescription, kb);
      ChosenSession? best;
      var most = double.negativeInfinity;
      for (final c in counted) {
        final e = c.slot.exercise;
        final m = e.primaryMuscle;
        if (spared.contains(m) || c.slot.fromEmphasis) continue;
        final int left;
        if (whole) {
          if (!e.isIsolation || _onlyDirect(work, c.slot, kb)) continue;
          left = 0;
        } else {
          final least = c.slot.slot.role == _roleMain
              ? prescription.roles[_roleMain]!.sets
              : minSets;
          if (c.sets <= least) continue;
          left = c.sets - 1;
          // Un superset non resta sbilanciato: al più una serie di differenza.
          if (work[i].blocks[c.b].slots.any(
            (x) => (x.sets ?? prescription.roles[x.slot.role]!.sets) > left + 1,
          )) {
            continue;
          }
        }
        // Chi resta più sopra il suo minimo; i riempitivi prima di tutti.
        final after = kb.isFiller(e)
            ? double.infinity
            : (volume[m] ?? 0) -
                  (c.sets - left) * kb.primaryWeight -
                  kb.weeklyTargetFor(m, profile.goal, profile.experience) -
                  // E un muscolo dell'enfasi tiene anche il lavoro indiretto.
                  (e.secondaryMuscles.any(spared.contains)
                      ? _helpsEmphasis
                      : 0);
        // A parità l'ultimo della seduta.
        if (after >= most) {
          final next = withSlotSets(work[i], c.b, c.j, left);
          // Il tetto cede a chi resterebbe sotto il minimo o in una seduta
          // sola (`P-NO-NEW-GAP`).
          if (losesGround(
            work,
            [...work]..[i] = next,
            profile,
            prescription,
            kb,
          )) {
            continue;
          }
          most = after;
          best = next;
        }
      }
      if (best == null) {
        // Nessun esercizio può uscire: restano le serie.
        if (!whole || stay) break;
        stay = true;
        continue;
      }
      work[i] = best;
    }
  }
  return work;
}

/// Vero se [slot] è l'unico isolamento della settimana per un muscolo che ne
/// ha sempre uno.
bool _onlyDirect(List<ChosenSession> week, ChosenSlot slot, KnowledgeBase kb) =>
    kb.directMuscles.contains(slot.exercise.primaryMuscle) &&
    !week.any(
      (s) => s.blocks.any(
        (b) => b.slots.any(
          (x) =>
              !identical(x, slot) &&
              x.exercise.isIsolation &&
              x.exercise.primaryMuscle == slot.exercise.primaryMuscle,
        ),
      ),
    );

// Ordina dopo gli altri chi aiuta un muscolo dell'enfasi (non è un valore di
// dominio: più grande di qualsiasi volume settimanale).
const double _helpsEmphasis = 1000;
// Ruolo dell'esercizio principale (formato della KB).
const String _roleMain = 'main';
