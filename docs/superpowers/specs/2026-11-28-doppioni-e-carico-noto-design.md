# Doppioni nella seduta e carico noto per occorrenza

Data: 28 novembre 2026. Correzioni da una revisione del motore (KB 0.37.0). Riguarda solo `barbl-engine`: il contratto del piano resta `3.3` e l'app non cambia.

## Problemi

1. **Stesso esercizio due volte nella stessa seduta.** `chooseExercises` sceglieva ogni slot senza guardare gli esercizi già scelti nella seduta. Molti slot hanno riserve di altri pattern (leg extension → goblet squat o affondo bulgaro, leg curl → stacco rumeno, lat machine → rematore con manubrio, croci → piegamenti): con le palestre `home` e `dumbbells` la riserva coincideva con l'esercizio di un altro slot. Su 10 800 profili (tutte le combinazioni, dieci semi, quattro enfasi, senza carichi noti) 1197 piani avevano almeno un doppione, per esempio il goblet squat due volte in Lower A del piano a 4 giorni con soli manubri.
2. **Quasi-doppione dalle estensioni.** `extendToDuration` confrontava il pattern dell'estensione solo con i pattern degli esercizi scelti: uno slot `knee_flexion` riempito con uno stacco rumeno (`hinge`) lasciava passare un'estensione `knee_flexion`, quindi un secondo esercizio per la flessione del ginocchio.
3. **Carico noto convertito una volta sola.** `assignLoads` scriveva la conversione del carico noto (Epley, poi carico alle ripetizioni minime e al RIR della prima settimana) per `exerciseId`, a ogni occorrenza: decideva l'ultima. Un goblet squat noto 32 × 10 convertito sul 8-12 di Gambe B valeva anche per il 6-8 di Gambe A. Il RIR della conversione inoltre non rispettava `minRirTargetByExperience`, che il blocco `mesocycle` del piano applica.

## Scelte

- **Doppioni**: `availableCandidates` riceve gli esercizi già scelti nella seduta e li toglie dal pool finché resta un altro candidato; se non resta nulla vale il pool intero (un doppione è meglio di un piano rifiutato: nessun profilo diventa «non coperto»). Per chi comincia `P-BEGINNER-SIMPLER` viene prima: un esercizio semplice ripetuto vale più di uno impegnativo nuovo (il test dei principianti lo richiede). L'unico caso rimasto (Lower A del piano a 4 giorni, principiante con soli manubri: la leg extension aveva come riserve semplici solo il goblet squat, già principale) si chiude nella KB aggiungendo `dumbbell_reverse_lunge` in coda ai candidati. Determinismo e vicinanza dei superset (`P-SUPERSET-NEARBY`) non cambiano: la scelta tra i candidati equivalenti usa lo stesso hash sul pool già filtrato.
- **Estensioni**: i pattern della seduta sono quelli degli slot e degli esercizi scelti; un'estensione aggiunta registra entrambi.
- **Carico noto**: `assignLoads` restituisce `LoadAssignment`, per `exerciseId` (la prima occorrenza, come prima per i test e per le prove) e per occorrenza (`of`). Il contratto dà a ogni esercizio del piano il suo `initialLoad` e l'app legge quello dell'occorrenza (`proposeExercise` di `barbl`, finché non c'è storia per l'esercizio), quindi ogni occorrenza si converte con le sue ripetizioni minime. Origine (`profile`, `estimate`, `trial_set`, `manual`) e prova restano uguali tra le occorrenze. Il RIR della conversione è quello della prima settimana di carico alzato al minimo per esperienza.

## Validatore

- Le estensioni di abduttori e adduttori senza candidati per `home` e `dumbbells` sono volute (si saltano): una riga per template invece di 32 righe.
- Gli avvisi «lastSet su reverse_nordic (noFailure)» restano: con `home` e `dumbbells` tutti i candidati disponibili della leg extension negli slot avanzati (reverse nordic, sissy squat, affondo bulgaro, goblet squat) sono `noFailure`, quindi spostare il reverse nordic più in basso darebbe lo stesso avviso sul sissy squat. Il motore toglie già la tecnica.

## Verifica

- Test nuovi: `choose_exercises_test` (riserva già scelta, principiante, nessun rifiuto), `extend_to_duration_test` (slot riempito con una riserva di altro pattern), `assign_loads_test` (occorrenze con ripetizioni diverse, RIR minimo per esperienza).
- La matrice dei profili controlla per ogni piano che nessuna seduta ripeta un esercizio e che il carico convertito non salga con le ripetizioni minime.
- Sui 10 800 profili della scansione i piani con doppioni passano da 1197 a 0; i piani che cambiano sono 1851.
