/// Giudice dei piani: legge un piano generato come lo leggerebbe un coach e
/// conta i difetti per criterio. Ogni criterio cita il principio della KB da
/// cui viene; le soglie vengono dalla KB (`parameters/belowBand` e i suoi
/// `engineConstraints`) o, dove la KB non ha un numero, sono scritte qui con
/// il principio accanto. Vedi `docs/giudice-dei-piani.md`.
library;

import 'package:barbl_engine/barbl_engine.dart';

/// Un difetto trovato in un piano.
class Finding {
  const Finding(this.criterion, this.detail);

  /// Identificativo del criterio (chiave di [criteria]).
  final String criterion;

  /// Dove e perché, in poche parole.
  final String detail;

  @override
  String toString() => '$criterion: $detail';
}

/// Criteri del giudice, con il principio da cui vengono.
const Map<String, String> criteria = {
  'volume_below_band':
      'P-VOL-MIN-10: un muscolo della fascia sotto il minimo nella settimana 1 '
      '(massa ed entrambi)',
  'volume_over_cap':
      'P-VOL-BAND-CAP: un muscolo sopra il tetto della fascia nella settimana '
      'più carica',
  'session_volume_over':
      'P-VOL-SESSION-CAP: più serie frazionarie di quante ne rendono in una '
      'sola seduta per lo stesso muscolo (massa ed entrambi)',
  'frequency_below_2':
      'P-FREQ-MIN-2: un grande gruppo muscolare allenato in meno di due sedute',
  'pattern_missing':
      'P-PATTERNS: la settimana non ha spinta e tirata orizzontali e verticali, '
      'uno squat o affondo e uno stacco',
  'isolation_before_compound':
      'P-EXERCISE-ORDER: un isolamento prima di un multiarticolare che allena '
      'lo stesso muscolo come primario',
  'lower_back_to_back':
      'P-RECOVERY-48H: lo stesso muscolo della parte bassa allenato con molte '
      'serie in due giorni di fila',
  'duplicate_in_week':
      'P-WEEK-VARIATION: lo stesso esercizio in due sedute della settimana '
      '(fuori dagli slot di forza)',
};

/// Grandi gruppi muscolari per la frequenza (`P-FREQ-MIN-2`): quelli che i
/// template allenano come primari in più sedute.
const Set<String> majorMuscles = {
  'chest',
  'back',
  'quadriceps',
  'hamstrings',
  'glutes',
};

/// Muscoli della parte bassa per il recupero di 48-72 ore (`P-RECOVERY-48H`).
const Set<String> lowerMuscles = {'quadriceps', 'hamstrings', 'glutes'};

/// Serie frazionarie che contano come «allenato in quella seduta» per la
/// frequenza: tre serie da secondario (uno squat per i glutei) o due da
/// primario. Scelta
/// di lettura del giudice, non una regola del motore.
const double frequencyMinSets = 1.5;

/// Serie frazionarie oltre le quali un muscolo della parte bassa si considera
/// «allenato con molte serie» in una seduta per il recupero: un esercizio da
/// 3 serie come primario. Scelta di lettura del giudice.
const double recoveryHeavySets = 3;

/// Serie frazionarie per muscolo in una seduta oltre le quali le serie in più
/// non danno più un vantaggio rilevabile per l'ipertrofia (`P-VOL-SESSION-CAP`,
/// Remmert 2025: circa 11). Se la KB lo porta in `belowBand.engineConstraints.
/// sessionMaxPerMuscle` vale quello.
const double sessionCapFallback = 11;

/// Coppie di pattern che coprono la settimana (`P-PATTERNS`): basta uno dei
/// pattern di ogni gruppo.
const Map<String, Set<String>> requiredPatterns = {
  'squat_or_lunge': {'squat', 'lunge'},
  'hinge': {'hinge'},
  'horizontal_push': {'horizontal_push'},
  'horizontal_pull': {'horizontal_pull'},
  'vertical_push': {'vertical_push'},
  'vertical_pull': {'vertical_pull'},
};

const List<String> _week = ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'];

/// Giudica [plan], generato per una palestra con [equipment] (valori del
/// profilo) e il livello [experience]. Gli esercizi chiave (`askLoad`) e i
/// piani di forza non contano tra i doppioni: tengono lo stesso esercizio di
/// proposito (`P-STRENGTH-SPECIFICITY`).
List<Finding> judgePlan(
  Map<String, Object?> plan,
  KnowledgeBase kb, {
  required Set<String> equipment,
  required String experience,
}) {
  final findings = <Finding>[];
  final goal = plan['goal'] as String;
  bool feasible(KbExercise x) =>
      equipment.containsAll(x.requires) &&
      !(experience == 'under_6_months' && x.technicalDemandHigh);
  final hypertrophy = goal != 'strength';
  final params = plan['parameters']! as Map<String, Object?>;
  final band = params['belowBand'] as Map<String, Object?>?;
  final excluded = {
    for (final m in (band?['excludedMuscles'] as List?) ?? const []) '$m',
  };
  final bandMax = (band?['bandMax'] as num?)?.toDouble();
  final rampFrom = ((params['volumeRamp'] as Map?)?['fromWeek'] as num?);
  final sessionCap = _sessionCap(kb);

  final sessions = [
    for (final s in plan['sessions']! as List) s as Map<String, Object?>,
  ];
  final byId = {for (final s in sessions) s['id'] as String: s};

  // Volume settimanale (settimana 1 e settimana più carica con la rampa).
  final week1 = <String, double>{};
  final peak = <String, double>{};
  final perSession = <String, Map<String, double>>{};
  final patterns = <String>{};
  final seen = <String, String>{};
  final used = <String>{};
  final duplicates = <(String, String, String)>[];
  for (final s in sessions) {
    final sid = s['id'] as String;
    final vol = perSession[sid] = <String, double>{};
    final ordered = <Map<String, Object?>>[];
    for (final b in s['blocks']! as List) {
      for (final e in (b as Map)['exercises']! as List) {
        ordered.add(e as Map<String, Object?>);
      }
    }
    for (final e in ordered) {
      final id = e['exerciseId'] as String;
      final sets = (e['sets'] as num).toDouble();
      final ramp = rampFrom == null ? 0.0 : ((e['rampSets'] as num?) ?? 0);
      final muscles = [for (final m in e['muscles']! as List) '$m'];
      for (var i = 0; i < muscles.length; i++) {
        final w = i == 0 ? kb.primaryWeight : kb.secondaryWeight;
        week1[muscles[i]] = (week1[muscles[i]] ?? 0) + sets * w;
        peak[muscles[i]] = (peak[muscles[i]] ?? 0) + (sets + ramp) * w;
        vol[muscles[i]] = (vol[muscles[i]] ?? 0) + sets * w;
      }
      final ex = kb.exercises[id];
      if (ex != null) patterns.add(ex.pattern);
      used.add(id);
      if (e['optional'] != true) {
        final prev = seen[id];
        if (prev != null &&
            prev != sid &&
            hypertrophy &&
            e['askLoad'] != true) {
          duplicates.add((id, prev, sid));
        }
        seen[id] ??= sid;
      }
    }

    // Ordine: un isolamento prima di un multiarticolare con lo stesso primario.
    for (var i = 0; i < ordered.length; i++) {
      final a = kb.exercises[ordered[i]['exerciseId']];
      if (a == null || a.mechanics != 'isolation') continue;
      for (var j = i + 1; j < ordered.length; j++) {
        final b = kb.exercises[ordered[j]['exerciseId']];
        if (b == null || b.mechanics != 'compound') continue;
        if (b.primaryMuscle == a.primaryMuscle) {
          findings.add(
            Finding(
              'isolation_before_compound',
              '$sid: ${a.id} prima di ${b.id}',
            ),
          );
        }
      }
    }

    if (hypertrophy) {
      for (final m in vol.entries) {
        if (excluded.contains(m.key)) continue;
        if (m.value > sessionCap + 1e-9) {
          findings.add(
            Finding(
              'session_volume_over',
              '$sid: ${m.key} ${_fmt(m.value)} > ${_fmt(sessionCap)}',
            ),
          );
        }
      }
    }
  }

  if (hypertrophy) {
    // Anche i muscoli che il piano non allena affatto (zero serie).
    final bandMuscles = week1.keys.toSet()
      ..addAll([for (final e in kb.exercises.values) e.primaryMuscle]);
    for (final m in bandMuscles) {
      if (excluded.contains(m)) continue;
      final min = kb.weeklyVolumeMinFor(m, goal);
      final v = week1[m] ?? 0;
      if (min != null && v + 1e-9 < min) {
        findings.add(
          Finding('volume_below_band', '$m ${_fmt(v)} < ${_fmt(min)}'),
        );
      }
    }
  }
  if (bandMax != null) {
    for (final m in peak.entries) {
      if (m.value > bandMax + 1e-9) {
        findings.add(
          Finding(
            'volume_over_cap',
            '${m.key} ${_fmt(m.value)} > ${_fmt(bandMax)}',
          ),
        );
      }
    }
  }

  for (final m in majorMuscles) {
    final n = perSession.values
        .where((v) => (v[m] ?? 0) >= frequencyMinSets - 1e-9)
        .length;
    if (n < 2) findings.add(Finding('frequency_below_2', '$m in $n sedute'));
  }

  // Un doppione conta solo se c'era un sostituto fattibile non usato.
  for (final (id, a, b) in duplicates) {
    final ex = kb.exercises[id];
    final fresh = [
      for (final s in ex?.substitutes ?? const <String>[])
        if (kb.exercises[s] case final x?)
          if (!used.contains(s) &&
              feasible(x) &&
              x.pattern == ex!.pattern &&
              x.primaryMuscle == ex.primaryMuscle)
            s,
    ];
    if (fresh.isNotEmpty) {
      findings.add(
        Finding('duplicate_in_week', '$id in $a e $b (libero: ${fresh.first})'),
      );
    }
  }

  for (final req in requiredPatterns.entries) {
    final possible = kb.exercises.values.any(
      (x) => req.value.contains(x.pattern) && feasible(x),
    );
    if (possible && patterns.intersection(req.value).isEmpty) {
      findings.add(Finding('pattern_missing', req.key));
    }
  }

  // Recupero: giorni consecutivi del calendario (la settimana si ripete).
  final byDay = <int, String>{};
  for (final d in plan['schedule']! as List) {
    final m = d as Map;
    byDay[_week.indexOf(m['day'] as String)] = m['sessionId'] as String;
  }
  for (final e in byDay.entries) {
    final next = byDay[(e.key + 1) % 7];
    if (next == null || byId[next] == null) continue;
    final a = perSession[e.value]!;
    final b = perSession[next]!;
    for (final m in lowerMuscles) {
      if ((a[m] ?? 0) >= recoveryHeavySets &&
          (b[m] ?? 0) >= recoveryHeavySets) {
        findings.add(
          Finding(
            'lower_back_to_back',
            '$m: ${_week[e.key]} ${e.value} (${_fmt(a[m]!)}) e '
                '${_week[(e.key + 1) % 7]} $next (${_fmt(b[m]!)})',
          ),
        );
      }
    }
  }
  return findings;
}

double _sessionCap(KnowledgeBase kb) {
  final v =
      kb.parameterGroups['belowBand']?.engineConstraints['sessionMaxPerMuscle'];
  return v is num ? v.toDouble() : sessionCapFallback;
}

String _fmt(double v) =>
    v == v.roundToDouble() ? '${v.toInt()}' : v.toStringAsFixed(1);
