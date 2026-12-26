import '../contract/profile.dart';
import '../kb/knowledge_base.dart';
import '../kb/models.dart';
import 'add_back_off_sets.dart';
import 'choose_exercises.dart';
import 'session_time.dart';
import 'superset_fill.dart';
import 'weekly_volume.dart';

/// Priorità di rimozione per ruolo: il numero più basso si toglie per primo.
/// I ruoli `main` non si tolgono mai; il finisher facoltativo (`core`) è il
/// primo a saltare se il suo ruolo conta nella durata (con
/// `countsTowardDuration: false` non si toglie mai, `P-CORE-FINISHER`). Sono nomi di ruolo del formato del
/// template, non numeri di dominio.
const Map<String, int> _removalOrder = {
  'core': 0,
  'accessory': 1,
  'secondary': 2,
};

/// Passo 2b: se una seduta supera `sessionDurationMin` secondo
/// [sessionMinutes], la accorcia finché ci sta (`P-TIME-TRIM`). A ogni passo,
/// tra gli slot non principali delle sedute ancora troppo lunghe, sceglie
/// quello il cui muscolo primario ha più serie frazionarie nella settimana (un
/// muscolo fuori dalla fascia, `excludedMuscles`, prima di tutti, salvo quelli
/// che contano con il volume vero, `capOnlyMuscles`): così il
/// taglio pesa sui muscoli che hanno già più lavoro, spesso le braccia che
/// ricevono anche volume indiretto dai multiarticolari, e non lascia senza
/// lavoro un muscolo grande. Un muscolo grande (`trimProtectedMuscles`) cede
/// una serie solo se dopo resta almeno al volume del muscolo non protetto che
/// ne ha di più, e petto e dorso solo se non finiscono uno sotto l'altro
/// (`balancedMuscles`); se nessuno slot rispetta questa regola, vale il volume più
/// alto. Con una quota di serie pesanti (`heavySetShare`, la forza), a parità
/// di queste regole cede prima il lavoro a ripetizioni moderate. A parità di volume vale l'ordine dei ruoli (prima
/// il finisher facoltativo che conta nel tempo, poi gli isolamenti, poi i
/// complementari) e poi l'ultimo della seduta. L'ultimo multiarticolare di un
/// pattern nella settimana esce solo se non c'è altro da togliere
/// (`P-PATTERNS`), subito dopo l'unico esercizio che dà a un muscolo grande la
/// seconda seduta della settimana (`P-FREQ-MIN-2`), ma perde serie come gli altri. Allo slot scelto toglie una
/// serie se ne ha più di `timeBudget.minSetsPerExercise` (`P-SETS-MIN-2`),
/// altrimenti lo toglie. L'ultimo superset della seduta perde serie ma non
/// esercizi, anche a costo di togliere una serie a un muscolo grande; esce solo
/// se non c'è altro da togliere. Gli esercizi principali non escono; perdono
/// serie, fino a `timeBudget.minSetsMain`, solo al posto di un esercizio intero. Un superset
/// che resta con un solo slot diventa un blocco singolo; un blocco vuoto
/// sparisce. Se una seduta non ci sta nemmeno così, resta com'è e la
/// prescrizione rifiuta il profilo per la durata.
List<ChosenSession> fitToDuration(
  List<ChosenSession> sessions,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb,
) {
  bool missingRole(ChosenSession s) => s.blocks.any(
    (b) => b.slots.any((x) => prescription.roles[x.slot.role] == null),
  );
  final work = [
    for (final s in sessions)
      ChosenSession(s.session, [
        for (final b in s.blocks) ChosenBlock(b.type, b.label, [...b.slots]),
      ]),
  ];
  final touched = <int>{};
  final stuck = <int>{};
  final excluded = kb.volumeExcludedMuscles;
  final cedeFirst = kb.cedeFirstMuscles;
  final protectedMuscles = kb.trimProtectedMuscles;
  final opposites = kb.oppositeMuscles;
  final share = prescription.heavySetShare;
  final minSets = prescription.minSetsPerExercise;
  final mainMin = prescription.minSetsMain;
  final maxSupersets = kb.trimMaxSupersets;
  bool over(int i) =>
      !missingRole(work[i]) &&
      !stuck.contains(i) &&
      sessionMinutes(
            work[i].session.focus,
            work[i].blocks,
            profile,
            prescription,
            kb,
          ) >
          profile.sessionDurationMin;

  while (true) {
    final overIdx = [
      for (var i = 0; i < work.length; i++)
        if (over(i)) i,
    ];
    if (overIdx.isEmpty) break;
    // Prima di togliere lavoro, due esercizi leggeri per muscoli diversi si
    // alternano in superset (`P-SUPERSET-TRIM`).
    if (maxSupersets != null) {
      var paired = false;
      for (final i in overIdx) {
        final blocks = work[i].blocks;
        if (blocks.where((b) => b.type == 'superset').length >= maxSupersets) {
          continue;
        }
        final next = pairSingles(blocks, profile, prescription, kb);
        if (next == null) continue;
        work[i] = ChosenSession(work[i].session, next);
        touched.add(i);
        paired = true;
      }
      if (paired) continue;
    }
    final volume = weeklyVolume(work, prescription, kb);
    // Il muscolo non protetto (e non escluso) con più serie: un muscolo grande
    // protetto cede una serie solo se dopo resta almeno a questo volume.
    var smallest = 0.0;
    for (final e in volume.entries) {
      if (protectedMuscles.contains(e.key) || excluded.contains(e.key)) {
        continue;
      }
      if (e.value > smallest) smallest = e.value;
    }
    // Quanti slot multiarticolari ha ogni pattern nella settimana: l'ultimo
    // di un pattern esce solo se non c'è altro da togliere (`P-PATTERNS`).
    final compoundSlots = <String, int>{};
    for (final s in work) {
      for (final b in s.blocks) {
        for (final x in b.slots) {
          if (x.exercise.isCompound) {
            compoundSlots.update(
              x.slot.pattern,
              (n) => n + 1,
              ifAbsent: () => 1,
            );
          }
        }
      }
    }
    // In quante sedute ogni muscolo grande ha un esercizio suo: la seconda della
    // settimana esce dopo gli isolamenti dei muscoli piccoli (`P-FREQ-MIN-2`).
    int slotsFor(ChosenSession s, String m) => [
      for (final b in s.blocks)
        for (final x in b.slots)
          if (x.exercise.primaryMuscle == m) x,
    ].length;
    final sessionsOf = {
      for (final m in protectedMuscles)
        m: work.where((s) => slotsFor(s, m) > 0).length,
    };
    ({int s, int b, int j})? best;
    var bestKey = (tier: 1 << 30, volume: 0.0, reduce: 1, rank: 0);
    for (final i in overIdx) {
      final blocks = work[i].blocks;
      final supersets = blocks.where((b) => b.type == 'superset').length;
      for (var b = 0; b < blocks.length; b++) {
        for (var j = 0; j < blocks[b].slots.length; j++) {
          final slot = blocks[b].slots[j];
          final rank = _removalOrder[slot.slot.role];
          final role = prescription.roles[slot.slot.role];
          // Uno slot che non conta nella durata non si toglie per il tempo, e
          // nemmeno un'estensione garantita (`P-SIDE-DELTS-FLOOR`).
          if (rank == null ||
              role == null ||
              !role.countsTowardDuration ||
              slot.guaranteed) {
            continue;
          }
          final m = slot.exercise.primaryMuscle;
          final v = cedeFirst.contains(m) ? double.infinity : (volume[m] ?? 0);
          final sets = slot.sets ?? role.sets;
          // Un'alzata principale della forza (`backOffSets`,
          // `P-STRENGTH-BACKOFF`, come la distensione sopra la testa) perde
          // serie fino al minimo ma non esce.
          if (isBackOffLift(slot, prescription) &&
              (minSets == null || sets <= minSets)) {
            continue;
          }
          // Un muscolo grande non scende sotto i muscoli piccoli.
          final after = v - kb.primaryWeight;
          final opposite = opposites[m];
          final protectedOk =
              (!protectedMuscles.contains(m) || after >= smallest - 1e-9) &&
              // Né petto e dorso uno sotto l'altro (`P-PATTERNS`).
              (opposite == null || after + 1e-9 >= (volume[opposite] ?? 0));
          // L'ultimo superset della seduta perde serie ma non esercizi (i
          // superset degli avanzati, P-ADV-STRUCTURE).
          final supersetOk =
              blocks[b].type != 'superset' ||
              supersets > 1 ||
              blocks[b].slots.length > 2 ||
              (minSets != null && sets > minSets);
          // Con una quota di serie pesanti (la forza) il lavoro moderato cede
          // prima di quello pesante (P-STRENGTH-REP-ZONE).
          final heavy = share != null && isHeavySlot(slot, role, share.repsMax);
          // A parità di queste regole, l'ultimo multiarticolare di un pattern
          // della settimana resta finché c'è altro da togliere (P-PATTERNS).
          final lastOfPattern =
              slot.exercise.isCompound &&
              !(minSets != null && sets > minSets) &&
              (compoundSlots[slot.slot.pattern] == 1 ||
                  // Con la forza anche i rematori: le spinte sono alzate
                  // principali e non escono mai, quindi toglierli
                  // sbilancerebbe la settimana (P-STRENGTH-BACKOFF).
                  (prescription.backOffSets?.extraPatterns.contains(
                        slot.slot.pattern,
                      ) ??
                      false));
          // E un muscolo grande resta allenato in due sedute finché c'è altro da
          // togliere (`P-FREQ-MIN-2`).
          final lastOfWeek =
              !(minSets != null && sets > minSets) &&
              sessionsOf[m] == 2 &&
              slotsFor(work[i], m) == 1;
          // Con la forza squat e cerniera restano in due sedute, nell'ordine di
          // `twicePatterns` (`P-STRENGTH-EXPOSURE`).
          // Con due sole sedute ognuna ha la sua alzata.
          final twice = work.length > 2
              ? prescription.backOffSets?.twicePatterns ?? const <String>[]
              : const <String>[];
          final at = twice.indexOf(slot.slot.pattern);
          final second =
              at >= 0 &&
                  slot.exercise.isCompound &&
                  !(minSets != null && sets > minSets) &&
                  compoundSlots[slot.slot.pattern] == 2
              ? twice.length - at
              : 0;
          final tier =
              (lastOfPattern ? 16 * (twice.length + 1) : 0) +
              16 * second +
              (lastOfWeek ? 8 : 0) +
              (protectedOk && supersetOk
                  ? 0
                  : supersetOk
                  ? 2
                  : protectedOk
                  ? 4
                  : 6) +
              (heavy ? 1 : 0);
          // A parità di volume prima una serie in meno, poi un esercizio in
          // meno.
          final reduce = minSets != null && sets > minSets ? 0 : 1;
          final better =
              tier < bestKey.tier ||
              (tier == bestKey.tier &&
                  (v > bestKey.volume ||
                      (v == bestKey.volume &&
                          (reduce < bestKey.reduce ||
                              (reduce == bestKey.reduce &&
                                  rank <= bestKey.rank)))));
          if (better) {
            bestKey = (tier: tier, volume: v, reduce: reduce, rank: rank);
            best = (s: i, b: b, j: j);
          }
        }
      }
    }
    final at = best;
    if (at == null) {
      // Nessuno slot da accorciare nelle sedute troppo lunghe: restano come
      // sono (la prescrizione rifiuterà il profilo).
      for (final i in overIdx) {
        stuck.add(i);
      }
      continue;
    }
    touched.add(at.s);
    final blocks = work[at.s].blocks;
    // Prima che esca un esercizio intero, un principale cede una serie fino a
    // `minSetsMain`: quattro serie di panca non valgono uno stacco rumeno in meno.
    if (bestKey.reduce == 1 && mainMin != null) {
      final main = _mainToShorten(blocks, mainMin, prescription);
      if (main != null) {
        final (b, j, sets) = main;
        blocks[b].slots[j] = blocks[b].slots[j].withSets(sets - 1);
        continue;
      }
    }
    final slot = blocks[at.b].slots[at.j];
    final sets = slot.sets ?? prescription.roles[slot.slot.role]!.sets;
    if (minSets != null && sets > minSets) {
      blocks[at.b].slots[at.j] = slot.withSets(sets - 1);
      continue;
    }
    blocks[at.b].slots.removeAt(at.j);
    if (blocks[at.b].slots.isEmpty) {
      blocks.removeAt(at.b);
    } else if (blocks[at.b].type == 'superset' &&
        blocks[at.b].slots.length == 1) {
      final only = blocks[at.b];
      blocks[at.b] = ChosenBlock('single', null, only.slots);
    }
  }
  return [
    for (var i = 0; i < work.length; i++)
      if (stuck.contains(i) || !touched.contains(i)) sessions[i] else work[i],
  ];
}

/// Il principale di [blocks] con più serie sopra [min]: blocco, posto e serie.
(int, int, int)? _mainToShorten(
  List<ChosenBlock> blocks,
  int min,
  KbPrescription prescription,
) {
  (int, int, int)? best;
  for (var b = 0; b < blocks.length; b++) {
    for (var j = 0; j < blocks[b].slots.length; j++) {
      final slot = blocks[b].slots[j];
      if (slot.slot.role != 'main') continue;
      final sets = slot.sets ?? prescription.roles['main']!.sets;
      if (sets > min && sets >= (best?.$3 ?? 0)) best = (b, j, sets);
    }
  }
  return best;
}
