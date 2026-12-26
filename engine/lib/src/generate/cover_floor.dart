import '../contract/profile.dart';
import '../kb/knowledge_base.dart';
import '../kb/models.dart';
import 'balance_pulls.dart';
import 'choose_exercises.dart';
import 'raise_to_band.dart';
import 'session_time.dart';
import 'superset_fill.dart';
import 'week_guard.dart';
import 'weekly_volume.dart';

// Valore dell'obiettivo del profilo (formato del contratto).
const String _goalStrength = 'strength';

/// Muscoli della fascia di volume: i primari della KB che non ne sono esclusi.
Set<String> bandMuscles(KnowledgeBase kb) => {
  for (final e in kb.exercises.values)
    if (!kb.volumeExcludedMuscles.contains(e.primaryMuscle)) e.primaryMuscle,
};

/// Serie frazionarie che mancano ai muscoli della fascia per arrivare al loro
/// minimo; 0 = nessun muscolo è sotto.
double bandShortfall(
  List<ChosenSession> sessions,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb,
) {
  final volume = weeklyVolume(sessions, prescription, kb);
  var missing = 0.0;
  for (final m in bandMuscles(kb)) {
    final floor = kb.weeklyVolumeMinFor(m, profile.goal, profile.experience);
    final gap = (floor ?? 0) - (volume[m] ?? 0);
    if (gap > 1e-9) missing += gap;
  }
  return missing;
}

/// Quanti muscoli della fascia non hanno nessuna serie, nemmeno da secondari.
int untrained(
  List<ChosenSession> sessions,
  KbPrescription prescription,
  KnowledgeBase kb,
) {
  final volume = weeklyVolume(sessions, prescription, kb);
  return bandMuscles(kb).where((m) => (volume[m] ?? 0) == 0).length;
}

/// Quando il tempo non basta per tutti, nessun muscolo resta trascurato
/// (`P-VOL-FLOOR`): finché un muscolo della fascia ha meno di
/// `weeklyFloor` serie frazionarie, dal più lontano, una serie in più a un suo
/// esercizio o, se non basta, un isolamento nuovo con il minimo di serie, preso
/// dagli slot del template per una seduta con lo stesso focus.
///
/// Il tempo viene da due esercizi messi in superset (`P-SUPERSET-TRIM`) o dalle
/// serie di chi ne ha di più: chi cede resta sopra `weeklyFloor` e almeno alla
/// pari con chi riceve, chi resta sotto il suo opposto cede per ultimo, nessun
/// multiarticolare esce e un esercizio principale non scende sotto
/// `minSetsMain`. Se non c'è modo, il muscolo resta com'è.
/// Con [bare] lo stesso, ma per le braccia senza nessuna serie diretta
/// (`P-ARMS-DIRECT`).
/// Con l'obiettivo forza vale per i soli muscoli grandi, anche quando la
/// settimana li allena in una seduta sola: le serie pesanti cedono per ultime.
/// Senza il valore nella KB restituisce [sessions].
List<ChosenSession> coverFloor(
  List<ChosenSession> sessions,
  KbTemplate template,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb, {
  bool bare = false,
}) {
  final floor = kb.weeklyVolumeFloor;
  final minSets = prescription.minSetsPerExercise;
  final strength = profile.goal == _goalStrength;
  if (floor == null || minSets == null || strength && bare) {
    return sessions;
  }
  final muscles =
      (bare
              ? kb.directMuscles
              : strength
              ? largeMuscles(kb)
              : bandMuscles(kb))
          .toList()
        ..sort();
  final trained = trainedFrom(prescription, kb);
  final stuck = <String>{};
  var work = sessions;
  while (true) {
    final volume = weeklyVolume(work, prescription, kb);
    double of(String m) => volume[m] ?? 0;
    final isolated = {
      for (final s in work)
        for (final b in s.blocks)
          for (final x in b.slots)
            if (x.exercise.isIsolation) x.exercise.primaryMuscle,
    };
    // Con la forza un muscolo grande sta anche in almeno due sedute
    // (`P-FREQ-MIN-2`).
    bool once(String m) =>
        sessionsTraining(work, m, trained, prescription, kb) < 2;
    String? muscle;
    for (final m in muscles) {
      if (stuck.contains(m) ||
          (bare
              ? isolated.contains(m)
              : of(m) + 1e-9 >= floor && !(strength && once(m)))) {
        continue;
      }
      if (muscle == null || of(m) < of(muscle)) muscle = m;
    }
    if (muscle == null) return work;
    List<ChosenSession>? next;
    final options = [
      if (!bare) ..._oneMoreSet(work, muscle, prescription, kb),
      ..._newExercises(work, muscle, template, profile, prescription, kb),
    ];
    final swaps = bare
        ? _swaps(work, muscle, floor, template, profile, prescription, kb)
        : const <_Option>[];
    // Le tirate cedono serie solo se così le spinte non le superano ancora di
    // più (`P-PUSH-PULL`), finché c'è un altro modo.
    final ratio = kb.pushPull;
    final lead = ratio == null ? 0.0 : pushLead(work, ratio, prescription, kb);
    // Prima ogni seduta in cui nessuno resta sotto il suo opposto, poi quelle
    // in cui ci resta al più delle serie di un isolamento e, per un muscolo senza nessuna serie,
    // anche le altre.
    for (final (balance, keepsPulls) in [
      for (final keeps in [if (ratio != null) true, false])
        for (final b in [
          _Balance.even,
          _Balance.close,
          if (bare || of(muscle) == 0) _Balance.any,
        ])
          (b, keeps),
    ]) {
      for (final option
          in balance == _Balance.even ? options : [...swaps, ...options]) {
        final fitted = _madeToFit(
          option.session,
          muscle,
          _with(work, option.index, option.session),
          floor,
          profile,
          prescription,
          kb,
          balance: balance,
          bare: bare,
          keepsPulls: keepsPulls,
        );
        if (fitted == null) continue;
        final week = _with(work, option.index, fitted);
        if (keepsPulls &&
            pushLead(week, ratio!, prescription, kb) > lead + 1e-9) {
          continue;
        }
        if (strength) {
          // Un muscolo che stava in una seduta sola ne guadagna una.
          if (of(muscle) + 1e-9 >= floor &&
              sessionsTraining(week, muscle, trained, prescription, kb) < 2) {
            continue;
          }
        }
        if ((bare || strength) &&
            losesGround(work, week, profile, prescription, kb, volume: !bare)) {
          continue;
        }
        next = week;
        break;
      }
      if (next != null) break;
    }
    if (next == null) {
      stuck.add(muscle);
    } else {
      // Se così le spinte superano di più le tirate, una serie torna a queste
      // prima di passare al muscolo dopo (`P-PUSH-PULL`).
      work =
          ratio != null && pushLead(next, ratio, prescription, kb) > lead + 1e-9
          ? balancePulls(next, profile, prescription, kb)
          : next;
    }
  }
}

List<ChosenSession> _with(
  List<ChosenSession> sessions,
  int index,
  ChosenSession session,
) => [
  for (var i = 0; i < sessions.length; i++) i == index ? session : sessions[i],
];

/// Quanto chi cede può restare sotto il suo opposto.
enum _Balance { even, close, any }

typedef _Option = ({int index, ChosenSession session});

int _setsOf(ChosenSlot slot, KbPrescription prescription) =>
    slot.sets ?? prescription.roles[slot.slot.role]!.sets;

/// Vero se [slot], che conta nella durata, può cambiare serie.
bool _counts(ChosenSlot slot, KbPrescription prescription) {
  final role = prescription.roles[slot.slot.role];
  return role != null && !role.optional && role.countsTowardDuration;
}

/// Vero se con [sets] serie lo slot [j] resta in pari, o a una serie, con gli
/// altri del suo superset.
bool _even(ChosenBlock block, int j, int sets, KbPrescription prescription) {
  for (var n = 0; n < block.slots.length; n++) {
    if (n != j && (_setsOf(block.slots[n], prescription) - sets).abs() > 1) {
      return false;
    }
  }
  return true;
}

/// Una serie in più a un esercizio di [muscle], prima a chi ne ha meno.
List<_Option> _oneMoreSet(
  List<ChosenSession> work,
  String muscle,
  KbPrescription prescription,
  KnowledgeBase kb,
) {
  final most = kb.raiseMaxSets ?? 0;
  final found = <(int, _Option)>[];
  for (var i = 0; i < work.length; i++) {
    final blocks = work[i].blocks;
    for (var b = 0; b < blocks.length; b++) {
      for (var j = 0; j < blocks[b].slots.length; j++) {
        final slot = blocks[b].slots[j];
        if (slot.exercise.primaryMuscle != muscle ||
            !_counts(slot, prescription)) {
          continue;
        }
        final sets = _setsOf(slot, prescription) + 1;
        if (sets + (slot.rampSets ?? 0) > most ||
            !_even(blocks[b], j, sets, prescription) ||
            overAxialCap(blocks, slot.exercise, 1, prescription, kb)) {
          continue;
        }
        found.add((
          sets,
          (index: i, session: withSlotSets(work[i], b, j, sets)),
        ));
      }
    }
  }
  // Ordinamento stabile: a parità di serie, l'ordine della settimana.
  return [
    for (var s = 0; s <= most; s++)
      for (final f in found)
        if (f.$1 == s) f.$2,
  ];
}

/// Un isolamento nuovo per [muscle], prima nelle sedute che non lo allenano.
List<_Option> _newExercises(
  List<ChosenSession> work,
  String muscle,
  KbTemplate template,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb,
) {
  final minSets = prescription.minSetsPerExercise!;
  final fresh = <_Option>[];
  final again = <_Option>[];
  for (var i = 0; i < work.length; i++) {
    final session = work[i];
    if (sessionIsFull(
      session.blocks,
      profile,
      prescription,
      kb,
      needed: true,
    )) {
      continue;
    }
    final found = isolationFor(
      work,
      i,
      muscle,
      template,
      profile,
      prescription,
      kb,
    );
    if (found == null) continue;
    final sets = prescription.roles[found.slot.role]!.sets;
    final added = ChosenSession(
      session.session,
      insertExtensions(session.blocks, const [], [
        ChosenBlock('single', null, [
          ChosenSlot(
            found.slot,
            found.exercise,
            sets: minSets < sets ? minSets : sets,
          ),
        ]),
      ], prescription),
    );
    (_trains(session, muscle) > 0 ? again : fresh).add((
      index: i,
      session: added,
    ));
  }
  return [...fresh, ...again];
}

/// Un isolamento per [muscle] al posto, e con le serie, di uno per un muscolo
/// che nella settimana ne ha un altro e resta almeno a [floor] serie
/// (`P-ARMS-DIRECT`): una delle due alzate laterali diventa un curl. Prima chi
/// resta con più serie.
List<_Option> _swaps(
  List<ChosenSession> work,
  String muscle,
  double floor,
  KbTemplate template,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb,
) {
  final volume = weeklyVolume(work, prescription, kb);
  final spared = {
    ...kb.directMuscles,
    for (final id in profile.emphasis) ...?kb.emphases[id]?.muscles,
  };
  final found = <(double, _Option)>[];
  for (var i = 0; i < work.length; i++) {
    final blocks = work[i].blocks;
    for (var b = 0; b < blocks.length; b++) {
      for (var j = 0; j < blocks[b].slots.length; j++) {
        final old = blocks[b].slots[j];
        final m = old.exercise.primaryMuscle;
        if (!old.exercise.isIsolation ||
            old.slot.role == _roleMain ||
            spared.contains(m) ||
            !_counts(old, prescription)) {
          continue;
        }
        final sets = _setsOf(old, prescription);
        final left = (volume[m] ?? 0) - sets * kb.primaryWeight;
        final alone = [
          for (final s in work)
            for (final x in s.blocks.expand((b) => b.slots))
              if (!identical(x, old) && x.exercise.primaryMuscle == m) x,
        ].isEmpty;
        // Un muscolo fuori dalla fascia può cedere il suo unico isolamento.
        if (!kb.cedeFirstMuscles.contains(m) &&
            (alone || left + 1e-9 < floor)) {
          continue;
        }
        final partners = [
          for (final x in blocks[b].slots)
            if (!identical(x, old)) x.exercise,
        ];
        if (partners.any(
          (e) =>
              e.primaryMuscle == muscle || e.secondaryMuscles.contains(muscle),
        )) {
          continue;
        }
        final by = isolationFor(
          work,
          i,
          muscle,
          template,
          profile,
          prescription,
          kb,
          suits: (c) => partners.every(
            (e) => kb.nearby(e, c, equipment: profile.equipment),
          ),
        );
        if (by == null) continue;
        found.add((
          left,
          (
            index: i,
            session: ChosenSession(work[i].session, [
              for (var k = 0; k < blocks.length; k++)
                if (k != b)
                  blocks[k]
                else
                  ChosenBlock(blocks[k].type, blocks[k].label, [
                    for (final x in blocks[k].slots)
                      identical(x, old)
                          ? ChosenSlot(by.slot, by.exercise, sets: sets)
                          : x,
                  ]),
            ]),
          ),
        ));
      }
    }
  }
  // Ordinamento stabile: a parità, l'ordine della settimana.
  final order = [for (var n = 0; n < found.length; n++) n]
    ..sort((a, b) {
      final by = found[b].$1.compareTo(found[a].$1);
      return by != 0 ? by : a.compareTo(b);
    });
  return [for (final n in order) found[n].$2];
}

/// Un isolamento per [muscle] adatto alla seduta [i], preso dagli slot del
/// template (prima quelli della seduta, poi quelli di sedute uguali); null se
/// non ce n'è.
({KbSlot slot, KbExercise exercise})? isolationFor(
  List<ChosenSession> work,
  int i,
  String muscle,
  KbTemplate template,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb, {
  bool Function(KbExercise)? suits,
}) {
  final focusOf = {for (final s in template.sessions) s.id: s.focus};
  final slots = <(String, KbSlot)>[
    for (final s in template.sessions)
      for (final b in s.blocks)
        for (final x in b.slots) (s.id, x),
    for (final e in template.extensions) (e.session, e.slot),
  ];
  final usedInWeek = {
    for (final s in work)
      for (final b in s.blocks)
        for (final x in b.slots) x.exercise.id,
  };
  final session = work[i];
  final here = [
    for (final b in session.blocks)
      for (final x in b.slots) x.exercise,
  ];
  // Prima gli slot della seduta stessa, poi quelli di sedute uguali.
  final own = [
    for (final s in slots)
      if (s.$1 == session.session.id) s.$2,
    for (final s in slots)
      if (s.$1 != session.session.id && focusOf[s.$1] == session.session.focus)
        s.$2,
  ];
  for (final slot in own) {
    final role = prescription.roles[slot.role];
    if (role == null || role.optional || compoundRoles.contains(slot.role)) {
      continue;
    }
    final pool = withoutAvoided([
      for (final c in extraCandidates(slot, profile, kb))
        if (c.isIsolation &&
            c.primaryMuscle == muscle &&
            (suits == null || suits(c)) &&
            !here.any((e) => kb.sameFamily(e.id, c.id)) &&
            !(profile.experience == experienceBeginner &&
                c.technicalDemandHigh))
          c,
    ], profile);
    if (pool.isEmpty) continue;
    final unused = [
      for (final c in pool)
        if (!usedInWeek.contains(c.id)) c,
    ];
    final from = preferBothSides(
      unused.isNotEmpty ? unused : pool,
      profile,
      kb,
    );
    return (
      slot: slot,
      exercise: pickFromPool(
        from,
        equivalentWidth(slot, profile, from.length),
        '${variantKey(profile, withDuration: false)}|floor|'
        '${session.session.id}|$muscle',
      ),
    );
  }
  return null;
}

/// [session], una seduta di [week] con più lavoro per [muscle], riportata nel
/// tempo: null se non c'è modo senza trascurare un altro muscolo.
ChosenSession? _madeToFit(
  ChosenSession session,
  String muscle,
  List<ChosenSession> week,
  double floor,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb, {
  required _Balance balance,
  bool bare = false,
  bool keepsPulls = false,
}) {
  final volume = weeklyVolume(week, prescription, kb);
  final mains = prescription.minSetsMain;
  final minSets = prescription.minSetsPerExercise!;
  final cedeFirst = kb.cedeFirstMuscles;
  // Una seduta allena un muscolo se gli dà almeno quanto un complementare intero
  // che lo ha da secondario (uno squat per i glutei).
  final trained =
      (prescription.roles[_roleSecondary]?.sets ?? minSets) *
      kb.secondaryWeight;
  final opposites = kb.oppositeMuscles;
  final spared = {
    for (final id in profile.emphasis) ...?kb.emphases[id]?.muscles,
  };
  final heavy = prescription.heavySetShare;
  final lifts = prescription.backOffSets?.twicePatterns ?? const <String>[];
  // Un rematore non è un'alzata della forza, anche quando apre una seduta.
  final pulls = kb.pushPull?.pull ?? const <String>[];
  var now = session;
  while (chosenSessionMinutes(now, profile, prescription, kb) >
      profile.sessionDurationMin) {
    final paired = _paired(now, profile, prescription, kb);
    if (paired != null) {
      now = paired;
      continue;
    }
    final here = sessionVolume(now.blocks, prescription, kb);
    ({int b, int j, int sets})? best;
    var most = double.negativeInfinity;
    for (var b = 0; b < now.blocks.length; b++) {
      final block = now.blocks[b];
      for (var j = 0; j < block.slots.length; j++) {
        final slot = block.slots[j];
        final e = slot.exercise;
        if (e.primaryMuscle == muscle ||
            spared.contains(e.primaryMuscle) ||
            slot.guaranteed ||
            slot.fromEmphasis ||
            keepsPulls && pulls.contains(e.pattern) ||
            !_counts(slot, prescription)) {
          continue;
        }
        final sets = _setsOf(slot, prescription);
        // Con la forza le serie pesanti cedono per ultime, e mai quelle delle
        // alzate della settimana.
        final weighty =
            heavy != null &&
            isHeavySlot(
              slot,
              prescription.roles[slot.slot.role]!,
              heavy.repsMax,
            );
        if (weighty &&
            (slot.slot.role == _roleMain && !pulls.contains(e.pattern) ||
                sets <= minSets ||
                lifts.contains(e.pattern))) {
          continue;
        }
        final least = slot.slot.role == _roleMain && !weighty
            ? (mains ?? sets)
            : minSets;
        // Sotto il minimo esce solo un isolamento intero.
        final int after;
        if (sets > least) {
          after = sets - 1;
        } else if (e.isIsolation &&
            slot.slot.role != _roleMain &&
            // Le braccia tengono la loro serie diretta (`P-ARMS-DIRECT`).
            !(bare && kb.directMuscles.contains(e.primaryMuscle)) &&
            // Un muscolo grande resta nelle sedute che ha (`P-FREQ-MIN-2`),
            // salvo per dare alle braccia la loro serie diretta.
            (bare && balance == _Balance.any ||
                !kb.trimProtectedMuscles.contains(e.primaryMuscle) ||
                _trains(now, e.primaryMuscle) > 1)) {
          after = 0;
        } else {
          continue;
        }
        if (after > 0 && !_even(block, j, after, prescription)) continue;
        final given = sets - after;
        final own = cedeFirst.contains(e.primaryMuscle)
            ? double.infinity
            : (volume[e.primaryMuscle] ?? 0) - given * kb.primaryWeight;
        final receiver = volume[muscle] ?? 0;
        final enough = floor > receiver ? receiver : floor;
        bool stays(String m, double weight) =>
            kb.volumeExcludedMuscles.contains(m) ||
            (volume[m] ?? 0) - given * weight + 1e-9 >=
                (m == e.primaryMuscle ? floor : enough);
        // Chi resterebbe sotto il suo opposto (petto e dorso) cede per ultimo:
        // delle serie di un isolamento se non c'è altro modo, di più solo a un muscolo che non
        // ha nessuna serie.
        final opposite = opposites[e.primaryMuscle];
        final below = opposite != null && own + 1e-9 < (volume[opposite] ?? 0);
        if (below &&
            balance != _Balance.any &&
            (balance == _Balance.even ||
                own + minSets * kb.primaryWeight + 1e-9 <
                    (volume[opposite] ?? 0))) {
          continue;
        }
        // Un muscolo grande resta allenato in ogni seduta che lo allena
        // (`P-FREQ-MIN-2`).
        if (balance != _Balance.any &&
            [e.primaryMuscle, ...e.secondaryMuscles].any((m) {
              if (!kb.trimProtectedMuscles.contains(m)) return false;
              final had = here[m] ?? 0;
              final weight = m == e.primaryMuscle
                  ? kb.primaryWeight
                  : kb.secondaryWeight;
              return had + 1e-9 >= trained &&
                  had - given * weight + 1e-9 < trained;
            })) {
          continue;
        }
        if (!stays(e.primaryMuscle, kb.primaryWeight) ||
            !e.secondaryMuscles
                .where((m) => m != muscle)
                .every((m) => stays(m, kb.secondaryWeight))) {
          continue;
        }
        // Prima una serie in meno, poi un esercizio in meno.
        final score =
            own -
            (below || weighty ? _lastChoice : 0) -
            (after == 0 ? _wholeExercise : 0);
        if (score > most) {
          most = score;
          best = (b: b, j: j, sets: after);
        }
      }
    }
    if (best == null) return null;
    final slot = now.blocks[best.b].slots[best.j];
    addSets(volume, slot.exercise, best.sets - _setsOf(slot, prescription), kb);
    now = withSlotSets(now, best.b, best.j, best.sets);
  }
  // Chi riceve deve averci guadagnato: un multiarticolare che cede serie può
  // togliergliene.
  final before = weeklyVolume(week, prescription, kb)[muscle] ?? 0;
  return (volume[muscle] ?? 0) + 1e-9 < before ? null : now;
}

/// Esercizi di [session] che hanno [muscle] come primario.
int _trains(ChosenSession session, String muscle) => [
  for (final b in session.blocks)
    for (final x in b.slots)
      if (x.exercise.primaryMuscle == muscle) x,
].length;

/// Ordina gli esercizi interi dopo ogni serie singola, e chi resta sotto il suo
/// opposto dopo tutti (non è un valore di
/// dominio: più grande di qualsiasi volume settimanale).
const double _wholeExercise = 1000;
const double _lastChoice = 2 * _wholeExercise;
const String _roleMain = 'main';
const String _roleSecondary = 'secondary';

ChosenSession? _paired(
  ChosenSession session,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb,
) {
  final most = kb.trimMaxSupersets ?? 0;
  if (session.blocks.where((b) => b.type == 'superset').length >= most) {
    return null;
  }
  final next = pairSingles(session.blocks, profile, prescription, kb);
  if (next == null) return null;
  return ChosenSession(session.session, relabelSupersets(next));
}
