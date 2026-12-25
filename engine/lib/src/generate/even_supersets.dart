import '../contract/profile.dart';
import '../kb/knowledge_base.dart';
import '../kb/models.dart';
import 'choose_exercises.dart';
import 'raise_to_band.dart';
import 'session_time.dart';
import 'week_guard.dart';
import 'weekly_volume.dart';

/// Alla fine i due esercizi di un superset hanno le stesse serie o una di
/// differenza (`P-SUPERSET-TRIM`): chi ne ha due o più in meno ne riceve, se la
/// seduta resta nel tempo e nessun muscolo supera il tetto; altrimenti le cede
/// l'isolamento che ne ha di più. Una serie alla volta. Se così un muscolo
/// perde quello che non può perdere ([losesGround]) il superset si divide, se
/// c'è tempo, o resta com'è.
List<ChosenSession> evenSupersets(
  List<ChosenSession> sessions,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb,
) {
  final minSets = prescription.minSetsPerExercise;
  final most = kb.raiseMaxSets;
  if (minSets == null || most == null) return sessions;
  final cap = kb.weeklyVolumeCapFor(profile.experience, profile.goal);
  int setsOf(ChosenSlot s) => s.sets ?? prescription.roles[s.slot.role]!.sets;
  bool fits(ChosenSession s) =>
      chosenSessionMinutes(s, profile, prescription, kb) <=
      profile.sessionDurationMin;
  bool under(List<ChosenSession> week) =>
      cap == null ||
      weeklyVolume(
        week,
        prescription,
        kb,
        includeRamp: true,
      ).values.every((v) => v <= cap + 1e-9);

  final work = [...sessions];
  for (var i = 0; i < work.length; i++) {
    for (var b = 0; b < work[i].blocks.length; b++) {
      while (true) {
        final block = work[i].blocks[b];
        if (block.type != 'superset' || block.slots.length != 2) break;
        final first = setsOf(block.slots.first),
            last = setsOf(block.slots.last);
        if ((first - last).abs() <= 1) break;
        final low = first < last ? 0 : 1;
        final high = 1 - low;
        final fewer = first < last ? first : last;
        final more = first < last ? last : first;
        final split = ChosenSession(work[i].session, [
          for (final (k, x) in work[i].blocks.indexed)
            if (k != b)
              x
            else
              for (final s in x.slots) ChosenBlock('single', null, [s]),
        ]);
        final options = [
          if (fewer < most) withSlotSets(work[i], b, low, fewer + 1),
          if (more > minSets && block.slots[high].exercise.isIsolation)
            withSlotSets(work[i], b, high, more - 1),
          split,
          // Una serie passa dall'uno all'altro.
          if (fewer < most &&
              more > minSets &&
              block.slots[high].slot.role != _roleMain)
            withSlotSets(
              withSlotSets(work[i], b, low, fewer + 1),
              b,
              high,
              more - 1,
            ),
          // La serie viene da un altro esercizio della seduta per lo stesso
          // muscolo.
          if (fewer < most)
            for (final (k, x) in work[i].blocks.indexed)
              if (k != b)
                for (final (n, s) in x.slots.indexed)
                  if (s.exercise.primaryMuscle ==
                          block.slots[low].exercise.primaryMuscle &&
                      setsOf(s) > minSets &&
                      !(s.slot.role == _roleMain && _strength(profile)))
                    withSlotSets(
                      withSlotSets(work[i], b, low, fewer + 1),
                      k,
                      n,
                      setsOf(s) - 1,
                    ),
          // Un multiarticolare con più serie del suo ruolo ne cede una.
          if (block.slots[high].slot.role != _roleMain &&
              more > prescription.roles[block.slots[high].slot.role]!.sets)
            withSlotSets(work[i], b, high, more - 1),
        ];
        final next = options.where((o) {
          final week = [...work]..[i] = o;
          return fits(o) &&
              under(week) &&
              !losesGround(work, week, profile, prescription, kb);
        }).firstOrNull;
        if (next == null) break;
        work[i] = next;
      }
    }
  }
  return work;
}

bool _strength(Profile profile) => profile.goal == 'strength';

// Ruolo dell'esercizio principale (formato della KB).
const String _roleMain = 'main';
