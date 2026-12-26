import '../contract/profile.dart';
import '../kb/knowledge_base.dart';
import '../kb/models.dart';
import 'balance_heavy_share.dart';
import 'choose_exercises.dart';
import 'raise_to_band.dart';
import 'session_time.dart';
import 'weekly_volume.dart';

// Valore di `equipment` del bilanciere (formato del contratto).
const String _barbell = 'barbell';

// Ruolo degli esercizi principali (formato del template).
const String _roleMain = 'main';

/// Ultimo passo: le tirate stanno dietro alle spinte (`P-PUSH-PULL`). Finché le
/// serie di spinta della settimana sono più di `pushPull.maxRatio` volte quelle
/// di tirata e il dorso ha meno serie del petto, una serie in più a una tirata
/// del piano, da quella che ne ha meno; prima le pesanti, se la prescrizione
/// ha una quota di serie pesanti.
///
/// Se la seduta non ha tempo, lo danno prima un superset di due esercizi
/// leggeri (`P-SUPERSET-TRIM`) o della tirata con una distensione sopra la testa
/// (`P-SUPERSET-COMPOUND`), poi nella stessa seduta le croci, le
/// distensioni non principali e gli altri isolamenti, mai un'alzata principale
/// (nemmeno la panca pesante di un'altra seduta), un multiarticolare per le
/// gambe, un esercizio dell'enfasi o un'estensione garantita. Chi cede resta
/// sopra il minimo della fascia (con la forza sopra `weeklyFloor`); la quota
/// pesante non scende sotto quella della prescrizione. Se non basta, una
/// distensione non principale lascia il posto a una tirata; infine una spinta
/// che in un superset ha più serie della tirata accanto ne perde una. Senza
/// modo, o senza il valore nella KB, il piano resta com'è.
List<ChosenSession> balancePulls(
  List<ChosenSession> sessions,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb,
) {
  final rule = kb.pushPull;
  if (rule == null) return sessions;
  var work = sessions;
  while (pushesLead(work, rule, prescription, kb)) {
    final next = _oneMorePull(work, rule, profile, prescription, kb);
    if (next == null) break;
    work = next;
  }
  // Se non basta, una distensione che non è un'alzata principale lascia il
  // posto a una tirata con le stesse serie.
  while (pushesLead(work, rule, prescription, kb)) {
    final next = _pullForPress(work, rule, profile, prescription, kb);
    if (next == null) break;
    work = next;
  }
  // In un superset la spinta non tiene più serie della tirata che ha accanto,
  // anche quando al dorso le serie le danno gli stacchi.
  while (_ratioLead(work, rule, prescription) > 0) {
    final next = _evenPress(work, rule, profile, prescription, kb);
    if (next == null) break;
    work = next;
  }
  return work;
}

/// Vero se in un superset la spinta [at] di [slots], con [more] serie in più, ne
/// ha più della tirata che ha accanto (`P-PUSH-PULL`).
bool pushOutgrowsPull(
  List<ChosenSlot> slots,
  int at,
  KbPushPull? rule,
  KbPrescription prescription, {
  int more = 1,
}) =>
    rule != null &&
    rule.push.contains(slots[at].exercise.pattern) &&
    slots.any(
      (o) =>
          rule.pull.contains(o.exercise.pattern) &&
          _setsOf(o, prescription) < _setsOf(slots[at], prescription) + more,
    );

/// [work] con una serie in meno a una spinta non principale che in un superset
/// ne ha più della tirata; null se nessuna può cederla: il suo muscolo resta
/// sopra `weeklyFloor`, l'esercizio sopra `minSetsPerExercise`.
List<ChosenSession>? _evenPress(
  List<ChosenSession> work,
  KbPushPull rule,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb,
) {
  final minSets = prescription.minSetsPerExercise;
  final floor = kb.weeklyVolumeFloor;
  if (minSets == null || floor == null) return null;
  final spared = {
    for (final id in profile.emphasis) ...?kb.emphases[id]?.muscles,
  };
  final volume = weeklyVolume(work, prescription, kb);
  for (final (i, session) in work.indexed) {
    for (final (b, block) in session.blocks.indexed) {
      for (final (j, press) in block.slots.indexed) {
        final sets = _setsOf(press, prescription);
        final muscle = press.exercise.primaryMuscle;
        if (!_counts(press, prescription) ||
            !rule.push.contains(press.exercise.pattern) ||
            press.slot.role == _roleMain ||
            press.fromEmphasis ||
            spared.contains(muscle) ||
            sets <= minSets ||
            (volume[muscle] ?? 0) - kb.primaryWeight < floor ||
            !pushOutgrowsPull(block.slots, j, rule, prescription, more: 0)) {
          continue;
        }
        return [...work]..[i] = withSlotSets(session, b, j, sets - 1);
      }
    }
  }
  return null;
}

/// [work] con una distensione non principale al posto della quale c'è una
/// tirata del template, nella seduta con meno tirate; null se nessuna può
/// lasciare il posto: il pattern della spinta deve restare in un'altra seduta,
/// il petto deve restare almeno pari al dorso, la seduta nel tempo e i muscoli
/// della tirata sotto il tetto della settimana.
List<ChosenSession>? _pullForPress(
  List<ChosenSession> work,
  KbPushPull rule,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb,
) {
  final spared = {
    for (final id in profile.emphasis) ...?kb.emphases[id]?.muscles,
  };
  final cap = kb.weeklyVolumeCapFor(profile.experience, profile.goal);
  final slots = [
    for (final s in work)
      for (final b in s.session.blocks)
        for (final slot in b.slots) slot.forGoal(profile.goal),
  ];
  int pullsOf(ChosenSession s) => s.blocks
      .expand((b) => b.slots)
      .where((x) => rule.pull.contains(x.exercise.pattern))
      .length;
  int days(String pattern) => work
      .where(
        (s) => s.blocks
            .expand((b) => b.slots)
            .any((x) => x.exercise.pattern == pattern),
      )
      .length;
  final order = [for (var i = 0; i < work.length; i++) i]
    ..sort((a, b) {
      final byPulls = pullsOf(work[a]) - pullsOf(work[b]);
      return byPulls != 0 ? byPulls : a - b;
    });
  for (final i in order) {
    final session = work[i];
    final here = [
      for (final x in session.blocks.expand((b) => b.slots)) x.exercise.id,
    ];
    for (final (b, block) in session.blocks.indexed.toList().reversed) {
      for (final (j, press) in block.slots.indexed) {
        if (!_counts(press, prescription) ||
            press.slot.role == _roleMain ||
            !press.exercise.isCompound ||
            !rule.push.contains(press.exercise.pattern) ||
            press.fromEmphasis ||
            spared.contains(press.exercise.primaryMuscle) ||
            days(press.exercise.pattern) < 2 ||
            _onlyBarbell(press, work, prescription)) {
          continue;
        }
        for (final slot in slots) {
          if (!rule.pull.contains(slot.pattern) ||
              slot.role != press.slot.role) {
            continue;
          }
          final pool = withoutAvoided(
            withoutFamily(
              availableCandidates(slot, profile, kb),
              here,
              kb,
            ).toList(),
            profile,
          );
          for (final e in pool) {
            if (!e.isCompound ||
                !rule.pull.contains(e.pattern) ||
                e.loadFallback ||
                !block.slots.indexed.every(
                  (o) =>
                      o.$1 == j ||
                      (kb.nearby(
                            o.$2.exercise,
                            e,
                            equipment: profile.equipment,
                          ) &&
                          !rule.pull.contains(o.$2.exercise.pattern) &&
                          !shareMuscle(o.$2.exercise, e)),
                )) {
              continue;
            }
            final next = ChosenSession(
              session.session,
              [...session.blocks]
                ..[b] = ChosenBlock(
                  block.type,
                  block.label,
                  [...block.slots]
                    ..[j] = ChosenSlot(
                      slot,
                      e,
                      sets: press.sets,
                      rampSets: press.rampSets,
                    ),
                ),
            );
            final plan = [...work]..[i] = next;
            final volume = weeklyVolume(plan, prescription, kb);
            if (chosenSessionMinutes(next, profile, prescription, kb) >
                    profile.sessionDurationMin ||
                (volume[rule.pushMuscle] ?? 0) + 1e-9 <
                    (volume[rule.pullMuscle] ?? 0) ||
                _overCap(plan, e, cap, prescription, kb)) {
              continue;
            }
            return plan;
          }
        }
      }
    }
  }
  return null;
}

/// Vero se, con la forza, [press] è l'unica distensione della settimana con il
/// bilanciere per il suo pattern: è un'alzata, non una spinta di troppo
/// (`P-STRENGTH-STRUCTURE`).
bool _onlyBarbell(
  ChosenSlot press,
  List<ChosenSession> work,
  KbPrescription prescription,
) =>
    prescription.heavySetShare != null &&
    press.exercise.equipment == _barbell &&
    work
            .expand((s) => s.blocks)
            .expand((b) => b.slots)
            .where(
              (x) =>
                  x.exercise.equipment == _barbell &&
                  x.exercise.pattern == press.exercise.pattern,
            )
            .length <
        2;

int _setsOf(ChosenSlot slot, KbPrescription prescription) =>
    slot.sets ?? prescription.roles[slot.slot.role]!.sets;

bool _counts(ChosenSlot slot, KbPrescription prescription) {
  final role = prescription.roles[slot.slot.role];
  return role != null && !role.optional && role.countsTowardDuration;
}

/// Vero se le serie di spinta della settimana superano `maxRatio` volte quelle
/// di tirata e il dorso ha meno serie del petto (`P-PUSH-PULL`).
bool pushesLead(
  List<ChosenSession> work,
  KbPushPull rule,
  KbPrescription prescription,
  KnowledgeBase kb,
) => pushLead(work, rule, prescription, kb) > 0;

/// Di quante serie le spinte superano la quota ammessa sulle tirate; 0 se stanno
/// nella quota o se il muscolo delle tirate non ne ha di meno.
double pushLead(
  List<ChosenSession> work,
  KbPushPull rule,
  KbPrescription prescription,
  KnowledgeBase kb,
) {
  final volume = weeklyVolume(work, prescription, kb);
  final lead = _ratioLead(work, rule, prescription);
  return (volume[rule.pullMuscle] ?? 0) < (volume[rule.pushMuscle] ?? 0)
      ? lead
      : 0;
}

/// Di quante serie le spinte superano `maxRatio` volte le tirate; 0 se non le
/// superano o se la settimana non ha tirate.
double _ratioLead(
  List<ChosenSession> work,
  KbPushPull rule,
  KbPrescription prescription,
) {
  var push = 0;
  var pull = 0;
  for (final s in work) {
    for (final slot in s.blocks.expand((b) => b.slots)) {
      if (!_counts(slot, prescription)) continue;
      if (rule.push.contains(slot.exercise.pattern)) {
        push += _setsOf(slot, prescription);
      } else if (rule.pull.contains(slot.exercise.pattern)) {
        pull += _setsOf(slot, prescription);
      }
    }
  }
  final lead = push - rule.maxRatio * pull;
  return pull > 0 && lead > 0 ? lead : 0;
}

List<ChosenSession>? _oneMorePull(
  List<ChosenSession> work,
  KbPushPull rule,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb,
) {
  final share = prescription.heavySetShare;
  final most = prescription.backOffSets?.maxSets ?? kb.raiseMaxSets;
  final cap = kb.weeklyVolumeCapFor(profile.experience, profile.goal);
  if (most == null) return null;
  final options = <({int i, int b, int j, int sets, bool heavy})>[];
  for (var i = 0; i < work.length; i++) {
    final blocks = work[i].blocks;
    for (var b = 0; b < blocks.length; b++) {
      for (var j = 0; j < blocks[b].slots.length; j++) {
        final slot = blocks[b].slots[j];
        if (!_counts(slot, prescription) ||
            !rule.pull.contains(slot.exercise.pattern)) {
          continue;
        }
        final sets = _setsOf(slot, prescription);
        if (sets + (slot.rampSets ?? 0) >= most) continue;
        final role = prescription.roles[slot.slot.role]!;
        options.add((
          i: i,
          b: b,
          j: j,
          sets: sets,
          heavy: share != null && isHeavySlot(slot, role, share.repsMax),
        ));
      }
    }
  }
  options.sort((x, y) {
    if (x.heavy != y.heavy) return x.heavy ? -1 : 1;
    if (x.sets != y.sets) return x.sets - y.sets;
    if (x.i != y.i) return x.i - y.i;
    return x.b != y.b ? x.b - y.b : x.j - y.j;
  });
  for (final o in options) {
    final pull = work[o.i].blocks[o.b].slots[o.j];
    if (overAxialCap(work[o.i].blocks, pull.exercise, 1, prescription, kb) ||
        overSessionCap(
          sessionVolume(work[o.i].blocks, prescription, kb, includeRamp: true),
          pull.exercise,
          1,
          profile.goal,
          kb,
        )) {
      continue;
    }
    final fitted = _fitted(
      work,
      o.i,
      withSlotSets(work[o.i], o.b, o.j, o.sets + 1),
      pull.exercise,
      rule,
      profile,
      prescription,
      kb,
    );
    if (fitted == null) continue;
    var next = [...work]..[o.i] = fitted;
    if (share != null && _lighter(work, next, prescription, share)) {
      // La quota pesante resta se una serie moderata lascia il posto.
      final less = _donate(
        work,
        o.i,
        fitted,
        pull.exercise,
        rule,
        profile,
        prescription,
        kb,
        whole: false,
      );
      if (less == null || !_even(less, prescription)) continue;
      next = [...work]..[o.i] = less;
      if (_lighter(work, next, prescription, share)) continue;
    }
    if (_overCap(next, pull.exercise, cap, prescription, kb)) continue;
    return next;
  }
  return null;
}

/// Vero se in [plan] un muscolo di [exercise] supera [cap] nella settimana più
/// carica (`P-VOL-BAND-CAP`).
bool _overCap(
  List<ChosenSession> plan,
  KbExercise exercise,
  double? cap,
  KbPrescription prescription,
  KnowledgeBase kb,
) {
  if (cap == null) return false;
  final peak = weeklyVolume(plan, prescription, kb, includeRamp: true);
  return [
    exercise.primaryMuscle,
    ...exercise.secondaryMuscles,
  ].any((m) => (peak[m] ?? 0) > cap + 1e-9);
}

/// Vero se [after] ha meno serie pesanti della quota [share] e meno di
/// [before]: mai sotto la quota e, se era già sotto, mai più in basso.
bool _lighter(
  List<ChosenSession> before,
  List<ChosenSession> after,
  KbPrescription prescription,
  ({int repsMax, double minShare}) share,
) {
  final x = heavySets(before, prescription, share.repsMax);
  final y = heavySets(after, prescription, share.repsMax);
  return y.heavy < share.minShare * y.total &&
      y.heavy * x.total < x.heavy * y.total;
}

/// [session], la seduta [index] di [work] con una serie di [pull] in più,
/// riportata nel tempo; null se non c'è modo o se un superset si sbilancia.
ChosenSession? _fitted(
  List<ChosenSession> work,
  int index,
  ChosenSession session,
  KbExercise pull,
  KbPushPull rule,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb,
) {
  bool fits(ChosenSession s) =>
      chosenSessionMinutes(s, profile, prescription, kb) <=
      profile.sessionDurationMin;
  var now = session;
  if (!fits(now)) {
    now =
        pairedToFit(now, profile, prescription, kb) ??
        _withPress(now, pull, rule, profile, prescription, kb) ??
        now;
  }
  // Al più un isolamento intero per una serie, e solo con la forza: due
  // esercizi per una serie non valgono lo scambio.
  var whole = prescription.heavySetShare != null;
  int slots(ChosenSession s) => s.blocks.fold(0, (n, b) => n + b.slots.length);
  while (!fits(now) || !_even(now, prescription)) {
    final next = _donate(
      work,
      index,
      now,
      pull,
      rule,
      profile,
      prescription,
      kb,
      whole: whole,
    );
    if (next == null) return null;
    if (slots(next) < slots(now)) whole = false;
    now = next;
  }
  return now;
}

/// [session] con la tirata [pull], in un blocco singolo, in superset con una
/// distensione singola non principale con le stesse serie o una di differenza
/// (`P-SUPERSET-COMPOUND`): solo per chi si allena da più di due anni, mai con
/// un'alzata principale né oltre `trimMaxSupersets` superset. Null se non c'è.
ChosenSession? _withPress(
  ChosenSession session,
  KbExercise pull,
  KbPushPull rule,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb,
) {
  if (profile.experience != experienceAdvanced ||
      session.blocks.where((b) => b.type == 'superset').length >=
          (kb.trimMaxSupersets ?? 0)) {
    return null;
  }
  ChosenSlot? single(ChosenBlock b) {
    if (b.type != 'single' || b.slots.length != 1) return null;
    final slot = b.slots.single;
    return slot.slot.role != _roleMain && _counts(slot, prescription)
        ? slot
        : null;
  }

  final blocks = [...session.blocks];
  final a = blocks.indexWhere((b) => single(b)?.exercise.id == pull.id);
  if (a < 0) return null;
  final sets = _setsOf(blocks[a].slots.single, prescription);
  for (var i = 0; i < blocks.length; i++) {
    final press = single(blocks[i]);
    if (press == null ||
        !press.exercise.isCompound ||
        !rule.push.contains(press.exercise.pattern) ||
        press.exercise.primaryMuscle == rule.pushMuscle ||
        // Attrezzi vicini (`P-SUPERSET-NEARBY`).
        !kb.nearby(press.exercise, pull, equipment: profile.equipment) ||
        (_setsOf(press, prescription) - sets).abs() > 1) {
      continue;
    }
    final first = a < i ? a : i;
    final second = a < i ? i : a;
    blocks[first] = ChosenBlock('superset', 'A', [
      ...blocks[first].slots,
      ...blocks[second].slots,
    ]);
    blocks.removeAt(second);
    return ChosenSession(session.session, relabelSupersets(blocks));
  }
  return null;
}

/// Vero se in ogni superset le serie differiscono al più di una.
bool _even(ChosenSession session, KbPrescription prescription) {
  for (final b in session.blocks) {
    if (b.type != 'superset') continue;
    final sets = [for (final s in b.slots) _setsOf(s, prescription)]..sort();
    if (sets.last - sets.first > 1) return false;
  }
  return true;
}

/// [session] con una serie in meno a chi può cederla, o con un isolamento in
/// meno; null se nessuno può.
ChosenSession? _donate(
  List<ChosenSession> work,
  int index,
  ChosenSession session,
  KbExercise pull,
  KbPushPull rule,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb, {
  required bool whole,
}) {
  final minSets = prescription.minSetsPerExercise;
  final least = kb.heavyShareMinExercises;
  final floor = kb.weeklyVolumeFloor;
  if (minSets == null || least == null || floor == null) return null;
  final week = [...work]..[index] = session;
  final volume = weeklyVolume(week, prescription, kb);
  final spared = {
    for (final id in profile.emphasis) ...?kb.emphases[id]?.muscles,
  };
  final direct = <String, int>{};
  var here = 0;
  for (var i = 0; i < week.length; i++) {
    for (final slot in week[i].blocks.expand((b) => b.slots)) {
      if (!_counts(slot, prescription)) continue;
      if (i == index) here++;
      direct.update(
        slot.exercise.primaryMuscle,
        (n) => n + 1,
        ifAbsent: () => 1,
      );
    }
  }
  final share = prescription.heavySetShare;
  final strength = share != null;
  var short = false;
  if (share != null) {
    final c = heavySets(week, prescription, share.repsMax);
    short = c.heavy < share.minShare * c.total;
  }
  final large = kb.oppositeMuscles.keys.toSet();
  // Nella panca che non è principale, senza la forza, una serie passa alla
  // tirata anche sotto il minimo della fascia: chi cede resta almeno alla pari
  // con chi riceve.
  final helped = [
    for (final m in pull.secondaryMuscles)
      if (!kb.volumeExcludedMuscles.contains(m)) volume[m] ?? 0.0,
  ];
  final leastHelped = helped.isEmpty
      ? volume[rule.pullMuscle] ?? 0
      : helped.reduce((a, b) => a < b ? a : b);
  bool keeps(
    String m,
    double less, {
    bool stays = false,
    bool fromBench = false,
  }) {
    // Con la forza un muscolo piccolo cede serie, se l'esercizio resta.
    if (strength && stays && !large.contains(m)) return true;
    if (kb.volumeExcludedMuscles.contains(m)) return true;
    final now = volume[m] ?? 0;
    final left = now - less + 1e-9;
    // Il petto non finisce sotto il dorso.
    if (m == rule.pushMuscle && left < (volume[rule.pullMuscle] ?? 0)) {
      return false;
    }
    // Con la forza conta il minimo di fondo; altrimenti chi è sotto il minimo
    // della fascia non cede.
    if (fromBench &&
        left >=
            (m == rule.pushMuscle
                ? volume[rule.pullMuscle] ?? 0
                : leastHelped)) {
      return true;
    }
    final min = strength ? floor : kb.weeklyVolumeMinFor(m, profile.goal);
    return left >= (min ?? floor);
  }

  ({int b, int j, int sets})? best;
  (int, double)? bestRank;
  for (var b = 0; b < session.blocks.length; b++) {
    final slots = session.blocks[b].slots;
    for (var j = 0; j < slots.length; j++) {
      final slot = slots[j];
      final e = slot.exercise;
      final m = e.primaryMuscle;
      if (!_counts(slot, prescription) ||
          slot.slot.role == _roleMain ||
          // Con la forza le alzate laterali garantite cedono serie, non il posto.
          (slot.guaranteed && !strength) ||
          slot.fromEmphasis ||
          m == rule.pullMuscle ||
          spared.contains(m) ||
          (slot.rampSets ?? 0) > 0) {
        continue;
      }
      final isPush = rule.push.contains(e.pattern);
      // Solo spinte non principali e isolamenti.
      if (!e.isIsolation && !isPush) continue;
      final bench = e.heavyCompound && m == rule.pushMuscle;
      if (bench && strength) continue;
      final sets = _setsOf(slot, prescription);
      final int after;
      if (sets > minSets) {
        after = sets - 1;
      } else if (whole &&
          e.isIsolation &&
          !slot.guaranteed &&
          here > least &&
          (direct[m] ?? 0) > 1 &&
          // Un altro muscolo grande tiene le sue sedute (`P-FREQ-MIN-2`).
          (m == rule.pushMuscle || !kb.trimProtectedMuscles.contains(m))) {
        after = 0;
      } else {
        continue;
      }
      final given = (sets - after).toDouble();
      if (!keeps(
            m,
            given * kb.primaryWeight,
            stays: after > 0,
            fromBench: isPush && m == rule.pushMuscle,
          ) ||
          !e.secondaryMuscles
              // Con la forza il lavoro indiretto conta per i muscoli grandi.
              .where(
                (x) =>
                    !pull.secondaryMuscles.contains(x) &&
                    (!strength || large.contains(x)),
              )
              .every(
                (x) => keeps(
                  x,
                  given * kb.secondaryWeight,
                  fromBench: isPush && m == rule.pushMuscle,
                ),
              )) {
        continue;
      }
      // Prima croci e distensioni, poi le serie degli altri, poi un isolamento
      // intero; a parità il muscolo con più serie. Sotto la quota pesante una
      // distensione pesante cede per ultima.
      final tier =
          share != null &&
              short &&
              isHeavySlot(
                slot,
                prescription.roles[slot.slot.role]!,
                share.repsMax,
              )
          ? 3
          : isPush || m == rule.pushMuscle
          ? 0
          : after > 0
          ? 1
          : 2;
      final v = volume[m] ?? 0;
      final top = bestRank;
      if (top == null || tier < top.$1 || (tier == top.$1 && v >= top.$2)) {
        bestRank = (tier, v);
        best = (b: b, j: j, sets: after);
      }
    }
  }
  final at = best;
  if (at == null) return null;
  final next = withSlotSets(session, at.b, at.j, at.sets);
  return at.sets > 0
      ? next
      : ChosenSession(next.session, relabelSupersets(next.blocks));
}
