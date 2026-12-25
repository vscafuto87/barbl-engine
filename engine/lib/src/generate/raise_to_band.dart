import '../contract/profile.dart';
import '../kb/knowledge_base.dart';
import '../kb/models.dart';
import 'choose_exercises.dart';
import 'session_time.dart';
import 'superset_fill.dart';
import 'weekly_volume.dart';

// Valore dell'obiettivo del profilo (formato del contratto).
const String _goalStrength = 'strength';

/// Dopo le estensioni, nel tempo che resta: finché un muscolo della fascia è
/// sotto il minimo, una serie in più a un esercizio del piano che lo ha come
/// primario (`P-VOL-RAISE`), fino a `raiseMaxSets` serie. Parte dal muscolo
/// più lontano, in proporzione, dal minimo e dall'esercizio con meno serie.
/// Una serie entra solo se la seduta resta nel tempo scelto e nessun muscolo
/// supera il tetto della settimana (rampa compresa) o della seduta.
/// Con [pairToFit] (l'ultimo passo) la serie che da sola non ci sta entra se
/// due esercizi singoli della seduta si possono mettere in superset, con le
/// regole e il numero massimo di `P-SUPERSET-TRIM`, o se un isolamento di un
/// muscolo sopra il minimo le cede una serie o, da estensione, il posto. Alla fine il tempo che
/// resta dà serie ai muscoli grandi (`trimProtectedMuscles`), dal più lontano dal
/// tetto, senza altri superset. Con l'obiettivo forza, che non ha una fascia da
/// riempire, o senza il valore nella KB restituisce [sessions].
List<ChosenSession> raiseToBand(
  List<ChosenSession> sessions,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb, {
  bool pairToFit = false,
}) {
  final maxSets = kb.raiseMaxSets;
  final cap = kb.weeklyVolumeCapFor(profile.experience, profile.goal);
  if (maxSets == null || cap == null || profile.goal == _goalStrength) {
    return sessions;
  }
  final excluded = kb.volumeExcludedMuscles;
  final work = [
    for (final s in sessions)
      ChosenSession(s.session, [
        for (final b in s.blocks) ChosenBlock(b.type, b.label, [...b.slots]),
      ]),
  ];
  final touched = <int>{};
  final stuck = <String>{};
  // Con [pairToFit], quando nessun muscolo si può più portare al minimo, il
  // tempo che resta va ai muscoli grandi.
  var spare = false;
  final large = kb.trimProtectedMuscles;
  while (true) {
    final volume = weeklyVolume(work, prescription, kb);
    String? muscle;
    var worst = 0.0;
    for (final s in work) {
      for (final b in s.blocks) {
        for (final slot in b.slots) {
          final m = slot.exercise.primaryMuscle;
          if (stuck.contains(m) || excluded.contains(m)) continue;
          final num? target = spare
              ? (large.contains(m) ? cap : null)
              : kb.weeklyVolumeMinFor(m, profile.goal, profile.experience);
          if (target == null) continue;
          final gap = (target - (volume[m] ?? 0)) / target;
          if (gap > worst + 1e-9) {
            worst = gap;
            muscle = m;
          }
        }
      }
    }
    if (muscle == null) {
      if (spare || !pairToFit) break;
      spare = true;
      stuck.clear();
      continue;
    }
    final peak = weeklyVolume(work, prescription, kb, includeRamp: true);
    final options = <({int s, int b, int j, int sets})>[];
    for (var i = 0; i < work.length; i++) {
      final blocks = work[i].blocks;
      for (var b = 0; b < blocks.length; b++) {
        for (var j = 0; j < blocks[b].slots.length; j++) {
          final slot = blocks[b].slots[j];
          final role = prescription.roles[slot.slot.role];
          if (role == null ||
              role.optional ||
              !role.countsTowardDuration ||
              slot.exercise.primaryMuscle != muscle) {
            continue;
          }
          final sets = slot.sets ?? role.sets;
          if (sets + (slot.rampSets ?? 0) < kb.raiseMaxSetsFor(muscle)!) {
            options.add((s: i, b: b, j: j, sets: sets));
          }
        }
      }
    }
    options.sort((a, b) {
      final bySets = a.sets.compareTo(b.sets);
      if (bySets != 0) return bySets;
      final bySession = a.s.compareTo(b.s);
      if (bySession != 0) return bySession;
      final byBlock = a.b.compareTo(b.b);
      return byBlock != 0 ? byBlock : a.j.compareTo(b.j);
    });
    var raised = false;
    for (final at in options) {
      final slots = work[at.s].blocks[at.b].slots;
      final slot = slots[at.j];
      // Una serie in più non sbilancia un superset: al più una di differenza.
      // Un compagno indietro cresce con lui, se è un isolamento per un muscolo
      // fuori dalla fascia (le aperture posteriori con i polpacci).
      final behind = [
        for (final (k, o) in slots.indexed)
          if (at.sets - (o.sets ?? prescription.roles[o.slot.role]!.sets) > 0)
            k,
      ];
      if (behind.any(
        (k) =>
            !slots[k].exercise.isIsolation ||
            !excluded.contains(slots[k].exercise.primaryMuscle),
      )) {
        continue;
      }
      final next = Map<String, double>.of(peak);
      final growing = [slot, for (final k in behind) slots[k]];
      for (final g in growing) {
        addSets(next, g.exercise, 1, kb);
      }
      if (growing
          .expand(
            (g) => [g.exercise.primaryMuscle, ...g.exercise.secondaryMuscles],
          )
          .any((m) => (next[m] ?? 0) > cap + 1e-9)) {
        continue;
      }
      if (overSessionCap(
        sessionVolume(work[at.s].blocks, prescription, kb, includeRamp: true),
        slot.exercise,
        1,
        profile.goal,
        kb,
      )) {
        continue;
      }
      if (overAxialCap(work[at.s].blocks, slot.exercise, 1, prescription, kb)) {
        continue;
      }
      final before = [...slots];
      slots[at.j] = slot.withSets(at.sets + 1);
      for (final k in behind) {
        final o = slots[k];
        slots[k] = o.withSets(
          (o.sets ?? prescription.roles[o.slot.role]!.sets) + 1,
        );
      }
      if (chosenSessionMinutes(work[at.s], profile, prescription, kb) >
          profile.sessionDurationMin) {
        final paired = pairToFit && !spare
            ? pairedToFit(work[at.s], profile, prescription, kb)
            : null;
        final fitted =
            paired ??
            (pairToFit && !spare
                ? _withDonatedSets(
                    work[at.s],
                    muscle,
                    volume,
                    profile,
                    prescription,
                    kb,
                  )
                : null);
        if (fitted == null) {
          slots.setAll(0, before);
          continue;
        }
        work[at.s] = fitted;
      }
      touched.add(at.s);
      raised = true;
      break;
    }
    if (!raised) stuck.add(muscle);
  }
  return [
    for (var i = 0; i < work.length; i++)
      touched.contains(i) ? work[i] : sessions[i],
  ];
}

/// [session] con lo slot [j] del blocco [b] a [sets] serie; 0 = tolto.
ChosenSession withSlotSets(ChosenSession session, int b, int j, int sets) {
  final blocks = <ChosenBlock>[];
  for (var k = 0; k < session.blocks.length; k++) {
    final block = session.blocks[k];
    if (k != b) {
      blocks.add(block);
      continue;
    }
    final slots = [
      for (var n = 0; n < block.slots.length; n++)
        if (n != j)
          block.slots[n]
        else if (sets > 0)
          block.slots[n].withSets(sets),
    ];
    if (slots.isEmpty) continue;
    blocks.add(
      block.type == 'superset' && slots.length == 1
          ? ChosenBlock('single', null, slots)
          : ChosenBlock(block.type, block.label, slots),
    );
  }
  return ChosenSession(session.session, blocks);
}

/// [session] con meno serie agli isolamenti dei muscoli che ne hanno più del
/// minimo, quante ne servono per stare nel tempo (`P-VOL-RAISE`): una serie
/// alla volta fino al minimo per esercizio, poi un'estensione intera. Chi cede,
/// e chi lavora con lui, resta sopra il suo minimo e sopra [muscle], che riceve
/// la serie; altrimenti null. [volume] è quello della settimana prima della
/// serie nuova.
ChosenSession? _withDonatedSets(
  ChosenSession session,
  String muscle,
  Map<String, double> volume,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb,
) {
  final minSets = prescription.minSetsPerExercise;
  if (minSets == null) return null;
  final spared = {
    for (final id in profile.emphasis) ...?kb.emphases[id]?.muscles,
  };
  final excluded = kb.volumeExcludedMuscles;
  final vol = Map<String, double>.of(volume);
  var next = session;
  int setsOf(ChosenSlot s) => s.sets ?? prescription.roles[s.slot.role]!.sets;
  bool keeps(String m, double less) {
    if (excluded.contains(m)) return true;
    final floor =
        kb.weeklyVolumeMinFor(m, profile.goal, profile.experience) ?? 0;
    final now = vol[m] ?? 0;
    return now < floor ? false : now - less + 1e-9 >= floor;
  }

  while (true) {
    ({int b, int j, int sets})? best;
    var most = double.negativeInfinity;
    for (var b = 0; b < next.blocks.length; b++) {
      final slots = next.blocks[b].slots;
      for (var j = 0; j < slots.length; j++) {
        final slot = slots[j];
        final role = prescription.roles[slot.slot.role];
        final m = slot.exercise.primaryMuscle;
        if (role == null ||
            role.optional ||
            !role.countsTowardDuration ||
            !slot.exercise.isIsolation ||
            slot.fromEmphasis ||
            slot.guaranteed ||
            m == muscle ||
            spared.contains(m) ||
            // Un superset resta equilibrato.
            slots.any((o) => setsOf(o) > setsOf(slot))) {
          continue;
        }
        final sets = setsOf(slot);
        final int after;
        if (sets > minSets) {
          after = sets - 1;
        } else if (slot.fromExtension) {
          after = 0;
        } else {
          continue;
        }
        final given = sets - after;
        final left = (vol[m] ?? 0) - given * kb.primaryWeight;
        if (!keeps(m, given * kb.primaryWeight) ||
            !slot.exercise.secondaryMuscles
                .where((x) => x != muscle)
                .every((x) => keeps(x, given * kb.secondaryWeight)) ||
            left < (volume[muscle] ?? 0) + kb.primaryWeight) {
          continue;
        }
        if (left >= most) {
          most = left;
          best = (b: b, j: j, sets: after);
        }
      }
    }
    final at = best;
    if (at == null) return null;
    final slot = next.blocks[at.b].slots[at.j];
    addSets(vol, slot.exercise, at.sets - setsOf(slot), kb);
    next = withSlotSets(next, at.b, at.j, at.sets);
    if (chosenSessionMinutes(next, profile, prescription, kb) <=
        profile.sessionDurationMin) {
      return next;
    }
  }
}

/// [session] con due singoli in superset, se così sta nel tempo; altrimenti
/// null.
ChosenSession? pairedToFit(
  ChosenSession session,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb,
) {
  final most = kb.trimMaxSupersets ?? 0;
  if (session.blocks.where((b) => b.type == 'superset').length >= most) {
    return null;
  }
  final next = pairSingles(session.blocks, profile, prescription, kb);
  if (next == null) return null;
  final paired = ChosenSession(session.session, relabelSupersets(next));
  return chosenSessionMinutes(paired, profile, prescription, kb) <=
          profile.sessionDurationMin
      ? paired
      : null;
}
