# Borghetto, P2 passo 5: matrice di tracciabilità delle serate d'impresa

11 dicembre 2026, **revisione 2**: allineata al piano tecnico revisione 4 (decisioni A1-A15 e R1-R5). Lavoro solo documentale, fuori dal repository. La revisione 1 è in `P5_MATRICE_TRACCIABILITA_v1.md`.

## Fonti

| Sigla | File | Note |
|---|---|---|
| S | `P5A_PROPOSTA_TECNICA.md` | Specifica rev. 3 congelata, con l'emendamento 3.7/E19, le correzioni dell'11 dicembre e le note di rimando A2, A4 e R2 (per i test fa fede il piano) |
| S0 | `P5A_PROPOSTA_TECNICA_v3em.md` | Specifica prima delle correzioni dell'11 dicembre |
| P | `P5_PIANO_TECNICO.md` | Piano rev. 4 documentale: decisioni A1-A15 e R5 integrate |
| T | `P5_TRIAGE_AMBIGUITA.md` | Decisioni A1-A15 e R1-R5 dell'11 dicembre 2026 |
| P0 | `P5_PIANO_TECNICO_v3_def.md` | Piano approvato prima delle correzioni dell'11 dicembre |
| C | Decisioni nella conversazione | B0 autorizzato; protocollo ridotto a 15 esecuzioni; correzioni documentali approvate; E28 con idempotenza e distinzione dalla serata non ancora eseguita |
| O | Osservazione di B0 | Salvataggio `b0/fakeapp_m_off_104_1_1`: con i servizi spenti nessuna chiave `work` (A1, confermato nel rapporto B0) |
| W | `world.gd:1111-1116`, `enterprise_desk.gd:444-460` | Condizioni delle copie e di `enterprise.v`, lette sul codice per R5 |

Riferimenti: «S 3.4» = sezione 3.4 della specifica; «P §5 B2» = piano, sezione 5, blocco B2.

Copertura, con lo **stato** della verifica (R4: una copertura documentale non è una verifica eseguita):

| Valore | Significato |
|---|---|
| **implementata** | Test scritto ed eseguito, verde. Oggi 2 test di B0 eseguiti, che coprono 3 requisiti (R57, R63, R64): i conteggi della sezione 6 contano requisiti, non test |
| **pianificata: completa** | Un test pianificato copre direttamente il comportamento; non esiste ancora |
| **pianificata: parziale** | Un test pianificato copre solo una parte |
| **nessun test** | Comportamento senza test, né scritto né pianificato |
| **indiretta (controllo)** | Verificato solo da impronte, diff, misure o procedura, non da un test unitario |

Stato autorizzativo: B0 eseguito, rapporto consegnato, non committato; B4a, B1, B2, B3, B4b, B5 **non autorizzati**.

## 1. Requisiti → implementazione → verifica

### 1.1 Chi organizza e chi si esibisce

| ID | Descrizione | Fonte | Blocco | File | Test | Risultato atteso | Criterio | Dipendenze | Copertura | Autorizz. |
|---|---|---|---|---|---|---|---|---|---|---|
| R01 | Organizza solo un'impresa D-180 aperta con `entertain` per l'abilità del performer | S 3.1 | B1 | `evenings.gd` (`performers`) | – | Nessuna proposta da imprese senza `entertain` o chiuse | da chiarire | prova B | nessun test | no |
| R02 | Si esibisce solo un membro: titolare, socio o dipendente | S 3.1, decisione 2 | B1 | `evenings.gd` | – | Nessun performer esterno all'impresa | da chiarire | crew D-180 | nessun test | no |
| R03 | Performer adulto, con attrezzo, livello ≥ `bar_min`, non malato né in lutto | S 3.1 | B1/B2 | `evenings.gd`, `artists.gd` | – | Esclusi i non idonei | da chiarire | `artists.week` | nessun test | no |
| R04 | Collaboratori esterni esclusi | S 3.1, decisione 2 | B1 | `evenings.gd` | – | Nessun collaboratore nella prenotazione | da chiarire | – | nessun test | no |
| R05 | Titolare e soci remunerati solo con gli utili D-180 | S 3.1, 3.5 | B3 | `manager.gd` (invariato) | – | Nessuna riga di compenso per serata | da chiarire | D-180 | nessun test | no |
| R06 | Dipendente: solo il salario esistente (`_wages`), nessun compenso né quota | S 3.1, decisione 2 | B3 | `manager.gd`, `art_desk.gd` | E24 | Solo `_wages` | E24 verde | R05 | pianificata: completa | no |
| R07 | Nessuna domanda di svago creata; nessun cliente o probabilità inventati | S 3.1, decisione 5 | tutti | – | – | Nel gioco vero 0 serate d'impresa (atteso) | misura B5 riportata | R79 | indiretta (controllo) | no |

### 1.2 Ore e registro

| ID | Descrizione | Fonte | Blocco | File | Test | Risultato atteso | Criterio | Dipendenze | Copertura | Autorizz. |
|---|---|---|---|---|---|---|---|---|---|---|
| R08 | Proposta e prenotazione in `artists.week`, dopo `_skills_week` e `_art.week`; nulla nella settimana delle imprese | S 3.2 | B2 | `artists.gd` | E22 (ordine) | Lezioni prenotate prima delle serate | E22 verde | ordine del turno `world.gd:6140-6158` | pianificata: parziale | no |
| R09 | Una serata non toglie mai la fascia a una lezione già prenotata | S 3.2 | B1/B2 | `evenings.gd` | E22 | Lezione intatta; serata altrove o non proposta | E22 verde | R08 | pianificata: completa | no |
| R10 | Proposta in sola lettura: `find_peek`, fascia 19-23, dalle 19:00, 90 minuti, `slot_only` | S 0 fatto 1, 3.2; P §5 B1 | B1 | `evenings.gd` (`propose`) | E1 | Stato JSON identico; fascia, inizio e durata asseriti | E1 verde | `hours.gd` invariato | pianificata: completa (E1 rafforzato) | no |
| R11 | Performer con `total_room` ≥ 1,5 h, ore d'arte comprese; `48 − busy` mai usato | S 3.2 | B1 | `evenings.gd` | E4, E3 | Non proposto sotto soglia | E4 verde | – | pianificata: completa | no |
| R12 | L'impresa deve avere capacità (`Crew.hours_left_peek`) | S 3.2 | B1 | `evenings.gd` | – | Nessuna proposta senza capacità | da chiarire | `crew.gd` invariato | nessun test | no |
| R13 | Prenotazione `Hours.book` tutto o niente, con nuova verifica; record `{what:"evening", of, day, from:1140, to:1230, hours}` | S 3.2 | B1 | `evenings.gd` (`book`) | E2 | Fallisce per tutti; registro identico; tutti i campi del record | E2 verde | R10 | pianificata: completa (E2 rafforzato) | no |
| R14 | Ore nel carico `firm:<id>`, con `slot_only` secondo la regola delle lezioni | S 3.2; P §5 B1 (A13) | B1 | `evenings.gd` | – | Carico dell'impresa aggiornato | regola verificata sul codice prima di B1 | – | nessun test (verifica sul codice prevista, A13) | no |
| R15 | Ricontrollo alla serata: performer assente, malato o in lutto → `Hours.close(id, "cancelled")`, ore restituite | S 3.2; T A11, R1 | B2 | `artists.gd`, `evenings.gd` | E6b | `cancelled`, ore e fascia tornano, nessun denaro | E6b verde | R58 | pianificata: completa (E6b) | no |
| R16 | D-180 invariato: capacità `firm_room` | S 3.2; P §1.5 | tutti | – | – | Nessun diff su D-180 | diff | – | indiretta (controllo) | no |
| R17 | Ore d'arte in `fixed_art` invariate; la serata non le riduce; si usano le sere libere | S 0 fatto 4, 3.2 | B1 | `evenings.gd` | E3 | Serata in altra sera o non proposta | E3 verde | – | pianificata: completa | no |
| R18 | Serate personali alle 18:30 come oggi | S 0 fatto 1, decisione 1 | B2 | `artists.gd` | `test_art.gd` | Orario invariato | `test_art.gd` identico, impronte spente | R50 | indiretta (controllo) | no |

### 1.3 Una serata al giorno

| ID | Descrizione | Fonte | Blocco | File | Test | Risultato atteso | Criterio | Dipendenze | Copertura | Autorizz. |
|---|---|---|---|---|---|---|---|---|---|---|
| R19 | Performer: nessuna sovrapposizione serata-serata o serata-lezione nella stessa fascia | S 3.3 | B1 | registro | E5 | Seconda prenotazione fallisce | E5 verde | – | pianificata: parziale (serata-serata senza test) | no |
| R20 | Chi ha una serata d'impresa nel tratto non fa la serata personale | S 3.3 | B2 | `artists.gd` | E7 | Escluso dall'estrazione | E7 verde | – | pianificata: completa | no |
| R21 | Serata vista = prima serata d'impresa del giorno, altrimenti la personale; le altre come «non viste», con lo stesso `perform` | S 3.3 | B2 | `artists.gd` | – | `estate["gig"]` con la serata giusta | da chiarire | R51 | nessun test | no |

### 1.4 Pubblico

| ID | Descrizione | Fonte | Blocco | File | Test | Risultato atteso | Criterio | Dipendenze | Copertura | Autorizz. |
|---|---|---|---|---|---|---|---|---|---|---|
| R22 | Al corrente, criterio 1: legame diretto con performer o membro (`links`) | S 3.4 | B2 | `art_desk.gd` (`drop_in`), `services_port.gd` | E23, E8 | Al corrente | E23 verde | – | pianificata: completa (caso positivo esplicito in E23) | no |
| R23 | Criterio 2: famiglia di chi soddisfa il criterio 1 | S 3.4, decisione 3 | B2 | come R22 | E23 | Al corrente | E23 verde | R22 | pianificata: completa | no |
| R24 | Criterio 3: routine nel luogo ≥ 30 minuti fra 08:00 e 19:00, controllo ogni mezz'ora | S 3.4 | B2 | come R22 | E23 | Al corrente | E23 verde | `routine_where` | pianificata: completa (caso positivo esplicito in E23) | no |
| R25 | Propagazione di un solo livello; nessuna probabilità nuova | S 3.4, decisione 3 | B2 | come R22 | E23 | Amico della famiglia escluso | E23 verde | R23 | pianificata: completa | no |
| R26 | Biglietto accessibile: `Lessons.affordable(prezzo, budget(famiglia))` | S 3.4 | B2 | `art_desk.gd`, `services_port.gd` | E9, E27 | Chi non può non è nel pubblico | E9, E27 verdi | R44 | pianificata: completa (due test) | no |
| R27 | Restano i filtri di oggi (malattia, lutto, turisti, minori, routine, sera, maltempo) | S 3.4 | B2 | `art_desk.gd` | E10 | Esclusi come oggi | E10 verde | – | pianificata: completa | no |
| R28 | Chi ha una lezione nella fascia 19-23 non è libero (`Hours.can`), solo per le serate d'impresa | S 3.4 | B2 | `art_desk.gd` | – | Escluso | da chiarire | registro | nessun test | no |
| R29 | Una sola serata d'impresa al giorno per spettatore: `audience[data]`, ordine per id | S 3.4, rev. 3 | B2 | `artists.gd`, `evenings.gd` | E20 | Nel pubblico di una sola, la prima per id | E20 verde | – | pianificata: completa | no |
| R30 | Pubblico d'impresa passato come `there` alla serata personale della stessa data | S 3.4 | B2 | `artists.gd` | E25, E20 | Non va alla personale | E25 verde | R29 | pianificata: completa (due test) | no |
| R31 | Serate personali fra loro come oggi | S 3.4, rev. 3 | B2 | `artists.gd` | E25 (seconda parte) | Pubblico come oggi senza serate d'impresa | E25 verde | R50 | pianificata: completa | no |
| R32 | `audience` conserva solo le date del tratto aperto; `Evenings.settle` toglie le date delle settimane finite | S 3.4; T A14 | B2 | `evenings.gd` (`settle`) | E28 | Solo le date delle settimane finite tolte | E28 verde | R58 | pianificata: completa | no |
| R33 | Nessun pubblico garantito; senza pubblico vale come una settimana senza clienti (chiusura D-180) | S 3.4 | B3 | `manager.gd` | E15, E16 | Incasso 0; regole D-180 | E15 verde | R46 | pianificata: parziale (la chiusura con incasso 0 non è testata) | no |

### 1.5 Contabilità e bilancio

| ID | Descrizione | Fonte | Blocco | File | Test | Risultato atteso | Criterio | Dipendenze | Copertura | Autorizz. |
|---|---|---|---|---|---|---|---|---|---|---|
| R34 | Ogni movimento con `_purse.pay`; paga solo chi è presente, una volta | S 3.5; T A8 | B2/B3 | `art_desk.gd` | E11 (B2: mance e giri di oggi), E13 | Nessun doppio pagamento | E11, E13 verdi | – | pianificata: completa | no |
| R35 | Biglietto: famiglia (turisti da `OUTSIDE`) → impresa, in `perform` prima delle mance; in `spent` | S 3.5 | B3 | `art_desk.gd`, `services_port.gd` | E12, E14 | Righe corrette | E12, E14 verdi | R40 | pianificata: completa | no |
| R36 | Mancia al conto dell'impresa, non della famiglia dell'artista | S 3.5 | B3 | `art_desk.gd` | E12 | Conto dell'impresa | E12 verde | – | pianificata: completa | no |
| R37 | Giro al bar invariato | S 3.5 | B3 | `art_desk.gd` | E12 | `BAR` come oggi | E12 verde | – | pianificata: completa | no |
| R38 | Quota del bar (0,4) da `BAR` all'impresa | S 3.5 | B3 | `art_desk.gd` | E12 | Quota all'impresa | E12 verde | – | pianificata: completa | no |
| R39 | Serata senza pubblico: incasso 0, nessun costo inventato | S 3.5 | B3 | `art_desk.gd`, `manager.gd` | E15 | Incasso 0, `evenings_in` 0 | E15 verde | – | pianificata: completa | no |
| R40 | Prezzo = `round(tips.like × cpi / 10) × 10` centesimi | S 3.5, rev. 3; T A10 | B1 | `evenings.gd` | E21a | Valore della formula alla prenotazione | E21a verde | `art.json` | pianificata: completa | no |
| R41 | Prezzo calcolato una volta alla prenotazione, salvato nella prenotazione e in `estate["gig"].ticket` | S 3.5; T A9, A10 | B1/B3/B4b | `evenings.gd`, `artists.gd` | E21a, E21b, E26, E17 | Stesso valore fino all'incasso e dopo il caricamento | E21b, E17 verdi | R40 | pianificata: parziale (`gig.ticket` non citato nei test) | no |
| R42 | Prezzo mai ricalcolato se cambia il CPI | S 3.5 | B1/B3 | `evenings.gd` | E26 | Invariato | E26 verde | R41 | pianificata: completa | no |
| R43 | Nessun tiro casuale nel prezzo | S 3.5 | B1 | `evenings.gd` | E26 | Deterministico | E26 verde | – | pianificata: completa | no |
| R44 | Controllo del bilancio prima di entrare nel pubblico; chi non passa non entra e non paga | S 3.5 | B2/B3 | `art_desk.gd` | E27, E9 | Nessuna riga di pagamento | E27 verde | R26 | pianificata: completa | no |
| R45 | Mance oltre il biglietto come oggi (`Art.tip`) | S 3.5 | B3 | `art_desk.gd` | – | Formula invariata | da chiarire | – | nessun test | no |
| R46 | `evenings_in` nel libro, accanto a `lessons_in`; conta nelle vendite per la chiusura | S 3.5; P §5 B3 | B3 | `manager.gd` | E15, E16 | Evita `no_clients` se > 0 | E16 verde | – | pianificata: completa | no |
| R47 | Nessun pagamento anticipato; annullare non sposta denaro | S 3.5 | B1 | `evenings.gd` | E6 | Nessuna riga | E6 verde | – | pianificata: completa | no |
| R48 | Stesso `Products.budget`: nessun budget nuovo, priorità o protezione della lezione | S 3.6, decisione 4 | B2/B3 | `services_port.gd` | E14 | `spent` e tetto rispettati | E14 verde | – | pianificata: parziale | no |
| R49 | Misure del bilancio: biglietti comprati e rifiutati, cicli interrotti, quota attribuibile, per terzile | S 3.6; T A15 | B3 (raccolta), B5 (M6) | strumenti esterni | – | Riportate in B5, non giudicate | M6 nel rapporto B5 | – | indiretta (controllo) | no |

### 1.6 Servizi spenti, versioni e salvataggi

| ID | Descrizione | Fonte | Blocco | File | Test | Risultato atteso | Criterio | Dipendenze | Copertura | Autorizz. |
|---|---|---|---|---|---|---|---|---|---|---|
| R50 | Servizi spenti: nessuna chiamata nuova; parametri facoltativi con i valori di oggi; `estate["gig"]` senza campi nuovi | S 3.7 | B2/B3 | `art_desk.gd`, `artists.gd` | `test_art.gd` | Impronte, mance e giri identici | impronte spente | – | indiretta (controllo) | no |
| R51 | `estate["gig"]` d'impresa: campi facoltativi `firm`, `ticket`, `booking` | S 3.7 | B2 | `artists.gd` | – | Campi presenti solo per le serate d'impresa | da chiarire | R21 | nessun test | no |
| R52 | `enterprise.v` a 4 solo con i servizi accesi, solo in `EnterpriseDesk` | S 3.7; P 3.2 | B4a | `enterprise_desk.gd` | E19b, E19d | 4 con i servizi accesi, invariato con i servizi spenti | E19 verde, diff | R55 | pianificata: completa | no |
| R53 | `ENTERPRISE_VERSION := 4` sempre (costante di lettura); il gioco precedente rifiuta | S 3.7; P 3.2, 3.4 | B4a | `world_save.gd` | E19b | Rifiuto con 3, lettura con 4 | E19b verde | – | pianificata: completa | no |
| R54 | `work.v` a 4 in `migrate`; nasce solo `evenings` vuoto `{booked, audience}`; resto identico; idempotente | S 3.7; P 3.2 | B4a | `services.gd` | E19a | Byte per byte identico salvo le due chiavi | E19a verde | R63 | pianificata: completa | no |
| R55 | Copia `pre-serate` in `world.gd` prima della prima modifica, mai sovrascritta; servizi accesi e file salvato con `enterprise.v` < 4, **anche senza `work`** | S 3.7; P 3.2; T A1 | B4a | `world.gd` | E19c (con C5), E19d, M4-B | Una sola copia, identica dopo il secondo salvataggio. E19c/C5: servizi accesi, file senza `work`, `pre-servizi` e `pre-serate` create. M4-B: servizi e prodotti accesi, file con `work`, `work.v` 2 ed `enterprise.v` 2, `pre-serate` e `pre-prodotti` create; M4-B non copre C5 | E19c verde | A1 | pianificata: completa | no |
| R56 | `Stock.VERSION` resta 3, perché `evenings` nasce solo in `migrate` (motivo corretto da A1) | P 3.3; T A1 | B4a | `stock.gd` (non toccato) | E19d | Invariato | diff | A1 | indiretta (controllo) | no |
| R57 | Il test da v2 a v3 resta distinto e necessario | S 3.7, 6 | B0 | `test_services.gd` | B0-T1 | Solo `v` cambia | B0-T1 verde | – | implementata (non committata) | sì (B0) |
| R58 | Prenotazione ancora `booked` a settimana finita (`Hours.ended`): `missed`, ore restituite, nessun pagamento | S E28; P §5 B2; T A3, A11 | B2 | `evenings.gd` (`settle`) | E28 | Stato `missed`, ore libere, nessuna riga | E28 verde | R15 | pianificata: completa | no |
| R59 | La chiusura `missed` è idempotente: le ore non vengono restituite due volte | C | B2 | come R58 | E28 | Seconda chiusura senza effetti | E28 verde | R58 | pianificata: completa | no |
| R60 | Una serata della settimana ancora aperta (anche di un giorno passato), futura o del giorno corrente non eseguita, resta `booked` | C; T A3 | B2 | come R58 | E28 | Non diventa `missed` | E28 verde | R58 | pianificata: completa | no |
| R61 | Salvataggio e caricamento con una serata prenotata e il biglietto salvato: tutto identico, prezzo compreso | S E17; P §5 B4b; T A9 | B4b | `test_evenings.gd` | E17 | Identico | E17 verde | B1-B3 | pianificata: completa | no |
| R62 | Una serata `missed` sopravvive a salvataggio e caricamento | S E18; P §5 B4b | B4b | `test_evenings.gd` | E18 | Stesso stato, stesse ore | E18 verde | R58 | pianificata: completa | no |
| R81 | Un solo stato terminale per prenotazione: un `cancelled` non diventa mai `missed`; `Hours.close` solo su `booked` | T A11, R1 | B2 | `evenings.gd`, `hours.gd` (non toccato) | E28 | Nessun cambio di stato terminale | E28 verde | R15, R58 | pianificata: completa | no |
| R82 | `Evenings.settle` gira prima del controllo `w.economy.is_empty()`, in `_services_week`, nella sequenza vincolante | T A3 | B2 | `enterprise_desk.gd` | E28 (economia vuota) | Serate scadute regolate anche senza economia; `Services.week` invariata | E28 verde, diff | R58 | pianificata: completa | no |
| R83 | Copia `pre-prodotti` solo secondo la regola esistente: servizi accesi, prodotti attivi, file con `work` ed `enterprise.v` < 3; nessuna regola nuova | W; T R5 | B4a (M4) | `world.gd` (regola esistente, non toccata) | M4-B | `pre-prodotti` solo se il file di partenza ha `work` ed `enterprise.v` 2; `pre-prodotti` e `pre-serate` identiche byte per byte allo stesso salvataggio originale, prima di ogni migrazione | M4-B | R55 | indiretta (controllo) | no |

### 1.7 Migrazione B0

| ID | Descrizione | Fonte | Blocco | File | Test | Risultato atteso | Criterio | Dipendenze | Copertura | Autorizz. |
|---|---|---|---|---|---|---|---|---|---|---|
| R63 | `Services.migrate(s)`: idempotente, stesso punto del flusso, solo `v`, mai chiamata con i servizi spenti, impronte identiche | S 6 (a), 8; P 2.3 | B0 | `services.gd` | B0-T1, M1, mutazioni M1-M3 | Solo `v` da 2 a 3 | test verdi, M1 identico | – | implementata (non committata); M1 8/8 | sì |
| R64 | Il registro nasce solo in `Hours.advance`, dopo la migrazione | P 2.2, 2.4 | B0 | `hours.gd` (non toccato) | B0-T1, B0-T2 | `hours` assente dopo `migrate`, presente e corretto dopo `week` | test verdi | – | implementata (non committata) | sì |

### 1.8 Regole globali

| ID | Descrizione | Fonte | Blocco | File | Test | Risultato atteso | Criterio | Dipendenze | Copertura | Autorizz. |
|---|---|---|---|---|---|---|---|---|---|---|
| R65 | `enterprise.services` resta `false` in `config.json` | P §1.5 | tutti | `config.json` (non toccato) | – | Invariato | diff | – | indiretta (controllo) | – |
| R66 | Impronte spente a 104 giorni identiche in ogni blocco | P §1.1 | tutti | – | M1 | 4 impronte storiche | uguaglianza | – | indiretta (controllo) | – |
| R67 | Impronte accese secondo la tabella per blocco (B4a nuovo riferimento) | P §1.2, §4 | tutti | – | M1 | Vedi la tabella del piano | uguaglianza o differenza spiegata | – | indiretta (controllo) | – |
| R68 | Prove A, B e C invariate, salvo le voci previste e spiegate | P §1.3 | tutti | – | suite | Invariate | diff dell'output | – | indiretta (controllo) | – |
| R69 | `test_art.gd` invariato; esibizioni del giocatore invariate (`art_desk.gd:142`, `:234`) | P §1.4 | B2/B3 | – | `test_art.gd` | Identico | suite | – | indiretta (controllo) | – |
| R70 | Fuori perimetro: D-179, D-181a, D-180, `career.gd`, `skills.*`, P1, P2 consolidato (salvo la v4 in B4a) | P §1.5 | tutti | – | – | Nessun diff | diff | – | indiretta (controllo) | – |
| R71 | Denaro conservato, salvo i flussi `OUTSIDE` esistenti | P §1.6; S 5 crit. 3 | B3 | – | E13 | Somma invariata in ogni combinazione | E13 verde | – | pianificata: completa | no |
| R72 | Strumentazione solo nella copia esterna | P §1.7 | tutti | – | – | – | procedura | – | indiretta (controllo) | – |
| R73 | Prima di ogni commit: segreti ed email, `art_ref/*.png.import` esclusi, aislop | P §1.8 | tutti | – | – | – | procedura | – | indiretta (controllo) | – |
| R74 | Se un controllo non coincide ci si ferma, senza correzioni improvvisate | P §1.9 | tutti | – | – | – | procedura | – | indiretta (controllo) | – |
| R75 | `evenings.gd` puro (vede il mondo dalla porta); in B1 `hours.gd`, `lessons.gd`, `services.gd` non si toccano | P §5 B1, §6 | B1 | – | – | – | diff | – | indiretta (controllo) | no |
| R76 | Prova C senza nomi di mestieri | P §5 B1 | B1 | – | prova C | – | output | – | indiretta (controllo) | no |
| R77 | B0 (15 esecuzioni) e B5 (66: B5-a 15 come B0, B5-b 51); tempi mai criterio automatico; 104 e 260 giorni separati; gruppi T1-T4; tempi grezzi in CSV | P §5 B0, B5; T A5 | B0, B5 | strumenti esterni | – | – | procedura | – | indiretta (controllo); B0 eseguito | B0 sì |
| R78 | Criteri del passo 5: nessuno con due serate al giorno, nessun performer oltre `total_room`, nessun pubblico senza conoscenza o oltre il bilancio, 0 problemi nel soak di 260 giorni con salvataggi e ricaricamenti, misure riportate | S 5; P §9; T A6, A12 | B4b, B5 | strumento soak esterno | E4, E5, E8, E9, E20, E25, E17, E18 + soak | – | criteri P §9 | – | pianificata: parziale (soak da definire prima di B4b) | no |
| R79 | Nel gioco vero sono attese 0 serate d'impresa: esito accettato | S 5, decisione 5 | B5 | – | – | Riportato nel rapporto | – | R07 | indiretta (controllo) | no |
| R80 | Ogni blocco è un commit separato dopo approvazione; niente merge, push o pubblicazione | S 4; P | tutti | – | – | – | procedura | – | indiretta (controllo) | – |

## 2. Test

### 2.1 Test di B0 (già nel repository di lavoro, non committati)

| Test | Obiettivo | Blocco | Requisiti | Condizioni iniziali | Risultato atteso | Stato |
|---|---|---|---|---|---|---|
| B0-T1 `test_v2_work_state_moves_to_v3_and_nothing_else` | Migrazione da v2 a v3 su stato realistico | B0 | R57, R63, R64 | Impresa reale dopo 8 settimane (setup della prova A), `v` 2, senza `hours` | `v` 3, nessun `hours`, tutto il resto identico, seconda migrazione nulla | verde; mutazioni M1 e M2 intercettate |
| B0-T2 `test_v2_week_makes_the_register_after_the_migration` | Registro creato davvero da `Hours.advance` | B0 | R63, R64 | Stato vuoto v2; paesi da 1 e 2 settimane | Chiavi, settimane, date, `upto`, `next` secondo la regola di `Hours.advance` | verde; mutazione M3 intercettata |

### 2.2 E1-E28

Tutti i test E sono **pianificati**: nessuno esiste ancora nel repository.

| Test | Comportamento verificato | Blocco | Requisiti | Condizioni iniziali | Risultato atteso | Sovrapposizioni |
|---|---|---|---|---|---|---|
| E1 | La proposta non scrive niente; fascia 19-23, inizio 19:00, 90 minuti | B1 | R10 | Paese di prova con impresa `entertain` | JSON dello stato identico; orario asserito | – |
| E2 | Prenotazione tutto o niente; tutti i campi del record | B1 | R13 | Un partecipante non libero; poi tutti liberi | Fallisce per tutti, registro identico; record con `from` 1140 e `to` 1230 | – |
| E3 | Le ore d'arte occupano la sera | B1 | R17, R11 | Performer con `fixed_art` nelle sere | Serata altrove o non proposta | E4 |
| E4 | `total_room` < 1,5 non proposto anche se `48 − busy` basta | B1 | R11 | Performer quasi pieno | Non proposto | E3 |
| E5 | Serata e lezione nella stessa fascia della stessa persona | B1 | R19 | Lezione prenotata | Seconda prenotazione fallisce | E22 |
| E6 | Annullamento | B1 | R47 | Serata prenotata | Ore e fascia tornano, nessun denaro | E6b, E28 |
| E6b | Performer malato all'ora della serata | B2 | R15, R81 | Serata del giorno, performer malato | `cancelled`, ore e fascia restituite, nessun denaro | E6, E28 |
| E7 | Performer d'impresa escluso dalla serata personale | B2 | R20 | Serata d'impresa nel tratto | Nessuna serata personale | – |
| E8 | Chi non è al corrente non è nel pubblico | B2 | R22-R25 | Persona senza legami né passaggio | Escluso | E23 |
| E9 | Chi non può permettersi il biglietto non è nel pubblico | B2 | R26, R44 | Famiglia senza margine | Escluso | E27 |
| E10 | Malati, in lutto, fuori casa esclusi come oggi | B2 | R27 | Persone con quei filtri | Esclusi | – |
| E11 | La serata vista paga mance e giri al bar ai soli presenti secondo `npc_where`, una volta, con i conti di oggi | B2 | R34 | Serata vista con assenti | Pagano solo i presenti | E13 (A8 decisa) |
| E12 | Biglietto e mance all'impresa, giro al `BAR`, quota del bar all'impresa | B3 | R35-R38 | Serata con pubblico | Righe corrette | E13, E14 |
| E13 | Conservazione del denaro in ogni combinazione | B3 | R71, R34 | Organizzatore sì/no, biglietto sì/no, presente/assente | Somma invariata salvo `OUTSIDE` | E11, E12 |
| E14 | `spent` cresce del biglietto; tetto annuale rispettato | B3 | R35, R48 | Famiglia con bilancio | `spent` aggiornato | E12 |
| E15 | Serata senza pubblico | B3 | R39, R33, R46 | Nessuno al corrente o libero | Incasso 0, `evenings_in` 0 | E16 |
| E16 | `evenings_in` > 0 evita `no_clients` | B3 | R46, R33 | Impresa con sole serate | Non chiude | E15 |
| E17 | Salvataggio e caricamento con serata prenotata, prezzo compreso | B4b | R61, R41 | Serata prenotata con biglietto | Identico | E21b |
| E18 | Serata `missed` dopo salvataggio e caricamento | B4b | R62 | Serata chiusa `missed` | Stesso stato e stesse ore | E28 |
| E19a | Migrazione da v3 a v4 | B4a | R54 | Salvataggio v3; anche v2 | Solo `evenings` vuoto e `work.v` 4; idempotente; v2 passa per v3 | B0-T1 |
| E19b | Rifiuto della v4 dal gioco precedente | B4a | R52, R53 | `enterprise.v` 4, `evenings` vuoto | Rifiuto con 3, lettura con 4 | – |
| E19c | Copia `pre-serate` | B4a | R55 | Servizi accesi; caso C5: salvataggio originale senza chiave `work` | `pre-servizi` e `pre-serate` create una volta, identiche al salvataggio originale e anche dopo il secondo salvataggio | nessuna (C5 non è coperto da M4-B, che parte da un file con `work`) |
| E19d | Servizi spenti | B4a | R52, R55, R56 | Servizi spenti, file con `work` (C2) e senza (C1) | Versioni invariate, niente `evenings`, nessuna chiave `work` creata, nessuna copia | impronte spente; M4-A |
| E20 | Due serate d'impresa nella stessa data | B2 | R29, R30 | Persona idonea per entrambe | Una sola, la prima per id; non va alla personale | E25 |
| E21 | Diviso in E21a ed E21b (A9, A10) | – | – | – | – | – |
| E21a | Valore della formula alla prenotazione | B1 | R40, R41 | CPI noto | `round(tips.like × cpi / 10) × 10` | E26 |
| E21b | Prezzo invariato fra prenotazione e incasso | B3 | R41 | Serata prenotata e poi eseguita | Stesso prezzo | E26, E17 |
| E22 | Una lezione prenotata non viene mai spostata da una serata | B1 | R09, R08 | Lezione nella fascia 19-23 | Lezione intatta | E5 |
| E23 | Al corrente: casi positivi per i criteri 1, 2 e 3; l'amico della famiglia no | B2 | R22-R25 | Grafo di legami di prova; routine nel luogo | Come descritto | E8 |
| E24 | Dipendente performer: solo salario | B3 | R06 | Dipendente che si esibisce | Nessuna riga di compenso né quota | – |
| E25 | Pubblico d'impresa escluso dalla personale; senza serate d'impresa, pubblico come oggi | B2 | R30, R31 | Serata personale e d'impresa nella stessa data | Come descritto | E20 |
| E26 | Prezzo invariato con il CPI; nessun tiro casuale | B1 (calcolo), B3 (invarianza) | R42, R43, R41 | CPI che cambia | Invariato | E21 |
| E27 | Chi non supera il bilancio non è nel pubblico e non ha righe | B3 | R44, R26 | Famiglia senza margine | Nessuna riga | E9 |
| E28 | Chiusura `missed` in `Evenings.settle`; settimana terminata = settimana elencata da `Hours.ended` | B2 | R32, R58-R60, R81, R82 | Prenotazione `booked` a settimana finita; serata della settimana aperta; futura; `cancelled`; economia vuota | `missed` una volta, ore restituite una volta; le altre restano `booked`; `cancelled` resta `cancelled`; chiusura anche con economia vuota; `audience` senza le date finite | E6b, E18 |

**Test senza requisito esplicito:** nessuno. E10 verifica un comportamento esistente (R27), non nuovo.

**Requisiti coperti da più test:** R26 (E9, E27), R30 (E20, E25), R34 (E11, E13), R35 (E12, E14), R41 (E21a, E21b, E26, E17), R42 (E26), R44 (E27, E9), R46 (E15, E16), R11 (E3, E4).

## 3. Blocchi B0-B5

Sequenza approvata: B0 → B4a → B1 → B2 → B3 → B4b → B5.

| Blocco | Obiettivo | File autorizzati | Modifiche consentite | Vietate | Test obbligatori | Regressione | Dipende da | Chiusura | Autorizzazione |
|---|---|---|---|---|---|---|---|---|---|
| B0 | `migrate` estratta e misure di riferimento | `services.gd`, `test_services.gd` | `migrate` e la chiamata; 2 test | ogni altro file; documentazione nel repository | B0-T1, B0-T2 | suite completa; A, B, C; M1 | – | tutti i criteri soddisfatti (rapporto B0) | **eseguito**, non committato; in esame |
| B4a | Versione 4 | `world_save.gd`, `world.gd`, `enterprise_desk.gd`, `services.gd`, `test_services.gd`, `test_registry.gd` | le 4 righe di P 3.2 | `stock.gd`; ogni comportamento dei blocchi successivi; regole nuove per `pre-prodotti` | E19a-d (con C1, C2, C5) | B0-T1/T2; impronte spente; accese cambiano solo nelle chiavi di P 3.2; A, B, C | B0 | E19 verde; diff; M4-A e M4-B; riferimento B4a registrato | non autorizzato |
| B1 | Serata nel registro | `evenings.gd` (nuovo), `test_evenings.gd` (nuovo) | `performers`, `propose`, `book`, `cancel` | `hours.gd`, `lessons.gd`, `services.gd` | E1-E6, E21a, E22, E26 (calcolo) | impronte spente; accese = riferimento B4a; A, B, C; prova C senza mestieri; `slot_only` verificato prima (A13) | B4a | come a sinistra | non autorizzato |
| B2 | Esecuzione e pubblico | `artists.gd`, `art_desk.gd`, `services_port.gd`, `enterprise_desk.gd` (accesso a `Evenings` e chiamata di `Evenings.settle`), `test_evenings.gd`, `fake_town.gd` se serve | proposta e prenotazione in `artists.week`; esecuzione per id; esclusioni; parametri facoltativi; `there`; `estate["gig"]`; controllo del biglietto senza incasso; `cancelled` al ricontrollo; `Evenings.settle` (`missed`, `audience`) prima del controllo sull'economia | incassi (sono B3); modifiche alle serate personali e del giocatore; `services.gd`, `lessons.gd` | E6b, E7-E11, E20, E23, E25, E28 | `test_art.gd` identico; impronte spente; accese = B4a (altrimenti stop); prova B solo voci serate | B1 | come a sinistra | non autorizzato |
| B3 | Contabilità | `art_desk.gd` (`perform`), `manager.gd`, `evenings.gd`, `services_port.gd`, test | biglietto, mance, quota bar all'impresa; `spent`; `evenings_in`; solo `_wages` per il dipendente; raccolta delle misure del bilancio | budget nuovi, priorità | E12-E16, E21b, E24, E26 (invarianza), E27 | E13; impronte spente; `test_art.gd`; A e C identiche; accese come B2 | B2 | come a sinistra | non autorizzato |
| B4b | Persistenza | `test_evenings.gd`; strumento soak esterno | solo test | ogni file di codice | E17 (con il prezzo), E18 | E19 resta verde; impronte spente; accese = B3; soak di 260 giorni con salvataggi e ricaricamenti (strumento da approvare prima) | B3 | come a sinistra | non autorizzato |
| B5 | Misure finali e rapporto | strumenti esterni; `docs/p5/` solo con commit approvato | B5-a (15), B5-b (51), M6, prova B, rapporto | codice | – | B5-a confrontata con B0 | B4b | rapporto approvato | non autorizzato |

## 4. Invarianti

| # | Invariante | Fonte | Verifica | Blocchi |
|---|---|---|---|---|
| I1 | `enterprise.services = false` nella configurazione pubblicata | P §1.5 | diff di `config.json` | tutti |
| I2 | I salvataggi precedenti restano leggibili; il gioco precedente rifiuta la v4 | S 3.7; P 3.1 | E19b, M4 | B4a |
| I3 | Copia `pre-serate` creata una volta, prima della prima modifica, mai sovrascritta, anche per un file senza `work` | S 3.7; P 3.2; T A1 | E19c (C5, file senza `work`), M4-B (file con `work`) | B4a |
| I4 | `enterprise.v` (compatibilità, solo `EnterpriseDesk`), `work.v` (stato interno, solo `migrate`) e `Stock.VERSION` (3, invariato) restano separati | P 3.2, 3.3 | diff, E19a, E19d | B4a |
| I5 | `ENTERPRISE_VERSION` è una costante di lettura: non scrive stato | P 3.2, 3.4 (corr. 11 dicembre) | diff, E19d | B4a |
| I6 | Il registro orario nasce solo in `Hours.advance` | P 2.2 | B0-T1, B0-T2, E19a | B0, B4a |
| I7 | Con i servizi spenti nessuno stato nuovo e nessuna chiamata nuova | S 3.7; P §1.1 | impronte spente, E19d, `test_art.gd` | tutti |
| I8 | Serate personali invariate (orario, pubblico, pagamenti) | S 3.3, 3.4, 3.7 | `test_art.gd`, E25, impronte spente | B2, B3 |
| I9 | Esibizioni del giocatore invariate | P §1.4 | `test_art.gd` | B2, B3 |
| I10 | Denaro conservato, salvo `OUTSIDE` | S 3.5; P §1.6 | E13 | B3 |
| I11 | Uno spettatore a una sola serata d'impresa al giorno e non anche alla personale | S 3.4 | E20, E25 | B2 |
| I12 | Chiusura `missed` idempotente | C | E28 | B2 |
| I13 | Nessuna chiusura prima della fine della settimana della serata | C; T A3 | E28 | B2 |
| I14 | Una lezione prenotata non viene mai spostata da una serata | S 3.2 | E22 | B1, B2 |
| I15 | Nessun performer oltre il suo `total_room` | S 3.2, 5 | E4 | B1 |
| I16 | Prezzo calcolato una volta, deterministico, mai ricalcolato | S 3.5 | E21, E26 | B1, B3 |
| I17 | D-179, D-181a, D-180, `career.gd`, `skills.*`, P1 fuori perimetro | P §1.5 | diff | tutti |
| I18 | Tempi mai criterio automatico; 104 e 260 giorni mai mediati insieme | P §5 B0; C | procedura | B0, B5 |
| I19 | Un solo stato terminale per prenotazione; ore restituite una sola volta | T A11, R1 | E28, E6b | B2 |
| I20 | Le serate scadute si regolano anche con l'economia vuota; il controllo economico continua a fermare il resto della settimana delle imprese | T A3 | E28, diff di `enterprise_desk.gd` | B2 |
| I21 | Le copie di backup seguono solo le regole esistenti o approvate; nessuna regola nuova per far passare una prova | T R5 | M4-A, M4-B, diff di `world.gd` | B4a |

## 5. Lacune e ambiguità

### 5.1 Requisiti senza test

R01, R02, R03, R04 (chi organizza e chi si esibisce); R05 (utili dei soci); R12 (capacità dell'impresa); R14 (carico `firm:<id>`, verifica sul codice prevista da A13); R21 (scelta della serata vista); R28 (lezione nella fascia esclude lo spettatore); R45 (mance come oggi); R51 (campi di `estate["gig"]`).

R16 passa a indiretta (solo diff). Rispetto alla revisione 1 escono R24 ed R32, coperti da E23 ed E28.

Requisiti con copertura pianificata parziale: R08, R19 (serata-serata), R33, R41, R48, R78. Escono R10, R13, R15, R22 (test rafforzati ed E6b).

Nessuna decisione nuova su questi requisiti: se aggiungere test resta da decidere.

### 5.2 Ambiguità: tutte decise l'11 dicembre 2026

Testo originale conservato per tracciabilità. Esiti in `P5_TRIAGE_AMBIGUITA.md`; applicazione nel piano revisione 4. Le ambiguità residue R1-R5 della revisione 4 sono decise nello stesso triage.

| # | Tema | Fonti | Descrizione |
|---|---|---|---|
| A1 | **Stato `work` con i servizi spenti** | P 2.1, P 3.3, P 3.2 riga 2; O | Il piano afferma che `work` esiste anche con i servizi spenti (creato da `Stock.empty()`) e su questo fonda «`Stock.VERSION` resta 3». Il salvataggio di B0 a servizi spenti (seed 1, 104 giorni) contiene `enterprise.v = 1` e **nessuna chiave `work`**. Effetti da valutare: motivazione di P 3.3, condizione della copia `pre-serate` («un salvataggio con `work`», P 3.2) alla prima accensione dei servizi, E19d, M4. Osservazione da confermare nel rapporto B0; nessuna correzione proposta qui |
| A2 | Tabella dei blocchi della specifica superata | S 4; P §4-6 | S 4 ha blocchi 0-6, blocco 4 con E17-E19 e i file `services.gd`, `registry.gd`; il piano ha B4a/B4b e dice che `registry.gd` non si tocca mai |
| A3 | Chi chiude `missed`, e quando | S 3.7; P §5 B2, §6 | S 3.7 dice `Lessons.settle` «o un `Evenings.settle` analogo»; il piano vieta `lessons.gd` e non mette `services.gd` fra i file di B2. Non è indicato da dove viene chiamata la chiusura; «alla settimana successiva» (P B2) e «data passata» (E28) lasciano aperto il giorno esatto |
| A4 | Testo dei test della specifica superato | S 6; P 2.4 | S 6 usa `migrate_only_for_test` e un secondo test con `Hours.off` come «servizi spenti»; P 2.2 dice che `Hours.off` non è l'interruttore dei servizi |
| A5 | Protocollo di misura | P §5 B0, B5; C | Il piano riporta 64 esecuzioni; la decisione C ne approva 15 per B0 e rinvia le ripetizioni a B5. «B5 ripete con le stesse ripetizioni» non dice più se B5 usa 15 o 64 |
| A6 | Criteri del piano senza E28 | P §9 | «E19a-d ed E20-E27»: manca E28 |
| A7 | Tabella delle autorizzazioni del piano non aggiornata | P intestazione | B0 risulta ancora «da autorizzare» |
| A8 | Pagamenti in B2 | P §5 B2; S E11 | E11 (B2) controlla che paghino solo i presenti, ma in B2 il biglietto «non si incassa» e i conti d'impresa arrivano in B3. Non è detto quali pagamenti verifica E11 in B2 (mance e giri di oggi?) |
| A9 | Persistenza dentro E21 | S E21; P §7 | E21 (B3) include «uguale dopo salvataggio e caricamento», che è materia di B4b |
| A10 | Calcolo del prezzo in B1 senza test della formula | P §5 B1, §7 | B1 calcola il prezzo e ha E26 (calcolo), ma la formula è verificata da E21 solo in B3 |
| A11 | `cancelled` contro `missed` | S 3.2; P §5 B2 | S 3.2: performer assente alla serata → `cancelled`. P B2: «performer assente» è fra le cause di `missed`. Lo stesso caso ha due esiti |
| A12 | Criterio «260 giorni di salvataggi e caricamenti» | P §5 B4b; S 5 crit. 7 | Non è specificato come si misura (simulazione con salvataggi periodici? quale strumento?) |
| A13 | `slot_only` «per chi le ha già date all'impresa» | S 3.2 | Non è definito chi rientra in questo caso, né come lo si verifica |
| A14 | Pulizia di `audience` | S 3.4 | Nessun blocco, file o momento indicato per lo svuotamento a fine settimana |
| A15 | Misure del bilancio (S 3.6) | P §5 B3, B5 | B3 dice «fuori dal repository», B5 non le elenca: non è chiaro in quale blocco si riportano |

### 5.3 Dipendenze non esplicitate

- R21 e R51 (serata vista, campi di `estate["gig"]`) dipendono dal salvataggio del gioco (`estate`), non coperto da E17.
- R32 (pulizia di `audience`): assegnata a B2 da A14.
- E19d e la copia `pre-serate`: risolto da A1 (copia anche senza `work`).
- M4-B dipende dalla regola esistente di `pre-prodotti` (R83): il salvataggio di partenza deve avere `work`, `work.v` 2 ed `enterprise.v` 2. Verifica: `pre-serate` e `pre-prodotti` identiche byte per byte allo stesso salvataggio originale, prima di ogni migrazione.

## 6. Riepilogo

| Voce | Numero |
|---|---|
| Requisiti individuati | 83 (R01-R83) |
| Test E1-E28 | 28, più E6b, E19 diviso in 4 parti (E19a-d), E21 diviso in 2 (E21a, E21b) e i 2 test di B0 |
| Copertura implementata | 3 |
| Copertura pianificata completa | 42 |
| Copertura pianificata parziale | 6 |
| Requisiti senza test | 11 |
| Requisiti verificati solo indirettamente | 21 |
| Ambiguità aperte | 0 (A1-A15 e R1-R5 decise) |

### Decisioni ancora aperte

1. Se aggiungere test per i requisiti senza test e per le parti scoperte dei parziali (5.1).
2. Strumento del soak di 260 giorni (A12), da approvare prima di B4b.
3. Autorizzazione di B4a e dei blocchi successivi.
