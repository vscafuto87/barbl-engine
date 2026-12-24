/// Mesociclo successivo con la KB vera: `previousCycle.avoid` vale anche per
/// le estensioni (garantite e no) e per l'enfasi, finché resta un'alternativa.
library;

import 'dart:convert';
import 'dart:io';

import 'package:barbl_engine/barbl_engine.dart';
import 'package:barbl_engine/src/bundle/bundle_builder.dart';
import 'package:test/test.dart';

late KnowledgeBase kb;

Map<String, Object?> _profile({Map<String, Object?>? previousCycle}) {
  final p = jsonDecode(
    File('../kb/golden/profile-example.json').readAsStringSync(),
  ) as Map<String, Object?>;
  return {
    ...p,
    'schemaVersion': previousCycle == null ? '1.2' : '1.7',
    'sessionDurationMin': 90,
    'emphasis': ['chest'],
    'previousCycle': ?previousCycle,
  };
}

Map<String, Object?> _plan(Map<String, Object?> profile) =>
    (generatePlan(profile, kb) as Generated).plan;

/// Gli esercizi che citano [rule], come `seduta:id`.
List<String> _citing(Map<String, Object?> plan, String rule) => [
  for (final s in plan['sessions']! as List)
    for (final b in (s as Map)['blocks'] as List)
      for (final e in (b as Map)['exercises'] as List)
        if (((e as Map)['rules'] as List).contains(rule))
          '${s['id']}:${e['exerciseId']}',
];

List<String> _allIds(Map<String, Object?> plan) => [
  for (final s in plan['sessions']! as List)
    for (final b in (s as Map)['blocks'] as List)
      for (final e in (b as Map)['exercises'] as List)
        (e as Map)['exerciseId'] as String,
];

void main() {
  setUpAll(() {
    final built = buildBundle(Directory('../kb'));
    expect(built.errors, isEmpty);
    kb = KnowledgeBase.fromJson(built.json);
  });

  test('avoid = tutti gli esercizi: estensioni ed enfasi cambiano', () {
    final before = _plan(_profile());
    final avoid = _allIds(before).toSet().toList();
    final after = _plan(
      _profile(previousCycle: {'keep': <String>[], 'avoid': avoid}),
    );
    for (final rule in [extensionRuleId, emphasisRuleId]) {
      // L'enfasi può diventare serie in più (P-EMPHASIS-SETS).
      List<String> cites(Map<String, Object?> plan) => [
        ..._citing(plan, rule),
        if (rule == emphasisRuleId) ..._citing(plan, emphasisSetsRuleId),
      ];
      final old = cites(before);
      final now = cites(after);
      expect(old, isNotEmpty, reason: rule);
      expect(now, isNotEmpty, reason: rule);
      final stillAvoided = [
        for (final x in now)
          if (avoid.contains(x.split(':').last)) x,
      ];
      expect(stillAvoided.length, lessThan(old.length), reason: '$rule: $now');
    }
    // Le alzate laterali garantite (P-SIDE-DELTS-FLOOR) restano, ma con
    // esercizi diversi.
    List<String> sideDelts(Map<String, Object?> plan) => [
      for (final x in _citing(plan, extensionRuleId))
        if (kb.exercises[x.split(':').last]!.primaryMuscle == 'side_delts') x,
    ];
    expect(sideDelts(after), isNotEmpty);
    expect(sideDelts(after), isNot(sideDelts(before)));
  });

  test('avoid vuoto: lo stesso piano di prima', () {
    final before = _plan(_profile());
    final after = _plan(
      _profile(previousCycle: {'keep': <String>[], 'avoid': <String>[]}),
    );
    expect(jsonEncode(after['sessions']), jsonEncode(before['sessions']));
  });
}
