import '../test/judge/judge_matrix.dart';

void main(List<String> a) {
  final j = JudgeRun.load('../kb').judgeAll();
  for (final c in a) {
    final n = <String, int>{};
    final ex = <String>[];
    final d = <String, int>{};
    for (final e in j.entries) {
      final f = e.value.where((f) => f.criterion == c).toList();
      if (f.isEmpty) continue;
      final p = e.key.split('-s').first;
      n.update(p, (v) => v + 1, ifAbsent: () => 1);
      for (final x in f) {
        final t = x.detail.replaceAll(RegExp(r'\d+(\.\d+)?'), '#');
        d.update(t, (v) => v + 1, ifAbsent: () => 1);
      }
      if (ex.length < 6 && e.key.endsWith('-s-'))
        ex.add('${e.key}: ${f.map((x) => x.detail).join(' | ')}');
    }
    print('== $c');
    (n.entries.toList()..sort((a, b) => b.value - a.value))
        .take(14)
        .forEach((e) => print('  ${e.value} ${e.key}'));
    (d.entries.toList()..sort((a, b) => b.value - a.value))
        .take(12)
        .forEach((e) => print('    ${e.value} ${e.key}'));
    ex.forEach(print);
  }
}
