import '../contract/profile.dart';
import '../kb/knowledge_base.dart';
import '../kb/models.dart';
import 'add_volume_ramp.dart';
import 'choose_exercises.dart';
import 'raise_to_band.dart';
import 'session_time.dart';
import 'trim_to_cap.dart';
import 'weekly_volume.dart';

/// Ruoli che non cedono mai serie all'enfasi: gli esercizi principali.
/// Nome di ruolo del formato del template, non un numero di dominio.
const String _roleMain = 'main';

/// Passo 2d: aggiunge alle sedute, prima del finisher facoltativo, gli slot
/// delle enfasi del profilo (`kb/emphasis/`), ciascuno in un blocco singolo.
/// Viene dopo le estensioni, così il piano di base (taglio per la durata ed
/// estensioni) è lo stesso con e senza enfasi e l'enfasi aggiunge lavoro solo
/// al distretto scelto.
///
/// Gli slot si valutano nell'ordine di `emphasis` del profilo e poi in quello
/// dei posti del template; uno slot senza candidati disponibili che la seduta
/// non abbia già si salta. Uno slot entra se la seduta resta entro
/// `sessionDurationMin` secondo [sessionMinutes]. Altrimenti, nell'ordine:
///
/// 1. salta il finisher facoltativo, se senza ci sta (`P-CORE-FINISHER`);
/// 2. fa spazio togliendo serie, una alla volta, ad altri esercizi della
///    seduta (`P-EMPHASIS-TRADE`): mai a un principale, a un esercizio
///    dell'enfasi o a un esercizio che allena un distretto scelto; il
///    muscolo primario che cede resta almeno al centro della fascia
///    (`donorFloorShare` tra `bandMin` e il tetto del livello) e nessun suo
///    muscolo scende sotto `bandMin`; un esercizio scende fino a
///    `timeBudget.minSetsPerExercise` serie, poi esce. Cede per primo il muscolo con più
///    margine. Se anche così la seduta non ci sta, lo slot si salta e le
///    serie tolte tornano.
///
/// Gli esercizi che hanno ceduto serie citano `EMPHASIS-TRADE`; un'enfasi che
/// non trova posto in nessuna seduta cita `EMPHASIS-NO-ROOM` nel primo
/// esercizio del piano che allena il distretto (o, se non ce n'è, nel primo
/// esercizio della seduta del suo primo posto). Le citazioni ci sono solo se
/// la KB ha le motivazioni. Un posto `onlyBelowCap` entra solo se il muscolo
/// dell'esercizio resta entro il tetto della fascia (`P-VOL-BAND-CAP`): se
/// l'enfasi non entra solo per questo, il piano cita `EMPHASIS-AT-CAP` al posto
/// di `EMPHASIS-NO-ROOM`. Con [place] falso non aggiunge nulla e dice soltanto
/// che posto non ce n'è (`emphasiseWithoutLoss`). Senza enfasi restituisce
/// [sessions].
List<ChosenSession> applyEmphasis(
  List<ChosenSession> sessions,
  KbTemplate template,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb, {
  bool place = true,
  List<ChosenSession>? finished,
}) {
  if (profile.emphasis.isEmpty) return sessions;
  // I blocchi non si cambiano mai sul posto: chi cambia un blocco lo
  // sostituisce, così le sedute e i blocchi non toccati restano gli stessi.
  final work = [
    for (final s in sessions) ChosenSession(s.session, [...s.blocks]),
  ];
  final touched = <int>{};
  final indexById = <String, int>{
    for (var i = 0; i < work.length; i++) work[i].session.id: i,
  };
  final emphasised = <String>{
    for (final id in profile.emphasis) ...?kb.emphases[id]?.muscles,
  };
  final floorShare = kb.emphasisDonorFloorShare;
  final minSets = prescription.minSetsPerExercise;
  final bandMin = kb.weeklyVolumeMinOf(profile.goal);
  final cap = kb.weeklyVolumeCapFor(profile.experience, profile.goal);
  final excluded = kb.volumeExcludedMuscles;
  final cedeFirst = kb.cedeFirstMuscles;
  final protectedMuscles = kb.trimProtectedMuscles;
  // Volume del piano senza enfasi: un muscolo di un distretto scelto non
  // scende mai sotto questo valore.
  final base = weeklyVolume(work, prescription, kb);
  // I muscoli piccoli si misurano sul piano senza enfasi completo ([finished]),
  // se c'è: gli ultimi riempimenti li fanno crescere ancora.
  final small = finished == null
      ? base
      : weeklyVolume(finished, prescription, kb);
  final traded = <String>{}; // «seduta|esercizio» che hanno ceduto serie
  final applied = <String>{}; // enfasi con almeno un posto applicato
  final atCap = <String>{}; // enfasi con almeno un posto fermo al tetto
  final tried = <String>{}; // enfasi con almeno un posto provato
  // Posti saltati perché la seduta ha già un esercizio quasi uguale
  // (`P-VARIANT-FAMILY`): il lavoro diventa serie in più.
  final alike = <String, int>{};
  // Di questi, quelli che entrano comunque con il minimo di serie anche se il
  // muscolo è al tetto (non `onlyBelowCap`): lo stesso numero di serie vale per
  // le serie in più.
  final beyondCap = <String, int>{};

  bool fits(int i, List<ChosenBlock> blocks) =>
      sessionMinutes(
        work[i].session.focus,
        blocks,
        profile,
        prescription,
        kb,
      ) <=
      profile.sessionDurationMin;

  bool hasMissingRole(int i) => work[i].blocks.any(
    (b) => b.slots.any((s) => prescription.roles[s.slot.role] == null),
  );

  // Toglie una serie (o lo slot, sotto il minimo) all'esercizio con più
  // margine della seduta [i], per far posto a [pending]; falso se nessuno può
  // cedere.
  bool giveOneSet(int i, KbExercise pending, int pendingSets) {
    if (floorShare == null || minSets == null) return false;
    if (bandMin == null || cap == null) return false;
    // Soglia di chi cede: il minimo della fascia del muscolo
    // (`bandMinByMuscle`) più la quota fino al tetto.
    double floorOf(String m) {
      final min = kb.weeklyVolumeMinFor(m, profile.goal) ?? bandMin;
      return min + floorShare * (cap - min);
    }

    final volume = weeklyVolume(work, prescription, kb);
    final blocks = work[i].blocks;
    int? bestBlock;
    int? bestSlot;
    var bestMargin = double.negativeInfinity;
    for (var b = 0; b < blocks.length; b++) {
      for (var j = 0; j < blocks[b].slots.length; j++) {
        final slot = blocks[b].slots[j];
        final role = prescription.roles[slot.slot.role];
        if (role == null ||
            slot.slot.role == _roleMain ||
            slot.fromEmphasis ||
            slot.guaranteed ||
            role.optional ||
            !role.countsTowardDuration) {
          continue;
        }
        final exercise = slot.exercise;
        final muscles = [exercise.primaryMuscle, ...exercise.secondaryMuscles];
        // Un esercizio del distretto scelto non cede; uno che lo allena solo
        // come secondario sì, se con l'esercizio dell'enfasi quel muscolo
        // resta almeno al piano senza enfasi.
        if (emphasised.contains(exercise.primaryMuscle)) continue;
        final sets = slot.sets ?? role.sets;
        final give = sets - 1 < minSets ? sets : 1;
        // Un superset perde serie ma non esercizi: resta un superset.
        if (give == sets && blocks[b].type == 'superset') continue;
        final after = Map<String, double>.of(volume);
        addSets(after, exercise, -give, kb);
        addSets(after, pending, pendingSets, kb);
        var ok = true;
        for (final m in muscles) {
          // Un muscolo di un distretto scelto non scende sotto il piano senza
          // enfasi, anche se è fuori dalla fascia (il capo anteriore e il
          // posteriore del deltoide con l'enfasi delle spalle).
          if (excluded.contains(m) && !emphasised.contains(m)) continue;
          final limit = emphasised.contains(m)
              ? (base[m] ?? 0)
              : m == exercise.primaryMuscle
              ? floorOf(m)
              : (kb.weeklyVolumeMinFor(m, profile.goal) ?? bandMin);
          if ((after[m] ?? 0) + 1e-9 < limit) ok = false;
        }
        // Un muscolo grande (`trimProtectedMuscles`) non cede se scenderebbe
        // sotto il muscolo piccolo che ne ha di più, come nel taglio per la
        // durata (`P-EMPHASIS-TRADE`, `P-TIME-TRIM`). I muscoli piccoli si
        // misurano sul piano senza enfasi: l'enfasi li fa crescere apposta,
        // anche come secondari.
        final primary = exercise.primaryMuscle;
        if (ok && protectedMuscles.contains(primary)) {
          var largestSmall = 0.0;
          for (final e in small.entries) {
            if (protectedMuscles.contains(e.key) ||
                excluded.contains(e.key) ||
                emphasised.contains(e.key)) {
              continue;
            }
            if (e.value > largestSmall) largestSmall = e.value;
          }
          if ((after[primary] ?? 0) + 1e-9 < largestSmall) ok = false;
        }
        if (!ok) continue;
        // Un muscolo fuori dalla fascia cede per primo: non ha una soglia
        // (salvo quelli che contano con il volume vero, `capOnlyMuscles`).
        final margin = cedeFirst.contains(exercise.primaryMuscle)
            ? double.infinity
            : (after[exercise.primaryMuscle] ?? 0) -
                  floorOf(exercise.primaryMuscle);
        // A parità di margine, l'ultimo esercizio della seduta.
        if (margin >= bestMargin) {
          bestMargin = margin;
          bestBlock = b;
          bestSlot = j;
        }
      }
    }
    if (bestBlock == null || bestSlot == null) return false;
    final block = blocks[bestBlock];
    final slots = [...block.slots];
    final slot = slots[bestSlot];
    final sets = slot.sets ?? prescription.roles[slot.slot.role]!.sets;
    traded.add('${work[i].session.id}|${slot.exercise.id}');
    if (sets - 1 < minSets) {
      slots.removeAt(bestSlot);
    } else {
      slots[bestSlot] = slot.withSets(sets - 1);
    }
    final next = [...blocks];
    if (slots.isEmpty) {
      next.removeAt(bestBlock);
    } else {
      next[bestBlock] = ChosenBlock(block.type, block.label, slots);
    }
    work[i] = ChosenSession(work[i].session, next);
    return true;
  }

  for (final id in profile.emphasis) {
    final placements = kb.emphases[id]?.placements[template.id];
    if (placements == null) continue;
    for (final placement in placements) {
      final i = indexById[placement.session];
      if (i == null || hasMissingRole(i)) continue;
      if (prescription.roles[placement.slot.role] == null) continue;
      // Il primo candidato disponibile che la seduta non ha già (anche da
      // un'enfasi precedente): l'enfasi non ripete un esercizio.
      final used = <String>{
        for (final block in work[i].blocks)
          for (final slot in block.slots) slot.exercise.id,
      };
      // Tra questi, un esercizio fermo del ciclo scorso solo se non c'è
      // altro (`previousCycle.avoid`).
      final fresh = withoutAvoided([
        for (final candidate in extraCandidates(placement.slot, profile, kb))
          if (!used.any((id) => kb.sameFamily(id, candidate.id))) candidate,
      ], profile);
      // L'esercizio caricato che l'enfasi ha già messo in un'altra seduta (l'hip
      // thrust, con riscaldamento e recupero lungo) lascia il posto a uno che
      // costa meno tempo (`P-HIP-THRUST-COMPOUND`).
      final loaded = work.any(
        (s) => s.blocks.any(
          (b) => b.slots.any(
            (slot) =>
                slot.fromEmphasis && slot.exercise.loadedIsolation != null,
          ),
        ),
      );
      final lighter = [
        for (final e in fresh)
          if (loaded && e.loadedIsolation == null) e,
      ];
      final exercise =
          lighter.firstOrNull ?? (fresh.isEmpty ? null : fresh.first);
      if (exercise == null) {
        if (place && used.isNotEmpty) {
          alike.update(id, (n) => n + 1, ifAbsent: () => 1);
          if (!placement.onlyBelowCap) {
            beyondCap.update(
              id,
              (n) => n + (minSets ?? 0),
              ifAbsent: () => minSets ?? 0,
            );
          }
        }
        continue;
      }
      final fullSets = prescription.roles[placement.slot.role]!.sets;
      var roleSets = fullSets;
      if (placement.onlyBelowCap && cap != null) {
        // Le serie che entrano sotto il tetto, mai meno del minimo per
        // esercizio.
        final volume = weeklyVolume(work, prescription, kb, includeRamp: true);
        final least = minSets ?? fullSets;
        while (roleSets >= least &&
            _overCap(volume, exercise, roleSets, cap, kb)) {
          roleSets--;
        }
        if (roleSets < least) {
          atCap.add(id);
          continue;
        }
      } else if (cap != null && minSets != null) {
        // Anche altrove le serie in più si fermano al tetto della fascia, ma
        // l'esercizio scelto entra almeno con il minimo di serie.
        final volume = weeklyVolume(work, prescription, kb, includeRamp: true);
        while (roleSets > minSets &&
            _overCap(volume, exercise, roleSets, cap, kb)) {
          roleSets--;
        }
      }
      if (!place &&
          cap != null &&
          _overCap(
            weeklyVolume(work, prescription, kb, includeRamp: true),
            exercise,
            minSets ?? fullSets,
            cap,
            kb,
          )) {
        // Il posto non c'è perché il muscolo è già al tetto, non per il tempo.
        atCap.add(id);
        continue;
      }
      tried.add(id);
      if (!place) continue;
      final added = ChosenSlot(placement.slot, exercise, fromEmphasis: true);
      final block = ChosenBlock('single', null, [
        roleSets == fullSets ? added : added.withSets(roleSets),
      ]);
      final withBlock = insertBeforeOptionalTail(work[i].blocks, [
        block,
      ], prescription);
      if (fits(i, withBlock)) {
        work[i] = ChosenSession(work[i].session, withBlock);
        applied.add(id);
        touched.add(i);
        continue;
      }
      // L'enfasi scelta dalla persona vince sul finisher facoltativo: se
      // senza il finisher ci sta, il finisher salta (`P-CORE-FINISHER`).
      if (optionalTailSets(work[i].blocks, prescription) > 0) {
        final noTail = insertBeforeOptionalTail(
          work[i].blocks,
          [block],
          prescription,
          dropTail: true,
        );
        if (fits(i, noTail)) {
          work[i] = ChosenSession(work[i].session, noTail);
          applied.add(id);
          touched.add(i);
          continue;
        }
      }
      // Fa spazio togliendo serie a chi ha margine (`P-EMPHASIS-TRADE`).
      final before = work[i];
      final tradedBefore = {...traded};
      var placed = false;
      while (giveOneSet(i, exercise, fullSets)) {
        final candidate = insertBeforeOptionalTail(work[i].blocks, [
          block,
        ], prescription);
        if (fits(i, candidate)) {
          work[i] = ChosenSession(work[i].session, candidate);
          placed = true;
          break;
        }
      }
      // Senza altre serie da prendere, l'esercizio dell'enfasi entra con il
      // minimo di serie per esercizio, se così ci sta.
      if (!placed && minSets != null && minSets < roleSets) {
        final reduced = ChosenBlock('single', null, [
          block.slots.single.withSets(minSets),
        ]);
        final candidate = insertBeforeOptionalTail(work[i].blocks, [
          reduced,
        ], prescription);
        if (fits(i, candidate)) {
          work[i] = ChosenSession(work[i].session, candidate);
          placed = true;
        }
      }
      if (placed) {
        applied.add(id);
        touched.add(i);
      } else {
        work[i] = before;
        traded
          ..clear()
          ..addAll(tradedBefore);
      }
    }
  }

  // Un'enfasi senza posto per un esercizio in più dà serie agli esercizi che il
  // piano ha già per quel distretto, una alla volta, da quello che ne ha meno e
  // al più quante ne avrebbe l'esercizio nuovo (`P-EMPHASIS-SETS`). Lo stesso
  // per i posti con solo esercizi quasi uguali a quelli della seduta.
  final raised = <String>{}; // «seduta|esercizio» con serie dell'enfasi
  final maxSets = kb.raiseMaxSets;
  if (place && maxSets != null && cap != null) {
    for (final id in profile.emphasis) {
      final noRoomYet = tried.contains(id) && !applied.contains(id);
      final skipped = alike[id] ?? 0;
      if (!noRoomYet && skipped == 0) continue;
      final emphasis = kb.emphases[id]!;
      final perPlace = prescription
          .roles[emphasis.placements[template.id]!.first.slot.role]!
          .sets;
      final extra = perPlace * (skipped + (noRoomYet ? 1 : 0));
      var beyond = beyondCap[id] ?? 0;
      var onlyCap = true;
      bool raiseOne() {
        final volume = weeklyVolume(work, prescription, kb, includeRamp: true);
        final options =
            <(int, int, int, int)>[
              for (var i = 0; i < work.length; i++)
                if (!hasMissingRole(i))
                  for (var b = 0; b < work[i].blocks.length; b++)
                    for (var j = 0; j < work[i].blocks[b].slots.length; j++)
                      if (work[i].blocks[b].slots[j] case final slot
                          when emphasis.muscles.contains(
                                slot.exercise.primaryMuscle,
                              ) &&
                              slot.slot.role != _roleMain &&
                              !prescription.roles[slot.slot.role]!.optional &&
                              (slot.sets ??
                                      prescription
                                          .roles[slot.slot.role]!
                                          .sets) <
                                  maxSets)
                        (
                          slot.sets ?? prescription.roles[slot.slot.role]!.sets,
                          i,
                          b,
                          j,
                        ),
            ]..sort((a, b) {
              if (a.$1 != b.$1) return a.$1 - b.$1;
              if (a.$2 != b.$2) return a.$2 - b.$2;
              return a.$3 != b.$3 ? a.$3 - b.$3 : a.$4 - b.$4;
            });
        for (final (sets, i, b, j) in options) {
          final slot = work[i].blocks[b].slots[j];
          final over = _overCap(volume, slot.exercise, 1, cap, kb);
          if ((over && beyond <= 0) ||
              overSessionCap(
                sessionVolume(
                  work[i].blocks,
                  prescription,
                  kb,
                  includeRamp: true,
                ),
                slot.exercise,
                1,
                profile.goal,
                kb,
              ) ||
              overAxialCap(
                work[i].blocks,
                slot.exercise,
                1,
                prescription,
                kb,
              )) {
            continue;
          }
          final key = '${work[i].session.id}|${slot.exercise.id}';
          ChosenSession withOneMore() => ChosenSession(work[i].session, [
            for (final block in work[i].blocks)
              ChosenBlock(block.type, block.label, [
                for (final s in block.slots)
                  s.exercise.id == slot.exercise.id ? s.withSets(sets + 1) : s,
              ]),
          ]);
          final before = work[i];
          final tradedBefore = {...traded};
          var next = withOneMore();
          var ok = fits(i, next.blocks);
          if (!ok) {
            final paired = pairedToFit(next, profile, prescription, kb);
            if (paired != null) {
              next = paired;
              ok = true;
            }
          }
          while (!ok && giveOneSet(i, slot.exercise, 1)) {
            next = withOneMore();
            ok = fits(i, next.blocks);
          }
          if (ok) {
            work[i] = next;
            touched.add(i);
            raised.add(key);
            if (over) beyond--;
            return true;
          }
          onlyCap = false;
          work[i] = before;
          traded
            ..clear()
            ..addAll(tradedBefore);
        }
        return false;
      }

      var given = 0;
      while (given < extra && raiseOne()) {
        given++;
      }
      if (given > 0) {
        applied.add(id);
      } else if (onlyCap && !noRoomYet) {
        atCap.add(id);
      }
    }
  }

  if (applied.isEmpty &&
      !_inPlan(kb, emphasisNoRoomRuleId) &&
      !_inPlan(kb, emphasisAtCapRuleId)) {
    return sessions;
  }
  final setsRule = _inPlan(kb, emphasisSetsRuleId);
  final tradeRule = _inPlan(kb, emphasisTradeRuleId);
  final noRoomRule = _inPlan(kb, emphasisNoRoomRuleId);
  final atCapRule = _inPlan(kb, emphasisAtCapRuleId);
  // Dove citare EMPHASIS-NO-ROOM ed EMPHASIS-AT-CAP: «seduta|esercizio» per
  // enfasi.
  final noRoom = <String>{};
  final full = <String>{};
  if (noRoomRule || atCapRule) {
    for (final id in profile.emphasis) {
      if (applied.contains(id)) continue;
      final onlyCap = atCap.contains(id) && !tried.contains(id);
      if (onlyCap ? !atCapRule : !noRoomRule) continue;
      final emphasis = kb.emphases[id];
      final placements = emphasis?.placements[template.id];
      if (emphasis == null || placements == null || placements.isEmpty) {
        continue;
      }
      String? target;
      for (final s in work) {
        for (final b in s.blocks) {
          for (final slot in b.slots) {
            if (target == null &&
                emphasis.muscles.contains(slot.exercise.primaryMuscle)) {
              target = '${s.session.id}|${slot.exercise.id}';
            }
          }
        }
      }
      if (target == null) {
        final i = indexById[placements.first.session];
        final first = i == null || work[i].blocks.isEmpty
            ? null
            : work[i].blocks.first.slots.first;
        if (first != null) {
          target = '${work[i!].session.id}|${first.exercise.id}';
        }
      }
      if (target != null) (onlyCap ? full : noRoom).add(target);
    }
  }
  if (!tradeRule) traded.clear();
  List<String> rulesOf(String sessionId, ChosenSlot slot) {
    final key = '$sessionId|${slot.exercise.id}';
    return [
      if (raised.contains(key) && setsRule) emphasisSetsRuleId,
      if (traded.contains(key) && slot.sets != null) emphasisTradeRuleId,
      if (noRoom.contains(key)) emphasisNoRoomRuleId,
      if (full.contains(key)) emphasisAtCapRuleId,
    ];
  }

  return [
    for (var i = 0; i < work.length; i++)
      if (!touched.contains(i) &&
          !work[i].blocks.any(
            (b) =>
                b.slots.any((s) => rulesOf(work[i].session.id, s).isNotEmpty),
          ))
        sessions[i]
      else
        ChosenSession(work[i].session, [
          for (final b in work[i].blocks)
            if (b.slots.every((s) => rulesOf(work[i].session.id, s).isEmpty))
              b
            else
              ChosenBlock(b.type, b.label, [
                for (final slot in b.slots)
                  _withRules(slot, rulesOf(work[i].session.id, slot)),
              ]),
        ]),
  ];
}

/// Vero se [sets] serie in più di [exercise] portano il suo muscolo primario
/// oltre [cap] serie a settimana.
bool _overCap(
  Map<String, double> volume,
  KbExercise exercise,
  int sets,
  num cap,
  KnowledgeBase kb,
) {
  final next = Map<String, double>.of(volume);
  addSets(next, exercise, sets, kb);
  return (next[exercise.primaryMuscle] ?? 0) > cap + 1e-9;
}

/// Il piano di [profile] con l'enfasi, mai con meno serie per i distretti
/// scelti del piano senza ([base], già completo). [complete] porta a termine un
/// piano a cui l'enfasi ha aggiunto i suoi esercizi (rampa, superset di
/// riempimento, tetto).
///
/// Nell'ordine (`P-EMPHASIS-NO-LOSS`): l'enfasi prima della rampa e dei
/// superset di riempimento, che usano il tempo che resta; se così un distretto
/// scelto perde serie (l'esercizio dell'enfasi ha preso il posto di un superset
/// di riempimento), l'enfasi sul piano [base], che cede solo dove
/// `P-EMPHASIS-TRADE` lo permette. Lo stesso se l'enfasi non dà serie in più o fa
/// uscire dalla fascia un altro muscolo. Se nemmeno così va, [base] com'è, e il piano
/// dice che non c'è posto.
List<ChosenSession> emphasiseWithoutLoss({
  required List<ChosenSession> extended,
  required List<ChosenSession> base,
  required List<ChosenSession> Function(List<ChosenSession>) complete,
  required KbTemplate template,
  required Profile profile,
  required KbPrescription prescription,
  required KnowledgeBase kb,
}) {
  // Muscoli di `plan` nella fascia senza enfasi che con l'enfasi ne escono.
  int dropped(List<ChosenSession> plan) {
    final now = weeklyVolume(plan, prescription, kb);
    final before = weeklyVolume(base, prescription, kb);
    return before.entries.where((e) {
      final floor = kb.weeklyVolumeMinFor(e.key, profile.goal);
      return floor != null &&
          !kb.volumeExcludedMuscles.contains(e.key) &&
          e.value + 1e-9 >= floor &&
          (now[e.key] ?? 0) + 1e-9 < floor;
    }).length;
  }

  // Enfasi con più serie che senza, e un esercizio che lo dice: serie in più
  // arrivate per caso dagli ultimi riempimenti non sono l'enfasi.
  int gained(List<ChosenSession> plan) {
    final now = weeklyVolume(plan, prescription, kb);
    final before = weeklyVolume(base, prescription, kb);
    final told = _emphasised(plan);
    return profile.emphasis.where((id) {
      if (!(kb.emphases[id]?.muscles ?? const <String>[]).any(told.contains)) {
        return false;
      }
      var gain = 0.0;
      for (final m in kb.emphases[id]?.muscles ?? const <String>[]) {
        gain += (now[m] ?? 0) - (before[m] ?? 0);
      }
      return gain > 1e-9;
    }).length;
  }

  var first = complete(
    applyEmphasis(extended, template, profile, prescription, kb),
  );
  // Se gli ultimi riempimenti portano un muscolo piccolo sopra uno grande che
  // ha ceduto serie, si rifà misurando i piccoli sul piano completo.
  if (_tradedBelowSmall(first, base, profile, prescription, kb)) {
    first = complete(
      applyEmphasis(
        extended,
        template,
        profile,
        prescription,
        kb,
        finished: base,
      ),
    );
  }
  bool keeps(List<ChosenSession> plan, {required bool everyMuscleAtPeak}) =>
      _keepsAreas(
        plan,
        base,
        profile,
        prescription,
        kb,
        everyMuscleAtPeak: everyMuscleAtPeak,
      );
  bool good(List<ChosenSession> plan) =>
      keeps(plan, everyMuscleAtPeak: true) &&
      dropped(plan) == 0 &&
      gained(plan) == profile.emphasis.length;
  if (good(first)) return first;
  final onBase = trimToCap(
    rampWithinCap(
      applyEmphasis(base, template, profile, prescription, kb),
      profile,
      prescription,
      kb,
    ),
    profile,
    prescription,
    kb,
  );
  if (good(onBase)) return onBase;
  // Nessuno dei due è pieno: prima chi non fa uscire muscoli dalla fascia, poi
  // chi dà serie a più distretti.
  final ordered = [first, onBase]
    ..sort((a, b) {
      final byDrop = dropped(a).compareTo(dropped(b));
      if (byDrop != 0) return byDrop;
      final byGain = gained(b).compareTo(gained(a));
      return byGain != 0 ? byGain : (identical(a, first) ? -1 : 1);
    });
  for (final strict in [true, false]) {
    for (final plan in ordered) {
      // Un distretto senza serie in più che il piano non dice si riprova sotto.
      if (gained(plan) < profile.emphasis.length &&
          !_saysNoRoom(plan, profile.emphasis.length - gained(plan))) {
        continue;
      }
      if (keeps(plan, everyMuscleAtPeak: strict)) return plan;
    }
  }
  // Con due distretti, uno solo può trovare posto: si prova con uno alla volta
  // e il piano dice che per l'altro il posto non c'è.
  if (profile.emphasis.length > 1) {
    for (final id in profile.emphasis) {
      final only = profile.withEmphasis([id]);
      final plan = emphasiseWithoutLoss(
        extended: extended,
        base: base,
        complete: complete,
        template: template,
        profile: only,
        prescription: prescription,
        kb: kb,
      );
      if (gained(plan) == 0 || !keeps(plan, everyMuscleAtPeak: false)) continue;
      return applyEmphasis(
        plan,
        template,
        profile.withEmphasis([
          for (final other in profile.emphasis)
            if (other != id) other,
        ]),
        prescription,
        kb,
        place: false,
      );
    }
  }
  return applyEmphasis(base, template, profile, prescription, kb, place: false);
}

/// Muscoli primari degli esercizi che l'enfasi ha aggiunto o fatto crescere.
Set<String> _emphasised(List<ChosenSession> plan) => {
  for (final s in plan)
    for (final b in s.blocks)
      for (final slot in b.slots)
        if (slot.fromEmphasis || slot.rules.contains(emphasisSetsRuleId))
          slot.exercise.primaryMuscle,
};

/// Vero se in [plan] ogni muscolo dei distretti scelti ha almeno le serie di
/// [base], ogni distretto con un esercizio dell'enfasi ne ha di più, e nella
/// settimana più carica (con la rampa) il distretto non ne ha meno. In quella
/// settimana il guadagno può essere nullo: la rampa del piano senza enfasi
/// porta già il muscolo al tetto. Con [everyMuscleAtPeak] lì il confronto vale
/// anche per ogni muscolo da solo.
bool _keepsAreas(
  List<ChosenSession> plan,
  List<ChosenSession> base,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb, {
  required bool everyMuscleAtPeak,
}) {
  final added = _emphasised(plan);
  for (final ramp in [false, true]) {
    final now = weeklyVolume(plan, prescription, kb, includeRamp: ramp);
    final before = weeklyVolume(base, prescription, kb, includeRamp: ramp);
    for (final id in profile.emphasis) {
      final muscles = kb.emphases[id]?.muscles ?? const <String>[];
      var gain = 0.0;
      for (final m in muscles) {
        final delta = (now[m] ?? 0) - (before[m] ?? 0);
        if (delta < -1e-9 && (!ramp || everyMuscleAtPeak)) return false;
        gain += delta;
      }
      if (gain < -1e-9) return false;
      if (!ramp && muscles.any(added.contains) && gain <= 1e-9) return false;
    }
  }
  return true;
}

/// Vero se in [plan] un muscolo grande che ha ceduto serie all'enfasi ne ha
/// meno del muscolo piccolo, non scelto, che ne ha di più sia qui sia nel piano
/// senza enfasi [base] (`P-EMPHASIS-TRADE`). Il lavoro indiretto di una serie
/// non conta come differenza.
bool _tradedBelowSmall(
  List<ChosenSession> plan,
  List<ChosenSession> base,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb,
) {
  final now = weeklyVolume(plan, prescription, kb);
  final before = weeklyVolume(base, prescription, kb);
  final chosen = {
    for (final id in profile.emphasis) ...?kb.emphases[id]?.muscles,
  };
  var largestSmall = 0.0;
  for (final e in before.entries) {
    if (kb.trimProtectedMuscles.contains(e.key) ||
        kb.volumeExcludedMuscles.contains(e.key) ||
        chosen.contains(e.key)) {
      continue;
    }
    final v = now[e.key] ?? 0;
    final least = v < e.value ? v : e.value;
    if (least > largestSmall) largestSmall = least;
  }
  return plan.any(
    (s) => s.blocks.any(
      (b) => b.slots.any(
        (slot) =>
            slot.rules.contains(emphasisTradeRuleId) &&
            kb.trimProtectedMuscles.contains(slot.exercise.primaryMuscle) &&
            (now[slot.exercise.primaryMuscle] ?? 0) +
                    kb.secondaryWeight +
                    1e-9 <
                largestSmall,
      ),
    ),
  );
}

/// Vero se [plan] dice almeno [times] volte che un'enfasi non ha posto.
bool _saysNoRoom(List<ChosenSession> plan, int times) {
  var n = 0;
  for (final s in plan) {
    for (final b in s.blocks) {
      for (final slot in b.slots) {
        for (final r in slot.rules) {
          if (r == emphasisNoRoomRuleId || r == emphasisAtCapRuleId) n++;
        }
      }
    }
  }
  return n >= times;
}

bool _inPlan(KnowledgeBase kb, String ruleId) =>
    kb.rationales.any((r) => r.ruleId == ruleId && r.inPlan);

ChosenSlot _withRules(ChosenSlot slot, List<String> rules) => rules.isEmpty
    ? slot
    : ChosenSlot(
        slot.slot,
        slot.exercise,
        fromEmphasis: slot.fromEmphasis,
        fromExtension: slot.fromExtension,
        guaranteed: slot.guaranteed,
        sets: slot.sets,
        rampSets: slot.rampSets,
        rules: [...slot.rules, ...rules],
        rotation: slot.rotation,
      );
