import '../contract/profile.dart';
import '../kb/knowledge_base.dart';
import '../kb/models.dart';
import 'balance_pulls.dart' show pushesLead;
import 'choose_exercises.dart';
import 'session_time.dart';
import 'superset_fill.dart' show lastSetFitsSuperset;
import 'weekly_volume.dart';

/// Senza lat machine né sbarra il dorso lavora solo di rematori: uno di quelli
/// in più diventa un pullover (`latWork` di `parameters/belowBand`,
/// `P-LAT-WITHOUT-PULLDOWN`).
///
/// Vale se nessun esercizio della settimana ha uno dei pattern di `without` e i
/// rematori stanno in almeno `minSessions` sedute. Lascia il posto il rematore
/// con meno serie tra quelli che non sono il principale né pesanti e che la
/// settimana ripete (lo stesso esercizio o la stessa famiglia); a parità
/// l'ultimo. Le serie restano le sue, al più `maxSets`; la seduta tiene il suo
/// tempo, le serie che mancano ai muscoli non crescono più di `maxShortfall`,
/// nessun muscolo supera il tetto né quelli dell'enfasi perdono serie, le tirate non finiscono dietro alle spinte e
/// chi comincia ha ancora un rematore che si ripete (`P-BEGINNER-REPEAT`).
List<ChosenSession> addLatWork(
  List<ChosenSession> sessions,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb,
) {
  final rule = kb.latWork;
  if (rule == null) return sessions;
  final spared = {
    for (final id in profile.emphasis) ...?kb.emphases[id]?.muscles,
  };
  final rows = <({int i, int b, int j, ChosenSlot slot, int sets})>[];
  for (final (i, s) in sessions.indexed) {
    for (final (b, block) in s.blocks.indexed) {
      for (final (j, slot) in block.slots.indexed) {
        final pattern = slot.exercise.pattern;
        if (rule.without.contains(pattern)) return sessions;
        if (pattern != rule.from) continue;
        final role = prescription.roles[slot.slot.role]!;
        rows.add((i: i, b: b, j: j, slot: slot, sets: slot.sets ?? role.sets));
      }
    }
  }
  if ({for (final r in rows) r.i}.length < rule.minSessions) return sessions;
  final share = prescription.heavySetShare;
  bool repeats(Iterable<ChosenSlot> slots) {
    final ids = [for (final s in slots) s.exercise.id];
    return ids.toSet().length < ids.length;
  }

  final repeated = repeats([for (final r in rows) r.slot]);
  final options = [
    for (final r in rows)
      if ((share == null ||
              !isHeavySlot(
                r.slot,
                prescription.roles[r.slot.slot.role]!,
                share.repsMax,
              )) &&
          (profile.experience != experienceBeginner ||
              !repeated ||
              repeats([
                for (final o in rows)
                  if (!identical(o, r)) o.slot,
              ])) &&
          r.slot.slot.role != _roleMain &&
          r.slot.slot.repsOverride == null &&
          !r.slot.fromEmphasis &&
          rows.any(
            (o) =>
                !identical(o.slot, r.slot) &&
                (o.slot.exercise.id == r.slot.exercise.id ||
                    kb.sameFamily(o.slot.exercise.id, r.slot.exercise.id)),
          ))
        r,
  ]..sort((a, b) => a.sets != b.sets ? a.sets - b.sets : b.i - a.i);
  double missing(Map<String, double> volume) => volume.keys.fold(0, (n, m) {
    final gap =
        kb.weeklyTargetFor(m, profile.goal, profile.experience) - volume[m]!;
    return gap > 0 ? n + gap : n;
  });
  final volume = weeklyVolume(sessions, prescription, kb, includeRamp: true);
  final before = missing(volume);
  // Con un'enfasi gli altri muscoli hanno già ceduto quel che potevano.
  final maxShortfall = spared.isEmpty ? rule.maxShortfall : 0.0;
  final cap =
      kb.weeklyVolumeCapFor(profile.experience, profile.goal) ??
      double.infinity;
  final pushPull = kb.pushPull;
  bool leads(List<ChosenSession> week) =>
      pushPull != null && pushesLead(week, pushPull, prescription, kb);
  for (final r in options) {
    final session = sessions[r.i];
    final block = session.blocks[r.b];
    final slot = r.slot.slot
        .withCandidates(rule.candidates)
        .withRole(rule.role, rule.pattern);
    for (final e in withoutAvoided(
      availableCandidates(slot, profile, kb),
      profile,
    )) {
      final swapped = ChosenSlot(
        slot,
        e,
        sets: r.sets > rule.maxSets ? rule.maxSets : r.sets,
        rules: r.slot.rules,
      );
      if (block.slots.length > 1 &&
          (!lastSetFitsSuperset(swapped, profile) ||
              !block.slots.indexed.every(
                (o) =>
                    o.$1 == r.j ||
                    (kb.nearby(
                          o.$2.exercise,
                          e,
                          equipment: profile.equipment,
                        ) &&
                        !e.secondaryMuscles.contains(
                          o.$2.exercise.primaryMuscle,
                        )),
              ))) {
        continue;
      }
      final next = [...sessions]
        ..[r.i] = ChosenSession(
          session.session,
          [...session.blocks]
            ..[r.b] = ChosenBlock(
              block.type,
              block.label,
              [...block.slots]..[r.j] = swapped,
            ),
        );
      final after = weeklyVolume(next, prescription, kb, includeRamp: true);
      if (chosenSessionMinutes(next[r.i], profile, prescription, kb) >
              profile.sessionDurationMin ||
          missing(after) - before > maxShortfall + 1e-9 ||
          spared.any((m) => (after[m] ?? 0) < (volume[m] ?? 0)) ||
          after.entries.any(
            (e) => e.value > cap + 1e-9 && e.value > (volume[e.key] ?? 0),
          ) ||
          (!leads(sessions) && leads(next))) {
        continue;
      }
      return next;
    }
  }
  return sessions;
}

// Ruolo dell'esercizio principale (formato della KB).
const String _roleMain = 'main';
