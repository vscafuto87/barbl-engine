# Giudice dei piani

Il giudice legge ogni piano generato come lo leggerebbe un coach e segnala i difetti, quasi tutti legati a un principio della KB. Serve a trovare i problemi sistematici del motore e della KB, non a correggere un piano alla volta: un difetto che compare in centinaia di piani dice dove cambiare un template o un passo del motore. Il giudice guarda il piano da fermo: come il piano evolve nelle settimane, con serie riuscite e mancate, è compito del simulatore di stagione dell'app.

## Dove sta

Tutto in `engine/test/judge/`, tranne lo strumento. Non è codice del motore e non cambia nessun piano. Le sue soglie sono di valutazione, non di prescrizione.

- `plan_judge.dart`: i criteri e `judgePlan`, che restituisce i difetti (`Finding`: criterio, dettaglio, costo).
- `plan_details.dart`: i controlli riga per riga (ripetizioni, serie, tecniche, riscaldamento, carichi, calendario, motivazioni).
- `coach_checks.dart`: i controlli nati dal parere cieco sui 118 piani (KB 0.71.0).
- `coach_checks_next.dart`: quelli nati dal secondo parere cieco su 48 piani (KB 0.72.0), con le proprie tabelle delle stazioni.
- `coach_checks_third.dart`: quelli nati dal voto cieco della 0.72.0 (KB 0.73.0).
- `judge_matrix.dart`: la matrice dell'onboarding (7680 piani: 2-6 giorni, 45-90 minuti, cinque obiettivi, tre palestre, tre livelli, senza seme e con i semi 1-9).
- `wide_profiles.dart` e `covering.dart`: i profili larghi (sotto).
- `scorecard.dart`: il voto da 0 a 100.
- `baseline.json` e `baseline.dart`: la regressione; `plan_judge_test.dart` la controlla.
- `judge_mutation_test.dart`: rovina un piano buono in un punto alla volta e controlla che il giudice se ne accorga. Un criterio nuovo vuole qui la sua mutazione.
- `engine/tool/plan_judge.dart`: riga di comando.

## Errori e avvisi

- Un **errore** non è mai accettabile e deve restare a zero, su ogni profilo: il test fallisce anche con un solo caso.
- Un **avviso** è un compromesso (il tempo, l'attrezzatura, gli esclusi). Il test fallisce se i piani o i difetti superano la baseline.

### Errori

| Criterio | Cosa controlla |
| --- | --- |
| `contract_invalid` | il piano non rispetta lo schema |
| `duration_over` | la seduta stimata supera il tempo scelto |
| `duration_mismatch` | P-TIME-ESTIMATE: la durata scritta non è quella dei suoi blocchi |
| `duplicate_in_session` | lo stesso esercizio due volte nella seduta |
| `equipment_missing` | un esercizio o un'alternativa chiede attrezzi che non ci sono |
| `excluded_used` | P-EXCLUDED-EXERCISE: un esercizio escluso nel piano o tra le alternative |
| `kb_mismatch` | muscoli, nome o attrezzo diversi da quelli della KB |
| `alternative_invalid` | un'alternativa è l'esercizio stesso, è già nella seduta, è ripetuta o non regge le ripetizioni dello slot |
| `reps_unsuitable` | P-REPS-FLOOR, P-HINGE-FLOOR: ripetizioni fuori da quelle che l'esercizio regge |
| `sets_out_of_range` | P-SETS-MIN-2: meno serie del minimo o più di 6 per esercizio |
| `unsafe_technique` | P-ADV-FAILURE-LAST-SET: tecnica dell'ultima serie su un esercizio che non la regge, o diversa dal cedimento in un superset |
| `warmup_missing` | P-WARMUP-FIRST-COMPOUND: il primo multiarticolare della seduta senza riscaldamento |
| `rir_invalid` | P-RIR-SEQUENCE: RIR che risale nelle settimane di carico, sotto il minimo del livello, o nessuno scarico alla fine |
| `schedule_invalid` | il calendario non ha ogni seduta una volta, o non nei giorni scelti |
| `load_invalid` | P-KNOWN-LOAD-RIR: carico iniziale nullo o negativo, sopra il massimale stimato, fuori dai manubri della palestra, o prova dove non si può fare |
| `rationale_conflict` | lo stesso esercizio dice che c'è ancora tempo (`TIME-EXTEND`) e che non c'è posto per l'enfasi (`EMPHASIS-SETS`, `EMPHASIS-NO-ROOM`) |
| `rationale_invalid` | una regola senza motivazione, un testo vuoto in una lingua o un segnaposto senza valore |
| `superset_same_primary` | P-SUPERSET-ANTAGONIST: superset tra due esercizi per lo stesso muscolo |
| `superset_main_strength` | P-SUPERSET-COMPOUND: alzata principale in superset con la forza |
| `beginner_too_technical` | P-BEGINNER-SIMPLER: esercizio impegnativo per chi comincia quando la palestra ne offre uno semplice per lo stesso schema |
| `emphasis_loss` | P-EMPHASIS-NO-LOSS: un distretto scelto con meno serie che senza enfasi |
| `not_deterministic` | lo stesso profilo dà due piani diversi |

### Avvisi

| Criterio | Area | Principio | Cosa controlla |
| --- | --- | --- | --- |
| `volume_below_band` | volume | `P-VOL-MIN-10` | un muscolo della fascia sotto il minimo nella settimana 1 (tutti gli obiettivi tranne la forza) |
| `muscle_neglected` | volume | `P-VOL-MIN-10` | un muscolo della fascia a meno di metà del minimo |
| `muscle_absent` | volume | `P-VOL-MIN-10` | un muscolo della fascia senza nessuna serie nella settimana |
| `volume_over_cap` | volume | `P-VOL-BAND-CAP` | un muscolo sopra il tetto della fascia nella settimana più carica |
| `session_volume_over` | volume | `P-VOL-SESSION-CAP` | più serie frazionarie di quante ne rendono in una sola seduta per lo stesso muscolo (non per la forza) |
| `strength_muscle_low` | volume | `P-VOL-FLOOR` | con la forza, un grande gruppo muscolare sotto le 4 serie frazionarie a settimana |
| `priority_inversion` | volume | `P-TIME-TRIM` | un muscolo grande è sotto il minimo di almeno 2 serie mentre il piano dà lavoro diretto a trapezi, avambracci o adduttori, o più di 2 serie sopra il minimo a braccia o polpacci |
| `push_pull_imbalance` | equilibrio | `P-PATTERNS` | serie di spinta e di tirata della settimana oltre 1,6 a 1, con il muscolo dalla parte debole che ha anche meno volume |
| `quad_ham_imbalance` | equilibrio | `P-PATTERNS` | femorali a meno di metà dei quadricipiti, o il contrario |
| `pattern_missing` | equilibrio | `P-PATTERNS` | la settimana non ha spinta e tirata orizzontali e verticali, uno squat o affondo e uno stacco |
| `frequency_below_2` | equilibrio | `P-FREQ-MIN-2` | un grande gruppo muscolare allenato in meno di due sedute |
| `strength_frequency` | equilibrio | `P-FREQ-STR` | con la forza e il bilanciere, spinta e squat pesanti in meno di due sedute o nessuno stacco pesante |
| `main_lift_behind` | equilibrio | `P-STRENGTH-BACKOFF` | con la forza, un’alzata principale con meno serie del rematore della sua seduta o di una variante dello stesso schema; tra due alzate principali conta la prima della settimana |
| `strength_heavy_share` | equilibrio | `P-STRENGTH-REP-ZONE` | quota di serie pesanti sotto quella della prescrizione |
| `lower_back_to_back` | recupero | `P-RECOVERY-48H` | lo stesso muscolo della parte bassa allenato con molte serie in due giorni di fila (calendario predefinito) |
| `upper_back_to_back` | recupero | `P-RECOVERY-48H` | petto, dorso o spalle con almeno 6 serie dirette in due giorni di fila (calendario predefinito) |
| `axial_session` | recupero | `P-AXIAL-SESSION-CAP` | più di 9 serie che caricano la zona lombare nella stessa seduta |
| `axial_back_to_back` | recupero | `P-AXIAL-DAY-BEFORE` | zona lombare caricata in due giorni di fila, almeno 3 serie ciascuno e 9 in tutto (calendario predefinito) |
| `isolation_before_compound` | struttura | `P-EXERCISE-ORDER` | un isolamento prima di un multiarticolare che allena lo stesso muscolo come primario |
| `same_muscle_adjacent` | struttura | `P-ISOLATION-SPREAD` | due isolamenti per lo stesso muscolo uno dopo l'altro quando un altro esercizio della seduta li poteva separare |
| `pattern_overload` | struttura | `P-WEEK-VARIATION` | tre o più esercizi dello stesso pattern nella seduta |
| `superset_far` | struttura | `P-SUPERSET-NEARBY` | superset tra esercizi in posti diversi della palestra |
| `superset_grip` | struttura | `P-SUPERSET-TRIM` | superset tra due esercizi limitati dalla presa |
| `superset_shared_muscle` | struttura | `P-SUPERSET-ANTAGONIST` | il muscolo primario di un esercizio del superset lavora anche nell'altro |
| `superset_uneven` | struttura | `P-SUPERSET-FILL` | le serie dei due esercizi differiscono di 2 o più |
| `superset_awkward` | struttura | `P-SUPERSET-PRACTICAL` | avambracci in superset, uno stacco in superset per chi comincia, o un multiarticolare a cavi, macchina o bilanciere con un isolamento dell'altra metà del corpo |
| `near_duplicate_in_session` | struttura | `P-VARIANT-FAMILY` | due esercizi quasi uguali (stessa famiglia) nella stessa seduta |
| `unregulated_load` | struttura | `P-LOAD-REGULATED` | un esercizio a corpo libero senza carico regolabile (nordic, leg curl scivolato, sissy squat, piegamenti) quando la palestra ne offre uno con il carico per lo stesso schema e lo stesso muscolo |
| `secondary_first` | struttura | `P-SCHEDULE-A-FIRST` | la settimana comincia dalla seduta B di una coppia A e B |
| `session_underused` | tempo | `P-TIME-EXTEND` | meno di tre quarti del tempo scelto, con un muscolo sotto il minimo o con l'obiettivo forza |
| `too_many_exercises` | tempo | `P-SESSION-MAX-EXERCISES` | più di 10 esercizi non facoltativi (9 per chi comincia) |
| `too_few_exercises` | tempo | `P-TIME-TRIM` | meno di 4 esercizi non facoltativi |
| `duplicate_in_week` | varietà | `P-WEEK-VARIATION` | lo stesso multiarticolare in due sedute della settimana (fuori dagli slot di forza) con un equivalente libero; non per chi comincia, che ripete di proposito |
| `beginner_uncommon` | varietà | `P-BEGINNER-FAMILIAR` | variante poco comune per chi comincia quando la palestra offre quella comune |
| `strength_reps_too_low` | struttura | `P-DUMBBELL-REPS` | con la forza, un multiarticolare con i manubri sotto le 6 ripetizioni (8 per chi comincia, 6 con ogni altro attrezzo) |
| `heavy_not_first` | struttura | `P-STRENGTH-ORDER` | con la forza, la seduta non si apre con la sua alzata a 3-5 ripetizioni |
| `heavy_after_deadlift` | struttura | `P-STRENGTH-ORDER` | squat o stacco a 3-5 ripetizioni, 3 serie o più, dopo lo stacco pesante |
| `dumbbell_leg_curl` | struttura | `P-LEG-CURL-MACHINE` | leg curl con il manubrio dove c’è una macchina, o con una tecnica sull’ultima serie |
| `hip_thrust_filler` | struttura | `P-HIP-THRUST-COMPOUND` | hip thrust o ponte con il bilanciere senza riscaldamento, con meno di 90 secondi o dopo polpacci e alzate laterali |
| `superset_two_barbells` | struttura | `P-SUPERSET-ONE-BARBELL` | due esercizi con il bilanciere nello stesso superset |
| `good_morning_after_squat` | struttura | `P-AXIAL-SESSION-CAP` | good morning subito dopo lo squat pesante |
| `calves_session` | volume | `P-VOL-SESSION-CAP` | più di 6 serie di polpacci in un giorno |
| `side_delts_first` | volume | `P-SMALL-YIELD` | più serie ai deltoidi laterali che al più basso tra petto, dorso e quadricipiti, se questo è sotto la fascia |
| `calves_behind_delts` | volume | `P-SMALL-YIELD` | polpacci sotto la fascia con almeno 3 serie meno dei deltoidi laterali |
| `beginner_not_repeated` | varietà | `P-BEGINNER-REPEAT` | chi comincia fa uno schema multiarticolare in più sedute, sempre con un esercizio diverso |
| `beginner_too_many_different` | varietà | `P-BEGINNER-REPEAT` | chi comincia ha più di 18 esercizi diversi a settimana (14 con 2 giorni) |
| `both_without_heavy` | equilibrio | `P-BOTH-HEAVY` | «massa e forza» dai sei mesi in su, con il bilanciere, senza un multiarticolare sotto le 6 ripetizioni |
| `goblet_after_two_years` | struttura | `P-GOBLET-LIMIT` | oltre i due anni, goblet squat con il bilanciere o le macchine a disposizione, o prima di un unilaterale con i manubri |
| `superset_two_places` | struttura | `P-SUPERSET-NEARBY` | superset che occupa due stazioni, o una panca con due inclinazioni |
| `rear_delts_forgotten` | equilibrio | `P-REAR-DELTS` | deltoidi posteriori a non più di 3,5 serie con i laterali ad almeno 7 |
| `hinge_before_deadlift` | recupero | `P-STRENGTH-HINGE-SPACING` | stacco rumeno pesante nei due giorni prima dello stacco |
| `deadlift_after_squat` | recupero | `P-AXIAL-SESSION-CAP` | fuori dalla forza, stacco da terra dopo lo squat |
| `hip_thrust_station` | struttura | `P-HIP-THRUST-COMPOUND` | hip thrust a macchina o multipower sotto i 90 s o senza riscaldamento |
| `hip_thrust_dumbbell` | struttura | `P-HIP-THRUST-COMPOUND` | hip thrust con manubrio dove ci sono bilanciere o macchina |
| `dumbbell_reps` | struttura | `P-DUMBBELL-REPS` | multiarticolare con manubri sotto 6 ripetizioni (8 per chi comincia) o con un intervallo più stretto di 4 |
| `swap_light_first` | struttura | `P-SWAP-HEAVY` | la prima alternativa di un’alzata a 3-5 è con i manubri |
| `calves_spread` | recupero | `P-CALVES-SPREAD` | polpacci in giorni consecutivi o in più di tre sedute |
| `side_delts_spread` | recupero | `P-SIDE-DELTS-SPREAD` | alzate laterali in due giorni di fila (calendario predefinito) |
| `calves_once` | equilibrio | `P-FREQ-MIN-2` | polpacci in meno di due sedute, da 60 minuti in su |
| `variants_not_repeated` | varietà | `P-ISOLATION-REPEAT` | più di due famiglie di isolamenti cambiano variante nella settimana |
| `kickback_only` | struttura | `P-TRICEPS-KICKBACK` | il kickback è l’unico isolamento dei tricipiti |
| `glutes_highest` | equilibrio | `P-GLUTES-CAP` | senza enfasi, i glutei sono il muscolo con più serie |
| `strength_no_deadlift` | equilibrio | `P-STRENGTH-NOVICE` | forza con il bilanciere senza stacco da terra |
| `bench_behind_press` | equilibrio | `P-STRENGTH-STRUCTURE` | forza con meno serie di panca che di distensioni sopra la testa |
| `strength_time_unused` | tempo | `P-STRENGTH-TIME` | almeno 20 minuti liberi a seduta con un grande gruppo sotto 8 serie |
| `strength_press_light` | struttura | `P-STRENGTH-STRUCTURE` | con il bilanciere, nessun military press nella forza |
| `goblet_only` | struttura | `P-GOBLET-LIMIT` | dai sei mesi il goblet squat è l’unico lavoro principale per i quadricipiti |
| `goblet_with_barbell` | struttura | `P-GOBLET-LIMIT` | dai sei mesi il goblet squat apre le gambe anche con il bilanciere |
| `novice_strength_light` | struttura | `P-STRENGTH-NOVICE` | forza di chi comincia con i manubri tutta a 8 ripetizioni o più |
| `dumbbell_long_rest` | tempo | `P-DUMBBELL-REST` | forza con i manubri e più di 180 secondi di recupero |
| `strength_lift_once` | equilibrio | `P-STRENGTH-EXPOSURE` | squat o cerniera una volta sola, con tempo e giorni per due |
| `no_direct_arms` | volume | `P-ARMS-DIRECT` | nessuna serie diretta per bicipiti o tricipiti, fuori dalla forza |
| `minor_filler` | volume | `P-FILL-LAST` | trapezio, avambracci, abduttori o adduttori con un altro muscolo sotto la fascia |
| `novice_volume` | volume | `P-NOVICE-SESSION` | più di 22 serie o 7 esercizi in una seduta di chi comincia |
| `no_lat_work` | equilibrio | `P-LAT-WITHOUT-PULLDOWN` | tre sedute di soli rematori, uno ripetuto, senza pullover |
| `vertical_pull_once` | equilibrio | `P-VERTICAL-PULL-TWICE` | da 4 giorni una sola tirata dall’alto e almeno 7 serie di rematore |
| `no_incline` | equilibrio | `P-CHEST-ANGLES` | due spinte orizzontali o più e nessuna inclinata |
| `lateral_before_press` | struttura | `P-EXERCISE-ORDER` | alzate laterali prima di una distensione sopra la testa |
| `superset_walking` | struttura | `P-SUPERSET-NEARBY` | affondi camminati in superset con un’altra postazione |
| `superset_reload` | struttura | `P-SUPERSET-NEARBY` | due esercizi in superset sullo stesso bilanciere o multipower |
| `no_alternatives` | varietà | scelta di valutazione | «Sostituisci» senza alternative per un esercizio non facoltativo |
| `alternative_off_target` | varietà | scelta di valutazione | un'alternativa allena un altro muscolo primario |

## Voto

Ogni area (sicurezza 10, volume 30, equilibrio 20, recupero 12, struttura 12, tempo 8, varietà 8) parte da 100 e perde i punti dei suoi difetti; il totale è la media pesata. Un errore azzera la sicurezza e tiene il totale sotto 50. I pesi dicono che cosa conta di più per il risultato e servono a confrontare versioni e a trovare i piani peggiori, non a dare un giudizio assoluto. La baseline tiene anche media, quinto percentile e minimo.

## Profili larghi

La matrice copre solo le scelte principali. I profili larghi combinano ogni campo che l'app può scrivere: enfasi (nessuna, una, due), zone da proteggere, esercizi esclusi (pochi, molti, un pattern intero), carichi noti, giorni scelti (anche consecutivi e nel fine settimana), sbarra e parallele, serie dei manubri, attrezzature parziali, ciclo precedente (`keep`, `avoid`, entrambi) e seme, con tutti gli obiettivi, i livelli e le durate.

- **Copertura**: un disegno deterministico in cui ogni coppia ammessa di valori compare in almeno un profilo (`--strength 3` per le terne).
- **Fuzz**: profili casuali con seme e quantità dati, quindi ripetibili. Nel test sono 400 con seme fisso; prima di una modifica importante conviene lanciarne migliaia con semi diversi.

Per ogni profilo con l'enfasi si genera anche il piano senza, per controllare che il distretto non perda serie, e ogni piano si genera due volte.

## Comandi

```
cd engine
dart run tool/plan_judge.dart                          # matrice: voti, criteri, gruppi
dart run tool/plan_judge.dart --wide                   # copertura a coppie
dart run tool/plan_judge.dart --wide --strength 3 --fuzz 5000 --seed 7
dart run tool/plan_judge.dart --criterion pattern_missing
dart run tool/plan_judge.dart --worst 20               # i piani peggiori
dart run tool/plan_judge.dart --where 4d-strength      # solo le chiavi che lo contengono
dart run tool/plan_judge.dart --show CHIAVE            # il piano come lo legge un coach
dart run tool/plan_judge.dart --update-baseline        # dopo una correzione, nella stessa PR
```

Dopo una modifica del motore o della KB si guardano, in ordine: gli errori (zero), i criteri che peggiorano, i peggiori 20, e una ventina di piani diversi con `--show`. I numeri non vedono tutto.

## Stato (KB 0.74.0)

Tre ritocchi chiesti dopo la 0.73.0, senza peggiorare il resto. Piani sui 7680 della matrice, con lo stesso giudice sulle due versioni; gli altri criteri non cambiano, gli errori sono a zero.

| Criterio | 0.73.0 | 0.74.0 |
| --- | --- | --- |
| `side_delts_spread` (nuovo) | 1075 | 267 |
| `vertical_pull_once` | 320 | 166 |
| `no_incline` | 100 | 0 |
| `beginner_not_repeated` | 275 | 261 |
| `no_lat_work` | 179 | 167 |

Il voto medio resta 95,7, il quinto percentile 80,3 e il minimo 62,0.

Su 6125 profili a caso (`--wide --fuzz 6000`) nessun criterio ha più piani della 0.73.0 (semi 73125 / 73126): deltoidi laterali 1009 → 572 / 974 → 560, una sola tirata dall'alto 147 → 75 / 160 → 72, nessuna spinta inclinata 53 → 20 / 46 → 18. Qui 25 e 16 piani hanno alzate laterali in giorni di fila che prima non c'erano: gli scambi delle tirate e delle spinte cambiano anche ciò che entra dopo. Nei 525 profili fissi del test un piano già segnalato per il tempo libero ha una seduta segnalata in più (22 → 23).

Che cosa resta, e perché:

- **`vertical_pull_once`**: 120 dei 166 piani sono di forza, dove lo scambio toglierebbe serie pesanti o non sta nel tempo; gli altri sono da 45 minuti, tranne uno da 60.
- **`side_delts_spread`**: 267 piani, tutti da 4 giorni, in cui separare le alzate toglierebbe lavoro a un altro muscolo o allungherebbe la seduta. Sono serie leggere, quindi è il compromesso minore.

Nella valutazione dei template (`eval`) un superset del piano può avere anche una spinta inclinata o il rematore appoggiato di `pressAngle`, perché ora è la KB a prevederli.

## Stato (KB 0.73.0)

Un altro parere cieco sui piani della 0.72.0: media 9,32 su 10, nessun difetto grave, 85% dei piani a 9 o più. I difetti confermati sono criteri nuovi (`coach_checks_third.dart`), ognuno con la sua prova di mutazione. Piani / difetti sui 7680 piani della matrice, con lo stesso giudice (quello della 0.73.0) sulle due versioni; i criteri che mancano non cambiano, gli errori sono a zero.

| Criterio | 0.72.0 | 0.73.0 |
| --- | --- | --- |
| `beginner_not_repeated` | 278 / 321 | 275 / 318 |
| `beginner_too_many_different` | 256 / 256 | 180 / 180 |
| `calves_behind_delts` | 314 / 314 | 218 / 218 |
| `calves_once` | 846 / 846 | 715 / 715 |
| `dumbbell_long_rest` | 520 / 920 | 0 / 0 |
| `duplicate_in_week` | 269 / 272 | 57 / 57 |
| `frequency_below_2` | 120 / 150 | 93 / 123 |
| `glutes_highest` | 52 / 52 | 11 / 11 |
| `goblet_only` | 640 / 640 | 0 / 0 |
| `goblet_with_barbell` | 316 / 316 | 0 / 0 |
| `hip_thrust_filler` | 112 / 112 | 88 / 88 |
| `lateral_before_press` | 800 / 800 | 0 / 0 |
| `main_lift_behind` | 79 / 79 | 13 / 13 |
| `minor_filler` | 538 / 614 | 0 / 0 |
| `muscle_absent` | 56 / 56 | 2 / 2 |
| `muscle_neglected` | 947 / 2291 | 801 / 1958 |
| `no_direct_arms` | 894 / 894 | 442 / 442 |
| `no_incline` | 817 / 817 | 100 / 100 |
| `no_lat_work` | 182 / 182 | 179 / 179 |
| `novice_strength_light` | 160 / 160 | 0 / 0 |
| `novice_volume` | 1019 / 2106 | 675 / 1200 |
| `pattern_overload` | 21 / 21 | 6 / 6 |
| `push_pull_imbalance` | 110 / 110 | 101 / 101 |
| `quad_ham_imbalance` | 90 / 90 | 40 / 40 |
| `rear_delts_forgotten` | 8 / 8 | 4 / 4 |
| `session_underused` | 265 / 458 | 224 / 440 |
| `strength_frequency` | 40 / 40 | 0 / 0 |
| `strength_heavy_share` | 221 / 221 | 77 / 77 |
| `strength_lift_once` | 170 / 170 | 0 / 0 |
| `strength_muscle_low` | 130 / 150 | 90 / 90 |
| `strength_press_light` | 123 / 123 | 120 / 120 |
| `superset_far` | 43 / 43 | 0 / 0 |
| `superset_reload` | 43 / 43 | 0 / 0 |
| `superset_uneven` | 64 / 64 | 13 / 13 |
| `superset_walking` | 302 / 302 | 0 / 0 |
| `too_few_exercises` | 140 / 160 | 40 / 40 |
| `variants_not_repeated` | 122 / 122 | 117 / 117 |
| `vertical_pull_once` | 321 / 321 | 320 / 320 |
| `volume_below_band` | 2868 / 15513 | 2852 / 15594 |
| voto medio | 93,6 | 95,7 |
| quinto percentile | 70,8 | 80,3 |
| minimo | 60,4 | 62,0 |

Nessun criterio ha più piani di prima: un test (`reference_0_72.json`) lo tiene fermo. Nei piani sotto la fascia i muscoli segnalati sono però 81 in più (15513 → 15594): lo stesso piano può avere un muscolo in più appena sotto il minimo. La quota pesante della 0.72.0 è misurata con la sua KB, perché dipende dalle ripetizioni che la KB prescrive.

Due criteri sono arrivati per ultimi e non hanno una colonna per la 0.72.0:

- **`strength_session_volume`**: con la forza più di 12 serie per un muscolo nella stessa seduta (`sessionMaxByGoal`). Nella 0.72.0 le sedute con 13, 14 e 15 serie di dorso erano 76, 30 e 15.
- **`floor_press_with_bench`**: il floor press con i manubri dove c'è una panca (`P-FLOOR-PRESS-FALLBACK`). Nella 0.72.0 aveva 835 posti con i soli manubri, 317 in casa e 66 in palestra completa.

### Profili a caso

Su 6125 profili estratti a caso (`--wide --fuzz 6000`) nessun errore. Con il seme 73125 il voto medio va da 93,7 a 95,3 e il quinto percentile da 72,6 a 80,6; con il seme 73126 da 93,8 a 95,4 e da 73,7 a 81,0. Qui alcuni criteri hanno pochi piani in più della 0.72.0 (primo seme / secondo seme):

- good morning dopo lo squat 68 → 75 / 55 → 61, kickback come unico isolamento 183 → 191 / 199 → 201;
- superset in due posti 319 → 333 / 336 → 340, con due bilancieri 27 → 29 nel primo seme;
- esercizi senza carico regolabile 32 → 37 / 25 → 29, stesso muscolo in due isolamenti di fila 9 → 11 / 8 → 11;
- solo nel primo: varianti che cambiano 237 → 244, una sola tirata dall'alto 144 → 147, tempo libero nella forza 0 → 3, floor press con una panca 0 → 1, alternativa senza carico prima 6 → 7;
- solo nel secondo: deltoidi laterali davanti agli altri 13 → 19, tempo libero nella forza 0 → 1, stacco dopo lo squat 19 → 20, esercizi quasi uguali 7 → 8.

### Che cosa cambia nel giudice, e perché

- **Chi comincia**: il minimo della fascia resta 10. Una seduta oltre 22 serie o 7 esercizi è un difetto (`novice_volume`), anche se il motore ci arriva apposta quando un muscolo resterebbe sotto il minimo o allenato una volta sola (`P-NOVICE-SESSION`): i 675 piani rimasti sono questi. Una loro seduta che finisce prima non è più `session_underused`. Vale anche quando si giudica la 0.72.0.
- **Forza con i manubri sotto i sei mesi**: le ripetizioni attese sono 6-10 invece di 8-12 (`P-STRENGTH-NOVICE`).
- **Forza senza bilanciere**: la quota di serie pesanti richiesta è 0,45, perché i soli manubri non permettono di più.
- **`beginner_too_many_different`**: la sua prova di mutazione cambia anche i multiarticolari, perché con meno esercizi a seduta gli isolamenti da soli non bastano a superare la soglia.
- **`no_lat_work`** conta solo un rematore davvero ripetuto e non chi comincia, che li ripete di proposito: tre rematori diversi allenano punti diversi del dorso.
- **Eval**: in un superset del piano può stare un isolamento aggiunto per lo stesso focus della seduta (`P-VOL-FLOOR`), se il compagno è un candidato del template.

### Che cosa resta

- **`no_direct_arms`**: 440 piani su 442 sono da 45 minuti.
- **`vertical_pull_once`** e **`no_lat_work`**: una sola tirata dall'alto nel 5 giorni, e rematori ripetuti dove la lat machine non c'è.
- **`push_pull_imbalance`**: 101 piani dove dare serie alle tirate toglierebbe un muscolo dalla fascia o un'alzata.

## Stato (KB 0.72.0)

Un altro parere cieco: 48 piani della 0.71.0, media 9,26 su 10, nessun difetto grave. I difetti trovati sono 19 criteri nuovi (`coach_checks_next.dart`), ognuno con la sua prova di mutazione. Piani / difetti sui 7680 piani della matrice, con lo stesso giudice (quello della 0.72.0) sulle due versioni; i criteri che mancano non cambiano, gli errori sono a zero.

| Criterio | 0.71.0 | 0.72.0 |
| --- | --- | --- |
| `volume_below_band` | 2539 / 14415 | 2868 / 15513 |
| `muscle_neglected` | 1076 / 2420 | 947 / 2291 |
| `strength_muscle_low` | 120 / 140 | 130 / 150 |
| `muscle_absent` | 46 / 46 | 56 / 56 |
| `priority_inversion` | 6 / 11 | 0 / 0 |
| `push_pull_imbalance` | 57 / 57 | 110 / 110 |
| `quad_ham_imbalance` | 32 / 32 | 90 / 90 |
| `frequency_below_2` | 210 / 262 | 120 / 150 |
| `strength_frequency` | 35 / 35 | 40 / 40 |
| `main_lift_behind` | 67 / 67 | 79 / 79 |
| `strength_heavy_share` | 211 / 211 | 221 / 221 |
| `axial_back_to_back` | 75 / 75 | 74 / 74 |
| `same_muscle_adjacent` | 0 / 0 | 4 / 4 |
| `pattern_overload` | 25 / 25 | 21 / 21 |
| `superset_far` | 232 / 232 | 0 / 0 |
| `superset_uneven` | 81 / 81 | 64 / 64 |
| `session_underused` | 346 / 703 | 344 / 616 |
| `too_few_exercises` | 147 / 156 | 140 / 160 |
| `duplicate_in_week` | 92 / 92 | 269 / 272 |
| `hip_thrust_filler` | 79 / 79 | 112 / 112 |
| `side_delts_first` | 475 / 475 | 48 / 48 |
| `calves_behind_delts` | 428 / 428 | 314 / 314 |
| `beginner_not_repeated` | 120 / 120 | 278 / 321 |
| `beginner_too_many_different` | 177 / 177 | 256 / 256 |
| `beginner_reps_low` | 480 / 1280 | 0 / 0 |
| `goblet_after_two_years` | 1342 / 2292 | 0 / 0 |
| `superset_two_places` | 4480 / 7319 | 0 / 0 |
| `rear_delts_forgotten` | 1093 / 1093 | 8 / 8 |
| `hinge_before_deadlift` | 100 / 100 | 0 / 0 |
| `deadlift_after_squat` | 630 / 630 | 0 / 0 |
| `hip_thrust_station` | 606 / 651 | 0 / 0 |
| `hip_thrust_dumbbell` | 325 / 336 | 0 / 0 |
| `dumbbell_reps` | 3811 / 12521 | 0 / 0 |
| `swap_light_first` | 720 / 800 | 0 / 0 |
| `calves_spread` | 2144 / 2144 | 0 / 0 |
| `calves_once` | 938 / 938 | 846 / 846 |
| `variants_not_repeated` | 2457 / 2457 | 122 / 122 |
| `kickback_only` | 432 / 432 | 0 / 0 |
| `glutes_highest` | 210 / 210 | 52 / 52 |
| `strength_no_deadlift` | 320 / 320 | 0 / 0 |
| `bench_behind_press` | 100 / 100 | 0 / 0 |
| `strength_time_unused` | 20 / 20 | 0 / 0 |
| `strength_press_light` | 660 / 660 | 123 / 123 |
| voto medio | 90,8 | 95,5 |
| quinto percentile | 73,6 | 77,4 |
| minimo | 55,2 | 62,0 |

Sui profili larghi (`--wide --fuzz 6000 --seed 72125`, 6125 piani) nessun errore, voto medio 90,9 → 95,1 e quinto percentile 74,6 → 78,2. Con attrezzature parziali, esclusi o zone protette restano 332 piani con un superset in due posti (erano 3489), 451 con i polpacci in giorni vicini (2020) e 201 con il solo kickback per i tricipiti (468); 88 piani superano il tetto della fascia (36).

Tre criteri vecchi leggono in modo diverso, su entrambe le versioni: `duplicate_in_week` conta solo i multiarticolari, perché gli isolamenti ora si ripetono di proposito; `beginner_too_technical` e `beginner_not_repeated` non contano lo stacco da terra leggero della forza (`P-STRENGTH-NOVICE`).

## Stato (KB 0.71.0)

Terzo parere cieco: 118 piani letti come un coach, media 6,8 su 10 contro 96 su 100 del giudice. I difetti trovati sono diventati 13 criteri (`coach_checks.dart`), ognuno con la sua prova di mutazione. Piani / difetti sui 7680 piani della matrice con lo stesso giudice (quello della 0.71.0) sulla KB 0.70.0 e sulla 0.71.0; i criteri che mancano non cambiano, gli errori sono a zero.

| Criterio | 0.70.0 | 0.71.0 |
| --- | --- | --- |
| `volume_below_band` | 2589 / 13904 | 2539 / 14415 |
| `muscle_neglected` | 1154 / 2621 | 1076 / 2420 |
| `muscle_absent` | 33 / 33 | 46 / 46 |
| `priority_inversion` | 0 / 0 | 6 / 11 |
| `push_pull_imbalance` | 29 / 29 | 57 / 57 |
| `quad_ham_imbalance` | 75 / 75 | 32 / 32 |
| `frequency_below_2` | 194 / 244 | 210 / 262 |
| `strength_frequency` | 0 / 0 | 35 / 35 |
| `main_lift_behind` | 100 / 105 | 67 / 67 |
| `strength_heavy_share` | 150 / 150 | 211 / 211 |
| `axial_back_to_back` | 86 / 86 | 75 / 75 |
| `superset_far` | 1177 / 1336 | 232 / 232 |
| `superset_uneven` | 90 / 90 | 81 / 81 |
| `session_underused` | 360 / 714 | 346 / 703 |
| `too_few_exercises` | 215 / 232 | 147 / 156 |
| `duplicate_in_week` | 41 / 41 | 92 / 92 |
| `strength_reps_too_low` | 1560 / 10504 | 0 / 0 |
| `heavy_not_first` | 480 / 480 | 0 / 0 |
| `heavy_after_deadlift` | 240 / 240 | 0 / 0 |
| `dumbbell_leg_curl` | 2291 / 4108 | 0 / 0 |
| `hip_thrust_filler` | 1810 / 1883 | 79 / 79 |
| `superset_two_barbells` | 971 / 1104 | 0 / 0 |
| `good_morning_after_squat` | 431 / 431 | 0 / 0 |
| `calves_session` | 149 / 149 | 0 / 0 |
| `side_delts_first` | 905 / 905 | 475 / 475 |
| `calves_behind_delts` | 710 / 710 | 428 / 428 |
| `beginner_not_repeated` | 2200 / 5910 | 120 / 120 |
| `beginner_too_many_different` | 1538 / 1538 | 177 / 177 |
| `both_without_heavy` | 586 / 586 | 0 / 0 |
| voto medio | 90,4 | 95,5 |
| quinto percentile | 70,4 | 78,7 |
| minimo | 62,0 | 58,0 |

Sui profili larghi (`--wide --fuzz 6000 --seed 71125`, 6125 piani) nessun errore, voto medio 91,2 → 95,4 e quinto percentile 72,9 → 78,3; restano 36 superset con due bilancieri (erano 779) e 52 good morning dopo lo squat (332), con esclusi o zone protette o palestre con pochi attrezzi.

Tre criteri vecchi leggono in modo diverso, su entrambe le versioni: `strength_frequency` conta anche il giorno leggero (fino a 8 ripetizioni) se la settimana ne ha uno pesante; `strength_heavy_share` conta come pesanti i manubri al loro intervallo più basso; `superset_far` non considera più vicini due bilancieri e considera vicine leg extension e leg curl.

Peggiorano, e perché:

- `volume_below_band`: meno piani ma più difetti, quasi tutti deltoidi laterali che cedono serie ai muscoli grandi e scendono sotto il loro minimo di 8.
- `strength_heavy_share`: il secondo squat della settimana è a 5-8 ripetizioni e non conta come pesante.
- `strength_frequency`: forza a 3 giorni da 45 minuti, dove lo squat leggero di Full C esce per il tempo. Tenerlo da principale non fa stare la seduta in 45 minuti; mettere il rematore da complementare raddoppia i piani con spinta e tirata squilibrate.
- `push_pull_imbalance`: forza a 2 giorni e a 4 giorni da 45 minuti (38 piani su 57), il resto quasi tutto a 2 giorni da 45 minuti.
- `duplicate_in_week`: il rematore con manubrio torna in due sedute, soprattutto a 4 giorni in casa, perché quello con il bilanciere non sta più in superset con la panca.
- `muscle_absent`, `priority_inversion`, `frequency_below_2`: pochi piani a 2 giorni o da 45 minuti (e 6 a 6 giorni in casa).
- Enfasi: 927 posti applicati nella matrice dell’enfasi invece di 937.
- Voto minimo: «massa e forza» a 2 giorni da 45 minuti.

Restano: deltoidi laterali davanti a un muscolo grande (in tre piani su quattro di una serie o meno, mai oltre 3), dove una serie di squat costa due alzate laterali e la settimana ci perderebbe; esercizi diversi per chi comincia a 4 e 5 giorni con palestra completa (19-21); hip thrust dopo un superset di stacco e polpacci a 5 giorni da 45 minuti, un ordine accettabile; una panca diversa a 2 giorni, perché nel superset con la lat machine il bilanciere sarebbe lontano.

Provati e scartati: affondo bulgaro al posto del goblet squat con i soli manubri (a un lato alla volta la serie dura il doppio: muscoli a meno di metà del minimo 2420 → 2480, quinto percentile del voto 78,7 → 76,5); unire due isolamenti da 2 serie (nella matrice quasi tutte le coppie sono un superset e un singolo con una tecnica diversa: nessun piano cambiava).

## Stato (KB 0.70.0)

Secondo parere: 45 piani letti alla cieca (senza guardare voti né documenti), con un voto da 1 a 10, poi confrontati con il giudice. Piani / difetti con lo stesso giudice (quello della 0.70.0), della 0.69.0 e della 0.70.0. Il fuzz è `--fuzz 3000 --seed 9305`. I criteri che mancano non cambiano; gli errori sono a zero.

| Criterio | Matrice, prima | Matrice, dopo | Fuzz, prima | Fuzz, dopo |
| --- | --- | --- | --- | --- |
| `volume_below_band` | 2569 / 13870 | 2589 / 13904 | 1090 / 5496 | 1103 / 5513 |
| `muscle_neglected` | 1144 / 2557 | 1154 / 2621 | 433 / 938 | 426 / 942 |
| `volume_over_cap` | 0 / 0 | 0 / 0 | 20 / 20 | 17 / 17 |
| `strength_muscle_low` | 123 / 143 | 120 / 140 | 55 / 70 | 52 / 67 |
| `muscle_absent` | 30 / 30 | 33 / 33 | 18 / 18 | 20 / 20 |
| `priority_inversion` | 2 / 4 | 0 / 0 | 1 / 2 | 0 / 0 |
| `push_pull_imbalance` | 17 / 17 | 29 / 29 | 8 / 8 | 10 / 10 |
| `quad_ham_imbalance` | 69 / 69 | 75 / 75 | 11 / 11 | 12 / 12 |
| `pattern_missing` | 0 / 0 | 0 / 0 | 12 / 12 | 11 / 11 |
| `frequency_below_2` | 194 / 244 | 194 / 244 | 92 / 114 | 86 / 108 |
| `main_lift_behind` | 240 / 289 | 100 / 105 | 75 / 91 | 27 / 28 |
| `strength_heavy_share` | 162 / 162 | 150 / 150 | 101 / 101 | 102 / 102 |
| `axial_session` | 0 / 0 | 0 / 0 | 6 / 6 | 7 / 7 |
| `axial_back_to_back` | 82 / 82 | 86 / 86 | 15 / 15 | 22 / 22 |
| `pattern_overload` | 25 / 25 | 25 / 25 | 46 / 50 | 45 / 48 |
| `superset_far` | 503 / 563 | 500 / 560 | 236 / 257 | 242 / 266 |
| `unregulated_load` | 0 / 0 | 0 / 0 | 23 / 28 | 21 / 24 |
| `superset_uneven` | 113 / 122 | 90 / 90 | 86 / 95 | 83 / 91 |
| `session_underused` | 360 / 717 | 360 / 714 | 148 / 300 | 148 / 298 |
| `too_many_exercises` | 0 / 0 | 0 / 0 | 4 / 4 | 6 / 6 |
| `too_few_exercises` | 215 / 227 | 215 / 232 | 94 / 102 | 92 / 101 |
| `duplicate_in_week` | 200 / 200 | 142 / 142 | 246 / 284 | 216 / 246 |
| `no_alternatives` | 0 / 0 | 0 / 0 | 8 / 9 | 8 / 10 |
| voto medio | 95,9 | 95,9 | 95,6 | 95,7 |
| quinto percentile | 79,0 | 79,0 | 79,0 | 79,0 |
| minimo | 62,0 | 62,0 | 65,4 | 66,0 |

`unregulated_load` legge `loadFallback` della KB, quindi prima non contava le cinque riserve nuove. Contate a mano, erano in 5773 posti della matrice; restano 589 abduzioni su un fianco, in casa o con i soli manubri, dove non c’è un’altra abduzione con il carico. Erano 298: sono estensioni da due serie che ora riempiono il posto dell’hip thrust a una gamba.

**Accordo con il giudice.** Media dei voti del lettore 7,5 su 10, del giudice 97 su 100; la correlazione è quasi nulla (Pearson 0,16, Spearman -0,05 su 45 piani). Il giudice dà quasi sempre il massimo e scende solo per il volume dei 2 giorni e delle sedute corte, che il lettore ha perdonato; il lettore ha tolto punti per la scelta degli esercizi e per l’ordine delle priorità, che il giudice non vedeva. Il voto dice se un piano ha difetti noti, non se è un buon piano: 100 non vuol dire «niente da migliorare».

Peggiorano, e perché:

- `push_pull_imbalance`: forza a 2 giorni e a 4 giorni da 45 minuti. La serie che andava al rematore ora è della panca, e chi potrebbe cederne è già al minimo.
- `volume_below_band`, `muscle_neglected` e `muscle_absent`: soprattutto i glutei nelle sedute corte in casa, perché il leg curl con manubrio non li conta come secondari e quello scivolato sì, e i polpacci a 2 giorni da 45 minuti.
- `quad_ham_imbalance`: forza a 3 giorni da 45 minuti, avanzati in casa: 9,5 serie contro 4,5, appena oltre la soglia.
- `axial_back_to_back`: al posto del rematore inverso torna quello con il bilanciere, il giorno dopo o prima delle gambe.
- Enfasi: 937 posti applicati invece di 960; il calo più netto è a 2 giorni da 45 minuti in casa (10 → 0), dove ogni muscolo è già sotto il minimo.
- `main_lift_behind`: nei 100 piani che restano l’alzata di gara ha quasi sempre una serie in meno; sembra fermarla il tempo della sua seduta o il tetto di un muscolo (dedotto dal motore, non tracciato caso per caso).

## Stato (KB 0.69.0)

Lettura di 44 piani come un coach, poi correzioni a motore e KB. Piani / difetti con lo stesso giudice (quello della 0.69.0) sui 7680 piani della matrice, della 0.68.0 e della 0.69.0. I criteri che mancano non cambiano; gli errori sono a zero.

| Criterio | Prima | Dopo |
| --- | --- | --- |
| `volume_below_band` | 2551 / 14145 | 2569 / 13870 |
| `muscle_neglected` | 1148 / 2368 | 1144 / 2557 |
| `strength_muscle_low` | 173 / 205 | 123 / 143 |
| `muscle_absent` | 84 / 84 | 30 / 30 |
| `priority_inversion` | 0 / 0 | 2 / 4 |
| `push_pull_imbalance` | 303 / 303 | 17 / 17 |
| `quad_ham_imbalance` | 132 / 132 | 69 / 69 |
| `frequency_below_2` | 277 / 383 | 194 / 244 |
| `strength_heavy_share` | 194 / 194 | 162 / 162 |
| `axial_back_to_back` | 79 / 79 | 82 / 82 |
| `pattern_overload` | 130 / 130 | 25 / 25 |
| `superset_far` | 764 / 859 | 503 / 563 |
| `superset_uneven` | 129 / 140 | 113 / 122 |
| `session_underused` | 406 / 833 | 360 / 717 |
| `too_few_exercises` | 160 / 163 | 215 / 227 |
| `duplicate_in_week` | 207 / 207 | 200 / 200 |
| voto medio | 95,3 | 95,9 |
| quinto percentile | 78,0 | 79,0 |
| minimo | 50,0 | 62,0 |

`unregulated_load` legge `loadFallback` della KB, che la 0.68.0 non aveva sui cinque esercizi nuovi: per questo prima vale zero. Contati a mano, quei cinque comparivano in 3976 piani su 7680; ora in 1930, solo `reverse_nordic` e `sissy_squat` dove manca la leg extension.

Peggiorano, e perché:

- `muscle_neglected`: qualche serie in meno a bicipiti e tricipiti nelle sedute da 45 minuti, che servono a tenere petto, dorso e gambe in due sedute.
- `too_few_exercises`: forza a 45 minuti o con i soli manubri, dove le serie pesanti occupano il tempo e la quota pesante non lascia aggiungere altro.
- `axial_back_to_back` e `priority_inversion`: pochi piani, i secondi due a 6 giorni da 45 minuti in casa, dove trapezi e avambracci stanno nelle sedute di tirata e i femorali in quelle per le gambe: il tempo non si può spostare.
- Enfasi: trova posto meno spesso, perché il piano ha meno serie da cedere. Su 2520 profili (ogni enfasi da sola e in coppia, massa e forza, tre palestre) i distretti che guadagnano serie passano da 3120 a 3051; il calo più grande è a 2 giorni con due distretti (254 → 218). Le serie totali dei distretti scelti restano quasi pari: da +0,7% a 6 giorni a -2,3% a 2 giorni.
- Nel campione della baseline larga (525 profili) media e minimo salgono (95,2 → 95,6 e 56,8 → 64,8) ma il quinto percentile scende da 75,5 a 73,9; sul fuzz di 3000 profili (seme 9104) sale da 77,8 a 78,7.

- `priority_inversion`, ricontrollato: nelle sedute per le gambe una serie in più ai femorali non entra: in un caso la seduta supera i 45 minuti, nell’altro sembra fermarla il tetto settimanale dei glutei (dedotto, non tracciato).

Spinta e tirata (`P-PUSH-PULL`): l'ultimo passo del motore dà serie alle tirate finché le spinte non sono più di 1,25 volte tanto. Restano 17 piani, a 2 giorni (forza a 75 e 90 minuti, gli altri obiettivi a 45 e 75) e uno a 4 giorni da 45: chi potrebbe cedere è già al minimo, oppure la quota di serie pesanti scenderebbe. Resta anche il volume sotto la fascia delle sedute corte.

## Stato (KB 0.68.0)

Sul tempo che non basta (`P-REST-SHORT`, `P-VOL-FLOOR`). Piani / difetti con lo stesso giudice, sui piani della 0.67.0 e della 0.68.0; i larghi sono quelli della baseline. I criteri che mancano non cambiano.

| Criterio | Matrice, prima | Matrice, dopo | Larghi, prima | Larghi, dopo |
| --- | --- | --- | --- | --- |
| `volume_below_band` | 3047 / 16237 | 2551 / 14145 | 206 / 1054 | 172 / 899 |
| `muscle_neglected` | 1550 / 2792 | 1148 / 2368 | 107 / 211 | 77 / 194 |
| `volume_over_cap` | 0 / 0 | 0 / 0 | 3 / 3 | 4 / 4 |
| `muscle_absent` | 534 / 534 | 84 / 84 | 47 / 48 | 3 / 3 |
| `priority_inversion` | 12 / 12 | 0 / 0 | 2 / 2 | 0 / 0 |
| `push_pull_imbalance` | 290 / 290 | 303 / 303 | 8 / 8 | 11 / 11 |
| `quad_ham_imbalance` | 129 / 129 | 132 / 132 | 1 / 1 | 1 / 1 |
| `pattern_missing` | 0 / 0 | 0 / 0 | 2 / 2 | 3 / 3 |
| `frequency_below_2` | 315 / 415 | 277 / 383 | 19 / 25 | 15 / 24 |
| `axial_session` | 114 / 114 | 0 / 0 | 8 / 8 | 1 / 1 |
| `axial_back_to_back` | 75 / 75 | 79 / 79 | 2 / 2 | 3 / 3 |
| `superset_uneven` | 256 / 267 | 129 / 140 | 33 / 35 | 19 / 20 |
| `session_underused` | 406 / 833 | 406 / 833 | 20 / 36 | 22 / 44 |

| Voto | Matrice, prima | Matrice, dopo | Larghi, prima | Larghi, dopo |
| --- | --- | --- | --- | --- |
| media | 94,5 | 95,5 | 94,3 | 95,3 |
| quinto percentile | 74,7 | 78,2 | 70,2 | 75,5 |
| minimo | 60,8 | 50,0 | 60,8 | 56,8 |

Peggiorano di poco `push_pull_imbalance`, `quad_ham_imbalance` e `axial_back_to_back`, e il minimo: sono quasi tutti piani da 45 minuti a 2 giorni, dove le serie per un muscolo che non ne aveva nessuna (i polpacci) vengono da una tirata. Il resto dei muscoli sotto la fascia è tempo che manca: due sedute a settimana, tre fino a 60 minuti e tutte le sedute da 45.

## Stato (KB 0.66.0)

Il giudice della 0.66.0 sui piani della 0.65.0 e della 0.66.0: piani / difetti. I larghi sono 2531 (terne più 1500 di fuzz, seme 5). Dopo, gli errori sono a zero.

| Criterio | Matrice, prima | Matrice, dopo | Larghi, prima | Larghi, dopo |
| --- | --- | --- | --- | --- |
| `duration_mismatch` | 6811 / 16077 | 0 / 0 | 2274 / 5613 | 0 / 0 |
| `rationale_conflict` | 0 / 0 | 0 / 0 | 270 / 335 | 0 / 0 |
| `volume_below_band` | 3011 / 15157 | 3047 / 16237 | 988 / 4648 | 1013 / 4995 |
| `muscle_neglected` | 1406 / 2480 | 1550 / 2792 | 463 / 775 | 498 / 880 |
| `volume_over_cap` | 0 / 0 | 0 / 0 | 45 / 46 | 36 / 37 |
| `muscle_absent` | 542 / 542 | 534 / 534 | 164 / 172 | 161 / 168 |
| `priority_inversion` | … / 7 | 12 / 12 | … / 10 | 8 / 10 |
| `push_pull_imbalance` | 194 / 194 | 290 / 290 | 28 / 28 | 26 / 26 |
| `quad_ham_imbalance` | 114 / 114 | 129 / 129 | 11 / 11 | 13 / 13 |
| `pattern_missing` | 0 / 0 | 0 / 0 | 22 / 22 | 22 / 22 |
| `frequency_below_2` | 275 / 373 | 315 / 415 | 82 / 117 | 101 / 139 |
| `strength_heavy_share` | 227 / 227 | 194 / 194 | 163 / 163 | 147 / 147 |
| `axial_session` | 123 / 123 | 114 / 114 | 33 / 33 | 31 / 31 |
| `axial_back_to_back` | 81 / 81 | 75 / 75 | 5 / 5 | 5 / 5 |
| `pattern_overload` | 213 / 233 | 130 / 130 | 140 / 172 | 107 / 118 |
| `superset_far` | 731 / 787 | 764 / 859 | 332 / 350 | 365 / 395 |
| `superset_shared_muscle` | 0 / 0 | 0 / 0 | 0 / 0 | 1 / 1 |
| `near_duplicate_in_session` | 704 / 748 | 0 / 0 | 231 / 268 | 2 / 2 |
| `superset_uneven` | 353 / 361 | 256 / 267 | 179 / 202 | 151 / 162 |
| `session_underused` | 461 / 984 | 406 / 833 | 191 / 451 | 179 / 411 |
| `too_many_exercises` | 0 / 0 | 0 / 0 | 9 / 10 | 8 / 9 |
| `too_few_exercises` | 76 / 76 | 160 / 163 | 32 / 33 | 63 / 65 |
| `duplicate_in_week` | 216 / 216 | 207 / 207 | 286 / 331 | 278 / 321 |
| `beginner_uncommon` | 0 / 0 | 0 / 0 | 34 / 34 | 34 / 34 |
| `no_alternatives` | 0 / 0 | 0 / 0 | 5 / 5 | 5 / 5 |
| `alternative_off_target` | 0 / 0 | 0 / 0 | 1 / 1 | 1 / 1 |

| Voto | Matrice, prima | Matrice, dopo | Larghi, prima | Larghi, dopo |
| --- | --- | --- | --- | --- |
| media | 53,7 | 94,5 | 52,9 | 94,3 |
| quinto percentile | 49,0 | 74,7 | 49,0 | 77,3 |
| minimo | 49,0 | 60,8 | 49,0 | 60,8 |

La media «prima» è bassa perché un errore ferma il voto a 49 e la durata della 0.65.0 contava un lato solo per gli esercizi a un braccio o a una gamba. Con il giudice di allora la media era 94,9: il confronto giusto sul volume tiene conto che quei piani, con i tempi veri, uscivano di qualche minuto dalla durata.

### Cosa resta e perché

- **Muscoli sotto la fascia**: quasi tutti con 2 giorni (a ogni durata) e con 3 giorni da 45 e 60 minuti. È un limite di tempo (`C-TIME-VOLUME`, `C-TWO-DAYS-VOLUME`). Nella 0.66.0 solo circa 90 dei 16237 casi hanno una seduta con almeno 5 minuti liberi, quasi tutti a 6 giorni: il resto è tempo già usato. Le serie contate prima nello stesso tempo erano in parte un effetto della stima ottimista.
- **Muscoli senza serie** (`muscle_absent`): solo i polpacci nei full body da 45 minuti, a 2 e 3 giorni.
- **Quota di serie pesanti** (`strength_heavy_share`): il resto dei casi sta tra il 60 e il 66% contro due terzi, dove l'ultimo superset o un esercizio che non regge poche ripetizioni non lasciano altro da togliere.
- **Sedute con tempo che avanza** (`session_underused`): quasi tutte con la forza a 75 e 90 minuti, che non si riempiono con isolamenti in più. Nella parte bassa crescono anche i secondari (`P-STRENGTH-TIME`); una seduta di forza più corta del tempo scelto resta accettabile.
- **Doppioni nella settimana**: chi comincia ripete l'esercizio comune invece di ricevere una variante rara; il resto sono limiti del catalogo con i soli manubri.
- **Zona lombare due giorni di fila** (`axial_back_to_back`): casi sparsi a 4, 5 e 6 giorni, con pesi liberi in due sedute vicine.
- **Superset lontani**: quasi tutti nelle sedute da 45 minuti con panca e trazione al cavo: senza il superset uno dei due uscirebbe.
- **Sedute di forza da 45 minuti con 2 o 3 esercizi** (`too_few_exercises`): squat e stacco con i loro recuperi riempiono il tempo; il terzo esercizio era a una gamba e non ci stava davvero.
