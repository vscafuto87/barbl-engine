import 'dart:convert';

import '../contract/profile.dart';
import '../kb/knowledge_base.dart';
import '../kb/models.dart';
import '../version.dart';
import 'assign_loads.dart';
import 'choose_exercises.dart' show stressesProtectedArea;
import 'plan_parameters.dart';
import 'prescribe.dart';
import 'session_time.dart';
import 'rationales.dart';
import 'result.dart';

// Costanti di formato del contratto del piano.
/// Ogni piano ha i gruppi `loadGuard` e `layoff` e le `spareSets` delle sedute
/// (contratto 3.10); `assisted` è del contratto 3.11, che contiene tutte le
/// versioni precedenti.
const String _planSchemaVersion = '3.11';

/// Motivazione del mesociclo per obiettivo (`P-GENERAL-FITNESS`, `P-FAT-LOSS`):
/// i valori di `goal` del contratto 3.7 e la motivazione che ciascuno cita.
const Map<String, String> _goalRuleIds = {
  'general_fitness': 'GENERAL-FITNESS',
  'fat_loss': 'FAT-LOSS',
};

/// Gruppo dei parametri e valore di `progression` della progressione lineare
/// dei principianti (regola 24 dell'app).
const String _linearGroup = 'linearProgression';
const String _linearProgression = 'linear';
const String _bodyweightEquipment = 'bodyweight';
const String _trialRuleId = 'TRIAL-LOAD';

// Motivazioni del livello avanzato (identificativi della KB).
const String _supersetRuleId = 'ADV-SUPERSET';
const String _advancedMesocycleRuleId = 'ADV-MESOCYCLE';
const Map<String, String> _lastSetRuleIds = {
  lastSetFailure: 'ADV-FAILURE-LAST-SET',
  lastSetDropSet: 'ADV-DROP-SET',
  lastSetMyoReps: 'ADV-MYO-REPS',
  lastSetLengthenedPartials: 'ADV-PARTIALS',
};
final Set<String> _onlyWhenCited = {
  emphasisRuleId,
  emphasisAtCapRuleId,
  extensionRuleId,
  supersetFillRuleId,
  restShortRuleId,
  _supersetRuleId,
  _advancedMesocycleRuleId,
  ..._goalRuleIds.values,
  ..._lastSetRuleIds.values,
};
const List<String> _weekDays = [
  'mon',
  'tue',
  'wed',
  'thu',
  'fri',
  'sat',
  'sun',
];

/// Il calendario del piano. Senza `weekdays` nel profilo vale quello
/// predefinito del template. Con i giorni scelti le sedute del template, nel
/// loro ordine di settimana, vanno ai giorni scelti, anch'essi in ordine di
/// settimana: la prima seduta al primo giorno, e così via. I giorni non
/// cambiano quali sedute ci sono né la loro prescrizione.
List<Map<String, Object?>> _schedule(KbTemplate template, Profile profile) {
  final sessionIds = [
    for (final day in _weekDays)
      if (template.defaultSchedule.containsKey(day))
        template.defaultSchedule[day]!,
  ];
  final days =
      profile.weekdays.isNotEmpty &&
          profile.weekdays.length == sessionIds.length
      ? profile.weekdays
      : [
          for (final day in _weekDays)
            if (template.defaultSchedule.containsKey(day)) day,
        ];
  return [
    for (var i = 0; i < sessionIds.length; i++)
      {'day': days[i], 'sessionId': sessionIds[i]},
  ];
}

/// Le alternative di [ex] per «Sostituisci»: i suoi sostituti nell'ordine
/// della KB, solo se eseguibili con l'attrezzatura del profilo e non già
/// presenti nella stessa seduta. Il carico non si converte (nessun rapporto
/// tra esercizi ha ancora una fonte): `manual`, scelto dall'utente in seduta.
///
/// Con [withoutHeavy] i multiarticolari pesanti (`heavyCompound`) restano
/// fuori: il contratto non permette all'app di togliere `lastSet` o di
/// aggiungere `rirFloor` dopo una sostituzione. Per lo stesso motivo, con una
/// tecnica [lastSet] restano solo le alternative che la ricevono uguale
/// ([lastSetFor]: niente esercizi `noFailure`, drop set e myo-reps solo sugli
/// isolamenti). E restano solo quelle che si possono fare alle ripetizioni dello
/// slot, [repsMin]-[repsMax] ([fitsReps]), perché l'app le conserva: lo stacco da
/// terra non prende il posto di uno stacco rumeno a 8-12. Senza sostituti
/// eseguibili valgono quelli di [_fallbackAlternatives].
List<Map<String, Object?>> _alternatives(
  KbExercise ex,
  Set<String> inSession,
  Profile profile,
  KnowledgeBase kb, {
  required int repsMin,
  required int repsMax,
  bool withoutHeavy = false,
  String? lastSet,
}) {
  bool canReplace(KbExercise alt) {
    if (alt.id == ex.id || inSession.contains(alt.id)) return false;
    if (!alt.requires.every(profile.equipment.contains)) return false;
    // Mai un esercizio escluso dal profilo (`P-EXCLUDED-EXERCISE`).
    if (profile.excludedExercises.contains(alt.id)) return false;
    if (withoutHeavy && alt.heavyCompound) return false;
    if (!fitsReps(alt, repsMin, repsMax)) return false;
    // Con una tecnica, l'alternativa deve riceverla uguale: il contratto non
    // permette all'app di cambiare `lastSet` dopo una sostituzione.
    return lastSet == null || lastSetFor(lastSet, alt, profile) == lastSet;
  }

  final listed = [
    for (final id in ex.substitutes)
      if (kb.exercises[id] case final alt?)
        if (canReplace(alt)) alt,
  ];
  final close = [
    for (final alt in listed)
      if (alt.primaryMuscle == ex.primaryMuscle || alt.pattern == ex.pattern)
        alt,
  ];
  // Prima di un sostituto per un altro muscolo, o di sole riserve senza carico
  // regolabile (`P-LOAD-REGULATED`), un esercizio qualsiasi della KB per lo
  // stesso (`P-SWAP-FALLBACK`).
  final same = [
    ...close,
    if (close.every((alt) => alt.loadFallback))
      for (final alt in _fallbackAlternatives(ex, profile, kb, canReplace))
        if (!close.contains(alt)) alt,
  ];
  final usable = same.isNotEmpty ? same : listed;
  // Con zone protette, le alternative che le caricano restano solo se non ce
  // n'è un'altra (`P-PROTECT-AREA`).
  final gentle = [
    for (final alt in usable)
      if (!stressesProtectedArea(alt, profile)) alt,
  ];
  final offered = gentle.isNotEmpty ? gentle : usable;
  return [
    // Le riserve senza carico regolabile restano, ma in fondo; per un'alzata
    // a poche ripetizioni prima di loro i manubri (`P-SWAP-HEAVY`).
    for (final alt in [
      ...offered.where((a) => !a.loadFallback && !_tooLight(a, repsMax, kb)),
      ...offered.where((a) => !a.loadFallback && _tooLight(a, repsMax, kb)),
      ...offered.where((a) => a.loadFallback),
    ])
      {
        'exerciseId': alt.id,
        'name': {'it': alt.nameIt, 'en': alt.nameEn},
        'equipment': alt.equipment,
        'muscles': [alt.primaryMuscle, ...alt.secondaryMuscles],
        if (alt.stepKg != null) 'stepKg': alt.stepKg,
        if (alt.barKg != null) 'barKg': alt.barKg,
        if (alt.assisted) 'assisted': true,
        'initialLoad': {'kg': null, 'source': LoadSource.manual.json},
      },
  ];
}

/// Vero se [alt] si fa con i manubri e lo slot ha al più `swapHeavyRepsMax`
/// ripetizioni (`parameters/sessionFill`, `P-SWAP-HEAVY`): il manubrio non regge
/// un intervallo così basso.
bool _tooLight(KbExercise alt, int repsMax, KnowledgeBase kb) =>
    alt.equipment == 'dumbbell' && repsMax <= (kb.swapHeavyRepsMax ?? 0);

/// Quando nessun sostituto dichiarato si può fare (pochi attrezzi, molti
/// esclusi), gli esercizi della KB per lo stesso muscolo primario:
/// prima lo stesso schema di movimento, poi lo stesso tipo (isolamento o
/// multiarticolare), poi gli altri (`P-SWAP-FALLBACK`). Le riserve senza carico
/// (`loadFallback`) solo se non c'è altro; per chi comincia gli esercizi
/// impegnativi restano fuori.
List<KbExercise> _fallbackAlternatives(
  KbExercise ex,
  Profile profile,
  KnowledgeBase kb,
  bool Function(KbExercise) canReplace,
) {
  final all = [
    for (final alt in kb.exercises.values)
      if (alt.primaryMuscle == ex.primaryMuscle &&
          !(alt.technicalDemandHigh &&
              profile.experience == experienceBeginner) &&
          canReplace(alt))
        alt,
  ];
  final loaded = all.where((a) => !a.loadFallback).toList();
  final same = loaded.isNotEmpty ? loaded : all;
  final samePattern = [
    for (final alt in same)
      if (alt.pattern == ex.pattern) alt,
  ];
  final most = kb.swapFallbackMax;
  return [
    ...samePattern,
    for (final alt in same)
      if (alt.pattern != ex.pattern && alt.mechanics == ex.mechanics) alt,
    for (final alt in same)
      if (alt.pattern != ex.pattern && alt.mechanics != ex.mechanics) alt,
  ].take(most).toList();
}

Map<String, Object?> _exercise(
  PrescribedExercise pe,
  LoadAssignment loads,
  List<String> everyExerciseRules,
  KnowledgeBase kb,
  Set<String> inSession,
  Profile profile, {
  required bool advancedSuperset,
  required int? rirFloor,
}) {
  final ex = pe.exercise;
  if (!kb.exercises.containsKey(ex.id)) {
    throw StateError('planned exercise ${ex.id} is not in the KB');
  }
  final load = loads.of(pe);
  final rules = [...everyExerciseRules];
  if (load.source == LoadSource.trialSet && !rules.contains(_trialRuleId)) {
    rules.add(_trialRuleId);
  }
  if (pe.fromEmphasis && !rules.contains(emphasisRuleId)) {
    rules.add(emphasisRuleId);
  }
  // «Aggiungo questo esercizio nel tempo che resta» non sta accanto a «non c'è
  // posto per un esercizio in più»: vale la risposta alla scelta della persona.
  final noRoom =
      pe.ruleIds.contains(emphasisSetsRuleId) ||
      pe.ruleIds.contains(emphasisNoRoomRuleId);
  if (pe.fromExtension && !noRoom && !rules.contains(extensionRuleId)) {
    rules.add(extensionRuleId);
  }
  for (final rule in pe.ruleIds) {
    if (!rules.contains(rule)) rules.add(rule);
  }
  // Le motivazioni delle tecniche si citano solo se la KB le ha.
  final lastSetRule = _lastSetRuleIds[pe.lastSet];
  if (lastSetRule != null &&
      _hasRationale(kb, lastSetRule) &&
      !rules.contains(lastSetRule)) {
    rules.add(lastSetRule);
  }
  // Il superset aggiunto per il tempo ha già la sua motivazione, che dice le
  // stesse cose.
  if (advancedSuperset &&
      !rules.contains(supersetFillRuleId) &&
      _hasRationale(kb, _supersetRuleId) &&
      !rules.contains(_supersetRuleId)) {
    rules.add(_supersetRuleId);
  }
  // La rampa del volume cita la regola del gruppo `volumeRamp`.
  final rampRule = kb.parameterGroups[volumeRampGroup]?.ruleId;
  if (pe.rampSets != null && rampRule != null && !rules.contains(rampRule)) {
    rules.add(rampRule);
  }
  // Progressione lineare (`P-LINEAR-NOVICE`): i multiarticolari con carico
  // esterno di chi ha meno di sei mesi.
  final linearRule = kb.parameterGroups[_linearGroup]?.ruleId;
  final linear =
      linearRule != null &&
      profile.experience == experienceBeginner &&
      ex.isCompound &&
      ex.equipment != _bodyweightEquipment;
  if (linear && !rules.contains(linearRule)) rules.add(linearRule);
  final floor = ex.heavyCompound ? rirFloor : null;
  return {
    'exerciseId': ex.id,
    'name': {'it': ex.nameIt, 'en': ex.nameEn},
    'equipment': ex.equipment,
    'muscles': [ex.primaryMuscle, ...ex.secondaryMuscles],
    'sets': pe.sets,
    if (pe.rampSets != null) 'rampSets': pe.rampSets,
    'reps': {'min': pe.repsMin, 'max': pe.repsMax},
    'rirFollowsMesocycle': pe.rirFollowsMesocycle,
    'restSeconds': pe.restSeconds,
    'warmup': pe.warmup,
    'initialLoad': {'kg': load.kg, 'source': load.source.json},
    if (ex.stepKg != null) 'stepKg': ex.stepKg,
    if (ex.barKg != null) 'barKg': ex.barKg,
    if (ex.assisted) 'assisted': true,
    'rules': rules,
    if (pe.askLoad) 'askLoad': true,
    if (pe.optional) 'optional': true,
    if (pe.lastSet != null) 'lastSet': pe.lastSet,
    'rirFloor': ?floor,
    if (linear) 'progression': _linearProgression,
    ..._withAlternatives(
      _alternatives(
        ex,
        inSession,
        profile,
        kb,
        repsMin: pe.repsMin,
        repsMax: pe.repsMax,
        // Un esercizio con una tecnica, o senza il RIR minimo in un piano che
        // lo applica, non si sostituisce con un multiarticolare pesante: la
        // tecnica o la mancanza del minimo passerebbero all'alternativa. Un
        // esercizio pesante tiene tutte le alternative (il minimo resta sullo
        // slot: prudente).
        withoutHeavy:
            !ex.heavyCompound && (pe.lastSet != null || rirFloor != null),
        lastSet: pe.lastSet,
      ),
    ),
  };
}

Map<String, Object?> _withAlternatives(List<Map<String, Object?>> list) =>
    list.isEmpty ? const {} : {'alternatives': list};

Map<String, Object?> _block(
  PrescribedBlock block,
  LoadAssignment loads,
  List<String> rules,
  KnowledgeBase kb,
  Set<String> inSession,
  Profile profile, {
  required bool advancedTemplate,
  required int? rirFloor,
}) {
  final isSuperset = block.type == 'superset';
  return {
    'type': block.type,
    if (isSuperset && block.label != null) 'label': block.label,
    if (isSuperset) 'restSeconds': block.restSeconds,
    'exercises': [
      for (final pe in block.exercises)
        _exercise(
          pe,
          loads,
          rules,
          kb,
          inSession,
          profile,
          advancedSuperset: advancedTemplate && isSuperset,
          rirFloor: rirFloor,
        ),
    ],
  };
}

/// Quante serie in più stanno nella durata scelta (`P-SPARE-SETS`): i secondi
/// che restano divisi per il tempo medio di una serie della seduta, recupero
/// compreso. Null senza la stima per esercizio.
int? _spareSets(PrescribedSession s, Profile profile, KnowledgeBase kb) {
  final selected = selectPrescription(profile, kb);
  if (selected is! Ok<KbPrescription>) return null;
  final model = selected.value.perExercise;
  if (model == null) return null;
  var sets = 0;
  var seconds = 0;
  for (final b in s.blocks) {
    for (final e in b.exercises) {
      if (e.optional) continue;
      sets += e.sets;
      seconds +=
          e.sets *
          (model.executionSeconds(
                e.repsMin,
                e.repsMax,
                perSide: e.exercise.perSide,
              ) +
              (e.restSeconds ?? b.restSeconds ?? 0));
    }
  }
  final left =
      (profile.sessionDurationMin - s.estimatedDurationMin) * secondsPerMinute;
  return left <= 0 || seconds == 0 ? 0 : left * sets ~/ seconds;
}

/// Passi 5 e 6: compone il piano del contratto e ne controlla la coerenza.
/// I controlli lanciano [StateError]: segnalano un errore della KB o del
/// motore, non un problema del profilo.
Map<String, Object?> assemblePlan({
  required KbTemplate template,
  required Profile profile,
  required List<PrescribedSession> sessions,
  required LoadAssignment loads,
  required KnowledgeBase kb,
}) {
  final everyExerciseRules = [
    for (final r in kb.rationales)
      if (r.everyExercise) r.ruleId,
  ]..sort();
  // Template dichiarato per un livello di esperienza (il livello avanzato):
  // i suoi superset citano `ADV-SUPERSET`.
  final advancedTemplate = template.experience.isNotEmpty;
  // RIR minimo dei multiarticolari pesanti: solo per l'esperienza che lo ha
  // nella KB (`minRirHeavyCompoundByExperience`), cioè chi segue il mesociclo
  // avanzato con il RIR che scende a 0.
  final rirFloor = heavyCompoundRirFloor(kb, profile);
  final sessionsJson = <Map<String, Object?>>[
    for (final s in sessions)
      {
        'id': s.id,
        'name': s.nameIt,
        'focus': s.focus,
        'estimatedDurationMin': s.estimatedDurationMin,
        'spareSets': ?_spareSets(s, profile, kb),
        'blocks': [
          for (final b in s.blocks)
            _block(
              b,
              loads,
              everyExerciseRules,
              kb,
              {
                for (final bb in s.blocks)
                  for (final e in bb.exercises) e.exercise.id,
              },
              profile,
              advancedTemplate: advancedTemplate,
              rirFloor: rirFloor,
            ),
        ],
      },
  ];
  // Le motivazioni dell'enfasi e delle estensioni entrano solo nei piani che
  // le usano, così un piano senza enfasi né estensioni resta identico a quello
  // di una KB che non le ha.
  final cited = _citedRules(sessionsJson);
  // La motivazione del mesociclo avanzato entra con le settimane per
  // esperienza (`weeksByExperience`), non citata da un esercizio.
  final mesocycleGroup = kb.parameterGroups['mesocycle'];
  if (mesocycleGroup != null &&
      experienceWeeks(mesocycleGroup, profile) != null) {
    cited.add(_advancedMesocycleRuleId);
  }
  final goalRuleId = _goalRuleIds[profile.goal];
  if (goalRuleId != null) cited.add(goalRuleId);
  // Volume che si adatta e scarico anticipato: le motivazioni entrano con i
  // loro gruppi, per chi si allena da almeno sei mesi.
  final adaptive = _hasAdaptive(profile, kb);
  if (adaptive) {
    for (final g in adaptiveGroups) {
      final ruleId = kb.parameterGroups[g]?.ruleId;
      if (ruleId != null) cited.add(ruleId);
    }
  }
  // Anche le regole dei ruoli (il finisher dell'addome) entrano solo se un
  // esercizio le cita.
  final onlyWhenCited = {
    ..._onlyWhenCited,
    for (final p in kb.prescriptions)
      for (final role in p.roles.values) ...role.ruleIds,
    ?kb.parameterGroups[volumeRampGroup]?.ruleId,
    ?kb.parameterGroups[_linearGroup]?.ruleId,
    for (final g in adaptiveGroups) ?kb.parameterGroups[g]?.ruleId,
  };
  final rationales = [
    for (final r in buildRationales(kb))
      if (!onlyWhenCited.contains(r['ruleId']) || cited.contains(r['ruleId']))
        r,
  ];

  final hasLastSet = [
    for (final s in sessionsJson)
      for (final b in s['blocks']! as List<Object?>)
        ...(b! as Map<String, Object?>)['exercises']! as List<Object?>,
  ].any((e) => (e! as Map<String, Object?>).containsKey('lastSet'));
  final plan = <String, Object?>{
    'schemaVersion': _planSchemaVersion,
    'id': '${template.id}-${profile.gymType}',
    'generatedBy': {
      'engine': 'barbl-engine $engineVersion',
      'rulesVersion': kb.rulesVersion,
    },
    'goal': profile.goal,
    'split': template.split,
    'mesocycle': buildMesocycle(kb, profile),
    'schedule': _schedule(template, profile),
    'sessions': sessionsJson,
    'rationales': rationales,
    'parameters': buildParameters(
      kb,
      withTechniques: hasLastSet,
      withRamp: _hasRamp(profile, kb),
      withAdaptive: adaptive,
      profile: profile,
    ),
  };

  _checkRules(plan, rationales);
  return plan;
}

/// Vero se la prescrizione del profilo ha dei ruoli con la rampa del volume.
bool _hasRamp(Profile profile, KnowledgeBase kb) {
  final selected = selectPrescription(profile, kb);
  return selected is Ok<KbPrescription> && selected.value.rampRoles.isNotEmpty;
}

/// Vero se il piano ha il volume che si adatta e lo scarico anticipato: chi
/// si allena da almeno sei mesi, con i gruppi nella KB.
bool _hasAdaptive(Profile profile, KnowledgeBase kb) =>
    profile.experience != experienceBeginner &&
    adaptiveGroups.every(kb.parameterGroups.containsKey);

bool _hasRationale(KnowledgeBase kb, String ruleId) =>
    kb.rationales.any((r) => r.ruleId == ruleId && r.inPlan);

/// Regole citate dagli esercizi delle sedute.
Set<String> _citedRules(List<Map<String, Object?>> sessions) => {
  for (final s in sessions)
    for (final b in s['blocks']! as List<Object?>)
      for (final e
          in (b! as Map<String, Object?>)['exercises']! as List<Object?>)
        for (final r in (e! as Map<String, Object?>)['rules']! as List<Object?>)
          r! as String,
};

/// Ogni regola citata da un esercizio ha la sua motivazione nel piano.
void _checkRules(
  Map<String, Object?> plan,
  List<Map<String, Object?>> rationales,
) {
  final known = {for (final r in rationales) r['ruleId']! as String};
  final sessions = plan['sessions']! as List<Object?>;
  for (final s in sessions) {
    final blocks = (s! as Map<String, Object?>)['blocks']! as List<Object?>;
    for (final b in blocks) {
      final exercises =
          (b! as Map<String, Object?>)['exercises']! as List<Object?>;
      for (final e in exercises) {
        final map = e! as Map<String, Object?>;
        for (final rule in map['rules']! as List<Object?>) {
          if (!known.contains(rule)) {
            throw StateError(
              'rule $rule of exercise ${map['exerciseId']} has no rationale',
            );
          }
        }
      }
    }
  }
  // Il piano deve poter diventare JSON.
  jsonEncode(plan);
}
