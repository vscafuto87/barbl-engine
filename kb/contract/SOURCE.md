# Origine degli schemi del contratto

Copia di `docs/contratto/plan.schema.json` e `docs/contratto/profile.schema.json` dal repository `vscafuto87/barbl`, commit `1d1eddc` (merge della pull request #56, 5 novembre 2026). Rispetto alla copia precedente (commit `42c090d`) cambia solo il profilo: `variantSeed` facoltativo e `schemaVersion` `1.3`. Il piano è invariato.

Dalla KB 0.21.0 lo schema del profilo ha anche `pull_up_bar` e `dip_station` in `gym.equipment`: la stessa modifica entra nell'app con la pull request che aggiorna il pacchetto alla 0.21.0.

Non si modificano qui. Quando il contratto cambia nell'app, si ricopiano e si aggiorna questo file. Il validatore li usa per controllare che `parameters/` abbia tutti i campi richiesti dal piano e che i valori di `equipment` e `split` esistano.

Dalla KB 0.22.0 la copia del profilo è quella del commit `0733c48` dell'app (7 novembre 2026): `schemaVersion` `1.4` e `gym.dumbbellsKg` facoltativo. Il piano è invariato.

Dalla KB 0.23.0 la copia del profilo ha `schemaVersion` `1.5` e `weekdays` facoltativo (giorni scelti dall'utente). Origine: commit `53d6998` dell'app (merge di barbl#94, 8 novembre 2026). Il piano è invariato.

Dalla KB 0.26.0 la copia del piano ha `parameters.belowBand.excludedMuscles` facoltativo (muscoli a cui la fascia di volume non si applica); `schemaVersion` del piano resta `3.0`. Origine: commit `fa89667` dell'app (merge di barbl#124, 13 novembre 2026).

Dalla KB 0.27.0 la copia del piano ha `schemaVersion` `3.0` o `3.1` e `optional` facoltativo sull'esercizio (finisher dell'addome). Origine: commit `fc14a5b` dell'app (merge di barbl#126, 14 novembre 2026).

Dalla KB 0.31.0 la copia del piano è quella del commit `8c096d1` dell'app (merge della pull request #131, 15 novembre 2026): contratto 3.2, con `schemaVersion` `3.2`, `lastSet` e `rirFloor` facoltativi sull'esercizio e `parameters.intensityTechniques` facoltativo (livello avanzato). Il profilo è invariato.

Dalla KB 0.32.0 la copia del piano ha `schemaVersion` da `3.0` a `3.3`: la `3.2` del livello avanzato (`lastSet`, `rirFloor`, `parameters.intensityTechniques`) e il gruppo facoltativo `parameters.stall` della `3.3` (regola di stallo, regola 19 dell'app). Origine: commit `5f58bf1` dell'app (merge di barbl#132, 16 novembre 2026).

Dalla KB 0.33.0 la copia del profilo ha `schemaVersion` fino a `1.6` e `daysPerWeek` `6` (ammesso dall'app solo con `experience` `over_2_years`), con `weekdays` fino a 6 giorni. Origine: commit `47688e5` dell'app (merge di barbl#142, 18 novembre 2026). Il piano è invariato.

Dalla KB 0.47.0 la copia del piano e del profilo è quella del commit `73258f0` dell'app (3 dicembre 2026, mesocicli successivi): il piano ha `schemaVersion` fino a `3.4` e il gruppo facoltativo `parameters.nextCycle` (`loadRuleId`, `keepRuleId`, `swapRuleId`, `pauseDays`, `provisional`); il profilo ha `schemaVersion` fino a `1.7` e il campo facoltativo `previousCycle` (`keep` e `avoid`, liste di id senza doppioni).

Dalla KB 0.52.0 la copia del piano è quella del commit `f032812` dell'app (merge di barbl#221, 13 dicembre 2026): contratto 3.5, con `schemaVersion` fino a `3.5`, `Exercise.rampSets` facoltativo e il gruppo facoltativo `parameters.volumeRamp` (`fromWeek`, `ruleId`, `provisional`). Il profilo è invariato.

Dalla KB 0.54.0 la copia del profilo ha `schemaVersion` fino a `1.8` e i campi facoltativi `protectedAreas` (zone da proteggere) ed `excludedExercises` (esercizi esclusi). Origine: ramo `claude/project-thread-2u6gw5` dell'app (16 dicembre 2026, zone da proteggere ed esclusi). Il piano è invariato.

Dalla KB 0.57.0 la copia del piano è quella del commit `08a0683` dell'app (merge di barbl#230, 17 dicembre 2026, progressione lineare dei principianti): contratto 3.6, con `schemaVersion` fino a `3.6`, `Exercise.progression` facoltativo (`linear`) e il gruppo facoltativo `parameters.linearProgression` (`ruleId`, `provisional`). Il profilo è invariato.

Dalla KB 0.58.0 la copia del profilo ha `schemaVersion` fino a `1.9` e `daysPerWeek` `2` (piano a 2 giorni per ogni livello; il modello dell'app scrive `1.9` ogni volta che vale 2). Origine: ramo `claude/project-thread-kpoqce` dell'app (17 dicembre 2026), che riceve la stessa copia. Il piano è invariato.

Dalla KB 0.59.0 la copia del profilo ha `schemaVersion` fino a `1.10` e `goal` `general_fitness` (obiettivo «Forma generale») o `fat_loss` (obiettivo «Definizione»); la copia del piano ha `schemaVersion` fino a `3.7` e gli stessi due valori di `goal` (il motore scrive `3.7` solo con quegli obiettivi). Origine: ramo `claude/project-thread-kpoqce` dell'app (18 dicembre 2026, fase 2 della roadmap dei programmi per livello).

Dalla KB 0.60.0 la copia del piano è quella del commit `b9d558a` dell'app (ramo `claude/project-thread-kpoqce`, 18 dicembre 2026, fase 3 della roadmap dei programmi per livello): contratto 3.8, con `schemaVersion` fino a `3.8` e i gruppi facoltativi `parameters.volumeAdapt` (`fromWeek`, `step`, `maxUp`, `maxDown`, `minSetsPerExercise`, `ruleId`, `provisional`) ed `parameters.earlyDeload` (`fromWeek`, `missedExercises`, `ruleId`, `provisional`), più `earlyDeload` facoltativo sulle settimane del mesociclo (lo scrive l'app quando anticipa lo scarico). Il motore scrive `3.8` solo per chi si allena da almeno sei mesi. Il profilo è invariato.

Dalla KB 0.61.0 la copia del piano è quella del commit `94188d2` dell'app (ramo `claude/project-thread-kpoqce`, 18 dicembre 2026, fase 4 della roadmap dei programmi per livello): contratto 3.9, con `schemaVersion` fino a `3.9`, il valore `lengthened_partials` di `lastSet` e `parameters.intensityTechniques.partialReps` facoltativo (`min`, `max`). Il motore scrive `3.9` in ogni piano con le tecniche dell'ultima serie (avanzati). Il profilo è invariato.

Dalla KB 0.63.0 la copia del profilo ammette `weekdays` con 2 giorni (`minItems` 2, prima 3): con `daysPerWeek` `2` i giorni scelti sono due, e app e motore li leggevano già. La stessa modifica entra nell'app con la pull request che aggiorna il pacchetto alla 0.63.0. `schemaVersion` e il piano sono invariati.

Dalla KB 0.64.0 la copia del piano è quella del commit `167c0154` dell'app (ramo `claude/serie-corrente-ui-minimal-0cl7xm`, 23 dicembre 2026): contratto 3.10, con `schemaVersion` fino a `3.10`, i gruppi facoltativi `parameters.loadGuard` e `parameters.layoff`, `barKg` facoltativo sull'esercizio e sulle alternative e `spareSets` facoltativo sulla seduta. Il motore scrive `3.10` in ogni piano. Il profilo è invariato.

Dalla KB 0.67.0 la copia del piano è quella del ramo `claude/serie-corrente-ui-minimal-0cl7xm` dell'app (24 dicembre 2026): contratto 3.11, con `schemaVersion` fino a `3.11` e `assisted` facoltativo sull'esercizio e sulle alternative (il carico è un contrappeso). Il motore scrive `3.11` in ogni piano. Il profilo è invariato.
