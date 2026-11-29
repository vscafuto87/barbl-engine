import '../contract/profile.dart';
import '../kb/knowledge_base.dart';
import '../kb/models.dart';
import 'choose_exercises.dart';
import 'session_time.dart';

/// Passo 2b: aggiunge in coda alle sedute gli slot delle enfasi del profilo
/// (`kb/emphasis/`), ciascuno in un blocco singolo.
///
/// Gli slot si valutano nell'ordine di `emphasis` del profilo e poi in quello
/// dei posti del template. Uno slot entra solo se la seduta, con le sue serie,
/// resta entro `sessionDurationMin` secondo [sessionMinutes]; altrimenti si
/// salta, come si salta uno slot senza candidati disponibili, un'enfasi senza
/// file o un template senza posti. Senza enfasi restituisce [sessions].
List<ChosenSession> applyEmphasis(
  List<ChosenSession> sessions,
  KbTemplate template,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb,
) {
  if (profile.emphasis.isEmpty) return sessions;
  final indexById = <String, int>{
    for (var i = 0; i < sessions.length; i++) sessions[i].session.id: i,
  };
  final added = <int, List<ChosenBlock>>{};
  final dropTail = <int>{};
  // Blocchi della seduta [i] con gli slot già aggiunti e [extra].
  List<ChosenBlock> arranged(
    int i, [
    List<ChosenBlock> extra = const [],
    bool? drop,
  ]) => insertBeforeOptionalTail(
    sessions[i].blocks,
    [...?added[i], ...extra],
    prescription,
    dropTail: drop ?? dropTail.contains(i),
  );
  bool fits(int i, List<ChosenBlock> blocks) =>
      sessionMinutes(
        sessions[i].session.focus,
        blocks,
        profile,
        prescription,
        kb,
      ) <=
      profile.sessionDurationMin;
  for (final id in profile.emphasis) {
    final placements = kb.emphases[id]?.placements[template.id];
    if (placements == null) continue;
    for (final placement in placements) {
      final i = indexById[placement.session];
      if (i == null) continue;
      if (sessions[i].blocks.any(
        (b) => b.slots.any((s) => prescription.roles[s.slot.role] == null),
      )) {
        continue;
      }
      final role = prescription.roles[placement.slot.role];
      if (role == null) continue;
      // Il primo candidato disponibile che la seduta non ha già (anche da
      // un'enfasi precedente): l'enfasi non ripete un esercizio.
      final used = <String>{
        for (final block in sessions[i].blocks)
          for (final slot in block.slots) slot.exercise.id,
        for (final block in added[i] ?? const <ChosenBlock>[])
          for (final slot in block.slots) slot.exercise.id,
      };
      KbExercise? exercise;
      for (final candidate in availableCandidates(
        placement.slot,
        profile,
        kb,
      )) {
        if (!used.contains(candidate.id)) {
          exercise = candidate;
          break;
        }
      }
      if (exercise == null) continue;
      final block = ChosenBlock('single', null, [
        ChosenSlot(placement.slot, exercise, fromEmphasis: true),
      ]);
      if (!fits(i, arranged(i, [block]))) {
        // L'enfasi scelta dalla persona vince sul finisher facoltativo: se
        // senza il finisher ci sta, il finisher salta (`P-CORE-FINISHER`).
        if (dropTail.contains(i) ||
            optionalTailSets(sessions[i].blocks, prescription) == 0 ||
            !fits(i, arranged(i, [block], true))) {
          continue;
        }
        dropTail.add(i);
      }
      added.putIfAbsent(i, () => <ChosenBlock>[]).add(block);
    }
  }
  if (added.isEmpty) return sessions;
  return [
    for (var i = 0; i < sessions.length; i++)
      added[i] == null
          ? sessions[i]
          : ChosenSession(sessions[i].session, arranged(i)),
  ];
}
