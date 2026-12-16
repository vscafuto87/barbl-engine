# Giudice dei piani

Il giudice legge ogni piano generato come lo leggerebbe un coach e segnala i difetti, ognuno legato a un principio della KB. Serve a trovare i problemi sistematici del motore e della KB su tutta la matrice, non a correggere un piano alla volta: un difetto che compare in centinaia di piani dice dove cambiare un template o un passo del motore.

## Dove sta

- `engine/test/judge/plan_judge.dart`: i criteri e `judgePlan(plan, kb, profilo)`, che restituisce i difetti (`Finding`: criterio, principio, dettaglio).
- `engine/test/judge/judge_matrix.dart`: la matrice (3600 piani: 3, 4 e 5 giorni, e 6 per chi si allena da più di 2 anni; 45, 60, 75 e 90 minuti; massa, forza, entrambi; palestra completa, casa, soli manubri; tre livelli; senza seme e con i semi 1-9 di «Rigenera piano») e `summarize`.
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

## Stato (KB 0.53.0)

| Criterio | Piani | Difetti |
| --- | --- | --- |
| volume_below_band | 1814 | 5702 |
| session_volume_over | 180 | 186 |
| frequency_below_2 | 70 | 70 |
| pattern_missing | 62 | 62 |
| duplicate_in_week | 192 | 212 |
| volume_over_cap, isolation_before_compound, lower_back_to_back | 0 | 0 |

Quello che resta e perché: i polpacci sotto la fascia sono il deficit noto `C-CALVES-BAND`; gli altri muscoli sotto la fascia sono quasi tutti nelle sedute corte (`C-TIME-VOLUME`); le serie per seduta oltre 11 sono 11,5-12, dentro l'incertezza della stima; i pattern mancanti sono la trazione verticale tolta per il tempo nella forza a 3 giorni da 60 minuti e a 4 giorni da 45 per gli avanzati, e lo stacco in alcuni semi a 3 giorni da 45; i doppioni rimasti sono limiti del catalogo con i soli manubri o a casa.
