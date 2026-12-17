import '../contract/profile.dart';
import '../kb/knowledge_base.dart';
import '../kb/models.dart';
import 'add_back_off_sets.dart';
import 'add_volume_ramp.dart';
import 'apply_emphasis.dart';
import 'assemble_plan.dart';
import 'assign_loads.dart';
import 'balance_heavy_share.dart';
import 'choose_exercises.dart';
import 'extend_to_duration.dart';
import 'fill_to_minimum.dart';
import 'fit_to_duration.dart';
import 'prescribe.dart';
import 'result.dart';
import 'select_template.dart';
import 'trim_to_cap.dart';

/// Genera il piano per un profilo (JSON del contratto) con la KB data.
/// Pura e deterministica; non lancia per un profilo.
GenerationResult generatePlan(
  Map<String, Object?> profileJson,
  KnowledgeBase kb,
) {
  final read = readProfile(profileJson);
  if (read is ProfileErrors) return InvalidProfile(read.errors);
  return generatePlanForProfile((read as ProfileOk).profile, kb);
}

/// Come [generatePlan] per un profilo già letto.
GenerationResult generatePlanForProfile(Profile profile, KnowledgeBase kb) {
  final template = selectTemplate(profile, kb);
  if (template is Rejected<KbTemplate>) return template.reason;
  final selected = (template as Ok<KbTemplate>).value;

  final chosen = chooseExercises(selected, profile, kb);
  if (chosen is Rejected<List<ChosenSession>>) return chosen.reason;
  final chosenSessions = (chosen as Ok<List<ChosenSession>>).value;

  final prescription = selectPrescription(profile, kb);
  if (prescription is Rejected<KbPrescription>) return prescription.reason;
  final chosenPrescription = (prescription as Ok<KbPrescription>).value;
  final fitted = fitToDuration(chosenSessions, profile, chosenPrescription, kb);
  // Prima le estensioni sul piano di base, poi l'enfasi: le estensioni sono
  // le stesse con e senza enfasi, e l'enfasi fa spazio solo togliendo serie a
  // chi ha margine (`P-EMPHASIS-TRADE`).
  // Per la forza, la quota di serie pesanti (P-STRENGTH-REP-ZONE).
  final balanced = balanceHeavyShare(fitted, chosenPrescription, kb);
  // Per la forza, le serie di back-off delle alzate principali
  // (P-STRENGTH-BACKOFF), prima degli accessori.
  final backedOff = addBackOffSets(balanced, profile, chosenPrescription, kb);
  // Le estensioni garantite (le alzate laterali, P-SIDE-DELTS-FLOOR), poi
  // le altre.
  final filled = fillToMinimum(
    backedOff,
    selected,
    profile,
    chosenPrescription,
    kb,
  );
  final extended = extendToDuration(
    filled,
    selected,
    profile,
    chosenPrescription,
    kb,
  );
  final emphasised = applyEmphasis(
    extended,
    selected,
    profile,
    chosenPrescription,
    kb,
  );
  // La rampa del volume usa il tempo che resta dopo estensioni ed enfasi
  // (P-VOL-RAMP): una serie in più dalla settimana `fromWeek`.
  final withRamp = addVolumeRamp(emphasised, profile, chosenPrescription, kb);

  // Le estensioni che non ci stavano da sole entrano in superset nel tempo
  // che resta dopo l'enfasi e la rampa (P-SUPERSET-FILL).
  final ramped = extendToDuration(
    withRamp,
    selected,
    profile,
    chosenPrescription,
    kb,
    supersetFill: true,
  );

  // Nessun muscolo sopra il tetto del livello (P-VOL-BAND-CAP): conta per chi
  // ha meno di sei mesi, il cui tetto è sotto le serie di alcuni template.
  final capped = trimToCap(ramped, profile, chosenPrescription, kb);

  final prescribed = prescribe(capped, profile, kb);
  if (prescribed is Rejected<List<PrescribedSession>>) return prescribed.reason;
  final sessions = (prescribed as Ok<List<PrescribedSession>>).value;

  final loads = assignLoads(sessions, profile, kb);
  return Generated(
    assemblePlan(
      template: selected,
      profile: profile,
      sessions: sessions,
      loads: loads,
      kb: kb,
    ),
  );
}
