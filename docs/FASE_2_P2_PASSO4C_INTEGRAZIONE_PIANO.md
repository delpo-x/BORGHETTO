# P2, passo 4C: integrazione della variante A corretta nel repository (piano)

Stato: eseguito il 10 dicembre 2026. I risultati sono nella sezione "Esito" in fondo. Il passo 5 resta fermo.

La correzione e la sua validazione sperimentale sono descritte in `FASE_2_P2_PASSO4C_VARIANTE_A_PIANO.md`. Questo documento tratta solo come portarla nel repository.

## 0. Prima di tutto: la variante A corretta non si può integrare da sola

La copia `m4`, dove la correzione è stata verificata, contiene la variante A corretta sopra M1–M4. Nel repository (`fase2/servizi`, commit `2b28007`) non c'è nessuna delle due.

- `demand_for` con A usa `can_meet`, `founder_room` e `Hours.next_open`. Sono funzioni introdotte da M2–M4.
- `ways` usa `capacity_peek` e `hours_left_peek`, introdotte da M2.

Portare solo la variante A rompe la compilazione. L'integrazione deve quindi essere decisa per due blocchi:

1. **M1–M4:** ore, `find` locale, letture di sola consultazione, `next_open`, `can_meet` e `founder_room`. È validato nei passaggi 1 e 2, ma non ne è mai stato autorizzato il trasferimento nel repository.
2. **Variante A corretta:** il filtro di A, `won` e il punteggio senza seconda riduzione.

Questo piano propone due commit separati, nell'ordine indicato. L'approvazione dell'integrazione deve riguardare esplicitamente anche M1–M4.

## 1. Confronto fra le copie

Il confronto è fatto ignorando la differenza di fine riga. Le copie esterne hanno fine riga LF; il checkout ha CRLF, per `core.autocrlf=true` insieme a `* text=auto eol=lf`. Senza questa precauzione ogni file risulta diverso per intero.

Fra il repository (`2b28007`) e `m4`, nelle cartelle `scripts`, `tests` e `data`, differiscono solo questi file.

| File | Righe cambiate | Blocco |
|---|---|---|
| `scripts/enterprise/hours.gd` | 57 | M1–M4 |
| `scripts/enterprise/crew.gd` | 22 | M1–M4 |
| `scripts/enterprise/lessons.gd` | 68 (51 M1–M4, 11 A, 6 correzione) | M1–M4 e A |
| `scripts/enterprise/founder.gd` | 5 | A e correzione |
| `tests/unit/test_lessons_wish.gd` | 10 | Correzione: rimozione di `test_saturation_halves` |
| `tests/unit/test_hours_4c.gd` (nuovo, 110 righe) | – | M1–M4: test 9 e 10 |
| `tests/unit/test_lessons_4c_meet.gd` (nuovo, 203 righe) | – | M1–M4: test 11–15. A: test 16 |
| `tests/unit/test_lessons_4c_won.gd` (nuovo, 131 righe) | – | Correzione: sette test, i sei casi più una controprova |

Nessuna differenza in `data`. Nessun altro file di `scripts` o di `tests`.

### Cosa resta fuori

- **Strumentazione:** le righe `print("F4C ...")`, `C4C`, `ST4C` e simili, e la variabile `_pre`. Esistono solo nelle copie strumentate (`m*i`, `m*j`). `m4` non ne contiene, e il controllo finale lo verifica con una ricerca di `4C ` nelle chiamate a `print`.
- **Script e dati di lavoro:** gli script di patch (`p2.js`, `pA.js`, `pAc.js`), le mutazioni (`mut2.sh`, `mutAc.sh`) e gli script di analisi (`d24.js`, `cmpA.js`, `late.js`, `cap.js`, `nt.js`). Restano in `Borghetto_4C_lavoro`.
- **Tracciamento:** `test_trace_A.gd` stampa valori senza verificare nulla. Resta solo nella copia `m3t`.
- **Simulazioni:** log, cartelle e la cache `.godot`.
- **Riferimenti annidati:** la sottocartella `m1` annidata dentro `m3` e `m4`, residuo delle copie.
- **I 3 file `art_ref/*.png.import`** già modificati nel checkout, come stabilito.

## 2. Modifiche da integrare

### Commit 1: M1–M4

Il contenuto è quello di `p1_diff.txt` e `p2_diff.txt`, verificato nei passaggi 1 e 2, più la correzione di `next_open` (le settimane partono dalla data del turno). Le funzioni sono descritte in `FASE_2_P2_PASSO4C_ORE_PIANO.md`. Test: 9–15.

### Commit 2: variante A corretta

1. **`Lessons.demand_for`** riceve il registro come ultimo parametro facoltativo e restituisce `{people, clients, won, price}`.
   - `clients` è la domanda potenziale, con lo stesso significato di M1–M4.
   - `won` conta chi sceglierebbe la nuova impresa: vale strettamente più di ogni alternativa di `ways`, con la logica di `choose`.
   - Senza registro `won` è uguale a `clients`.
2. **`Founder.learn_scores`** passa il registro a `demand_for`. Con il registro il punteggio è `won`, senza dividere per `serving`.
3. **`test_saturation_halves`** viene rimosso e sostituito da `test_lessons_4c_won.gd`. Il commento al suo posto rimanda al piano.
4. **Test nuovi:** i sette test di `test_lessons_4c_won.gd`.
5. **Test 16:** legge `won` invece di `clients`.

### Il percorso senza registro

`learn_scores` mantiene un ramo `clients / (1 + serving)` per il caso in cui il registro sia vuoto. Nel gioco questo ramo non viene mai usato, per due ragioni:

- `Founder.week` passa sempre il registro delle imprese;
- con un registro vuoto `Lessons.serving` andrebbe in errore, perché legge `reg["firms"]`.

Di conseguenza:

- `test_no_reg_keeps_old_score` verifica `demand_for` senza registro, cioè `won` uguale a `clients`, e il valore della formula vecchia calcolato a parte. Non prova un percorso usato dal gioco e non va presentato come tale.
- La quinta mutazione negativa verifica proprio questo: senza registro, `won` diverso da `clients` deve far fallire un test.
- **Decisione approvata.** Il ramo resta solo se è sicuro anche senza registro e non provoca errori tramite `serving`; altrimenti si elimina e si aggiorna il test.
  - Renderlo sicuro vorrebbe dire cambiare `Lessons.serving`, una funzione condivisa, per un ramo che nessuno chiama.
  - Il piano propone quindi di eliminarlo: `learn_scores` restituisce sempre `won`. Senza registro `won` è uguale a `clients`, perché senza imprese non c'è nessun confronto da fare.
  - `test_no_reg_keeps_old_score` diventa `test_no_reg_won_equals_clients` e verifica solo questo. Il calcolo della formula vecchia viene tolto dal test.
  - La quinta mutazione resta valida: senza registro, `won` diverso da `clients` deve far fallire il test.
  - Il ramo è eliminato prima del commit 2, nella copia esterna `m4`. Lì si rilanciano suite e mutazioni. Le impronte non possono cambiare, perché il ramo non era mai eseguito; si verificano comunque.

## 3. Compatibilità

- **Le idee diverse dalle lezioni** continuano a usare `asks / (1 + served)` in `pick` e in `share`. Nessuna modifica.
- **Sistemi esclusi:** D-180, D-179, D-181a, P1, `career.gd`, `skills.gd` e `skills.json` non sono toccati. Il confronto fra copie lo conferma: non compaiono fra i file diversi.
- **Servizi spenti:** con `enterprise.services` disattivato, le impronte a 104 giorni sono rimaste identiche alla baseline in tutti i passaggi (M1+M2, M1–M4, A, A corretta). La configurazione pubblicata mantiene `enterprise.services = false`.

## 4. Verifica nel repository

Dopo ogni commit, nel checkout del repository:

1. **Suite completa.**
   - Dopo il commit 1: 646 test su 646, come `m2`.
   - Dopo il commit 2: 653 su 653, come `m4`.

   Il risultato va confrontato riga per riga con `m2_tests.txt` e `m4_tests.txt`.
2. **Controlli A/B/C:** gli stessi dei passaggi 1 e 2, con esito invariato.
3. **Impronte con i servizi spenti, 104 giorni:** `9a0d8e12c541`, `3c2223d6444e`, `60cdc969b4a5`, `83181ce6a52c`.
4. **Impronte con i servizi accesi, 260 giorni, 4 paesi, stessi seed:**
   - dopo il commit 1: `cf620449bdfa`, `b996a2f3216d`, `e6ff6596da45`, `1ac4b7843f4c`;
   - dopo il commit 2: `5d4679ab4198`, `581420c5076a`, `59c8011263d1`, `142fb0e68e3d`.

   Le impronte devono coincidere con quelle della copia esterna. Qualunque differenza blocca l'integrazione finché non è spiegata.
5. **Strumentazione assente:** nessuna riga `print` con marcatori `4C` nel codice integrato.

### La simulazione strumentata

La simulazione strumentata della variante A corretta (`p4j`) è completa: 4 paesi su 4, 260 giorni. Le sue impronte coincidono con quelle della simulazione normale (`p4on`). Il confronto a tre colonne e l'analisi della capacità usano questi dati completi.

Nessun risultato parziale è usato come riferimento. La nuova baseline sarà quella ottenuta nel repository al punto 4, solo se coincide con la copia esterna.

## 5. Procedura Git

1. Rileggere `git status` e verificare che il branch sia `fase2/servizi` e la base `2b28007`.
2. Applicare il commit 1 dalle patch salvate, non copiando i file interi, così le altre righe restano come nel repository.
3. Controllare il diff con `git diff --stat` e `git diff`. Devono comparire solo i file della tabella del punto 1, con fine riga LF.
4. Prima del commit, cercare segreti e indirizzi email nel diff: il repository è pubblico.
5. Mettere in stage solo i file elencati. I 3 `art_ref/*.png.import` restano fuori.
6. Fare un commit autonomo per ciascun blocco, ciascuno seguito dalla verifica del punto 4.
7. Niente merge, push o pubblicazione senza un'approvazione esplicita.

I documenti `docs/FASE_2_P2_*` ancora non tracciati andranno in un commit a parte, o nello stesso commit, se viene approvato. Il piano propone un commit separato per la documentazione.

## Fuori da questo piano

- Il passo 5.
- D-180 e i 2 stop `tutor_time` residui.
- La correzione dell'errore "data + 7" in `FASE_2_P2_PASSO4C_ORE_PIANO.md` (punto P3), da fare insieme al commit della documentazione.

## Esito

Valori misurati il 10 dicembre 2026, nel checkout del repository.

### Commit 1: `e2ca250` (M1–M4)

- **File:** `hours.gd`, `crew.gd`, i soli blocchi M1–M4 di `lessons.gd` (compresa la correzione di `next_open`), `test_hours_4c.gd` e i test 11–15 di `test_lessons_4c_meet.gd`. In tutto 5 file, 412 righe aggiunte e 8 tolte.
- **Suite:** 646 test su 646, con un output identico byte per byte a quello della copia `m2`.
- **Impronte con i servizi spenti:** identiche alla baseline.
- **Impronte con i servizi accesi:** `cf620449bdfa`, `b996a2f3216d`, `e6ff6596da45`, `1ac4b7843f4c`, uguali alla copia esterna, con 0 problemi.
- **Esclusioni:** nessuna riga di strumentazione, nessun segreto o indirizzo email nel diff. I file `.import` sono rimasti fuori.

### Commit 2: `91b4431` (variante A corretta)

- **File:** `demand_for` in `lessons.gd`, `learn_scores` in `founder.gd`, `test_lessons_4c_won.gd`, il test 16, e la rimozione di `test_saturation_halves`. In tutto 5 file, 181 righe aggiunte e 19 tolte.
- **Ramo senza registro:** prima dell'integrazione è stato eliminato nella copia esterna, come deciso. Lì sono state rilanciate la suite (653 su 653) e le 5 mutazioni negative, tutte intercettate. `Lessons.serving` non è stato toccato.
- **Suite:** 653 test su 653, con un output identico byte per byte a quello della copia `m4`. Fuori dai file di test toccati, è identica al commit 1.
- **Impronte con i servizi spenti:** identiche alla baseline.
- **Impronte con i servizi accesi:** `5d4679ab4198`, `581420c5076a`, `59c8011263d1`, `142fb0e68e3d`, uguali alla copia esterna, con 0 problemi.
- **Esclusioni:** nessuna riga di strumentazione, nessun segreto o indirizzo email nel diff.

### Due imprecisioni rimaste nel codice

Sono solo nei commenti, senza effetti sul comportamento. Non riaprono il codice: sono annotate qui.

- L'intestazione di `tests/unit/test_lessons_4c_won.gd` parla di sei casi. Il file contiene sette test: i sei casi del piano più la controprova del rivale che ha ancora ore libere (`test_a_rival_with_hours_keeps_them`).
- La stessa intestazione dice "external copy only", perché è stata scritta per la copia di lavoro. Ora il file è nel repository. Vale lo stesso per l'intestazione di `test_lessons_4c_meet.gd`.

Nessun merge, push o pubblicazione è stato fatto.
