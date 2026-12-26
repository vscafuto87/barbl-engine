import '../contract/profile.dart';
import '../kb/knowledge_base.dart';
import '../kb/models.dart';
import 'choose_exercises.dart';
import 'session_time.dart';

/// Mette [extension], un isolamento che da solo non sta nella seduta, in
/// superset con un esercizio singolo di [blocks] che non allena nessuno dei
/// suoi muscoli, con attrezzi vicini ([KnowledgeBase.nearby]) e senza una
/// tecnica dell'ultima serie diversa dal cedimento (`P-SUPERSET-FILL`,
/// `P-SUPERSET-ANTAGONIST`). L'ospite è un isolamento o un complementare
/// multiarticolare: mai un principale, un multiarticolare pesante, un
/// esercizio facoltativo o uno che non conta nella durata. Prova prima con
/// [roleSets] serie e poi con [minSets]; tra gli ospiti prende il primo che
/// [fits] accetta. Entrambi gli esercizi citano la regola se la KB ne ha la
/// motivazione. Restituisce i blocchi nuovi e le serie usate, o null.
({List<ChosenBlock> blocks, int sets, KbExercise exercise})? pairIntoSuperset(
  List<ChosenBlock> blocks,
  ChosenSlot extension,
  int roleSets,
  int? minSets,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb,
  bool Function(List<ChosenBlock>) fits, {
  Set<String>? usedLabels,
  List<ChosenBlock> after = const [],
  List<KbExercise> others = const [],
}) {
  if (!extension.exercise.isIsolation ||
      !lastSetFitsSuperset(extension, profile)) {
    return null;
  }
  final cite = kb.rationales.any(
    (r) => r.ruleId == supersetFillRuleId && r.inPlan,
  );
  final labels =
      usedLabels ??
      {
        for (final b in blocks)
          if (b.label != null) b.label!,
      };
  String? label;
  for (var c = 'A'.codeUnitAt(0); c <= 'Z'.codeUnitAt(0); c++) {
    final l = String.fromCharCode(c);
    if (!labels.contains(l)) {
      label = l;
      break;
    }
  }
  if (label == null) return null;
  // Prima l'esercizio scelto, poi un equivalente di [others]: di solito uno
  // che si porta accanto all'ospite (`P-SUPERSET-NEARBY`).
  for (final slot in [
    extension,
    for (final e in others)
      if (e.isIsolation &&
          e.id != extension.exercise.id &&
          lastSetFitsSuperset(extension.withExercise(e), profile))
        extension.withExercise(e),
  ]) {
    for (final sets in [roleSets, ?minSets]) {
      if (sets > roleSets) continue;
      final paired = _pairWith(
        blocks,
        sets == roleSets ? slot : slot.withSets(sets),
        prescription,
        kb,
        profile,
        label,
        cite,
        fits,
        after,
      );
      if (paired != null) {
        return (blocks: paired, sets: sets, exercise: slot.exercise);
      }
    }
  }
  return null;
}

List<ChosenBlock>? _pairWith(
  List<ChosenBlock> blocks,
  ChosenSlot extension,
  KbPrescription prescription,
  KnowledgeBase kb,
  Profile profile,
  String label,
  bool cite,
  bool Function(List<ChosenBlock>) fits,
  List<ChosenBlock> after,
) {
  final ext = extension.exercise;
  final extMuscles = {ext.primaryMuscle, ...ext.secondaryMuscles};
  for (var b = 0; b < blocks.length; b++) {
    final block = blocks[b];
    if (block.type != 'single' || block.slots.length != 1) continue;
    final host = block.slots.single;
    final role = prescription.roles[host.slot.role];
    if (role == null ||
        host.slot.role == 'main' ||
        role.optional ||
        !role.countsTowardDuration) {
      continue;
    }
    // Le serie dei due differiscono al più di una (`P-SUPERSET-FILL`).
    int setsOf(ChosenSlot s) => s.sets ?? prescription.roles[s.slot.role]!.sets;
    if ((setsOf(host) - setsOf(extension)).abs() > 1) continue;
    var h = host.exercise;
    // Un isolamento o un complementare multiarticolare, mai un
    // multiarticolare pesante (`P-SUPERSET-ANTAGONIST`).
    if (h.heavyCompound || !lastSetFitsSuperset(host, profile)) continue;
    if ({h.primaryMuscle, ...h.secondaryMuscles}.any(extMuscles.contains)) {
      continue;
    }
    var placed = host;
    if (!kb.nearby(h, ext, equipment: profile.equipment)) {
      // L'ospite passa a un equivalente che si porta accanto (il lento con i
      // manubri in piedi al posto di quello seduto, `P-SUPERSET-NEARBY`).
      final other = _portableTwin(host, ext, blocks, after, profile, kb);
      if (other == null) continue;
      h = other;
      placed = host.withExercise(other);
    }
    // Solo coppie comode da fare in palestra (`P-SUPERSET-PRACTICAL`).
    if (!kb.practicalPair(
      h,
      ext,
      beginner: profile.experience == experienceBeginner,
    )) {
      continue;
    }
    // L'isolamento non va prima di un multiarticolare della seduta per lo
    // stesso muscolo (`P-EXERCISE-ORDER`).
    final compoundAfter = [
      for (final later in blocks.skip(b + 1).followedBy(after))
        for (final slot in later.slots)
          if (slot.exercise.isCompound &&
              (slot.exercise.primaryMuscle == ext.primaryMuscle ||
                  slot.exercise.secondaryMuscles.contains(ext.primaryMuscle)))
            slot,
    ];
    if (compoundAfter.isNotEmpty) continue;
    ChosenSlot withRule(ChosenSlot slot) => !cite
        ? slot
        : ChosenSlot(
            slot.slot,
            slot.exercise,
            fromEmphasis: slot.fromEmphasis,
            fromExtension: slot.fromExtension,
            guaranteed: slot.guaranteed,
            sets: slot.sets,
            rampSets: slot.rampSets,
            rules: [...slot.rules, supersetFillRuleId],
            rotation: slot.rotation,
          );
    final candidate = [...blocks];
    candidate[b] = ChosenBlock('superset', label, [
      withRule(placed),
      withRule(extension),
    ]);
    if (fits(candidate)) return candidate;
  }
  return null;
}

/// Vero se lo slot può stare in un superset: nessuna tecnica dell'ultima
/// serie, o il solo cedimento.
bool lastSetFitsSuperset(ChosenSlot slot, Profile profile) {
  final lastSet = effectiveLastSet(slot.slot, slot.exercise, profile);
  return lastSet == null || lastSet == lastSetFailure;
}

/// Mette in superset due esercizi singoli di [blocks] per muscoli diversi, per
/// far stare la seduta nel tempo senza toglierle serie (`P-SUPERSET-TRIM`), con
/// le regole di [pairIntoSuperset]: il secondo è un isolamento, il primo un
/// isolamento o un complementare leggero. Prova dall'ultimo isolamento;
/// preferisce due esercizi con le stesse serie. Null se nessuna coppia va
/// bene.
List<ChosenBlock>? pairSingles(
  List<ChosenBlock> blocks,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb,
) {
  int setsOf(ChosenSlot s) => s.sets ?? prescription.roles[s.slot.role]!.sets;
  for (final sameSets in [true, false]) {
    for (var k = blocks.length - 1; k > 0; k--) {
      final block = blocks[k];
      if (block.type != 'single' || block.slots.length != 1) continue;
      final slot = block.slots.single;
      final role = prescription.roles[slot.slot.role];
      if (role == null || role.optional || !role.countsTowardDuration) continue;
      final sets = setsOf(slot);
      final before = blocks.sublist(0, k);
      final paired = pairIntoSuperset(
        before,
        slot,
        sets,
        null,
        profile,
        prescription,
        kb,
        (candidate) {
          final pair = candidate.lastWhere(
            (b) =>
                b.type == 'superset' && identical(b.slots.last.slot, slot.slot),
          );
          final gap = (setsOf(pair.slots.first) - sets).abs();
          return sameSets ? gap == 0 : gap == 1;
        },
        usedLabels: {
          for (final b in blocks)
            if (b.label != null) b.label!,
        },
        after: blocks.sublist(k + 1),
        others: sameSets
            ? const []
            : _nearEquivalents(slot, blocks, profile, kb),
      );
      if (paired != null) return [...paired.blocks, ...blocks.sublist(k + 1)];
    }
  }
  return null;
}

/// Gli equivalenti dell'isolamento di [slot] che la seduta [blocks] non ha, per
/// lo stesso muscolo e lo stesso schema.
List<KbExercise> _nearEquivalents(
  ChosenSlot slot,
  List<ChosenBlock> blocks,
  Profile profile,
  KnowledgeBase kb,
) {
  final pool = availableCandidates(slot.slot, profile, kb);
  return [
    for (final e in pool.take(equivalentWidth(slot.slot, profile, pool.length)))
      if (e.pattern == slot.exercise.pattern &&
          e.primaryMuscle == slot.exercise.primaryMuscle &&
          !e.loadFallback &&
          !blocks.any(
            (b) => b.slots.any(
              (s) => !identical(s, slot) && kb.sameFamily(s.exercise.id, e.id),
            ),
          ))
        e,
  ];
}

/// Un esercizio dello slot di [host] per lo stesso schema, con lo stesso
/// attrezzo, che si fa vicino a [ext] e che la seduta non ha. Nullo se non c'è.
KbExercise? _portableTwin(
  ChosenSlot host,
  KbExercise ext,
  List<ChosenBlock> blocks,
  List<ChosenBlock> after,
  Profile profile,
  KnowledgeBase kb,
) {
  final h = host.exercise;
  if (!h.isCompound || h.equipment != _dumbbell) return null;
  // Un esercizio tenuto dal ciclo prima resta quello (`P-NEXT-CYCLE-KEEP`).
  if (profile.previousCycle?.keep.contains(h.id) ?? false) return null;
  for (final e in availableCandidates(host.slot, profile, kb)) {
    if (e.id != h.id &&
        e.pattern == h.pattern &&
        e.equipment == h.equipment &&
        !e.loadFallback &&
        !(profile.previousCycle?.avoid.contains(e.id) ?? false) &&
        kb.nearby(e, ext, equipment: profile.equipment) &&
        !blocks
            .followedBy(after)
            .any(
              (b) => b.slots.any(
                (s) =>
                    s.exercise.id == e.id ||
                    // Mai quasi uguale a un altro esercizio della seduta
                    // (`P-VARIANT-FAMILY`).
                    (!identical(s, host) && kb.sameFamily(s.exercise.id, e.id)),
              ),
            )) {
      return e;
    }
  }
  return null;
}

// Valore di `equipment` dei manubri (formato del contratto).
const String _dumbbell = 'dumbbell';
