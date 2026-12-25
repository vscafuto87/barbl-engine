import '../contract/profile.dart';
import '../kb/knowledge_base.dart';
import '../kb/models.dart';
import 'assemble_plan.dart';
import 'choose_exercises.dart';
import 'session_time.dart';
import 'superset_fill.dart' show lastSetFitsSuperset;
import 'weekly_volume.dart';

/// Le regole di `shareIsolation`, una dopo l'altra: vedi [_shared].
List<ChosenSession> shareIsolation(
  List<ChosenSession> sessions,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb,
  KbTemplate template,
) {
  var work = sessions;
  for (final rule in kb.shareIsolation) {
    work = _shared(
      work,
      profile,
      prescription,
      kb,
      template,
      from: rule.from,
      to: rule.to,
      fromAtLeast: rule.fromAtLeast,
      toAtMost: rule.toAtMost,
      keepFrom: rule.keepFrom,
      leadAtLeast: rule.leadAtLeast,
      toMaxSessions: rule.toMaxSessions,
      candidates: rule.candidates,
    );
  }
  return work;
}

/// Un isolamento passa a un altro muscolo quando il primo ne ha già abbastanza e
/// il secondo vive solo di lavoro indiretto (`shareIsolation` di
/// `parameters/belowBand`, `P-REAR-DELTS`): una delle alzate laterali diventa
/// un'apertura posteriore, con le stesse serie e lo stesso recupero, quindi
/// senza tempo in più.
///
/// Vale se il primo muscolo ha almeno `fromAtLeast` serie in un isolamento di
/// almeno due sedute, il secondo al più `toAtMost`, e dopo lo scambio il primo
/// resta sopra `keepFrom`. Con `toMaxSessions` il secondo muscolo deve avere al
/// più tante sedute, e almeno `leadAtLeast` serie meno del primo: un'alzata
/// laterale diventa la seconda seduta per i polpacci (`P-CALVES-SPREAD`), mai in
/// una seduta che li allena già. Si scambia l'isolamento con meno serie; a parità
/// quello che non è garantito, poi l'ultimo. Un muscolo dell'enfasi non cede.
List<ChosenSession> _shared(
  List<ChosenSession> sessions,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb,
  KbTemplate template, {
  required String from,
  required String to,
  required double fromAtLeast,
  required double toAtMost,
  required double keepFrom,
  required double leadAtLeast,
  required int? toMaxSessions,
  required List<String> candidates,
}) {
  final spared = {
    for (final id in profile.emphasis) ...?kb.emphases[id]?.muscles,
  };
  if (spared.contains(from) && !spared.contains(to)) return sessions;
  final volume = weeklyVolume(sessions, prescription, kb);
  final now = volume[from] ?? 0;
  final other = volume[to] ?? 0;
  if (now + 1e-9 < fromAtLeast ||
      other > toAtMost + 1e-9 ||
      now - other + 1e-9 < leadAtLeast) {
    return sessions;
  }
  final has = [
    for (final s in sessions)
      s.blocks
          .expand((b) => b.slots)
          .any((x) => x.exercise.primaryMuscle == to),
  ];
  // Le sedute del giorno prima o dopo, nel calendario del template.
  final calendar = template.defaultSchedule;
  int? dayOf(int i) {
    for (final (n, day) in weekDays.indexed) {
      if (calendar[day] == sessions[i].session.id) return n;
    }
    return null;
  }

  bool nextTo(int i) {
    final day = dayOf(i);
    return day != null &&
        [
          for (var k = 0; k < sessions.length; k++)
            if (has[k]) ?dayOf(k),
        ].any((d) => (d - day).abs() == 1);
  }

  if (toMaxSessions != null && has.where((h) => h).length > toMaxSessions) {
    return sessions;
  }
  final options = <({int i, int b, int j, int sets, bool guaranteed})>[];
  final days = <int>{};
  for (final (i, session) in sessions.indexed) {
    for (final (b, block) in session.blocks.indexed) {
      for (final (j, slot) in block.slots.indexed) {
        if (!slot.exercise.isIsolation || slot.exercise.primaryMuscle != from) {
          continue;
        }
        days.add(i);
        final sets = slot.sets ?? prescription.roles[slot.slot.role]!.sets;
        if (toMaxSessions != null && (has[i] || nextTo(i))) continue;
        if (now - sets * kb.primaryWeight + 1e-9 < keepFrom) continue;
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
      availableCandidates(slot.slot.withCandidates(candidates), profile, kb),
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
                s.$2.exercise.primaryMuscle != to &&
                !s.$2.exercise.secondaryMuscles.contains(to)),
      );
      if (!fits) continue;
      final swapped = slot.withExercise(e);
      if (block.slots.length > 1 && !lastSetFitsSuperset(swapped, profile)) {
        continue;
      }
      final slots = [...block.slots]..[o.j] = swapped;
      final blocks = [...session.blocks]
        ..[o.b] = ChosenBlock(block.type, block.label, slots);
      final next = ChosenSession(session.session, blocks);
      // Ripetizioni diverse possono costare qualche secondo in più.
      if (chosenSessionMinutes(next, profile, prescription, kb) >
          profile.sessionDurationMin) {
        continue;
      }
      return [...sessions]..[o.i] = next;
    }
  }
  return sessions;
}
