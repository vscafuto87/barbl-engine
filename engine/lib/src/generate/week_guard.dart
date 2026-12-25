import '../contract/profile.dart';
import '../kb/knowledge_base.dart';
import '../kb/models.dart';
import 'choose_exercises.dart';
import 'weekly_volume.dart';

/// Vero se passando da [before] ad [after] la settimana perde qualcosa che non
/// può perdere per una rifinitura (`P-NO-NEW-GAP`):
///
/// - un muscolo grande che era allenato in almeno due sedute resta in una
///   (`P-FREQ-MIN-2`), o i polpacci passano da due sedute a una
///   (`P-CALVES-SPREAD`);
/// - il deltoide posteriore scende tra quelli scoperti (`P-REAR-DELTS`);
/// - un muscolo sotto il suo minimo, quello della fascia o
///   con la forza quello di fondo (`P-VOL-FLOOR`), perde ancora serie. Con
///   [volume] falso questo punto non si guarda: serve a chi toglie serie
///   apposta per darle a un muscolo che ne ha meno.
bool losesGround(
  List<ChosenSession> before,
  List<ChosenSession> after,
  Profile profile,
  KbPrescription prescription,
  KnowledgeBase kb, {
  bool volume = true,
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
      final min =
          least ??
          kb.weeklyVolumeMinFor(m, profile.goal, profile.experience) ??
          0;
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
  final trained = trainedFrom(prescription, kb);
  return largeMuscles(kb).any((m) => onceOnly(m, trained));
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
