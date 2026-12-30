/// Controlli nati dal secondo parere cieco di un coach (48 piani della KB
/// 0.71.0, KB 0.72.0). Le tabelle dei posti sono scritte qui e non lette dalla
/// KB, così un errore di là si vede.
library;

import 'package:barbl_engine/barbl_engine.dart';

import 'plan_judge.dart';

/// Ampiezza minima dell'intervallo di ripetizioni con i manubri: il salto da
/// un manubrio al successivo vale più di una o due ripetizioni.
const int dumbbellRepsSpan = 4;
const int dumbbellFloor = 6;
const int dumbbellFloorBeginner = 8;

/// Deltoide posteriore e laterale: sotto e sopra queste serie frazionarie la
/// settimana si dimentica del posteriore.
const double rearDeltsLow = 3.5;
const double sideDeltsHigh = 7;

/// Minuti liberi e serie di un grande gruppo nella forza.
const int freeMinutes = 20;
const double bigMuscleSets = 8;

/// Famiglie di isolamento con più varianti nella settimana.
const int variedFamiliesMax = 2;

/// Durata da cui i polpacci stanno in almeno due sedute.
const int calvesTwiceFrom = 60;

const Set<String> _floorPulls = {
  'deadlift',
  'sumo_deadlift',
  'deficit_deadlift',
};
const Set<String> _hipThrustStations = {
  'barbell_hip_thrust',
  'barbell_glute_bridge',
  'smith_machine_hip_thrust',
  'machine_hip_thrust',
};
const Set<String> _kickbacks = {
  'cable_triceps_kickback',
  'dumbbell_triceps_kickback',
};

/// Stazioni ai cavi che non sono la colonna regolabile.
const Set<String> _pulldownStation = {
  'lat_pulldown',
  'neutral_grip_pulldown',
  'underhand_lat_pulldown',
  'single_arm_lat_pulldown',
};
const Set<String> _rowStation = {'seated_cable_row', 'elbows_out_cable_row'};

/// Inclinazione della panca; chi non c'è e la usa si siede o si appoggia a
/// qualunque inclinazione.
const Map<String, String> _bench = {
  'barbell_bench_press': 'flat',
  'close_grip_bench_press': 'flat',
  'larsen_press': 'flat',
  'smith_machine_bench_press': 'flat',
  'dumbbell_bench_press': 'flat',
  'neutral_grip_dumbbell_press': 'flat',
  'dumbbell_fly': 'flat',
  'dumbbell_row': 'flat',
  'elbows_out_dumbbell_row': 'flat',
  'dumbbell_pullover': 'flat',
  'dumbbell_leg_curl': 'flat',
  'dumbbell_hip_thrust': 'flat',
  'barbell_hip_thrust': 'flat',
  'smith_machine_hip_thrust': 'flat',
  'barbell_skull_crusher': 'flat',
  'jm_press': 'flat',
  'lying_dumbbell_triceps_extension': 'flat',
  'incline_barbell_bench_press': 'incline',
  'smith_machine_incline_press': 'incline',
  'incline_dumbbell_press': 'incline',
  'incline_dumbbell_fly': 'incline',
  'incline_dumbbell_curl': 'incline',
  'spider_curl': 'incline',
  'dumbbell_preacher_curl': 'incline',
  'chest_supported_dumbbell_row': 'incline',
  'incline_bench_barbell_row': 'incline',
  'incline_bench_rear_delt_fly': 'incline',
  'lying_incline_lateral_raise': 'incline',
  'seated_dumbbell_shoulder_press': 'upright',
  'smith_machine_shoulder_press': 'upright',
  'dumbbell_arnold_press': 'upright',
};

String? _station(KbExercise x) => switch (x.equipment) {
  'cable' when _pulldownStation.contains(x.id) => 'pulldown',
  'cable' when _rowStation.contains(x.id) => 'cable_row',
  'cable' => 'cable',
  'smith_machine' => 'smith',
  'machine' when {'knee_extension', 'knee_flexion'}.contains(x.pattern) =>
    'leg_machines',
  'machine' => x.id,
  'barbell' when x.requires.contains('rack') => 'rack',
  'barbell' => 'barbell',
  _ when x.requires.contains('machines') => x.id,
  _ when x.requires.contains('pull_up_bar') => 'pull_up_bar',
  _ when x.requires.contains('dip_station') => 'dip_station',
  _ => null,
};

/// Vero se [a] e [b] occupano due posti della palestra. [gym]: ci sono altre
/// persone, quindi anche una panca accanto a una stazione è un secondo posto.
bool twoPlaces(KbExercise a, KbExercise b, {required bool gym}) {
  final sa = _station(a), sb = _station(b);
  if (sa != null && sb != null && sa != sb) return true;
  final ba = a.requires.contains('bench'), bb = b.requires.contains('bench');
  if (ba && bb) {
    final x = _bench[a.id], y = _bench[b.id];
    return x != null && y != null && x != y;
  }
  return gym && ((sa != null && !ba && bb) || (sb != null && !bb && ba));
}

const List<String> _days = ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'];

List<Finding> judgeAsSecondCoach(
  Map<String, Object?> plan,
  KnowledgeBase kb,
  Map<String, Object?> profileJson,
) {
  final out = <Finding>[];
  void add(String c, String d) => out.add(Finding(c, d));
  final profile = (readProfile(profileJson) as ProfileOk).profile;
  final beginner = profile.experience == 'under_6_months';
  final veteran = profile.experience == 'over_2_years';
  final strength = profile.goal == 'strength';
  final free = !profile.hasLimitations;
  final gym = {'machines', 'cables'}.any(profile.equipment.contains);
  final barbell = {'barbell', 'rack'}.every(profile.equipment.contains);
  bool can(String id) =>
      kb.exercises[id]!.requires.every(profile.equipment.contains) &&
      !profile.excludedExercises.contains(id);

  final sessions = [
    for (final s in plan['sessions']! as List)
      (
        s: s as Map<String, Object?>,
        row: [
          for (final b in s['blocks']! as List)
            for (final e in (b as Map)['exercises'] as List)
              if ((e as Map)['optional'] != true &&
                  kb.exercises[e['exerciseId']] != null)
                (x: kb.exercises[e['exerciseId']]!, e: e),
        ],
      ),
  ];
  final dayOf = <String, int>{
    for (final d in plan['schedule']! as List)
      '${(d as Map)['sessionId']}': _days.indexOf('${d['day']}'),
  };
  final week = <String, double>{};
  final patternSets = <String, int>{};
  final perFamily = <Set<String>>[];
  final triceps = <String>{};
  final calfDays = <int>[];
  final sideDeltDays = <int>[];
  final floorPull = <String>[], heavyHinge = <String>[];
  var time = 0;

  for (final (:s, :row) in sessions) {
    final sid = '${s['id']}';
    time += s['estimatedDurationMin']! as int;
    for (final b in s['blocks']! as List) {
      final members = [
        for (final e in (b as Map)['exercises'] as List)
          ?kb.exercises[(e as Map)['exerciseId']],
      ];
      for (var i = 1; i < members.length; i++) {
        if (twoPlaces(members[0], members[i], gym: gym)) {
          add(
            'superset_two_places',
            '$sid: ${members[0].id} + ${members[i].id}',
          );
        }
      }
    }
    var legSeen = false, squatSeen = false, calves = false;
    var sideDelts = false;
    for (final (:x, :e) in row) {
      final sets = e['sets']! as int;
      final lo = (e['reps']! as Map)['min'] as int;
      final hi = (e['reps']! as Map)['max'] as int;
      final where = '$sid: ${x.id}';
      for (final (i, m) in (e['muscles']! as List).indexed) {
        week['$m'] =
            (week['$m'] ?? 0) +
            sets * (i == 0 ? kb.primaryWeight : kb.secondaryWeight);
      }
      patternSets[x.pattern] = (patternSets[x.pattern] ?? 0) + sets;
      if (x.pattern == 'calf_raise') calves = true;
      if (x.isIsolation && x.primaryMuscle == 'side_delts') sideDelts = true;
      if (x.pattern == 'elbow_extension') triceps.add(x.id);
      if (x.isIsolation) {
        final f = perFamily
            .where((f) => f.any((id) => kb.sameFamily(id, x.id)))
            .firstOrNull;
        f == null ? perFamily.add({x.id}) : f.add(x.id);
      }
      if (veteran && free && x.id == 'goblet_squat') {
        if (barbell || gym) {
          add('goblet_after_two_years', '$where con il bilanciere');
        } else if (!legSeen) {
          add('goblet_after_two_years', '$where prima di un unilaterale');
        }
      }
      if (x.pattern == 'squat' || x.pattern == 'lunge') legSeen = true;
      if (_floorPulls.contains(x.id)) {
        floorPull.add(sid);
        if (!strength && squatSeen) add('deadlift_after_squat', where);
      }
      if (x.pattern == 'squat' && x.heavyCompound) squatSeen = true;
      if (strength &&
          x.pattern == 'hinge' &&
          !_floorPulls.contains(x.id) &&
          x.equipment != 'dumbbell' &&
          hi <= 6 &&
          sets >= 3) {
        heavyHinge.add(sid);
      }
      if (_hipThrustStations.contains(x.id) &&
          !x.id.startsWith('barbell') &&
          ((e['restSeconds'] as int? ?? 90) < 90 || e['warmup'] != true)) {
        add('hip_thrust_station', '$where ${e['restSeconds']} s');
      }
      if (x.id == 'dumbbell_hip_thrust' &&
          free &&
          gym &&
          _hipThrustStations.any(can)) {
        add('hip_thrust_dumbbell', where);
      }
      if (beginner && x.isCompound && lo < dumbbellFloor) {
        add('beginner_reps_low', '$where $lo-$hi');
      }
      if (x.isCompound && x.equipment == 'dumbbell') {
        final floor = beginner && !strength
            ? dumbbellFloorBeginner
            : dumbbellFloor;
        if (lo < floor || hi - lo < dumbbellRepsSpan) {
          add('dumbbell_reps', '$where $lo-$hi');
        }
      }
      if (hi <= 5) {
        final alternatives = e['alternatives'];
        if (alternatives is List && alternatives.isNotEmpty) {
          final head = kb.exercises[(alternatives.first as Map)['exerciseId']];
          if (head?.equipment == 'dumbbell') {
            add('swap_light_first', '$where → ${head!.id}');
          }
        }
      }
    }
    if (calves && dayOf[sid] != null) calfDays.add(dayOf[sid]!);
    if (sideDelts && dayOf[sid] != null) sideDeltDays.add(dayOf[sid]!);
  }
  double of(String m) => week[m] ?? 0;

  calfDays.sort();
  final close = [
    for (var i = 1; i < calfDays.length; i++)
      if (calfDays[i] - calfDays[i - 1] == 1) calfDays[i],
  ];
  if (close.isNotEmpty || calfDays.length > 3) {
    add(
      'calves_spread',
      '${calfDays.length} sedute, ${close.length} consecutive',
    );
  }
  sideDeltDays.sort();
  final backToBack = [
    for (var i = 1; i < sideDeltDays.length; i++)
      if (sideDeltDays[i] - sideDeltDays[i - 1] == 1)
        '${_days[sideDeltDays[i - 1]]}-${_days[sideDeltDays[i]]}',
  ];
  if (backToBack.isNotEmpty) {
    add('side_delts_spread', backToBack.join(', '));
  }
  if (profile.sessionDurationMin >= calvesTwiceFrom && calfDays.length < 2) {
    add('calves_once', '${calfDays.length} sedute');
  }
  final varied = perFamily.where((f) => f.length > 1).length;
  if (!beginner && varied > variedFamiliesMax) {
    add(
      'variants_not_repeated',
      '$varied famiglie: ${perFamily.where((f) => f.length > 1).map((f) => f.join('/')).join(', ')}',
    );
  }
  if (triceps.isNotEmpty && triceps.every(_kickbacks.contains)) {
    add('kickback_only', triceps.join(', '));
  }
  if (profile.emphasis.isEmpty) {
    if (of('rear_delts') <= rearDeltsLow && of('side_delts') >= sideDeltsHigh) {
      add(
        'rear_delts_forgotten',
        'posteriori ${of('rear_delts')}, laterali ${of('side_delts')}',
      );
    }
    if (!strength &&
        week.entries.every(
          (m) => m.key == 'glutes' || m.value < of('glutes'),
        )) {
      add('glutes_highest', '${of('glutes')} serie');
    }
  }
  if (strength) {
    for (final a in heavyHinge) {
      for (final b in floorPull) {
        final gap = (dayOf[b]! - dayOf[a]! + 7) % 7;
        if (a != b && gap > 0 && gap <= 2) {
          add('hinge_before_deadlift', '$a → $b, $gap giorni');
        }
      }
    }
    if (free) {
      if (barbell && floorPull.isEmpty) add('strength_no_deadlift', 'mai');
      final press = patternSets['vertical_push'] ?? 0;
      final bench = patternSets['horizontal_push'] ?? 0;
      if (bench < press) {
        add('bench_behind_press', 'panca $bench, sopra $press');
      }
      final idle = profile.sessionDurationMin * sessions.length - time;
      final low = [
        for (final m in ['chest', 'back', 'quadriceps', 'hamstrings'])
          if (of(m) < bigMuscleSets) m,
      ];
      if (idle >= freeMinutes * sessions.length && low.isNotEmpty) {
        add('strength_time_unused', '$idle min liberi, sotto 8: $low');
      }
      if (barbell &&
          press > 0 &&
          !sessions.any((s) => s.row.any((o) => o.x.id == 'military_press'))) {
        add('strength_press_light', 'nessun military press');
      }
    }
  }
  return out;
}
