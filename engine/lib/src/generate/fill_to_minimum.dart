import '../contract/profile.dart';
import '../kb/knowledge_base.dart';
import '../kb/models.dart';
import 'balance_heavy_share.dart';
import 'choose_exercises.dart';
import 'fit_to_duration.dart';
import 'session_time.dart';
import 'weekly_volume.dart';

/// Vero se [extension] è un'estensione garantita (`fillToMinimum`) per la
/// durata delle sedute di [profile].
bool isGuaranteedFor(KbEmphasisPlacement extension, Profile profile) {
  final fill = extension.fillToMinimum;
  return fill != null && profile.sessionDurationMin >= fill.fromDurationMin;
}

/// Passo 2b-ter: le estensioni garantite del template (`fillToMinimum`,
/// `P-SIDE-DELTS-FLOOR`), prima delle altre estensioni e nell'ordine del
/// template. Un'estensione garantita per la durata del profilo entra se:
///
/// 1. il muscolo primario dell'esercizio scelto è sotto il suo minimo della
///    fascia (`bandMinByMuscle` o `bandMin` di `parameters/belowBand`), o la
///    settimana ha meno di `fillToMinimum.minSessions` esercizi del pattern
///    con le serie dichiarate;
/// 2. la seduta non ha già il pattern (salvo `allowRepeatPattern`) ed esiste
///    un candidato disponibile che la seduta non ha già (la scelta è quella
///    delle altre estensioni, `extendToDuration`);
/// 3. nessun muscolo dell'esercizio supera il tetto del livello;
/// 4. con l'esercizio in più il taglio per la durata ([fitToDuration], che
///    non tocca le estensioni garantite) riporta ogni seduta nel tempo: il
///    tempo si prende togliendo serie, con le regole del taglio, a chi ne ha
///    di più.
///
/// Con una quota di serie pesanti (la forza) un esercizio moderato entra solo
/// se la quota resta, contando le serie di back-off delle alzate principali
/// (`addBackOffSets`, che viene prima). L'esercizio ha le serie di
/// `fillToMinimum.sets` (o quelle del ruolo) finché la settimana non ha
/// `minSessions` esercizi così, poi solo quelle che mancano al minimo, ma mai
/// sotto `timeBudget.minSetsPerExercise`; non si toglie più per il tempo.
/// Senza estensioni garantite restituisce [sessions].
List<ChosenSession> fillToMinimum(
  List<ChosenSession> sessions,
  KbTemplate template,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb,
) {
  final cap = kb.weeklyVolumeCapFor(profile.experience, profile.goal);
  var work = sessions;
  for (var n = 0; n < template.extensions.length; n++) {
    final extension = template.extensions[n];
    if (!isGuaranteedFor(extension, profile)) continue;
    final i = work.indexWhere((s) => s.session.id == extension.session);
    if (i < 0) continue;
    final session = work[i];
    if (session.blocks.any(
      (b) => b.slots.any((s) => prescription.roles[s.slot.role] == null),
    )) {
      continue;
    }
    final role = prescription.roles[extension.slot.role];
    if (role == null) continue;
    final patterns = {
      for (final b in session.blocks)
        for (final s in b.slots) ...{s.slot.pattern, s.exercise.pattern},
    };
    if (!extension.allowRepeatPattern &&
        patterns.contains(extension.slot.pattern)) {
      continue;
    }
    final inSession = {
      for (final b in session.blocks)
        for (final s in b.slots) s.exercise.id,
    };
    final usedInWeek = {
      for (final s in work)
        for (final b in s.blocks)
          for (final slot in b.slots) slot.exercise.id,
    };
    // Gli esercizi fermi del ciclo scorso si evitano finché resta altro
    // (`previousCycle.avoid`).
    final pool = withoutAvoided([
      for (final c in extraCandidates(extension.slot, profile, kb))
        if (!inSession.any((id) => kb.sameFamily(id, c.id))) c,
    ], profile);
    if (pool.isEmpty) continue;
    final fresh = [
      for (final c in pool)
        if (!usedInWeek.contains(c.id)) c,
    ];
    final unused = preferBothSides(
      fresh.isNotEmpty ? fresh : pool,
      profile,
      kb,
    );
    final exercise = pickFromPool(
      unused,
      equivalentWidth(extension.slot, profile, unused.length),
      // La stessa chiave delle altre estensioni (`extendToDuration`).
      '${variantKey(profile, withDuration: false)}|ext|'
      '${session.session.id}|$n',
    );
    final volume = weeklyVolume(work, prescription, kb);
    final fill = extension.fillToMinimum!;
    final maxSets = fill.sets ?? role.sets;
    // Esercizi della settimana con il pattern dell'estensione e almeno le
    // serie dichiarate (le alzate laterali da 3 serie).
    var full = 0;
    for (final s in work) {
      for (final b in s.blocks) {
        for (final x in b.slots) {
          if (x.exercise.pattern == extension.slot.pattern &&
              (x.sets ?? prescription.roles[x.slot.role]?.sets ?? 0) >=
                  maxSets) {
            full++;
          }
        }
      }
    }
    final floor = kb.weeklyVolumeMinFor(
      exercise.primaryMuscle,
      profile.goal,
      profile.experience,
    );
    final current = volume[exercise.primaryMuscle] ?? 0;
    final below = floor != null && current + 1e-9 < floor;
    final fewSessions = full < fill.minSessions;
    if (!below && !fewSessions) continue;
    // Le serie dichiarate finché la settimana non ha `minSessions` esercizi
    // così; poi solo quelle che mancano al minimo, ma non sotto il minimo di
    // serie per esercizio (`P-SETS-MIN-2`).
    final missing = below
        ? ((floor - current) / kb.primaryWeight - 1e-9).ceil()
        : 0;
    final minSets = prescription.minSetsPerExercise ?? maxSets;
    final floorSets = minSets < maxSets ? minSets : maxSets;
    final sets = fewSessions || missing >= maxSets
        ? maxSets
        : missing <= floorSets
        ? floorSets
        : missing;
    if (cap != null) {
      final next = Map<String, double>.of(volume);
      addSets(next, exercise, sets, kb);
      final muscles = [exercise.primaryMuscle, ...exercise.secondaryMuscles];
      if (muscles.any((m) => (next[m] ?? 0) > cap)) continue;
    }
    // Mai oltre il tetto per seduta (`P-VOL-SESSION-CAP`).
    if (overSessionCap(
      sessionVolume(session.blocks, prescription, kb),
      exercise,
      sets,
      profile.goal,
      kb,
    )) {
      continue;
    }
    final slot = ChosenSlot(
      extension.slot,
      exercise,
      fromExtension: true,
      guaranteed: true,
      sets: sets,
    );
    final block = ChosenBlock('single', null, [slot]);
    // Un multiarticolare entra prima degli isolamenti anche se lo slot ha il
    // ruolo di un accessorio (P-EXERCISE-ORDER).
    final compound =
        compoundRoles.contains(extension.slot.role) || exercise.isCompound;
    final candidate = [
      for (var k = 0; k < work.length; k++)
        k == i
            ? ChosenSession(
                work[k].session,
                insertExtensions(
                  work[k].blocks,
                  compound ? [block] : const [],
                  compound ? const [] : [block],
                  prescription,
                ),
              )
            : work[k],
    ];
    // Con una quota di serie pesanti (la forza, P-STRENGTH-REP-ZONE) un
    // esercizio moderato entra solo se la quota resta.
    final share = prescription.heavySetShare;
    if (share != null && !isHeavySlot(slot, role, share.repsMax)) {
      final counts = heavySets(candidate, prescription, share.repsMax);
      if (counts.heavy < share.minShare * counts.total) continue;
    }
    final trimmed = fitToDuration(candidate, profile, prescription, kb);
    final fits = trimmed.every(
      (s) =>
          chosenSessionMinutes(s, profile, prescription, kb) <=
          profile.sessionDurationMin,
    );
    // Con la forza un isolamento garantito non fa uscire un esercizio di un
    // altro muscolo grande (`P-STRENGTH-TIME`).
    final ousts =
        share != null &&
        kb.trimProtectedMuscles.any(
          (m) =>
              m != exercise.primaryMuscle &&
              _count(trimmed, m) < _count(work, m),
        );
    if (fits && !ousts) work = trimmed;
  }
  return work;
}

/// Quanti esercizi di [sessions] hanno [muscle] come primario.
int _count(List<ChosenSession> sessions, String muscle) => sessions
    .expand((s) => s.blocks)
    .expand((b) => b.slots)
    .where((s) => s.exercise.primaryMuscle == muscle)
    .length;
