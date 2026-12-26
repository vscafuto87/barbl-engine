# Ripresa del lavoro: motore, KB 0.73.0 (in corso)

Stato al 26 dicembre 2026. Il quadro generale (richiesta di Vincenzo, regole, ordine dei passi) è in `barbl`, stesso ramo, `docs/superpowers/ripresa/LEGGIMI.md`: si legge prima quello.

**Chi dà il voto cieco non deve leggere questa cartella.** A 0.73.0 unita si cancella.

## Dove siamo

- Su `main` c'è la KB 0.72.0 (`18ba2c8677112e56be4dd772a3c2ef8e73477f37`).
- Il ramo `claude/serie-corrente-ui-minimal-0cl7xm` ha la 0.73.0 e la PR #85 è aperta ma **ferma**: Vincenzo ha notato che rispetto alla 0.72.0 erano peggiorate cose importanti. Non si unisce finché non rientrano, o finché Vincenzo non accetta il compromesso visto su piani concreti.
- I commit `0d8205f` ed `e3f9078` sono la correzione dei peggioramenti, **non finita**: `validate.py` è valido, `dart test` non è mai girato su di loro (aspettarsi rossi: baseline del giudice, conteggi, test di flusso).

## Conteggi (piani con il difetto su 7680, stesso giudice)

| Criterio | 0.72.0 | 0.73.0 prima | Ora | |
| --- | --- | --- | --- | --- |
| Muscoli sotto la fascia | 2844 | 3039 | 2845 | manca 1 |
| Stesso multiarticolare due volte | 269 | 327 | 61 | a posto |
| Muscoli allenati una volta sola | 120 | 156 | 112 | a posto |
| Deltoide posteriore scarso | 8 | 41 | 7 | a posto |
| Femorali contro quadricipiti | 90 | 109 | 100 | **da correggere** |
| Muscoli grandi con poche serie, forza | 130 | 150 | 100 | a posto |
| Alzata principale con poche serie | 79 | 86 | 103 | **da correggere** |
| Polpacci in una sola seduta | 846 | 913 | 702 | a posto |
| Muscolo piccolo davanti a uno grande | 0 | 9 | 0 | a posto |
| Pochi esercizi | 140 | 150 | 150 | **da correggere** |
| Tempo libero | 265 | 285 | 215 | a posto |

Tutti gli altri in `conteggi.txt`. Peggiori della 0.72.0 di poco anche `hip_thrust_filler` 112 → 117, `muscle_absent` 56 → 60, `strength_press_light` 123 → 128, `strength_time_unused` 0 → 20, `superset_awkward` 0 → 1. Peggiorati rispetto alla prima 0.73.0: `novice_volume` 0 → 336 (il tetto di chi comincia ora cede ai muscoli sotto il minimo) e `no_direct_arms` 404 → 510. Voto medio 94,1 (0.72.0), 95,7 (prima), 95,84 (ora).

Da dove vengono quelli rimasti (0.72.0 → ora):

- **Femorali**: forza a 3 giorni da 45 minuti per chi comincia (palestra completa, casa) e per chi ha 6 mesi–2 anni (palestra completa), e 5 giorni da 45 minuti in casa.
- **Alzata principale**: chi comincia, forza: stacco 3 serie e stacco rumeno 2 a 4 giorni da 45 minuti in casa e a 2 giorni da 75–90 minuti.
- **Pochi esercizi**: forza da 45 minuti oltre i 2 anni: 3 giorni (Full C, 3 esercizi) e 6 giorni (Gambe B).
- **Voto medio sceso di più**: 2 giorni da 60 minuti con soli manubri oltre i 2 anni, 88,2 → 78,9 (niente braccia dirette).

## Che cosa resta da fare

1. Riportare i tre criteri in grassetto, i muscoli sotto la fascia e, se si può, i peggioramenti piccoli al più al valore della 0.72.0, **senza allentare giudice o test**. Controllare che `no_direct_arms` e `novice_volume` non perdano il guadagno più del necessario.
2. Una **prova di regressione** che confronti questi conteggi con i valori fissi della 0.72.0.
3. Profili larghi: `dart run tool/plan_judge.dart --wide --fuzz 6000 --seed 73125` (e 73126), nessun errore e `volume_over_cap` al più 70 (0.72.0).
4. Tetto di serie per muscolo nella seduta anche nella forza (Pull a 5 giorni da 75 minuti, avanzato: 15 serie dirette di dorso; via il terzo rematore, lat machine 4 serie), con principio, criterio e mutazione. Aiuta `vertical_pull_once` (320).
5. Floor press solo dove non c'è una panca, con principio, criterio e mutazione.
6. Poi, solo se non riaprono nulla, i difetti del secondo voto cieco (`voto-0.73.0-seme-73977.md`): reverse hyper dopo l'iperestensione a 45°, tirate ammassate nella forza a 5–6 giorni, squat a 6 giorni in casa, gambe nella forza con manubri, superset su due stazioni ai cavi, recuperi di chi comincia a 45 minuti, distensione verticale contro alzate laterali.
7. Riportare strette, se possibile, quattro attese allentate nella prima 0.73.0: `push_pull_test` (scarto di 1 serie), `photo_emphasis_test` (−5 invece di −3), golden-17 `rampSetsAtLeast` (13 → 12), eval dei superset (`extra`).
8. Chiusura: principi (`P-NOVICE-SESSION` deve dire che il tetto cede ai muscoli sotto il minimo), conflitti, CHANGELOG, `docs/giudice-dei-piani.md` con la tabella a tre colonne, baseline (`dart run tool/plan_judge.dart --update-baseline`) con la ragione scritta, `python3 kb/tools/validate.py`, `dart analyze`, `dart test` intero **dopo l'ultimo commit**.
9. Nuovo voto cieco con un seme mai usato (usati: 72401, 73501, 73977), riga nel registro, corpo della PR #85, CI tutta verde, merge.

Se un criterio non può rientrare: portare a Vincenzo i piani concreti e il compromesso, non cambiare il metro.

## Strumenti (`strumenti/`)

`go.sh prima dopo [n]` scarica i 7680 piani giudicati (circa 80 s) e li confronta; `tab.py a b …` fa la tabella dei conteggi (`-a` in fondo: tutti i criteri); `why.py a b criterio` dice quali profili sono peggiorati; `an.py show FILE.jsonl CHIAVE` mostra un piano; `jf.py t.json 300` elenca i test falliti di `dart test --reporter json`. Tutti leggono `BARBL_DUMP`, la cartella dei `.jsonl`.

Per rifare il termine di confronto della 0.72.0 con il giudice di oggi: copiare in una cartella a parte `engine/` e `kb/` del commit `18ba2c8…`, metterci sopra `engine/test/judge/` di questo ramo e `strumenti/dump.dart.txt` come `engine/tool/_dump.dart`, poi `dart run tool/_dump.dart $BARBL_DUMP/o72.jsonl`. I conteggi devono tornare quelli della colonna 0.72.0.

## File toccati dalla correzione in corso

`week_guard.dart` (rifiuta gli scambi che peggiorano la settimana), `vary_compounds.dart` (multiarticolari diversi), `even_supersets.dart` (serie alla pari nei superset), `cover_floor.dart`, `balance_pulls.dart`, `trim_session.dart`, `superset_fill.dart`, `extend_to_duration.dart`, `generate_plan.dart` (l'ordine dei passi sta in `complete()`), `knowledge_base.dart`, `models.dart`, `sessionFill.yaml` e le tre prescrizioni della forza (`minShareWithoutBarbell`: controllare che il principio citato la dichiari).
