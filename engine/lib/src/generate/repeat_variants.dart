import '../contract/profile.dart';
import '../kb/knowledge_base.dart';
import '../kb/models.dart';
import 'choose_exercises.dart';
import 'session_time.dart';
import 'superset_fill.dart' show lastSetFitsSuperset;

/// Gli isolamenti tornano nella settimana (`repeatFamilyInWeek` di
/// `parameters/exerciseChoice`, `P-ISOLATION-REPEAT`): se due sedute allenano lo
/// stesso muscolo con due varianti quasi uguali (la stessa famiglia), la
/// seconda usa l'esercizio della prima, così si ripete e si può far crescere
/// il carico. Due famiglie diverse restano: sono la variazione che serve.
///
/// Serie, ruolo e posto restano dello slot. Lo scambio non si fa se l'esercizio
/// allena altri muscoli, sta lontano dal compagno del superset, porta la seduta
/// oltre la durata, è da evitare o cita una regola sua (il ciclo scorso, le
/// limitazioni).
List<ChosenSession> repeatVariants(
  List<ChosenSession> sessions,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb,
) {
  if (!kb.repeatFamilyInWeek) return sessions;
  bool plain(ChosenSlot s) => s.rules.every((r) => r == supersetFillRuleId);
  final used = <KbExercise>[];
  final out = <ChosenSession>[];
  for (final original in sessions) {
    var session = original;
    for (var b = 0; b < session.blocks.length; b++) {
      for (var j = 0; j < session.blocks[b].slots.length; j++) {
        final block = session.blocks[b];
        final slot = block.slots[j];
        final now = slot.exercise;
        if (!now.isIsolation || !plain(slot)) continue;
        if (used.any((e) => e.id == now.id)) continue;
        for (final e in used) {
          if (!kb.sameFamily(e.id, now.id) ||
              e.primaryMuscle != now.primaryMuscle ||
              !_sameSet(e.secondaryMuscles, now.secondaryMuscles) ||
              (e.loadFallback && !now.loadFallback) ||
              (stressesProtectedArea(e, profile) &&
                  !stressesProtectedArea(now, profile)) ||
              (profile.previousCycle?.avoid.contains(e.id) ?? false)) {
            continue;
          }
          final near = block.slots.every(
            (s) =>
                identical(s, slot) ||
                kb.nearby(s.exercise, e, equipment: profile.equipment),
          );
          if (!near) continue;
          final swapped = slot.withExercise(e);
          if (block.slots.length > 1 &&
              !lastSetFitsSuperset(swapped, profile)) {
            continue;
          }
          final slots = [...block.slots]..[j] = swapped;
          final next = ChosenSession(
            session.session,
            [...session.blocks]
              ..[b] = ChosenBlock(block.type, block.label, slots),
          );
          final minutes = chosenSessionMinutes(next, profile, prescription, kb);
          if (minutes > profile.sessionDurationMin &&
              minutes >
                  chosenSessionMinutes(session, profile, prescription, kb)) {
            continue;
          }
          session = next;
          break;
        }
      }
    }
    for (final block in session.blocks) {
      for (final slot in block.slots) {
        if (slot.exercise.isIsolation && plain(slot)) used.add(slot.exercise);
      }
    }
    out.add(session);
  }
  return out;
}

bool _sameSet(List<String> a, List<String> b) =>
    a.length == b.length && a.every(b.contains);
