/// Le rifiniture finali della forza (`P-STRENGTH-SETTLE`) sui piani veri:
/// l'alzata principale non resta dietro a una sua variante, quadricipiti e
/// femorali non finiscono uno sotto la metà dell'altro, e una seduta corta non
/// si riduce a tre esercizi se ne può avere quattro.
library;

import 'dart:convert';

import 'package:barbl_engine/barbl_engine.dart';
import 'package:test/test.dart';

import '../judge/judge_matrix.dart';

void main() {
  final run = JudgeRun.load('../kb');

  /// I difetti di [criterion] sui profili la cui chiave comincia con [prefix].
  List<String> found(String prefix, String criterion) => [
    for (final c in allCombos())
      if (c.key.startsWith(prefix))
        for (final f in run.judge(
          jsonDecode(
            jsonEncode(
              (generatePlan(run.profile(c), run.kb) as Generated).plan,
            ),
          ) as Map<String, Object?>,
          run.profile(c),
        ))
          if (f.criterion == criterion) '${c.key} ${f.detail}',
  ];

  for (final p in [
    '4d-strength-45min-home-under_6_months',
    '2d-strength-75min-home-under_6_months',
    '2d-strength-75min-full-under_6_months',
    '2d-strength-90min-full-under_6_months',
  ]) {
    test('$p: nessuna alzata principale dietro a una sua variante', () {
      expect(found(p, 'main_lift_behind'), isEmpty);
    });
  }

  for (final p in [
    '3d-strength-45min-full-under_6_months',
    '3d-strength-45min-home-under_6_months',
    '3d-strength-45min-full-6_months_2_years',
    '5d-strength-45min-home-6_months_2_years',
  ]) {
    test('$p: femorali almeno alla metà dei quadricipiti', () {
      expect(found(p, 'quad_ham_imbalance'), isEmpty);
    });
  }

  for (final p in [
    '3d-strength-45min-full-over_2_years',
    '3d-strength-45min-home-over_2_years',
    '6d-strength-45min-full-over_2_years',
    '6d-strength-45min-home-over_2_years',
  ]) {
    test('$p: ogni seduta ha almeno quattro esercizi', () {
      expect(found(p, 'too_few_exercises'), isEmpty);
    });
  }

  for (final p in [
    '4d-strength-75min-dumbbells-under_6_months',
    '4d-strength-90min-dumbbells-under_6_months',
  ]) {
    test('$p: con tempo libero il petto non resta sotto le 8 serie', () {
      expect(found(p, 'strength_time_unused'), isEmpty);
    });
  }

  for (final p in [
    '3d-strength-75min-full-over_2_years',
    '3d-strength-90min-full-over_2_years',
  ]) {
    test('$p: una tirata non prende il posto del solo military press', () {
      expect(found(p, 'strength_press_light'), isEmpty);
    });
  }
}
