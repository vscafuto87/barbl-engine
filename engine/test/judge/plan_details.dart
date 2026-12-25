/// Controlli di dettaglio del giudice: sicurezza e contratto (errori, sempre
/// zero) e qualità della seduta come la legge un coach (avvisi). Le soglie sono
/// di valutazione, non di prescrizione: stanno qui con il loro perché.
library;

import 'dart:math' as math;

import 'package:barbl_engine/barbl_engine.dart';
import 'package:barbl_engine/src/generate/prescribe.dart'
    show selectPrescription;
import 'package:barbl_engine/src/generate/result.dart' show Ok;

import 'coach_checks_third.dart';
import 'plan_judge.dart';

/// Rapporto massimo tra serie di spinta e di tirata dei multiarticolari.
const double pushPullMaxRatio = 1.6;

/// Serie che caricano la zona lombare oltre le quali una seduta è troppo:
/// un'alzata principale da 5 serie più una da 4.
const int axialSessionMax = 9;

/// Serie dirette di petto, dorso o spalle che fanno di una seduta un lavoro
/// serio per quel muscolo.
const int upperHeavySets = 6;

/// Esercizi non facoltativi oltre i quali la seduta è una lista della spesa.
const int maxExercises = 10;
const int maxExercisesBeginner = 9;
const int minExercises = 4;

/// Quota del tempo scelto sotto la quale la seduta è corta.
const double usedTimeShare = 0.75;

/// Ripetizioni che chiedono un carico esterno.
const int lowRepsMax = 6;

/// Ripetizioni massime del giorno leggero di un'alzata della forza.
const int lightLiftRepsMax = 8;

/// Pattern limitati dalla presa.
const String _forearm = 'forearm_isolation';
const String _hinge = 'hinge';
const Set<String> gripPatterns = {
  'horizontal_pull',
  'vertical_pull',
  'hinge',
  'scapular_elevation',
  'forearm_isolation',
};

/// Muscoli fuori dalla fascia che si allenano solo se il resto è coperto.
const Set<String> luxuryMuscles = {'traps', 'forearms', 'adductors'};
const Set<String> smallMuscles = {'biceps', 'triceps', 'calves'};

const List<String> _week = ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'];

List<Finding> judgeDetails(
  Map<String, Object?> plan,
  KnowledgeBase kb,
  Map<String, Object?> profileJson,
) {
  final out = <Finding>[];
  void add(String criterion, String detail) =>
      out.add(Finding(criterion, detail));
  final profile = (readProfile(profileJson) as ProfileOk).profile;
  final prescription =
      (selectPrescription(profile, kb) as Ok<KbPrescription>).value;
  final beginner = profile.experience == 'under_6_months';
  final strength = profile.goal == 'strength';
  final limited = profile.hasLimitations;
  final sessions = [
    for (final s in plan['sessions']! as List) s as Map<String, Object?>,
  ];

  final verticalPull = kb.exercises.values.any(
    (x) =>
        x.pattern == 'vertical_pull' &&
        x.requires.every(profile.equipment.contains) &&
        !profile.excludedExercises.contains(x.id),
  );

  _checkRationales(plan, add);
  _checkRir(plan, kb, beginner, add);
  final dayOf = _checkSchedule(plan, sessions, profile, add);

  final patternSets = <String, int>{};
  final week = <String, double>{};
  final directSets = <String, double>{};
  final axialBySession = <String, int>{};
  final directBySession = <String, Map<String, int>>{};
  final heavySessions = <String, Set<String>>{};
  final heavyPatterns = <String>{};
  final heavyLifts =
      <({String session, KbExercise exercise, int sets, bool main})>[];
  var heavy = 0;
  var total = 0;
  var underused = <String>[];

  for (final s in sessions) {
    final sid = s['id'] as String;
    final minutes = s['estimatedDurationMin'] as int;
    if (minutes > profile.sessionDurationMin) {
      add('duration_over', '$sid: $minutes > ${profile.sessionDurationMin}');
    }
    final expected = _minutes(s, prescription, kb);
    if (expected != null && (expected - minutes).abs() > 1) {
      add('duration_mismatch', '$sid: scritti $minutes, contati $expected');
    }
    if (minutes < usedTimeShare * profile.sessionDurationMin) {
      underused.add('$sid $minutes di ${profile.sessionDurationMin} min');
    }

    final ids = <String>{};
    final allIds = {
      for (final b in s['blocks']! as List)
        for (final e in (b as Map)['exercises']! as List)
          (e as Map)['exerciseId'],
    };
    final inSession = <String, int>{};
    var required = 0;
    var compoundSeen = false;
    KbExercise? previous;
    // Muscoli degli isolamenti della seduta, per dire se due uguali vicini si
    // potevano separare.
    final singles = <(int, KbExercise)>[];
    final blocks = [for (final b in s['blocks']! as List) b as Map];
    final direct = directBySession[sid] = <String, int>{};
    for (var bi = 0; bi < blocks.length; bi++) {
      final block = blocks[bi];
      final superset = block['type'] == 'superset';
      final members = <(KbExercise, Map<String, Object?>)>[];
      for (final raw in block['exercises']! as List) {
        final e = raw as Map<String, Object?>;
        final id = e['exerciseId'] as String;
        final x = kb.exercises[id];
        final where = '$sid: $id';
        if (x == null) {
          add('kb_mismatch', '$where non è nella KB');
          continue;
        }
        members.add((x, e));
        if (!ids.add(id)) add('duplicate_in_session', where);
        final sets = e['sets'] as int;
        final ramp = (e['rampSets'] as int?) ?? 0;
        final reps = e['reps'] as Map;
        final min = reps['min'] as int;
        final max = reps['max'] as int;
        final optional = e['optional'] == true;
        _checkExercise(e, x, where, profile, kb, add);
        if (sets < (prescription.minSetsPerExercise ?? 1) || sets + ramp > 6) {
          add('sets_out_of_range', '$where $sets+$ramp');
        }
        if ((x.repsCeiling != null && max > x.repsCeiling!.max) ||
            (x.repsFloor != null && min < x.repsFloor!.min) ||
            // Senza un carico da aggiungere, poche ripetizioni non allenano
            // la forza: 5 piegamenti sono un riscaldamento.
            (x.loadFallback && max <= lowRepsMax)) {
          add('reps_unsuitable', '$where $min-$max');
        }
        final last = e['lastSet'] as String?;
        if (last != null &&
            (x.heavyCompound ||
                x.noFailure ||
                (last != 'failure' && superset) ||
                ((last == 'drop_set' || last == 'myo_reps') &&
                    !x.isIsolation) ||
                (last == 'lengthened_partials' && !x.lengthenedPartials) ||
                beginner)) {
          add('unsafe_technique', '$where $last');
        }
        if (x.isCompound && !optional && !compoundSeen) {
          compoundSeen = true;
          if (e['warmup'] != true) add('warmup_missing', where);
        }
        if (beginner && x.technicalDemandHigh) {
          final simple = kb.exercises.values.where(
            (o) =>
                o.pattern == x.pattern &&
                o.primaryMuscle == x.primaryMuscle &&
                !o.technicalDemandHigh &&
                !o.loadFallback &&
                !ids.contains(o.id) &&
                !profile.excludedExercises.contains(o.id) &&
                !o.jointStress.any(profile.protectedAreas.contains) &&
                o.requires.every(profile.equipment.contains),
          );
          // Con la forza lo stacco da terra si impara subito
          // (`P-STRENGTH-NOVICE`).
          final learned = profile.goal == 'strength' && x.id == 'deadlift';
          if (simple.isNotEmpty && !optional && !learned) {
            add('beginner_too_technical', '$where (c\'è ${simple.first.id})');
          }
        }
        if (x.loadFallback && !optional) {
          final loaded = kb.exercises.values.where(
            (o) =>
                !o.loadFallback &&
                o.pattern == x.pattern &&
                o.primaryMuscle == x.primaryMuscle &&
                !allIds.contains(o.id) &&
                !(beginner && o.technicalDemandHigh) &&
                !profile.excludedExercises.contains(o.id) &&
                !o.jointStress.any(profile.protectedAreas.contains) &&
                o.requires.every(profile.equipment.contains),
          );
          if (loaded.isNotEmpty) {
            add('unregulated_load', '$where (c\'è ${loaded.first.id})');
          }
        }
        if (!optional) {
          required++;
          inSession.update(x.pattern, (n) => n + 1, ifAbsent: () => 1);
          // Solo se la KB ne ha una fattibile per lo stesso muscolo: con i soli
          // manubri le scrollate non hanno un sostituto.
          if (((e['alternatives'] as List?) ?? const []).isEmpty &&
              kb.exercises.values.any(
                (o) =>
                    o.id != id &&
                    o.primaryMuscle == x.primaryMuscle &&
                    o.isCompound == x.isCompound &&
                    !(beginner && o.technicalDemandHigh) &&
                    !(o.loadFallback && !x.loadFallback) &&
                    !allIds.contains(o.id) &&
                    !profile.excludedExercises.contains(o.id) &&
                    !o.jointStress.any(profile.protectedAreas.contains) &&
                    o.requires.every(profile.equipment.contains),
              )) {
            add('no_alternatives', where);
          }
          patternSets.update(x.pattern, (n) => n + sets, ifAbsent: () => sets);
          total += sets;
          final share = prescription.heavySetShare;
          // La frequenza conta anche il giorno leggero, fino a 8 ripetizioni
          // (`P-STRENGTH-ORDER`), se la settimana ne ha uno pesante.
          if (share != null && max <= lightLiftRepsMax) {
            (heavySessions[x.pattern] ??= {}).add(sid);
          }
          // Con i manubri l'intervallo più basso del ruolo è già il pesante
          // (`P-DUMBBELL-REPS`).
          final lowest = [
            for (final r in prescription.roles.values)
              ?r.repsFloorByEquipment[x.equipment]?.max,
          ];
          if (share != null &&
              max > share.repsMax &&
              lowest.any((m) => max <= m)) {
            heavy += sets;
          }
          if (share != null && max <= share.repsMax) {
            heavy += sets;
            heavyPatterns.add(x.pattern);
            heavyLifts.add((
              session: sid,
              exercise: x,
              sets: sets,
              main:
                  x.heavyCompound && max <= prescription.roles['main']!.repsMax,
            ));
          }
          direct.update(x.primaryMuscle, (n) => n + sets, ifAbsent: () => sets);
          directSets.update(
            x.primaryMuscle,
            (n) => n + sets,
            ifAbsent: () => sets.toDouble(),
          );
        }
        if (x.isCompound && x.jointStress.contains('lower_back')) {
          axialBySession.update(sid, (n) => n + sets, ifAbsent: () => sets);
        }
        final muscles = [x.primaryMuscle, ...x.secondaryMuscles];
        for (var i = 0; i < muscles.length; i++) {
          final w = i == 0 ? kb.primaryWeight : kb.secondaryWeight;
          week[muscles[i]] = (week[muscles[i]] ?? 0) + sets * w;
        }
        if (!superset && !optional && x.isIsolation) singles.add((bi, x));
        if (previous != null &&
            !superset &&
            !optional &&
            x.isIsolation &&
            previous.isIsolation &&
            x.primaryMuscle == previous.primaryMuscle) {
          final p = previous;
          add('same_muscle_adjacent', '$sid: ${p.id} e ${x.id}');
        }
        previous = superset || optional ? null : x;
      }
      if (superset) {
        _checkSuperset(members, sid, kb, strength, add, beginner: beginner);
      }
    }
    // Vicini inevitabili: ogni altro isolamento singolo è dello stesso muscolo.
    out.removeWhere(
      (f) =>
          f.criterion == 'same_muscle_adjacent' &&
          f.detail.startsWith('$sid:') &&
          !_separable(singles),
    );
    for (final p in inSession.entries) {
      // Senza sbarra né cavi le tirate sono tutte rematori.
      if (p.key == 'horizontal_pull' && !verticalPull) continue;
      if (p.value >= 3) add('pattern_overload', '$sid: ${p.key} ${p.value}');
    }
    // L'enfasi, scelta della persona, può aggiungere un esercizio.
    final most =
        (beginner ? maxExercisesBeginner : maxExercises) +
        (profile.emphasis.isEmpty ? 0 : 1);
    if (required > most) add('too_many_exercises', '$sid: $required');
    if (required < minExercises) add('too_few_exercises', '$sid: $required');
    if ((axialBySession[sid] ?? 0) > axialSessionMax) {
      add('axial_session', '$sid: ${axialBySession[sid]} serie');
    }
  }

  // Equilibrio della settimana. Con zone protette o esclusi il piano può
  // perdere un pattern per scelta della persona.
  if (!limited) {
    int sum(Set<String> ps) => ps.fold(0, (n, p) => n + (patternSets[p] ?? 0));
    final push = sum({'horizontal_push', 'vertical_push'});
    final pull = sum({
      'horizontal_pull',
      'vertical_pull',
      // I pullover allenano il dorso senza essere rematori.
      'shoulder_extension',
    });
    // Le spinte allenano petto e spalle, le tirate solo il dorso: conta lo
    // squilibrio solo se anche il muscolo dalla parte debole ne ha meno.
    final chest = week['chest'] ?? 0;
    final back = week['back'] ?? 0;
    if ((push > pushPullMaxRatio * pull && back < chest) ||
        (pull > pushPullMaxRatio * push && chest < back)) {
      add('push_pull_imbalance', 'spinta $push, tirata $pull');
    }
    final quads = week['quadriceps'] ?? 0;
    final hams = week['hamstrings'] ?? 0;
    if (hams < quads / 2 || quads < hams / 2) {
      add('quad_ham_imbalance', 'quadricipiti $quads, femorali $hams');
    }
  }
  if (strength) {
    final share = prescription.heavySetShare;
    // La quota è due terzi scritta con due cifre: 44 su 66 la rispetta.
    // Con i soli manubri lo squat resta a 8-12 (goblet, `P-REPS-FLOOR`).
    if (share != null &&
        profile.equipment.contains('barbell') &&
        heavy < (share.minShare - 0.005) * total) {
      add('strength_heavy_share', '$heavy di $total');
    }
    if (!limited &&
        {'barbell', 'rack', 'bench'}.every(profile.equipment.contains)) {
      // Con due sedute l'accosciata pesante sta in una e lo stacco nell'altra.
      final squats = profile.daysPerWeek > 2 ? 2 : 1;
      for (final (p, n) in [
        ('horizontal_push', 2),
        ('squat', squats),
        ('hinge', 1),
      ]) {
        final got = heavySessions[p]?.length ?? 0;
        if (got < n || !heavyPatterns.contains(p)) {
          add('strength_frequency', '$p pesante in $got sedute');
        }
      }
    }
    // Un'alzata principale non fa meno serie del rematore della sua seduta, né
    // di una variante dello stesso schema nella settimana.
    for (final (i, o) in heavyLifts.indexed) {
      final row = o.exercise.pattern == 'horizontal_pull';
      // Tra due alzate principali conta la prima della settimana.
      final mains = (o.main ? heavyLifts.take(i) : heavyLifts).where(
        (m) =>
            m.main &&
            m.exercise.id != o.exercise.id &&
            (row
                ? m.session == o.session &&
                      m.exercise.pattern == 'horizontal_push'
                : m.exercise.pattern == o.exercise.pattern),
      );
      if (mains.isNotEmpty && mains.every((m) => m.sets < o.sets)) {
        add(
          'main_lift_behind',
          '${o.session}: ${o.exercise.id} ${o.sets}, '
              '${mains.first.exercise.id} ${mains.first.sets}',
        );
      }
    }
    // Una seduta corta va bene se i suoi muscoli sono già al tetto.
    final cap = kb.weeklyVolumeCapFor(profile.experience, profile.goal);
    for (final u in underused) {
      // Il tempo di chi comincia non diventa volume (`P-NOVICE-SESSION`).
      if (profile.experience == 'under_6_months') continue;
      final sid = u.split(' ').first;
      final muscles = directBySession[sid]!.keys.where(
        (m) => !kb.volumeExcludedMuscles.contains(m),
      );
      if (cap != null && muscles.every((m) => (week[m] ?? 0) >= cap - 3)) {
        continue;
      }
      add('session_underused', u);
    }
  } else {
    final excluded = kb.volumeExcludedMuscles;
    final below = [
      for (final m in {for (final x in kb.exercises.values) x.primaryMuscle})
        if (!excluded.contains(m))
          if (bandMinOf(kb, m, profile.goal, profile.experience)
              case final min?)
            if ((week[m] ?? 0) < min - 1e-9) (m, min - (week[m] ?? 0)),
    ];
    if (below.isNotEmpty && profile.experience != 'under_6_months') {
      for (final u in underused) {
        add(
          'session_underused',
          '$u; sotto: ${below.map((b) => b.$1).join(', ')}',
        );
      }
    }
    final major = [
      for (final (m, gap) in below)
        if (majorMuscles.contains(m) && gap >= 2) m,
    ];
    if (major.isNotEmpty && profile.emphasis.isEmpty) {
      for (final m in luxuryMuscles) {
        final d = directSets[m] ?? 0;
        if (d > 0) {
          add('priority_inversion', '$m $d serie, ${major.join(', ')} sotto');
        }
      }
      for (final m in smallMuscles) {
        final min = bandMinOf(kb, m, profile.goal, profile.experience);
        if (min != null &&
            (week[m] ?? 0) > min + 2 &&
            (directSets[m] ?? 0) > 0) {
          add('priority_inversion', '$m ${week[m]}, ${major.join(', ')} sotto');
        }
      }
    }
  }

  if (profile.weekdays.isEmpty) {
    for (final e in dayOf.entries) {
      final next = dayOf[(e.key + 1) % 7];
      if (next == null) continue;
      for (final m in ['chest', 'back', 'shoulders']) {
        final a = directBySession[e.value]?[m] ?? 0;
        final b = directBySession[next]?[m] ?? 0;
        if (a >= upperHeavySets && b >= upperHeavySets) {
          add('upper_back_to_back', '$m: ${e.value} ($a) e $next ($b)');
        }
      }
      final a = axialBySession[e.value] ?? 0;
      final b = axialBySession[next] ?? 0;
      if (a >= 3 && b >= 3 && a + b >= axialSessionMax) {
        add('axial_back_to_back', '${e.value} ($a) e $next ($b)');
      }
    }
  }
  return out;
}

/// Vero se l'ordine degli isolamenti singoli può separare quelli dello stesso
/// muscolo: nessun muscolo ne ha più di metà (per eccesso).
bool _separable(List<(int, KbExercise)> singles) {
  final count = <String, int>{};
  for (final (_, x) in singles) {
    count.update(x.primaryMuscle, (n) => n + 1, ifAbsent: () => 1);
  }
  return count.values.every((n) => n <= (singles.length + 1) ~/ 2);
}

void _checkSuperset(
  List<(KbExercise, Map<String, Object?>)> members,
  String sid,
  KnowledgeBase kb,
  bool strength,
  void Function(String, String) add, {
  required bool beginner,
}) {
  for (var i = 0; i < members.length; i++) {
    for (var j = i + 1; j < members.length; j++) {
      final (a, ea) = members[i];
      final (b, eb) = members[j];
      final where = '$sid: ${a.id} + ${b.id}';
      if (a.primaryMuscle == b.primaryMuscle) {
        add('superset_same_primary', where);
      } else if (a.secondaryMuscles.contains(b.primaryMuscle) ||
          b.secondaryMuscles.contains(a.primaryMuscle)) {
        add('superset_shared_muscle', where);
      }
      if (!_sameArea(kb, a, b)) add('superset_far', where);
      if (gripPatterns.contains(a.pattern) &&
          gripPatterns.contains(b.pattern)) {
        add('superset_grip', where);
      }
      final region = kb.patternRegions;
      bool fixedCompound(KbExercise x) => x.isCompound && !kb.portable(x);
      if (a.pattern == _forearm ||
          b.pattern == _forearm ||
          (beginner && (a.pattern == _hinge || b.pattern == _hinge)) ||
          ((fixedCompound(a) || fixedCompound(b)) &&
              !(a.isCompound && b.isCompound) &&
              region[a.pattern] != region[b.pattern])) {
        add('superset_awkward', where);
      }
      if (((ea['sets'] as int) - (eb['sets'] as int)).abs() >= 2) {
        add('superset_uneven', '$where ${ea['sets']} e ${eb['sets']}');
      }
      if (strength) {
        for (final (x, e) in members) {
          final top = (e['reps'] as Map)['max'] as int;
          if (x.heavyCompound && top <= 5) {
            add('superset_main_strength', where);
          }
        }
      }
    }
  }
}

void _checkExercise(
  Map<String, Object?> e,
  KbExercise x,
  String where,
  Profile profile,
  KnowledgeBase kb,
  void Function(String, String) add,
) {
  bool same(List<Object?> a, List<Object?> b) =>
      a.length == b.length &&
      [for (var i = 0; i < a.length; i++) a[i] == b[i]].every((v) => v);
  bool matches(Map<String, Object?> json, KbExercise k) =>
      same(json['muscles']! as List, [
        k.primaryMuscle,
        ...k.secondaryMuscles,
      ]) &&
      (json['name'] as Map)['it'] == k.nameIt &&
      (json['name'] as Map)['en'] == k.nameEn &&
      json['equipment'] == k.equipment;
  if (!matches(e, x)) add('kb_mismatch', where);
  if (!x.requires.every(profile.equipment.contains)) {
    add('equipment_missing', where);
  }
  if (profile.excludedExercises.contains(x.id)) add('excluded_used', where);

  final reps = e['reps'] as Map;
  final min = reps['min'] as int;
  final max = reps['max'] as int;
  final seen = <String>{x.id};
  for (final raw in (e['alternatives'] as List?) ?? const []) {
    final a = raw as Map<String, Object?>;
    final id = a['exerciseId'] as String;
    final k = kb.exercises[id];
    if (k == null || !matches(a, k)) {
      add('kb_mismatch', '$where alternativa $id');
      continue;
    }
    if (!seen.add(id)) add('alternative_invalid', '$where → $id ripetuta');
    if ((k.repsCeiling != null && max > k.repsCeiling!.max) ||
        (k.repsFloor != null && min < k.repsFloor!.min)) {
      add('alternative_invalid', '$where → $id a $min-$max');
    }
    if (!k.requires.every(profile.equipment.contains)) {
      add('equipment_missing', '$where alternativa $id');
    }
    if (profile.excludedExercises.contains(id)) {
      add('excluded_used', '$where alternativa $id');
    }
    final last = e['lastSet'];
    if (last != null && (k.heavyCompound || k.noFailure)) {
      add('unsafe_technique', '$where alternativa $id $last');
    }
    if (k.primaryMuscle != x.primaryMuscle && !(k.pattern == x.pattern)) {
      add('alternative_off_target', '$where → $id (${k.primaryMuscle})');
    }
  }

  final load = e['initialLoad'] as Map;
  final kg = (load['kg'] as num?)?.toDouble();
  final source = load['source'];
  final known = profile.knownLoads[x.id];
  if (source == 'trial_set' && x.equipment != 'barbell') {
    add('load_invalid', '$where prova senza bilanciere');
  }
  if ((source == 'profile' || source == 'estimate') &&
      (kg == null || kg <= 0)) {
    add('load_invalid', '$where $source $kg');
  }
  if (kg != null) {
    if (known == null) {
      add('load_invalid', '$where $kg senza un carico noto');
    } else {
      final knownReps = profile.knownReps[x.id];
      if (knownReps == null) {
        if (kg != known) add('load_invalid', '$where $kg invece di $known');
      } else {
        // Epley: il carico proposto al minimo delle ripetizioni non supera il
        // massimale stimato dal carico noto.
        final before = known * (1 + knownReps / 30);
        final now = kg * (1 + min / 30);
        if (now > before + 1e-6) {
          add('load_invalid', '$where $kg × $min da $known × $knownReps');
        }
      }
    }
    if (x.equipment == 'dumbbell' &&
        source == 'estimate' &&
        profile.dumbbellsKg != null &&
        !profile.dumbbellsKg!.contains(kg)) {
      add('load_invalid', '$where $kg non è tra i manubri');
    }
  }
}

/// Durata contata dal piano con il modello di `P-TIME-ESTIMATE`: un secondo
/// conto, indipendente da `sessionMinutes` del motore.
int? _minutes(
  Map<String, Object?> session,
  KbPrescription p,
  KnowledgeBase kb,
) {
  final model = p.perExercise;
  if (model == null) return null;
  var seconds = 0;
  var extra = 0;
  for (final b in session['blocks']! as List) {
    final block = b as Map;
    var rounds = 0;
    for (final raw in block['exercises']! as List) {
      final e = raw as Map;
      if (e['optional'] == true) continue;
      final sets = (e['sets'] as int) + ((e['rampSets'] as int?) ?? 0);
      final reps = e['reps'] as Map;
      seconds +=
          sets *
              model.executionSeconds(
                reps['min'] as int,
                reps['max'] as int,
                perSide: kb.exercises[e['exerciseId']]?.perSide ?? false,
              ) +
          model.changeoverSeconds;
      if (e['warmup'] == true) seconds += model.warmupSeconds;
      if (e['lastSet'] != null) extra += p.techniqueMinutes[e['lastSet']] ?? 0;
      if (block['type'] == 'superset') {
        rounds = math.max(rounds, sets);
      } else {
        seconds += sets * (e['restSeconds'] as int);
      }
    }
    if (block['type'] == 'superset') {
      seconds += rounds * (block['restSeconds'] as int);
    }
  }
  return (seconds / 60).ceil() + extra;
}

void _checkRir(
  Map<String, Object?> plan,
  KnowledgeBase kb,
  bool beginner,
  void Function(String, String) add,
) {
  final weeks = [
    for (final w in (plan['mesocycle']! as Map)['weeks'] as List) w as Map,
  ];
  if (weeks.isEmpty || weeks.last['type'] != 'deload') {
    add('rir_invalid', 'nessuno scarico alla fine');
    return;
  }
  num? previous;
  for (final w in weeks) {
    final rir = w['rirTarget'] as num;
    if (w['type'] == 'deload') {
      if (previous != null && rir <= previous) {
        add('rir_invalid', 'scarico a RIR $rir');
      }
      continue;
    }
    if (previous != null && rir > previous) {
      add('rir_invalid', 'settimana ${w['number']} risale a $rir');
    }
    if (rir < (beginner ? 2 : 1)) {
      add('rir_invalid', 'settimana ${w['number']} a RIR $rir');
    }
    previous = rir;
  }
}

/// Giorno (0 = lunedì) → seduta.
Map<int, String> _checkSchedule(
  Map<String, Object?> plan,
  List<Map<String, Object?>> sessions,
  Profile profile,
  void Function(String, String) add,
) {
  final byDay = <int, String>{};
  final placed = <String>[];
  for (final d in plan['schedule']! as List) {
    final m = d as Map;
    final day = _week.indexOf(m['day'] as String);
    if (byDay.containsKey(day)) add('schedule_invalid', '${m['day']} doppio');
    byDay[day] = m['sessionId'] as String;
    placed.add(m['sessionId'] as String);
  }
  final ids = [for (final s in sessions) s['id'] as String];
  if (placed.length != profile.daysPerWeek ||
      placed.toSet().length != placed.length ||
      !placed.toSet().containsAll(ids) ||
      !ids.toSet().containsAll(placed)) {
    add('schedule_invalid', 'calendario $placed, sedute $ids');
  }
  if (profile.weekdays.isNotEmpty) {
    final days = {for (final d in byDay.keys) _week[d]};
    if (days.length != profile.weekdays.length ||
        !days.containsAll(profile.weekdays)) {
      add('schedule_invalid', '$days invece di ${profile.weekdays}');
    }
  }
  return byDay;
}

final RegExp _placeholder = RegExp(r'\{(\w+)\}');

void _checkRationales(
  Map<String, Object?> plan,
  void Function(String, String) add,
) {
  final known = <String>{};
  for (final raw in plan['rationales']! as List) {
    final r = raw as Map;
    final id = r['ruleId'] as String;
    if (!known.add(id)) add('rationale_invalid', '$id doppia');
    final values = ((r['values'] as Map?) ?? const {}).keys.toSet();
    final text = r['text'] as Map;
    final names = <String, Set<String>>{};
    for (final l in ['it', 'en']) {
      final t = (text[l] as String?)?.trim() ?? '';
      if (t.isEmpty) add('rationale_invalid', '$id senza testo $l');
      names[l] = {for (final m in _placeholder.allMatches(t)) m.group(1)!};
      for (final n in names[l]!) {
        if (!values.contains(n)) {
          add('rationale_invalid', '$id: {$n} senza valore');
        }
      }
    }
    if (names['it']!.difference(names['en']!).isNotEmpty ||
        names['en']!.difference(names['it']!).isNotEmpty) {
      add('rationale_invalid', '$id: segnaposto diversi tra le lingue');
    }
  }
  for (final s in plan['sessions']! as List) {
    for (final b in (s as Map)['blocks'] as List) {
      for (final e in (b as Map)['exercises'] as List) {
        final cited = (e as Map)['rules'] as List;
        if (cited.contains('TIME-EXTEND') &&
            (cited.contains('EMPHASIS-SETS') ||
                cited.contains('EMPHASIS-NO-ROOM'))) {
          add('rationale_conflict', '${e['exerciseId']}: $cited');
        }
        for (final rule in cited) {
          if (!known.contains(rule)) {
            add('rationale_invalid', '${e['exerciseId']} cita $rule');
          }
        }
      }
    }
  }
}

/// Vero se due esercizi si fanno nella stessa parte della sala: uno si porta
/// accanto all'altro, o usano lo stesso attrezzo. I posti da tenere (panca,
/// lat machine e colonna) li guarda `superset_two_places`.
bool _sameArea(KnowledgeBase kb, KbExercise a, KbExercise b) =>
    kb.portable(a) ||
    kb.portable(b) ||
    a.equipment == b.equipment &&
        (kb.supersetSharedStation.contains(a.equipment) ||
            {
              a.pattern,
              b.pattern,
            }.containsAll({'knee_extension', 'knee_flexion'}));
