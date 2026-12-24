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
({List<ChosenBlock> blocks, int sets})? pairIntoSuperset(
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
}) {
  final ext = extension.exercise;
  if (!ext.isIsolation || !_lastSetAllowed(extension, profile)) return null;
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
  for (final sets in [roleSets, ?minSets]) {
    if (sets > roleSets) continue;
    final paired = _pairWith(
      blocks,
      sets == roleSets ? extension : extension.withSets(sets),
      prescription,
      kb,
      profile,
      label,
      cite,
      fits,
      after,
    );
    if (paired != null) return (blocks: paired, sets: sets);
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
    final h = host.exercise;
    // Un isolamento o un complementare multiarticolare, mai un
    // multiarticolare pesante (`P-SUPERSET-ANTAGONIST`).
    if (h.heavyCompound || !_lastSetAllowed(host, profile)) continue;
    if ({h.primaryMuscle, ...h.secondaryMuscles}.any(extMuscles.contains)) {
      continue;
    }
    if (!kb.nearby(h, ext)) continue;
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
              slot.exercise.primaryMuscle == ext.primaryMuscle)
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
      withRule(host),
      withRule(extension),
    ]);
    if (fits(candidate)) return candidate;
  }
  return null;
}

/// Vero se lo slot può stare in un superset: nessuna tecnica dell'ultima
/// serie, o il solo cedimento.
bool _lastSetAllowed(ChosenSlot slot, Profile profile) {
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
                b.type == 'superset' && b.slots.last.exercise == slot.exercise,
          );
          final gap = (setsOf(pair.slots.first) - sets).abs();
          return sameSets ? gap == 0 : gap == 1;
        },
        usedLabels: {
          for (final b in blocks)
            if (b.label != null) b.label!,
        },
        after: blocks.sublist(k + 1),
      );
      if (paired != null) return [...paired.blocks, ...blocks.sublist(k + 1)];
    }
  }
  return null;
}
