# Giudice dei piani

Il giudice legge ogni piano generato come lo leggerebbe un coach e segnala i difetti, quasi tutti legati a un principio della KB. Serve a trovare i problemi sistematici del motore e della KB, non a correggere un piano alla volta: un difetto che compare in centinaia di piani dice dove cambiare un template o un passo del motore. Il giudice guarda il piano da fermo: come il piano evolve nelle settimane, con serie riuscite e mancate, è compito del simulatore di stagione dell'app.

## Dove sta

Tutto in `engine/test/judge/`, tranne lo strumento. Non è codice del motore e non cambia nessun piano. Le sue soglie sono di valutazione, non di prescrizione.

- `plan_judge.dart`: i criteri e `judgePlan`, che restituisce i difetti (`Finding`: criterio, dettaglio, costo).
- `plan_details.dart`: i controlli riga per riga (ripetizioni, serie, tecniche, riscaldamento, carichi, calendario, motivazioni).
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
| `priority_inversion` | volume | `P-TIME-TRIM` | un muscolo grande è sotto il minimo di almeno 2 serie mentre il piano dà lavoro diretto a trapezi, avambracci o adduttori, o più di 2 serie sopra il minimo a braccia o polpacci |
| `push_pull_imbalance` | equilibrio | `P-PATTERNS` | serie di spinta e di tirata della settimana oltre 1,6 a 1, con il muscolo dalla parte debole che ha anche meno volume |
| `quad_ham_imbalance` | equilibrio | `P-PATTERNS` | femorali a meno di metà dei quadricipiti, o il contrario |
| `pattern_missing` | equilibrio | `P-PATTERNS` | la settimana non ha spinta e tirata orizzontali e verticali, uno squat o affondo e uno stacco |
| `frequency_below_2` | equilibrio | `P-FREQ-MIN-2` | un grande gruppo muscolare allenato in meno di due sedute |
| `strength_frequency` | equilibrio | `P-FREQ-STR` | con la forza e il bilanciere, spinta e squat pesanti in meno di due sedute o nessuno stacco pesante |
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
| `secondary_first` | struttura | `P-SCHEDULE-A-FIRST` | la settimana comincia dalla seduta B di una coppia A e B |
| `session_underused` | tempo | `P-TIME-EXTEND` | meno di tre quarti del tempo scelto, con un muscolo sotto il minimo o con l'obiettivo forza |
| `too_many_exercises` | tempo | `P-SESSION-MAX-EXERCISES` | più di 10 esercizi non facoltativi (9 per chi comincia) |
| `too_few_exercises` | tempo | `P-TIME-TRIM` | meno di 4 esercizi non facoltativi |
| `duplicate_in_week` | varietà | `P-WEEK-VARIATION` | lo stesso esercizio in due sedute della settimana (fuori dagli slot di forza) con un equivalente libero |
| `beginner_uncommon` | varietà | `P-BEGINNER-FAMILIAR` | variante poco comune per chi comincia quando la palestra offre quella comune |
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

## Stato (KB 0.65.0)

Il giudice con i cinque criteri nuovi, sul motore 0.64.0 e sul motore 0.65.0: piani / difetti. I larghi sono 2531 (terne più 1500 di fuzz, seme 5). Gli errori sono a zero, anche su 7031 profili larghi con un altro seme.

| Criterio | Matrice, prima | Matrice, dopo | Larghi, prima | Larghi, dopo |
| --- | --- | --- | --- | --- |
| `volume_below_band` | 2928 / 14370 | 3011 / 15157 | 965 / 4413 | 988 / 4648 |
| `muscle_neglected` | 1756 / 2683 | 1406 / 2480 | 560 / 830 | 463 / 775 |
| `volume_over_cap` | 39 / 39 | 0 / 0 | 67 / 67 | 45 / 46 |
| `session_volume_over` | 0 / 0 | 0 / 0 | 2 / 2 | 0 / 0 |
| `muscle_absent` | 1049 / 1049 | 542 / 542 | 328 / 336 | 164 / 172 |
| `priority_inversion` | 12 / 12 | 7 / 7 | 4 / 7 | 8 / 10 |
| `push_pull_imbalance` | 160 / 160 | 194 / 194 | 23 / 23 | 28 / 28 |
| `quad_ham_imbalance` | 114 / 114 | 114 / 114 | 11 / 11 | 11 / 11 |
| `pattern_missing` | 0 / 0 | 0 / 0 | 25 / 25 | 22 / 22 |
| `frequency_below_2` | 223 / 291 | 275 / 373 | 75 / 101 | 82 / 117 |
| `strength_heavy_share` | 280 / 280 | 227 / 227 | 168 / 168 | 163 / 163 |
| `axial_session` | 117 / 117 | 123 / 123 | 30 / 30 | 33 / 33 |
| `axial_back_to_back` | 58 / 58 | 81 / 81 | 8 / 8 | 5 / 5 |
| `same_muscle_adjacent` | 16 / 16 | 0 / 0 | 1 / 1 | 0 / 0 |
| `pattern_overload` | 210 / 210 | 213 / 233 | 186 / 228 | 140 / 172 |
| `superset_far` | 723 / 779 | 731 / 787 | 316 / 330 | 332 / 350 |
| `superset_awkward` | 1103 / 1186 | 0 / 0 | 412 / 459 | 0 / 0 |
| `near_duplicate_in_session` | 1246 / 2141 | 0 / 0 | 641 / 1241 | 0 / 0 |
| `secondary_first` | 1800 / 3600 | 0 / 0 | 532 / 1064 | 0 / 0 |
| `superset_uneven` | 444 / 453 | 353 / 361 | 149 / 154 | 179 / 202 |
| `session_underused` | 428 / 871 | 461 / 984 | 160 / 369 | 191 / 451 |
| `too_many_exercises` | 0 / 0 | 0 / 0 | 17 / 23 | 9 / 10 |
| `too_few_exercises` | 86 / 86 | 76 / 76 | 35 / 36 | 32 / 33 |
| `duplicate_in_week` | 143 / 143 | 216 / 216 | 340 / 414 | 286 / 331 |
| `beginner_uncommon` | 2292 / 10579 | 0 / 0 | 740 / 3153 | 34 / 34 |
| `no_alternatives` | 54 / 54 | 0 / 0 | 18 / 18 | 5 / 5 |
| `alternative_off_target` | 941 / 941 | 0 / 0 | 291 / 332 | 1 / 1 |

| Voto | Matrice, prima | Matrice, dopo | Larghi, prima | Larghi, dopo |
| --- | --- | --- | --- | --- |
| media | 91,5 | 94,9 | 91,0 | 94,6 |
| quinto percentile | 70,8 | 77,7 | 73,2 | 78,1 |
| minimo | 60,8 | 60,8 | 60,2 | 60,8 |

Con i criteri della 0.64.0 la media «prima» era 95,0: i cinque criteri nuovi l'hanno abbassata a 91,5.

### Cosa resta e perché

- **Muscoli sotto la fascia**: quasi tutti con 2 giorni (a ogni durata) e con 3 giorni da 45 e 60 minuti. È un limite di tempo (`C-TIME-VOLUME`, `C-TWO-DAYS-VOLUME`). Rispetto alla 0.64.0 qualche muscolo in più resta poco sotto il minimo (15157 contro 14370), perché i polpacci entrano nei full body e un secondo isolamento quasi uguale non riempie più la seduta; quelli a meno di metà del minimo sono di meno.
- **Muscoli senza serie** (`muscle_absent`): solo i polpacci nei full body da 45 minuti, a 2 e 3 giorni.
- **Quota di serie pesanti** (`strength_heavy_share`): il resto dei casi sta tra il 60 e il 66% contro due terzi, dove l'ultimo superset o un esercizio che non regge poche ripetizioni non lasciano altro da togliere.
- **Sedute con tempo che avanza** (`session_underused`): quasi tutte con la forza a 75 e 90 minuti, che non si riempiono con isolamenti in più.
- **Doppioni nella settimana**: chi comincia ripete l'esercizio comune invece di ricevere una variante rara; il resto sono limiti del catalogo con i soli manubri.
- **Zona lombare due giorni di fila** (`axial_back_to_back`): casi sparsi a 4, 5 e 6 giorni, con pesi liberi in due sedute vicine.
- **Superset lontani**: quasi tutti nelle sedute da 45 minuti con panca e trazione al cavo: senza il superset uno dei due uscirebbe.
