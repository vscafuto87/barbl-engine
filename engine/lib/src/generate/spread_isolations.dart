import '../kb/models.dart';
import 'choose_exercises.dart';

/// Ultimo passo sull'ordine: due isolamenti per lo stesso muscolo non stanno
/// uno dopo l'altro se un altro esercizio li può separare, così il muscolo
/// recupera mentre lavora qualcos'altro (`P-ISOLATION-SPREAD`). Cambia solo
/// l'ordine dentro una fila di blocchi di isolamento: i multiarticolari e il
/// finisher facoltativo restano dove sono, quindi `P-EXERCISE-ORDER` vale
/// ancora. Le sedute senza vicini uguali restano le stesse.
List<ChosenSession> spreadIsolations(
  List<ChosenSession> sessions,
  KbPrescription prescription,
) => [
  for (final s in sessions)
    switch (_spread(s.blocks, prescription)) {
      final next? => ChosenSession(s.session, next),
      null => s,
    },
];

List<ChosenBlock>? _spread(
  List<ChosenBlock> blocks,
  KbPrescription prescription,
) {
  // Un superset separa sempre: nessun muscolo da confrontare.
  String? muscleOf(ChosenBlock b) =>
      b.slots.length == 1 ? b.slots.single.exercise.primaryMuscle : null;
  bool movable(ChosenBlock b) => b.slots.every(
    (s) =>
        s.exercise.isIsolation &&
        !(prescription.roles[s.slot.role]?.optional ?? false),
  );
  final out = <ChosenBlock>[];
  var changed = false;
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
    final next = _alternate(run, muscleOf);
    for (var k = 0; k < run.length; k++) {
      changed |= !identical(next[k], run[k]);
    }
    out.addAll(next);
  }
  return changed ? out : null;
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
