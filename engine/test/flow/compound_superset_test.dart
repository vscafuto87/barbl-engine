import 'dart:io';

import 'package:barbl_engine/barbl_engine.dart';
import 'package:barbl_engine/src/bundle/bundle_builder.dart';
import 'package:test/test.dart';

// Pattern degli arti inferiori pesanti: al più uno per superset
// (P-SUPERSET-COMPOUND).
const _heavyLegPatterns = {'squat', 'hinge', 'lunge'};

// Template avanzati con spinte e tirate nella stessa seduta: hanno un
// superset di due complementari (KB 0.52.0). Il 6 giorni resta com'è.
const _withCompoundSuperset = {
  'advanced_upper_lower_4d',
  'advanced_full_body_3d',
  'advanced_ul_ppl_5d',
};

void main() {
  late KnowledgeBase kb;

  setUpAll(() {
    final built = buildBundle(Directory('../kb'));
    expect(built.errors, isEmpty);
    kb = KnowledgeBase.fromJson(built.json);
  });

  test('nessun superset con un main o con due pattern di gambe pesanti', () {
    for (final t in kb.templates) {
      for (final s in t.sessions) {
        for (final b in s.blocks.where((b) => b.type == 'superset')) {
          for (final goal in t.goals) {
            final slots = [for (final x in b.slots) x.forGoal(goal)];
            final where = '${t.id}.${s.id}.${b.label} ($goal)';
            expect(
              slots.where((x) => x.role == 'main'),
              isEmpty,
              reason: where,
            );
            expect(
              slots.where((x) => _heavyLegPatterns.contains(x.pattern)).length,
              lessThanOrEqualTo(1),
              reason: where,
            );
          }
        }
      }
    }
  });

  test('i template avanzati con spinte e tirate hanno un superset di due '
      'complementari, per ogni obiettivo', () {
    for (final id in _withCompoundSuperset) {
      final t = kb.templates.singleWhere((t) => t.id == id);
      for (final goal in t.goals) {
        final compound = [
          for (final s in t.sessions)
            for (final b in s.blocks)
              if (b.type == 'superset' &&
                  b.slots.every((x) => x.forGoal(goal).role == 'secondary'))
                b,
        ];
        expect(compound, isNotEmpty, reason: '$id ($goal)');
      }
    }
  });

  test('le prescrizioni avanzate danno 120 s ai superset di complementari e '
      'la rampa ad accessory e secondary', () {
    for (final p in kb.prescriptions.where(
      (p) => p.experience.contains('over_2_years'),
    )) {
      expect(p.compoundSupersetRestSeconds, isNotNull, reason: p.id);
      // In definizione nessuna rampa del volume (P-FAT-LOSS).
      if (p.appliesTo.contains('fat_loss')) {
        expect(p.rampRoles, isEmpty, reason: p.id);
        continue;
      }
      expect(p.rampRoles, {'accessory', 'secondary'}, reason: p.id);
      expect(p.rampSets, 1, reason: p.id);
    }
    expect(kb.volumeRampFromWeek, 3);
  });
}
