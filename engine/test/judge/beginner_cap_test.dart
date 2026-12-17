// Tetto della fascia per chi ha meno di sei mesi (KB 0.56.0, P-VOL-BAND-CAP,
// Helms, Pyramid v2 Training, p. 212): nessun muscolo sopra 12 serie
// frazionarie nella settimana più carica e il piano dice 12 come bandMax.

import 'package:barbl_engine/barbl_engine.dart';
import 'package:test/test.dart';

import 'judge_matrix.dart';

void main() {
  final run = JudgeRun.load('../kb');

  test('il tetto del principiante è 12 nel piano e nella KB', () {
    expect(run.kb.weeklyVolumeCapFor('under_6_months'), 12);
    expect(run.kb.weeklyVolumeCapFor('6_months_2_years'), 16);
    expect(run.kb.weeklyVolumeCapFor('over_2_years'), 20);
    final r = generatePlan(
      run.profile(
        const Combo(4, 75, 'muscle_gain', 'dumbbells', 'under_6_months', null),
      ),
      run.kb,
    );
    final params = (r as Generated).plan['parameters']! as Map;
    expect((params['belowBand'] as Map)['bandMax'], 12);
  });

  test('nessun piano di principiante supera il tetto', () {
    final combos = [
      for (final c in allCombos())
        if (c.experience == 'under_6_months' && c.seed == null) c,
    ];
    final judged = run.judgeAll(combos);
    final over = [
      for (final e in judged.entries)
        for (final f in e.value)
          if (f.criterion == 'volume_over_cap') '${e.key}: ${f.detail}',
    ];
    expect(over, isEmpty);
  });
}
