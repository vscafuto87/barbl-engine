# Decisioni di Vincenzo sui deltoidi, l'enfasi, i 45 minuti e la forza (KB 0.42.0)

Data: 29 novembre 2026. Cinque decisioni di Vincenzo dopo la KB 0.41.0 (deltoidi divisi per capo). Solo KB e motore: il contratto dell'app (`kb/contract/`) non cambia e il piano non ha campi nuovi; cambiano esercizi, serie, superset e `estimatedDurationMin`, e `parameters.belowBand.excludedMuscles` contiene anche `shoulders`.

## Modifiche

| Punto | Cosa | Dove | Principi |
|---|---|---|---|
| 1 | Il deltoide laterale ha un minimo proprio di 8 serie frazionarie (il tetto resta 16 o 20). Le estensioni delle alzate laterali sono garantite (`fillToMinimum`): entrano prima delle altre finché `side_delts` è sotto il minimo o la settimana ha meno di `minSessions` alzate da 3 serie; il tempo lo fa il taglio per la durata, che non tocca le estensioni garantite. A 45 minuti un'alzata (`fromDurationMin: 45`, `minSessions: 1`) nei template senza un'alzata fissa e nei due avanzati che la perdevano; da 60 minuti due alzate da 3 serie (`minSessions: 2`) e, se serve, una terza con le sole serie che mancano (mai sotto 2). | `parameters/belowBand.yaml` (`engineConstraints.bandMinByMuscle`), template (`extensions[].fillToMinimum`, una terza alzata in `full_body_3d` e `upper_lower_4d`), `fill_to_minimum.dart`, `fit_to_duration.dart` | `P-SIDE-DELTS-FLOOR` (nuovo, design), `P-VOL-DELT-HEADS`; chiuso `C-SIDE-DELTS-BAND` |
| 2 | `front_delts` unito in `shoulders` (14 esercizi; il vocabolario non ha più `front_delts`). `shoulders` fuori dal minimo della fascia ma non dal tetto: sta in `excludedMuscles` del piano (né il motore né la regola 8 dell'app aggiungono lavoro per portarlo al minimo) e in `engineConstraints.capOnlyMuscles` (per il motore conta con il suo volume vero, non cede per primo, e resta sotto il tetto delle estensioni). Non è più tra i muscoli protetti dal taglio. Enfasi `shoulders` invariata (tre capi); un muscolo di un distretto scelto non scende sotto il piano senza enfasi anche se è fuori dalla fascia. | `vocab/muscles.yaml`, `exercises/`, `parameters/belowBand.yaml`, `knowledge_base.dart` (`capOnlyMuscles`, `cedeFirstMuscles`), `apply_emphasis.dart` | `P-VOL-FRONT-DELTS` (nuovo, design); chiuso `C-FRONT-DELTS-COUNT`; `P-TIME-TRIM` aggiornato |
| 3 | Enfasi: un muscolo grande (`trimProtectedMuscles`) non cede serie se scenderebbe sotto il muscolo piccolo (non scelto) che ne ha di più nel piano senza enfasi; le soglie di chi cede usano il minimo del muscolo (`bandMinByMuscle`); le estensioni garantite non cedono. | `apply_emphasis.dart` | `P-EMPHASIS-TRADE` (aggiornato) |
| 4 | Fino a 45 minuti le coppie spinta e tirata dichiarate nei template (`shortSupersets`) diventano un superset, con il recupero del superset per giro; vale anche per i principianti; con la forza mai con un esercizio principale. Le coppie si formano prima della scelta degli esercizi (stessa chiave di scelta, attrezzi vicini quando possibile). | template (`shortSupersets`, sei template; non il 6 giorni), `choose_exercises.dart` (`sessionLayout`) | `P-SUPERSET-SHORT` (nuovo, design, Zhang 2025); conflitto nuovo `C-SUPERSET-COMPOUND`, risolto |
| 5 | Forza: se la seduta ha tempo, le alzate principali (ruolo `main` con un multiarticolare pesante, e la distensione sopra la testa) ricevono serie in più fino a 5, una alla volta al muscolo con meno serie, entro il tempo e il tetto, prima delle estensioni garantite e delle altre. Il taglio non toglie la distensione sopra la testa della forza (scende fino a 2 serie). Le estensioni garantite rispettano la quota di serie pesanti. | `prescriptions/strength.yaml` e `advanced_strength.yaml` (`backOffSets`), `add_back_off_sets.dart`, `fit_to_duration.dart` | `P-STRENGTH-BACKOFF` (nuovo, design) |

Ordine dei passi del motore: taglio per la durata, quota pesante, serie di back-off, estensioni garantite, estensioni, enfasi.

## Scelte

- **Minimo per muscolo solo nel motore**: `parameters.belowBand` del piano ha un solo `bandMin` (10, vincolato dal contratto). Il minimo di 8 del deltoide laterale sta in `engineConstraints.bandMinByMuscle`; l'app continua a vedere il deltoide laterale sotto la fascia sotto 10 serie e la regola 8 può aggiungergli fino a 2 serie.
- **`shoulders` fuori dal minimo**: la soluzione senza cambiare il contratto è `excludedMuscles` (che nell'app toglie il muscolo dalla regola 8 e dallo stato «sotto»; l'app non applica il tetto, che usa solo il motore). Nel motore `excludedMuscles` voleva dire anche «cede per primo al taglio e all'enfasi»: per `shoulders` no, grazie a `capOnlyMuscles`, così la distensione sopra la testa non esce per prima nelle sedute corte.
- **Estensioni garantite con il taglio**: prendere serie solo a braccia e polpacci della stessa seduta non bastava (nel full body da 60 minuti nessuna seduta ha abbastanza isolamenti). L'estensione garantita entra e il taglio per la durata, con le sue regole sul volume, decide chi cede; se nemmeno così la settimana sta nel tempo, l'estensione non entra.
- **Due alzate da 3 serie, poi il minimo**: la terza alzata (3 e 4 giorni) prende solo le serie che mancano a 8 (di solito 2). Nei piani avanzati a 5 e 6 giorni le alzate fisse del template hanno 2 serie (accessori avanzati, `P-ADV-STRUCTURE`) e l'estensione garantita ne aggiunge una da 3: tre alzate a settimana e 9-10 serie, ma una sola da 3 serie.
- **Ordine nel full body**: l'alzata garantita a 45 minuti è quella di Full C (che ha le braccia da cui prendere tempo); quella di Full A, la seduta senza isolamenti, è stata spostata in fondo all'elenco delle estensioni.
- **Superset con la forza**: le alzate principali non vanno in superset (recupero lungo, `P-REST-MAIN-STR`), quindi la quota pesante non peggiora; le coppie con un complementare si formano.
- **Back-off come serie normali**: il piano ha un solo intervallo di ripetizioni per esercizio, e un esercizio ripetuto nella stessa seduta romperebbe la regola della KB 0.37.0 e lo storico dell'app per seduta ed esercizio. Le serie in più hanno quindi le ripetizioni dell'esercizio (3-5 o 4-6) e il carico lo propone l'app; niente serie a 6-8 con carico più basso.
- **Back-off al muscolo con meno serie**: con il giro semplice per seduta gli squat (due a settimana) portavano i quadricipiti oltre il doppio dei femorali; scegliendo ogni volta l'alzata del muscolo con meno serie squat e stacco crescono insieme. Con l'enfasi sui quadricipiti e la forza l'equilibrio femorali/quadricipiti non si controlla più nella matrice: è il lavoro chiesto.

## Prima e dopo

Palestra completa salvo indicazione, senza carichi noti, senza enfasi. Serie frazionarie settimanali (primario 1, secondari 0,5); «Spalle (capo anteriore)» è `shoulders` con, per la 0.41.0, anche `front_delts` (stesso conteggio). Quota pesante: serie con al più 6 ripetizioni sul totale (forza).

| Profilo | | Durate (min) | Deltoidi laterali | Spalle (capo anteriore) | Dorso | Petto | Bicipiti | Tricipiti | Quota pesante |
|---|---|---|---|---|---|---|---|---|---|
| Principiante 3 g 45′, massa | 0.41.0 | 43, 45, 45 | 1,5 | 7,5 | 6 | 9 | 5 | 6 | – |
|  | 0.42.0 | 45, 45, 43 | 4,5 | 7,5 | 8 | 9 | 7 | 6 | – |
| Intermedio 3 g 45′, massa | 0.41.0 | 43, 45, 45 | 1,5 | 7,5 | 6 | 9 | 5 | 6 | – |
|  | 0.42.0 | 45, 45, 43 | 4,5 | 7,5 | 8 | 9 | 7 | 6 | – |
| Intermedio 3 g 60′, massa | 0.41.0 | 58, 60, 60 | 4,5 | 8 | 10 | 10 | 9 | 9,5 | – |
|  | 0.42.0 | 60, 60, 60 | 9 | 7 | 9 | 10 | 6,5 | 9 | – |
| Intermedio 4 g 45′, massa | 0.41.0 | 42, 41, 43, 42 | 1,5 | 7 | 9 | 8 | 6,5 | 7,5 | – |
|  | 0.42.0 | 45, 41, 45, 42 | 4,5 | 7 | 11 | 11 | 9,5 | 9,5 | – |
| Intermedio 4 g 60′, massa | 0.41.0 | 57, 55, 59, 57 | 4,5 | 7 | 12 | 11 | 12 | 11,5 | – |
|  | 0.42.0 | 58, 55, 58, 57 | 9,5 | 7 | 11 | 10 | 9,5 | 9,5 | – |
| Intermedio 4 g 75′, massa | 0.41.0 | 72, 63, 74, 71 | 7,5 | 7 | 12 | 14 | 12 | 11,5 | – |
|  | 0.42.0 | 72, 63, 72, 71 | 9,5 | 7 | 12 | 14 | 12 | 11,5 | – |
| Intermedio 5 g 60′, massa | 0.41.0 | 59, 58, 57, 58, 55 | 9 | 11 | 10 | 13 | 11 | 11 | – |
|  | 0.42.0 | 59, 58, 57, 58, 55 | 9 | 11 | 10 | 13 | 11 | 11 | – |
| Avanzato 3 g 45′, entrambi, manubri | 0.41.0 | 42, 43, 42 | 3,5 | 4,5 | 5 | 5 | 4,5 | 5 | – |
|  | 0.42.0 | 42, 44, 41 | 6 | 5,5 | 7 | 7 | 5,5 | 4,5 | – |
| Avanzato 6 g 75′, massa | 0.41.0 | 73, 57, 68, 60, 54, 68 | 9 | 12 | 20 | 18 | 19 | 17 | – |
|  | 0.42.0 | 75, 57, 68, 60, 54, 68 | 10 | 12 | 20 | 18 | 19 | 17 | – |
| Principiante 3 g 60′, forza | 0.41.0 | 58, 59, 58 | 4,5 | 7,5 | 8 | 9 | 7 | 6 | 30/40 (75%) |
|  | 0.42.0 | 60, 58, 56 | 9 | 6,5 | 7 | 9 | 5,5 | 5,5 | 28/40 (70%) |
| Intermedio 4 g 75′, forza | 0.41.0 | 48, 41, 57, 55 | 3 | 9 | 10 | 6 | 9 | 10 | 30/52 (58%) |
|  | 0.42.0 | 60, 50, 70, 73 | 5 | 15 | 10 | 10 | 9 | 14 | 44/66 (67%) |

Su tutta la matrice (360 profili senza enfasi):

- **Deltoide laterale** con massa o entrambi: a 45 minuti da 1,5-7 (mediana 3,5) a 4,5-7 (mediana 6); a 60 da 3,5-9 (mediana 7) a 9-10; a 75 e 90 da 5,5-9 a 9-10. Nessun profilo da 60 minuti sotto 8.
- **Capo anteriore** (`shoulders`, con le spinte orizzontali): mediana 8 a 45 minuti, 9,5-11 da 60; massimo 19 negli avanzati (tetto 20).
- **Dorso a 45 minuti**, massa o entrambi: 3 giorni da 5-6 (mediana 6) a 7-9 (mediana 8; resta a 7 l'avanzato a 3 giorni, in tutte e tre le palestre); 4 giorni da 6-10 a 9-12 (mediana 11).
- **Forza**: durata media delle sedute sul tempo dichiarato da 0,79 a 0,87 (a 75 minuti da 0,75 a 0,89, a 90 da 0,63 a 0,79); quota pesante fuori dai soli manubri, minimo e media per durata, da 0,51/0,71, 0,57/0,66, 0,55/0,63, 0,58/0,64 a 0,54/0,70, 0,59/0,66, 0,59/0,67, 0,63/0,67.
- **Enfasi** (1008 profili): posti applicati da 527/194/287 (tutti/alcuni/nessuno) a 479/223/306. Le alzate garantite occupano tempo e i muscoli grandi non cedono più sotto i piccoli, quindi più piani dicono `EMPHASIS-NO-ROOM` (per esempio il 4 giorni da 60 minuti con petto e braccia: nessuno dei due trova posto, e il piano lo dice per entrambi).
- 1057 dei 1080 profili misurati (con e senza enfasi) cambiano esercizi o serie.

## Effetti per l'app

- `muscles` degli esercizi: le spinte orizzontali hanno `shoulders` al posto di `front_delts` (l'app ha già il nome «Spalle»).
- `parameters.belowBand.excludedMuscles` contiene `shoulders`: la regola 8 non aggiunge serie alle spalle e la scheda Volume non le mostra «sotto».
- Il deltoide laterale (8-10 serie) resta sotto `bandMin` 10 per l'app: la regola 8 può aggiungergli 1-2 serie sull'alzata laterale.
- Nei piani da 45 minuti panca e rematore (o distensione e trazione) in superset: un principale in superset non fa la serie di prova nell'app (`trialAllowed` vuole un bilanciere da solo nel blocco), quindi il carico si scrive a mano (decisione A4).
- Forza: alzate principali con 4-5 serie alle stesse ripetizioni.
- Nessuna motivazione nuova nel piano.

## Non fatto

- Serie di back-off a 6-8 ripetizioni con un carico più basso: il contratto ha un solo intervallo per esercizio.
- Una motivazione del «Perché?» per i superset dei 45 minuti e per le serie di back-off.
- Avanzato a 3 giorni da 45 minuti: dorso a 7, sotto l'obiettivo di 8.

## Verifica

- `python3 kb/tools/validate.py`: KB valida, 0 errori (83 principi). Il validatore simula anche estensioni garantite, superset corti, back-off e la nuova protezione dell'enfasi.
- `cd engine && dart analyze`: nessun problema; `dart format`: nessuna modifica; `dart test`: tutti verdi. Matrice con i controlli nuovi: deltoide laterale almeno al suo minimo da 60 minuti con massa o entrambi, nessun capo del deltoide a zero, un muscolo grande che ha ceduto serie all'enfasi non sotto il piccolo più allenato del piano senza enfasi; test nuovi in `extensions_test.dart` (alzate garantite, superset a 45 minuti, back-off).
