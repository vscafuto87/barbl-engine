# Giudice dei piani

Il giudice legge ogni piano generato come lo leggerebbe un coach e segnala i difetti, ognuno legato a un principio della KB. Serve a trovare i problemi sistematici del motore e della KB su tutta la matrice, non a correggere un piano alla volta: un difetto che compare in centinaia di piani dice dove cambiare un template o un passo del motore.

## Dove sta

- `engine/test/judge/plan_judge.dart`: i criteri e `judgePlan(plan, kb, profilo)`, che restituisce i difetti (`Finding`: criterio, principio, dettaglio).
- `engine/test/judge/judge_matrix.dart`: la matrice (4680 piani: 2, 3, 4 e 5 giorni, e 6 per chi si allena da più di 2 anni; 45, 60, 75 e 90 minuti; massa, forza, entrambi; palestra completa, casa, soli manubri; tre livelli; senza seme e con i semi 1-9 di «Rigenera piano») e `summarize`.
- `engine/test/judge/plan_judge_test.dart`: regressione. Fallisce se un criterio ha più piani o più difetti di `engine/test/judge/baseline.json`.
- `engine/tool/plan_judge.dart`: riepilogo da riga di comando.

Il giudice sta sotto `test/` e `tool/`: non è codice del motore e non cambia nessun piano. Le sue soglie (frequenza 1,5 serie per contare una seduta, 3 serie per una seduta pesante delle gambe, 11 serie per muscolo e seduta senza parametro nella KB) sono di valutazione, non di prescrizione.

## Criteri

| Criterio | Principio | Cosa controlla |
| --- | --- | --- |
| `volume_below_band` | `P-VOL-MIN-10` | con massa ed entrambi, un muscolo della fascia (anche a zero serie) sotto il minimo nella settimana 1 |
| `volume_over_cap` | `P-VOL-BAND-CAP` | un muscolo oltre il tetto della fascia |
| `session_volume_over` | `P-VOL-SESSION-CAP` | più di circa 11 serie frazionarie per muscolo nella stessa seduta (Remmert 2025, preprint; provvisorio) |
| `frequency_below_2` | `P-FREQ-MIN-2` | un muscolo allenato in una sola seduta della settimana |
| `pattern_missing` | `P-PATTERNS` | un pattern fondamentale assente quando l'attrezzatura lo permette |
| `isolation_before_compound` | `P-EXERCISE-ORDER` | un isolamento prima di un multiarticolare nella seduta |
| `lower_back_to_back` | `P-RECOVERY-48H` | sedute pesanti per le gambe in giorni consecutivi |
| `duplicate_in_week` | `P-WEEK-VARIATION` | lo stesso esercizio in due sedute quando un equivalente libero (stesso pattern e muscolo, ammesso dalla palestra) c'è |

## Comandi

```
cd engine
dart run tool/plan_judge.dart                       # riepilogo e i 15 gruppi più frequenti per criterio
dart run tool/plan_judge.dart --criterion pattern_missing
dart run tool/plan_judge.dart --update-baseline     # dopo una correzione, nella stessa PR
```

## Stato (KB 0.56.0)

| Criterio | Piani | Difetti |
| --- | --- | --- |
| volume_below_band | 1546 | 4994 |
| frequency_below_2 | 94 | 98 |
| duplicate_in_week | 186 | 206 |
| session_volume_over, pattern_missing, volume_over_cap, isolation_before_compound, lower_back_to_back | 0 | 0 |

Dalla KB 0.56.0 il tetto di chi ha meno di sei mesi è 12 (16 per gli intermedi, 20 per gli avanzati): `volume_over_cap` lo controlla con il tetto del livello. Con la KB 0.55.0 erano: sotto la fascia 1586 piani e 5050 difetti, doppioni 198 e 218. Con la KB 0.53.0 erano: sotto la fascia 1814 piani e 5702 difetti, sedute oltre 11 serie per muscolo 180 e 186, frequenza sotto 2: 70, pattern mancanti 62, doppioni 192 e 212.

Quello che resta e perché: i muscoli sotto la fascia sono quasi tutti nelle sedute da 45 e 60 minuti e nei principianti, dove nemmeno i superset di riempimento (`P-SUPERSET-FILL`) trovano tempo (`C-TIME-VOLUME`); i polpacci restano il primo deficit (`C-CALVES-BAND`). La frequenza sotto 2 è nel full body a 3 giorni da 45 minuti: per tenere ogni pattern nella settimana (lo stacco), glutei o femorali restano in una sola seduta. I doppioni rimasti sono limiti del catalogo con i soli manubri o a casa (l'alternativa libera è una riserva, come il frog pump).
