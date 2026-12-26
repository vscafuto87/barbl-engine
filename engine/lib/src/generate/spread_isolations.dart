import '../contract/profile.dart';
import '../kb/knowledge_base.dart';
import '../kb/models.dart';
import 'choose_exercises.dart';
import 'session_time.dart';

/// Ultimo passo sull'ordine: due isolamenti per lo stesso muscolo non stanno
/// uno dopo l'altro se un altro esercizio li può separare, così il muscolo
/// recupera mentre lavora qualcos'altro (`P-ISOLATION-SPREAD`). Cambia solo
/// l'ordine dentro una fila di blocchi di isolamento: i multiarticolari e il
/// finisher facoltativo restano dove sono, salvo un multiarticolare arrivato
/// dopo un isolamento per lo stesso muscolo, che passa prima
/// (`P-EXERCISE-ORDER`). L'ordine nuovo vale solo se la seduta resta nel tempo. Le sedute senza vicini uguali restano le stesse.
List<ChosenSession> spreadIsolations(
  List<ChosenSession> sessions,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb,
) => [for (final s in sessions) _ordered(s, profile, prescription, kb)];

ChosenSession _ordered(
  ChosenSession session,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb,
) {
  final next = _spread(session.blocks, prescription);
  if (next == null) return session;
  final ordered = ChosenSession(session.session, next);
  // Il riscaldamento dipende dall'ordine dei multiarticolari.
  final fits =
      chosenSessionMinutes(ordered, profile, prescription, kb) <=
      profile.sessionDurationMin;
  return fits ? ordered : session;
}

/// Un multiarticolare che viene dopo un isolamento per uno dei suoi muscoli,
/// anche di riflesso (il lento avanti dopo le alzate laterali), passa prima, con
/// tutto il suo superset (`P-EXERCISE-ORDER`). Il principale della seduta resta
/// dov'è.
List<ChosenBlock> _compoundsFirst(
  List<ChosenBlock> blocks,
  KbPrescription prescription,
) {
  final out = [...blocks];
  for (var j = 1; j < out.length; j++) {
    final block = out[j];
    final worked = {
      for (final s in block.slots)
        if (s.exercise.isCompound &&
            !(prescription.roles[s.slot.role]?.optional ?? false)) ...[
          s.exercise.primaryMuscle,
          ...s.exercise.secondaryMuscles,
        ],
    };
    final i = out.indexWhere(
      (b) =>
          b.slots.every((s) => s.slot.role != _roleMain) &&
          b.slots.any(
            (s) =>
                s.exercise.isIsolation &&
                worked.contains(s.exercise.primaryMuscle),
          ),
    );
    if (i < 0 || i >= j) continue;
    // Il suo superset non porta un isolamento prima di un altro
    // multiarticolare per lo stesso muscolo.
    final jumped = {
      for (final b in out.sublist(i, j))
        for (final s in b.slots)
          if (s.exercise.isCompound) ...[
            s.exercise.primaryMuscle,
            ...s.exercise.secondaryMuscles,
          ],
    };
    if (block.slots.any(
      (s) =>
          s.exercise.isIsolation && jumped.contains(s.exercise.primaryMuscle),
    )) {
      continue;
    }
    out
      ..removeAt(j)
      ..insert(i, block);
  }
  return out;
}

// Ruolo dell'esercizio principale (formato della KB).
const String _roleMain = 'main';

List<ChosenBlock>? _spread(
  List<ChosenBlock> original,
  KbPrescription prescription,
) {
  final blocks = [
    for (final b in _compoundsFirst(original, prescription)) _loadedFirst(b),
  ];
  // Un superset separa sempre: nessun muscolo da confrontare.
  String? muscleOf(ChosenBlock b) =>
      b.slots.length == 1 ? b.slots.single.exercise.primaryMuscle : null;
  bool movable(ChosenBlock b) => b.slots.every(
    (s) =>
        s.exercise.isIsolation &&
        !(prescription.roles[s.slot.role]?.optional ?? false),
  );
  final out = <ChosenBlock>[];
  var changed = [
    for (var k = 0; k < blocks.length; k++) !identical(blocks[k], original[k]),
  ].contains(true);
  var i = 0;
  while (i < blocks.length) {
    if (!movable(blocks[i])) {
      out.add(blocks[i++]);
      continue;
    }
    final run = <ChosenBlock>[];
    while (i < blocks.length && movable(blocks[i])) {
      run.add(blocks[i++]);
    }
    // Un isolamento con un carico da multiarticolare (l'hip thrust con il
    // bilanciere) viene prima degli altri (`P-HIP-THRUST-COMPOUND`).
    bool loaded(ChosenBlock b) => b.slots.any(_isLoaded);
    final next = [
      ...run.where(loaded),
      ..._alternate(run.where((b) => !loaded(b)).toList(), muscleOf),
    ];
    for (var k = 0; k < run.length; k++) {
      changed |= !identical(next[k], run[k]);
    }
    out.addAll(next);
  }
  return changed ? out : null;
}

bool _isLoaded(ChosenSlot s) => s.exercise.loadedIsolation != null;

/// In un superset di isolamenti l'esercizio con un carico da multiarticolare è
/// il primo (`P-HIP-THRUST-COMPOUND`).
ChosenBlock _loadedFirst(ChosenBlock b) {
  if (b.slots.length < 2 ||
      _isLoaded(b.slots.first) ||
      !b.slots.any(_isLoaded) ||
      b.slots.any((s) => s.exercise.isCompound)) {
    return b;
  }
  return ChosenBlock(b.type, b.label, [
    ...b.slots.where(_isLoaded),
    ...b.slots.where((s) => !_isLoaded(s)),
  ]);
}

/// La fila [run] con i muscoli alternati: a ogni posto il primo blocco di un
/// muscolo diverso da quello di prima, o quello del muscolo che occupa più
/// di metà dei posti rimasti (altrimenti finirebbe in coda tutto insieme).
List<ChosenBlock> _alternate(
  List<ChosenBlock> run,
  String? Function(ChosenBlock) muscleOf,
) {
  final left = [...run];
  final out = <ChosenBlock>[];
  String? previous;
  while (left.isNotEmpty) {
    final count = <String, int>{};
    for (final b in left) {
      final m = muscleOf(b);
      if (m != null) count.update(m, (n) => n + 1, ifAbsent: () => 1);
    }
    final free = left.indexWhere(
      (b) => muscleOf(b) == null || muscleOf(b) != previous,
    );
    final crowded = left.indexWhere((b) {
      final m = muscleOf(b);
      return m != null && m != previous && count[m]! * 2 > left.length;
    });
    final at = crowded >= 0
        ? crowded
        : free >= 0
        ? free
        : 0;
    final block = left.removeAt(at);
    previous = muscleOf(block);
    out.add(block);
  }
  return out;
}
