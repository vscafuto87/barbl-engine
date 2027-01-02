# Changelog

Versioni della knowledge base (`kb/VERSION`, semver). Ogni modifica che cambia un piano generato alza la versione. Il tag di rilascio ha la forma `vX.Y.Z` e coincide con `kb/VERSION`. Si crea con il workflow «Crea tag» (Actions, Run workflow), che controlla `kb/VERSION` e questa pagina; il workflow «Tag di rilascio» lo ricontrolla a tag creato.

## 0.74.2 — 2027-01-02

L'app si chiama Taury (scelta di Vincenzo): il nome cambia nei testi dei principi e dei template. I piani generati non cambiano. Identificativi e nome del repository restano.

## 0.74.1 — 2027-01-02

L'app si chiama Barbly (scelta di Vincenzo): il nome cambia nei testi dei principi e dei template. I piani generati non cambiano. Identificativi e nome del repository restano.

## 0.74.0 — 2026-12-30

Tre ritocchi ai piani, senza peggiorare il resto. Contratto invariato (3.11). Numeri sui 7680 piani della matrice, prima e dopo, con lo stesso giudice. Nessun criterio ha più piani della 0.73.0, nemmeno su due serie di 6125 profili a caso.

- Tirate dall’alto in due sedute (`P-VERTICAL-PULL-TWICE`): da quattro giorni in su un rematore, o un curl se la settimana ne ha un altro, lascia il posto a una lat machine. 320 → 166 piani; restano soprattutto la forza e le sedute da 45 minuti.
- Alzate laterali mai in due giorni di fila quando si possono separare (`P-SIDE-DELTS-SPREAD`). 1075 → 267 piani.
- Una spinta inclinata anche quando la panca è in superset (`P-CHEST-ANGLES`): se serve il compagno diventa un rematore sulla stessa panca. 100 → 0 piani.
- Chi comincia ripete un po’ di più gli stessi esercizi (275 → 261 piani) e meno settimane restano di soli rematori (179 → 167).
- Giudice: criterio nuovo `side_delts_spread` con la prova di mutazione.

## 0.73.0 — 2026-12-26

Nuovo parere cieco sui piani della 0.72.0 (media 9,32 su 10, nessun difetto grave). Contratto invariato (3.11). Cambia la maggior parte dei piani. Numeri sui 7680 piani della matrice, prima e dopo, con lo stesso giudice (tabella completa in `docs/giudice-dei-piani.md`). Voto medio 93,6 → 95,7, quinto percentile 70,8 → 80,3. Nessun criterio ha più piani della 0.72.0.

- Goblet squat solo per chi comincia (`P-GOBLET-LIMIT`): dai sei mesi bulgaro, affondo o, dove c’è, bilanciere e pressa. 640 e 316 → 0 piani.
- Forza con i manubri sotto i sei mesi (`P-STRENGTH-NOVICE`): alzate principali a 6-10, goblet squat e isolamenti a 8-12. 160 → 0 piani.
- Forza (`P-STRENGTH-EXPOSURE`): squat e cerniera due volte a settimana quando tempo e giorni lo permettono, anche a 45 minuti (`backOffSets.twicePatterns`). 170 → 0 piani. Con i manubri si recupera al massimo 150 secondi (`P-DUMBBELL-REST`). 520 → 0 piani.
- Forza, ultimo passo (`P-STRENGTH-SETTLE`): alzate, tirate e cosce in pari senza perdere altro. Alzata principale indietro 79 → 13 piani, quota di serie pesanti sotto il minimo 221 → 77. Una seduta non supera 12 serie per muscolo (`sessionMaxByGoal`).
- Braccia (`P-ARMS-DIRECT`): fuori dalla forza almeno una serie diretta per bicipiti e tricipiti. 894 → 442 piani, tutti tranne 2 a 45 minuti.
- Riempitivi (`P-FILL-LAST`): trapezio, avambracci, abduttori e adduttori solo se gli altri muscoli sono nella fascia. 538 → 0 piani. A 6 giorni Pull B ha le aperture posteriori al posto delle scrollate, tolte da Push B che è il giorno prima.
- Chi comincia (`P-NOVICE-SESSION`): al massimo 22 serie e 7 esercizi per seduta, anche se resta tempo; fino a 9 esercizi solo per un muscolo che resterebbe sotto il minimo o allenato una volta sola. Il minimo settimanale resta 10. 1019 → 675 piani.
- Senza tirate dall’alto (`P-LAT-WITHOUT-PULLDOWN`): con tre sedute di rematori uno ripetuto diventa un pullover, 2-3 serie.
- Dai sei mesi, con due spinte orizzontali una è inclinata (`P-CHEST-ANGLES`). 817 → 100 piani.
- Ordine (`P-EXERCISE-ORDER`): le distensioni sopra la testa prima delle alzate laterali. 800 → 0 piani.
- Superset (`P-SUPERSET-NEARBY`): niente affondi camminati con un’altra postazione (302 → 0) né due esercizi al multipower, che vogliono due carichi (43 → 0); mai un esercizio che stanca il muscolo principale dell’altro; serie alla pari o con una di differenza (64 → 13).
- Floor press con i manubri solo dove non c’è una panca (`P-FLOOR-PRESS-FALLBACK`).
- Multiarticolari diversi nella settimana (`P-WEEK-VARIATION`): lo stesso in due sedute 269 → 57 piani.
- Enfasi sui glutei: il secondo esercizio non è un altro hip thrust (`P-HIP-THRUST-COMPOUND`), così costa meno serie agli altri muscoli.
- Il tetto della fascia tiene conto anche delle serie della rampa aggiunte dopo l’enfasi.
- Guida al RIR: passi pratici (`howTo`) in cinque principi (`P-RIR-ACCURACY`, `P-RIR-HYP`, `P-RIR-STR`, `P-RIR-CORRECTION`, `P-FAILURE-NOT-REQUIRED`). I piani non cambiano.
- Restano: muscoli sotto la fascia nelle sedute corte (2868 → 2852 piani, ma 81 muscoli segnalati in più), polpacci in una sola seduta (846 → 715), una sola tirata dall’alto nel 5 giorni (320), spinte davanti alle tirate (110 → 101). Su profili estratti a caso alcuni criteri hanno pochi piani in più della 0.72.0, elencati in `docs/giudice-dei-piani.md`.
- Provato e scartato: un minimo di 8 serie a settimana per chi comincia (toglieva volume a tutti i muscoli) e il pullover anche al posto di un rematore non ripetuto (lasciava scarso il deltoide posteriore).
- Giudice: 16 criteri nuovi con la prova di mutazione, e un test che confronta ogni criterio con la 0.72.0. Fonti nuove, solo abstract: Fyfe 2022, Starkey 1996, Chaves 2020. Conflitto aperto nuovo: `C-NOVICE-VOLUME`.

## 0.72.0 — 2026-12-25

Quarto parere sui piani: 48 piani della 0.71.0 letti alla cieca come un coach (media 9,26 su 10, nessun difetto grave). Contratto invariato (3.11). Cambiano quasi tutti i piani. Numeri sui 7680 piani della matrice, prima e dopo, con lo stesso giudice (tabella completa in `docs/giudice-dei-piani.md`). Voto medio 90,8 → 95,5.

- Gambe con i soli manubri oltre i due anni (`P-GOBLET-LIMIT`, `P-UNILATERAL-MAIN`): bulgaro o affondo al posto del goblet squat, con 120 secondi di recupero. 1342 → 0 piani.
- Superset in un solo posto (`P-SUPERSET-NEARBY`, `P-SUPERSET-SHORT`): stessa stazione, oppure l’altro esercizio con manubri o a corpo libero, e mai una panca con due inclinazioni o due esercizi che la vogliono diversa. 4480 → 0 piani.
- Deltoide posteriore (`P-REAR-DELTS`, `shareIsolation` di `parameters/belowBand`): con il laterale ad almeno 7 serie e il posteriore a non più di 3,5 un’alzata laterale diventa un’apertura posteriore. 1093 → 8 piani.
- Forza a 3 giorni (`P-STRENGTH-HINGE-SPACING`): nei due giorni prima dello stacco un leg curl al posto dello stacco rumeno pesante. Nella massa niente stacco da terra dopo lo squat. 100 e 630 → 0 piani.
- Hip thrust anche a macchina e al multipower (`P-HIP-THRUST-COMPOUND`): riscaldamento e almeno 90 secondi; con il manubrio solo se non c’è altro.
- Manubri (`P-DUMBBELL-REPS`): multiarticolari a 6-10 ripetizioni, 8-12 per chi comincia, con ogni obiettivo. 3811 → 0 piani.
- Polpacci (`P-CALVES-SPREAD`): due o tre sedute non consecutive, fino a 5 serie per esercizio. 2144 → 0 piani.
- Isolamenti (`P-ISOLATION-REPEAT`, `repeatFamilyInWeek`): la stessa variante torna nella settimana; `P-WEEK-VARIATION` vale per i multiarticolari. 2457 → 122 piani con più di due famiglie che cambiano.
- Forza: panca con i manubri con le serie di back-off, military press al posto dei manubri, stacco da terra leggero per chi comincia (`P-STRENGTH-NOVICE`), una garanzia non toglie più l’unico esercizio di un grande muscolo, una distensione può lasciare il posto a una tirata (`P-PUSH-PULL`).
- Kickback mai come unico isolamento dei tricipiti (`P-TRICEPS-KICKBACK`), glutei mai sopra ogni altro muscolo senza enfasi (`P-GLUTES-CAP`).
- «Sostituisci» (`P-SWAP-HEAVY`): per un’alzata a 3-5 i manubri vanno in fondo.
- Enfasi: il piano dice sempre se il distretto non ha trovato posto, anche quando le serie in più arrivano dai riempimenti. Un esercizio tenuto dal ciclo prima non cambia per entrare in un superset.
- Peggiorano: muscoli sotto la fascia (2539 → 2868 piani: deltoidi laterali che cedono serie, polpacci in meno sedute), stesso multiarticolare due volte nella settimana (92 → 269, soprattutto con i soli manubri), chi comincia con un esercizio diverso per lo stesso schema (120 → 278), spinta e tirata (57 → 110) e femorali contro quadricipiti (32 → 90) nella forza breve, quota pesante (211 → 221). Una sola seduta per i polpacci resta in 846 piani (erano 938), soprattutto nella forza.
- La distensione di Upper A nel 4 giorni è con i manubri: il carico noto della military press non serve più nei piani per la massa.
- Giudice: 19 criteri nuovi con la prova di mutazione. Fonte nuova: Franke 2015 (solo abstract). Conflitti aperti nuovi: `C-REAR-DELTS`, `C-CALVES-SPREAD`.

## 0.71.0 — 2026-12-25

Terzo parere sui piani: 118 piani letti alla cieca come un coach (media 6,8 su 10). Contratto invariato (3.11). Cambiano quasi tutti i piani di forza e di chi comincia, e molti altri. Numeri sui 7680 piani della matrice, prima e dopo, con lo stesso giudice (tabella completa in `docs/giudice-dei-piani.md`). Voto medio 90,4 → 95,5.

- Forza con i manubri (`P-STRENGTH-DUMBBELL-REPS`, scelta di design): multiarticolari mai sotto 6-8 ripetizioni (`repsFloorByEquipment` delle prescrizioni). Chi comincia (`P-STRENGTH-NOVICE`, prescrizione nuova `beginner_strength`): 6-8, 8-10 con i manubri. 1560 → 0 piani.
- Forza, ordine (`P-STRENGTH-ORDER`): l’alzata a 3-5 apre la seduta (`heavyFirst`); un giorno pesante e uno leggero per panca (4-6) e squat (5-8), e lo squat dopo lo stacco è sempre quello leggero. A 3 giorni la panca pesante apre Full C e in Full B c’è una variante inclinata.
- Leg curl con manubrio (`P-LEG-CURL-MACHINE`): solo senza una macchina (`reserves` di `parameters/exerciseChoice`), mai a cedimento. 2291 → 0 piani.
- Hip thrust e ponte con il bilanciere (`P-HIP-THRUST-COMPOUND`, `loadedIsolation` dell’esercizio): riscaldamento, almeno 90 secondi, prima degli altri isolamenti; fino a 60 minuti si preferisce un altro esercizio per i glutei. 1810 → 79 piani.
- Deltoidi laterali (`P-SMALL-YIELD`, `yieldSets` di `parameters/belowBand`): cedono serie al più basso tra petto, dorso e quadricipiti sotto la fascia, poi ai polpacci, se alla settimana non mancano più serie di prima; mai sotto 4. 905 → 475 piani. Corregge in parte il minimo di 8 serie del 29 novembre: da confermare (`C-SMALL-YIELD`).
- Chi comincia ripete gli stessi esercizi nella settimana (`P-BEGINNER-REPEAT`, `repeatInWeek`); `P-WEEK-VARIATION` vale dai sei mesi in su. Più di 18 esercizi diversi (14 a 2 giorni) 1538 → 177 piani.
- Superset (`P-SUPERSET-ONE-BARBELL`): mai due bilancieri, 971 → 0 piani. Leg extension e leg curl valgono come vicine (`sharedMachines`).
- «Massa e forza» (`P-BOTH-HEAVY`, `repsByGoal`): alzate principali a 4-6 ripetizioni dai sei mesi in su.
- Polpacci: al più 6 serie in una seduta (`sessionMaxByMuscle`). Good morning in coda ai candidati dello stacco.
- Carichi iniziali: uno stesso esercizio con ripetizioni diverse nella settimana fa la serie di prova solo dove le ripetizioni la reggono; altrove il carico si digita. I casi d’oro controllano la prima occorrenza.
- Peggiorano: spinta e tirata nella forza a 2 giorni (29 → 57 piani), quota pesante (150 → 211), squat due volte a settimana nella forza a 3 giorni da 45 minuti (0 → 35), rematore ripetuto (41 → 92), polpacci assenti a 2 giorni da 45 minuti (33 → 46), deltoidi laterali sotto 8 serie.
- Giudice: 13 criteri nuovi con la prova di mutazione. Fonti nuove: Rhea 2003, Zourdos 2016, Costa 2021 (solo abstract). Conflitti aperti nuovi: `C-STRENGTH-NOVICE`, `C-SMALL-YIELD`, `C-BEGINNER-REPEAT`. Test nuovo `engine/test/flow/coach_review_test.dart`.

## 0.70.0 — 2026-12-24

Secondo parere sui piani: 45 piani letti alla cieca come un coach, poi confrontati con il giudice. Contratto invariato (3.11). Cambiano molti piani in casa e con i soli manubri, e quasi tutti quelli di forza. Numeri sui 7680 piani della matrice, prima e dopo, con lo stesso giudice (tabella completa in `docs/giudice-dei-piani.md`).

- Carico regolabile (`P-LOAD-REGULATED`): anche leg curl scivolato, hip thrust a una gamba, rematore inverso, abduzione su un fianco e Copenhagen sono riserve (`loadFallback`). Il leg curl scivolato era in 3698 posti della matrice, ora in nessuno: al suo posto il leg curl con manubrio. Non sono riserve trazioni e dip (cintura o macchina assistita) né gli addominali del finisher. La regola vale nel ciclo dopo (un leg curl fermo non lascia il posto a una riserva), con gli esercizi esclusi e per ogni esercizio aggiunto dopo la scelta (estensioni, enfasi, minimo di serie).
- «Sostituisci»: le riserve restano, ma dopo gli esercizi con il carico; se tra i sostituti dichiarati ci sono solo riserve si aggiungono quelli con il carico presi dalla KB, e il contrario se non resta altro.
- Forza (`P-STRENGTH-BACKOFF`): le serie di back-off vanno prima all’alzata di gara, poi ai rematori della sua seduta e alle varianti dello stesso schema (squat con fermo, Larsen press). Piani con l’alzata principale dietro 240 → 100.
- Rematori (`P-REPS-FLOOR`, scelta di design): mai sotto le 4-6 ripetizioni. Erano a 3-5 in 560 piani di forza. Le riserve multiarticolari senza carico (rematore inverso, hip thrust a una gamba) restano a 8-12.
- Durata: se le serie pesanti fanno uscire un isolamento da un superset, l’altro esercizio riprende il recupero intero; una seduta che così supera la durata si accorcia di nuovo, invece di far rifiutare il piano.
- Slot principale dello squat: con squat e leg press esclusi vengono prima hack squat, pendulum, front e belt squat, poi il goblet, che si ferma presto per il peso da tenere in mano.
- Peggiorano: spinta e tirata oltre 1,6 a 1 (17 → 29 piani, forza a 2 giorni e 4 giorni da 45 minuti: la serie che andava al rematore ora è della panca), glutei nelle sedute corte in casa (il leg curl con manubrio non li allena come quello scivolato) e zona lombare due giorni di fila (82 → 86: il rematore inverso non la caricava).
- Enfasi: i posti applicati nella matrice dell’enfasi scendono da 960 a 937, soprattutto a 2 giorni da 45 minuti in casa (10 → 0), dove ogni muscolo è già sotto il minimo.
- Giudice: criterio nuovo `main_lift_behind` con la sua prova di mutazione; prove di mutazione di `unregulated_load` per ognuna delle cinque riserve nuove. Fonti nuove: Tsaklis 2015, Fenwick 2009.

## 0.69.0 — 2026-12-24

Quarto giro della revisione dei piani, letti uno a uno come farebbe un coach. Contratto invariato (3.11). Cambiano molti piani generati. Numeri sui 7680 piani della matrice, prima e dopo, con lo stesso giudice (tabella completa in `docs/giudice-dei-piani.md`).

- Carico regolabile (`P-LOAD-REGULATED`): nordic curl, glute-ham raise, reverse nordic, sissy squat e piegamenti a presa stretta sono riserve (`loadFallback`): entrano solo se la palestra non offre un esercizio con il carico per lo stesso schema. La regola di riserva vale ora per schema, non per tutto lo slot. Restano tra le alternative di «Sostituisci».
- Trazioni a corpo libero (`P-PULL-UP-CAPACITY`): `technicalDemand: high`, quindi chi comincia riceve prima lat machine, trazioni assistite o rematori.
- Tirate verticali diverse solo per la presa (`P-VARIANT-FAMILY`): famiglia `vertical_pull`, mai due nella stessa seduta. Sedute con tre esercizi dello stesso schema 130 → 25 piani.
- Taglio per la durata (`P-TIME-TRIM`, `P-FREQ-MIN-2`): l'unico esercizio che allena un muscolo grande in una seconda seduta esce dopo gli isolamenti dei muscoli piccoli, e petto e dorso restano in pari. Muscoli grandi una volta a settimana 277 → 194 piani.
- Forza (`P-STRENGTH-TIME`): le sedute di sola tirata hanno un secondo rematore o una seconda trazione pesante; niente back-off in una seduta che ha ancora meno di quattro esercizi; anche gli avanzati usano il tempo libero con 4 serie sui complementari per le gambe. Quota pesante sotto soglia 194 → 162 piani.
- Spinta e tirata (`P-PUSH-PULL`, scelta di design; `pushPull` in `parameters/belowBand`): se le serie di spinta superano 1,25 volte quelle di tirata e il dorso ha meno serie del petto, una tirata riceve serie. Il tempo viene da un superset, dalle croci, dalle distensioni non principali e dagli isolamenti, mai dalle alzate principali né dai multiarticolari per le gambe. Piani squilibrati 303 → 17: a 2 giorni e a 45 minuti, dove nessuno può più cedere.
- Superset (`P-SUPERSET-NEARBY`): il primo esercizio si sceglie guardando se il secondo può stare vicino. Superset tra posti lontani 764 → 503 piani.
- Minimo di fondo (`P-VOL-FLOOR`): se non c'è altro modo, petto, dorso, quadricipiti o femorali possono restare sotto il loro opposto delle serie di un isolamento; il tempo che avanza torna ai muscoli sotto la fascia.
- Enfasi (`P-EMPHASIS-TRADE`): se gli ultimi riempimenti portano un muscolo piccolo sopra uno grande che ha ceduto serie, l'enfasi si ricalcola sul piano completo.
- Esclusioni: se tra i candidati resta solo una riserva, vale un esercizio con il carico dello stesso schema da tutta la KB.
- Peggiorano: bicipiti e tricipiti con poche serie nelle sedute da 45 minuti (difetti `muscle_neglected` 2368 → 2557), sedute di forza con meno di quattro esercizi (160 → 215 piani) e i posti dell'enfasi (da 996 a 960 nella matrice dell'enfasi, soprattutto a 6 giorni).
- Giudice: criteri nuovi `unregulated_load` e `strength_muscle_low`, ognuno con la sua prova di mutazione. Fonti nuove: Soga 2021, Li 2025, Negrete 2013. Test nuovi `engine/test/flow/regulated_load_test.dart` e `push_pull_test.dart`.

## 0.68.0 — 2026-12-24

Sul tempo che non basta: richiesta di Vincenzo, tre punti (il terzo è nell'app). Contratto invariato (3.11). Cambiano i piani in cui un muscolo restava sotto il minimo; la forza no. Il minimo della fascia non è stato abbassato. Numeri sui 7680 piani della matrice, prima e dopo, con lo stesso giudice (tabella completa in `docs/giudice-dei-piani.md`).

- Recuperi più corti solo quando serve (`P-REST-SHORT`, scelta di design su Singer 2024): se con i recuperi di sempre un muscolo resta sotto il minimo, isolamenti a 60 secondi (prima 90) e superset con un isolamento a 90 (prima 120), solo nelle sedute che altrimenti non starebbero nel tempo e solo se così manca meno lavoro. I multiarticolari tengono il loro recupero. Valori in `shortRest` delle prescrizioni; gli esercizi citano la motivazione nuova `REST-SHORT`.
- Nessun muscolo trascurato (`P-VOL-FLOOR`; soglia da Iversen 2021, 4 serie a settimana per muscolo per chi ha poco tempo): prima di tutto ogni muscolo della fascia arriva a 4 serie, con due esercizi leggeri in superset o con le serie di chi ne ha di più. Chi cede resta sopra 4 e, tranne che per un muscolo senza nessuna serie, sopra il suo opposto; nessun multiarticolare esce. Muscoli senza nessuna serie 534 → 84 piani, solo due sedute da 45 minuti.
- Serie a chi ne ha bisogno (`P-VOL-RAISE`): cede chiunque sia sopra il suo minimo, anche un muscolo grande, e riceve chiunque sia sotto. Un superset resta entro una serie di differenza (sbilanciati 256 → 129).
- Trapezi, avambracci e adduttori aspettano la fine se un muscolo grande è sotto il minimo (12 → 0).
- Zona lombare (`P-AXIAL-SESSION-CAP`): il tetto di 9 serie per seduta vale da subito anche per massa, definizione e forma generale (114 → 0).
- Piani con almeno un muscolo sotto la fascia 3047 → 2551; muscoli a meno di metà del minimo 2792 → 2368; voto medio 94,5 → 95,5. Restano sotto le due sedute a settimana, le tre fino a 60 minuti e quasi tutte le sedute da 45 minuti. Peggiorano di poco spinta e tirata (290 → 303), quadricipiti e femorali (129 → 132) e zona lombare due giorni di fila (75 → 79).
- Enfasi: trova posto in più profili (Upper/Lower da 60 minuti 33 → 53 su 126), qualcuno in meno nel full body a 3 giorni da 60 (11 → 3 su 144), dove quasi nessun muscolo ha serie da cedere.
- Nuova funzione `planShortfalls(plan, kb)`: i muscoli a cui in un piano manca almeno una serie per arrivare al minimo. La usa l'app per dirlo a chi sceglie sedute corte o pochi giorni.
- Test nuovo `engine/test/flow/short_time_test.dart`; baseline del giudice aggiornata.

## 0.67.0 — 2026-12-24

Trazioni e dip assistiti: il carico è un contrappeso (`P-ASSISTED-LOAD`, scelta di design). Campo nuovo `loading.assisted` nella KB e `assisted` su esercizio e alternative nel piano (contratto 3.11), scritto solo se vero: l'app scrive «assistenza» invece di «+20 kg», progredisce togliendo contrappeso e non conta come record un contrappeso più alto. Ogni piano ha `schemaVersion` `3.11`; esercizi, serie e carichi invariati.

## 0.66.1 — 2026-12-24

Testi inglesi delle motivazioni: «workout» al posto di «session», come nel glossario dell'app. Piani invariati, salvo il testo.

## 0.66.0 — 2026-12-24

Terzo giro della revisione dei piani chiesta da Vincenzo. Contratto invariato (3.10). Cambiano molti piani generati. I numeri sono difetti sui 7680 piani della matrice, prima e dopo, con lo stesso giudice (tabella completa in `docs/giudice-dei-piani.md`).

- Durata (`P-TIME-ESTIMATE`): gli esercizi a un lato alla volta (campo nuovo `perSide` su 42 esercizi: affondi, rematori con manubrio, alzate a un braccio) contano le ripetizioni due volte, circa mezzo minuto in più a serie. Prima la stima contava un lato solo e 16077 sedute su 6811 piani risultavano più corte del vero. Ora 0.
- Sedute fino a 60 minuti (`P-TIME-BOTH-SIDES`, scelta di design): tra isolamenti equivalenti passa davanti quello che allena i due lati insieme, così nello stesso tempo entrano più serie.
- Distensioni con lo stesso angolo (`P-VARIANT-FAMILY`, scelta di design): due panche piane o due inclinate, per esempio panca con manubri e floor press, non stanno più nella stessa seduta. 748 → 0. Se lo slot non offre altro si salta e il tempo va alle altre serie. Il Push B a 6 giorni e gli slot di forza hanno un candidato in più.
- Motivazioni: un esercizio non dice più insieme che la seduta ha ancora tempo e che non c'è posto per l'enfasi (335 → 0 nei profili larghi). Testo di `TIME-EXTEND` riscritto; `ADV-SUPERSET` non si aggiunge a `SUPERSET-FILL`.
- Forza (`P-STRENGTH-TIME`, scelta di design): con tempo libero stacco rumeno e hip thrust arrivano a 4 serie e i complementari tornano a 3 finché la quota pesante regge. Sedute con tempo che avanza 984 → 833, piani sotto la quota pesante 227 → 194. I recuperi non si allungano: oltre 3-4 minuti le fonti non danno un vantaggio chiaro.
- Peggiorano, quasi solo perché il tempo ora è quello vero: muscoli sotto la fascia 15157 → 16237, a meno di metà del minimo 2480 → 2792, spinta e tirata 194 → 290, muscoli grandi una volta a settimana 373 → 415, sedute con meno di 4 esercizi 76 → 163 (forza a 45 minuti).
- Casi d'oro 02, 05, 09 e 20 aggiornati, con il motivo in ogni file. Nel giudice il criterio nuovo `rationale_conflict` e la durata con i due lati; test nuovo `engine/test/flow/session_time_use_test.dart`.

## 0.65.0 — 2026-12-24

Secondo giro della revisione dei piani chiesta da Vincenzo: i piani stampati e letti come un coach. Per ogni difetto prima il criterio nel giudice, poi la correzione. Contratto invariato (3.10). Cambiano quasi tutti i piani generati. I numeri sono difetti sui 7680 piani della matrice, prima e dopo, con lo stesso giudice (tabella completa in `docs/giudice-dei-piani.md`).

- Esercizi quasi uguali (`P-VARIANT-FAMILY`, scelta di design; `parameters/exerciseChoice`): due calf a ginocchio teso, due croci o due alzate laterali non stanno più nella stessa seduta. Prima crescono le serie dell'esercizio che c'è, poi entra uno davvero diverso (calf da seduto accanto a quello in piedi). Vale anche per le varianti dello stacco rumeno nelle estensioni. 2141 → 0.
- Principianti (`P-BEGINNER-FAMILIAR`, scelta di design): chi si allena da meno di sei mesi riceve la versione comune di un esercizio; le varianti (alzata egiziana, curl Zottman, landmine press…) restano in Sostituisci. 10579 → 0.
- Superset praticabili (`P-SUPERSET-PRACTICAL`, scelta di design): avambracci mai in superset, stacchi mai in superset per chi comincia, un multiarticolare a cavi, macchina o bilanciere mai con un isolamento dell'altra metà del corpo. 1186 → 0.
- Polpacci (`P-CALVES-FLOOR`, scelta di design): nei full body a 2 e 3 giorni da 60 minuti entra sempre un calf da 3 serie. Piani con un muscolo senza nessuna serie 1049 → 542, solo a 45 minuti (`C-TIME-VOLUME`).
- Seduta A per prima (`P-SCHEDULE-A-FIRST`, scelta di design): nell'upper/lower a 4 giorni lunedì Upper A, mercoledì Lower A, giovedì Upper B, sabato Lower B, con le stesse ore di riposo di prima tra sedute per gli stessi muscoli. Con i giorni scelti dalla persona l'ordine resta A e poi B. Settimane aperte da una seduta B 3600 → 0.
- Forza (`P-STRENGTH-HEAVY-FIRST`, scelta di design): se le serie pesanti sono sotto la quota esce un isolamento che nella settimana ha un doppione e il tempo va alle serie di back-off. Piani sotto la quota 280 → 227.
- Volume: un muscolo grande sotto il minimo prende una serie da un muscolo piccolo che ne ha in più nella stessa seduta (`P-VOL-RAISE`); trapezi, avambracci e adduttori entrano dopo le serie degli altri. Muscoli a meno di metà del minimo 2683 → 2480. Qualche muscolo in più resta poco sotto la fascia (14370 → 15157).
- Tetto (`P-VOL-BAND-CAP`): un muscolo che lavora di riflesso può cedere mezza serie se è l'unico modo di rientrare. Oltre il tetto 39 → 0.
- Enfasi (`P-EMPHASIS-SETS`): se il posto del distretto ha solo esercizi quasi uguali a quelli della seduta, diventa serie in più. I distretti che cedono serie restano quelli decisi il 29 novembre.
- Slot: una riserva di un altro schema entra solo se non resta altro dello schema dello slot. Full body a 3 giorni: flessione del ginocchio anche nella terza seduta.
- Sostituisci: le alternative allenano sempre lo stesso muscolo (941 → 0) e nessun esercizio resta senza (54 → 0); i piegamenti stretti non propongono più i piegamenti normali.
- Testi: in inglese «target RIR 2» al posto di «target 2 RIR»; apostrofi tipografici in ogni nome e testo per l'utente. Il validatore rifiuta quelli dritti.
- Validatore: controlla famiglie e varianti; la simulazione statica dei casi d'oro conosce le famiglie e le serie in più. Casi d'oro 05, 09, 11, 12, 14 e 18 aggiornati, con il motivo in ogni file.
- Peggiorano di poco: doppioni nella settimana 143 → 216 (chi comincia ripete l'esercizio comune), spinta e tirata 160 → 194, zona lombare due giorni di fila 58 → 81, sedute con tempo che avanza 871 → 984 (quasi tutte con la forza a 75 e 90 minuti).

## 0.64.0 — 2026-12-23

Revisione completa del motore e del giudice dei piani, chiesta da Vincenzo. Il giudice è stato riscritto e ha trovato i difetti; le correzioni sono nel motore e nella KB. Il piano passa al contratto 3.10. Cambiano quasi tutti i piani generati. I numeri sono dello stesso giudice sui 7680 piani della matrice, prima e dopo (tabella completa in `docs/giudice-dei-piani.md`).

- Giudice: da 8 a 49 criteri, divisi in errori (mai accettabili, a zero) e avvisi (compromessi, non possono peggiorare). Voto da 0 a 100 per area, elenco dei piani peggiori, stampa di un piano come lo legge un coach. Profili larghi con ogni campo del profilo (enfasi, zone, esclusi, carichi, giorni, attrezzature parziali, ciclo precedente), con copertura a coppie o a terne e fuzz ripetibile. Voto medio dei piani 90,7 → 95,0, minimo 47,7 → 60,8.
- Tempo che resta (`P-VOL-RAISE`, scelta di design): un muscolo sotto il minimo riceve una serie in più su un esercizio che c'è già, fino a 4; poi i minuti che restano vanno ai muscoli grandi. Muscoli sotto la fascia 16302 → 14370, a meno di metà del minimo 4211 → 2683.
- Superset per far posto (`P-SUPERSET-TRIM`, scelta di design): prima di togliere serie, due esercizi leggeri per muscoli diversi vanno in superset, al più 2 per seduta. Mai due esercizi limitati dalla presa (855 → 0) e mai lo stesso muscolo nei due (108 → 0).
- Estensioni (`P-TIME-EXTEND`): entra per prima quella che riduce di più il deficit per minuto; un muscolo piccolo già nella fascia non supera i grandi. Muscoli grandi scoperti con braccia o polpacci in eccesso 152 → 12.
- Numero di esercizi (`P-SESSION-MAX-EXERCISES`, scelta di design): al più 10 per seduta, 9 per chi ha meno di sei mesi, oltre all'addome. Prima una Full A da 90 minuti arrivava a 14; sedute oltre il massimo 1997 → 0.
- Zona lombare (`P-AXIAL-SESSION-CAP` e `P-AXIAL-DAY-BEFORE`, scelte di design): le serie di back-off si fermano a 9 serie che la caricano nella stessa seduta (451 → 117); nei piani a 5 e 6 giorni il rematore principale prima delle gambe ha il petto appoggiato (1030 → 58).
- Forza (`P-STRENGTH-BACKOFF`): i rematori crescono con le distensioni e non escono per primi. Spinta e tirata squilibrate, in tutti gli obiettivi, 945 → 160.
- Taglio (`P-TIME-TRIM`): fuori dalla forza un esercizio principale può scendere a 3 serie prima che un pattern esca dalla settimana. Oltre il tetto (`P-VOL-BAND-CAP`) può uscire un esercizio intero: 208 → 39.
- Ordine (`P-ISOLATION-SPREAD`, scelta di design): due isolamenti per lo stesso muscolo non stanno uno dopo l'altro se un altro li separa (825 → 16); un multiarticolare arrivato in coda passa prima dell'isolamento per lo stesso muscolo.
- Enfasi senza posto (`P-EMPHASIS-SETS`, scelta di design): il distretto riceve serie agli esercizi che ha già, con la motivazione nuova `EMPHASIS-SETS` (livello `session`). I piani in cui l'enfasi dà almeno una serie in più passano dal 53% al 70% (a 45 minuti dal 18% al 47%).
- Rampa (`P-VOL-RAMP`): se il tempo è già tutto usato, la rampa parte da qualche serie in meno e le riprende dalla settimana 3.
- Principianti (`P-BEGINNER-SIMPLER`): se uno slot ha solo esercizi tecnici se ne cerca uno più semplice nella KB; prima 47 profili larghi su 2531 ne avevano almeno uno. I piegamenti non si danno più a meno di 8 ripetizioni (`repsFloor`, `P-REPS-FLOOR`).
- Sostituisci (`P-SWAP-FALLBACK`, scelta di design): senza sostituti dichiarati eseguibili si offrono esercizi per lo stesso muscolo. Esercizi senza alternative 4443 → 54, alternative per un altro muscolo 4746 → 941.
- Template: trazione verticale prima dei rematori tra i candidati degli slot verticali; estensione per il dorso nei full body; leg curl nella Full B avanzata per la forza. Il calf raise su una gamba con manubrio può avere i parziali.
- Peggiora di poco la quota di serie pesanti con la forza (250 → 280 piani, tra il 52 e il 66% contro due terzi).
- Contratto 3.10, in ogni piano (regole 28 e 29 dell'app). `parameters.loadGuard` (`P-LOAD-STEP-MAX`, `P-LOAD-RECOMPUTE`): aumenti entro il 10%, altrimenti prima altre ripetizioni; un carico molto sbagliato si ricalcola entro il 25%. `parameters.layoff` (`P-LAYOFF`): dopo 21, 42 e 84 giorni di pausa si riparte con il 5, 10 e 15% in meno. `barKg` sugli esercizi con una barra propria (`P-EXERCISE-BAR`, scelta di design): barra EZ 10 kg, landmine 0. `spareSets` sulle sedute (`P-SPARE-SETS`, scelta di design): quante serie la regola 8 può aggiungere restando nella durata scelta. `rirScaleTop` da 3 a 5, così chi ha un carico troppo leggero può dirlo.
- Motivazioni nuove `LOAD-STEP`, `LOAD-RESET`, `LOAD-CORRECTION`, `LOAD-RAISE` e `LAYOFF`; fonti nuove Halonen 2024 e McMaster 2013; Remmert ora con il riferimento della versione pubblicata.
- Casi d'oro 04, 05, 10, 13 e 18 aggiornati, con il motivo in ogni file. Test nuovi: `engine/test/judge/judge_mutation_test.dart` e `engine/test/flow/session_fill_test.dart`.

## 0.63.0 — 2026-12-23

Otto difetti trovati dalla scansione del motore del 23 dicembre, correzioni approvate da Vincenzo. I piani senza limitazioni e senza enfasi non cambiano, tranne la lista delle alternative e i testi delle motivazioni (3840 piani confrontati con la 0.62.0).

- Esercizi esclusi (`P-EXCLUDED-EXERCISE`): uno slot in cui restano solo esercizi già nella seduta non li ripete più, anche quando è stata l'esclusione a spostarli lì.
- Accosciata con i soli manubri (`P-SQUAT-RESERVE`, scelta di design): se esclusi e zone da proteggere tolgono ogni accosciata, entra un affondo o uno step-up con i manubri. Le riserve stanno in `parameters/limitations.yaml` (`reservesByPattern`) e non tra i candidati dei template, dove avrebbero cambiato anche i piani senza limitazioni. Senza goblet squat i quadricipiti scendevano fino a metà o a zero in 174 piani su 22076, ora in 2.
- Riscaldamento (`P-WARMUP-FIRST-COMPOUND`, scelta di design): il primo multiarticolare di ogni seduta si scalda sempre, qualunque ruolo abbia, e il tempo conta nella durata.
- Enfasi (`P-EMPHASIS-NO-LOSS`, scelta di design): il distretto scelto non ha mai meno serie che senza sceglierlo; con due distretti vale per entrambi. Il motore confronta il piano con e senza enfasi, prova ad aggiungere l'esercizio al piano completo e, se il distretto perde comunque serie, tiene il piano senza enfasi e cita `EMPHASIS-NO-ROOM`. Nella settimana più carica il distretto può restare pari, perché la rampa lo porta già al tetto. Su 4608 piani con un distretto, quelli con meno serie passano da 33 a 0.
- Quadricipiti nel piano a 6 giorni: due posti dell'enfasi in Gambe A e B, validi solo sotto il tetto della fascia (campo nuovo `onlyBelowCap`). Su 48 profili 19 hanno l'esercizio, 19 citano `EMPHASIS-NO-ROOM` e 10 la motivazione nuova `EMPHASIS-AT-CAP` (livello `session`); prima il piano non cambiava e non lo diceva.
- Alternative di Sostituisci: solo esercizi che si possono fare alle ripetizioni dello slot (`repsCeiling`, `repsFloor`). Lo stacco da terra non è più un'alternativa per uno slot a 8-12.
- Testi: `EMPHASIS-TRADE` non dice più che il muscolo resta nella parte alta della fascia; `EMPHASIS`, `EMPHASIS-NO-ROOM` ed `EXCLUDED-EXERCISE` corretti di conseguenza, in italiano e inglese.
- Profilo: lo schema ammette `weekdays` con 2 giorni (`minItems` 2), come il piano a 2 giorni.
- Matrice dell'enfasi: i 6 giorni passano da 126 a 144 posti; negli altri template qualche posto in meno, dove l'enfasi non dava serie in più.
- Test nuovo `engine/test/flow/limits_and_emphasis_test.dart`; nessun criterio del giudice cambia.

## 0.62.0 — 2026-12-23

Quattro difetti trovati dalla scansione del codice del 22-23 dicembre, correzioni approvate da Vincenzo. Contratto, template e parametri non cambiano.

- Mesociclo successivo (`P-NEXT-CYCLE-ROTATION`): ogni multiarticolare di `keep` ha un solo posto nella settimana e ogni slot al più un esercizio tenuto. Prima due slot con la stessa lista prendevano lo stesso esercizio e un altro, anche lui salito, spariva. Il posto è lo slot dove l'esercizio sta più avanti nella lista o uno in cui è tra gli equivalenti, assegnato in modo da tenerne il più possibile; negli altri slot si preferisce un equivalente non tenuto. Su 156 profili per la massa con tutti i multiarticolari in `keep`: cicli in cui uno sparisce e un altro raddoppia 74 → 14, esercizi persi 222 → 120 su 1806. Quelli che restano stanno nelle estensioni o in slot tolti per la durata, che `keep` non governa.
- Zone da proteggere ed esclusi (`P-PROTECT-AREA`, `P-EXCLUDED-EXERCISE`): se lasciano in uno slot solo esercizi già nella seduta, lo slot si salta e il volume si recupera con le estensioni. Prima il goblet squat compariva due volte nella stessa seduta con il ginocchio da proteggere, a casa o con soli manubri.
- Glute-ham raise: `equipment: bodyweight` (resta `requires: machines`), come il nordic curl. L'app aggiunge ripetizioni e non più «+2,5 kg» (regola 20).
- Superset: lettere A, B, C sempre nell'ordine della seduta, anche dopo un superset di riempimento o un taglio per la durata.
- Test nuovo `engine/test/flow/next_cycle_keep_test.dart`; nessun criterio del giudice peggiora.

## 0.61.0 — 2026-12-18

Parziali in allungamento per gli avanzati, fase 4 della roadmap dei programmi per livello (via di Vincenzo del 18 dicembre: niente specializzazione, basta l'Enfasi; specifica approvata, `docs/superpowers/specs/2026-12-18-parziali-allungamento-design.md` dell'app; registrazione scelta: solo etichetta «+ Parziali», nessuna riga in più).

- Piano `3.9` (copia dello schema in `kb/contract/plan.schema.json`): `lastSet` può valere `lengthened_partials`, `parameters.intensityTechniques.partialReps` (4-6). Il motore scrive `3.9` quando il piano ha almeno una tecnica dell'ultima serie, quindi per gli avanzati da 3 a 6 giorni (non con la forma generale né a 2 giorni); gli altri piani restano come prima.
- Fonti nuove: Larsen e altri 2025 (due RCT sui polpacci, non allenati e allenati, tier 3, CC BY 4.0). Principio nuovo `P-LENGTHENED-PARTIALS` (evidenza bassa, provvisorio): dopo l'ultima ripetizione completa, 4-6 ripetizioni parziali nella metà allungata del movimento, senza pausa; Nippard (Min-Max p. 18, Pure Bodybuilding 2 p. 11, Muscle Ladder pp. 104-105) come pratica. `P-FULL-ROM`, `P-MUSCLE-LENGTH` e `P-TIME-TECHNIQUE` riscritti per citarlo.
- Esercizi: campo nuovo `lengthenedPartials`, vero su 25 isolamenti dove la parte allungata è sicura e chiara (leg curl, leg extension, calf raise, croci, alzata laterale al cavo, curl inclinato, Scott e dietro il corpo, estensione al cavo sopra la testa, pulldown a braccia tese, pullover alla macchina). Un esercizio senza il campo, scelto in uno slot con i parziali, fa la serie a cedimento.
- Template avanzati (solo slot di complementari da soli in un blocco, al più 2 tecniche per seduta come prima): 4 giorni Upper A petto e polpacci (prima cedimento), 3 giorni Full A leg curl (prima drop set), 6 giorni Gambe A polpacci (prima drop set) e Pull B curl (prima myo-reps), 5 giorni Lower polpacci (prima drop set). Motivazione nuova `ADV-PARTIALS` (livello `set`).
- Tempo: `techniqueMinutes.lengthened_partials` vale **0**, non 1 come diceva la specifica: 4-6 parziali senza pausa durano meno di mezzo minuto e continuano la stessa serie; con 1 il giudice peggiorava (muscoli sotto la fascia 16303 → 16335).
- Conflitto `C-PARTIALS-AFTER-FAILURE` (aperto): parziali dopo il cedimento contro il RIR minimo e la fatica, da rivedere con un coach.
- Giudice (7680 piani): muscoli sotto la fascia: piani 3770 → 3745, difetti 16303 → 16302; gli altri criteri invariati. Test nuovo `engine/test/flow/lengthened_partials_test.dart`.

## 0.60.0 — 2026-12-18

Volume che si adatta e scarico anticipato, fase 3 della roadmap dei programmi per livello (via di Vincenzo del 18 dicembre, «Procediamo con gli intermedi»; scelta «Prestazioni + domanda all'avvio»; specifica approvata, `docs/superpowers/specs/2026-12-18-intermedi-design.md` dell'app). Il motore scrive solo i parametri: le regole vivono nell'app (regole 25 e 26). Sedute ed esercizi non cambiano.

- Piano `3.8` (copia dello schema in `kb/contract/plan.schema.json`): gruppi facoltativi `parameters.volumeAdapt` (`fromWeek` 2, `step` 1, `maxUp` 3, `maxDown` 2, `minSetsPerExercise` 2) ed `parameters.earlyDeload` (`fromWeek` 2, `missedExercises` 3). Il motore li scrive, e scrive `3.8`, solo per chi si allena da almeno sei mesi, con ogni obiettivo; i piani dei principianti restano `3.6` (`3.7` con forma generale e definizione).
- Fonte nuova: Hickmott e altri 2022 (meta-analisi sull'autoregolazione di carico e volume, tier 2). Principi nuovi, di design e provvisori: `P-VOL-ADAPT` (le serie di un muscolo salgono o scendono di una a settimana secondo prestazioni e indolenzimento, entro +3/-2 e dentro la fascia; Israetel pp. 157-160, Helms pp. 217-218) e `P-EARLY-DELOAD` (con tre o più esercizi mancati in una settimana l'app propone lo scarico la settimana dopo, che chiude il ciclo).
- Motivazioni nuove `VOL-ADAPT` (livello `session`, valori `muscle` e `delta`) ed `EARLY-DELOAD` (livello `mesocycle`), nel piano solo con i loro gruppi.
- Conflitto `C-VOL-ADAPT-EVIDENCE` (aperto): prove scarse sulla regolazione del volume, soglie di design, da rivedere con un coach.
- Giudice (7680 piani): nessun criterio cambia. Test nuovo `engine/test/flow/adaptive_volume_test.dart`.

## 0.59.0 — 2026-12-18

Obiettivi «Forma generale» e «Definizione», fase 2 della roadmap dei programmi per livello (via di Vincenzo del 18 dicembre; scelta A sul volume della forma generale, «fascia leggera 6-10»; poi la richiesta di Vincenzo di quattro obiettivi: massa, definizione, forma generale e forza). Profilo 1.10 e piano 3.7 solo con i due obiettivi nuovi; per massa, forza ed entrambi i piani cambiano solo dove il baratto delle estensioni toglieva l'ultima distensione sopra la testa (vedi sotto).

- Profilo `1.10`: `goal` può valere `general_fitness` (copia dello schema in `kb/contract/profile.schema.json`). Piano `3.7`: `goal` `general_fitness`; il motore scrive `3.7` solo con quell'obiettivo, gli altri piani restano `3.6`.
- Fonti nuove: OMS 2020 (Bull e altri, linee guida sull'attività fisica) e ACSM 2009 (Ratamess e altri, modelli di progressione), tier 1. Principi nuovi, provvisori: `P-GENERAL-FITNESS` (prescrizione e mesociclo) e `P-VOL-GENERAL` (6-10 serie per muscolo a settimana).
- Prescrizione `general_fitness`: principale e complementari 3 × 8-12, isolamenti 2 × 10-15, recuperi da 60 a 120 s, finisher dell'addome come nelle altre; nessuna rampa del volume.
- Fascia per obiettivo (`belowBand.engineConstraints.bandByGoal.general_fitness`: 6-10), scritta come `bandMin` e `bandMax` del piano; mesociclo per obiettivo (`mesocycle.weeksByGoal.general_fitness`: RIR 3, 3, 2, 2 e scarico). Motivazione nuova `GENERAL-FITNESS` (livello `mesocycle`), nel piano solo con quell'obiettivo.
- Template: `full_body_2d`, `full_body_3d`, `upper_lower_4d` e `ppl_ul_5d` valgono anche per `general_fitness`, per ogni livello: chi si allena da più di 2 anni ha i template di base, senza tecniche dell'ultima serie né piano a 6 giorni (non coperto). Nell'`upper_lower_4d` la distensione sopra la testa resta a 8-12 (niente `repsOverride` 6-8).
- Conflitto `C-GENERAL-FITNESS-VOLUME` (risolto, scelta di Vincenzo): la fascia 6-10 contro le 10 serie di `P-VOL-MIN-10`.
- Estensioni (`P-TIME-TRIM` con `P-PATTERNS`): quando un'estensione di un muscolo grande prende serie agli altri esercizi della seduta, l'ultimo multiarticolare di un pattern nella settimana non esce più. Toglie i 41 piani a 2 giorni da 45 minuti senza distensione sopra la testa (in cambio 8 difetti di volume sotto la fascia in più tra massa ed entrambi).
- Definizione (`goal` `fat_loss`, profilo `1.10`, piano `3.7`): fonti nuove Murphy e Koehler 2022 (meta-analisi sul deficit energetico, tier 2) e Roth e altri 2022 (revisione sul volume per tenere la massa magra, tier 3); principio nuovo `P-FAT-LOSS` (provvisorio): stessi template, carichi, ripetizioni, RIR e tecniche della massa, fascia 10-12 serie per muscolo a settimana per ogni livello (`bandByGoal.fat_loss`, solo `bandMax`: il minimo resta 10) e nessuna rampa del volume (prescrizione nuova `advanced_fat_loss`, copia di `advanced_muscle_gain` senza `rampRoles`). Motivazione nuova `FAT-LOSS` (livello `mesocycle`, dice che il grasso si perde soprattutto con l'alimentazione), nel piano solo con quell'obiettivo. Conflitto `C-FAT-LOSS-VOLUME` (aperto, proposta da confermare). Nessun consiglio su dieta o cardio nel piano.
- Giudice (4680 → 6120 piani, i 1440 nuovi sono di «Forma generale», con il minimo 6): muscoli sotto la fascia 10388 → 11336 (piani 2266 → 2732; 940 difetti nei piani nuovi, quasi tutti a 2 giorni e polpacci a 45 minuti), frequenza sotto 2: 464 → 460, pattern mancanti 41 → 0, esercizi ripetuti nella settimana 206 → 236 (30 nei piani nuovi); gli altri criteri invariati. Test nuovo `engine/test/flow/general_fitness_test.dart`.
- Giudice con la definizione (6120 → 7680 piani, i 1560 nuovi sono di «Definizione»): muscoli sotto la fascia 11336 → 16303 (piani 2732 → 3770, come i piani per la massa corrispondenti), sopra il tetto 0 → 208 (122 piani, tutti avanzati a 5 e 6 giorni: i template danno già di base 13-14 serie a petto, bicipiti o glutei e il taglio non scende sotto 2 serie per esercizio), frequenza sotto 2: 460 → 603, esercizi ripetuti 236 → 281. Test nuovo `engine/test/flow/fat_loss_test.dart`.

## 0.58.0 — 2026-12-17

Piano a 2 giorni per tutti i livelli, terzo passo della fase 1 della roadmap dei programmi per livello (scelta di Vincenzo del 17 dicembre, «Sì, tutte e tre»). Profilo 1.9; i piani degli altri profili non cambiano.

- Profilo `1.9`: `daysPerWeek` può valere 2, per ogni livello (copia dello schema in `kb/contract/profile.schema.json`).
- Template nuovo `full_body_2d` (principio di design `P-SPLIT-FULL-BODY-2D`, provvisorio): Full body A il lunedì e Full body B il giovedì. A: panca (principale), rematore, squat (principale), stacco rumeno; B: seconda spinta, trazione verticale, secondo squat, stacco, distensione sopra la testa, più gli isolamenti. Petto, dorso, quadricipiti e glutei due volte a settimana (`P-FREQ-MIN-2`). Con la forza panca e squat compaiono due volte e lo stacco da terra è il principale di B (`P-STRENGTH-STRUCTURE`). Estensioni nell'ordine dei muscoli più spesso sotto la fascia (quadricipiti, dorso, petto, braccia), alzate laterali garantite da 60 minuti; superset brevi fino a 60 minuti; posti dell'enfasi per i sei distretti.
- Conflitto `C-TWO-DAYS-VOLUME` (risolto, scelta di Vincenzo): in due sedute non tutti i muscoli arrivano alle 10 serie di `P-VOL-MIN-10`, e a 45-60 minuti un muscolo grande può restare in una sola seduta; meglio un piano che si riesce a seguire. L'app lo dice nel riepilogo dell'onboarding.
- Matrici: la matrice dei profili passa da 360 a 468 (tutti coperti), quella dell'enfasi da 1008 a 1260; test nuovo `engine/test/flow/full_body_2d_test.dart`.
- Giudice (3600 → 4680 piani, i 1080 nuovi sono a 2 giorni; per gli altri piani nessun criterio cambia): muscoli sotto la fascia 4994 → 10388 (piani 1546 → 2266), frequenza sotto 2: 98 → 464 (piani 94 → 350), pattern mancanti 0 → 41 (avanzati a 45 minuti senza la distensione sopra la testa), tutto nei piani a 2 giorni e dichiarato in `C-TWO-DAYS-VOLUME`; gli altri criteri invariati.

## 0.57.0 — 2026-12-17

Progressione lineare dei principianti, secondo passo della fase 1 della roadmap dei programmi per livello (scelta di Vincenzo del 17 dicembre, «Sì, tutte e tre»). Contratto del piano 3.6; cambiano i piani generati di tutti per la versione e il gruppo nuovo, gli esercizi solo per chi si allena da meno di sei mesi.

- Principio nuovo `P-LINEAR-NOVICE` (provvisorio; Helms, Pyramid v2 Training, pp. 106–108 e 211–212): il principiante aggiunge carico sui multiarticolari a ogni seduta riuscita, gli isolamenti restano in doppia progressione.
- Gruppo `linearProgression` (`ruleId` `LINEAR-LOAD`, provvisorio), scritto in ogni piano come `parameters.linearProgression`; motivazione nuova `LINEAR-LOAD` (livello `set`, con `stepKg`), nel piano solo se un esercizio la cita.
- Esercizi: con `experience` `under_6_months` i multiarticolari (`mechanics: compound`) con attrezzo diverso da `bodyweight` hanno `progression: linear` e citano `LINEAR-LOAD`. La regola (regola 24 dell'app: un passo in più a seduta riuscita, uscita per sempre al primo stallo) sta nell'app.
- Piani `schemaVersion` `3.6`. Giudice invariato (la scelta degli esercizi e il volume non cambiano).

## 0.56.0 — 2026-12-17

Fascia di volume per livello, primo passo della roadmap dei programmi per livello (fase 1, principianti; scelta di Vincenzo del 17 dicembre). Il contratto non cambia; cambiano alcuni piani generati, solo per chi si allena da meno di sei mesi.

- Tetto della fascia per chi ha meno di sei mesi: `belowBand.engineConstraints.bandMaxByExperience.under_6_months` 12 (Helms, Pyramid v2 Training, p. 212: 10-12 serie per muscolo a settimana per i principianti, 13-15 per gli intermedi), scritto anche come `bandMax` del piano. Il minimo resta 10 (`P-VOL-MIN-10`, ACSM 2026). `P-VOL-BAND-CAP` cita la fonte nuova.
- Estensioni con meno serie: con un tetto del livello più basso di quello generale, un'estensione che con le serie del ruolo supererebbe il tetto entra con meno serie, fino a `timeBudget.minSetsPerExercise`, invece di saltare (per esempio l'hip thrust con 2 serie invece di 3). Con il tetto generale o più alto il comportamento non cambia: il margine sopra la fascia resta all'enfasi.
- Taglio al tetto (`trimToCap`, ultimo passo del volume, solo con un tetto del livello più basso di quello generale): un muscolo ancora sopra il tetto nella settimana più carica perde una serie alla volta da uno slot non principale che lo allena (prima la rampa, poi le serie fino al minimo per esercizio, poi un'estensione intera), senza portare un altro muscolo sotto il minimo; i muscoli dell'enfasi e le estensioni garantite non si toccano.
- Giudice (prima → dopo): muscoli sotto la fascia 5050 → 4994 (piani 1586 → 1546), esercizi ripetuti nella settimana 218 → 206 (piani 198 → 186); oltre il tetto resta 0 anche con il tetto nuovo (senza le due correzioni sarebbero stati 350 difetti in 322 piani); gli altri criteri invariati.

## 0.55.0 — 2026-12-17

I tre punti aperti del giudice dei piani (scelta di Vincenzo del 17 dicembre: polpacci sotto la fascia, sedute corte limitate dal tempo, sedute con 11,5-12 serie per muscolo) e la revisione completa del motore con il giudice. Il contratto non cambia; cambiano alcuni piani generati.

- Tetto per seduta (`P-VOL-SESSION-CAP`, ora usato dal motore; `belowBand.sessionMaxPerMuscle` 11): riempimenti, estensioni e rampa del volume non portano un muscolo oltre 11 serie frazionarie nella stessa seduta (Remmert 2025, preprint). L'enfasi, scelta della persona, ne è esclusa; con l'obiettivo forza non vale. Sedute oltre il tetto: da 180 piani a 0.
- Superset di riempimento (`P-SUPERSET-FILL`, principio nuovo, provvisorio, scelta di design; Zhang 2025): dopo l'enfasi e la rampa, un'estensione di isolamento che da sola non entra nella durata va in superset con un isolamento o un complementare leggero della seduta, per muscoli diversi, con attrezzi vicini e senza drop set o myo-reps; mai con un principale o un multiarticolare pesante. Tra i candidati si sceglie solo tra gli equivalenti del template (le riserve in coda, come il calf seduto, restano fuori). Motivazione nuova `SUPERSET-FILL` (livello `session`) sui due esercizi.
- Taglio per la durata (`P-TIME-TRIM` con `P-PATTERNS`): l'ultimo multiarticolare di un pattern nella settimana (per esempio l'unico stacco del full body a 3 giorni da 45 minuti) perde serie come gli altri ma esce solo se non c'è altro da togliere. Settimane senza un pattern fondamentale: da 62 piani a 0; in cambio, nelle stesse sedute da 45 minuti, glutei o femorali restano allenati in una sola seduta in più piani (frequenza sotto 2: 70 → 94), compromesso `C-TIME-VOLUME`.
- Giudice (prima → dopo, revisione completa sui 3600 piani): muscoli sotto la fascia 5702 → 5050 (piani 1814 → 1586), serie per muscolo in una seduta oltre il tetto 186 → 0, pattern mancanti 62 → 0, frequenza sotto 2: 70 → 94 (vedi sopra), esercizi ripetuti nella settimana 212 → 218 (l'hip thrust con manubrio in più sedute a 90 minuti con i soli manubri, dove l'alternativa libera è una riserva). Oltre il tetto settimanale, isolamenti prima dei multiarticolari e gambe pesanti in giorni consecutivi restano a 0.
- Caso d'oro 11 (avanzato, 5 giorni, 90 minuti, casa): `rampSetsAtLeast` da 30 a 28, perché il tetto per seduta ferma la rampa dove il muscolo è già a 11 serie.

## 0.54.0 — 2026-12-16

Zone da proteggere ed esercizi esclusi (seconda parte della scelta di Vincenzo «Giudice dei piani, poi limitazioni», opzione A del 16 dicembre). Profilo del contratto 1.8; i piani di chi non dichiara limitazioni restano identici.

- Profilo 1.8: `protectedAreas` (spalla, gomito, polso, schiena bassa, anca, ginocchio) ed `excludedExercises` (id degli esercizi), facoltativi, ammessi con ogni `schemaVersion`. Un id sconosciuto si ignora.
- Esercizi: campo facoltativo `jointStress` (zone che l'esercizio carica in modo importante rispetto agli equivalenti), assegnato a 66 dei 186 esercizi con le regole della specifica `docs/superpowers/specs/2026-12-16-zone-ed-esclusi-design.md` (scelta di design, da rivedere con il coach).
- Motore: gli esclusi non compaiono mai, né negli slot né in estensioni, riempimenti, enfasi e alternative; se escludono tutti i candidati di uno slot, lo slot si salta. Con una zona protetta gli esercizi che la caricano si tolgono dai candidati finché ne resta uno, anche tra le alternative. Motivazioni nuove `PROTECT-AREA` ed `EXCLUDED-EXERCISE` (livello `session`) sugli esercizi dove la scelta tra gli equivalenti ne ha tenuto conto; gruppo `limitations` (`target: engine`).
- Principi nuovi, provvisori: `P-PROTECT-AREA` (Kolber 2010, Escalante 2017, Escamilla 2001, Johan Ramirez 2022: fonti nuove, revisioni lette nell'abstract) e `P-EXCLUDED-EXERCISE` (ACSM 2026 e scelta di design).
- Verifica (`engine/test/judge/limitations_test.dart`, 360 profili dell'onboarding): nessun piano rifiutato; esercizi che caricano la zona protetta, sommati su tutti i piani, spalla 1271 → 484 (con soli manubri ogni spinta sopra la testa la carica), gomito 529 → 20, polso 230 → 74, schiena bassa 900 → 0, anca 199 → 34 (adduttori), ginocchio 902 → 0. Con le zone protette crescono gli esercizi ripetuti nella settimana (meno candidati), con molti esclusi anche i muscoli allenati una volta sola: è il prezzo della scelta della persona.

## 0.53.0 — 2026-12-16

Giudice dei piani (scelta di Vincenzo del 15 dicembre, «Giudice dei piani, poi limitazioni»): un controllo automatico che legge ogni piano come un coach e le correzioni ai difetti che ha trovato. Il contratto non cambia; cambiano alcuni piani generati.

- Giudice (`engine/test/judge/`, `engine/tool/plan_judge.dart`, vedi `docs/giudice-dei-piani.md`): 3600 piani (ogni profilo dell'onboarding per 10 semi di variante) giudicati su otto criteri, ognuno con il suo principio: muscolo sotto la fascia (`P-VOL-MIN-10`), oltre il tetto, troppe serie per muscolo in una seduta (`P-VOL-SESSION-CAP`, principio nuovo, provvisorio, solo per le eval; Remmert 2025, fonte nuova, preprint), frequenza sotto 2 (`P-FREQ-MIN-2`), pattern mancante (`P-PATTERNS`), isolamento prima di un multiarticolare (`P-EXERCISE-ORDER`), gambe pesanti in giorni consecutivi (`P-RECOVERY-48H`), esercizio ripetuto quando un equivalente libero c'è (`P-WEEK-VARIATION`). Il test `plan_judge_test` fallisce se un criterio peggiora rispetto a `test/judge/baseline.json`.
- Ordine degli esercizi (`P-EXERCISE-ORDER`): con la forza `byGoal` trasforma alcuni isolamenti in multiarticolari (lo stacco rumeno al posto del leg curl) e questi finivano dopo un isolamento; ora i blocchi multiarticolari vengono prima, nell'ordine in cui stavano. Estensioni e riempimenti contano come multiarticolare anche un esercizio multiarticolare in uno slot di isolamento. Isolamenti prima di un multiarticolare: da 506 piani a 0.
- Meno doppioni nella settimana: il rematore con manubrio con appoggio al petto entra tra i candidati della trazione orizzontale in Upper B del 4 giorni (intermedio e avanzato) e nel 6 giorni, così il rematore con manubrio non si ripete quando la palestra ha un'alternativa. Doppioni evitabili: da 946 a 212 (quelli che restano sono limiti del catalogo con i soli manubri o a casa).
- Full body a 3 giorni da 60 minuti: i superset brevi delle sedute corte (`P-SUPERSET-SHORT`) valgono fino a 60 minuti invece che 45, perché tre sedute devono allenare tutto il corpo. Serie della settimana per principianti e intermedi da 55 a 62; dorso e tricipiti tornano nella fascia in 120 dei 180 profili che ne erano sotto; bicipiti, glutei e femorali restano sotto in alcuni profili (`C-TIME-VOLUME`). Scelta di Claude nell'incarico autonomo, da confermare con Vincenzo (decisione del 29 novembre: superset brevi fino a 45 minuti); si torna indietro rimettendo `upToDurationMin` a 45. Nel 4 e nel 5 giorni la soglia resta a 45: a 60 minuti toglieva posto all'enfasi.
- Totali del giudice (prima → dopo, con il controllo dei muscoli a zero serie): muscoli sotto la fascia 5962 → 5702 (i polpacci restano il deficit noto `C-CALVES-BAND`), pattern mancanti 72 → 62, frequenza sotto 2: 74 → 70, troppe serie per muscolo in una seduta 186 (11,5-12 contro 11, dentro l'incertezza del preprint, nessun limite nel motore).
- Matrice dei profili: con i soli manubri a 3 giorni da 60 minuti, enfasi sui quadricipiti, i femorali restano sotto la metà dei quadricipiti (`C-TIME-VOLUME`, eccezione nota); l'enfasi trova posto in più profili.

## 0.52.0 — 2026-12-13

Avanzati: più volume nello stesso tempo (opzione A, scelta di Vincenzo del 13 dicembre). Contratto del piano 3.5 (`parameters.volumeRamp`, `Exercise.rampSets`); cambiano solo i piani del livello avanzato (`over_2_years`), quelli di principianti e intermedi restano identici.

- Superset di due complementari antagonisti nei template avanzati con spinte e tirate (`P-SUPERSET-COMPOUND`, principio nuovo, provvisorio; Zhang 2025, Helms pp. 177-181): rematore e distensione sopra la testa in Upper A del 4 giorni e in Upper del 5 giorni, trazione dall'alto e distensione sopra la testa in Full B del 3 giorni. 120 s tra i giri (`compoundSupersetRestSeconds`, solo quando tutti gli slot del superset sono `secondary`; scelta di design), gli altri superset restano a 90 s. L'esercizio principale non entra nei superset dei template e due pattern pesanti delle gambe (squat, stacchi, affondi) mai nello stesso superset: lo controlla il validatore. Il 6 giorni non cambia. Conflitto `C-SUPERSET-COMPOUND-ADVANCED` con `P-SUPERSET-ANTAGONIST`, chiuso dalla scelta di Vincenzo.
- Superset delle sedute corte: nel 4 giorni la panca va in superset con la trazione dall'alto (la coppia con il rematore e quella di distensione e trazione non ci sono più, perché rematore e distensione sono già in superset); Full B del 3 giorni e Upper del 5 giorni perdono la loro coppia.
- Volume che sale (`P-VOL-RAMP`, principio nuovo, provvisorio; Enes 2024, fonte nuova, Pelland 2026, Helms pp. 59 e 211): gruppo `parameters/volumeRamp` (`fromWeek` 3, `ruleId` `VOL-RAMP`, provvisorio) e, nelle prescrizioni avanzate, `rampRoles` (`accessory`, `secondary`) e `rampSets` 1. Dalla settimana 3 all'ultima di carico, mai nello scarico, gli esercizi ammessi fanno una serie in più dove la seduta ha tempo e il muscolo ha posto sotto il tetto della fascia; motivazione `VOL-RAMP` (livello `session`). La settimana, la serie e i ruoli sono scelte di design. Il passo del motore che assegna `rampSets` (`addVolumeRamp`) viene dopo estensioni ed enfasi, quindi usa il tempo che resta: uno slot alla volta, prima i muscoli più lontani dal tetto, se la seduta resta nella durata scelta e nessun muscolo dell'esercizio (anche secondario) che conta nella fascia passa il tetto.
- Stima della durata sulla settimana più lunga (con le serie della rampa); le durate stimate degli avanzati restano entro la durata scelta a 45, 60, 75 e 90 minuti, 3, 4 e 5 giorni.
- Nessun multiarticolare ripetuto nella settimana degli avanzati (`uniqueCompoundsInWeek` nelle prescrizioni avanzate, estensione di `P-WEEK-VARIATION`): tra i candidati equivalenti di uno slot multiarticolare non si sceglie un esercizio già usato o riservato da un altro slot multiarticolare, finché ne resta uno. Lo stacco rumeno del 4 giorni non è più in Lower A e Lower B insieme.
- Misure (palestra completa, massa, settimana 4 contro la KB 0.51.0): 3 giorni da 90 minuti 94 serie contro 90, 4 giorni da 60 84 contro 80, 4 giorni da 75 105 contro 100, 5 giorni da 60 102 contro 97, 6 giorni da 60 115 contro 113; le sedute restano entro la durata scelta. A 60 minuti la rampa trova posto per 2 esercizi a settimana, a 75 e 90 minuti per molti di più; a 3 giorni da 60 minuti per uno in media e a volte per nessuno, perché estensioni ed enfasi hanno già usato il tempo. Nel 5 giorni da 60 il volume si sposta: dorso +3,5, petto −3, spalle e tricipiti −1,5 (il superset nuovo e lo scambio degli slot). L'intermedio a 4 giorni da 60 è identico.
- Casi d'oro: chiavi nuove `rampSetsAtLeast`, `noRampSets`, `durationWithRampWithinProfile`, `rampWithinBandMax` e `supersetsWithout` (vedi `kb/README.md`), nei casi avanzati 09-18 e, `noRampSets`, nei casi di principianti e intermedi. Nel caso 09 il minimo del petto resta 8 serie per la simulazione statica del validatore (il motore ne dà 10) e quello del dorso sale a 9. I 21 casi d'oro passano.

## 0.51.0 — 2026-12-12

Più esercizi per chi ha solo i manubri (proposta C della verifica di KB e motore, scelta di Vincenzo del 12 dicembre). Il contratto non cambia; cambiano alcuni piani generati e le alternative di Sostituisci. Catalogo da 182 a 186 esercizi, tutti con scheda tecnica provvisoria.

- Affondo laterale con manubri (`dumbbell_lateral_lunge`, quadricipiti con glutei e adduttori; Schoenfeld p. 216).
- Stacco rumeno sumo con manubrio (`dumbbell_sumo_romanian_deadlift`, femorali con glutei e adduttori; un programma di specializzazione, pp. 33 e 45).
- Rematore con manubrio a gomito largo (`elbows_out_dumbbell_row`, dorso alto e deltoidi posteriori; un programma di bodybuilding, p. 32).
- Panca con manubri a presa neutra (`neutral_grip_dumbbell_press`, petto e tricipiti; un programma per le braccia, p. 6).
- Entrano in coda ai gruppi intercambiabili dei template, accanto al loro gemello con i manubri, e come sostituti reciproci: con la palestra completa compaiono di rado, con i soli manubri e a casa spesso.
- Sulla matrice con 16 semi, palestra a soli manubri: esercizi ripetuti nella settimana da 5,1 a 4,0, esercizi diversi per piano da 24,0 a 25,2, esercizi diversi tra i semi da 39,7 a 42,3; serie della settimana da 77,1 a 77,6. L'enfasi della schiena a 4 e 5 giorni con i soli manubri ora trova un esercizio in più. I 21 casi d'oro passano.
- Proposti e non aggiunti: squat con due manubri ai fianchi (nessuna fonte del catalogo) e croci e rematore su panca inclinata (c'erano già).

## 0.50.0 — 2026-12-12

Ripetizioni diverse per esercizio (proposta A della verifica di KB e motore, scelta di Vincenzo del 12 dicembre). Il contratto non cambia; cambiano le ripetizioni dei piani per la massa (`muscle_gain` e `both`, anche avanzati). Forza e principali invariati.

- Polpacci a 12-15 ripetizioni negli isolamenti (`P-REPS-BY-MUSCLE`, principio nuovo, provvisorio; `repsByMuscle` del ruolo `accessory`). La proposta diceva 12-20 anche per deltoidi laterali e posteriori: sulla matrice dei profili una fascia fissa più alta allungava le sedute e toglieva serie ad altri esercizi, anche ai principali, quindi resta solo per i polpacci e solo fino a 15.
- Gli altri isolamenti alternano 8-12 e 10-15 nella settimana (`P-REPS-ROTATION`, principio nuovo, provvisorio; `repsRotation`): la prima volta che un muscolo primario torna in un isolamento lavora a 8-12, la seconda a 10-15, e così via. La stima della durata usa la fascia scritta nel piano, quindi niente sedute più lunghe del dichiarato.
- Conflitto `C-ISOLATION-REPS` con `P-RIR-ACCURACY` (tetto di 12 ripetizioni), chiuso dalla scelta di Vincenzo. Fonti: Lopez 2021, Schoenfeld (p. 109), un programma PPL a 6 giorni (pp. 36-40), ACSM 2026 (p. 863: la variazione sistematica non cambia in modo costante i risultati, quindi la rotazione è una scelta di varietà).
- Sulla matrice (240 profili per la massa): fasce di ripetizioni diverse nella settimana da 4,1 a 5,4 in media; serie totali della settimana invariate o in aumento (+0,25 in media, nessun profilo con meno serie); i 21 casi d'oro passano. Nell'upper/lower da 60 minuti l'enfasi trova meno posti (da 51 a 39 su 126) ma le serie totali non scendono.

## 0.49.0 — 2026-12-12

Sedute più varie ed efficaci, dalla verifica di KB e motore chiesta da Vincenzo il 12 dicembre. Il contratto non cambia; cambiano alcuni piani generati.

- Esercizi diversi nella stessa settimana (`P-WEEK-VARIATION`, principio nuovo, provvisorio): tra i candidati equivalenti di uno slot il motore preferisce quello che la settimana non usa ancora, così due sedute per le gambe o tre full body allenano lo stesso muscolo con esercizi diversi, sempre uguali da una settimana all'altra. Vale per la scelta solita e per il mesociclo successivo; gli slot con un solo equivalente (forza, `P-STRENGTH-SPECIFICITY`) non cambiano. Fonti: Fonseca 2014 (fonte nuova), Kassiano 2022, Baz-Valle 2019. Sui 360 profili della matrice con 31 semi gli esercizi ripetuti nella settimana scendono da 3,3 a 2,6 in media (palestra completa da 1,3 a 0,8; a casa e con i soli manubri resta qualche ripetizione, soprattutto polpacci e squat con il manubrio, per i pochi esercizi equivalenti).
- Polpacci: nei template di base e in quelli avanzati a 3, 4 e 5 giorni l'ultima estensione delle sedute per le gambe può aggiungere un secondo esercizio per i polpacci quando resta tempo (`P-EXTEND-REPEAT-PATTERN`, ora con Kinoshita 2023). I profili con i polpacci sotto la fascia e almeno 12 minuti liberi passano da 64 a 16. Il piano a 6 giorni e la seduta Lower del 5 giorni di base restano come prima (l'estensione toglieva spazio all'enfasi o sbilanciava femorali e quadricipiti).
- Schede tecniche: due frasi inglesi del setup con i manubri (panca e lento seduto) erano troppo vicine a una fonte; riscritte.
- Casi d'oro 20 e 21 e test della matrice aggiornati ai piani nuovi.

## 0.48.1 — 2026-12-07

Revisione della tecnica di tutti gli esercizi (richiesta di Vincenzo del 4 dicembre), insieme ai disegni animati dell'app. Il contratto non cambia e i piani generati restano gli stessi.

- Schede tecniche corrette in tutte le famiglie: testi italiani e inglesi allineati, momenti dei cue (`focus.at`) rivisti, tempi in secondi per ripetizione tolti (restano solo le pause, come nello squat con fermo), setup coerenti con il disegno (dip con le ginocchia piegate, Meadows row con il piede lontano davanti, hip thrust con la schiena sotto le scapole, rematori e pullover).
- Scelte di Vincenzo: pec deck con le maniglie; estensioni dei tricipiti sopra la testa (bilanciere e manubrio) da seduti, con `bench` in `requires` (ogni tipo di palestra ha la panca, quindi nessun piano cambia); stacco a gambe tese da terra; curl al cavo descritto di fronte al blocco (la versione dietro il corpo è `behind_the_body_cable_curl`).
- Errori disegnati (`figure`) nuovi su 50 errori comuni (`half_range`, `torso_back`, `torso_forward`, `hips_sag`, `hips_pike`).
- Punti lasciati a un coach, invariati: muscolo primario della panca a presa stretta, avambracci secondari nel curl a martello, elastico o macchina assistita suggeriti solo nelle trazioni a presa neutra.

## 0.48.0 — 2026-12-05

Riscaldamento sul primo esercizio della seduta (segnalazione di Vincenzo: rematore con manubrio senza riscaldamento come primo esercizio, lat machine con il riscaldamento come secondo). Il contratto non cambia; cambia `parameters.warmup` dei piani generati.

- Il motore metteva già `warmup: true` sul primo esercizio di ogni seduta (verificato su 1008 sedute della matrice). A toglierlo era la soglia `minLoadKg` di 40 kg, che l'app confronta con il carico per mano dei manubri: con 30 kg di rematore il riscaldamento spariva, con 45 kg di lat machine restava.
- `parameters/warmup.yaml`: `minLoadKg` da 40 a 0, cioè nessuna soglia in chili. Il riscaldamento lo decidono il ruolo e il pattern (`P-WARMUP-SPECIFIC`); l'app salta solo le serie che non sarebbero più leggere del carico di lavoro o della barra vuota.
- Principio nuovo `P-WARMUP-ANY-LOAD` (design, provvisorio, con Ribeiro 2021).

## 0.47.0 — 2026-12-04

Mesocicli successivi che progrediscono (richiesta di Vincenzo, scelta A «ripartenza intelligente»; specifica nell'app, `docs/superpowers/specs/2026-12-03-mesocicli-successivi-design.md`). Contratto 3.4 (piano) e 1.7 (profilo).

- Profilo 1.7: `previousCycle` facoltativo, `{keep, avoid}` con gli id degli esercizi saliti e di quelli fermi nel ciclo concluso (li calcola l'app). Senza il campo i piani generati sono gli stessi di prima, esercizio per esercizio.
- Scelta degli esercizi (`chooseExercises`): negli slot `main` e `secondary` un esercizio di `keep` disponibile si sceglie anche fuori dai primi `equivalent`, ma solo nello slot del piano in cui sta più avanti tra i candidati (la panca tenuta non prende il posto della distensione inclinata dove è una riserva); se la scelta solita è in `avoid` si sceglie tra gli altri candidati, finché ne resta uno. Negli altri slot vale solo `avoid`. Con l'obiettivo forza principale e complementari non cambiano (`P-STRENGTH-SPECIFICITY`). Un id non disponibile con l'attrezzatura, o un `avoid` che svuoterebbe lo slot, lascia la scelta di prima. Anche estensioni, estensioni garantite ed enfasi evitano gli esercizi di `avoid` finché resta un'alternativa.
- Motivazioni nuove: `NEXT-CYCLE-KEEP` e `NEXT-CYCLE-SWAP` (livello `session`, in `rules` dell'esercizio tenuto o cambiato; il testo di `NEXT-CYCLE-SWAP` è neutro, perché vale anche quando l'utente chiede esercizi nuovi) e `NEXT-CYCLE-LOAD` (livello `set`, valori `kg` e `fromKg`, usata dall'app per il carico della prima seduta del ciclo nuovo). Testi uguali a quelli del contratto dell'app.
- Gruppo nuovo `parameters.nextCycle` (`loadRuleId`, `keepRuleId`, `swapRuleId`, `pauseDays` 7, provvisorio) in ogni piano, che passa a `schemaVersion` `3.4`. Il calo dopo uno stallo resta `stall.dropPct`.
- Principi nuovi (provvisori, parole nostre): `P-NEXT-CYCLE-LOAD` (Helms, Pyramid pp. 112-113 e 244; Israetel, SPST p. 177; conversione con Epley e RIR di design), `P-NEXT-CYCLE-ROTATION` (Nippard, Intermediate-Advanced PPL p. 88 e Ultimate PPL 4x p. 94; Kassiano 2022), `P-NEXT-CYCLE-STALE` (Nippard, BTS p. 50; Helms p. 244), `P-NEXT-CYCLE-PAUSE` (Nippard, The Muscle Ladder p. 482; 7 giorni di design). Fonte nuova `nippard-ppl-4x`.
- Validatore: gli id delle regole scritti come valori dei parametri (`...RuleId`) devono avere la loro motivazione. Eval: chiavi nuove `nextCycleExercises` (esercizi che citano keep e swap; senza la chiave nessuno) e `sessionExercises`; casi d'oro 20 (massa, keep fuori dagli equivalenti e tre esercizi fermi cambiati) e 21 (forza, panca e squat in `avoid` restano).

## 0.46.0 — 2026-12-03

Catalogo da 171 a 182 esercizi, soprattutto per la palestra completa (scelta di Vincenzo «A e B»). Il contratto non cambia; cambiano alcuni piani generati e le alternative di Sostituisci.

- Macchine e cavi (A, 7): high row alla macchina, estensione dei tricipiti alla macchina, estensione dei tricipiti al cavo incrociata, curl a martello con la corda al cavo, kickback dei glutei alla macchina, woodchop al cavo, knee raise alla sbarra. Bilanciere e multipower (B, 4): T-bar row in piedi, stacco rumeno al multipower, bulgaro al multipower, panca declinata. Ogni esercizio ha la scheda tecnica (provvisoria), scritta con parole nostre; dove i libri non lo trattano la scheda è una scelta di design da rivedere con il coach.
- Perché: macchine e pesi liberi danno la stessa ipertrofia (Haugen 2023, già nella KB), e la variazione aiuta se è pianificata, non casuale (Kassiano 2022): gli esercizi nuovi entrano nei gruppi intercambiabili degli slot, non a rotazione.
- Dove entrano: dopo l'esercizio più simile di ogni lista di candidati (high row dopo la T-bar con il petto appoggiato, T-bar in piedi dopo il Meadows row, ecc.); il gruppo intercambiabile si allarga solo se l'esercizio vicino ne faceva già parte. Negli slot principali stanno fuori dal gruppo (riserve). Sostituti reciproci in 17 esercizi.
- La panca declinata chiede `machines` oltre a bilanciere e panca: la panca declinata con i supporti c'è nelle palestre attrezzate, non a casa.
- Enfasi: profili con tutti/alcuni/nessun posto applicato invariati (486/223/299).

## 0.45.0 — 2026-12-03

Catalogo da 153 a 171 esercizi (scelta di Vincenzo «A e B», proposta nel Claude Doc «Nuovi esercizi per la KB»). Il contratto non cambia; cambiano alcuni piani generati.

- Esercizi nuovi (A, 14): trazioni assistite, dip assistiti, dip alla macchina da seduto, piegamenti inclinati, leg curl scivolato, frog pump, abduzione su un fianco, dead bug, leg extension a una gamba, croci al cavo dall'alto, curl Zottman, affondo indietro al multipower, reverse hyper, calf da seduto con manubrio. Varianti di forza (B, 4): squat con fermo, Larsen press, stacco da deficit, rack pull. Ogni esercizio ha la scheda tecnica (provvisoria), scritta con parole nostre.
- Fonti nuove (7, uso interno): Nippard, Fundamentals, Intermediate-Advanced PPL, Glute Hypertrophy, Squat Specialization, Back Hypertrophy, High Frequency Full Body; Israetel, Scientific Principles of Strength Training.
- Dove entrano: croci al cavo dall'alto, Zottman, leg extension a una gamba, reverse hyper e affondo indietro al multipower tra gli intercambiabili dei loro slot in palestra completa; piegamenti inclinati, leg curl scivolato, calf da seduto con manubrio, abduzione su un fianco, dead bug, trazioni e dip assistiti e dip alla macchina in coda ai loro gruppi (riserve per casa e soli manubri). Il frog pump resta solo tra le alternative di Sostituisci (in coda al gruppo degli hip thrust toglieva serie ai femorali con l'enfasi dei quadricipiti). Sostituti reciproci in 31 esercizi.
- Forza: principio nuovo `P-STRENGTH-VARIATION` (design): nei template avanzati la seconda seduta di squat e panca della forza può usare lo squat con fermo e la Larsen press; stacco da deficit e rack pull restano tra le alternative di Sostituisci.
- Trazioni e dip assistiti alla macchina sono `bodyweight` (la progressione aggiunge ripetizioni, non regola il contrappeso).
- Motore: un'estensione non sceglie più un candidato che porterebbe un suo muscolo oltre il tetto settimanale, ma un equivalente che ci sta (prima saltava; a casa con 5 giorni da 90 minuti si avevano meno serie che a 75). Enfasi: profili con tutti/alcuni/nessun posto applicato da 479/223/306 a 486/223/299.
- Test della matrice: squat con fermo e Larsen press contano come squat e panca nella frequenza della forza.

## 0.44.0 — 2026-12-03

Verifica della tecnica disegnata (richiesta di Vincenzo: la lat machine sembrava tirata dietro la testa). I piani generati e il contratto non cambiano.

- Schede tecniche delle cinque lat machine: la barra (o la maniglia) scende davanti al viso fino alla parte alta del petto, con il busto inclinato appena indietro (10-20 gradi); l'errore «Tiri la barra dietro la testa» ha la figura nuova `behind_head`. Fonte: Nippard, The Muscle Ladder, pp. 159-160 e 297 (la lat machine dietro la nuca carica la spalla senza vantaggi).
- Alzate laterali con manubri, al cavo, lean-in ed egiziane: cue nuovo «braccia un po' davanti al busto, non dritte di lato» (piano della scapola). Fonte: Nippard, The Muscle Ladder, p. 203.
- Schema degli esercizi e motore: `mistakes[].figure` accetta `behind_head` (`KbMistakeFigure.behindHead`).

## 0.43.0 — 2026-12-02

«Come si fa» delle tecniche di intensità (richiesta di Vincenzo; specifica nell'app, `docs/superpowers/specs/2026-12-02-come-si-fa-tecniche-design.md`). I piani generati e il contratto non cambiano.

- Schema dei principi: campo facoltativo `howTo` (`it`, `en`: passi brevi, scritti con parole nostre), letto dal foglio «Come si fa» dell'app. I segnaposto `{nome}` vengono da `parameters.intensityTechniques` (`nomeMin` e `nomeMax` per gli intervalli).
- `howTo` in `P-ADV-FAILURE-LAST-SET`, `P-DROP-SET` e `P-MYO-REPS`, riformulati dagli enunciati della KB.
- Validatore: stesso numero di passi e stessi segnaposto nelle due lingue, segnaposto solo dai parametri delle tecniche.

## 0.42.0 — 2026-11-29

Decisioni di Vincenzo su deltoidi, enfasi, sedute da 45 minuti e forza (specifica `docs/superpowers/specs/2026-11-29-decisioni-vincenzo-design.md`). Il contratto non cambia.

- Deltoide laterale (chiude `C-SIDE-DELTS-BAND`): minimo proprio di 8 serie frazionarie (`belowBand.engineConstraints.bandMinByMuscle`, solo motore; il piano ha sempre `bandMin` 10). Estensioni garantite delle alzate laterali (`extensions[].fillToMinimum`: `fromDurationMin`, `sets`, `minSessions`): entrano prima delle altre finché il muscolo è sotto il minimo o mancano alzate da 3 serie, e il taglio per la durata fa loro posto senza toglierle. Da 60 minuti due alzate da 3 serie (una terza in `full_body_3d` e `upper_lower_4d` con le serie che mancano), a 45 minuti almeno una. Con massa o entrambi da 60 minuti il deltoide laterale va da 3,5-9 a 9-10 serie. Principio nuovo `P-SIDE-DELTS-FLOOR` (design).
- Capo anteriore (chiude `C-FRONT-DELTS-COUNT`): `front_delts` unito in `shoulders` nelle 14 spinte orizzontali e tolto dal vocabolario. `shoulders` fuori dal minimo della fascia (`excludedMuscles`, quindi anche fuori dalla regola 8 dell'app) ma non dal tetto (`engineConstraints.capOnlyMuscles`: per il motore conta con il volume vero); non più protetto dal taglio. Principio nuovo `P-VOL-FRONT-DELTS` (design); `P-VOL-DELT-HEADS` e `P-TIME-TRIM` aggiornati. Con un'enfasi, un muscolo scelto fuori dalla fascia non scende sotto il piano senza enfasi.
- Enfasi (`P-EMPHASIS-TRADE`): un muscolo grande non cede serie se scenderebbe sotto il muscolo piccolo (non scelto) che ne ha di più nel piano senza enfasi; soglie per muscolo; le estensioni garantite non cedono. Profili con tutti/alcuni/nessun posto applicato da 527/194/287 a 479/223/306.
- Sedute da 45 minuti: campo dei template `shortSupersets` (`upToDurationMin` 45 e coppie di pattern per seduta): panca e rematore, distensione e trazione in superset, anche per i principianti; con la forza mai un esercizio principale. Principio nuovo `P-SUPERSET-SHORT` (design, Zhang 2025), conflitto nuovo `C-SUPERSET-COMPOUND` (risolto). Dorso a 45 minuti con massa o entrambi: 3 giorni da mediana 6 a 8, 4 giorni da 9 a 11.
- Forza: `backOffSets` nelle prescrizioni della forza (fino a 5 serie, ruolo `main` con multiarticolari pesanti e distensione sopra la testa): con tempo le alzate principali ricevono serie in più prima degli accessori, al muscolo con meno serie, entro durata e tetto; il taglio non toglie la distensione sopra la testa. Durata media delle sedute sul tempo dichiarato da 0,79 a 0,87, quota pesante non più bassa (minimi 0,54-0,63). Principio nuovo `P-STRENGTH-BACKOFF` (design).
- Motore: `fillToMinimum`, `addBackOffSets`, `sessionLayout`, `KnowledgeBase.weeklyVolumeMinFor`, `capOnlyMuscles`, `cedeFirstMuscles`, `ChosenSlot.guaranteed`, `KbFillToMinimum`, `KbShortSupersets`, `KbBackOffSets`; ordine dei passi: taglio, quota pesante, back-off, estensioni garantite, estensioni, enfasi. Validatore allineato.
- Casi d'oro: minimo `side_delts` 8 da 60 minuti con massa o entrambi; braccia a 9-9,5 dove cedono tempo alle alzate (01, 02, 08, 09), femorali 9 nel 07, dorso 8 nel 09 (controllo statico), deltoide laterale 5,5 nel 04; il 05 ritrova l'estensione del gomito in Upper. Matrice: deltoide laterale almeno al minimo da 60 minuti con massa o entrambi, muscoli grandi che cedono all'enfasi non sotto i piccoli, `side_delts` tolto dai deficit noti; test nuovi in `extensions_test.dart`.

## 0.41.0 — 2026-11-29

Deltoidi divisi per capo (P5 della valutazione dei piani, approvato da Vincenzo; specifica `docs/superpowers/specs/2026-11-29-deltoidi-design.md`). Il contratto non cambia: `muscles` del piano resta un elenco di stringhe, con due id nuovi.

- Vocabolario: muscoli nuovi `side_delts` (Deltoidi laterali / Side delts) e `rear_delts` (Deltoidi posteriori / Rear delts), regione `upper`. `shoulders` resta l'id del capo anteriore e delle distensioni sopra la testa, e resta il valore di enfasi e la regione delle foto del profilo. `front_delts` non cambia (`C-FRONT-DELTS-COUNT`).
- Esercizi: distensioni sopra la testa (7) con `side_delts` secondario prima dei tricipiti; alzate laterali (8, comprese Y al cavo e tirata al mento) con `side_delts` primario; aperture posteriori e face pull (5) con `rear_delts` primario; tutti i rematori (12) con `rear_delts` secondario (nel rematore a gomiti larghi al posto di `shoulders`).
- Fascia di volume (`belowBand`): `side_delts` nella fascia e tra i muscoli protetti dal taglio (`trimProtectedMuscles`), perché riceve poco lavoro indiretto; `rear_delts` fuori dalla fascia (`excludedMuscles`), perché lavora come secondario in tutti i rematori. Principio nuovo `P-VOL-DELT-HEADS` (design, con Larsen 2025 e Pelland 2026); `P-TIME-TRIM` aggiornato. Conflitti nuovi, rimandati a Vincenzo: `C-SIDE-DELTS-BAND` (il deltoide laterale resta sotto la fascia: 3,5-9 serie frazionarie con massa o entrambi a 60 minuti, 5,5-9 da 75) e `C-FRONT-DELTS-COUNT` (il capo anteriore è contato su `shoulders` e `front_delts`).
- Enfasi `shoulders`: vale per `shoulders`, `side_delts` e `rear_delts`; `photoEmphasis` invariato (la regione «shoulders» resta l'enfasi `shoulders`).
- Effetto sui piani: 71 dei 360 profili della matrice cambiano esercizi o serie (45 a 45 minuti, 6 a 60, 20 a 75), quasi tutti perché a seduta piena cedono prima l'alzata posteriore e le braccia invece dell'alzata laterale e della distensione; con l'enfasi nel full body da 75 minuti entrano meno posti (da 84 a 56 su 144), perché alzate laterali e distensioni non cedono più serie. Calendari: le sedute con alzate laterali e quelle con aperture posteriori non hanno più un primario in comune.
- Casi d'oro: `shoulders` al valore delle sole distensioni e minimo nuovo `side_delts` (04-07, 09, 11, 13-15, 18); 05 senza l'estensione del gomito in Upper (tricipiti 11). Test del motore aggiornati (matrice: nessun capo `shoulders` o `side_delts` a zero da 60 minuti, `side_delts` tra i deficit noti; 6 giorni con minimi propri dei deltoidi).

## 0.40.0 — 2026-11-29

Enfasi, stima del tempo e specificità per la forza (miglioramenti approvati da Vincenzo, specifica `docs/superpowers/specs/2026-11-29-enfasi-tempo-forza-design.md`). Il contratto non cambia; cambiano esercizi, serie per esercizio, ripetizioni e durate stimate.

- Enfasi (P4): le estensioni si decidono sul piano senza enfasi e l'enfasi viene dopo. Con la seduta piena l'esercizio dell'enfasi prende serie, una alla volta, da esercizi non principali di muscoli che restano nella fascia (`belowBand.engineConstraints.emphasisTrade.donorFloorShare`, 0 = `bandMin`), mai sotto 2 serie, mai dal distretto scelto, senza sciogliere i superset; altrimenti entra con 2 serie; altrimenti il piano lo dice. Principio nuovo `P-EMPHASIS-TRADE` (design); motivazioni nuove `EMPHASIS-TRADE` (sugli esercizi che hanno ceduto serie) e `EMPHASIS-NO-ROOM` (sul primo esercizio del distretto quando nessun posto entra), entrambe di livello `session`; testo di `EMPHASIS` aggiornato.
- Stima del tempo (P7): `timeBudget.perExercise` (45 s di esecuzione per serie più il recupero del ruolo, 180 s di riscaldamento per gli esercizi che lo fanno, 30 s di cambio; nei superset il recupero una volta per giro), per eccesso al minuto, più le tecniche. Principio nuovo `P-TIME-ESTIMATE` (design) al posto di `P-TIME-PER-SET` e `P-TIME-PER-SET-STR` (tolti). `timeBudget.minSetsPerExercise` (2, `P-SETS-MIN-2`): il taglio per la durata toglie prima serie e poi esercizi (`P-TIME-TRIM` riscritto). A 45 e 60 minuti i full body dei principianti perdono volume (`C-TIME-VOLUME`); casi d'oro 02, 04, 05, 09 aggiornati.
- Forza (P2): campo `byGoal` degli slot dei template (varianti per obiettivo): con la forza squat e panca con il bilanciere due volte a settimana, stacco da terra principale una volta, alcuni isolamenti sostituiti da multiarticolari a 4-6 ripetizioni, military press a 4-6. Campo esercizio `repsFloor` (8-12) per affondi, bulgari, esercizi a una gamba, lat machine e goblet squat. `heavySetShare` nelle prescrizioni forza (due terzi delle serie a 1-6 ripetizioni): il lavoro moderato scende a 2 serie e le estensioni moderate entrano solo se la quota resta. Complementari avanzati della forza a 3 serie. Principi nuovi `P-STRENGTH-STRUCTURE` e `P-REPS-FLOOR` (design); nota in `C-STRENGTH-VOLUME`; caso d'oro 03 aggiornato.
- Taglio per la durata guidato dal volume (revisione del 29/11): cede l'esercizio del muscolo con più serie frazionarie della settimana; i muscoli grandi (`belowBand.engineConstraints.trimProtectedMuscles`) cedono solo restando sopra i muscoli piccoli; l'ultimo superset non perde esercizi; con la forza cede prima il lavoro moderato. Un'estensione di un muscolo grande sotto i muscoli piccoli prende serie da loro. Esecuzione della serie 15 s più 3 s per ripetizione (`repSeconds`). Seconda panca e secondo squat della forza principali. Principiante 3 giorni da 45': femorali da 2 a 5, polpacci da 0 a 3; da 60': spalle da 3 a 6. Matrice: nessun muscolo grande a zero, femorali almeno metà dei quadricipiti da 60 minuti, quota pesante della forza almeno 0,45. Casi d'oro 02, 04, 09, 13 aggiornati.
- Motore: `session_time.dart` (unico calcolo della durata, `sessionMinutes`, `slotReps`), `ChosenSlot.sets` e `rules`, `KbSlot.byGoal` e `forGoal`, `KbExercise.repsFloor`, `KbPrescription.perExercise`, `minSetsPerExercise` e `heavySetShare`, `balanceHeavyShare`; ordine dei passi: taglio, quota pesante, estensioni, enfasi. Validatore allineato (stima per esercizio, taglio per serie, estensioni prima dell'enfasi, scambio dell'enfasi, `byGoal` per ogni obiettivo, `repsFloor`, quota pesante).
- Matrice dei profili: durata ricalcolata dal piano per ogni seduta; equilibrio tra i muscoli; distretto dell'enfasi con più serie che senza o `EMPHASIS-NO-ROOM`; nessun muscolo sotto la soglia per l'enfasi; serie per esercizio non sotto il minimo; con la forza squat e panca due volte, uno stacco principale e quota pesante almeno 0,5 fuori dai soli manubri. Test nuovi: `session_time_test`, `strength_structure_test`, casi in `emphasis_test`.

## 0.39.0 — 2026-11-28

Qualità dei piani (miglioramenti approvati da Vincenzo il 28/11/2026, specifica `docs/superpowers/specs/2026-11-28-qualita-piani-design.md`). Il contratto non cambia; cambiano valori e esercizi dei piani.

- RIR del mesociclo: intermedi 3, 2, 2, 1 (prima 3, 3, 2, 1; principianti 3, 2, 2, 2 con il minimo 2); avanzati 2, 1, 1, 1 (prima 2, 1, 1, 0). Il RIR della settimana vale per tutte le serie, anche degli esercizi `noFailure` e dei multiarticolari: il cedimento resta solo sull'ultima serie, con le tecniche `lastSet`. Principi `P-RIR-SEQUENCE` (Robinson 2024, Halperin 2022) e `P-ADV-FAILURE-PERIODIZED`, motivazione `ADV-MESOCYCLE`, conflitti `C-RIR-BY-ROLE` e `C-RIR-BEGINNER` annotati; casi d'oro 01, 06 e 09-15 aggiornati.
- Myo-reps: pausa tra le mini-serie 15 secondi (prima 5; 3-5 respiri, tra Nippard e il rest-pause di Helms, scelta di design in `P-MYO-REPS`); il blocco costa 2 minuti nella stima della durata delle prescrizioni avanzate (`P-TIME-TECHNIQUE`).
- Piegamenti solo come riserva: campo facoltativo `loadFallback` degli esercizi (`push_up`, `deficit_push_up`); il motore li sceglie solo se lo slot non offre, con l'attrezzatura del profilo, un esercizio con carico esterno (`P-PUSH-UP-LOW-LOAD`). Restano tra le alternative.
- Stacco da terra e sumo: campo facoltativo `repsCeiling` (5-8), che sostituisce l'intervallo del ruolo quando questo va oltre (come complementari della massa erano 8-12); glutei primari e femorali secondari (sumo anche quadricipiti e adduttori); nei template con due sedute delle gambe i due stacchi restano candidati in una sola seduta, e il validatore lo controlla. Principio nuovo `P-HINGE-FLOOR` (design). Il caso d'oro 04 scende a 9 serie di femorali (45 minuti, `C-TIME-VOLUME`).
- Volume degli avanzati: `belowBand.engineConstraints.bandMaxByExperience` (`over_2_years`: 20) limita le estensioni e diventa `bandMax` del piano per quel livello; gli altri restano a 16. `P-VOL-BAND-CAP` riscritto con Pelland 2026; conflitto nuovo `C-VOL-CAP-ADVANCED`, chiuso.
- Estensioni ripetibili: campo `allowRepeatPattern` delle estensioni dei template (esercizio diverso da quelli della seduta, principio nuovo `P-EXTEND-REPEAT-PATTERN`, design, con Maeo 2023 per i tricipiti sopra la testa). Nei template avanzati: seconda spinta, secondo rematore, seconda trazione dall'alto, secondo leg curl, stacco rumeno dopo lo stacco, tricipiti sopra la testa e con i cavi, curl, alzate laterali, croci e anca; nel 5 giorni quattro estensioni esistenti diventano ripetibili.
- Ordine delle estensioni: quelle con ruolo `secondary` entrano prima del primo blocco con isolamenti o accessori della seduta, gli isolamenti in coda (`P-EXERCISE-ORDER`, `P-TIME-EXTEND`, motivazione `TIME-EXTEND` senza «in fondo»).
- Le serie aggiunte dall'enfasi non contano nel tetto delle estensioni (`P-TIME-EXTEND`).
- Effetto (palestra completa, massa): avanzato a 6 giorni da 90 minuti da 103 a 129 serie, sedute da 37-59 a 53-76 minuti, petto 13 → 18, dorso 15 → 20, femorali 12 → 16,5, tricipiti 11,5 → 17; 5 giorni da 90 minuti da 91 a 113 serie; 4 giorni da 90 minuti da 94 a 107.
- Motore: `KbExercise.loadFallback` e `repsCeiling`, `KbEmphasisPlacement.allowRepeatPattern`, `KnowledgeBase.weeklyVolumeCapFor`, `insertExtensions`, `buildParameters(profile:)`. Validatore allineato (scelta dei candidati, tetto per esperienza, estensioni ripetibili, ripetizioni). Test nuovi in `choose_exercises_test`, `prescribe_test`, `extend_to_duration_test`, `extensions_test` e nella matrice dei profili.

## 0.38.0 — 2026-11-28

- Fonti verificate (richiesta approvata da Vincenzo il 28/11/2026): 27 fonti nuove, tutte lette nell'abstract (`abstract_only`), con DOI e dati bibliografici controllati su Crossref ed Europe PMC; per Russo 2025 l'abstract viene da OpenAlex e Semantic Scholar (non c'è su Crossref né su Europe PMC) ed è usata con prudenza. Tecniche: Bradshaw 2026 (myo-reps), Vargas-Molina 2026 (rest-pause e drop set), Davies 2021 (cluster set). Progressione e cedimento: Plotkin 2022, Refalo 2024, Hermann 2025, Vasconcelos 2026, Jukic 2023. Tempo della ripetizione: Enes 2025, Amdi 2025. Escursione: Wolf 2023, Pedrosa 2022, Kassiano 2023, Gschneidner 2025, Wolf 2025, Plotkin 2026. Allenamento concorrente: Schumann 2022, Lundberg 2022, Huiberts 2024. Altro: Kassiano 2025 (unilaterale e bilaterale), Pancar 2026 (scarico), Russo 2025 e Gómez-Redondo 2025 (accuratezza del RIR), Radaelli 2025 e Fragala 2019 (anziani), Dabbs 2026 (atlete, abstract senza risultati), Androulakis-Korakakis 2020 (dose minima per la forza).
- Pelland 2026 e Robinson 2024: abstract della versione pubblicata letto, url di Pelland sulla versione pubblicata. Le conclusioni coincidono con i preprint; gli abstract non riportano le soglie numeriche dei principi (`P-VOL-DOSE-HYP`, `P-VOL-DIMINISHING`, `P-VOL-DOSE-STR`) né l'effetto minore con carichi pesanti di `P-RIR-HYP`, che restano dai preprint. Nessun valore dei `parameters` cambia.
- Principi aggiornati: `P-MYO-REPS` (non dice più che mancano studi diretti), `P-DROP-SET`, `P-DOUBLE-PROGRESSION`, `P-FAILURE-NOT-REQUIRED` (con una sola serie il cedimento dà un piccolo vantaggio su alcune misure di crescita), `P-ADV-FAILURE-LAST-SET`, `P-REP-DURATION`, `P-RIR-ACCURACY` (la stima migliora con la pratica e cambia con l'esercizio; poco precisa negli anziani), `P-RIR-HYP`, `P-RIR-STR`, `P-DELOAD-REDUCE-VOLUME`, `P-VOL-DOSE-STR`, `P-SEX-RESPONSE`, `P-MUSCLE-LENGTH` (la lunghezza muscolare serve a scegliere e ordinare gli esercizi, i parziali in allungamento non battono l'escursione completa), `P-STRENGTH-SPECIFICITY`.
- Principi nuovi, tutti provvisori: `P-FULL-ROM` (escursione completa, niente parziali come tecnica), `P-UNILATERAL-EQUIVALENT`, `P-CONCURRENT-COMPATIBLE` (informativo), `P-CLUSTER-NO-BENEFIT`, `P-OLDER-ADULTS` (informativo: il profilo non ha l'età).
- Conflitti: `C-MUSCLE-LENGTH-REGIONAL` e `C-SEX-FATIGUE` aggiornati e ancora aperti; nota in `C-STRENGTH-VOLUME`, che resta chiuso.
- Sedute ed esercizi dei piani non cambiano; cambiano le fonti delle motivazioni nei piani (`ADV-DROP-SET`, `ADV-FAILURE-LAST-SET`, `ADV-MESOCYCLE`, `ADV-MYO-REPS`, `DELOAD`, `EMPHASIS`, `PROG-DOUBLE` e le altre che citano i principi toccati), quindi la versione minore sale.

## 0.37.0 — 2026-11-28

- Nessun esercizio ripetuto nella stessa seduta (specifica `docs/superpowers/specs/2026-11-28-doppioni-e-carico-noto-design.md`): il motore toglie dal pool di uno slot gli esercizi già scelti nella seduta (le riserve di altri pattern, come il goblet squat per la leg extension) e ricade sul pool intero solo se non resta altro; per chi comincia `P-BEGINNER-SIMPLER` resta prima. In Lower A di `upper_lower_4d` `dumbbell_reverse_lunge` è la riserva semplice della leg extension (principianti con soli manubri). Su 10 800 profili (tutte le combinazioni, dieci semi, quattro enfasi) i piani con un doppione passano da 1197 a 0. La matrice dei profili lo verifica per ogni piano.
- Estensioni: un'estensione non aggiunge un pattern che la seduta ha già come pattern di uno slot (uno slot `knee_flexion` riempito con uno stacco rumeno non riceve un secondo esercizio per la flessione del ginocchio).
- Carico noto con le ripetizioni: si converte per ogni occorrenza dell'esercizio con le sue ripetizioni minime (prima decideva l'ultima occorrenza); il RIR della conversione rispetta `minRirTargetByExperience`, come le settimane del mesociclo.
- Validatore: le estensioni senza candidati per una palestra (abduttori e adduttori con `home` e `dumbbells`, volute) in una riga per template.
- `kb/contract/SOURCE.md`: commit dei merge dell'app al posto delle note da aggiornare.
- Cambiano 1851 piani su 10 800 della scansione (senza carichi noti), più quelli con carichi noti convertiti di esercizi presenti in più sedute.

## 0.36.0 — 2026-11-27

- Superset con attrezzi vicini (richiesta di Vincenzo del 27/11/2026, che aveva trovato face pull al cavo con donkey calf raise alla macchina): principio nuovo `P-SUPERSET-NEARBY` (scelta di design, provvisorio). Un superset fa risparmiare tempo solo se si passa subito da un esercizio all'altro (`iversen-2021-time-efficient`, fonte nuova, e `zhang-2025-supersets`); nessuno studio confronta attrezzi vicini e lontani, quindi la regola è dichiarata come design.
- `kb/vocab/equipment.yaml`, gruppo nuovo `supersetProximity`: `portableRequires` (`dumbbells`, `bench`: un esercizio che richiede solo queste cose, o niente, si fa accanto a qualunque attrezzo) e `sharedStation` (`cable`, `barbell`, `smith_machine`: due esercizi con lo stesso attrezzo stanno nella stessa stazione; le macchine no). Il validatore controlla i valori.
- Motore: nei blocchi `superset`, dal secondo slot in poi, tra i candidati equivalenti (`equivalent`) si sceglie tra quelli vicini a tutti gli esercizi già scelti del blocco; senza un candidato vicino la scelta resta quella di prima. `KnowledgeBase.nearby`; senza `supersetProximity` nel pacchetto nulla cambia.
- Cambiano i piani con superset: su 2040 superset dei piani in palestra completa (intermedi e avanzati, 3-6 giorni, tre obiettivi, quattro durate, otto semi) le coppie lontane passano da 642 a 64. Restano quelle senza un candidato equivalente vicino (rematore al cavo con military press, curl alla panca Scott con pullover alla macchina o al cavo). Test: `superset_nearby_test.dart` e `flow/superset_nearby_flow_test.dart`.

## 0.35.0 — 2026-11-26

- Errori delle schede tecniche mostrati sul disegno (proposta 6 «Errore comune a confronto» dell'anteprima «Movimenti più chiari», approvata da Vincenzo il 26/11/2026): campo facoltativo `figure` su un errore di `technique.mistakes`, che dice come l'app disegna la figura sbagliata accanto a quella giusta: `half_range` (mezza escursione), `torso_forward` (il busto cade in avanti), `torso_back` (il busto va indietro, con lo slancio), `hips_sag` (il bacino cede), `hips_pike` (il bacino sale). Solo per gli errori che si vedono di lato, su 20 esercizi tra i più usati nei piani (28 errori). Dato di presentazione, non di dominio: nessuna fonte nuova, i testi non cambiano.
- Motore: `KbMistake.figure` (`KbMistakeFigure`), null senza `figure`.
- I piani non cambiano (cambia solo `rulesVersion`).

## 0.34.0 — 2026-11-26

- Frasi delle schede tecniche legate al corpo (proposta 5 «Punti chiave sul corpo» dell'anteprima «Movimenti più chiari», approvata da Vincenzo il 26/11/2026): campo facoltativo `focus` su ogni frase di `technique.cues`, con `part` (`head`, `chest`, `back`, `core`, `shoulder`, `elbow`, `hand`, `hip`, `knee`, `foot`) e `at` (`stretched` con il muscolo allungato, `contracted` con il muscolo accorciato, `whole` per tutta la ripetizione). 338 frasi su 344 lo hanno; le 6 senza sono frasi generali («Inizia con la gamba più debole»). Dato di presentazione, non di dominio: nessuna fonte nuova, i testi non cambiano.
- Motore: `KbTechnique.cueFocus` (`KbCueFocus`, `KbBodyPart`, `KbCueMoment`), una voce per frase, null senza `focus`.
- I piani non cambiano (cambia solo `rulesVersion`).

## 0.33.0 — 2026-11-18

- Piano a 6 giorni per il livello avanzato (richiesta di Vincenzo del 18/11/2026, specifica `docs/superpowers/specs/2026-11-18-piano-6-giorni-avanzati-design.md`): template nuovo `advanced_ppl_6d` (`split: push_pull_legs`, `daysPerWeek: 6`, `experience: [over_2_years]`, tutti gli obiettivi), sedute `push_a`, `pull_a`, `legs_a`, `push_b`, `pull_b`, `legs_b` da lunedì a sabato, domenica di riposo.
  - Giro A pesante: panca, rematore e squat come principali (`askLoad`). Giro B con varianti diverse a 8-12 ripetizioni (`repsOverride`): panca inclinata con manubri o al multipower (nessun candidato in comune con il principale del Push A), trazione dall'alto, pressa o hack squat (squat frontale a casa).
  - Limite del catalogo: con soli manubri e panca l'unico squat disponibile è il goblet squat, che quindi è il principale di entrambe le sedute delle gambe (Gambe A pesante, Gambe B a 8-12 ripetizioni).
  - Ogni muscolo è primario in una sola seduta per giro, quindi mai in due giorni di fila: i deltoidi posteriori stanno nel Push, lo stacco rumeno e lo hip thrust nelle Gambe, l'estensione dei polpacci nel Push A del lunedì (dopo la domenica di riposo, prima del Pull). Finisher degli addominali in Gambe A (mercoledì) e Gambe B (sabato).
  - Tecniche negli slot come negli altri template avanzati: cedimento nei superset di isolamenti, al più due drop set o myo-reps per seduta in blocchi singoli, nessuna tecnica sui principali né sui multiarticolari pesanti. Gli elenchi dei candidati di due slot dello stesso movimento in una seduta (curl, rematori e trazioni) sono disgiunti, così con soli manubri lo stesso esercizio non compare due volte nella seduta.
  - Sedute più corte del 5 giorni: 12-15 serie di base (al più 46 minuti con la massa), il resto del tempo alle estensioni (affondo, leg extension, polpacci, deltoidi posteriori, pullover, abduttori, adduttori, scrollate, avambracci).
  - Volume settimanale misurato con il motore, profilo di riferimento 6 giorni da 60 minuti, massa, palestra completa, senza seme (serie frazionarie): petto 13, dorso 15, spalle 14, tricipiti 11,5, bicipiti 15, quadricipiti 16, femorali 12, glutei 15, polpacci 6 (come gli altri template, eccezione di `C-CALVES-BAND`); fuori dalla fascia per `excludedMuscles` addominali 4, trapezi 4, avambracci 2, adduttori 3,5. Tutti i muscoli grandi stanno nella fascia 10-16 di `belowBand` (P-VOL-MIN-10, P-VOL-BAND-CAP); da 60 minuti in su lo stesso vale per massa ed entrambi in ogni palestra (`advanced_6d_test.dart`). A 45 minuti il taglio per il tempo lascia i glutei a 9,5 (C-TIME-VOLUME).
  - Posti dell'enfasi per il template nuovo in cinque file di `kb/emphasis/`, nelle sedute dello stesso giro di muscoli. I quadricipiti non hanno posti: arrivano già a 15,5-16 serie, al tetto di `belowBand`, e un leg extension in più toglierebbe l'affondo delle estensioni, con meno volume che senza enfasi.
- Principio nuovo `P-SPLIT-PPL-6D` (scelta di design, provvisorio): sei sedute solo per chi è avanzato, struttura presa da due programmi interni a 6 sedute. Fonti nuove, solo per la struttura (`use: internal`, titolo e pagine): `nippard-ppl-6x` (pp. 35-40) e `nippard-powerbuilding-2-6x` (pp. 18-20).
- Contratto del profilo copiato dall'app (commit `0b0d088`): `schemaVersion` `1.6` e `daysPerWeek` `6`. Il motore legge `1.6` e 6 giorni; chi non è avanzato a 6 giorni non è coperto (nessun template a 6 giorni senza `experience`, `NotCoveredReason.goal`).
- Motore: nessun passo assumeva al più 5 sedute; la generazione non cambia. Casi d'oro con due chiavi nuove: `notCovered` (motivo atteso per un profilo non coperto, controllato anche dal validatore) e `noPrimaryMuscleOnConsecutiveDays`. Casi d'oro 15-19 (6 giorni: 60 minuti massa, 45 entrambi, 90 forza, 75 con soli manubri, intermedio non coperto). La matrice passa da 324 a 360 profili e quella dell'enfasi da 756 a 1008 (i 6 giorni solo con `over_2_years`); il test del template a 6 giorni ripete volume, doppioni e giorni consecutivi con due semi.
- I piani a 3, 4 e 5 giorni non cambiano (verificato su 1944 profili, con e senza enfasi; cambia solo `rulesVersion`).

## 0.32.0 — 2026-11-16

- Regola di stallo (scelta di Vincenzo del 15/11/2026, dalla ricerca web): gruppo nuovo `stall` dei `parameters` (`sessions` 2, `dropPct` 10, provvisorio), principio `P-STALL-RESET` (Helms, Pyramid v2 Training, p. 241) e motivazioni `STALL` e `STALL-RETURN`. Due sedute di fila mancate allo stesso carico → la seduta dopo il carico scende del 10% (per difetto sui passi); se va bene si torna subito al carico dello stallo. Il meccanismo è nell'app (regola 19 di `docs/logica-progressione.md`).
- Piano `schemaVersion` `3.3` per tutti i piani, anche quelli avanzati: il gruppo `stall` c'è sempre e la 3.3 contiene i campi della 3.2 (contratto copiato da barbl#132). Sedute ed esercizi non cambiano.

## 0.31.0 — 2026-11-16

- Livello avanzato per chi si allena da più di 2 anni (`experience: over_2_years`, specifica `docs/superpowers/specs/2026-11-15-livello-avanzato-design.md`): template `advanced_full_body_3d`, `advanced_upper_lower_4d` e `advanced_ul_ppl_5d` per tutti gli obiettivi, palestre e durate; prescrizioni `advanced_muscle_gain` e `advanced_strength` (2-3 serie per esercizio, superset a 90 s, un minuto in più per drop set e myo-reps). I 324 profili restano coperti.
- Tecniche dell'ultima serie negli slot (`lastSet`): cedimento sugli isolamenti e sui complementari leggeri, drop set e myo-reps in blocchi singoli, al più 2 per seduta; solo il cedimento con la forza. Parametri nuovi `intensityTechniques` (dalla settimana 3, drop del 25%, myo-reps con attivazione 10-12, mini-serie da 3-4, 5 s di pausa, al più 4, stop sotto 3).
- Mesociclo avanzato: RIR 2, 1, 1, 0 e scarico a 4; i multiarticolari pesanti (`heavyCompound`, segnato su 14 esercizi con bilanciere, affondo compreso) restano a RIR 1 o più e non ricevono tecniche.
- Esercizi rischiosi vicino al cedimento (`noFailure`, nuovo campo dello schema: nordic curl, glute-ham raise, reverse nordic, sissy squat, stacco rumeno a una gamba, split squat bulgaro e al multipower, goblet squat, JM press, Copenhagen): restano nel piano ma senza tecnica. Drop set e myo-reps solo sugli isolamenti (altrove diventano il cedimento); le alternative di «Sostituisci» di un esercizio con una tecnica la ricevono uguale. Negli slot con una tecnica dei template avanzati i candidati sicuri vengono prima e i più rischiosi sono tolti dove c'è un'alternativa.
- Volume dei template avanzati almeno come quello normale per spalle, femorali, glutei e polpacci a 4 giorni da 60 minuti e a 3 giorni da 90 (glutei a 13,5 contro 14 a 3 giorni: conflitto nuovo `C-ADVANCED-VOLUME`, risolto).
- Fonti nuove: Sødal 2023 (drop set), Fonseca 2023 (metodi avanzati in soggetti allenati, PMC11022786), Zhang 2025 (superset), Cowley 2026 (network meta-analisi dei metodi avanzati), Nippard Bodybuilding Transformation System. Principi nuovi `P-ADV-FAILURE-LAST-SET`, `P-ADV-FAILURE-PERIODIZED`, `P-DROP-SET`, `P-MYO-REPS`, `P-SUPERSET-ANTAGONIST`, `P-ADV-STRUCTURE`, `P-TIME-TECHNIQUE`, tutti provvisori.
- Conflitti: `C-RIR-BY-ROLE` riaperto e richiuso il 15/11/2026 per il solo livello avanzato; nuovo `C-ADVANCED-FAILURE` (risolto).
- Motivazioni `ADV-FAILURE-LAST-SET`, `ADV-DROP-SET`, `ADV-MYO-REPS`, `ADV-SUPERSET`, `ADV-MESOCYCLE`; posti dell'enfasi anche nei template avanzati.
- Motivazioni senza i numeri che stanno nei parametri (settimana di inizio, riduzione del drop set, mini-serie dei myo-reps).
- Casi d'oro 09-14 (avanzati) con le chiavi nuove `durationWithinProfile`, `supersetsPerSessionAtLeast`, `techniques` (con `onlySafe`) e `differsWithVariantSeed`; il validatore sceglie template e prescrizione per esperienza e accorcia le sedute come il motore.
- I piani di principianti e intermedi non cambiano (verificato su tutti i 216 profili; cambia solo `rulesVersion`).

## 0.30.1 — 2026-11-15

- Ricerca web sulle evidenze 2022–2026 (report in `/mnt/project-files/ricerca-kb/` del progetto): 12 fonti nuove, dati bibliografici verificati su Crossref. I piani generati non cambiano.
- Principi aggiornati: P-REST-NEUTRAL (Singer 2024: per l'ipertrofia piccolo vantaggio incerto oltre 60 s, nessuna differenza oltre 90 s; i recuperi della KB sono già da 90 s in su), P-PERIODIZATION-NEUTRAL (Moesgaard 2022: piccolo vantaggio per la forza, nessuno per l'ipertrofia), P-DELOAD-REDUCE-VOLUME (Coleman 2024: una settimana di stop non cambia la crescita ma frena un po' la forza delle gambe), P-EXERCISE-VARIATION (Kassiano 2025, curl inclinato e Scott).
- Principi nuovi, a sostegno di scelte già presenti: P-REP-DURATION (nessun tempo prescritto), P-LOAD-RANGE (Lopez 2021, Currier 2023), P-EXERCISE-ORDER (Nunes 2021), P-MODALITY-EQUIVALENCE (Haugen 2023), P-LATERAL-RAISE-EQUIVALENCE (Larsen 2025), P-LEG-EXTENSION-HIP-ANGLE (Larsen 2024/2025, solo per la scheda tecnica).
- Conflitto nuovo `C-MUSCLE-LENGTH-REGIONAL` (aperto) tra P-MUSCLE-LENGTH e la meta-analisi di Varovic 2025; l'ordine dei candidati non cambia.
- Pelland 2026: DOI della versione pubblicata.

## 0.30.0 — 2026-11-14

- Finisher degli addominali da 10 a 20 ripetizioni invece di 10–12 (ruolo `core`, massa e forza; scelta di Vincenzo del 14/11/2026). Molti esercizi del finisher sono a corpo libero e progrediscono solo con le ripetizioni.
- Conflitto nuovo `C-CORE-REPS` (risolto) con il tetto a 12 di P-RIR-ACCURACY, che resta per gli altri ruoli. P-CORE-FINISHER spiega la fascia e cita Schoenfeld (pp. 102 e 105).
- Cambiano solo le ripetizioni del finisher; serie, recuperi, durata ed esercizi restano uguali.

## 0.29.0 — 2026-11-14

- Il finisher degli addominali non conta più nella durata della seduta (scelta di Vincenzo del 14/11/2026). Il campo nuovo del ruolo è `countsTowardDuration`: è falso per `core` e vale vero se manca. Prende il posto di `yieldsToExtensions`, che non c'è più. Le serie del finisher restano fuori da tre conti:
  - `estimatedDurationMin`;
  - il taglio per il tempo, quindi il finisher non si toglie più;
  - lo spazio di enfasi ed estensioni.
- Effetti:
  - ci sono due finisher a settimana a ogni durata, in tutti i 324 profili, sempre ultimi nella loro seduta;
  - a 60 minuti le estensioni tornano quelle della 0.26: a 3 giorni spalle a 6 serie e polpacci a 3, a 4 giorni spalle a 9.
- Estensioni con enfasi: tra i candidati passano per primi quelli che allenano anche un distretto scelto. Così più tempo per le estensioni non dà meno lavoro al distretto chiesto (caso: 5 giorni, forza, 75 minuti, casa, glutei).
- `P-CORE-FINISHER` dice che il finisher, essendo facoltativo, non conta nella durata. Il validatore lo simula.

## 0.28.0 — 2026-11-14

- Catalogo da 140 a 153 esercizi (scelta di Vincenzo del 14/11/2026, «tutti i 13 proposti»), con schede tecniche it/en provvisorie e pagine delle fonti (The Muscle Ladder, The Ultimate Exercise Guide e le note dei programmi di Nippard), scritte con parole nostre.
- Esercizi nuovi: pullover alla macchina (solo come sostituto, come gli altri pullover), leg press a una gamba, leg curl a una gamba, trazioni presa neutra, rematore ai cavi a gomiti larghi, scrollate alla macchina, alzate laterali con appoggio, alzate laterali Egyptian al cavo, tirate al mento ai cavi, JM press, piegamenti presa stretta (pattern `elbow_extension`, a corpo libero), curl alla panca Scott con EZ, reverse curl con EZ (pattern `forearm_isolation`, primario avambracci).
- Template: entrano nei gruppi intercambiabili, allargati di al massimo 2, il leg curl a una gamba (leg curl), il rematore a gomiti larghi (rematori secondari senza `askLoad`), le scrollate alla macchina, le alzate con appoggio ed Egyptian, il curl Scott con EZ e il reverse curl (estensione degli avambracci). In coda, fuori dal gruppo: leg press a una gamba, trazioni presa neutra, tirate al mento, JM press (tecnica alta) e piegamenti presa stretta; negli slot principali o con `askLoad` tutti in coda.
- Sostituti reciproci aggiornati.

## 0.27.0 — 2026-11-14

- Addominali come finisher facoltativo due volte a settimana (scelta di Vincenzo del 14/11/2026). Le due estensioni `trunk_flexion` dei template diventano due slot fissi di ruolo nuovo `core`, in fondo a Lower A e Lower B (4 giorni), Full body A e C (3 giorni), Lower e Gambe (5 giorni).
- Due famiglie diverse nella stessa settimana: slot A flessione dall'alto (crunch ai cavi, alla macchina, con manubrio, decline sit-up, bicycle crunch), slot B dal basso o di stabilità (leg raise alla sbarra e alle parallele, reverse crunch, rollout con bilanciere, Pallof press). Il seme sceglie dentro ogni gruppo; i sostituti attraversano le famiglie.
- Esercizi nuovi (5, da 135 a 140): `reverse_crunch`, `bicycle_crunch`, `decline_sit_up`, `barbell_rollout` (pattern nuovo `trunk_anti_extension`), `cable_pallof_press` (pattern nuovo `trunk_anti_rotation`). Schede tecniche it/en provvisorie.
- Ruolo `core` nelle prescrizioni: 2 serie da 10–12, RIR del mesociclo, 90 s, nessun riscaldamento, `optional: true` e regola `CORE-FINISHER` (motivazione nuova, livello `session`). Campi nuovi del ruolo: `optional`, `rules`, `yieldsToExtensions`.
- Principio `P-CORE-FINISHER` (evidenza bassa, provvisorio) con tre fonti nuove (Vispute 2011, meta-analisi 2022 sulla riduzione localizzata, Contreras e Schoenfeld 2011); conflitto aperto `C-ABS-INDIRECT` con `P-VOL-INDIRECT-SMALL`.
- Motore: piano `schemaVersion` `3.1` con `optional` sull'esercizio (copia del contratto da barbl#126). `fitToDuration` toglie per primo il ruolo `core`; l'enfasi può prendere il posto del finisher; le estensioni usano il tempo che resta dopo di lui (`yieldsToExtensions: false`) e si inseriscono prima del finisher, che resta l'ultimo esercizio.
- Matrice dei 324 profili: a 45 minuti il finisher resta solo in una seduta a 4 e 5 giorni (18 profili su 27 ciascuno) e mai a 3 giorni; a 60 minuti due finisher in 54 profili su 81, uno in 18, nessuno in 9 (3 giorni); a 75 e 90 minuti sempre due. A 3 giorni e 60 minuti le spalle hanno un'estensione in meno (3 serie invece di 6) e i polpacci nessuna.
- Il validatore simula il finisher come il motore (entra solo se la seduta resta nel tempo, l'enfasi lo può togliere).

## 0.26.1 — 2026-11-14

- Revisione delle 135 schede tecniche (richiesta di Vincenzo del 14/11/2026), confrontate con The Muscle Ladder, The Ultimate Exercise Guide e le note dei programmi di Nippard. Restano provvisorie, da rivedere con il coach.
- Correzioni di contenuto: French press con bilanciere con le braccia inclinate verso la testa e il bilanciere dietro la testa (Exercise Guide p. 10); stacco da terra con i dorsali attivi invece dei «gomiti indietro»; rematore con manubrio senza l'immagine del tosaerba, che contraddiceva l'errore sulla rotazione del busto; panca con manubri, piana e inclinata, fino al buon allungamento senza dolore invece di un limite fisso; affondi bulgari, indietro e split squat al multipower: l'errore è il tallone davanti che si stacca, non il ginocchio oltre la punta; pullover con un limite chiaro; leg curl con manubrio, «punte tirate verso le tibie»; scrollate con presa larga e spalle «su e un po' dentro» (Exercise Guide p. 13); leg curl da seduto con il busto in avanti per più allungamento (Exercise Guide p. 20).
- Fonti: hack squat citava le pagine della leg press del Muscle Ladder (ora Exercise Guide p. 17 e i programmi); crunch alla macchina e con manubrio citavano una pagina senza l'esercizio; aggiunte le pagine dei programmi o della guida a 11 schede che citavano solo la pratica di coaching e ad altre 25 schede.
- Nome: «Lat machine alla macchina» diventa «Pulldown alla macchina».
- Refuso «ripartisci» corretto in tre schede. I piani generati non cambiano, salvo `rulesVersion` e il nome italiano del pulldown alla macchina.

## 0.26.0 — 2026-11-13

- Catalogo da 93 a 135 esercizi (decisione di Vincenzo del 13/11/2026: ampliamento importante, solo esercizi di qualità). Ogni esercizio nuovo ha la scheda tecnica it/en (provvisoria, da rivedere con il coach) e cita pagine dei libri di Nippard (The Muscle Ladder e i programmi, testo riformulato).
- Pattern esistenti (27): stacco da terra e stacco sumo, pendulum squat e belt squat, affondi con bilanciere, nordic curl e glute-ham raise, reverse nordic, calf raise a una gamba e donkey calf raise, hip thrust al multipower e alla macchina, rematore T-bar con appoggio, Pendlay e Meadows, pullover con manubrio e pulldown a braccia tese (nuovo pattern `shoulder_extension`, solo come sostituti), panca presa stretta, piegamenti con deficit, floor press con manubri, panca inclinata e lento al multipower, Y-raise ai cavi, curl con EZ, alla panca Scott a macchina e di concentrazione, kickback con manubrio.
- Distretti nuovi (15): muscoli `abs`, `traps`, `forearms`, `adductors` e pattern `trunk_flexion`, `scapular_elevation`, `hip_abduction` (glutei), `hip_adduction`, `forearm_isolation`; crunch ai cavi, alla macchina e con manubrio, leg raise alla sbarra e alle parallele, scrollate con bilanciere, manubri e ai cavi, abduzione e adduzione alla macchina e ai cavi, Copenhagen adduction, flessioni ed estensioni del polso.
- Template: i gruppi intercambiabili degli slot complementari e di isolamento senza `askLoad` crescono di al massimo 2 (regola del 6/11); gli esercizi in posizione accorciata o più impegnativi stanno in coda. Nuove estensioni in coda alle esistenti (priorità più bassa): addome due volte a settimana, abduttori, adduttori, trapezi e avambracci una volta, solo se resta tempo. Il validatore ora segnala con un avviso, invece di un errore, un'estensione senza candidati per una palestra (abduzione e adduzione a casa e con i soli manubri): il motore la salta.
- Nuovo principio `P-VOL-INDIRECT-SMALL` e campo `excludedMuscles` in `parameters/belowBand` (contratto del piano: campo facoltativo, `schemaVersion` invariato): la fascia di volume non vale per addome, trapezi, avambracci e adduttori, quindi la regola 8 dell'app non li segna mai sotto fascia.
- Ogni esercizio nuovo è anche tra i sostituti degli esercizi simili, quindi compare in «Sostituisci».
- Il piano generato cambia per quasi ogni profilo; con la stessa durata, un esercizio di enfasi ora prende spesso il posto di un'estensione dei distretti piccoli invece di aggiungere serie (`suggestEmphasis`, test aggiornati).

## 0.25.1 — 2026-11-13

- Motivazioni `PHOTO-EMPHASIS-SUGGEST` e `PHOTO-EMPHASIS-MORE-VOLUME`: citano anche `P-VOL-DOSE-HYP`, il principio da cui viene la parte «più serie, più crescita» che `P-PHOTO-EMPHASIS` già richiama, così il «Perché?» del suggerimento mostra una fonte pubblica (audit del codice dell'app del 13/11/2026, B6). Le altre motivazioni senza fonte pubblica (`PHOTO-EMPHASIS-NO-*`, `-DATA-DISAGREES`, `EXERCISE-FEEDBACK`) restano scelte di design dichiarate: nessuna fonte inventata.
- `generatePlan` non cambia per nessun profilo (le motivazioni `scope: suggestion` non entrano nei piani e `EXERCISE-FEEDBACK` è invariata), salvo `rulesVersion`.

## 0.25.0 — 2026-11-11

- Estensioni dei template (`P-TIME-EXTEND`): nuovo campo `extensions` nei tre template (slot di seduta, pattern, ruolo e candidati, in ordine di priorità) e nuovo passo del motore dopo l'enfasi. Uno slot entra se la seduta resta nella durata, non ha già il pattern e nessun muscolo supera `bandMax` di `parameters/belowBand`; i distretti di `emphasis` passano per primi. Con 75 e 90 minuti il piano usa il tempo in più (prima era quello da 60) e a 60 minuti spalle, deltoide posteriore, polpacci e glutei raggiungono la fascia dove prima restavano a 0-3 serie. Gli esercizi aggiunti citano la regola `TIME-EXTEND` (nuova motivazione, livello `session`); un piano senza estensioni applicate resta senza.
- Riscaldamento: `warmup` delle prescrizioni accetta `always`, `firstCompoundOfPattern` e `never` (i booleani valgono ancora). Il ruolo complementare ha `firstCompoundOfPattern`: riscaldamento sul primo multiarticolare di ogni pattern della seduta, non solo sull'esercizio principale. Nuovo principio `P-WARMUP-SPECIFIC` (fonte `ribeiro-2021-warmup-review`, solo riassunto letto).
- Principianti (`experience` `under_6_months`): `minRirTargetByExperience` in `parameters/mesocycle.yaml` porta il RIR target delle settimane di carico ad almeno 2 (3, 3, 2, 2, scarico 4); esercizi con `technicalDemand: high` non scelti dal piano se c'è altro (principi `P-RIR-BEGINNER` e `P-BEGINNER-SIMPLER`, conflitto `C-RIR-BEGINNER` chiuso da Vincenzo). Gli altri livelli non cambiano.
- `suggestEmphasis`: i due piani si confrontano per esercizi e serie (non per le etichette `rules`); con le estensioni un'enfasi già coperta da un'estensione uguale vale `PHOTO-EMPHASIS-NO-ROOM`. I numeri di `parameters/photoEmphasis` non cambiano.
- Validatore: controlla estensioni, `technicalDemand` e il nuovo formato di `warmup`; il controllo statico dei casi d'oro conta le estensioni e il RIR minimo. Casi d'oro 06 (4 giorni, 75 minuti), 07 (3 giorni, 90 minuti) e 08 (principiante, 4 giorni, 60 minuti).
- Contratto invariato (piano `3.0`, profilo `1.5`). Il piano generato cambia per quasi ogni profilo di 60 minuti o più; i piani già salvati nell'app non cambiano finché non si rigenera.

## 0.24.0 — 2026-11-10

- Suggerimento di enfasi dalle foto: nuova funzione pura `suggestEmphasis(observations, profile, trainingStats, kb)` (anche `suggestEmphasisFromJson` e il comando `barbl_engine suggest-emphasis`, JSON da `--input` o da stdin a stdout). Dalle osservazioni per distretto di un'analisi delle foto propone al più due distretti per `emphasis` del ciclo successivo, oppure nessuna modifica. Un distretto entra solo se l'osservazione è `less_prominent`, la confidenza è almeno quella della KB, ha un valore di `emphasis`, i dati di allenamento non lo contraddicono (serie fatte non sopra il previsto né sotto la metà, recupero rispettato, dati sufficienti) e la scelta, provata sul piano che il motore genererebbe, non aggiunge più serie settimanali del tetto della KB. A pari confidenza vale l'ordine della KB: nessuna casualità. Ogni scelta porta la motivazione (`PHOTO-EMPHASIS-SUGGEST`) e le condizioni valutate (`evidence`); la mancata modifica ha la sua (`PHOTO-EMPHASIS-NO-EVIDENCE`, `-NO-DATA`, `-DATA-DISAGREES`, `-NO-ROOM`, `-MORE-VOLUME`).
- KB: nuovo principio `P-PHOTO-EMPHASIS` (tipo `design`, provvisorio: una foto è un segnale debole, non decide il volume), nuovo gruppo `parameters/photoEmphasis` con tutti i numeri e gli insiemi (confidenza minima, massimo di distretti, regione → `emphasis`, regioni non enfatizzabili, soglie di volume fatto/previsto, tetto di serie in più; provvisorio) e sei motivazioni it/en. Il gruppo ha `target: engine` (nuovo valore dello schema) e le motivazioni `scope: suggestion` (nuovo campo facoltativo): non entrano mai nel blocco `parameters` né nelle `rationales` di un piano, quindi **`generatePlan` non cambia** per nessun profilo (stesso piano di prima, salvo `rulesVersion`). Il validatore controlla il nuovo gruppo.
- Nota: l'enfasi esistente aggiunge un esercizio in coda alle sedute quando la durata scelta lo permette, quindi può aumentare le serie totali (fino a 6 a settimana nei profili di prova); per questo il tetto sta nella KB (`maxExtraWeeklySets`, 3) e suggestEmphasis lo misura su un piano vero.

## 0.23.0 — 2026-11-08

- Profilo `1.5`: il motore legge `weekdays` (facoltativo, i giorni della settimana in cui l'utente si allena: valori `mon`…`sun` senza doppioni, tanti quanti `daysPerWeek`, altrimenti profilo non valido) e accetta `schemaVersion` `1.5`. Con `weekdays` le sedute del template, nel loro ordine di settimana, vanno ai giorni scelti, in ordine di settimana; senza, vale `defaultSchedule` come prima. Le sedute, gli esercizi e le prescrizioni non cambiano, quindi un profilo senza `weekdays` (o con gli stessi giorni del calendario predefinito) dà lo stesso piano di prima. Il recupero tra due sedute ravvicinate non è controllato dal motore: lo segnala l'app (parametri `move.minRestHours` del piano). Copia dello schema del profilo aggiornata (ramo `claude/adoring-shannon-n9ddhm` dell'app).

## 0.22.0 — 2026-11-07

- Profilo `1.4`: il motore legge `gym.dumbbellsKg` (serie dei manubri, kg di un manubrio, almeno uno e tutti positivi; ordinata e senza doppioni; assente = il motore non la usa) e accetta `schemaVersion` `1.4`. I profili `1.0`–`1.3` si leggono come prima.
- Carichi iniziali dei manubri: la stima da un carico noto con ripetizioni (`source: estimate`) si arrotonda per difetto al manubrio della serie (prima al `stepKg` dell'esercizio; senza `dumbbellsKg` nel profilo resta il `stepKg`, quindi i profili `1.0`–`1.3` danno gli stessi piani); se nessun manubrio della serie basta, vale il carico noto com'è (`source: profile`). Per i manubri la serie fa da passo: `stepKg` del piano resta quello della KB e l'app lo ignora. Copia dello schema del profilo aggiornata (commit `0733c48` dell'app).

## 0.21.0 — 2026-11-06

- Attrezzatura nuova nel profilo: `pull_up_bar` (sbarra per trazioni) e `dip_station` (parallele), nel vocabolario e nella copia dello schema del profilo (stessa `schemaVersion`: si aggiungono solo due valori all'enum). La palestra completa le ha già; a casa e con i soli manubri l'onboarding dell'app le chiede.
- 3 esercizi nuovi a corpo libero (da 90 a 93): trazioni alla sbarra, trazioni presa supina, dip alle parallele (*The Muscle Ladder* pp. 154-155, 158, 187-188). Sono candidati in coda alle trazioni verticali e alle spinte orizzontali, fuori dal gruppo intercambiabile, perché non tutti riescono a farle con il proprio peso fin da subito: escono dove mancano lat machine e macchine (casa con la sbarra) e restano tra le alternative di «Sostituisci» in palestra. Scheda tecnica provvisoria.
- Corretto il test del pacchetto, che nella 0.20.0 si aspettava ancora la versione 0.19.0.

## 0.20.0 — 2026-11-06

- Quarta tornata di catalogo: 28 esercizi nuovi, nessun attrezzo nuovo (da 62 a 90). Dorsali: lat machine a un braccio, presa supina e alla macchina. Femorali e stacchi: leg curl in piedi e con manubrio, good morning, stacco a gambe tese. Quadricipiti: front squat, split squat al multipower, sissy squat. Petto: panca inclinata con bilanciere, chest press inclinata, croci su panca inclinata, croci ai cavi dal basso. Spalle: lento in piedi con manubri, landmine press, alzate laterali su panca inclinata, face pull. Rematori: con bilanciere su panca inclinata, al cavo a un braccio, inverso. Braccia: spider curl, curl al cavo da dietro, french press con manubri, kickback al cavo. Glutei: hip thrust a una gamba, slanci al cavo, iperestensioni a 45 gradi. Ognuno ha muscoli, sostituti e scheda tecnica provvisoria (*The Muscle Ladder*, nuova fonte `nippard-ultimate-exercise-guide` per good morning, front squat e curl al cavo da dietro, `barbl-design` dove non c'è una pagina dedicata). I sostituti degli esercizi esistenti includono i nuovi, quindi «Sostituisci» ne offre di più.
- Template ed enfasi: i nuovi entrano nei candidati dello stesso pattern. Negli slot secondari e di isolamento con `equivalent` ≥ 2 e senza `askLoad` il gruppo intercambiabile si allarga di al massimo due esercizi (`P-EXERCISE-VARIATION`). Gli slot principali, quelli con `askLoad` (carichi chiesti nell'onboarding) e la forza (`P-STRENGTH-SPECIFICITY`) non cambiano. I nuovi in posizione accorciata (kickback, spider curl, slanci, sissy squat) restano in coda, fuori dal gruppo (`P-MUSCLE-LENGTH`). Nel leg curl il gruppo comprende solo flessioni del ginocchio: lo stacco rumeno a una gamba resta come riserva.
- Effetto (300 semi, 60 minuti, massa): esercizi diversi usati da 29 a 42 (3 giorni, palestra completa), da 33 a 44 (4 giorni), da 43 a 62 (5 giorni); a casa da 24-32 a 33-46; con i soli manubri da 18-23 a 23-30. Con i soli manubri e l'enfasi braccia a 4 giorni l'enfasi ora aggiunge entrambi gli esercizi. Nessun numero nuovo.

## 0.19.0 — 2026-11-05

- Schede tecniche: ogni esercizio ha un blocco `technique` (da 3 a 5 passi di setup, da 1 a 3 cue brevi con focus esterno, da 3 a 5 errori comuni con la correzione), in italiano e inglese, scritti con parole nostre. Fonte principale *The Muscle Ladder* di Nippard (pp. 110-242, nuova fonte `nippard-muscle-ladder`); gli errori comuni senza pagina citano `barbl-design`. Tutte le schede sono provvisorie, da rivedere con il coach. Il validatore richiede la scheda per ogni esercizio; il motore la legge (`KbExercise.technique`) e la mette nel pacchetto. I piani generati non cambiano.

## 0.18.0 — 2026-11-05

- Tre enfasi nuove nel profilo (`emphasis`): `quadriceps`, `chest`, `back`, accanto a `glutes_hamstrings`, `shoulders` e `arms`; sempre al massimo due, stesse regole di durata. Posti: quadricipiti con la leg extension (Full A e Full C, Lower B, Gambe e Lower; senza macchine un affondo o uno squat con manubrio), petto con le croci (Full A e Full C, Upper A, Push e Upper), schiena con una trazione verticale o un rematore (Full A e Full C, Upper A e Upper B, Pull e Upper).
- L'enfasi non ripete più un esercizio già presente nella seduta: prende il primo candidato disponibile che la seduta non ha, e se non ce n'è nessuno salta il posto. Corregge il limite noto della 0.7.0 (con i soli manubri l'esercizio aggiunto ripeteva quello della seduta); a 4 e 5 giorni con i soli manubri l'enfasi schiena non trova esercizi nuovi e non aggiunge nulla. Ai curl dell'enfasi braccia si aggiungono il curl a martello e quello su panca inclinata come riserve.
- Principio `P-SEX-RESPONSE` (Roberts 2020, Refalo 2025, solo abstract; Schoenfeld p. 173): a parità di programma la crescita relativa è simile tra i sessi, quindi stesse regole per tutti e nessuna domanda sul sesso; le differenze di obiettivo passano dall'enfasi. Conflitto aperto `C-SEX-FATIGUE` (Nuckols 2026: le donne recuperano di più tra le serie, non tra le sedute), da rivedere con il coach.
- Matrice dell'enfasi da 432 a 756 profili (sette varianti). Nessun numero nuovo.

## 0.17.0 — 2026-11-05

- Terza tornata (manubri e casa), con letture degli studi: 3 esercizi nuovi (curl alla panca Scott con manubrio, stacco rumeno a una gamba con manubrio, Arnold press). Estesi `P-MUSCLE-LENGTH` (Maeo 2021: leg curl da seduto più dei ischiocrurali che da prono; Pedrosa 2023: curl nel tratto allungato) e nuovo `P-PUSH-UP-LOW-LOAD` (Kikuchi 2017). Di conseguenza il leg curl da seduto precede quello da prono (che passa in coda, dopo lo stacco rumeno a una gamba) e i curl allungati (panca inclinata, Scott) entrano per primi nei candidati dei bicipiti (`equivalent` 4); l'Arnold press è intercambiabile con la panca da seduto nelle spalle. Lo stacco rumeno a una gamba e l'Arnold press non hanno uno studio diretto: valgono per la varietà (`P-EXERCISE-VARIATION`). Principi provvisori, nessun numero nuovo, nessuno split nuovo.

## 0.16.0 — 2026-11-05

- Chiusi i cinque conflitti aperti (decisioni di Vincenzo): C-RIR-BY-ROLE, C-REST-STRENGTH, C-STRENGTH-VOLUME e C-TIME-VOLUME senza cambi al motore (scelte di design accettate); C-CALVES-BAND con un secondo esercizio per i polpacci in Lower B del template a 4 giorni (6 serie a settimana, come a 5 giorni) e l'eccezione dichiarata sotto le 10 serie. I piani a 4 giorni cambiano (uno slot in più, tolto per primo nelle sedute corte). Nessun numero nuovo.

## 0.15.0 — 2026-11-05

- Seconda tornata di catalogo, con letture degli studi: 8 esercizi nuovi (calf raise alla leg press e al multipower, estensioni sopra la testa con bilanciere, ponte per i glutei, pull-through ai cavi, affondi indietro, step-up, alzate posteriori su panca inclinata). Principio `P-MUSCLE-LENGTH` (Maeo 2023: tricipiti più cresciuti con le estensioni sopra la testa che con i pushdown; Kinoshita 2023, testo completo: gastrocnemi più cresciuti con il calf raise in piedi che da seduto; revisione di Pedrosa 2026): i candidati che allungano il muscolo vanno per primi e il pushdown e il calf seduto restano in coda, fuori dal gruppo intercambiabile. **Correzione della 0.14.0**, che aveva messo il calf seduto tra i candidati intercambiabili. Principio `P-GLUTE-EXERCISE-EQUIVALENCE` (Plotkin 2023: hip thrust e squat danno una crescita dei glutei simile): hip thrust, ponte, pull-through e affondi sono candidati intercambiabili. Tutti i principi sono provvisori. Nessun numero nuovo, nessuno split nuovo.

## 0.14.0 — 2026-11-05

- Più varietà dal catalogo: 10 esercizi nuovi (curl a martello, curl su panca inclinata, alzate laterali alla macchina, pec deck inverso, pec deck, calf seduto, leg curl da seduto, rematore alla macchina, lat machine presa neutra, hack squat) inseriti nei candidati intercambiabili dei template (`equivalent` 2 o 3, sempre dentro l'attrezzatura del profilo). Ricerca sugli split (meta-analisi di Schoenfeld 2016 e 2019, Ramos-Campo 2024; letti solo i riassunti): a volume e frequenza pari lo split cambia poco per l'ipertrofia, e a 3 giorni la struttura che dà 10 serie a muscolo con due stimoli è comunque il Full body; per questo non aggiungo template nuovi e la varietà viene dal catalogo e dal seme. Nessun numero nuovo.

## 0.13.0 — 2026-11-05

- Copertura di tutta la matrice di 324 profili (prima 216): una seduta che non sta nella durata del profilo si accorcia (`P-TIME-TRIM`: si tolgono prima gli isolamenti, poi i complementari, mai i principali) invece di rifiutare il profilo, e `ppl_ul_5d` vale anche per la forza (prescrizione strength, stessa decisione di C-STRENGTH-VOLUME). Conflitto aperto `C-TIME-VOLUME`: con poco tempo il volume di alcuni muscoli scende sotto la soglia. Nessun numero nuovo.

## 0.12.0 — 2026-11-05

- Tantissimi piani per lo stesso profilo: `variantSeed` facoltativo nel profilo 1.3 (app barbl#56) mescolato nella scelta; senza seme il piano resta deterministico. `equivalent: 2` anche sugli esercizi secondari dei template per massa ed entrambi (spinte, trazioni orizzontali, stacchi, affondi, hip thrust, spalle); per la forza principali e secondari restano fissi (principio di design `P-STRENGTH-SPECIFICITY`). La chiave di scelta non include più obiettivo ed enfasi. L'hash ha un finalizzatore (i bit bassi di FNV-1a erano quasi solo parità). Caso d'oro 02 senza il carico del rematore con manubrio. Nessun numero nuovo.

## 0.11.0 — 2026-11-05

- Piani vari: gli slot di isolamento (braccia, spalle laterali e posteriori, polpacci, petto) dichiarano `equivalent: 2` e il motore assegna uno dei due primi esercizi disponibili con un hash deterministico di profilo (senza carichi noti), seduta e posizione. Stesso profilo, stesso piano; profili diversi possono avere esercizi diversi. Principio `P-EXERCISE-VARIATION` (tier 3, provvisorio), conflitto differito `C-LOAD-RATIO-EXERCISES` (nessun rapporto di carico con fonte). Nessun numero nuovo.

## 0.10.0 — 2026-11-04

- Alternative per «Sostituisci»: ogni esercizio del piano porta `alternatives` (contratto: campo facoltativo, app barbl#51), cioè i suoi sostituti della KB nell'ordine dichiarato, solo se eseguibili con l'attrezzatura del profilo e non già nella stessa seduta. Il carico delle alternative è `manual` (nessun rapporto tra esercizi ha ancora una fonte). Nessun numero nuovo.

## 0.9.0 — 2026-11-04

- Sposta seduta: `parameters.move.minRestHours.fullBody` = 48 ore per le sedute Full body (contratto: campo facoltativo, app barbl#47); `shiftsWeek` resta falso. I piani Full body cambiano solo in questo parametro.

## 0.8.0 — 2026-11-04

- Conversione dei carichi noti: un `knownLoads` con `reps` si converte in carico di lavoro (Epley, poi carico alle ripetizioni e al RIR della prima settimana, arrotondato al passo inferiore) con `source: estimate`; senza `reps` il carico vale com'è. Parametri in `parameters/trialLoad` (`knownLoadConversion`: divisore di Epley e RIR assunto 0), principio di design `P-KNOWN-LOAD-RIR`. Il caso d'oro 01 cambia (80 × 8 → 77,5 kg).

## 0.7.0 — 2026-11-04

- Enfasi del profilo 1.2 (`emphasis`, al massimo due tra `glutes_hamstrings`, `shoulders`, `arms`): il motore aggiunge uno slot in coda a una o due sedute per template, solo se la seduta resta entro `sessionDurationMin`. Motivazione `EMPHASIS`, KB in `kb/emphasis/`, caso d'oro 05. Pull request #9.

## 0.6.0 — 2026-11-04

- Template `ppl_ul_5d` (5 giorni, massa ed entrambi), esercizi per spalle e glutei, copertura dei 45 minuti a 5 giorni, caso d'oro 04. Pull request #7.

## 0.5.0 — 2026-11-04

- Prescrizione `strength` e obiettivo forza nei template, caso d'oro 03, eval a matrice di 324 profili. Pull request #5 e #6.

## 0.4.0 — 2026-11-04

- Template `full_body_3d` (3 giorni), caso d'oro 02. È la versione usata dall'app fino a oggi (commit `01bd162`). Pull request #4.

## 0.3.0 — 2026-11-04

- Contratto 3.0: nomi `{ it, en }`, `askLoad`, `source: manual` per i carichi a mano. Pull request #3.

## 0.2.0 — 2026-11-01

- Primo motore: generazione dei piani dalla KB. Pull request #2.
