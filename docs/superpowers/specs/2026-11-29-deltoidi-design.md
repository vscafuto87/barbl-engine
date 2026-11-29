# Deltoidi divisi per capo (KB 0.41.0)

Data: 29 novembre 2026. P5 della valutazione dei piani, approvato da Vincenzo. Solo KB e motore: il contratto dell'app non cambia (`muscles` dell'esercizio è un elenco di stringhe senza enum, quindi gli id nuovi sono ammessi).

## Problema

Fino alla KB 0.40.0 il muscolo `shoulders` sommava distensioni sopra la testa, alzate laterali e aperture posteriori. Le «9 serie di spalle» di un piano erano tre esercizi diversi, ciascuno con circa un terzo del volume, e il deltoide laterale, che le distensioni stimolano poco, riceveva 3 serie dirette a settimana in un piano che sembrava nella fascia.

## Decisioni

- **Vocabolario**: `side_delts` (Deltoidi laterali / Side delts) e `rear_delts` (Deltoidi posteriori / Rear delts), regione `upper`. `shoulders` resta l'id del capo anteriore e delle distensioni: l'app lo chiama ancora «Spalle», ed è anche il valore di enfasi e la regione delle foto del profilo, che non cambiano. `front_delts` (secondario delle spinte orizzontali dalla KB 0.2.0) resta com'è: `C-FRONT-DELTS-COUNT`.
- **Esercizi**: distensioni sopra la testa `shoulders` + `side_delts` (mezza serie) + `triceps`; alzate laterali (anche Y al cavo e tirata al mento) `side_delts`; aperture posteriori e face pull `rear_delts`; tutti i rematori `rear_delts` secondario.
- **Fascia** (`P-VOL-DELT-HEADS`, design): `side_delts` nella fascia, perché è il motivo del cambio, e protetto dal taglio per la durata come un muscolo grande (riceve poco lavoro indiretto); `rear_delts` fuori dalla fascia (`excludedMuscles`), come gli altri distretti che lavorano molto nei multiarticolari: i rematori gli danno mezza serie ciascuno. Il deltoide laterale resta sotto le 10 serie: `C-SIDE-DELTS-BAND`, rimandato a Vincenzo come i polpacci; la regola 8 dell'app gli aggiunge fino a 2 serie a settimana sull'alzata laterale.
- **Enfasi `shoulders`**: muscoli `shoulders`, `side_delts`, `rear_delts`. `photoEmphasis` non cambia; nell'app la tabella muscolo → regione delle foto deve mandare anche `side_delts` e `rear_delts` alla regione `shoulders`.
- **Template**: invariati. Ho provato a mettere le estensioni delle alzate laterali prima di quelle posteriori: la media del deltoide laterale saliva da 5,48 a 5,55 serie, ma cambiava la scelta degli esercizi in metà della matrice (il seme della scelta dipende dalla posizione dell'estensione). Scartato.

## Prima e dopo (serie frazionarie a settimana, massa, nessuna enfasi)

Prima: `shoulders` era la somma dei tre capi. VP, LR, RD, HP = serie di distensioni sopra la testa, alzate laterali, aperture posteriori, rematori. In questi profili esercizi e serie non cambiano: cambia solo il conteggio.

| Profilo | shoulders prima | shoulders dopo | side_delts dopo | rear_delts dopo | Serie per pattern | Seduta più lunga |
| --- | --- | --- | --- | --- | --- | --- |
| 3 g · 60' · completa · intermedio | 6 | 3 | 4,5 | 3,5 | VP 3 · LR 3 · RD 0 · HP 7 | 60 |
| 4 g · 60' · completa · intermedio | 6 | 3 | 4,5 | 3 | VP 3 · LR 3 · RD 0 · HP 6 | 59 |
| 4 g · 75' · completa · intermedio | 15 | 3 | 7,5 | 9 | VP 3 · LR 6 · RD 6 · HP 6 | 74 |
| 5 g · 60' · completa · intermedio | 15 | 6 | 9 | 6,5 | VP 6 · LR 6 · RD 3 · HP 7 | 59 |
| 4 g · 60' · soli manubri · intermedio | 9 | 3 | 7,5 | 6 | VP 3 · LR 6 · RD 0 · HP 12 | 58 |
| 6 g · 75' · completa · avanzato | 16 | 6 | 9 | 8,5 | VP 6 · LR 6 · RD 4 · HP 9 | 73 |

Con l'enfasi `shoulders` (4 giorni da 60 minuti, intermedio, palestra completa): prima `shoulders` 11, dopo `shoulders` 3, `side_delts` 7,5, `rear_delts` 5.

Su tutta la matrice, con massa o entrambi, `side_delts` va da 1,5 a 7 a 45 minuti (mediana 3,5), da 3,5 a 9 a 60 (mediana 7), da 5,5 a 9 a 75 e da 7,5 a 9 a 90 (mediana 7,5). Con la forza il deltoide laterale riceve meno (gli isolamenti diventano multiarticolari pesanti, `C-STRENGTH-VOLUME`), ma non è mai a zero da 60 minuti.

## Effetti sui piani

- 71 dei 360 profili cambiano esercizi o serie (45 a 45 minuti, 6 a 60, 20 a 75): a seduta piena cedono prima l'apertura posteriore (fuori dalla fascia) e le braccia, e restano alzata laterale e distensione (protette).
- Matrice dell'enfasi: posti applicati nel full body da 75 minuti da 84 a 56 su 144, a 5 giorni da 60 da 111 a 101, perché alzate laterali e distensioni (con `side_delts` sotto la fascia) non cedono più serie. Caso d'oro 05: l'estensione del gomito in Upper non entra.
- Nel full body avanzato per la forza a 3 giorni da 60 minuti resta la seconda distensione e non entra lo stacco rumeno: femorali 3,5 contro quadricipiti 9,5, eccezione dichiarata nella matrice (`C-FRONT-DELTS-COUNT`). A 45 minuti lo stesso template non ha né distensione né alzata laterale (`C-TIME-VOLUME`).
- Calendari: Push e Pull non hanno più le spalle come primario comune (alzate laterali contro aperture posteriori); meno avvisi di recupero tra sedute consecutive.

## Da adeguare nell'app

- Nomi dei muscoli `side_delts` e `rear_delts` (già nei file ARB) e, se serve, zone della sagoma.
- Tabella muscolo → regione delle foto (`muscleRegions`): `side_delts` e `rear_delts` → `shoulders`.
- `belowBand.excludedMuscles` del piano contiene `rear_delts`: la regola 8 e la scheda Volume non lo trattano come sotto la fascia; `side_delts` sì.
- Motivazioni: nessuna motivazione nuova; `VOL-BAND` può citare `side_delts` come `{muscle}`.

## Verifiche

`python3 kb/tools/validate.py` senza errori; `dart analyze`, `dart format` e `dart test` puliti nel motore.
