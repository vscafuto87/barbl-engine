# Zone da proteggere ed esercizi esclusi

Data: 16 dicembre 2026. Seconda parte della scelta di Vincenzo «Giudice dei piani, poi limitazioni»
(thread «Rendere eccezionali i programmi»); opzione A «Zone da proteggere + esclusi», scelta il
16/12/2026.

## Intento

Oggi il piano non sa nulla di chi ha una spalla che dà fastidio o di chi non vuole proprio fare un
esercizio. Un buon coach ne tiene conto: sceglie, tra esercizi equivalenti, quelli che caricano meno la
zona delicata e non ripropone ciò che la persona ha scartato. Il risultato atteso: piani che una persona
reale accetta senza dover sostituire a mano gli stessi esercizi a ogni ciclo.

## Obiettivi

1. Il profilo può dire **zone da proteggere** (spalla, gomito, polso, schiena bassa, anca, ginocchio) ed
   **esercizi esclusi** (id della KB).
2. Il motore **non propone mai** un esercizio escluso: né negli slot, né in estensioni, riempimenti ed
   enfasi, né tra le alternative di Sostituisci.
3. Con una zona da proteggere il motore **preferisce** gli esercizi che la caricano meno, se ce ne sono
   con l'attrezzatura della persona; altrimenti resta la scelta di prima.
4. Il piano **dice** perché ha scelto così (motivazioni nel «Perché?» con fonti).
5. L'app lo chiede nell'onboarding (zone, facoltativo), lo mostra e lo cambia nel Profilo, e in
   Sostituisci offre «Non propormelo più».

## Non obiettivi

- Nessuna diagnosi, nessun consiglio medico, nessun programma di riabilitazione. I testi dicono che con
  dolore serve un professionista.
- Nessun dolore registrato in seduta (era l'opzione C, non scelta).
- Nessun cambio di carichi, RIR o volume per la zona protetta: cambia solo la scelta degli esercizi.

## Anti-obiettivi

- Un piano rifiutato o vuoto perché la persona ha escluso troppo.
- Un piano che sembra «medicalizzato» o che spaventa (parole come infortunio, lesione, terapia).
- Una zona protetta che toglie un intero pattern di movimento: si preferisce, non si vieta.

## Approcci considerati

- **A, scelto.** Esclusi = vincolo rigido; zone = preferenza morbida su tutto il pool dello slot (come
  `loadFallback`): gli esercizi che caricano la zona si tolgono finché resta un candidato. Semplice,
  prevedibile, non rifiuta mai un piano.
- B. Entrambi rigidi: con soli manubri e il ginocchio protetto spariscono tutti gli squat e gli affondi,
  il piano perde il pattern. Scartato (anti-obiettivo 3).
- C. Peso nella scelta (punteggio per zona): più fine ma difficile da spiegare nel «Perché?» e da
  verificare; nessuna fonte dà pesi numerici. Scartato.

## Profilo (contratto 1.8)

- `protectedAreas`: facoltativo, array di valori unici in `shoulder`, `elbow`, `wrist`, `lower_back`,
  `hip`, `knee` (al più 6).
- `excludedExercises`: facoltativo, array di id unici (stringhe, al più 60 come tetto di formato).
- Ammessi con ogni `schemaVersion`; l'app scrive `1.8` solo quando almeno uno dei due non è vuoto
  (come `previousCycle` con 1.7). Un id sconosciuto alla KB si ignora (un esercizio tolto dalla KB non
  rompe un profilo salvato).

## KB

- **Zone**: i valori di `protectedAreas` del profilo del contratto (nessun vocabolario a parte; lo schema dell'esercizio li ripete).
- **Esercizio**: campo facoltativo `jointStress`, elenco di zone che l'esercizio carica in modo
  importante (posizione o carico sulla zona sopra gli equivalenti dello stesso pattern). Assegnato a
  mano esercizio per esercizio, con regole guida:
  - spalla: spinte sopra la testa, dip, tirata al mento, distensioni con il bilanciere, croci e pullover
    in allungamento, lavori dietro la nuca (Kolber 2010; Escalante 2017);
  - gomito: estensioni dei tricipiti sdraiati e sopra la testa, panca presa stretta;
  - polso: front squat, piegamenti, curl con il bilanciere dritto, flessioni ed estensioni del polso;
  - schiena bassa: stacchi e good morning con il bilanciere, rematori in piedi senza appoggio, squat con
    il bilanciere sulla schiena (Johan Ramirez 2022, revisione narrativa sul carico lombare negli stacchi);
  - anca: stacco e stacco rumeno sumo, adduzioni, Copenhagen, affondo laterale;
  - ginocchio: affondi, bulgaro, sissy squat, leg extension, squat profondi in piedi (Escamilla 2001).
  Le macchine guidate, le versioni con appoggio e quelle con i manubri dello stesso pattern di solito non
  hanno la zona: sono le alternative.
- **Fonti** nuove: Kolber 2010 (JSCR 24(6)), Escamilla 2001 (MSSE 33(1)), Escalante 2017 (SCJ), la
  revisione narrativa 2022 sul carico lombare negli stacchi. Livello 4 (revisioni narrative), accesso
  `abstract_only`.
- **Principi**: `P-PROTECT-AREA` (tra esercizi equivalenti per lo stesso muscolo, a chi ha una zona
  delicata conviene quello che la carica meno; scelta di design fondata sulle revisioni citate,
  provvisorio) e `P-EXCLUDED-EXERCISE` (`design`: un esercizio che la persona non vuole fare non torna;
  l'aderenza conta più dell'esercizio ottimo, ACSM 2026 sulla variazione).
- **Motivazioni** (livello `session`, nel piano): `PROTECT-AREA` («Hai chiesto di proteggere una zona:
  qui il piano ha preferito un esercizio che la carica meno. Non è un consiglio medico: se senti dolore,
  parlane con un professionista.») ed `EXCLUDED-EXERCISE` («Hai chiesto di non proporti un esercizio:
  qui il piano ne ha scelto un altro per lo stesso movimento.»).
- **Parametri**: gruppo `limitations` (`target: engine`, fuori dal contratto del piano) con `protectRuleId` ed `excludedRuleId` (solo identificativi).

## Motore

- `availableCandidates` (un solo punto, che usano già slot, estensioni, riempimenti, enfasi):
  1. attrezzatura (come oggi);
  2. **senza gli esclusi** (rigido);
  3. `loadFallback` (come oggi);
  4. **senza gli esercizi con `jointStress` in una zona protetta, finché ne resta uno** (morbido);
  5. principianti e già scelti nella seduta (come oggi).
- **Slot senza candidati per gli esclusi** (c'era attrezzatura, ma la persona ha escluso tutto): lo slot
  si salta invece di rifiutare il piano; un blocco senza slot sparisce, un superset con un solo slot
  diventa singolo. Riempimenti ed estensioni recuperano il volume come già fanno.
- **Motivazioni**: un esercizio scelto in uno slot il cui pool, prima dei passi 2 e 4, conteneva un
  escluso cita `EXCLUDED-EXERCISE`; uno il cui pool conteneva un esercizio che carica una zona protetta
  (e l'esercizio scelto no) cita `PROTECT-AREA`.
- **Alternative di Sostituisci**: senza gli esclusi; senza quelli che caricano una zona protetta finché
  ne resta una.
- `previousCycle.avoid` resta com'è (è temporaneo e morbido); gli esclusi sono permanenti e rigidi.
- Nessun numero di dominio nel Dart: zone e regole dalla KB.

## Verifica

`engine/test/judge/limitations_test.dart` sui 360 profili dell'onboarding (senza semi): con un gruppo di
esercizi esclusi nessuno compare, né tra le alternative, e nessun piano è rifiutato; con ogni zona da sola
gli esercizi che la caricano non aumentano in nessun piano e diminuiscono in totale, le alternative non la
caricano salvo che non ci sia altro; senza limitazioni il piano è identico. Il giudice dei piani resta
quello della KB 0.53.0 (la sua matrice non ha limitazioni).

## Approcci considerati

- **A, scelto.** Esclusi = vincolo rigido; zone = preferenza morbida su tutto il pool dello slot (come
  `loadFallback`): gli esercizi che caricano la zona si tolgono finché resta un candidato. Semplice,
  prevedibile, non rifiuta mai un piano.
- B. Entrambi rigidi: con soli manubri e il ginocchio protetto spariscono tutti gli squat e gli affondi,
  il piano perde il pattern. Scartato (anti-obiettivo 3).
- C. Peso nella scelta (punteggio per zona): più fine ma difficile da spiegare nel «Perché?» e da
  verificare; nessuna fonte dà pesi numerici. Scartato.

## Profilo (contratto 1.8)

- `protectedAreas`: facoltativo, array di valori unici in `shoulder`, `elbow`, `wrist`, `lower_back`,
  `hip`, `knee` (al più 6).
- `excludedExercises`: facoltativo, array di id unici (stringhe, al più 60 come tetto di formato).
- Ammessi con ogni `schemaVersion`; l'app scrive `1.8` solo quando almeno uno dei due non è vuoto
  (come `previousCycle` con 1.7). Un id sconosciuto alla KB si ignora (un esercizio tolto dalla KB non
  rompe un profilo salvato).

## KB

- **Zone**: i valori di `protectedAreas` del profilo del contratto (nessun vocabolario a parte; lo schema dell'esercizio li ripete).
- **Esercizio**: campo facoltativo `jointStress`, elenco di zone che l'esercizio carica in modo
  importante (posizione o carico sulla zona sopra gli equivalenti dello stesso pattern). Assegnato a
  mano esercizio per esercizio, con regole guida:
  - spalla: spinte sopra la testa, dip, tirata al mento, distensioni con il bilanciere, croci e pullover
    in allungamento, lavori dietro la nuca (Kolber 2010; Escalante 2017);
  - gomito: estensioni dei tricipiti sdraiati e sopra la testa, panca presa stretta;
  - polso: front squat, piegamenti, curl con il bilanciere dritto, flessioni ed estensioni del polso;
  - schiena bassa: stacchi e good morning con il bilanciere, rematori in piedi senza appoggio, squat con
    il bilanciere sulla schiena (Johan Ramirez 2022, revisione narrativa sul carico lombare negli stacchi);
  - anca: stacco e stacco rumeno sumo, adduzioni, Copenhagen, affondo laterale;
  - ginocchio: affondi, bulgaro, sissy squat, leg extension, squat profondi in piedi (Escamilla 2001).
  Le macchine guidate, le versioni con appoggio e quelle con i manubri dello stesso pattern di solito non
  hanno la zona: sono le alternative.
- **Fonti** nuove: Kolber 2010 (JSCR 24(6)), Escamilla 2001 (MSSE 33(1)), Escalante 2017 (SCJ), la
  revisione narrativa 2022 sul carico lombare negli stacchi. Livello 4 (revisioni narrative), accesso
  `abstract_only`.
- **Principi**: `P-PROTECT-AREA` (tra esercizi equivalenti per lo stesso muscolo, a chi ha una zona
  delicata conviene quello che la carica meno; scelta di design fondata sulle revisioni citate,
  provvisorio) e `P-EXCLUDED-EXERCISE` (`design`: un esercizio che la persona non vuole fare non torna;
  l'aderenza conta più dell'esercizio ottimo, ACSM 2026 sulla variazione).
- **Motivazioni** (livello `session`, nel piano): `PROTECT-AREA` («Hai chiesto di proteggere una zona:
  qui il piano ha preferito un esercizio che la carica meno. Non è un consiglio medico: se senti dolore,
  parlane con un professionista.») ed `EXCLUDED-EXERCISE` («Hai chiesto di non proporti un esercizio:
  qui il piano ne ha scelto un altro per lo stesso movimento.»).
- **Parametri**: gruppo `limitations` (`target: engine`, fuori dal contratto del piano) con `protectRuleId` ed `excludedRuleId` (solo identificativi).

## Motore

- `availableCandidates` (un solo punto, che usano già slot, estensioni, riempimenti, enfasi):
  1. attrezzatura (come oggi);
  2. **senza gli esclusi** (rigido);
  3. `loadFallback` (come oggi);
  4. **senza gli esercizi con `jointStress` in una zona protetta, finché ne resta uno** (morbido);
  5. principianti e già scelti nella seduta (come oggi).
- **Slot senza candidati per gli esclusi** (c'era attrezzatura, ma la persona ha escluso tutto): lo slot
  si salta invece di rifiutare il piano; un blocco senza slot sparisce, un superset con un solo slot
  diventa singolo. Riempimenti ed estensioni recuperano il volume come già fanno.
- **Motivazioni**: un esercizio scelto in uno slot il cui pool, prima dei passi 2 e 4, conteneva un
  escluso cita `EXCLUDED-EXERCISE`; uno il cui pool conteneva un esercizio che carica una zona protetta
  (e l'esercizio scelto no) cita `PROTECT-AREA`.
- **Alternative di Sostituisci**: senza gli esclusi; senza quelli che caricano una zona protetta finché
  ne resta una.
- `previousCycle.avoid` resta com'è (è temporaneo e morbido); gli esclusi sono permanenti e rigidi.
- Nessun numero di dominio nel Dart: zone e regole dalla KB.

## Giudice dei piani

Due criteri nuovi sulla matrice estesa con profili campione (una zona per volta e alcuni esclusi):
`excluded_in_plan` (deve restare 0) e `protected_stress` (esercizi con `jointStress` in una zona protetta
quando lo slot aveva un'alternativa: deve restare 0). Più un controllo che nessun profilo campione venga
rifiutato.

## App

- **packages/progression**: `Profile.protectedAreas` (`List<ProtectedArea>`), `excludedExercises`
  (`List<String>`), `withLimitations`; valori in `profile_choices.dart` tenuti uguali allo schema da un
  test; versione 1.8 solo se non vuoti.
- **Onboarding**: passo facoltativo «Qualcosa da proteggere?» dopo l'enfasi, sei chip (`BarblChoiceChip`)
  e la nota «Non è un consiglio medico…»; «Continua» sempre attivo (nessuna zona = nessuna limitazione).
  Vale anche in «Cambia piano». Gli esclusi non si chiedono qui (non c'è ancora un piano).
- **Profilo**: gruppo «Limitazioni» con «Zone da proteggere» (foglio con i chip) ed «Esercizi esclusi»
  (foglio con l'elenco e «Togli»). Salvare cambia il profilo; il piano in corso non cambia e una riga lo
  dice: vale dal prossimo piano (Rigenera piano, Cambia piano, fine ciclo).
- **Sostituisci**: scelta un'alternativa, l'azione testuale «Non propormelo più» esclude l'esercizio del
  piano e applica la sostituzione per il mesociclo (`substituteForMesocycle`).
- Testi in ARB it/en; nessun testo di dominio scritto nell'app oltre alle etichette e alla nota.

## Lasciato al costruttore

L'assegnazione esatta di `jointStress` ai 186 esercizi (con le regole sopra), le forme dei fogli secondo
il design system, i nomi dei test.

## Scelte mie da elencare a Vincenzo

1. Zone morbide, esclusi rigidi; slot saltato se l'esclusione svuota il pool.
2. Le sei zone e le regole di assegnazione di `jointStress`.
3. Nell'onboarding solo le zone; gli esclusi dal Profilo e da Sostituisci.
4. Cambiare le limitazioni nel Profilo non rigenera il piano in corso.
