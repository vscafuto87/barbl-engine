# Avanzati: più volume nello stesso tempo — piano di implementazione

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** sedute del livello avanzato con superset di multiarticolari antagonisti e una serie in più su alcuni esercizi dalla settimana 3, nella stessa durata; contratto 3.5, KB 0.52.0, app allineata.

**Architecture:** l'app definisce il contratto 3.5 (`parameters.volumeRamp`, `Exercise.rampSets`) e una funzione unica che dà le serie di un esercizio in una settimana. Il motore stima la durata sulla settimana più lunga, assegna `rampSets` con un passo dopo enfasi ed estensioni, e i template avanzati mettono in superset due complementari antagonisti. L'app aggiorna il pacchetto della KB.

**Tech Stack:** Dart puro (`barbl-engine/engine`, `barbl/packages/progression`), Flutter (`barbl`), KB YAML con validatore Python.

**Spec:** `docs/superpowers/specs/2026-12-13-avanzati-volume-design.md` (barbl-engine).

## Global Constraints

- Ordine dei rilasci: PR app «contratto 3.5» (Task 1–2) → PR motore «KB 0.52.0» (Task 3–6) → PR app «bundle 0.52.0» (Task 7). Ogni PR si unisce con test locali verdi (Actions esaurite: scriverlo nella PR).
- Rami: `claude/project-thread-iikpyl` in entrambi i repository.
- Nessun numero di dominio nel codice: `fromWeek` (3), ruoli ammessi alla rampa (`accessory`, `secondary`), serie in più (1) e recupero dei superset di multiarticolari (120 s) stanno nella KB.
- Senza `parameters.volumeRamp` nel piano, `rampSets` si ignora e tutto è come prima; piani 3.0–3.4 si leggono come prima.
- Piani di principianti e intermedi identici a prima (stesso JSON a parità di seme, salvo `schemaVersion` e motivazioni nuove inutilizzate).
- `main` mai in superset; nessun superset tra due esercizi dei pattern `squat`, `hinge`, `lunge`.
- Commit e testi in italiano; nomi del codice in inglese; testi utente in ARB o nelle `rationales`.

## Review Focus

1. Settimana di scarico: le serie sono quelle dello scarico calcolate su `sets` (senza `rampSets`) — test in Task 1.
2. Superset con voci di serie diverse dopo la rampa (una voce con `rampSets`, l'altra no): i giri seguono l'esercizio con più serie, come oggi — test in Task 2 (layout) e Task 5 (durata).
3. Sostituisci «per il mesociclo» conserva `rampSets` dello slot — test in Task 2.
4. «Stanco» nelle settimane 3–4: si applica alle serie della settimana (con la rampa) — test in Task 2.
5. Un muscolo vicino al tetto: la rampa non lo porta oltre `bandMax` contando le serie della settimana 4 — test in Task 5.

---

### Task 1: contratto 3.5 in `packages/progression` (barbl)

**Files:**
- Modify: `docs/contratto/plan.schema.json`, `docs/contratto/README.md`
- Create: `packages/progression/lib/src/parameters/volume_ramp_params.dart`
- Modify: `packages/progression/lib/src/parameters/parameters.dart`, `packages/progression/lib/src/plan/exercise.dart`, `packages/progression/lib/src/plan/plan.dart` (`supportedSchemaVersion` '3.5', `readableSchemaVersions` + '3.5')
- Create: `packages/progression/lib/src/plan/sets_in_week.dart` (export dalla libreria)
- Test: `packages/progression/test/plan/sets_in_week_test.dart`, casi in `plan_schema_test.dart`

**Interfaces — Produces:**
- `class VolumeRampParams { int fromWeek; String ruleId; bool provisional; fromJson/toJson }` (`fromWeek < 1` → `JsonReader.fail`).
- `Parameters.volumeRamp` (`VolumeRampParams?`).
- `Exercise.rampSets` (`int?`, scritto in `toJson` solo se non nullo; `< 1` rifiutato).
- `int exerciseSetsInWeek({required Plan plan, required Exercise exercise, required int weekNumber})`: scarico → `deloadSets(plannedSets: exercise.sets, ...)`; settimana di carico con `weekNumber >= volumeRamp.fromWeek` e `volumeRamp != null` → `sets + (rampSets ?? 0)`; altrimenti `sets`. Settimana sconosciuta = carico.
- `plannedWeekSets` usa `exerciseSetsInWeek`.

- [ ] Step 1: test `sets_in_week_test.dart`: piano 3.5 con `volumeRamp.fromWeek` 3, esercizio `sets: 2, rampSets: 1` → settimana 1: 2, 2: 2, 3: 3, 4: 3, 5 (scarico): `deloadSets(2)`; senza gruppo → sempre 2; `plannedWeekSets` di una seduta in settimana 3 somma le serie con la rampa.
- [ ] Step 2: test di schema: piano 3.5 letto e riscritto uguale; `rampSets: 0` rifiutato; `fromWeek: 0` rifiutato; piano 3.4 ancora leggibile.
- [ ] Step 3: eseguire, vedere fallire: `cd packages/progression && dart test test/plan/sets_in_week_test.dart`.
- [ ] Step 4: implementare modelli, schema JSON (`rampSets` integer minimum 1; `volumeRamp` con `fromWeek` integer minimum 1, `ruleId`, `provisional`, `additionalProperties: false` come gli altri gruppi), voce del README («Contratto 3.5»).
- [ ] Step 5: `cd packages/progression && dart test` verde.
- [ ] Step 6: commit «Contratto 3.5: serie in più dalla settimana di volumeRamp».

### Task 2: l'app usa le serie della settimana (barbl)

**Files:**
- Modify: `lib/data/workout/proposals.dart` (`proposeExercise`: `sets` = `exerciseSetsInWeek` per la settimana della proposta, prima di Stanco e regola 8), `packages/progression/lib/src/volume/planned_weekly_sets.dart` (serie previste per settimana), `lib/data/plan/cycle_training_stats.dart`, `packages/progression/lib/src/plan/substitution.dart` (conserva `rampSets`), `lib/features/session/state/why_content.dart` (`whyExerciseRefs`: `volumeRamp.ruleId` di livello `session` passa come `EMPHASIS`), `docs/architettura.md` (sezione «Volume che sale nel mesociclo»), `docs/decisioni.md` (riga del 13/12).
- Test: `test/data/workout/proposals_test.dart` (gruppo «volume ramp»), `packages/progression/test/volume/planned_weekly_sets_test.dart`, `packages/progression/test/plan/substitution_test.dart`, `test/features/session/why_content_test.dart`, `test/features/session/layout_test.dart`.

**Interfaces — Consumes:** `exerciseSetsInWeek`, `Exercise.rampSets`, `Parameters.volumeRamp` (Task 1). Ogni lettura di `exercise.sets` che indica le serie *previste di una settimana* passa da `exerciseSetsInWeek`; quelle che leggono serie *registrate* no (cercare con `grep -rn "\.sets\b"` e decidere caso per caso).

- [ ] Step 1: test: in settimana 3 la proposta di un esercizio con `rampSets: 1` ha `sets` +1, in settimana 2 no, in scarico come prima; con «Stanco» in settimana 3 il fattore si applica alle serie con la rampa; la regola 8 proiettata conta le serie con la rampa; un superset con una sola voce con `rampSets` ha giri = serie della voce più lunga; `planWithLastingSubstitution` conserva `rampSets`; `whyExerciseRefs` include `VOL-RAMP`.
- [ ] Step 2: vederli fallire (`flutter test <file>` e `dart test` nel pacchetto).
- [ ] Step 3: implementare.
- [ ] Step 4: `flutter analyze`, `flutter test --exclude-tags golden`, `cd packages/progression && dart test` verdi.
- [ ] Step 5: commit; PR «Contratto 3.5: serie in più nelle settimane dure» su barbl con la verifica locale scritta; unire.

### Task 3: contratto e modelli nel motore (barbl-engine)

**Files:**
- Modify: `kb/contract/plan.schema.json` e `kb/contract/SOURCE.md` (copia dall'app al commit di merge del Task 2)
- Modify: `kb/schema/` (schema delle prescrizioni: `rampRoles` lista di ruoli, `rampSets` intero ≥ 1, `compoundSupersetRestSeconds` intero; schema del gruppo `volumeRamp`)
- Modify: `engine/lib/src/kb/models.dart` (`KbPrescription.rampRoles`, `rampSets`, `compoundSupersetRestSeconds`, tutti facoltativi), `engine/lib/src/kb/knowledge_base.dart` (`volumeRampFromWeek` letto dal gruppo `volumeRamp`), `engine/lib/src/generate/choose_exercises.dart` (`ChosenSlot.rampSets` `int?`, conservato da `withSets`), `session_time.dart` (`sessionMinutes` conta `sets + rampSets`; recupero del superset = `compoundSupersetRestSeconds` se il blocco ha uno slot `secondary` e il valore c'è), `prescribe.dart` (stesso recupero nel blocco), `weekly_volume.dart` (parametro `includeRamp`, predefinito falso), `assemble_plan.dart` (`_planSchemaVersion` '3.5'; scrive `rampSets` e la regola `VOL-RAMP` nell'esercizio), `plan_parameters.dart` (scrive il gruppo `volumeRamp` solo se la prescrizione ha `rampRoles`)
- Test: `engine/test/generate/session_time_test.dart`, `weekly_volume_test.dart`, `assemble_plan_test.dart`, `engine/test/contract/` (piano generato valido contro lo schema 3.5)

**Interfaces — Produces:** `ChosenSlot.withRampSets(int)`; `weeklyVolume(..., {bool includeRamp = false})`; `KbPrescription.rampRoles` (`Set<String>`), `.rampSets` (`int?`), `.compoundSupersetRestSeconds` (`int?`).

- [ ] Step 1: test: una seduta con uno slot `rampSets: 1` dura di più di `setsDuration+riposo` di una serie; superset con `secondary` usa `compoundSupersetRestSeconds`; `weeklyVolume(includeRamp: true)` conta le serie in più; il piano scritto ha `rampSets` e `schemaVersion` 3.5 e passa lo schema.
- [ ] Step 2: fallire, implementare, `cd engine && dart test` verde.
- [ ] Step 3: commit «Motore: contratto 3.5 e stima della durata con la rampa».

### Task 4: dati della KB 0.52.0 (barbl-engine)

**Files:**
- Create: `kb/parameters/volumeRamp.yaml` (`fromWeek: 3`, `ruleId: VOL-RAMP`, `provisional: true`, principi `P-VOL-RAMP`, `P-RIR-SEQUENCE`), `kb/principles/volume/p-vol-ramp.yaml`, `kb/principles/structure/p-superset-compound.yaml`, `kb/sources/enes-2024-set-progression.yaml` (tier 3, `access: abstract_only`, PubMed 37796222), `kb/rationales/VOL-RAMP.yaml` (livello `session`, senza valori; it: «Nelle settimane più dure del mesociclo, prima dello scarico, questo esercizio fa una serie in più: il volume sale insieme all'impegno.»; en equivalente)
- Modify: `kb/prescriptions/advanced_muscle_gain.yaml` e `advanced_strength.yaml` (`rampRoles: [accessory, secondary]`, `rampSets: 1`, `compoundSupersetRestSeconds: 120`; principi nuovi), `kb/templates/advanced_upper_lower_4d.yaml`, `advanced_full_body_3d.yaml`, `advanced_ul_ppl_5d.yaml` (nelle sedute con spinte e tirate un blocco `superset` con due slot `secondary` antagonisti: tirata orizzontale con spinta verticale, oppure spinta orizzontale/inclinata con tirata; mai `main`, mai pattern di gambe pesanti; `askLoad` dello slot resta), `kb/conflicts.yaml` (nota sul conflitto con `P-SUPERSET-ANTAGONIST`, che finora riguardava solo isolamenti, se serve), `kb/VERSION` 0.52.0, `CHANGELOG.md`
- Test: `python3 kb/tools/validate.py`; `dart test` (caricamento del pacchetto)

- [ ] Step 1: scrivere i file; `python3 kb/tools/validate.py` senza errori.
- [ ] Step 2: controllo del validatore (o test del motore) che rifiuta un superset con uno slot `main` o con due pattern tra `squat`, `hinge`, `lunge`; test che fallisce prima, passa dopo.
- [ ] Step 3: commit «KB 0.52.0: superset di multiarticolari e volume che sale (dati)».

### Task 5: passo della rampa e doppioni (barbl-engine)

**Files:**
- Create: `engine/lib/src/generate/add_volume_ramp.dart`
- Modify: `engine/lib/src/generate/generate_plan.dart` (dopo `applyEmphasis`, prima di `prescribe`), `choose_exercises.dart` (doppioni)
- Test: `engine/test/generate/add_volume_ramp_test.dart`, casi in `choose_exercises_test.dart`

**Interfaces — Produces:** `List<ChosenSession> addVolumeRamp(List<ChosenSession> sessions, Profile profile, KbPrescription prescription, KnowledgeBase kb)`.

Algoritmo (deterministico): se la prescrizione non ha `rampRoles`, restituisce le sedute. Altrimenti candidati = slot con ruolo in `rampRoles` e `countsTowardDuration`; ordinati per distanza dal tetto del muscolo primario (`cap − weeklyVolume(includeRamp: true)[muscolo]`, decrescente), poi per ordine di seduta e posizione. Per ciascuno: `withRampSets(prescription.rampSets)` se la seduta resta entro `sessionDurationMin` (`sessionMinutes`) e nessun muscolo dell'esercizio supera il tetto contando le serie in più; altrimenti si salta. I muscoli in `excludedMuscles` non bloccano per tetto ma non hanno priorità (vanno in coda).

Doppioni: nella scelta di uno slot con ruolo multiarticolare (`compoundRoles`), un candidato già scelto in un altro slot multiarticolare della settimana si salta finché ne resta un altro (estensione di `pickFresh`, `P-WEEK-VARIATION`).

- [ ] Step 1: test: (a) 4 giorni da 60 avanzato → almeno 4 esercizi con `rampSets`, ogni seduta ≤ 60; (b) un muscolo a 19,5 serie con tetto 20 non riceve la rampa su un esercizio che lo ha primario; (c) profilo intermedio → nessun `rampSets`; (d) lo stacco rumeno non compare in due slot multiarticolari della settimana nel 4 giorni avanzato (semi 0–30).
- [ ] Step 2: fallire, implementare, `dart test` verde.
- [ ] Step 3: commit «Motore: serie in più dalla settimana 3 e nessun multiarticolare ripetuto».

### Task 6: casi d'oro, eval e misure (barbl-engine)

**Files:**
- Modify: `kb/golden/09-advanced-4d-60min-muscle.yaml` e gli altri casi avanzati (volumi minimi aggiornati alle misure nuove; controlli nuovi: `rampSetsAtLeast`, durata con la rampa entro il profilo, nessun superset con `main`), `engine/lib/src/bundle/eval_runner.dart` (le chiavi nuove), `README`/docs del motore se elencano le chiavi del golden
- Test: `cd engine && dart run bin/barbl_engine.dart eval --kb ../kb`

- [ ] Step 1: misurare prima/dopo i volumi frazionari (settimana 1 e settimana 4) dei profili avanzati 3d-90, 4d-60, 4d-75, 5d-60, 6d-60 e di un intermedio 4d-60 (che non deve cambiare); salvare la tabella per la PR.
- [ ] Step 2: aggiornare golden ed eval; `eval` verde, `dart test` verde, `python3 kb/tools/validate.py` verde.
- [ ] Step 3: commit; PR «KB 0.52.0: sedute avanzate più dense» con la tabella e la verifica locale; unire; tag v0.52.0 se possibile.

### Task 7: pacchetto 0.52.0 nell'app (barbl)

**Files:**
- Run: `dart run tool/update_engine.dart <sha del merge del Task 6>` (aggiorna `assets/engine/kb-bundle.json`, `ENGINE_REF`, `pubspec.yaml`)
- Modify: `test/data/plan/engine_bundle_test.dart` (versione), `test/app/advanced_plan_flow_test.dart` (in settimana 3 un esercizio con `rampSets` ha una riga in più nella Seduta e nell'anteprima; `schemaVersion` 3.5), `docs/architettura.md` (sezione «Motore con la KB 0.52.0» e ref del motore), `docs/decisioni.md`
- Test: `flutter analyze`, `flutter test --exclude-tags golden`, `cd packages/progression && dart test`

- [ ] Step 1: aggiornare il pacchetto; test del flusso che fallisce prima dell'adeguamento.
- [ ] Step 2: verifica completa verde.
- [ ] Step 3: commit; PR «App con la KB 0.52.0»; unire. Aggiornare la memoria del progetto (`avanzati-volume`).
