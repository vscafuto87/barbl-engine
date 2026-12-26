import '../contract/profile.dart';
import '../kb/knowledge_base.dart';
import '../kb/models.dart';
import 'balance_pulls.dart' show pushesLead;
import 'choose_exercises.dart';
import 'raise_to_band.dart' show withSlotSets;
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
/// nessun muscolo supera il tetto, le tirate non finiscono dietro alle spinte e
/// chi comincia ha ancora un rematore che si ripete (`P-BEGINNER-REPEAT`).
List<ChosenSession> addLatWork(
  List<ChosenSession> sessions,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb,
) {
  final rule = kb.latWork;
  if (rule == null) return sessions;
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
  final cap =
      kb.weeklyVolumeCapFor(profile.experience, profile.goal) ??
      double.infinity;
  final pushPull = kb.pushPull;
  bool leads(List<ChosenSession> week) =>
      pushPull != null && pushesLead(week, pushPull, prescription, kb);
  // Prima chi non porta un muscolo sotto il minimo della fascia, o gli può
  // ridare le serie.
  for (final (r, strict) in [
    for (final strict in [true, false])
      for (final r in options) (r, strict),
  ]) {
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
      final swappedWeek = [...sessions]
        ..[r.i] = ChosenSession(
          session.session,
          [...session.blocks]
            ..[r.b] = ChosenBlock(
              block.type,
              block.label,
              [...block.slots]..[r.j] = swapped,
            ),
        );
      final whole = _givenBack(
        sessions,
        swappedWeek,
        profile,
        prescription,
        kb,
      );
      if (strict && whole == null) continue;
      final next = whole ?? swappedWeek;
      final after = weeklyVolume(next, prescription, kb, includeRamp: true);
      if (chosenSessionMinutes(next[r.i], profile, prescription, kb) >
              profile.sessionDurationMin ||
          missing(after) - before > rule.maxShortfall + 1e-9 ||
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

/// [after] con una serie in più agli isolamenti dei muscoli che lo scambio ha
/// portato sotto il minimo della fascia, che in [before] avevano; null se non
/// c'è posto.
List<ChosenSession>? _givenBack(
  List<ChosenSession> before,
  List<ChosenSession> after,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb,
) {
  final had = weeklyVolume(before, prescription, kb);
  var week = after;
  while (true) {
    final now = weeklyVolume(week, prescription, kb);
    bool under(String m, Map<String, double> volume) =>
        (volume[m] ?? 0) + 1e-9 <
        (kb.weeklyVolumeMinFor(m, profile.goal, profile.experience) ?? 0);
    final lost = [
      for (final m in had.keys)
        if (!under(m, had) && under(m, now)) m,
    ];
    if (lost.isEmpty) return week;
    final given = _oneMore(week, lost.first, profile, prescription, kb);
    if (given == null) return null;
    week = given;
  }
}

/// [week] con una serie in più a un isolamento di [muscle], dove c'è tempo.
List<ChosenSession>? _oneMore(
  List<ChosenSession> week,
  String muscle,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb,
) {
  for (final (i, s) in week.indexed) {
    for (final (b, block) in s.blocks.indexed) {
      for (final (j, slot) in block.slots.indexed) {
        final role = prescription.roles[slot.slot.role]!;
        final sets = (slot.sets ?? role.sets) + 1;
        if (!slot.exercise.isIsolation ||
            slot.exercise.primaryMuscle != muscle ||
            role.optional ||
            sets + (slot.rampSets ?? 0) > (kb.raiseMaxSetsFor(muscle) ?? 0)) {
          continue;
        }
        final more = withSlotSets(s, b, j, sets);
        if (chosenSessionMinutes(more, profile, prescription, kb) <=
            profile.sessionDurationMin) {
          return [...week]..[i] = more;
        }
      }
    }
  }
  return null;
}

// Ruolo dell'esercizio principale (formato della KB).
const String _roleMain = 'main';
