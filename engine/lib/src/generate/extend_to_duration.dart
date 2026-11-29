import '../contract/profile.dart';
import '../kb/knowledge_base.dart';
import '../kb/models.dart';
import 'choose_exercises.dart';
import 'session_time.dart';
import 'weekly_volume.dart';

/// Passo 2c: usa il tempo che resta. Ogni estensione del template, in ordine di
/// priorità (`extensions`), aggiunge alla sua seduta un esercizio (un blocco
/// singolo): in coda se è di isolamento, prima degli isolamenti della seduta se
/// ha il ruolo di un multiarticolare (`compoundRoles`, `P-EXERCISE-ORDER`). Entra
/// se:
///
/// 1. la seduta, con le serie in più, resta entro `sessionDurationMin` secondo
///    [sessionMinutes] (il finisher facoltativo non conta,
///    `countsTowardDuration`, `P-CORE-FINISHER`);
/// 2. la seduta non ha già quel pattern, come pattern di uno slot o di un
///    esercizio scelto (dal template, dall'enfasi o da un'estensione
///    precedente), salvo le estensioni con `allowRepeatPattern`
///    (`P-EXTEND-REPEAT-PATTERN`), che portano un esercizio diverso;
/// 3. dopo l'aggiunta nessun muscolo dell'esercizio supera il tetto di volume
///    settimanale della KB per il livello di esperienza del profilo
///    (`parameters/belowBand`, `P-VOL-BAND-CAP`);
/// 4. esiste un candidato disponibile che la seduta non ha già.
///
/// Altrimenti l'estensione si salta in silenzio. Il candidato è scelto tra
/// quelli che la settimana non usa ancora, se ce n'è uno, con la stessa regola
/// deterministica degli altri slot. Un template senza estensioni, o una KB
/// senza tetto, restituisce [sessions] invariate (`P-TIME-EXTEND`).
List<ChosenSession> extendToDuration(
  List<ChosenSession> sessions,
  KbTemplate template,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb,
) {
  final cap = kb.weeklyVolumeCapFor(profile.experience);
  if (template.extensions.isEmpty || cap == null) return sessions;
  final indexById = <String, int>{
    for (var i = 0; i < sessions.length; i++) sessions[i].session.id: i,
  };
  // Sedute con un ruolo assente: la prescrizione rifiuterà il profilo.
  final skip = <int>{
    for (var i = 0; i < sessions.length; i++)
      if (sessions[i].blocks.any(
        (b) => b.slots.any((s) => prescription.roles[s.slot.role] == null),
      ))
        i,
  };
  // Il tetto vale per il piano di base: le serie aggiunte dall'enfasi stanno
  // sopra e non tolgono posto alle estensioni (`P-TIME-EXTEND`), così chi
  // chiede più spazio per un distretto non riceve meno serie di chi non lo
  // chiede.
  final volume = weeklyVolume(sessions, prescription, kb, skipEmphasis: true);
  // Estensioni di isolamento (in coda) e multiarticolari (prima degli
  // isolamenti della seduta, `P-EXERCISE-ORDER`).
  final added = <int, List<ChosenBlock>>{};
  final addedCompound = <int, List<ChosenBlock>>{};
  // Blocchi della seduta [i] con le estensioni già accettate e, se c'è,
  // [block] (multiarticolare o di isolamento, secondo [compound]).
  List<ChosenBlock> arranged(int i, {ChosenBlock? block, bool? compound}) =>
      insertExtensions(
        sessions[i].blocks,
        [...?addedCompound[i], if (block != null && compound!) block],
        [...?added[i], if (block != null && !compound!) block],
        prescription,
      );
  final usedInWeek = <String>{
    for (final s in sessions)
      for (final b in s.blocks)
        for (final slot in b.slots) slot.exercise.id,
  };
  final inSession = <int, Set<String>>{};
  final patternsInSession = <int, Set<String>>{};
  for (var i = 0; i < sessions.length; i++) {
    inSession[i] = {
      for (final b in sessions[i].blocks)
        for (final slot in b.slots) slot.exercise.id,
    };
    // Il pattern dello slot e quello dell'esercizio: uno slot knee_flexion
    // riempito con un hinge (lo stacco rumeno di riserva) copre già la
    // flessione del ginocchio, e un'estensione knee_flexion darebbe un
    // secondo esercizio quasi uguale.
    patternsInSession[i] = {
      for (final b in sessions[i].blocks)
        for (final slot in b.slots) ...{
          slot.slot.pattern,
          slot.exercise.pattern,
        },
    };
  }

  // Le estensioni dei distretti scelti dalla persona (`emphasis`) passano per
  // prime, nell'ordine della KB: chi chiede più spazio per un distretto non
  // deve ricevere meno lavoro per quel distretto di chi non lo chiede.
  final emphasised = <String>{
    for (final id in profile.emphasis) ...?kb.emphases[id]?.muscles,
  };
  bool isEmphasised(KbEmphasisPlacement e) {
    final first = kb.exercises[e.slot.candidates.first];
    return first != null && emphasised.contains(first.primaryMuscle);
  }

  final order = <int>[
    for (var n = 0; n < template.extensions.length; n++)
      if (isEmphasised(template.extensions[n])) n,
    for (var n = 0; n < template.extensions.length; n++)
      if (!isEmphasised(template.extensions[n])) n,
  ];
  for (final n in order) {
    final extension = template.extensions[n];
    final i = indexById[extension.session];
    if (i == null || skip.contains(i)) continue;
    final role = prescription.roles[extension.slot.role];
    if (role == null) continue;
    if (!extension.allowRepeatPattern &&
        patternsInSession[i]!.contains(extension.slot.pattern)) {
      continue;
    }
    final pool = [
      for (final c in availableCandidates(extension.slot, profile, kb))
        if (!inSession[i]!.contains(c.id)) c,
    ];
    if (pool.isEmpty) continue;
    final fresh = [
      for (final c in pool)
        if (!usedInWeek.contains(c.id)) c,
    ];
    final unused = fresh.isNotEmpty ? fresh : pool;
    // Tra i candidati, quelli che allenano anche un distretto scelto dalla
    // persona (`emphasis`) passano per primi: più tempo per le estensioni non
    // deve dare a chi chiede un distretto meno lavoro per quel distretto.
    final helpsEmphasis = [
      for (final c in unused)
        if ([c.primaryMuscle, ...c.secondaryMuscles].any(emphasised.contains))
          c,
    ];
    final choices = helpsEmphasis.isNotEmpty ? helpsEmphasis : unused;
    final width = equivalentWidth(extension.slot, profile, choices.length);
    final exercise = pickFromPool(
      choices,
      width,
      // Senza la durata: con più tempo lo stesso profilo riceve le stesse
      // scelte e in più le estensioni che prima non entravano.
      '${variantKey(profile, withDuration: false)}|ext|'
      '${sessions[i].session.id}|$n',
    );
    final block = ChosenBlock('single', null, [
      ChosenSlot(extension.slot, exercise, fromExtension: true),
    ]);
    final compound = compoundRoles.contains(extension.slot.role);
    if (sessionMinutes(
          sessions[i].session.focus,
          arranged(i, block: block, compound: compound),
          profile,
          prescription,
          kb,
        ) >
        profile.sessionDurationMin) {
      continue;
    }
    final next = Map<String, double>.of(volume);
    addSets(next, exercise, role.sets, kb);
    final muscles = [exercise.primaryMuscle, ...exercise.secondaryMuscles];
    if (muscles.any((m) => (next[m] ?? 0) > cap)) continue;

    volume
      ..clear()
      ..addAll(next);
    inSession[i]!.add(exercise.id);
    patternsInSession[i]!
      ..add(extension.slot.pattern)
      ..add(exercise.pattern);
    usedInWeek.add(exercise.id);
    (compound ? addedCompound : added)
        .putIfAbsent(i, () => <ChosenBlock>[])
        .add(block);
  }
  if (added.isEmpty && addedCompound.isEmpty) return sessions;
  return [
    for (var i = 0; i < sessions.length; i++)
      added[i] == null && addedCompound[i] == null
          ? sessions[i]
          : ChosenSession(sessions[i].session, arranged(i)),
  ];
}
