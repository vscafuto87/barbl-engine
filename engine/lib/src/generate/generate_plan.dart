import '../contract/profile.dart';
import '../kb/knowledge_base.dart';
import '../kb/models.dart';
import 'add_back_off_sets.dart';
import 'add_lat_work.dart';
import 'add_press_angle.dart';
import 'add_vertical_pull.dart';
import 'add_volume_ramp.dart';
import 'apply_emphasis.dart';
import 'assemble_plan.dart';
import 'assign_loads.dart';
import 'balance_heavy_share.dart';
import 'balance_pulls.dart';
import 'choose_exercises.dart';
import 'cover_floor.dart';
import 'even_supersets.dart';
import 'extend_to_duration.dart';
import 'fill_to_minimum.dart';
import 'fit_to_duration.dart';
import 'prescribe.dart';
import 'raise_to_band.dart';
import 'share_isolation.dart';
import 'spread_days.dart';
import 'spread_isolations.dart';
import 'repeat_variants.dart';
import 'result.dart';
import 'select_template.dart';
import 'settle_lifts.dart';
import 'trim_session.dart';
import 'trim_to_cap.dart';
import 'vary_compounds.dart';
import 'yield_sets.dart';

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
  // Prima con i recuperi di sempre; se un muscolo resta sotto il minimo della
  // fascia, con quelli corti, che valgono solo se così ne manca meno
  // (P-REST-SHORT). La scelta è sul piano senza enfasi: è la stessa con e senza.
  final usual = _Builder(
    profile,
    selected,
    chosenPrescription,
    chosenSessions,
    kb,
  );
  var builder = usual;
  final short = chosenPrescription.withShortRest();
  if (short != null) {
    final missing = bandShortfall(usual.base, profile, chosenPrescription, kb);
    if (missing > 0) {
      final quick = _Builder(profile, selected, short, chosenSessions, kb);
      // Prima chi lascia meno muscoli senza nessuna serie, poi chi ne lascia di
      // meno alla fascia.
      final idle = untrained(usual.base, chosenPrescription, kb);
      final still = untrained(quick.base, short, kb);
      if (still < idle ||
          still == idle &&
              bandShortfall(quick.base, profile, short, kb) + 1e-9 < missing) {
        builder = quick;
      }
    }
  }
  final capped = builder.withEmphasis();

  final p = builder.chosenPrescription;
  // Una spinta inclinata quando ce ne sono due o più (P-CHEST-ANGLES).
  var week = addPressAngle(capped, profile, p, kb);
  // Nessun multiarticolare due volte se ce n'è uno libero (P-WEEK-VARIATION).
  week = varyCompounds(week, selected, profile, p, kb);
  // I superset nello stesso posto della palestra (P-SUPERSET-NEARBY).
  week = bringTogether(week, selected, profile, p, kb);
  // La tirata dall'alto in almeno due sedute (P-VERTICAL-PULL-TWICE).
  week = addVerticalPull(week, profile, p, kb);
  // Le varianti quasi uguali tornano nella settimana (P-ISOLATION-REPEAT): se
  // così se ne va la sola spinta inclinata, ne torna una.
  week = addPressAngle(repeatVariants(week, profile, p, kb), profile, p, kb);
  // Le alzate laterali mai in due giorni di fila (P-SIDE-DELTS-SPREAD).
  week = spreadDays(week, selected, profile, p, kb);
  // Due isolamenti per lo stesso muscolo non stanno vicini
  // (P-ISOLATION-SPREAD).
  week = spreadIsolations(week, profile, p, kb);

  final prescribed = prescribe(
    week,
    profile,
    kb,
    short: identical(builder, usual) ? null : short,
  );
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

/// I passi dopo la scelta degli esercizi, con una prescrizione: [base] è il
/// piano senza enfasi, [withEmphasis] quello del profilo.
class _Builder {
  _Builder(
    this.profile,
    this.selected,
    this.chosenPrescription,
    this.chosenSessions,
    this.kb,
  );

  final Profile profile;
  final KbTemplate selected;
  final KbPrescription chosenPrescription;
  final List<ChosenSession> chosenSessions;
  final KnowledgeBase kb;

  late final List<ChosenSession> extended = _extended();
  late final List<ChosenSession> base = complete(
    extended,
    profile.withEmphasis(const []),
  );

  List<ChosenSession> withEmphasis() => profile.emphasis.isEmpty
      ? base
      : emphasiseWithoutLoss(
          extended: extended,
          base: base,
          complete: (s) => complete(s, profile),
          template: selected,
          profile: profile,
          prescription: chosenPrescription,
          kb: kb,
        );

  List<ChosenSession> _extended() {
    // Prima il tetto di serie che caricano la schiena (P-AXIAL-SESSION-CAP).
    final fitted = fitToDuration(
      trimAxial(chosenSessions, chosenPrescription, kb),
      profile,
      chosenPrescription,
      kb,
    );
    // Prima le estensioni sul piano di base, poi l'enfasi: le estensioni sono
    // le stesse con e senza enfasi, e l'enfasi fa spazio solo togliendo serie a
    // chi ha margine (`P-EMPHASIS-TRADE`).
    // Per la forza, la quota di serie pesanti (P-STRENGTH-REP-ZONE).
    List<ChosenSession> balance(List<ChosenSession> sessions) =>
        balanceHeavyShare(sessions, chosenPrescription, kb, profile.goal);
    // Le serie di back-off delle alzate principali (P-STRENGTH-BACKOFF), prima
    // degli accessori: due giri, perché le serie pesanti fanno crescere anche i
    // muscoli piccoli e un isolamento può diventare di troppo.
    List<ChosenSession> backOff(List<ChosenSession> sessions) =>
        addBackOffSets(sessions, profile, chosenPrescription, kb);
    // Togliere un isolamento da un superset lascia l'altro con il suo recupero
    // intero: se così la seduta supera la durata, si accorcia di nuovo.
    final backedOff = fitToDuration(
      backOff(balance(backOff(balance(fitted)))),
      profile,
      chosenPrescription,
      kb,
    );
    // Le estensioni garantite (le alzate laterali, P-SIDE-DELTS-FLOOR), poi
    // le altre.
    final filled = fillToMinimum(
      backedOff,
      selected,
      profile,
      chosenPrescription,
      kb,
    );
    return extendToDuration(filled, selected, profile, chosenPrescription, kb);
  }

  // La rampa del volume usa il tempo che resta dopo estensioni ed enfasi
  // (P-VOL-RAMP): una serie in più dalla settimana `fromWeek`. Poi le
  // estensioni che non ci stavano da sole entrano in superset
  // (P-SUPERSET-FILL). Prima della rampa e alla fine, una serie in più agli
  // esercizi dei muscoli ancora sotto il minimo (P-VOL-RAISE). Infine nessun
  // muscolo sopra il tetto del livello (P-VOL-BAND-CAP): conta dove il tetto è
  // sotto le serie di alcuni template.
  List<ChosenSession> complete(List<ChosenSession> from, Profile p) {
    var start = from;
    if (chosenPrescription.backOffSets?.secondaryMaxSets != null) {
      // Per la forza: gli altri multiarticolari pesanti crescono nel tempo
      // che resta e fanno posto a qualche complementare (P-STRENGTH-TIME).
      start = extendToDuration(
        addBackOffSets(from, p, chosenPrescription, kb, secondary: true),
        selected,
        p,
        chosenPrescription,
        kb,
      );
    }
    final raised = raiseToBand(start, p, chosenPrescription, kb);
    // I muscoli fuori dalla fascia (trapezi, avambracci, adduttori) entrano solo
    // adesso, nel tempo che gli altri non hanno usato.
    final minor = extendToDuration(
      raised,
      selected,
      p,
      chosenPrescription,
      kb,
      minorOnly: true,
    );
    final ramped = addVolumeRamp(minor, p, chosenPrescription, kb);
    final paired = extendToDuration(
      ramped,
      selected,
      p,
      chosenPrescription,
      kb,
      supersetFill: true,
    );
    final full = raiseToBand(
      paired,
      p,
      chosenPrescription,
      kb,
      pairToFit: true,
    );
    // Con poco tempo nessun muscolo resta trascurato (P-VOL-FLOOR).
    final floored = coverFloor(full, selected, p, chosenPrescription, kb);
    // Il tempo che avanza dopo il minimo di fondo torna ai muscoli sotto la
    // fascia, prima dei muscoli piccoli che non ne hanno una (P-TIME-TRIM).
    // Poi i deltoidi laterali cedono ai muscoli grandi rimasti sotto di loro
    // (P-SMALL-YIELD).
    final covered = yieldSets(
      raiseToBand(floored, p, chosenPrescription, kb),
      p,
      chosenPrescription,
      kb,
    );
    // I muscoli fuori dalla fascia che aspettavano i muscoli grandi.
    final rest = extendToDuration(
      covered,
      selected,
      p,
      chosenPrescription,
      kb,
      minorOnly: true,
      leftover: true,
    );
    // Almeno una serie diretta per le braccia (P-ARMS-DIRECT).
    final armed = coverFloor(
      rest,
      selected,
      p,
      chosenPrescription,
      kb,
      bare: true,
    );
    // Una delle alzate laterali diventa un'apertura posteriore (P-REAR-DELTS)
    // prima di contare le serie di chi comincia: il taglio vede i deltoidi
    // laterali come resteranno.
    final shared = p.experience == experienceBeginner
        ? shareIsolation(armed, p, chosenPrescription, kb, selected)
        : armed;
    // Chi comincia si ferma prima del tempo che ha (P-NOVICE-SESSION), qui e
    // alla fine.
    final capped = trimSessions(
      trimToCap(shared, p, chosenPrescription, kb),
      p,
      chosenPrescription,
      kb,
    );
    // Senza tempo per la rampa, la rampa viene dalle serie che ci sono.
    final deferred = deferToRamp(capped, p, chosenPrescription, kb);
    // Le tirate stanno dietro alle spinte (P-PUSH-PULL).
    final even = balancePulls(deferred, p, chosenPrescription, kb);
    final restored = chosenPrescription.backOffSets?.secondaryMaxSets == null
        ? even
        : restoreAccessorySets(even, p, chosenPrescription, kb);
    // Una delle alzate laterali diventa un'apertura posteriore (P-REAR-DELTS).
    final highest = trimHighest(
      shareIsolation(restored, p, chosenPrescription, kb, selected),
      p,
      chosenPrescription,
      kb,
    );
    // Un pullover senza tirate dall'alto (P-LAT-WITHOUT-PULLDOWN): qui, così vale
    // con e senza enfasi e il confronto tra i due piani lo vede. Poi nessun
    // superset con due serie di differenza (P-SUPERSET-TRIM).
    var evened = addLatWork(
      trimSessions(highest, p, chosenPrescription, kb),
      p,
      chosenPrescription,
      kb,
    );
    // Il pullover prende il posto di un rematore, e il deltoide posteriore può
    // restare solo adesso senza lavoro (P-REAR-DELTS). Gli scambi liberano tempo
    // o lasciano un muscolo sotto il minimo: le serie che ci stanno tornano
    // (P-VOL-RAISE), nei limiti di chi comincia. Due giri, perché le serie nuove
    // possono andare proprio alle alzate laterali.
    for (var pass = 0; pass < 2; pass++) {
      evened = trimSessions(
        raiseToBand(
          evenSupersets(
            shareIsolation(evened, p, chosenPrescription, kb, selected),
            p,
            chosenPrescription,
            kb,
          ),
          p,
          chosenPrescription,
          kb,
        ),
        p,
        chosenPrescription,
        kb,
      );
    }
    // La forza, riletta tutta insieme (P-STRENGTH-SETTLE).
    return deferLightLifts(
      settleLifts(evened, selected, p, chosenPrescription, kb),
      p,
      chosenPrescription,
      kb,
    );
  }
}
