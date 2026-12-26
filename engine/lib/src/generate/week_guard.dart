import '../contract/profile.dart';
import '../kb/knowledge_base.dart';
import '../kb/models.dart';
import 'balance_heavy_share.dart';
import 'balance_pulls.dart';
import 'choose_exercises.dart';
import 'weekly_volume.dart';

/// Vero se passando da [before] ad [after] la settimana perde qualcosa che non
/// può perdere per una rifinitura (`P-NO-NEW-GAP`):
///
/// - un muscolo grande che era allenato in almeno due sedute resta in una
///   (`P-FREQ-MIN-2`), o i polpacci passano da due sedute a una
///   (`P-CALVES-SPREAD`);
/// - il deltoide posteriore scende tra quelli scoperti (`P-REAR-DELTS`);
/// - le spinte staccano le tirate, un muscolo di `neverHighest` diventa il
///   primo o, con la forza, le serie pesanti scendono sotto la loro quota;
/// - un muscolo piccolo di `yieldSets` supera, o supera di più, un grande che
///   sta sotto il suo minimo (`P-SMALL-YIELD`);
/// - un muscolo sotto il suo minimo, quello della fascia o
///   con la forza quello di fondo (`P-VOL-FLOOR`), perde ancora serie. Con
///   [volume] falso questo punto non si guarda: serve a chi toglie serie
///   apposta per darle a un muscolo che ne ha meno.
///
/// Con [missedHeavyShare] una quota di serie pesanti che [before] mancava già
/// può scendere ancora; una quota rispettata non si perde mai.
bool losesGround(
  List<ChosenSession> before,
  List<ChosenSession> after,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb, {
  bool volume = true,
  bool missedHeavyShare = false,
}) {
  final was = weeklyVolume(before, prescription, kb);
  final now = weeklyVolume(after, prescription, kb);
  double had(String m) => was[m] ?? 0;
  double has(String m) => now[m] ?? 0;
  bool onceOnly(String m, double least) =>
      sessionsTraining(before, m, least, prescription, kb) >= 2 &&
      sessionsTraining(after, m, least, prescription, kb) < 2;
  if (volume) {
    final least = profile.goal == _goalStrength ? kb.weeklyVolumeFloor : null;
    // Con la forza conta il minimo di fondo dei soli muscoli grandi.
    for (final m in least == null ? was.keys : largeMuscles(kb)) {
      if (has(m) >= had(m) - _tiny) continue;
      if (kb.volumeExcludedMuscles.contains(m)) continue;
      final min = least ?? kb.weeklyVolumeMinFor(m, profile.goal) ?? 0;
      if (has(m) < min - _tiny) return true;
    }
  }
  // Le due regole di scambio dicono quando il muscolo che riceve è scoperto:
  // con troppe poche serie, o con una sola seduta.
  for (final rule in kb.shareIsolation) {
    final m = rule.to;
    if (rule.toMaxSessions == null) {
      if (has(m) < had(m) - _tiny &&
          has(m) <= rule.toAtMost + _tiny &&
          has(rule.from) >= rule.fromAtLeast - _tiny) {
        return true;
      }
    } else if (onceOnly(m, _tiny)) {
      return true;
    }
  }
  // Le spinte non staccano le tirate (`P-PUSH-PULL`) e un muscolo che lavora
  // già di riflesso non diventa quello con più serie (`P-GLUTES-CAP`).
  final pulls = kb.pushPull;
  if (pulls != null &&
      pushesLead(after, pulls, prescription, kb) &&
      !pushesLead(before, pulls, prescription, kb)) {
    return true;
  }
  if (profile.goal != _goalStrength) {
    if (_smallLead(now, profile, kb) > _smallLead(was, profile, kb) + _tiny) {
      return true;
    }
    for (final m in kb.neverHighestMuscles) {
      bool highest(Map<String, double> v) =>
          v.entries.every((e) => e.key == m || e.value < (v[m] ?? 0));
      if (highest(now) && !highest(was)) return true;
    }
  }
  // Con la forza le serie pesanti non scendono sotto la loro quota
  // (`P-STRENGTH-REP-ZONE`).
  final share = prescription.heavySetShare;
  if (share != null) {
    final x = heavySets(before, prescription, share.repsMax);
    final y = heavySets(after, prescription, share.repsMax);
    final missed = x.heavy < share.minShare * x.total;
    if (!(missed && missedHeavyShare) &&
        y.heavy < share.minShare * y.total &&
        y.heavy * x.total < x.heavy * y.total) {
      return true;
    }
  }
  final trained = trainedFrom(prescription, kb);
  return largeMuscles(kb).any((m) => onceOnly(m, trained));
}

/// Di quante serie un muscolo piccolo di `yieldSets` supera un grande che sta
/// sotto il suo minimo, al massimo; 0 se non succede. Chi ha l'enfasi non conta.
double _smallLead(
  Map<String, double> volume,
  Profile profile,
  KnowledgeBase kb,
) {
  final rule = kb.yieldSets;
  if (rule == null) return 0;
  final spared = {
    for (final id in profile.emphasis) ...?kb.emphases[id]?.muscles,
  };
  var lead = 0.0;
  for (final large in rule.to) {
    final has = volume[large] ?? 0;
    if (has >= (kb.weeklyVolumeMinFor(large, profile.goal) ?? 0) - _tiny) {
      continue;
    }
    for (final small in rule.from) {
      if (spared.contains(small)) continue;
      final by = (volume[small] ?? 0) - has;
      if (by > lead) lead = by;
    }
  }
  return lead;
}

/// Serie frazionarie da cui una seduta allena un muscolo: quante gliene dà un
/// complementare intero che lo ha da secondario (uno squat per i glutei).
double trainedFrom(KbPrescription prescription, KnowledgeBase kb) =>
    (prescription.roles[_roleSecondary]?.sets ??
        prescription.minSetsPerExercise ??
        0) *
    kb.secondaryWeight;

/// Muscoli grandi: quelli che il taglio per la durata protegge, senza i
/// deltoidi laterali, che cedono per regola (`shareIsolation`).
Set<String> largeMuscles(KnowledgeBase kb) => kb.trimProtectedMuscles
    .difference({for (final r in kb.shareIsolation) r.from});

/// Sedute di [week] che danno a [muscle] almeno [least] serie frazionarie.
int sessionsTraining(
  List<ChosenSession> week,
  String muscle,
  double least,
  KbPrescription prescription,
  KnowledgeBase kb,
) => week
    .where(
      (s) =>
          (sessionVolume(s.blocks, prescription, kb)[muscle] ?? 0) >=
          least - _tiny,
    )
    .length;

const String _goalStrength = 'strength';
const String _roleSecondary = 'secondary';
const double _tiny = 1e-9;
