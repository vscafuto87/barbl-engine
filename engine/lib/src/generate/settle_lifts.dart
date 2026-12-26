import '../contract/profile.dart';
import '../kb/knowledge_base.dart';
import '../kb/models.dart';
import 'balance_heavy_share.dart';
import 'balance_pulls.dart';
import 'choose_exercises.dart';
import 'cover_floor.dart';
import 'raise_to_band.dart';
import 'session_time.dart';
import 'week_guard.dart';
import 'weekly_volume.dart';

/// Con la forza, l'ultima lettura della settimana (`P-STRENGTH-SETTLE`): i passi
/// prima guardano una seduta o un muscolo alla volta, e insieme possono lasciare
///
/// - un'alzata principale con meno serie di una sua variante, o la panca con
///   meno serie del rematore della stessa seduta;
/// - un muscolo sotto la quota del suo opposto (`balancedMinShare`);
/// - una seduta con meno esercizi di `heavyShareMinExercises`;
/// - il muscolo della panca sotto il minimo della fascia del livello;
/// - le serie pesanti sotto la loro quota (`P-STRENGTH-REP-ZONE`).
///
/// Per ogni difetto prova gli scambi della settimana, dal più piccolo, e tiene
/// il primo che lo riduce senza crearne altri: la seduta resta nel tempo,
/// nessun muscolo supera il tetto o perde quello che non può perdere
/// ([losesGround]), e nessuno perde il suo unico esercizio.
List<ChosenSession> settleLifts(
  List<ChosenSession> sessions,
  KbTemplate template,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb,
) {
  final share = prescription.heavySetShare;
  final minSets = prescription.minSetsPerExercise;
  if (share == null || minSets == null) return sessions;
  // Prima la struttura, poi la quota: una quota già piena non lascia posto a un
  // esercizio che manca.
  return _settled(
    _settled(sessions, share, template, profile, prescription, kb),
    share,
    template,
    profile,
    prescription,
    kb,
    heavy: true,
  );
}

/// Gli scambi di [settleLifts]; con [heavy] cercano anche la quota di serie
/// pesanti.
List<ChosenSession> _settled(
  List<ChosenSession> sessions,
  ({int repsMax, double minShare}) share,
  KbTemplate template,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb, {
  bool heavy = false,
}) {
  final cap = kb.weeklyVolumeCapFor(profile.experience, profile.goal);
  final axialMax = kb.axialMaxSets;
  var work = sessions;
  var now = _Issues.of(work, share, profile, prescription, kb, light: heavy);
  while (!now.none) {
    List<ChosenSession>? next;
    final held = weeklyVolume(work, prescription, kb, includeRamp: true);
    final swaps = [
      for (var i = 0; i < work.length; i++)
        _swaps(
          work,
          i,
          template,
          profile,
          prescription,
          kb,
          short: now.short.contains(i),
        ).map((s) => (i, s)),
      if (heavy) _lighter(work, profile, prescription, kb),
    ];
    for (final (i, o) in swaps.expand((s) => s)) {
      final session = _fitted(o, profile, prescription, kb);
      if (session == null) continue;
      final week = [...work]..[i] = session;
      final then = _Issues.of(
        week,
        share,
        profile,
        prescription,
        kb,
        light: heavy,
      );
      if (!then.better(now) ||
          _loses(work, week, prescription, kb) ||
          _tooLong(work[i], session, profile, prescription, kb) ||
          // Un esercizio che manca vale più di una quota di serie pesanti già
          // mancata.
          losesGround(
            work,
            week,
            profile,
            prescription,
            kb,
            missedHeavyShare: then.missing < now.missing,
          )) {
        continue;
      }
      final volume = weeklyVolume(week, prescription, kb, includeRamp: true);
      // La zona lombare non si carica oltre il suo tetto (`P-AXIAL-SESSION-CAP`).
      if (axialMax != null) {
        final load = axialSets(session.blocks, prescription, kb);
        if (load > axialMax &&
            load > axialSets(work[i].blocks, prescription, kb)) {
          continue;
        }
      }
      // Una seduta non dà a un muscolo più del suo tetto (`P-VOL-SESSION-CAP`).
      if (_overSession(work[i], session, profile, prescription, kb)) continue;
      // Un muscolo già oltre il tetto non blocca gli scambi degli altri: conta
      // chi cresce.
      if (cap != null &&
          volume.entries.any(
            (e) =>
                e.value > cap + _tiny && e.value > (held[e.key] ?? 0) + _tiny,
          )) {
        continue;
      }
      next = week;
      break;
    }
    if (next == null) return work;
    work = next;
    now = _Issues.of(work, share, profile, prescription, kb, light: heavy);
  }
  return work;
}

/// I difetti di una settimana: quanto manca, per ogni tipo.
class _Issues {
  _Issues(
    this.behind,
    this.uneven,
    this.lead,
    this.over,
    this.short,
    this.missing,
    this.under,
    this.pairs,
    this.light,
  );

  factory _Issues.of(
    List<ChosenSession> week,
    ({int repsMax, double minShare}) heavy,
    Profile profile,
    KbPrescription prescription,
    KnowledgeBase kb, {
    required bool light,
  }) {
    final goal = profile.goal;
    final volume = weeklyVolume(week, prescription, kb);
    var uneven = 0.0;
    for (final r in kb.balancedMinShares) {
      final a = volume[r.a] ?? 0, b = volume[r.b] ?? 0;
      final gap = r.share * (a > b ? a : b) - (a > b ? b : a);
      if (gap > _tiny) uneven += gap;
    }
    final least = kb.heavyShareMinExercises ?? 0;
    final counts = [for (final s in week) _exercises(s, prescription)];
    final pulls = kb.pushPull;
    final sets = heavySets(week, prescription, heavy.repsMax);
    final lacking = heavy.minShare * sets.total - sets.heavy;
    return _Issues(
      setsBehind(week, heavy.repsMax, prescription),
      uneven,
      pulls == null ? 0 : pushLead(week, pulls, prescription, kb),
      overhead(week, prescription),
      {
        for (var i = 0; i < week.length; i++)
          if (counts[i] < least) i,
      },
      counts.fold(0, (n, c) => c < least ? n + least - c : n),
      // I muscoli della panca: gli altri li tengono la quota e le alzate.
      {
        for (final s in week)
          for (final b in s.blocks)
            for (final x in b.slots)
              if (x.exercise.pattern == _presses) x.exercise.primaryMuscle,
      }.fold(0, (n, m) {
        final gap = (kb.weeklyVolumeMinFor(m, goal) ?? 0) - (volume[m] ?? 0);
        return gap > _tiny ? n + gap : n;
      }),
      _unevenPairs(week, prescription),
      light && lacking > _tiny ? lacking : 0,
    );
  }

  final int behind;
  final double uneven;

  /// Serie di spinta oltre la quota sulle tirate (`P-PUSH-PULL`).
  final double lead;

  /// Serie sopra la testa oltre quelle di panca (`P-STRENGTH-STRUCTURE`).
  final int over;
  final Set<int> short;
  final int missing;

  /// Serie che mancano al muscolo della panca per arrivare al minimo della
  /// fascia.
  final double under;

  /// Serie di differenza, oltre una, nei superset (`P-SUPERSET-TRIM`).
  final int pairs;

  /// Serie pesanti che mancano alla loro quota (`P-STRENGTH-REP-ZONE`).
  final double light;

  bool get none =>
      behind == 0 &&
      uneven == 0 &&
      missing == 0 &&
      over == 0 &&
      under == 0 &&
      light == 0;

  /// Vero se nessun difetto cresce e almeno uno cala. Un muscolo della panca già
  /// sotto il minimo può cedere ancora solo a due muscoli da pareggiare.
  bool better(_Issues than) =>
      behind <= than.behind &&
      uneven <= than.uneven + _tiny &&
      missing <= than.missing &&
      lead <= than.lead + _tiny &&
      over <= than.over &&
      (under <= than.under + _tiny ||
          than.under > _tiny && uneven < than.uneven - _tiny) &&
      pairs <= than.pairs &&
      (behind < than.behind ||
          uneven < than.uneven - _tiny ||
          over < than.over ||
          under < than.under - _tiny ||
          light < than.light - _tiny ||
          missing < than.missing);
}

int _unevenPairs(List<ChosenSession> week, KbPrescription prescription) {
  var gap = 0;
  for (final b in week.expand((s) => s.blocks)) {
    if (b.slots.length != 2) continue;
    final d =
        (_setsOf(b.slots.first, prescription) -
                _setsOf(b.slots.last, prescription))
            .abs();
    if (d > 1) gap += d - 1;
  }
  return gap;
}

/// Di quante serie le distensioni sopra la testa superano quelle orizzontali.
int overhead(List<ChosenSession> week, KbPrescription prescription) {
  int of(String pattern) => [
    for (final s in week)
      for (final b in s.blocks)
        for (final x in b.slots)
          if (x.exercise.pattern == pattern &&
              !(prescription.roles[x.slot.role]?.optional ?? true))
            _setsOf(x, prescription),
  ].fold(0, (a, b) => a + b);
  final bench = of(_presses), above = of(_overhead);
  return above > bench ? above - bench : 0;
}

/// Serie che mancano alle alzate principali per non restare dietro a una loro
/// variante più pesante di lavoro (o al rematore della stessa seduta, per le
/// distensioni).
int setsBehind(
  List<ChosenSession> week,
  int repsMax,
  KbPrescription prescription,
) {
  final mainMax = prescription.roles[_roleMain]?.repsMax ?? 0;
  final lifts = <({int session, KbExercise exercise, int sets, bool main})>[
    for (final (i, s) in week.indexed)
      for (final b in s.blocks)
        for (final x in b.slots)
          if (prescription.roles[x.slot.role] case final role?)
            if (!role.optional && isHeavySlot(x, role, repsMax))
              (
                session: i,
                exercise: x.exercise,
                sets: _setsOf(x, prescription),
                main: x.exercise.heavyCompound && role.repsMax <= mainMax,
              ),
  ];
  var missing = 0;
  for (final (i, o) in lifts.indexed) {
    final row = o.exercise.pattern == _rows;
    // Tra due alzate principali viene prima quella che apre la settimana.
    final mains = (o.main ? lifts.take(i) : lifts).where(
      (m) =>
          m.main &&
          m.exercise.id != o.exercise.id &&
          (row
              ? m.session == o.session && m.exercise.pattern == _presses
              : m.exercise.pattern == o.exercise.pattern),
    );
    if (mains.isEmpty) continue;
    final most = mains.map((m) => m.sets).reduce((a, b) => a > b ? a : b);
    if (most < o.sets) missing += o.sets - most;
  }
  return missing;
}

/// Gli scambi della seduta [i], dal più piccolo: una serie in più, una serie che
/// passa da un esercizio a un altro, una in meno, un isolamento al posto di un
/// altro; con [short], anche un isolamento in più, con le serie che servono
/// tolte agli altri.
Iterable<ChosenSession> _swaps(
  List<ChosenSession> work,
  int i,
  KbTemplate template,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb, {
  required bool short,
}) sync* {
  final session = work[i];
  final minSets = prescription.minSetsPerExercise!;
  final mainSets = prescription.minSetsMain ?? minSets;
  final most = kb.raiseMaxSets ?? minSets;
  final spared = {
    for (final id in profile.emphasis) ...?kb.emphases[id]?.muscles,
  };
  final slots = [
    for (final (b, x) in session.blocks.indexed)
      for (final (j, s) in x.slots.indexed)
        if (!(prescription.roles[s.slot.role]?.optional ?? true))
          (b: b, j: j, slot: s, sets: _setsOf(s, prescription)),
  ];
  final gives = [
    for (final s in slots)
      if (!spared.contains(s.slot.exercise.primaryMuscle) &&
          s.sets > (s.slot.slot.role == _roleMain ? mainSets : minSets))
        s,
  ]..sort((a, b) => _cost(a.slot).compareTo(_cost(b.slot)));
  final gets = [
    for (final s in slots)
      if (s.sets < most &&
          // Chi comincia impara lo stacco da terra con le serie del ruolo
          // (`P-STRENGTH-NOVICE`).
          !(profile.experience == experienceBeginner &&
              s.slot.exercise.technicalDemandHigh &&
              s.sets >= prescription.roles[s.slot.slot.role]!.sets))
        s,
  ];
  ChosenSession less(
    ChosenSession from,
    ({int b, int j, ChosenSlot slot, int sets}) s,
  ) => withSlotSets(from, s.b, s.j, s.sets - 1);

  for (final x in gets) {
    yield withSlotSets(session, x.b, x.j, x.sets + 1);
  }
  for (final y in gives) {
    for (final x in gets) {
      if (x.slot == y.slot) continue;
      yield less(withSlotSets(session, x.b, x.j, x.sets + 1), y);
    }
  }
  for (final y in gives) {
    yield less(session, y);
  }

  // Un isolamento per un altro muscolo al posto di uno della seduta.
  final muscles = {
    for (final r in kb.balancedMinShares) ...[r.a, r.b],
  };
  for (final y in slots) {
    if (!y.slot.exercise.isIsolation ||
        spared.contains(y.slot.exercise.primaryMuscle)) {
      continue;
    }
    for (final m in muscles) {
      if (m == y.slot.exercise.primaryMuscle) continue;
      final by = isolationFor(work, i, m, template, profile, prescription, kb);
      if (by == null) continue;
      yield ChosenSession(session.session, [
        for (final (b, x) in session.blocks.indexed)
          ChosenBlock(x.type, x.label, [
            for (final s in x.slots)
              b == y.b && identical(s, y.slot)
                  ? ChosenSlot(by.slot, by.exercise, sets: y.sets)
                  : s,
          ]),
      ]);
    }
  }

  if (!short) return;
  // Un esercizio in più, da solo o con un altro nello stesso superset; se serve
  // con una o due serie in meno agli altri, o al posto di un complementare.
  final trained = [
    for (final m in kb.trimProtectedMuscles.followedBy(kb.directMuscles)) m,
  ];
  final added = [
    for (final m in {...muscles, ...trained})
      if (isolationFor(work, i, m, template, profile, prescription, kb)
          case final by?)
        ChosenSlot(by.slot, by.exercise, fromExtension: true, sets: minSets),
  ];
  final bases = [
    session,
    for (final y in gives) less(session, y),
    for (final (n, y) in gives.indexed)
      for (final z in gives.skip(n + 1)) less(less(session, y), z),
    for (final y in gives)
      if (y.sets - 2 >= minSets) withSlotSets(session, y.b, y.j, y.sets - 2),
  ];
  for (final base in bases) {
    for (final a in added) {
      yield _with(base, [a], prescription);
    }
  }
  for (final y in slots) {
    if (y.slot.slot.role == _roleMain) continue;
    final base = withSlotSets(session, y.b, y.j, 0);
    for (final (n, a) in added.indexed) {
      for (final c in added.skip(n + 1)) {
        yield _with(base, [a, c], prescription);
      }
    }
  }
}

/// Con poche serie pesanti può uscire un esercizio leggero di un muscolo che
/// resta allenato in due sedute: prima quello del muscolo con più serie. Dà la
/// seduta e come diventa.
Iterable<(int, ChosenSession)> _lighter(
  List<ChosenSession> work,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb,
) sync* {
  final spared = {
    for (final id in profile.emphasis) ...?kb.emphases[id]?.muscles,
  };
  final volume = weeklyVolume(work, prescription, kb);
  final trained = trainedFrom(prescription, kb);
  final light = [
    for (final (i, s) in work.indexed)
      for (final (b, x) in s.blocks.indexed)
        for (final (j, y) in x.slots.indexed)
          if (y.slot.role != _roleMain &&
              !(prescription.roles[y.slot.role]?.optional ?? true) &&
              !spared.contains(y.exercise.primaryMuscle))
            (
              i: i,
              b: b,
              j: j,
              muscle: y.exercise.primaryMuscle,
              compound: y.exercise.isCompound ? y.exercise.pattern : null,
            ),
  ]..sort((x, y) => (volume[y.muscle] ?? 0).compareTo(volume[x.muscle] ?? 0));
  // Per ultimi chi toglie alla seduta il suo ultimo isolamento e, dopo, chi
  // porta un muscolo grande sotto le serie che la forza gli lascia.
  final bare = <(int, ChosenSession)>[];
  final low = <(int, ChosenSession)>[];
  for (final y in light) {
    final without = withSlotSets(work[y.i], y.b, y.j, 0);
    final week = [...work]..[y.i] = without;
    // Un multiarticolare esce solo se il suo pattern resta in due sedute.
    final pattern = y.compound;
    final twice =
        pattern == null ||
        week
                .where(
                  (s) => s.blocks
                      .expand((b) => b.slots)
                      .any((x) => x.exercise.pattern == pattern),
                )
                .length >=
            2;
    if (!twice ||
        // Una seduta tiene il suo ultimo superset.
        (_hasSuperset(work[y.i]) && !_hasSuperset(without)) ||
        sessionsTraining(week, y.muscle, trained, prescription, kb) < 2) {
      continue;
    }
    // E la sua ultima tecnica: la prende un isolamento che resta.
    final gone = work[y.i].blocks[y.b].slots[y.j];
    final kept =
        !_hasTechnique(work[y.i], profile) || _hasTechnique(without, profile)
        ? without
        : _handedOn(without, gone.slot.lastSet, profile, prescription);
    if (kept == null) continue;
    if (largeMuscles(kb).contains(y.muscle) &&
        (weeklyVolume(week, prescription, kb)[y.muscle] ?? 0) + _tiny <
            (kb.strengthLargeFloor ?? 0)) {
      low.add((y.i, kept));
    } else if (_isolations(work[y.i], prescription) > 0 &&
        _isolations(kept, prescription) == 0) {
      bare.add((y.i, kept));
    } else {
      yield (y.i, kept);
    }
  }
  yield* bare;
  yield* low;
}

int _isolations(ChosenSession session, KbPrescription prescription) => session
    .blocks
    .expand((b) => b.slots)
    .where(
      (s) =>
          s.exercise.isIsolation &&
          !(prescription.roles[s.slot.role]?.optional ?? true),
    )
    .length;

bool _hasSuperset(ChosenSession session) =>
    session.blocks.any((b) => b.slots.length > 1);

/// Se un esercizio di [session] chiude con una tecnica sull'ultima serie.
bool _hasTechnique(ChosenSession session, Profile profile) => session.blocks
    .expand((b) => b.slots)
    .any((s) => effectiveLastSet(s.slot, s.exercise, profile) != null);

/// [session] con la tecnica [lastSet] sull'ultimo isolamento che la regge; null
/// se non ce n'è uno.
ChosenSession? _handedOn(
  ChosenSession session,
  String? lastSet,
  Profile profile,
  KbPrescription prescription,
) {
  for (var b = session.blocks.length - 1; b >= 0; b--) {
    final block = session.blocks[b];
    for (var j = block.slots.length - 1; j >= 0; j--) {
      final s = block.slots[j];
      if (!s.exercise.isIsolation ||
          (prescription.roles[s.slot.role]?.optional ?? true) ||
          lastSetFor(lastSet, s.exercise, profile) == null) {
        continue;
      }
      return ChosenSession(session.session, [
        ...session.blocks.take(b),
        ChosenBlock(block.type, block.label, [
          ...block.slots.take(j),
          s.withLastSet(lastSet),
          ...block.slots.skip(j + 1),
        ]),
        ...session.blocks.skip(b + 1),
      ]);
    }
  }
  return null;
}

/// Chi cede per primo: gli isolamenti, poi i complementari, poi le principali.
int _cost(ChosenSlot s) => s.exercise.isIsolation
    ? 0
    : s.slot.role == _roleMain
    ? 2
    : 1;

ChosenSession _with(
  ChosenSession session,
  List<ChosenSlot> added,
  KbPrescription prescription,
) => ChosenSession(
  session.session,
  insertExtensions(session.blocks, const [], [
    for (final a in added) ChosenBlock('single', null, [a]),
  ], prescription),
);

/// [session] nel tempo scelto, se serve con due esercizi in superset; null se
/// non ci sta.
ChosenSession? _fitted(
  ChosenSession session,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb,
) =>
    chosenSessionMinutes(session, profile, prescription, kb) <=
        profile.sessionDurationMin
    ? session
    : pairedToFit(session, profile, prescription, kb);

/// Vero se un muscolo perde il suo unico esercizio, o la settimana l'unico
/// multiarticolare di un pattern (`P-PATTERNS`).
bool _loses(
  List<ChosenSession> before,
  List<ChosenSession> after,
  KbPrescription prescription,
  KnowledgeBase kb,
) {
  Set<String> of(List<ChosenSession> week) => {
    for (final s in week)
      for (final b in s.blocks)
        for (final x in b.slots) ...{
          x.exercise.primaryMuscle,
          if (x.exercise.isCompound) x.exercise.pattern,
        },
  };
  return of(before).difference(of(after)).isNotEmpty;
}

/// Vero se un muscolo cresce oltre il tetto per seduta (`P-VOL-SESSION-CAP`).
bool _overSession(
  ChosenSession before,
  ChosenSession after,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb,
) {
  final had = sessionVolume(before.blocks, prescription, kb);
  final has = sessionVolume(after.blocks, prescription, kb);
  return has.entries.any((e) {
    final max = kb.sessionMaxFor(e.key, profile.goal);
    return max != null &&
        !kb.volumeExcludedMuscles.contains(e.key) &&
        e.value > max + _tiny &&
        e.value > (had[e.key] ?? 0) + _tiny;
  });
}

/// Vero se la seduta di chi comincia cresce oltre le sue serie
/// (`P-NOVICE-SESSION`).
bool _tooLong(
  ChosenSession before,
  ChosenSession after,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb,
) {
  final most = kb.maxSetsFor(profile.experience);
  if (most == null) return false;
  int of(ChosenSession s) => [
    for (final b in s.blocks)
      for (final x in b.slots)
        if (!(prescription.roles[x.slot.role]?.optional ?? true))
          _setsOf(x, prescription),
  ].fold(0, (a, b) => a + b);
  return of(after) > most && of(after) > of(before);
}

int _exercises(ChosenSession session, KbPrescription prescription) => session
    .blocks
    .expand((b) => b.slots)
    .where((s) => !(prescription.roles[s.slot.role]?.optional ?? true))
    .length;

int _setsOf(ChosenSlot s, KbPrescription prescription) =>
    s.sets ?? prescription.roles[s.slot.role]!.sets;

const String _roleMain = 'main';
const String _presses = 'horizontal_push';
const String _overhead = 'vertical_push';
const String _rows = 'horizontal_pull';
const double _tiny = 1e-9;
