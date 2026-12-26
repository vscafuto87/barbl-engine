# Voto cieco dei piani

Il giudice (`docs/giudice-dei-piani.md`) controlla difetti già noti: a parità di giudice, il suo voto dice se una modifica peggiora qualcosa, non se un piano è buono (il suo voto e quello di un lettore esperto non si somigliano). Per la qualità si usa un voto cieco, sempre con la stessa rubrica, così i giri si confrontano.

## Come si fa

1. `cd engine && dart run tool/blind_sample.dart --seed <seme mai usato> --out piani.txt --scores voti-giudice.json`
2. Un lettore **nuovo a ogni giro** (un coach, o un agente senza la storia del progetto) riceve solo `piani.txt`, la rubrica e i file `kb/exercises/`. Non legge giudice, changelog, documenti né rapporti precedenti.
3. Ogni difetto si controlla prima di correggerlo: deve esistere davvero nel piano e l'alternativa deve stare nello stesso tempo.
4. Un difetto confermato diventa un criterio del giudice, così non torna.
5. Si ripete con seme e lettore nuovi. Ci si ferma quando non ci sono GRAVI, gli IMPORTANTI sono rari e i difetti rimasti sono compromessi o gusto.

## Rubrica
Ogni piano parte da 10. Si toglie, per difetto DISTINTO presente nel piano (una volta sola per tipo):
- GRAVE (rischio, o l'obiettivo dichiarato non si raggiunge): -2
- IMPORTANTE (un coach esperto lo cambierebbe prima di consegnarlo, con effetto prevedibile su risultati o costanza): -1
- MINORE (migliorabile, effetto piccolo): -0,25
- GUSTO (coach bravi non sono d'accordo tra loro): 0, si elenca a parte
Vincoli dichiarati dalla persona (tempo, giorni, attrezzatura): non si toglie ciò che NESSUN piano potrebbe dare con quei vincoli. Per togliere punti bisogna saper scrivere l'alternativa che sta nello stesso tempo, con la stessa attrezzatura, senza peggiorare altro.
Ogni GRAVE o IMPORTANTE porta: codice del difetto, riga del piano, alternativa concreta, motivo (fonte, o "giudizio").
Assi da controllare in ogni piano: ordine della seduta; esercizio adatto a livello e attrezzatura; ripetizioni e recuperi; volume e ripartizione tra muscoli; frequenza; recupero tra i giorni; numero di esercizi diversi; superset praticabili; durata vera; riscaldamento; progressione e scarico; aderenza a obiettivo, enfasi, zone protette.
Campione: estratto a caso con seme nuovo dalla matrice, a strati per obiettivo x esperienza x palestra, 40 piani; più 8 del caso comune (massa, 6m-2a, palestra completa, 3-4 giorni, 60-75 min).
Risultato: media, mediana, minimo, quota di piani >= 9, difetti per frequenza.

## Giri

| Data | KB | Seme | Media | Mediana | Minimo | Piani ≥ 9 | GRAVI |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 25/12/2026 | 0.71.0 | campione a parte | 9,26 | 9,25 | 8,25 | 79 % | 0 |
| 25/12/2026 | 0.72.0 | 72401 | 9,32 | 9,5 | 8,0 | 85 % | 0 |
| 25/12/2026 | 0.73.0, prima stesura | 73501 | 9,82 | 9,88 | 9,0 | 100 % | 0 |
| 26/12/2026 | 0.73.0, seconda stesura | 73977 | 9,74 | 9,75 | 8,75 | 96 % | 0 |
| 26/12/2026 | 0.73.0 | 74219 | 9,81 | 9,75 | 9,5 | 100 % | 0 |

L’ultimo giro ha trovato solo difetti minori (nessun piano sotto 9,5). I più frequenti, da cui ripartire: deltoidi laterali isolati in due giorni di fila nell’upper/lower a 4 giorni (7 piani su 48), nessuna spinta inclinata (6), deltoide laterale o posteriore con poco lavoro diretto (6), affondo o goblet squat dopo un isolamento per chi comincia (4).
