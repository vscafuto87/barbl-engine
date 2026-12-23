import '../contract/profile.dart';
import '../kb/knowledge_base.dart';
import '../kb/models.dart';
import 'choose_exercises.dart';
import 'session_time.dart';
import 'weekly_volume.dart';

/// Vero se [slot] è un'alzata principale per le serie di back-off di
/// [prescription] (`backOffSets`): uno slot con un pattern di `patterns`
/// (la distensione sopra la testa, con il bilanciere o i manubri), o con un
/// ruolo di `roles` e un esercizio multiarticolare pesante (`heavyCompound`).
bool isBackOffLift(ChosenSlot slot, KbPrescription prescription) {
  final backOff = prescription.backOffSets;
  return backOff != null &&
      (backOff.patterns.contains(slot.slot.pattern) ||
          (slot.exercise.heavyCompound &&
              backOff.roles.contains(slot.slot.role)));
}

/// Passo 2b-quater, solo per una prescrizione con `backOffSets` (la forza,
/// `P-STRENGTH-BACKOFF`): se una seduta ha ancora tempo, le sue alzate
/// principali ([isBackOffLift]) ricevono serie in più, una alla volta, fino a
/// `backOffSets.maxSets`, prima delle estensioni.
///
/// A ogni passo, tra le alzate della settimana che possono ancora crescere,
/// riceve la serie quella del muscolo primario con meno serie frazionarie
/// nella settimana (a parità, la prima del piano): così squat e stacco
/// crescono insieme. Una serie entra solo se la seduta resta entro
/// `sessionDurationMin` secondo [sessionMinutes] e nessun muscolo
/// dell'esercizio supera il tetto del livello. Le sedute non toccate restano
/// le stesse.
List<ChosenSession> addBackOffSets(
  List<ChosenSession> sessions,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb,
) {
  final backOff = prescription.backOffSets;
  if (backOff == null) return sessions;
  final cap = kb.weeklyVolumeCapFor(profile.experience, profile.goal);
  final work = [
    for (final s in sessions)
      ChosenSession(s.session, [
        for (final b in s.blocks) ChosenBlock(b.type, b.label, [...b.slots]),
      ]),
  ];
  final skip = <int>{
    for (var i = 0; i < work.length; i++)
      if (work[i].blocks.any(
        (b) => b.slots.any((s) => prescription.roles[s.slot.role] == null),
      ))
        i,
  };
  final axialMax = kb.axialArea == null ? null : kb.axialMaxSets;
  final touched = <int>{};
  final blocked = <(int, int, int)>{};
  while (true) {
    final volume = weeklyVolume(work, prescription, kb);
    (int, int, int)? best;
    var bestVolume = double.infinity;
    for (var i = 0; i < work.length; i++) {
      if (skip.contains(i)) continue;
      final blocks = work[i].blocks;
      for (var b = 0; b < blocks.length; b++) {
        for (var j = 0; j < blocks[b].slots.length; j++) {
          final slot = blocks[b].slots[j];
          if (!isBackOffLift(slot, prescription) ||
              blocked.contains((i, b, j))) {
            continue;
          }
          final sets = slot.sets ?? prescription.roles[slot.slot.role]!.sets;
          if (sets >= backOff.maxSets) continue;
          // Troppo lavoro sulla zona lombare nella stessa seduta (squat e
          // stacco insieme, `P-AXIAL-SESSION-CAP`).
          if (axialMax != null &&
              slot.exercise.jointStress.contains(kb.axialArea) &&
              _axialSets(blocks, kb.axialArea!, prescription) >= axialMax) {
            continue;
          }
          final v = volume[slot.exercise.primaryMuscle] ?? 0;
          if (v < bestVolume) {
            bestVolume = v;
            best = (i, b, j);
          }
        }
      }
    }
    final at = best;
    if (at == null) break;
    final (i, b, j) = at;
    final blocks = work[i].blocks;
    final slot = blocks[b].slots[j];
    final sets = slot.sets ?? prescription.roles[slot.slot.role]!.sets;
    final next = Map<String, double>.of(volume);
    addSets(next, slot.exercise, 1, kb);
    final muscles = [
      slot.exercise.primaryMuscle,
      ...slot.exercise.secondaryMuscles,
    ];
    blocks[b].slots[j] = slot.withSets(sets + 1);
    final fits =
        sessionMinutes(
          work[i].session.focus,
          blocks,
          profile,
          prescription,
          kb,
        ) <=
        profile.sessionDurationMin;
    if (!fits || (cap != null && muscles.any((m) => (next[m] ?? 0) > cap))) {
      blocks[b].slots[j] = slot;
      blocked.add(at);
      continue;
    }
    touched.add(i);
  }
  return [
    for (var i = 0; i < work.length; i++)
      touched.contains(i) ? work[i] : sessions[i],
  ];
}

/// Serie di [blocks] degli esercizi multiarticolari che caricano [area].
int _axialSets(
  List<ChosenBlock> blocks,
  String area,
  KbPrescription prescription,
) {
  var total = 0;
  for (final b in blocks) {
    for (final s in b.slots) {
      if (s.exercise.isCompound && s.exercise.jointStress.contains(area)) {
        total += s.sets ?? prescription.roles[s.slot.role]!.sets;
      }
    }
  }
  return total;
}
