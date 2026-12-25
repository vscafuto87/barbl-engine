import '../contract/profile.dart';
import '../kb/knowledge_base.dart';
import '../kb/models.dart';
import 'choose_exercises.dart';
import 'weekly_volume.dart';

/// Un isolamento passa a un altro muscolo quando il primo ne ha già abbastanza e
/// il secondo vive solo di lavoro indiretto (`shareIsolation` di
/// `parameters/belowBand`, `P-REAR-DELTS`): una delle alzate laterali diventa
/// un'apertura posteriore, con le stesse serie e lo stesso recupero, quindi
/// senza tempo in più.
///
/// Vale se il primo muscolo ha almeno `fromAtLeast` serie in un isolamento di
/// almeno due sedute, il secondo al più `toAtMost`, e dopo lo scambio il primo
/// resta sopra `keepFrom`. Si scambia l'isolamento con meno serie; a parità
/// quello che non è garantito, poi l'ultimo. Un muscolo dell'enfasi non cede.
List<ChosenSession> shareIsolation(
  List<ChosenSession> sessions,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb,
) {
  final rule = kb.shareIsolation;
  if (rule == null) return sessions;
  final spared = {
    for (final id in profile.emphasis) ...?kb.emphases[id]?.muscles,
  };
  if (spared.contains(rule.from) && !spared.contains(rule.to)) return sessions;
  final volume = weeklyVolume(sessions, prescription, kb);
  final from = volume[rule.from] ?? 0;
  if (from + 1e-9 < rule.fromAtLeast ||
      (volume[rule.to] ?? 0) > rule.toAtMost + 1e-9) {
    return sessions;
  }
  final options = <({int i, int b, int j, int sets, bool guaranteed})>[];
  final days = <int>{};
  for (final (i, session) in sessions.indexed) {
    for (final (b, block) in session.blocks.indexed) {
      for (final (j, slot) in block.slots.indexed) {
        if (!slot.exercise.isIsolation ||
            slot.exercise.primaryMuscle != rule.from) {
          continue;
        }
        days.add(i);
        final sets = slot.sets ?? prescription.roles[slot.slot.role]!.sets;
        if (from - sets * kb.primaryWeight + 1e-9 < rule.keepFrom) continue;
        options.add((
          i: i,
          b: b,
          j: j,
          sets: sets,
          guaranteed: slot.guaranteed,
        ));
      }
    }
  }
  if (days.length < 2) return sessions;
  options.sort((x, y) {
    if (x.sets != y.sets) return x.sets - y.sets;
    if (x.guaranteed != y.guaranteed) return x.guaranteed ? 1 : -1;
    return y.i - x.i;
  });
  for (final o in options) {
    final session = sessions[o.i];
    final block = session.blocks[o.b];
    final slot = block.slots[o.j];
    final pool = withoutAvoided(
      availableCandidates(
        slot.slot.withCandidates(rule.candidates),
        profile,
        kb,
      ),
      profile,
    );
    final here = [
      for (final s in session.blocks.expand((b) => b.slots)) s.exercise.id,
    ];
    for (final e in withoutFamily(pool, here, kb)) {
      final fits = block.slots.indexed.every(
        (s) =>
            s.$1 == o.j ||
            (kb.nearby(s.$2.exercise, e, equipment: profile.equipment) &&
                s.$2.exercise.primaryMuscle != rule.to &&
                !s.$2.exercise.secondaryMuscles.contains(rule.to)),
      );
      if (!fits) continue;
      final slots = [...block.slots]..[o.j] = slot.withExercise(e);
      final blocks = [...session.blocks]
        ..[o.b] = ChosenBlock(block.type, block.label, slots);
      return [...sessions]..[o.i] = ChosenSession(session.session, blocks);
    }
  }
  return sessions;
}
