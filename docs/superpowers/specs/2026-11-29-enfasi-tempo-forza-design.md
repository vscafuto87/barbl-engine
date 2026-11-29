# Enfasi, stima del tempo e specificità per la forza (KB 0.40.0)

Data: 29 novembre 2026. Tre miglioramenti approvati da Vincenzo dopo la valutazione scientifica dei piani (P4, P7, P2). Solo KB e motore: il contratto dell'app (`kb/contract/`) non cambia e il piano non ha campi nuovi; cambiano esercizi, serie per esercizio (ora anche 2 al posto di 3), ripetizioni e `estimatedDurationMin`.

## Modifiche

| Punto | Cosa | Dove | Principi |
|---|---|---|---|
| P4 | Le estensioni si decidono sul piano senza enfasi; l'enfasi viene dopo. Se la seduta è piena, l'esercizio dell'enfasi prende serie, una alla volta, da esercizi non principali di muscoli che restano nella fascia (mai sotto 2 serie per esercizio, mai dal distretto scelto, i superset restano superset); se non basta entra con 2 serie; se non c'è posto in nessuna seduta il piano cita `EMPHASIS-NO-ROOM` nel primo esercizio del distretto. Gli esercizi che cedono serie citano `EMPHASIS-TRADE`. | `apply_emphasis.dart`, `generate_plan.dart`, `extend_to_duration.dart`, `parameters/belowBand.yaml` (`engineConstraints.emphasisTrade.donorFloorShare`) | `P-EMPHASIS-TRADE` (nuovo, design), `P-EMPHASIS`, `P-TIME-EXTEND`; motivazioni `EMPHASIS-TRADE`, `EMPHASIS-NO-ROOM` (nuove, livello `session`), `EMPHASIS` |
| P7 | Durata stimata per esercizio: serie × (45 s di esecuzione + recupero del ruolo), 3 minuti di riscaldamento per gli esercizi che lo fanno, mezzo minuto di cambio; nei superset il recupero si conta una volta per giro; per eccesso al minuto, più i minuti delle tecniche. Il taglio per la durata toglie prima serie (fino a 2) e poi esercizi. | `session_time.dart` (unico calcolo della durata), `fit_to_duration.dart`, `prescriptions/*.yaml` (`timeBudget.perExercise`, `timeBudget.minSetsPerExercise`) | `P-TIME-ESTIMATE` (nuovo, design, al posto di `P-TIME-PER-SET` e `P-TIME-PER-SET-STR`), `P-TIME-TRIM`, `P-SETS-MIN-2`, `C-TIME-VOLUME` |
| P2 | Con la forza gli slot dei template usano le varianti `byGoal`: squat e panca con il bilanciere due volte a settimana, stacco da terra principale una volta (per chi comincia lo stacco rumeno), alcuni isolamenti diventano multiarticolari a 4-6 ripetizioni, military press a 4-6. Affondi, bulgari, esercizi a una gamba, lat machine e goblet squat a 8-12 (`repsFloor`). Quota di serie pesanti (`heavySetShare`, due terzi a 1-6 ripetizioni): il lavoro moderato scende a 2 serie e le estensioni moderate entrano solo se la quota resta. Complementari avanzati della forza a 3 serie. | template (`byGoal`), esercizi (`repsFloor`), `prescriptions/strength.yaml` e `advanced_strength.yaml`, `balance_heavy_share.dart`, `choose_exercises.dart`, `prescribe.dart` | `P-STRENGTH-STRUCTURE`, `P-REPS-FLOOR` (nuovi, design), `P-FREQ-STR`, `P-STRENGTH-REP-ZONE`, `P-HINGE-FLOOR`, `C-STRENGTH-VOLUME` (nota) |

## Scelte

- **Ordine dei passi**: taglio per la durata, quota pesante (solo forza), estensioni, enfasi. Le estensioni non guardano più l'enfasi: il piano di base è lo stesso con e senza enfasi, e l'enfasi non può togliere tempo a un'estensione di un muscolo che scenderebbe sotto il minimo della fascia (P4 b).
- **Soglia di chi cede serie**: `donorFloorShare: 0`, cioè il muscolo che cede resta almeno a `bandMin` (10 serie frazionarie). Con 0,5 (centro della fascia) quasi nessun muscolo degli intermedi può cedere a 60 minuti e il caso P4 a resterebbe senza enfasi; la quota resta nella KB se Vincenzo vuole alzarla. Un esercizio che allena il distretto scelto solo come secondario può cedere, purché con l'esercizio dell'enfasi quel muscolo non scenda sotto il piano senza enfasi.
- **Tempi della stima**: 45 s, 180 s e 30 s danno, sui piani della 0.39.0, sedute dei principianti a 3 giorni da 45 minuti di 47-58 minuti e da 60 minuti di 62-73 (misurate a mano 52-64 e 68-80), e le sedute avanzate con i superset un po' sotto la stima piatta. Sono una scelta di design (`P-TIME-ESTIMATE`).
- **Serie prima degli esercizi**: con la stima più realistica il taglio a 45 e 60 minuti toglierebbe molti esercizi; togliere prima serie fino a 2 (P-SETS-MIN-2) tiene allenati più muscoli. Il piano scrive le serie per esercizio, quindi non serve un campo nuovo.
- **Forza dentro i template esistenti**: le varianti `byGoal` cambiano candidati, ruolo, pattern o ripetizioni di uno slot solo per l'obiettivo forza; niente template dedicati. Lo stesso stacco da terra resta al più una volta a settimana (il validatore lo controlla per ogni obiettivo).
- **Quota pesante senza togliere esercizi**: una prima prova toglieva anche isolamenti finché la quota non c'era, ma lasciava sedute da 28-40 minuti con un solo esercizio per gamba; il motore toglie solo serie, e la quota la alzano i multiarticolari delle varianti per la forza. Con i soli manubri la quota non si controlla (il carico non basta per lavorare a 1-6 ripetizioni sul goblet squat e sugli affondi).
- **Il goblet squat ha `repsFloor`** anche per la massa: con i soli manubri è il principale delle gambe e passa da 6-8 a 8-12 ripetizioni.

## Prima e dopo

Palestra completa, senza carichi noti (profili di prova `c-*`). Durata: quella scritta nel piano; tra parentesi, per la 0.39.0, la stessa seduta stimata con il modello nuovo (quanto durava davvero). Serie frazionarie settimanali (primario 1, secondari 0,5); «pesanti» = serie con al più 6 ripetizioni; sq/bp/dl = sedute a settimana con squat, panca con il bilanciere e stacco da terra.

| Profilo | | Durate (min) | Serie | Pesanti | sq/bp/dl | Petto | Dorso | Spalle | Quadr. | Femor. | Glutei | Bicip. | Tricip. | Polp. |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Intermedio 4 g 60', petto e braccia | prima | 57 ×4 (57, 55, 59, 64) | 76 | – | 1/1/0 | 11 | 12 | 9 | 13 | 11,5 | 10 | 12 | 11,5 | 6 |
| | dopo | 59, 55, 59, 57 | 73 | – | 1/1/0 | 11 | 10 | 6 | 13 | 11,5 | 10 | 13 | 11,5 | 6 |
| | senza enfasi, dopo | 58, 55, 59, 57 | 73 | – | 1/1/0 | 11 | 12 | 6 | 13 | 11,5 | 10 | 12 | 11,5 | 6 |
| Intermedio 4 g 75', petto e braccia | prima | 75, 66, 75, 75 (72, 62, 73, 78) | 97 | – | 1/1/0 | 14 | 12 | 12 | 13 | 13 | 16 | 15 | 14,5 | 6 |
| | dopo | 74, 62, 74, 71 | 94 | – | 1/1/0 | 17 | 10 | 12 | 13 | 13 | 16 | 13 | 11,5 | 9 |
| | senza enfasi, dopo | 72, 62, 74, 71 | 94 | – | 1/1/0 | 14 | 12 | 15 | 13 | 13 | 16 | 12 | 11,5 | 9 |
| Intermedio 5 g 60', glutei-femorali e braccia | prima | 57, 57, 57, 54, 54 (59, 57, 64, 57, 54) | 93 | – | 1/1/0 | 13 | 10 | 15 | 13 | 15 | 15,5 | 14 | 14 | 9 |
| | dopo | 59, 58, 59, 60, 54 | 92 | – | 1/1/0 | 13 | 10 | 13 | 14 | 12 | 13,5 | 14 | 13,5 | 12 |
| | senza enfasi, dopo | 59, 58, 57, 57, 54 | 90 | – | 2/1/1 | 13 | 10 | 15 | 14,5 | 9 | 12,5 | 11 | 11 | 12 |
| Principiante 3 g 45' | prima | 42, 45, 39 (58, 54, 47) | 42 | – | 1/1/0 | 10 | 10 | 3 | 10 | 6 | 6,5 | 5 | 9,5 | 0 |
| | dopo | 44, 41, 45 | 32 | – | 1/1/0 | 8 | 8 | 2 | 8 | 2 | 4 | 6 | 7 | 0 |
| Principiante 3 g 60' | prima | 60, 54, 57 (73, 62, 62) | 57 | – | 1/1/0 | 10 | 10 | 6 | 10 | 6 | 6,5 | 11 | 12,5 | 3 |
| | dopo | 58, 60, 55 | 47 | – | 1/1/0 | 10 | 9 | 3 | 10 | 5 | 6 | 9,5 | 11,5 | 0 |
| Avanzato 6 g 90', massa | prima | 76, 58, 75, 60, 53, 65 (71, 56, 74, 56, 51, 65) | 125 | – | 1/1/1 | 18 | 20 | 17,5 | 17,5 | 16,5 | 20 | 17,5 | 17 | 6 |
| | dopo | 72, 57, 77, 59, 53, 68 | 125 | – | 1/1/1 | 18 | 20 | 17,5 | 17,5 | 16,5 | 20 | 17,5 | 17 | 6 |
| Intermedio 4 g 75', forza | prima | 72 ×4 (57, 54, 60, 69) | 72 | 30 (41%) | 1/1/0 | 9 | 12 | 9 | 12 | 10,5 | 9 | 12 | 10,5 | 6 |
| | dopo | 51, 43, 60, 54 | 52 | 30 (57%) | 2/2/1 | 6 | 10 | 6 | 9,5 | 8,5 | 8,5 | 9 | 10 | 4 |
| Avanzato 6 g 90', forza | prima | 84, 68, 84, 68, 68, 76 (64, 54, 75, 54, 54, 67) | 112 | 35 (31%) | 1/1/0 | 16 | 18 | 12 | 14 | 15 | 16 | 17 | 15 | 6 |
| | dopo | 56, 47, 71, 61, 40, 63 | 93 | 54 (58%) | 2/2/1 | 20 | 16 | 10 | 11,5 | 14,5 | 16 | 15 | 16 | 4 |

Note sulla tabella:

- **Enfasi**: nel 4 giorni da 60 minuti le braccia entrano (curl a 2 serie, rematore e lat machine a 2 serie con `EMPHASIS-TRADE`, dorso da 12 a 10) e il petto, che non trova posto, cita `EMPHASIS-NO-ROOM` sulla panca. A 75 minuti il petto sale da 14 a 17 e i polpacci restano a 9 come senza enfasi (prima scendevano a 6); le spalle scendono da 15 a 12 restando nella fascia. Nel 5 giorni il dorso resta quello del piano senza enfasi (prima da 13 a 10). Nella matrice dell'enfasi i profili con tutti i posti applicati passano da 583 a 537, quelli con nessuno da 304 a 201: con la stima nuova le sedute sono più piene, ma ogni distretto ha più serie che senza enfasi o il piano lo dice.
- **Tempo**: le sedute scritte coincidono con la stima per esercizio (la matrice ricalcola ogni seduta dal piano). Il full body dei principianti a 45 e 60 minuti perde volume (da 42 a 32 e da 57 a 47 serie): con tre multiarticolari riscaldati per seduta non c'è posto per altro (C-TIME-VOLUME). Le sedute avanzate con i superset non cambiano negli esercizi.
- **Forza**: squat e panca due volte a settimana, uno stacco principale a settimana; quota pesante nella matrice (palestra completa e di casa) da 0,58 a 1, media 0,70, per principianti e intermedi, da 0,49 a 0,67, media 0,60, per gli avanzati (dopo la correzione del taglio qui sotto). Le sedute della forza restano più corte del tempo dichiarato: le estensioni a 8-12 ripetizioni entrano solo se la quota resta.

## Correzione del taglio (revisione del 29 novembre)

Con la stima nuova il primo taglio (serie e poi esercizi, per ruolo e dall'ultimo della seduta) lasciava squilibri nei profili corti: principiante 3 giorni da 45' con femorali 2, spalle 2 e polpacci 0 contro bicipiti 6 e tricipiti 7. Correzioni:

- **Taglio guidato dal volume** (`fit_to_duration.dart`, `P-TIME-TRIM`): su tutta la settimana, cede l'esercizio non principale del muscolo con più serie frazionarie (i muscoli fuori dalla fascia per primi). I muscoli grandi (`belowBand.engineConstraints.trimProtectedMuscles`: petto, dorso, spalle, quadricipiti, femorali, glutei) cedono una serie solo se restano almeno al volume del muscolo piccolo che ne ha di più. L'ultimo superset della seduta non perde esercizi; con la forza cede prima il lavoro moderato; a parità, una serie in meno prima di un esercizio in meno.
- **Estensioni dei muscoli grandi**: se un muscolo grande è sotto i muscoli piccoli e la sua estensione non ci sta, prende serie dagli esercizi dei muscoli piccoli della seduta, che restano almeno al suo volume.
- **Esecuzione per ripetizione**: 15 s più 3 s per ripetizione sulla media dell'intervallo (`repSeconds`): circa 27 s a 3-5, 36 s a 6-8, 45 s a 8-12, invece di 45 s fissi.
- **Forza**: la seconda panca e il secondo squat sono principali (`byGoal`), così il taglio non li toglie a 45 e 60 minuti.
- **Matrice**: nessun muscolo grande a zero, femorali almeno metà dei quadricipiti da 60 minuti in su; la quota pesante della forza si controlla da 0,45 (l'avanzato a 6 giorni da 45 minuti arriva a 0,49).

Profili corti (palestra completa, massa salvo indicazione): 0.39.0, primo passaggio della 0.40.0, dopo la correzione.

| Profilo | | Durate (min) | Serie | Petto | Dorso | Spalle | Quadr. | Femor. | Glutei | Bicip. | Tricip. | Polp. |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Principiante 3 g 45' | 0.39.0 | 42, 45, 39 | 42 | 10 | 10 | 3 | 10 | 6 | 6,5 | 5 | 9,5 | 0 |
| | primo passaggio | 44, 41, 45 | 32 | 8 | 8 | 2 | 8 | 2 | 4 | 6 | 7 | 0 |
| | corretto | 43, 45, 45 | 35 | 9 | 6 | 3 | 7 | 5 | 4,5 | 5 | 6 | 3 |
| Principiante 3 g 60' | 0.39.0 | 60, 54, 57 | 57 | 10 | 10 | 6 | 10 | 6 | 6,5 | 11 | 12,5 | 3 |
| | primo passaggio | 58, 60, 55 | 47 | 10 | 9 | 3 | 10 | 5 | 6 | 9,5 | 11,5 | 0 |
| | corretto | 58, 60, 60 | 49 | 10 | 10 | 6 | 10 | 6 | 6,5 | 9 | 9,5 | 0 |
| Intermedio 4 g 45' | 0.39.0 | 39 ×4 | 52 | 11 | 12 | 3 | 13 | 10 | 8,5 | 6 | 5,5 | 3 |
| | primo passaggio | 45, 41, 45, 42 | 47 | 10 | 8 | 2 | 11 | 9 | 7,5 | 6 | 7 | 3 |
| | corretto | 42, 41, 43, 42 | 49 | 8 | 9 | 3 | 9 | 10 | 6,5 | 6,5 | 7,5 | 6 |
| Intermedio 4 g 60' | 0.39.0 | 57 ×4 | 76 | 11 | 12 | 9 | 13 | 11,5 | 10 | 12 | 11,5 | 6 |
| | corretto | 57, 55, 59, 57 | 73 | 11 | 12 | 6 | 13 | 11,5 | 10 | 12 | 11,5 | 6 |
| Intermedio 4 g 75', forza | 0.39.0 | 72 ×4 | 72 (41% pesanti) | 9 | 12 | 9 | 12 | 10,5 | 9 | 12 | 10,5 | 6 |
| | corretto | 48, 41, 57, 55 | 52 (57% pesanti) | 6 | 10 | 6 | 9,5 | 8,5 | 8,5 | 9 | 10 | 4 |

L'intermedio a 3 giorni da 60' è uguale al principiante (spalle da 3 a 6 con l'estensione che prende serie alle braccia). Restano: le spalle a 3 nei 3 giorni e nei 4 giorni da 45' (il template ha un solo esercizio per le spalle e l'estensione delle alzate laterali non entra nemmeno prendendo serie alle braccia); il dorso a 6 nel 3 giorni da 45' (sopra le braccia, sotto la fascia); i polpacci a 0 nel 3 giorni da 60' (`C-CALVES-BAND`). Gli avanzati da 75 e 90 minuti non cambiano negli esercizi. Il validatore Python riproduce il taglio con le stesse regole, non lo scambio delle estensioni. Nella matrice dell'enfasi i profili con tutti/alcuni/nessun posto applicato sono 538/209/261 (nel full body a 3 giorni da 60 minuti nessun posto entra: il piano cita `EMPHASIS-NO-ROOM`).

## Verifica

- `python3 kb/tools/validate.py`: KB valida, 0 errori (78 principi, 29 motivazioni).
- `cd engine && dart analyze`: nessun problema; `dart format`: nessuna modifica; `dart test`: tutti verdi, matrice compresa (con i controlli nuovi: durata ricalcolata dal piano, distretto dell'enfasi con più serie o `EMPHASIS-NO-ROOM`, nessun muscolo sotto la soglia per l'enfasi, serie per esercizio non sotto il minimo, squat e panca due volte e uno stacco principale con la forza, quota pesante almeno 0,45 fuori dai soli manubri, equilibrio tra i muscoli, `repsFloor` rispettato).
