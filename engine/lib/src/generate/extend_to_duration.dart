import 'dart:math' as math;

import '../contract/profile.dart';
import '../kb/knowledge_base.dart';
import '../kb/models.dart';
import 'choose_exercises.dart';
import 'balance_heavy_share.dart';
import 'balance_pulls.dart';
import 'session_time.dart';
import 'superset_fill.dart';
import 'fill_to_minimum.dart';
import 'weekly_volume.dart';

/// Passo 2c: usa il tempo che resta. Ogni estensione del template, in ordine di
/// priorità (`extensions`), aggiunge alla sua seduta un esercizio (un blocco
/// singolo): in coda se è di isolamento, prima degli isolamenti della seduta se
/// ha il ruolo di un multiarticolare (`compoundRoles`, `P-EXERCISE-ORDER`). Entra
/// se:
///
/// 1. la seduta, con le serie in più, resta entro `sessionDurationMin` secondo
///    [sessionMinutes] (il finisher facoltativo non conta,
///    `countsTowardDuration`, `P-CORE-FINISHER`);
/// 2. la seduta non ha già quel pattern, come pattern di uno slot o di un
///    esercizio scelto (dal template, dall'enfasi o da un'estensione
///    precedente), salvo le estensioni con `allowRepeatPattern`
///    (`P-EXTEND-REPEAT-PATTERN`), che portano un esercizio diverso;
/// 3. dopo l'aggiunta nessun muscolo dell'esercizio supera il tetto di volume
///    settimanale della KB per il livello di esperienza del profilo
///    (`parameters/belowBand`, `P-VOL-BAND-CAP`);
/// 4. esiste un candidato disponibile che la seduta non ha già;
/// 5. con una quota di serie pesanti nella prescrizione (`heavySetShare`, la
///    forza), un esercizio a ripetizioni moderate non porta la quota sotto il
///    minimo (`P-STRENGTH-REP-ZONE`).
///
/// Altrimenti l'estensione si salta in silenzio. Il candidato è scelto tra
/// quelli che la settimana non usa ancora, se ce n'è uno, con la stessa regola
/// deterministica degli altri slot. Un template senza estensioni, o una KB
/// senza tetto, restituisce [sessions] invariate (`P-TIME-EXTEND`).
List<ChosenSession> extendToDuration(
  List<ChosenSession> sessions,
  KbTemplate template,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb, {
  bool supersetFill = false,
  bool minorOnly = false,
  bool leftover = false,
}) {
  final cap = kb.weeklyVolumeCapFor(profile.experience, profile.goal);
  if (template.extensions.isEmpty || cap == null) return sessions;
  final indexById = <String, int>{
    for (var i = 0; i < sessions.length; i++) sessions[i].session.id: i,
  };
  // Sedute con un ruolo assente: la prescrizione rifiuterà il profilo.
  final skip = <int>{
    for (var i = 0; i < sessions.length; i++)
      if (sessions[i].blocks.any(
        (b) => b.slots.any((s) => prescription.roles[s.slot.role] == null),
      ))
        i,
  };
  // Le estensioni vengono prima dell'enfasi: il volume è quello del piano di
  // base (`P-TIME-EXTEND`).
  // Nel secondo passo contano anche le serie della rampa (la settimana più
  // carica).
  final volume = weeklyVolume(
    sessions,
    prescription,
    kb,
    includeRamp: supersetFill,
  );
  // Estensioni di isolamento (in coda) e multiarticolari (prima degli
  // isolamenti della seduta, `P-EXERCISE-ORDER`).
  final added = <int, List<ChosenBlock>>{};
  final addedCompound = <int, List<ChosenBlock>>{};
  // Blocchi della seduta [i] con le estensioni già accettate e, se c'è,
  // [block] (multiarticolare o di isolamento, secondo [compound]).
  // Blocchi delle sedute, cambiati solo quando un'estensione di un muscolo
  // grande prende serie a un muscolo piccolo (`P-TIME-TRIM`).
  final baseBlocks = [for (final s in sessions) s.blocks];
  final traded = <int>{};
  final protectedMuscles = kb.trimProtectedMuscles;
  final excluded = kb.volumeExcludedMuscles;
  final minSets = prescription.minSetsPerExercise;
  List<ChosenBlock> arranged(
    int i, {
    ChosenBlock? block,
    bool? compound,
    List<ChosenBlock>? base,
  }) => insertExtensions(
    base ?? baseBlocks[i],
    [...?addedCompound[i], if (block != null && compound!) block],
    [...?added[i], if (block != null && !compound!) block],
    prescription,
  );
  final usedInWeek = <String>{
    for (final s in sessions)
      for (final b in s.blocks)
        for (final slot in b.slots) slot.exercise.id,
  };
  final inSession = <int, Set<String>>{};
  final patternsInSession = <int, Set<String>>{};
  for (var i = 0; i < sessions.length; i++) {
    inSession[i] = {
      for (final b in sessions[i].blocks)
        for (final slot in b.slots) slot.exercise.id,
    };
    // Il pattern dello slot e quello dell'esercizio: uno slot knee_flexion
    // riempito con un hinge (lo stacco rumeno di riserva) copre già la
    // flessione del ginocchio, e un'estensione knee_flexion darebbe un
    // secondo esercizio quasi uguale.
    patternsInSession[i] = {
      for (final b in sessions[i].blocks)
        for (final slot in b.slots) ...{
          slot.slot.pattern,
          slot.exercise.pattern,
        },
    };
  }

  // Le estensioni non guardano l'enfasi del profilo: il piano di base è lo
  // stesso con e senza enfasi, e l'enfasi viene dopo (`applyEmphasis`).
  final left = [for (var n = 0; n < template.extensions.length; n++) n];
  while (left.isNotEmpty) {
    final n = _neediest(left, template, volume, profile, prescription, kb);
    left.remove(n);
    final extension = template.extensions[n];
    // Le estensioni garantite per la durata del profilo le decide
    // `fillToMinimum`, prima di questo passo.
    if (isGuaranteedFor(extension, profile)) continue;
    final i = indexById[extension.session];
    if (i == null || skip.contains(i)) continue;
    final role = prescription.roles[extension.slot.role];
    if (role == null) continue;
    // Una seduta con già molti esercizi non ne riceve altri: il tempo che
    // resta va in serie agli esercizi che ha (`P-SESSION-MAX-EXERCISES`).
    if (sessionIsFull(arranged(i), profile, prescription, kb, needed: true)) {
      continue;
    }
    // Il secondo passo non ripete un'estensione già entrata.
    if (supersetFill &&
        sessions[i].blocks.any(
          (b) => b.slots.any(
            (s) => s.fromExtension && identical(s.slot, extension.slot),
          ),
        )) {
      continue;
    }
    if (!extension.allowRepeatPattern &&
        patternsInSession[i]!.contains(extension.slot.pattern)) {
      continue;
    }
    // Un candidato che porterebbe un suo muscolo oltre il tetto settimanale
    // non entra nel gruppo: così l'estensione prende un esercizio
    // equivalente che ci sta invece di saltare (il controllo finale resta).
    // Lo stesso per il tetto per seduta (`P-VOL-SESSION-CAP`).
    final inThisSession = sessionVolume(
      arranged(i),
      prescription,
      kb,
      includeRamp: supersetFill,
    );
    bool overCap(KbExercise c, int n) {
      final next = Map<String, double>.of(volume);
      addSets(next, c, n, kb);
      return [
            c.primaryMuscle,
            ...c.secondaryMuscles,
          ].any((m) => (next[m] ?? 0) > cap) ||
          overSessionCap(inThisSession, c, n, profile.goal, kb) ||
          overAxialCap(arranged(i), c, n, prescription, kb);
    }

    // Le serie con cui il candidato sta sotto i tetti: quelle del ruolo o,
    // con un tetto del livello più basso di quello generale (chi ha meno di
    // sei mesi), meno, fino al minimo per esercizio, così un esercizio che con
    // una serie in meno ci sta non si salta; nulla se nemmeno così. Con il
    // tetto generale o più alto il margine sopra la fascia resta all'enfasi.
    final fewerSets = (kb.weeklyVolumeCap ?? cap) > cap;
    int? capSets(KbExercise c) {
      final floor = fewerSets ? (minSets ?? role.sets) : role.sets;
      for (var n = role.sets; n >= floor; n--) {
        if (!overCap(c, n)) return n;
      }
      return null;
    }

    // Gli esercizi fermi del ciclo scorso si evitano finché resta altro
    // (`previousCycle.avoid`).
    var pool = withoutAvoided([
      for (final c in extraCandidates(extension.slot, profile, kb))
        // Un esercizio quasi uguale a uno della seduta non entra: crescono
        // le serie di quello che c'è (`P-VARIANT-FAMILY`).
        if (!inSession[i]!.any((id) => kb.sameFamily(id, c.id)) &&
            // Per chi comincia un esercizio impegnativo non vale il tempo che
            // resta (`P-BEGINNER-SIMPLER`).
            !(profile.experience == experienceBeginner &&
                c.technicalDemandHigh) &&
            // Né una variante poco comune per un muscolo fuori dalla fascia,
            // come il curl dei polsi (`P-BEGINNER-FAMILIAR`).
            !(profile.experience == experienceBeginner &&
                kb.uncommonExercises.contains(c.id) &&
                kb.cedeFirstMuscles.contains(c.primaryMuscle)) &&
            capSets(c) != null)
          c,
    ], profile);
    if (pool.isEmpty) continue;
    // Si sceglie tra gli equivalenti del template: in coda al gruppo stanno le
    // riserve (per esempio il calf seduto, `P-MUSCLE-LENGTH`), che non devono
    // entrare solo perché gli altri sono già nella seduta o nella settimana.
    {
      final all = extraCandidates(extension.slot, profile, kb);
      final equivalentIds = {
        for (final c in all.take(
          equivalentWidth(extension.slot, profile, all.length),
        ))
          c.id,
      };
      final equivalents = [
        for (final c in pool)
          if (equivalentIds.contains(c.id)) c,
      ];
      if (equivalents.isEmpty && supersetFill) continue;
      if (equivalents.isNotEmpty) {
        pool = equivalents;
      }
    }
    final fresh = [
      for (final c in pool)
        if (!usedInWeek.contains(c.id)) c,
    ];
    // Prima crescono le serie dell'isolamento che la seduta ha già per lo
    // stesso movimento, poi ne entra un altro (`P-VARIANT-FAMILY`).
    final enough = kb.secondExerciseFromSets;
    if (enough != null &&
        arranged(i).any(
          (b) => b.slots.any(
            (s) =>
                s.exercise.isIsolation &&
                s.exercise.pattern == pool.first.pattern &&
                s.exercise.primaryMuscle == pool.first.primaryMuscle &&
                (s.sets ?? prescription.roles[s.slot.role]?.sets ?? enough) <
                    enough,
          ),
        )) {
      continue;
    }
    // Un secondo isolamento per lo stesso muscolo nella seduta entra solo se è
    // nuovo per la settimana: altrimenti crescono le serie di quelli che ci
    // sono (`P-VARIANT-FAMILY`).
    if (fresh.isEmpty &&
        arranged(i).any(
          (b) => b.slots.any(
            (s) =>
                s.exercise.isIsolation &&
                s.exercise.primaryMuscle == pool.first.primaryMuscle,
          ),
        )) {
      continue;
    }
    final unused = preferBothSides(
      fresh.isNotEmpty ? fresh : pool,
      profile,
      kb,
    );
    final width = equivalentWidth(extension.slot, profile, unused.length);
    // Chi comincia ripete l'esercizio che la settimana ha già
    // (`P-BEGINNER-REPEAT`).
    var exercise =
        repeatedExercise(
          pool,
          usedInWeek,
          inSession[i]!,
          profile,
          kb,
          suits: (e) => capSets(e) != null,
        ) ??
        pickFromPool(
          unused,
          width,
          // Senza la durata: con più tempo lo stesso profilo riceve le stesse
          // scelte e in più le estensioni che prima non entravano.
          '${variantKey(profile, withDuration: false)}|ext|'
          '${sessions[i].session.id}|$n',
        );
    final allowed = capSets(exercise)!;
    // Un muscolo piccolo già nella fascia non supera i muscoli grandi solo
    // perché c'è tempo (`P-TIME-TRIM`).
    final own = exercise.primaryMuscle;
    if (sessionIsFull(arranged(i), profile, prescription, kb) &&
        (volume[own] ?? 0) + 1e-9 >=
            kb.weeklyTargetFor(own, profile.goal, profile.experience)) {
      continue;
    }
    // Trapezi, avambracci, adduttori e abduzioni solo quando gli altri sono nella
    // fascia (`P-FILL-LAST`).
    if (kb.fillerMustWait(exercise, volume, profile.goal, profile.experience)) {
      continue;
    }
    // I muscoli fuori dalla fascia aspettano: prima il tempo va alle serie dei
    // muscoli della fascia ancora sotto il minimo (`P-VOL-RAISE`).
    // Entrano nel passo a parte ([minorOnly]) o in superset.
    final minor = kb.cedeFirstMuscles.contains(own);
    if (!supersetFill && minor != minorOnly) continue;
    // Con un muscolo grande sotto il minimo aspettano la fine ([leftover]).
    if (minor &&
        !leftover &&
        prescription.heavySetShare == null &&
        protectedMuscles.any(
          (m) =>
              (volume[m] ?? 0) + 1e-9 <
              (kb.weeklyVolumeMinFor(m, profile.goal, profile.experience) ?? 0),
        )) {
      continue;
    }
    final ownFloor = kb.weeklyVolumeMinFor(
      own,
      profile.goal,
      profile.experience,
    );
    if (!protectedMuscles.contains(own) &&
        !excluded.contains(own) &&
        ownFloor != null &&
        (volume[own] ?? 0) >= ownFloor) {
      final large = [for (final m in protectedMuscles) ?volume[m]];
      if (large.isNotEmpty &&
          (volume[own] ?? 0) + allowed > large.reduce(math.min) + 1e-9) {
        continue;
      }
    }
    final block = ChosenBlock('single', null, [
      ChosenSlot(
        extension.slot,
        exercise,
        fromExtension: true,
        sets: allowed < role.sets ? allowed : null,
      ),
    ]);
    // Un multiarticolare entra prima degli isolamenti anche se lo slot ha il
    // ruolo di un accessorio (P-EXERCISE-ORDER).
    final compound =
        compoundRoles.contains(extension.slot.role) || exercise.isCompound;
    bool fits(List<ChosenBlock> base) =>
        sessionMinutes(
          sessions[i].session.focus,
          arranged(i, block: block, compound: compound, base: base),
          profile,
          prescription,
          kb,
        ) <=
        profile.sessionDurationMin;
    var base = baseBlocks[i];
    final vol = Map<String, double>.of(volume);
    // Dopo l'enfasi (secondo passo) un isolamento che da solo non ci sta
    // entra in superset con un esercizio della seduta, per muscoli diversi e
    // con attrezzi vicini (`P-SUPERSET-FILL`): costa solo le sue esecuzioni
    // e poco recupero. Il secondo passo aggiunge solo così.
    var paired = false;
    var sets = allowed;
    if (supersetFill) {
      if (compound || fits(base)) continue;
      final pairedBase = pairIntoSuperset(
        base,
        block.slots.single,
        allowed,
        minSets,
        profile,
        prescription,
        kb,
        (b) =>
            sessionMinutes(
              sessions[i].session.focus,
              arranged(i, base: b),
              profile,
              prescription,
              kb,
            ) <=
            profile.sessionDurationMin,
        others: [
          for (final e in pool)
            if (e.pattern == exercise.pattern &&
                e.primaryMuscle == exercise.primaryMuscle &&
                (capSets(e) ?? 0) >= allowed)
              e,
        ],
      );
      if (pairedBase == null) continue;
      base = pairedBase.blocks;
      exercise = pairedBase.exercise;
      sets = pairedBase.sets;
      paired = true;
    }
    if (!paired && !fits(base)) {
      // Un muscolo grande sotto i muscoli piccoli prende serie da loro
      // (`P-TIME-TRIM`); altrimenti l'estensione si salta.
      // Multiarticolari per pattern nella settimana (come le sedute sono
      // ora): l'ultimo di un pattern non esce (`P-PATTERNS`).
      final compoundSlots = <String, int>{};
      for (var k = 0; k < sessions.length; k++) {
        for (final b in k == i ? base : baseBlocks[k]) {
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
      final traded0 = _tradeForExtension(
        base,
        exercise,
        allowed,
        vol,
        prescription,
        kb,
        protectedMuscles,
        excluded,
        minSets,
        fits,
        compoundSlots,
      );
      if (traded0 == null) continue;
      base = traded0;
    }
    List<ChosenSession> withExtension() => [
      for (var k = 0; k < sessions.length; k++)
        ChosenSession(
          sessions[k].session,
          k == i
              ? (paired
                    ? arranged(k, base: base)
                    : arranged(k, block: block, compound: compound, base: base))
              : arranged(k),
        ),
    ];
    // Una spinta in più non entra se le tirate restano indietro
    // (`P-PUSH-PULL`).
    final pushPull = kb.pushPull;
    if (pushPull != null &&
        pushPull.push.contains(exercise.pattern) &&
        pushesLead(withExtension(), pushPull, prescription, kb)) {
      continue;
    }
    // Con una quota di serie pesanti (la forza, P-STRENGTH-REP-ZONE) un
    // esercizio a ripetizioni moderate entra solo se la quota resta.
    final share = prescription.heavySetShare;
    if (share != null &&
        !isHeavySlot(block.slots.single, role, share.repsMax)) {
      final counts = heavySets(withExtension(), prescription, share.repsMax);
      if (counts.heavy < share.minShare * counts.total) continue;
    }
    final next = Map<String, double>.of(vol);
    addSets(next, exercise, sets, kb);
    final muscles = [exercise.primaryMuscle, ...exercise.secondaryMuscles];
    if (muscles.any((m) => (next[m] ?? 0) > cap)) continue;

    volume
      ..clear()
      ..addAll(next);
    if (!identical(base, baseBlocks[i])) {
      baseBlocks[i] = base;
      traded.add(i);
    }
    inSession[i]!.add(exercise.id);
    patternsInSession[i]!
      ..add(extension.slot.pattern)
      ..add(exercise.pattern);
    usedInWeek.add(exercise.id);
    if (!paired) {
      (compound ? addedCompound : added)
          .putIfAbsent(i, () => <ChosenBlock>[])
          .add(block);
    }
  }
  if (added.isEmpty && addedCompound.isEmpty && traded.isEmpty) {
    return sessions;
  }
  return [
    for (var i = 0; i < sessions.length; i++)
      added[i] == null && addedCompound[i] == null && !traded.contains(i)
          ? sessions[i]
          : ChosenSession(sessions[i].session, arranged(i)),
  ];
}

/// La prossima estensione tra quelle rimaste [left]: quella che avvicina di più
/// i muscoli della fascia al loro minimo per ogni secondo di seduta
/// (`P-TIME-EXTEND`). Il vuoto di un muscolo è la quota del minimo che gli manca,
/// al quadrato: conta di più chi è più lontano, e un multiarticolare vale per
/// tutti i muscoli che allena. Se nessuna aiuta un muscolo sotto il minimo, la
/// prima del template.
int _neediest(
  List<int> left,
  KbTemplate template,
  Map<String, double> volume,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb,
) {
  final excluded = kb.volumeExcludedMuscles;
  final model = prescription.perExercise;
  double need(String m, double sets) {
    if (excluded.contains(m)) return 0;
    final floor = kb.weeklyVolumeMinFor(m, profile.goal, profile.experience);
    if (floor == null || sets >= floor) return 0;
    final gap = (floor - sets) / floor;
    return gap * gap;
  }

  var best = left.first;
  var bestScore = 0.0;
  for (final n in left) {
    final slot = template.extensions[n].slot;
    final role = prescription.roles[slot.role];
    final candidates = extraCandidates(slot, profile, kb);
    if (candidates.isEmpty || role == null) continue;
    final x = candidates.first;
    var gain = 0.0;
    void count(String m, double weight) {
      final now = volume[m] ?? 0;
      gain += need(m, now) - need(m, now + role.sets * weight);
    }

    count(x.primaryMuscle, kb.primaryWeight);
    for (final m in x.secondaryMuscles) {
      count(m, kb.secondaryWeight);
    }
    final seconds = model == null
        ? role.sets
        : role.sets *
                  (model.executionSeconds(
                        role.repsMin,
                        role.repsMax,
                        perSide: x.perSide,
                      ) +
                      role.restUpper) +
              model.changeoverSeconds +
              (x.isCompound ? model.warmupSeconds : 0);
    final score = gain / seconds;
    if (score > bestScore + 1e-12) {
      bestScore = score;
      best = n;
    }
  }
  return best;
}

/// Per un'estensione di un muscolo grande (`trimProtectedMuscles`) che è sotto
/// il muscolo piccolo con più serie: toglie serie, una alla volta, a esercizi
/// non principali della seduta il cui muscolo primario non è protetto (prima
/// quello con più serie; un muscolo fuori dalla fascia per primo), finché
/// [fits] dice che l'estensione ci sta. Un esercizio scende fino a
/// [minSets] serie e poi esce (mai da un superset, mai se è l'ultimo
/// multiarticolare del suo pattern nella settimana secondo [compoundSlots],
/// `P-PATTERNS`); chi cede resta almeno al
/// volume che il muscolo dell'estensione avrà dopo. Aggiorna [volume] e
/// restituisce i blocchi nuovi, o null (e [volume] invariato) se non basta.
List<ChosenBlock>? _tradeForExtension(
  List<ChosenBlock> blocks,
  KbExercise exercise,
  int sets,
  Map<String, double> volume,
  KbPrescription prescription,
  KnowledgeBase kb,
  Set<String> protectedMuscles,
  Set<String> excluded,
  int? minSets,
  bool Function(List<ChosenBlock>) fits,
  Map<String, int> compoundSlots,
) {
  final target = exercise.primaryMuscle;
  final compounds = Map<String, int>.of(compoundSlots);
  if (minSets == null || !protectedMuscles.contains(target)) return null;
  var largestSmall = 0.0;
  for (final e in volume.entries) {
    if (protectedMuscles.contains(e.key) || excluded.contains(e.key)) continue;
    if (e.value > largestSmall) largestSmall = e.value;
  }
  if ((volume[target] ?? 0) >= largestSmall) return null;
  final targetAfter = (volume[target] ?? 0) + sets * kb.primaryWeight;
  final vol = Map<String, double>.of(volume);
  var work = [...blocks];
  while (true) {
    ({int b, int j})? best;
    var bestVolume = double.negativeInfinity;
    for (var b = 0; b < work.length; b++) {
      for (var j = 0; j < work[b].slots.length; j++) {
        final slot = work[b].slots[j];
        final role = prescription.roles[slot.slot.role];
        final m = slot.exercise.primaryMuscle;
        if (role == null ||
            slot.slot.role == 'main' ||
            role.optional ||
            !role.countsTowardDuration ||
            protectedMuscles.contains(m)) {
          continue;
        }
        final current = slot.sets ?? role.sets;
        final give = current > minSets ? 1 : current;
        if (give == current && work[b].type == 'superset') continue;
        if (give == current &&
            slot.exercise.isCompound &&
            (compounds[slot.slot.pattern] ?? 0) <= 1) {
          continue;
        }
        final cedesFirst = kb.cedeFirstMuscles.contains(m);
        final v = cedesFirst ? double.infinity : (vol[m] ?? 0);
        if (!cedesFirst && v - give * kb.primaryWeight < targetAfter) {
          continue;
        }
        if (v >= bestVolume) {
          bestVolume = v;
          best = (b: b, j: j);
        }
      }
    }
    final at = best;
    if (at == null) return null;
    final block = work[at.b];
    final slots = [...block.slots];
    final slot = slots[at.j];
    final current = slot.sets ?? prescription.roles[slot.slot.role]!.sets;
    if (current > minSets) {
      slots[at.j] = slot.withSets(current - 1);
      addSets(vol, slot.exercise, -1, kb);
    } else {
      slots.removeAt(at.j);
      addSets(vol, slot.exercise, -current, kb);
      if (slot.exercise.isCompound) {
        compounds.update(slot.slot.pattern, (n) => n - 1);
      }
    }
    work = [...work];
    if (slots.isEmpty) {
      work.removeAt(at.b);
    } else {
      work[at.b] = ChosenBlock(block.type, block.label, slots);
    }
    if (fits(work)) {
      volume
        ..clear()
        ..addAll(vol);
      return work;
    }
  }
}
