# Qualità dei piani (KB 0.39.0)

Data: 28 novembre 2026. Miglioramenti approvati da Vincenzo dopo la valutazione scientifica dei piani generati. Solo KB e motore: il contratto dell'app (`kb/contract/`) non cambia, nessun campo nuovo nel piano. Cambiano i valori: RIR delle settimane, `bandMax` del piano per chi si allena da più di due anni (20), `myoRestSeconds` (15), ripetizioni e muscoli dello stacco da terra e del sumo.

## Modifiche

| Punto | Cosa | Dove | Principi |
|---|---|---|---|
| P3 | RIR intermedi 3, 2, 2, 1 (principianti 3, 2, 2, 2 per il minimo 2); avanzati 2, 1, 1, 1: il RIR della settimana vale per tutte le serie, anche `noFailure`, e il cedimento resta sull'ultima serie con `lastSet` | `parameters/mesocycle.yaml` | `P-RIR-SEQUENCE` (Robinson 2024, Halperin 2022), `P-ADV-FAILURE-PERIODIZED`, motivazione `ADV-MESOCYCLE` |
| P11 | Pausa dei myo-reps 15 s (3-5 respiri); il blocco costa 2 minuti nella stima della durata | `parameters/intensityTechniques.yaml`, `prescriptions/advanced_*.yaml` | `P-MYO-REPS`, `P-TIME-TECHNIQUE` (design) |
| P9 | Campo esercizio `loadFallback`: piegamenti e piegamenti con deficit si scelgono solo se lo slot non offre un esercizio con carico esterno; restano tra le alternative | `exercises/horizontal_push/`, `choose_exercises.dart` | `P-PUSH-UP-LOW-LOAD` |
| P6 | Campo esercizio `repsCeiling` (5-8 per stacco e sumo, sostituisce l'intervallo del ruolo quando va oltre); glutei primari, femorali secondari; i due stacchi candidati in una sola seduta per template (controllo del validatore) | `exercises/hinge/`, `prescribe.dart`, quattro template | `P-HINGE-FLOOR` (nuovo, design) |
| P1 | `belowBand.engineConstraints.bandMaxByExperience` (`over_2_years`: 20): limita le estensioni e diventa `bandMax` del piano. Estensioni nuove nei tre template avanzati, alcune con `allowRepeatPattern` | `parameters/belowBand.yaml`, template avanzati, `extend_to_duration.dart`, `plan_parameters.dart` | `P-VOL-BAND-CAP` (Pelland 2026), `P-EXTEND-REPEAT-PATTERN` (nuovo, design, Maeo 2023), conflitto `C-VOL-CAP-ADVANCED` |
| P10 | Le estensioni con ruolo `secondary` entrano prima del primo blocco con isolamenti o accessori della seduta; gli isolamenti restano in coda | `extend_to_duration.dart`, `insertExtensions` | `P-EXERCISE-ORDER` (Nunes 2021), `P-TIME-EXTEND` |
| P8 | Tricipiti sopra la testa nelle sedute di spinta (Push A, Push, Upper B) e un'estensione per i tricipiti in Push B; un curl in più in Pull B e Pull | template avanzati | `P-EXTEND-REPEAT-PATTERN` |

## Scelte

- Il tetto per esperienza sta in `engineConstraints` (non in `values`), perché il contratto vieta campi in più in `parameters.belowBand`; il motore scrive il valore dell'esperienza in `bandMax`, così il Volume dell'app mostra la fascia 10-20 a chi è avanzato.
- Le serie aggiunte dall'enfasi non contano nel tetto delle estensioni: altrimenti chi chiede un distretto ne riceverebbe meno di chi non lo chiede (la matrice lo verifica).
- `allowRepeatPattern` è un campo dell'estensione: entra anche se la seduta ha il pattern, sempre con un esercizio diverso da quelli della seduta. Le estensioni multiarticolari nuove stanno dopo le prime estensioni esistenti, così a 60 minuti i piani restano quasi quelli di prima.
- Il criterio di P10 è il ruolo dello slot (`secondary`), non la meccanica dell'esercizio scelto: deterministico e deciso nella KB.
- Lo stesso stacco una volta a settimana si ottiene nei template (i due stacchi restano candidati in una sola seduta), non con una regola nuova nel motore.
- Nell'avanzato a 6 giorni il tetto lega prima del tempo: a 90 minuti le sedute vanno da 53 a 76 minuti, perché petto, dorso e glutei arrivano a 18-20 serie. Il template a 3 giorni avanzato non è cambiato (sedute già piene a 90 minuti).
- Il secondo leg curl in Gambe B del 6 giorni è stato tolto dopo la prova: con l'enfasi glutei e femorali prendeva il posto del goblet squat e i glutei scendevano sotto il piano senza enfasi.

## Prima e dopo

Serie frazionarie settimanali (primario 1, secondari 0,5) e durata stimata delle sedute. Palestra completa, massa, senza carichi noti (`c-*`, profili di prova) e caso d'oro `profile-5d-45min`.

| Profilo | | Durate (min) | Serie | Petto | Dorso | Spalle | Quadr. | Femor. | Glutei | Bicip. | Tricip. |
|---|---|---|---|---|---|---|---|---|---|---|---|
| c-adv-6d-90 | prima | 58, 49, 59, 44, 37, 58 | 103 | 13,0 | 15,0 | 15,5 | 16,0 | 12,0 | 15,0 | 13,5 | 11,5 |
|  | dopo | 76, 58, 75, 60, 53, 65 | 129 | 18,0 | 20,0 | 17,5 | 17,5 | 16,5 | 20,0 | 17,5 | 17,0 |
| c-adv-6d-75 | prima | 58, 49, 59, 44, 37, 52 | 101 | 13,0 | 15,0 | 14,0 | 15,5 | 12,0 | 15,0 | 15,0 | 11,5 |
|  | dopo | 70, 58, 75, 60, 53, 65 | 127 | 18,0 | 20,0 | 14,0 | 17,5 | 16,5 | 20,0 | 19,0 | 17,0 |
| c-adv-6d-60 | prima | 58, 49, 59, 44, 37, 58 | 103 | 13,0 | 15,0 | 14,0 | 16,0 | 12,0 | 15,0 | 15,0 | 11,5 |
|  | dopo | 58, 58, 60, 60, 53, 59 | 116 | 16,0 | 20,0 | 14,0 | 16,0 | 12,0 | 15,0 | 19,0 | 15,0 |
| c-adv-5d-90 | prima | 46, 49, 52, 67, 52 | 91 | 11,0 | 15,0 | 12,0 | 13,0 | 12,5 | 14,5 | 10,0 | 11,5 |
|  | dopo | 64, 64, 65, 77, 64 | 113 | 16,0 | 18,0 | 14,0 | 15,0 | 17,5 | 17,5 | 13,5 | 15,0 |
| c-adv-5d-75 | prima | 46, 49, 52, 67, 52 | 91 | 11,0 | 15,0 | 12,0 | 13,0 | 12,5 | 14,5 | 10,0 | 11,5 |
|  | dopo | 64, 64, 65, 71, 64 | 111 | 16,0 | 18,0 | 14,0 | 15,0 | 17,5 | 17,5 | 13,5 | 15,0 |
| c-adv-4d-90 | prima | 72, 70, 70, 61 | 94 | 10,0 | 13,0 | 13,0 | 13,0 | 12,0 | 13,5 | 12,0 | 10,5 |
|  | dopo | 81, 77, 88, 67 | 107 | 16,0 | 16,0 | 13,0 | 13,0 | 16,0 | 13,5 | 13,5 | 13,5 |
| c-adv-4d-75 | prima | 72, 70, 70, 61 | 94 | 10,0 | 13,0 | 14,5 | 13,0 | 12,0 | 13,5 | 10,5 | 10,5 |
|  | dopo | 75, 71, 73, 67 | 98 | 16,0 | 12,0 | 14,5 | 13,0 | 14,0 | 13,5 | 10,5 | 13,5 |
| c-int-4d-75-noemph | prima | 75, 66, 75, 75 | 101 | 14,0 | 12,0 | 15,0 | 13,0 | 13,0 | 16,0 | 12,0 | 13,0 |
|  | dopo | 75, 66, 75, 75 | 101 | 14,0 | 12,0 | 15,0 | 13,0 | 13,0 | 16,0 | 12,0 | 11,5 |
| c-int-5d-60-noemph | prima | 57, 57, 57, 54, 54 | 97 | 13,0 | 13,0 | 15,0 | 16,0 | 12,0 | 14,0 | 12,5 | 11,0 |
|  | dopo | 57, 57, 57, 54, 54 | 97 | 13,0 | 13,0 | 15,0 | 14,5 | 10,5 | 15,5 | 12,5 | 11,0 |
| profile-5d-45min | prima | 39, 39, 39, 45, 45 | 73 | 10,0 | 10,0 | 12,0 | 11,5 | 10,5 | 12,5 | 11,0 | 11,0 |
|  | dopo | 39, 39, 39, 45, 45 | 73 | 10,0 | 10,0 | 12,0 | 11,5 | 9,0 | 14,0 | 11,0 | 11,0 |

Note sulla tabella:

- Gli avanzati da 75 e 90 minuti usano più tempo (6 giorni: sedute da 37-59 a 53-76 minuti; 5 giorni da 46-67 a 64-77; 4 giorni da 61-72 a 67-88) e i muscoli grandi arrivano a 16-20 senza superare 20.
- Gli intermedi non cambiano negli esercizi salvo i piegamenti (P9); cambiano i conteggi di femorali e glutei per i nuovi muscoli dello stacco (P6). A 45 minuti i femorali di `profile-5d-45min` scendono a 9 (caso d'oro 04 aggiornato, compromesso `C-TIME-VOLUME`).
- Lo stacco e il sumo sono a 5-8 ripetizioni come complementari e mai due volte nella stessa settimana (la matrice dei profili lo verifica).

## Verifica

- `python3 kb/tools/validate.py`: KB valida.
- `cd engine && dart analyze`: nessun problema; `dart test`: tutti verdi, matrice compresa (con i controlli nuovi su `repsCeiling`, `loadFallback` e un solo stacco a settimana).
