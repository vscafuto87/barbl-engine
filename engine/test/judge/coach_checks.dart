/// Controlli nati dal parere cieco di un coach su 118 piani (KB 0.71.0): cose
/// che si vedono leggendo la seduta e che gli altri criteri non guardavano. Le
/// soglie sono di lettura, non di prescrizione, con il loro perché.
library;

import 'package:barbl_engine/barbl_engine.dart';

import 'plan_judge.dart';

/// Ripetizioni minime di un multiarticolare con manubri nella forza, e per chi
/// si allena da meno di sei mesi (anche con il bilanciere restano almeno 6).
const int dumbbellRepsMin = 6;
const int dumbbellRepsMinBeginner = 8;
const int beginnerRepsMin = 6;

/// Ripetizioni massime di un'alzata pesante.
const int heavyRepsMax = 5;

/// Recupero minimo, in secondi, di un hip thrust con il bilanciere.
const int hipThrustRestMin = 90;

/// Serie di polpacci in un giorno oltre le quali è troppo.
const int calfSessionMax = 6;

/// Serie frazionarie dei deltoidi laterali in più dei polpacci sotto la fascia.
const double sideDeltsOverCalves = 3;

/// Esercizi diversi a settimana oltre i quali chi comincia non ne impara
/// nessuno: sei schemi di movimento, due isolamenti per ogni seduta, con un
/// massimo di 18 (sei esercizi nuovi per ognuna di tre sedute).
int beginnerExercisesMax(int days) => days <= 2 ? 14 : 18;

const Set<String> _barbellHipThrusts = {
  'barbell_hip_thrust',
  'barbell_glute_bridge',
};
const Set<String> _lowerCompound = {'squat', 'hinge'};
const Set<String> _afterHipThrust = {'calf_raise', 'lateral_raise'};

List<Finding> judgeAsCoach(
  Map<String, Object?> plan,
  KnowledgeBase kb,
  Map<String, Object?> profileJson,
) {
  final out = <Finding>[];
  void add(String c, String d) => out.add(Finding(c, d));
  final profile = (readProfile(profileJson) as ProfileOk).profile;
  final beginner = profile.experience == 'under_6_months';
  final strength = profile.goal == 'strength';
  final barbell = {
    'barbell',
    'rack',
    'bench',
  }.every(profile.equipment.contains);
  bool can(KbExercise x) =>
      x.requires.every(profile.equipment.contains) &&
      !profile.excludedExercises.contains(x.id) &&
      !x.jointStress.any(profile.protectedAreas.contains);
  final machineCurl = kb.exercises.values.any(
    (x) =>
        x.pattern == 'knee_flexion' &&
        x.equipment == 'machine' &&
        can(x) &&
        !(profile.previousCycle?.avoid.contains(x.id) ?? false),
  );

  final distinct = <String>{};
  // Schema multiarticolare → seduta → esercizi.
  final byPattern = <String, Map<String, Set<String>>>{};
  var lowReps = false;
  var askLoadLow = false;

  for (final raw in plan['sessions']! as List) {
    final s = raw as Map<String, Object?>;
    final sid = s['id'] as String;
    final row = <({KbExercise x, Map<String, Object?> e, bool superset})>[];
    for (final b in s['blocks']! as List) {
      final block = b as Map;
      final superset = block['type'] == 'superset';
      final members = <KbExercise>[];
      for (final r in block['exercises']! as List) {
        final e = r as Map<String, Object?>;
        final x = kb.exercises[e['exerciseId']];
        if (x == null) continue;
        members.add(x);
        if (e['optional'] != true) row.add((x: x, e: e, superset: superset));
      }
      if (superset &&
          members.where((x) => x.equipment == 'barbell').length > 1) {
        add(
          'superset_two_barbells',
          '$sid: ${members.map((x) => x.id).join(' + ')}',
        );
      }
    }
    int min(Map<String, Object?> e) => (e['reps']! as Map)['min'] as int;
    int max(Map<String, Object?> e) => (e['reps']! as Map)['max'] as int;
    int sets(Map<String, Object?> e) => e['sets']! as int;
    bool heavy(({KbExercise x, Map<String, Object?> e, bool superset}) o) =>
        o.x.isCompound &&
        o.x.equipment != 'dumbbell' &&
        max(o.e) <= heavyRepsMax;

    var calves = 0;
    var seenSmall = '';
    final small = <String, List<String>>{};
    for (final (i, o) in row.indexed) {
      final (:x, :e, superset: _) = o;
      final where = '$sid: ${x.id}';
      distinct.add(x.id);
      if (x.isCompound) {
        ((byPattern[x.pattern] ??= {})[sid] ??= {}).add(x.id);
      }
      if (x.isCompound && min(e) < dumbbellRepsMin) lowReps = true;
      if (e['askLoad'] == true && min(e) < dumbbellRepsMin) askLoadLow = true;
      if (strength && x.isCompound) {
        final floor = x.equipment == 'dumbbell'
            ? (beginner ? dumbbellRepsMinBeginner : dumbbellRepsMin)
            : (beginner ? beginnerRepsMin : 1);
        if (min(e) < floor) {
          add('strength_reps_too_low', '$where ${min(e)}-${max(e)}');
        }
      }
      if (x.id == 'dumbbell_leg_curl') {
        if (machineCurl) add('dumbbell_leg_curl', '$where con una macchina');
        if (e['lastSet'] != null) {
          add('dumbbell_leg_curl', '$where ${e['lastSet']}');
        }
      }
      if (_barbellHipThrusts.contains(x.id)) {
        final problems = [
          if ((e['restSeconds'] as int? ?? hipThrustRestMin) < hipThrustRestMin)
            '${e['restSeconds']} s',
          if (e['warmup'] != true) 'senza riscaldamento',
          if (seenSmall.isNotEmpty) 'dopo $seenSmall',
        ];
        if (problems.isNotEmpty) {
          add('hip_thrust_filler', '$where ${problems.join(', ')}');
        }
      }
      if (_afterHipThrust.contains(x.pattern)) seenSmall = x.id;
      if (x.pattern == 'calf_raise') calves += sets(e);
      if (x.isIsolation && sets(e) <= 2 && e['rampSets'] == null) {
        (small['${x.primaryMuscle}|${x.pattern}'] ??= []).add(x.id);
      }
      if (x.id == 'good_morning' &&
          i > 0 &&
          row[i - 1].x.pattern == 'squat' &&
          row[i - 1].x.heavyCompound) {
        add('good_morning_after_squat', where);
      }
      if (x.id == 'goblet_squat' &&
          !beginner &&
          !strength &&
          row.take(i).every((o) => o.x.pattern != 'squat') &&
          e['warmup'] == true &&
          kb.exercises.values.any(
            (o) => o.pattern == 'lunge' && !o.loadFallback && can(o),
          ) &&
          row.every((o) => o.x.pattern != 'lunge')) {
        add('goblet_main', where);
      }
    }
    if (calves > calfSessionMax) add('calves_session', '$sid: $calves serie');
    for (final m in small.entries) {
      if (m.value.length > 1) {
        add('split_small_sets', '$sid: ${m.value.join(' e ')}');
      }
    }
    if (strength && barbell && !profile.hasLimitations) {
      final firstHeavy = row.indexWhere(heavy);
      if (firstHeavy > 0) {
        add(
          'heavy_not_first',
          '$sid: ${row[firstHeavy].x.id} è ${firstHeavy + 1}°',
        );
      }
      final pull = row.indexWhere((o) => o.x.pattern == 'hinge' && heavy(o));
      if (pull >= 0) {
        for (final o in row.skip(pull + 1)) {
          if (_lowerCompound.contains(o.x.pattern) &&
              heavy(o) &&
              sets(o.e) >= 3) {
            add(
              'heavy_after_deadlift',
              '$sid: ${o.x.id} ${sets(o.e)}×${min(o.e)}-${max(o.e)}',
            );
          }
        }
      }
    }
  }

  if (beginner) {
    final most = beginnerExercisesMax(profile.daysPerWeek);
    if (distinct.length > most) {
      add('beginner_too_many_different', '${distinct.length} diversi > $most');
    }
    if (!profile.hasLimitations) {
      for (final p in byPattern.entries) {
        if (p.value.length < 2) continue;
        final seen = <String>{};
        final again = p.value.values.any((ids) {
          final repeated = ids.any(seen.contains);
          seen.addAll(ids);
          return repeated;
        });
        if (!again) {
          add('beginner_not_repeated', '${p.key}: ${seen.join(', ')}');
        }
      }
    }
  }
  if (profile.goal == 'both' &&
      barbell &&
      !beginner &&
      !lowReps &&
      !askLoadLow) {
    add('both_without_heavy', 'nessun multiarticolare sotto le 6 ripetizioni');
  }

  if (!strength && profile.emphasis.isEmpty) {
    final week = <String, double>{};
    for (final s in plan['sessions']! as List) {
      for (final b in (s as Map)['blocks'] as List) {
        for (final e in (b as Map)['exercises'] as List) {
          for (final (i, m) in ((e as Map)['muscles'] as List).indexed) {
            final w = i == 0 ? kb.primaryWeight : kb.secondaryWeight;
            week['$m'] = (week['$m'] ?? 0) + (e['sets'] as int) * w;
          }
        }
      }
    }
    double of(String m) => week[m] ?? 0;
    double lack(String m) =>
        (kb.weeklyVolumeMinFor(m, profile.goal) ?? 0) - of(m);
    final delts = of('side_delts');
    final big = ['chest', 'back', 'quadriceps']
      ..sort((a, b) => of(a).compareTo(of(b)));
    if (lack(big.first) > 1e-9 && delts > of(big.first) + 1e-9) {
      add('side_delts_first', 'laterali $delts, ${big.first} ${of(big.first)}');
    }
    if (lack('calves') > 1e-9 && delts >= of('calves') + sideDeltsOverCalves) {
      add('calves_behind_delts', 'laterali $delts, polpacci ${of('calves')}');
    }
  }
  return out;
}
