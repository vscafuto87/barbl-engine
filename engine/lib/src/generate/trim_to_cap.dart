import '../contract/profile.dart';
import '../kb/knowledge_base.dart';
import '../kb/models.dart';
import 'choose_exercises.dart';
import 'raise_to_band.dart';
import 'weekly_volume.dart';

/// Passo finale del volume: nessun muscolo resta sopra il tetto della fascia
/// del livello (`bandMaxByExperience`, `P-VOL-BAND-CAP`) nella settimana più
/// carica (rampa compresa). Serve soprattutto a chi ha meno di sei mesi, il
/// cui tetto (12) è più basso delle serie che alcuni template danno già di
/// base. A ogni passo, per il muscolo più sopra il tetto, toglie una serie a
/// uno slot non principale che lo allena: prima una serie della rampa, poi una
/// serie dello slot finché resta sopra `timeBudget.minSetsPerExercise`, poi
/// un'estensione intera; per ultimo un esercizio intero, se la seduta ne ha un
/// altro per lo stesso muscolo. Tra gli slot sceglie prima quelli che hanno il
/// muscolo come primario, poi l'ordine dei ruoli (isolamenti prima dei
/// complementari) e poi l'ultimo della settimana. Gli slot dell'enfasi,
/// scelta della persona, e le estensioni garantite non si toccano. Una serie
/// tolta non porta un altro muscolo della fascia sotto il suo minimo. Se per un
/// muscolo non resta niente da togliere, resta com'è; i muscoli dell'enfasi
/// non si toccano. Se così non c'è niente da togliere, un muscolo secondario
/// può scendere sotto il minimo di una sola serie secondaria.
List<ChosenSession> trimToCap(
  List<ChosenSession> sessions,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb,
) {
  final cap = kb.weeklyVolumeCapFor(profile.experience, profile.goal);
  if (cap == null) return sessions;
  // Con il tetto generale i passi precedenti lo rispettano già, e il margine
  // sopra la fascia resta all'enfasi: può avanzare solo una serie della rampa,
  // e si toglie quella, a qualunque muscolo.
  final rampOnly = cap >= (kb.weeklyVolumeCap ?? cap);
  final work = [
    for (final s in sessions)
      ChosenSession(s.session, [
        for (final b in s.blocks) ChosenBlock(b.type, b.label, [...b.slots]),
      ]),
  ];
  final minSets = prescription.minSetsPerExercise ?? 1;
  final excluded = kb.volumeExcludedMuscles;
  // I muscoli dell'enfasi sono una scelta della persona: non si tagliano.
  final stuck = <String>{
    if (!rampOnly)
      for (final id in profile.emphasis) ...?kb.emphases[id]?.muscles,
  };

  // Muscoli per cui niente si toglie senza portarne un altro sotto il minimo.
  final lenient = <String>{};
  while (true) {
    final peak = weeklyVolume(work, prescription, kb, includeRamp: true);
    String? muscle;
    var worst = 0.0;
    for (final e in peak.entries) {
      if (stuck.contains(e.key)) continue;
      final over = e.value - cap;
      if (over > 1e-9 && over > worst) {
        worst = over;
        muscle = e.key;
      }
    }
    if (muscle == null) break;
    // Il minimo si controlla sulle settimane senza rampa: togliere una serie
    // della rampa non le tocca.
    final base = weeklyVolume(work, prescription, kb);

    ({int s, int b, int j, int kind})? best;
    var bestKey = (primary: 4, rank: 1 << 30, kind: 3, order: 0);
    var order = 0;
    for (var s = 0; s < work.length; s++) {
      final blocks = work[s].blocks;
      for (var b = 0; b < blocks.length; b++) {
        for (var j = 0; j < blocks[b].slots.length; j++) {
          order++;
          final slot = blocks[b].slots[j];
          final role = prescription.roles[slot.slot.role];
          if (role == null ||
              slot.slot.role == 'main' ||
              slot.fromEmphasis ||
              slot.guaranteed) {
            continue;
          }
          final ex = slot.exercise;
          final primary = ex.primaryMuscle == muscle;
          if (!primary && !ex.secondaryMuscles.contains(muscle)) continue;
          final sets = slot.sets ?? role.sets;
          // 0: una serie della rampa; 1: una serie dello slot; 2: l'estensione;
          // 3: un esercizio intero, se la seduta ne ha un altro per il muscolo.
          final int kind;
          if ((slot.rampSets ?? 0) > 0) {
            kind = 0;
          } else if (rampOnly) {
            continue;
          } else if (sets > minSets) {
            kind = 1;
          } else if (slot.fromExtension) {
            kind = 2;
          } else if (slot.slot.role != 'core' &&
              _trainedTwice(work[s].blocks, ex.primaryMuscle)) {
            kind = 3;
          } else {
            continue;
          }
          if (kind != 0 &&
              !_keepsOthersInBand(
                ex,
                muscle,
                kind,
                sets,
                base,
                excluded,
                kb,
                profile,
                slack: lenient.contains(muscle) ? kb.secondaryWeight : 0.0,
              )) {
            continue;
          }
          final key = (
            primary: (primary ? 0 : 1) + (kind == 3 ? 2 : 0),
            rank: _rank(slot.slot.role),
            kind: kind,
            order: -order,
          );
          if (_better(key, bestKey)) {
            bestKey = key;
            best = (s: s, b: b, j: j, kind: kind);
          }
        }
      }
    }
    final at = best;
    if (at == null) {
      if (lenient.add(muscle)) continue;
      stuck.add(muscle);
      continue;
    }
    final slots = work[at.s].blocks[at.b].slots;
    final slot = slots[at.j];
    switch (at.kind) {
      case 0:
        final ramp = slot.rampSets! - 1;
        slots[at.j] = slot.withRampSets(ramp);
        if (ramp == 0) slots[at.j] = slots[at.j].withoutRamp();
      case 1:
        slots[at.j] = slot.withSets(
          (slot.sets ?? prescription.roles[slot.slot.role]!.sets) - 1,
        );
      default:
        slots.removeAt(at.j);
    }
    final blocks = work[at.s].blocks;
    if (slots.isEmpty) {
      blocks.removeAt(at.b);
    } else if (slots.length == 1 && blocks[at.b].type == 'superset') {
      blocks[at.b] = ChosenBlock('single', null, slots);
    }
  }
  return work;
}

/// Vero se [blocks] hanno almeno due esercizi con [muscle] come primario.
bool _trainedTwice(List<ChosenBlock> blocks, String muscle) =>
    blocks
        .expand((b) => b.slots)
        .where((s) => s.exercise.primaryMuscle == muscle)
        .length >=
    2;

/// Ordine dei ruoli: prima il finisher, poi gli isolamenti, poi i
/// complementari (nomi di ruolo del formato del template).
int _rank(String role) => switch (role) {
  'core' => 0,
  'accessory' => 1,
  'secondary' => 2,
  _ => 3,
};

bool _better(
  ({int primary, int rank, int kind, int order}) a,
  ({int primary, int rank, int kind, int order}) b,
) {
  if (a.primary != b.primary) return a.primary < b.primary;
  if (a.rank != b.rank) return a.rank < b.rank;
  if (a.kind != b.kind) return a.kind < b.kind;
  return a.order < b.order;
}

/// Togliere a [ex] una serie (o, con [kind] 2 o 3, tutte le sue [sets]) non porta
/// sotto il minimo della fascia un muscolo diverso da [muscle] che ci stava.
bool _keepsOthersInBand(
  KbExercise ex,
  String muscle,
  int kind,
  int sets,
  Map<String, double> volume,
  Set<String> excluded,
  KnowledgeBase kb,
  Profile profile, {
  required double slack,
}) {
  final removed = kind >= 2 ? sets : 1;
  bool ok(String m, double weight) {
    if (m == muscle || excluded.contains(m)) return true;
    final min = kb.weeklyVolumeMinFor(m, profile.goal, profile.experience);
    final v = volume[m] ?? 0;
    if (min == null || v + 1e-9 < min) return true;
    final under = m == ex.primaryMuscle ? 0 : slack;
    return v - removed * weight + 1e-9 >= min - under;
  }

  if (!ok(ex.primaryMuscle, kb.primaryWeight)) return false;
  for (final m in ex.secondaryMuscles) {
    if (!ok(m, kb.secondaryWeight)) return false;
  }
  return true;
}

/// Porta le serie che caricano la zona lombare di ogni seduta entro il tetto di
/// `P-AXIAL-SESSION-CAP`: una alla volta, dall'esercizio non principale che ne ha
/// di più (a parità, l'ultimo), mai sotto `timeBudget.minSetsPerExercise`. Il
/// tempo che si libera va ai passi seguenti. Con l'obiettivo forza, dove il
/// tetto vale solo per le serie di back-off, restituisce [sessions].
List<ChosenSession> trimAxial(
  List<ChosenSession> sessions,
  KbPrescription prescription,
  KnowledgeBase kb,
) {
  final max = kb.axialMaxSets;
  final minSets = prescription.minSetsPerExercise;
  if (max == null || minSets == null || prescription.heavySetShare != null) {
    return sessions;
  }
  return [
    for (final s in sessions) _axialWithin(s, max, minSets, prescription, kb),
  ];
}

ChosenSession _axialWithin(
  ChosenSession session,
  int max,
  int minSets,
  KbPrescription prescription,
  KnowledgeBase kb,
) {
  var now = session;
  while (axialSets(now.blocks, prescription, kb) > max) {
    ({int b, int j, int sets})? most;
    for (var b = 0; b < now.blocks.length; b++) {
      final slots = now.blocks[b].slots;
      for (var j = 0; j < slots.length; j++) {
        final slot = slots[j];
        final sets = slot.sets ?? prescription.roles[slot.slot.role]?.sets;
        if (sets == null ||
            sets <= minSets ||
            slot.slot.role == 'main' ||
            !loadsAxially(slot.exercise, kb)) {
          continue;
        }
        if (most == null || sets >= most.sets) most = (b: b, j: j, sets: sets);
      }
    }
    if (most == null) return now;
    final at = most;
    now = ChosenSession(now.session, [
      for (var b = 0; b < now.blocks.length; b++)
        if (b != at.b)
          now.blocks[b]
        else
          ChosenBlock(now.blocks[b].type, now.blocks[b].label, [
            for (var j = 0; j < now.blocks[b].slots.length; j++)
              j == at.j
                  ? now.blocks[b].slots[j].withSets(at.sets - 1)
                  : now.blocks[b].slots[j],
          ]),
    ]);
  }
  return now;
}

/// Un muscolo di `neverHighest` (`parameters/belowBand`, i glutei) non ha più
/// serie di tutti gli altri se la persona non l'ha scelto come enfasi
/// (`P-GLUTES-CAP`): il suo isolamento con più serie ne cede una alla volta,
/// mai sotto il minimo per esercizio né sotto il minimo della fascia.
List<ChosenSession> trimHighest(
  List<ChosenSession> sessions,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb,
) {
  final minSets = prescription.minSetsPerExercise;
  if (minSets == null || prescription.heavySetShare != null) return sessions;
  final spared = {
    for (final id in profile.emphasis) ...?kb.emphases[id]?.muscles,
  };
  var work = sessions;
  for (final muscle in kb.neverHighestMuscles) {
    if (spared.contains(muscle)) continue;
    while (true) {
      final volume = weeklyVolume(work, prescription, kb);
      final own = volume[muscle] ?? 0;
      final floor =
          kb.weeklyVolumeMinFor(muscle, profile.goal, profile.experience) ?? 0;
      if (own - kb.primaryWeight + 1e-9 < floor ||
          volume.entries.any((e) => e.key != muscle && e.value + 1e-9 >= own)) {
        break;
      }
      ({int i, int b, int j, int sets})? most;
      for (final (i, session) in work.indexed) {
        for (final (b, block) in session.blocks.indexed) {
          int setsOf(ChosenSlot s) =>
              s.sets ?? prescription.roles[s.slot.role]!.sets;
          for (final (j, slot) in block.slots.indexed) {
            final sets = setsOf(slot);
            if (slot.exercise.isIsolation &&
                slot.exercise.primaryMuscle == muscle &&
                sets > minSets &&
                // Un superset resta equilibrato.
                block.slots.every((s) => setsOf(s) <= sets) &&
                sets >= (most?.sets ?? 0)) {
              most = (i: i, b: b, j: j, sets: sets);
            }
          }
        }
      }
      final at = most;
      if (at == null) break;
      work = [...work]
        ..[at.i] = withSlotSets(work[at.i], at.b, at.j, at.sets - 1);
    }
  }
  return work;
}
