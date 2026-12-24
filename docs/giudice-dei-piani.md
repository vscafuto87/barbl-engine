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
| `session_underused` | tempo | `P-TIME-EXTEND` | meno di tre quarti del tempo scelto, con un muscolo sotto il minimo o con l'obiettivo forza |
| `too_many_exercises` | tempo | `P-SESSION-MAX-EXERCISES` | più di 10 esercizi non facoltativi (9 per chi comincia) |
| `too_few_exercises` | tempo | `P-TIME-TRIM` | meno di 4 esercizi non facoltativi |
| `duplicate_in_week` | varietà | `P-WEEK-VARIATION` | lo stesso esercizio in due sedute della settimana (fuori dagli slot di forza) con un equivalente libero |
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

## Stato (KB 0.64.0)

Lo stesso giudice sul motore 0.63.0 e sul motore 0.64.0: piani / difetti. I larghi sono 2531 (terne più 1500 di fuzz, seme 5).

| Criterio | Matrice, prima | Matrice, dopo | Larghi, prima | Larghi, dopo |
| --- | --- | --- | --- | --- |
| `reps_unsuitable` | 0 / 0 | 0 / 0 | 29 / 44 | 0 / 0 |
| `beginner_too_technical` | 0 / 0 | 0 / 0 | 47 / 75 | 0 / 0 |
| `volume_below_band` | 3745 / 16302 | 2928 / 14370 | 1347 / 5312 | 965 / 4413 |
| `muscle_neglected` | 2221 / 4211 | 1756 / 2683 | 727 / 1313 | 560 / 830 |
| `volume_over_cap` | 122 / 208 | 39 / 39 | 144 / 190 | 67 / 67 |
| `session_volume_over` | 0 / 0 | 0 / 0 | 13 / 13 | 2 / 2 |
| `priority_inversion` | 145 / 152 | 12 / 12 | 21 / 31 | 4 / 7 |
| `push_pull_imbalance` | 945 / 945 | 160 / 160 | 91 / 91 | 23 / 23 |
| `quad_ham_imbalance` | 271 / 271 | 114 / 114 | 28 / 28 | 11 / 11 |
| `pattern_missing` | 0 / 0 | 0 / 0 | 163 / 163 | 25 / 25 |
| `frequency_below_2` | 457 / 603 | 223 / 291 | 141 / 179 | 75 / 101 |
| `strength_heavy_share` | 250 / 250 | 280 / 280 | 154 / 154 | 168 / 168 |
| `axial_session` | 451 / 451 | 117 / 117 | 106 / 108 | 30 / 30 |
| `axial_back_to_back` | 1030 / 1030 | 58 / 58 | 121 / 121 | 8 / 8 |
| `isolation_before_compound` | 0 / 0 | 0 / 0 | 74 / 76 | 0 / 0 |
| `same_muscle_adjacent` | 707 / 825 | 16 / 16 | 381 / 444 | 1 / 1 |
| `pattern_overload` | 430 / 430 | 210 / 210 | 278 / 360 | 186 / 228 |
| `superset_far` | 726 / 782 | 723 / 779 | 257 / 270 | 316 / 330 |
| `superset_grip` | 679 / 855 | 0 / 0 | 221 / 253 | 0 / 0 |
| `superset_shared_muscle` | 108 / 108 | 0 / 0 | 46 / 46 | 0 / 0 |
| `superset_uneven` | 695 / 695 | 444 / 453 | 191 / 191 | 149 / 154 |
| `session_underused` | 675 / 1569 | 428 / 871 | 322 / 892 | 160 / 369 |
| `too_many_exercises` | 1260 / 1997 | 0 / 0 | 274 / 423 | 17 / 23 |
| `too_few_exercises` | 368 / 450 | 86 / 86 | 112 / 135 | 35 / 36 |
| `duplicate_in_week` | 212 / 214 | 179 / 179 | 378 / 457 | 358 / 440 |
| `no_alternatives` | 2712 / 4443 | 54 / 54 | 1119 / 2652 | 18 / 18 |
| `alternative_off_target` | 3266 / 4746 | 941 / 941 | 1125 / 1647 | 291 / 332 |

| Voto | Matrice, prima | Matrice, dopo | Larghi, prima | Larghi, dopo |
| --- | --- | --- | --- | --- |
| media | 90,7 | 95,0 | 89,1 | 94,7 |
| quinto percentile | 70,1 | 78,8 | 62,8 | 79,2 |
| minimo | 47,7 | 60,8 | 48,0 | 60,8 |

### Cosa resta e perché

- **Muscoli sotto la fascia**: quasi tutti con 2 giorni (a ogni durata) e con 3 giorni da 45 e 60 minuti. È un limite di tempo (`C-TIME-VOLUME`, `C-TWO-DAYS-VOLUME`): da 4 giorni e 60 minuti in su non succede quasi più. I peggiori sono i piani da 2 giorni e 45 minuti (60,8).
- **Quota di serie pesanti** (`strength_heavy_share`): 30 piani in più di prima, con una quota tra il 52 e il 66% contro due terzi (la più bassa a 6 giorni da 45 minuti). I rematori in più e gli isolamenti che riempiono sedute prima quasi vuote abbassano la quota di pochi punti.
- **Superset lontani**: quasi tutti nelle sedute da 45 minuti con panca e trazione al cavo: senza il superset uno dei due uscirebbe.
- **Doppioni**: limiti del catalogo con i soli manubri, le zone protette o molti esclusi.
