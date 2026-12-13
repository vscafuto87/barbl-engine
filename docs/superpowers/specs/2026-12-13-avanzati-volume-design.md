# Avanzati: più volume nello stesso tempo (KB 0.52.0, contratto 3.5)

Richiesta di Vincenzo del 13 dicembre 2026: «rendere ancora più toste, varie ed efficaci le sedute del livello esperti». Tra le opzioni A (più volume nello stesso tempo), B (settimana ondulata sui fondamentali), A+B e la sola correzione, ha scelto la **A**.

## Perché

Con la KB 0.51.0 il livello avanzato (`over_2_years`) a 4 giorni da 60 minuti riceve lo stesso volume dell'intermedio, o meno: schiena 9 contro 11 serie frazionarie, glutei 9,5 contro 11,5, tricipiti 8,5 contro 9,5. Il tetto della fascia per gli avanzati è 20 (`bandMaxByExperience`), ma le serie si fermano a 9-13 per muscolo perché il tempo se ne va in cambi di esercizio, recuperi e tecniche. Il numero di serie è lo stesso in tutte le settimane: nel mesociclo si inaspriscono solo il RIR e le tecniche.

Evidenze:
- Più serie a settimana danno più crescita, con ritorni che calano (Pelland 2024/2026, `pelland-2026-volume-frequency`; `P-VOL-DOSE-HYP`).
- Aggiungere serie durante il blocco, in uomini allenati, dà più forza; sull'ipertrofia l'effetto è solo probabile (Enes 2024, Medicine & Science in Sports & Exercise, 12 settimane, +4 o +6 serie ogni 2 settimane). Fonte nuova.
- I superset danno risultati pari nella crescita e nella forza, in meno tempo; quelli tra antagonisti permettono anche più ripetizioni; costano più fatica percepita (Zhang 2025, `zhang-2025-supersets`).
- Pratica degli autori evidence-based: volume che sale nel mesociclo e scarico alla fine (Israetel, RP; Helms, Pyramid), già alla base di `P-RIR-SEQUENCE`.

## Obiettivi

1. **Superset tra multiarticolari antagonisti** nei template avanzati, nei giorni con spinte e tirate: il tempo liberato diventa serie.
2. **Volume che sale**: dalla settimana `fromWeek` (3) e fino all'ultima settimana di carico alcuni esercizi fanno una serie in più (`rampSets`). Mai nello scarico.
3. La **durata scelta resta un limite in ogni settimana**: la stima della seduta conta la settimana più lunga (serie in più e tecniche attive).
4. **Correzione**: lo stesso esercizio non compare due volte nella settimana come multiarticolare (oggi lo stacco rumeno in Lower A e Lower B del 4 giorni).

## Non obiettivi

- Niente ondulazione dei fondamentali (opzione B non scelta).
- Nessun cambio per principianti e intermedi: i loro piani restano identici (lo controllano i casi d'oro esistenti).
- Nessun superset con l'esercizio principale (`role: main`): resta da solo, con il suo riscaldamento e la serie di prova.
- Niente superset tra due esercizi degli arti inferiori pesanti (squat, stacchi, affondi).

## Anti-obiettivi

- Una seduta che nella settimana 4 supera la durata scelta.
- Un muscolo sopra il tetto della fascia (`bandMax` del piano) nella settimana più carica.
- Un piano che l'app non sa leggere: senza il gruppo `volumeRamp` e senza `rampSets` tutto funziona come prima.

## Approcci considerati

- **A, scelta**: superset di multiarticolari antagonisti + serie in più dalla settimana 3, nello stesso tempo.
- B: ondulazione pesante/leggero sui fondamentali (Moesgaard 2022: vantaggio solo sulla forza negli allenati; Grgic 2017: ipertrofia pari). Non scelta.
- Serie in più dalla settimana 1 senza rampa: più semplice, ma tutte le settimane uguali e nessuna progressione del volume. Scartata.

## Contratto 3.5 (app `docs/contratto/`)

- Gruppo facoltativo **`parameters.volumeRamp`**: `{ fromWeek: int ≥ 1, ruleId: string, provisional: bool }`. La settimana di partenza è nella KB (`kb/parameters/volumeRamp.yaml`), con il `ruleId` `VOL-RAMP`.
- Campo facoltativo **`Exercise.rampSets`** (intero ≥ 1, scritto solo se presente): serie in più dell'esercizio nelle settimane di carico con numero ≥ `volumeRamp.fromWeek`. Senza il gruppo `volumeRamp` il campo si ignora.
- Serie di una settimana: `sets + rampSets` nelle settimane di carico ≥ `fromWeek`; nello scarico le serie dello scarico come oggi (calcolate su `sets`, senza `rampSets`).
- Motivazione **`VOL-RAMP`** (livello `session`, senza valori obbligatori) che l'esercizio con `rampSets` cita in `rules`: compare nel «Perché?» dalla settimana in cui vale.
- `schemaVersion` `3.5`; `Plan.readableSchemaVersions` aggiunge 3.5.

## Motore e KB

- `kb/parameters/volumeRamp.yaml` (`fromWeek: 3`, provvisorio), principio **`P-VOL-RAMP`** (fonti: Enes 2024 nuova, Pelland, pratica RP e Helms come riferimento) e **`P-SUPERSET-COMPOUND`** (Zhang 2025; design per la scelta delle coppie).
- La prescrizione avanzata dichiara quali ruoli possono ricevere `rampSets` (proposta: `accessory` e `secondary`, una serie per esercizio) e il recupero tra i giri dei superset di multiarticolari (proposta: 120 s, `supersetRestSecondsByRole` o equivalente; gli altri superset restano a 90 s).
- **Stima della durata**: `sessionMinutes` conta `sets + rampSets`; le tecniche contano già sempre. `estimatedDurationMin` è quindi la settimana più lunga.
- **Passo nuovo** dopo l'estensione al tempo (`extendToDuration`) e l'enfasi: per ogni seduta dà `rampSets: 1` agli slot ammessi, prima agli esercizi dei muscoli più lontani dal tetto, finché la seduta resta entro la durata e nessun muscolo, con le serie in più, supera `bandMax`. Così la rampa usa il tempo che resta (quello liberato dai superset), senza togliere esercizi.
- **Template avanzati**: nelle sedute con spinte e tirate, una coppia di complementari antagonisti in superset (per esempio tirata orizzontale con spinta verticale, spinta inclinata con tirata orizzontale). Il 6 giorni (Push/Pull/Gambe) non ha antagonisti nella stessa seduta e resta com'è, salvo la rampa dove c'è tempo.
- **Doppioni**: tra i candidati equivalenti di uno slot multiarticolare non si sceglie un esercizio che la settimana usa già in un altro slot multiarticolare, finché resta un candidato (estensione di `P-WEEK-VARIATION`).
- Casi d'oro: aggiornare 09 (avanzato 4 giorni da 60), aggiungere controlli su durata con la rampa, tetto della fascia nella settimana 4, nessun superset con `main`. Gli intermedi restano invariati.

## App

- `packages/progression`: `Exercise.rampSets`, `VolumeRampParams`, funzione unica `exerciseSetsInWeek` usata da righe della Seduta, anteprima, `plannedWeekSets`, volume previsto della regola 8, Volume e Oggi; scarico invariato.
- «Perché?»: `VOL-RAMP` passa da `whyExerciseRefs` alla scheda Serie dalla settimana `fromWeek`.
- Bundle KB 0.52.0 con `tool/update_engine.dart`; test di flusso del piano avanzato con la settimana 3 a serie in più.

## Lasciato al builder

Coppie esatte dei superset per template e durata; nome del campo del recupero dei superset di multiarticolari; ordine fine della rampa a parità di distanza dal tetto; testi della motivazione `VOL-RAMP` in italiano e inglese.
