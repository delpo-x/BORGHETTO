# Borghetto, P2 passo 5: specifica congelata delle serate d'impresa (P5-A, revisione 3)

**Stato: congelata il 10 dicembre 2026.** Ogni modifica richiede una nuova approvazione del committente. Nessuna implementazione è autorizzata: il codice parte solo dopo l'approvazione del piano tecnico (`P5_PIANO_TECNICO.md`). La revisione 2 è conservata in `P5A_PROPOSTA_TECNICA_v2.md`.

10 dicembre 2026, su `fase2/servizi` a `12b66d6`. Sola lettura: nessun file del repository modificato, nessun commit, nessuna simulazione nuova.

**Note di rimando A2 e A4 (11 dicembre 2026, approvate):** in testa alle sezioni 4 e 6; il contenuto non cambia. Versione precedente: `P5A_PROPOSTA_TECNICA_v3em2.md`.

**Emendamento alla revisione 3 (10 dicembre 2026, approvato):** sezione 3.7 e test E19, versione 4 in `enterprise.v`, `ENTERPRISE_VERSION` e copia `pre-serate`. Testo precedente in `P5A_PROPOSTA_TECNICA_v3.md`.

**Revisione 3:** chiude i tre punti aperti della revisione 2 (sezione 8).

**Revisione 2 (10 dicembre 2026).** Integra le sei decisioni del committente (sezione 7) e quattro correzioni:

1. ordine delle prenotazioni (sezione 3.2);
2. prezzo del biglietto (sezione 3.5);
3. una serata al giorno per spettatore (sezione 3.4);
4. test della migrazione da v2 a v3 (sezione 6).

La prima versione è conservata in `P5A_PROPOSTA_TECNICA_v1.md`. 

Le marche sono le stesse dell'audit della Fase 2:

- **[V] verificato** sul codice o sui log;
- **[R] da rapporto**, cioè riportato da un documento del repository;
- **[D] dedotto** da dati verificati;
- **[I] ipotesi** da verificare;
- **[P] proposta**: una regola nuova, da approvare.

## 0. Quattro fatti che cambiano il piano

1. **La serata di oggi attraversa due fasce.** I parametri di D-176 (`data/definitions/social/art.json`, `villagers.start` 1110 ed `end` 1200) la mettono dalle 18:30 alle 20:00. Questo orario sta a cavallo fra le fasce 15-19 e 19-23 del registro, mentre una prenotazione del registro deve stare dentro una sola fascia (`Hours.SLOTS`, `Hours.can`) [V]. Con i servizi spenti l'orario non può cambiare. **Proposta [P]:** solo le serate organizzate da un'impresa si prenotano nella fascia 19-23, dalle 19:00 per la stessa durata di 90 minuti. Le serate personali restano alle 18:30, come oggi.
2. **Nel gioco vero nessuno chiede svago.** Una richiesta `leisure` nasce solo dal paese di prova (`tests/support/services_drive.gd:98`) [V]. Le idee «Intrattenimento» di `founder.gd:35-36` esistono, ma senza domanda non arrivano mai a un'impresa. I log dei 4 paesi a 260 giorni contengono 0 imprese di intrattenimento [V, grep su `r2on/*.log`]. Quindi oggi nel gioco vero non esiste un organizzatore.
3. **Le serate personali sono già pagate «per chi c'è».** `art_desk.perform` paga le mance con `_pay`, che controlla solo il saldo del conto (`Purse.balance`), non la riserva né `Products.budget` [V]. I turisti pagano da `Business.OUTSIDE`, cioè con denaro che entra da fuori. È un flusso già esistente in D-175 [V].
4. **Le ore d'arte nel registro sono un blocco unico.** `Hours.person` mette in sere fisse (`fixed_art`, fino a 4 ore a sera dalle 19:00) le ore d'arte della settimana, `hours = 3 + 5 × ambition/100` [V]. La serata non è una prenotazione: il registro non sa in quale sera si suona [V].

## 1. Il ciclo della serata oggi

Tutto verificato nel codice. «S» indica lo stato scritto.

| # | Passaggio | Funzione e file | Legge | Scrive |
|---|---|---|---|---|
| 1 | Artista disponibile | `artists.gd:week` (righe 59-106) | `p.art`, età, lutto, malattia (`quirk_today`), attrezzo, livello ≥ `bar_min` | S: `p.art`, studio (`_study`) |
| 2 | Decisione di suonare | stessa funzione, tiro `_roll(id,"suona")` contro `gig` [10, 40] × estroversione × min(settimane, 2) | dati `art.json` | – (probabilità fissa di D-176) |
| 3 | Organizzatore | nessuno: l'artista organizza da sé | – | – |
| 4 | Ore e capacità | nessun controllo: il registro delle ore non è consultato | – | – |
| 5 | Luogo, data, ora | `_tonight`: piazza se c'è sereno senza eventi in paese e il tiro dà 0, altrimenti il bar; dalle 18:30 alle 20:00 | `w.sky`, `w.town_event` | S: `estate["gig"]` (solo la prima serata, quella vista) |
| 6 | Prenotazione | nessuna | – | – |
| 7 | Chi lo sa | nessun filtro; c'è solo l'avviso al giocatore (`notice`) | – | – |
| 8 | Chi va | `art_desk.drop_in`: maggiorenne, non turista, non in lutto, non malato, a casa secondo la routine, tiro pesato da fama e simpatia | `routine_where`, `links` | – |
| 9 | Presenza vera | serata vista: `_settle` con `npc_where` all'inizio; serate non viste: chi è stato scelto in `drop_in` | `npc_where` | S: `gig.done` |
| 10 | Esibizione | `art_desk.perform`: qualità, reazioni, simpatia, fama | abilità, `heard` | S: `heard`, `warmth`, fama |
| 11 | Pagamenti | in `perform`: mancia dal presente al conto della famiglia dell'artista (non al bar); giro al bar dal presente a `BAR`; quota del bar (`round[1]` = 0,4) da `BAR` all'artista | `Purse.balance` | S: `economy` con una riga `_purse.pay` per trasferimento |
| 12 | Libro dei risultati | solo `Log.info`; nessun libro d'impresa | – | – |

Il percorso di D-180, `Services.want(..., "leisure")` → ordine `entertain` → effetto `amused` (`orders.gd:353`, `compiler.gd:148`), è un modello diverso: uno spettacolo per un singolo cliente, senza luogo e senza pubblico [V]. Per le serate resta inutilizzato, come deciso (PROPOSTA, audit §4).

## 2. Mappa delle dipendenze

```
world.gd (turno)
 ├─ servizi a ordini (Services.week: Lessons.settle, Hours.advance, imprese)  → enterprise/*
 ├─ _skills_week (Lessons.study, book)                                        → lessons.gd, hours.gd
 ├─ _art.week
 └─ _artists.week  ── art_desk.drop_in / perform ── Purse (_pay) ── economy
                     └─ estate["gig"]  ← _settle / tick / where (npc_where)
enterprise_desk.services_on()  è l'unico interruttore
services_port.gd  è la porta (art_hours, busy, p1_hours, budget ...)
```

L'ordine nel turno è [V, `world.gd:6140-6158`]:

1. la settimana delle imprese;
2. `_skills_week`;
3. `_art.week`;
4. `_artists.week`.

Le serate si decidono quindi **dopo** le prenotazioni delle lezioni della stessa settimana.

### Moduli riutilizzabili così come sono

| Modulo | Funzioni |
|---|---|
| `hours.gd` | `find_peek` per la proposta, `find` più `book` per la prenotazione «tutto o niente», `close` e `release` per annullare, `total_room` e `firm_room_peek` |
| `lessons.gd` | `can_meet`, `founder_room` e `Products.budget`/`affordable` (tramite `Lessons.budget`) per il controllo del biglietto |
| `art_desk.gd` | `drop_in` e `perform`, con due filtri e un conto di destinazione come parametri |
| `artists.gd` | `_tonight`, `_settle`, `gig`, `where` |
| `manager.gd` | il libro settimanale, con il precedente di `lessons_in` (passo 3) |

### Lacune architetturali

| # | Lacuna | Dove |
|---|---|---|
| L1 | La porta non permette all'impresa di proporre una serata, né a `artists.gd` di sapere che una serata è d'impresa | `services_port.gd`, `enterprise_desk.gd` |
| L2 | Il registro non conosce le serate: c'è solo `fixed_art` in blocco | `hours.gd` |
| L3 | `perform` paga sempre la famiglia dell'artista; non ha biglietto | `art_desk.gd:178` |
| L4 | `drop_in` non controlla chi è al corrente della serata, né i soldi | `art_desk.gd:166` |
| L5 | Il libro dell'impresa non registra gli incassi delle serate; senza, l'impresa chiuderebbe per `no_clients` | `manager.gd` |
| L6 | Nel gioco vero non c'è domanda di svago, quindi non nascono organizzatori (fatto 2) | `founder.gd` |
| L7 | Le ore del fondatore sono calcolate con `48 − busy`, che ignora l'arte (audit, criticità 1) | `founder.gd:151`, `lessons.gd:168` |

## 3. Regole proposte [P]

### 3.1 Chi organizza e chi si esibisce

- **Organizza** solo un'impresa D-180 aperta che ha fra le capacità `entertain` per l'abilità artistica del performer.
- **Si esibisce** solo un membro dell'impresa: titolare, socio o dipendente. Deve essere adulto, avere l'attrezzo e un livello almeno pari a `bar_min`, non essere malato né in lutto.
- **Collaboratori esterni:** esclusi da questo passo (decisione 2).
- **Remunerazione.**
  - Titolare e soci: ripartizione degli utili di D-180.
  - Dipendente: il salario del suo rapporto di lavoro esistente (`Manager._wages`, `manager.gd:128`) [V che la funzione esiste]. Nessun compenso aggiuntivo per la singola serata e nessuna quota degli utili. Le ore della serata sono ore di lavoro per l'impresa, già comprese nel suo rapporto.
- **Come nasce un organizzatore (L6).** Questo passo non crea domanda (decisione 5). Un'impresa di intrattenimento nasce solo se le regole di `founder` già la producono. Nel gioco vero è quindi atteso che le serate d'impresa siano zero. Non si inventano clienti né probabilità. Il segnale di domanda (presenza a una serata personale con mancia) è rimandato a un blocco autonomo successivo.

### 3.2 Ore e registro (questione A)

- **Quando.** Proposta e prenotazione avvengono in `artists.week`, quindi dopo `_skills_week` (prenotazioni delle lezioni) e dopo `_art.week`, che aggiorna le ore d'arte (`world.gd:6154-6158`) [V sull'ordine]. Una serata non può togliere in anticipo una fascia a una lezione: usa solo le fasce rimaste libere. Non si prenota niente nella settimana delle imprese.
- **Alla proposta**, in `artists.week`:
  - `Hours.find_peek` cerca una fascia sera dalle 19:00 per 90 minuti, con `slot_only` per il performer, nella settimana aperta;
  - il performer deve avere `total_room ≥ 1,5` ore, con le ore d'arte comprese;
  - l'impresa deve avere capacità (`Crew.hours_left_peek`).
- **Alla prenotazione**, subito dopo la proposta e nella stessa chiamata di `artists.week`, con una nuova verifica: `Hours.book` con `{what: "evening", of: fid, day, from: 1140, to: 1230, hours: {performer: 1,5}}`.
  - È «tutto o niente» per tutte le persone necessarie, compresi eventuali collaboratori.
  - Le ore entrano nel carico dell'impresa (`firm:<id>`) come per una lezione, con `slot_only` per chi le ha già date all'impresa.
- **Al momento della serata** si ricontrolla: performer vivo, non malato, non in lutto, presente secondo `npc_where` per la serata vista. Se manca, `Hours.close(id, "cancelled")` restituisce ore e fascia.
- `48 − busy` non si usa mai per il performer. D-180 non cambia: la capacità resta `firm_room`, il registro aggiunge la fascia.
- **Le ore d'arte.** Le prove dell'artista restano in `fixed_art`. La serata d'impresa è lavoro per l'impresa (`firm:<id>`) e non riduce le ore d'arte [P]. Siccome `fixed_art` occupa già alcune sere, `find` sceglie le sere libere.

### 3.3 Una serata al giorno per persona

- **Nella stessa sera.** La fascia del registro lo garantisce fra due serate d'impresa, e fra una serata e una lezione [D].
- **Fra serata d'impresa e serata personale** (stessa persona e stesso tratto), in `artists.week`: chi ha una serata d'impresa nel tratto non viene estratto per la serata personale. La serata d'impresa prende il suo posto.
- **La serata vista** è la prima serata d'impresa del giorno, se c'è; altrimenti la personale. Le altre si eseguono come le «non viste», con lo stesso `perform`.

### 3.4 Pubblico

Si usa `drop_in` com'è, più due filtri soltanto (PROPOSTA, precisazione 4).

- **Al corrente della serata [P],** se vale almeno una di queste condizioni:
  1. ha un legame diretto con il performer o con un membro dell'impresa (`links`, chiave `NpcInteractions.key`);
  2. è della stessa famiglia di una persona che soddisfa il criterio 1;
  3. la sua routine lo porta nel luogo della serata in quel giorno per almeno 30 minuti fra le 08:00 e le 19:00 (`routine_where(p, m, day) == luogo`, controllato ogni mezz'ora): è l'avviso sul posto.

  La propagazione è di un solo livello: il criterio 2 parte solo da chi soddisfa il criterio 1, mai dal 2 o dal 3. Niente amici di amici, niente famiglia della famiglia. Nessuna probabilità nuova (decisione 3).
- **Può permettersi il biglietto:** `Lessons.affordable(prezzo, budget(famiglia))`, cioè la stessa riserva, la stessa quota settimanale e lo stesso tetto annuale di lezioni e prodotti.
- Restano i filtri di oggi: malattia, lutto, turisti, minorenni, a casa secondo la routine, sera, maltempo in piazza.
- **Duplicati:**
  - chi quella sera ha una lezione nella fascia 19-23 non è libero (`Hours.can` sul suo carico) [P: il controllo si aggiunge solo per le serate d'impresa];
  - **una sola serata d'impresa al giorno per spettatore**, con un controllo esplicito:
    - lo stato delle serate (`work.evenings`, che esiste solo con i servizi accesi) tiene `audience[data] = {persona: id_serata}`;
    - le serate d'impresa dello stesso giorno si eseguono in ordine di id di prenotazione, cioè in modo deterministico;
    - chi è già in `audience[data]` è escluso dalle serate successive;
    - il pubblico di una serata d'impresa viene passato come `there` a una serata personale della stessa data. Il parametro `there` esiste già in `drop_in`, quindi uno spettatore non va anche alla serata personale;
    - le serate personali fra loro restano come oggi: con i servizi spenti nulla cambia;
    - `audience` conserva solo le date del tratto aperto e si svuota con la settimana.
- **Nessun pubblico garantito.** Senza pubblico, la serata vale come una settimana senza clienti, con le regole di chiusura di D-180.

### 3.5 Contabilità

Ogni movimento passa da `_purse.pay` con pagatore, beneficiario e causale. Solo per i presenti, una volta sola.

| Voce | Pagatore | Beneficiario | Quando | Note |
|---|---|---|---|---|
| Biglietto | famiglia del presente; i turisti da `OUTSIDE` | conto dell'impresa | in `perform`, prima delle mance | Prezzo con la regola qui sotto; controllato con `affordable`; registrato in `spent` del bilancio familiare |
| Mancia | stessa | conto dell'impresa (non della famiglia dell'artista) | in `perform` | Come oggi, ma il conto è un parametro |
| Giro al bar | presente | `BAR` | come oggi | Invariato |
| Quota del bar | `BAR` | conto dell'impresa | come oggi | Invariata la regola 0,4 |
| Compenso al performer | – | – | – | Titolare e soci: utili di D-180. Dipendente: il suo salario (`_wages`). Nessun compenso per la serata |
| Perdita dell'impresa | – | – | – | Serata senza pubblico: incasso 0, ore usate, nessun costo inventato |

- **Prezzo del biglietto (approvato): prezzo di riferimento derivato dalla mancia.** È il valore centrale della formula della mancia di D-175 per chi ha gradito la serata e la sente la prima volta. Non è una media osservata su un campione di spettatori:

  `ticket = round(tips.like × cpi / 10) × 10` centesimi

  - `tips.like` è in `data/definitions/social/art.json` (80);
  - `cpi` è l'indice dei prezzi del paese (`w._cpi()`).

  È la stessa formula di `Art.tip` (`art.gd:77-80`) con il fattore casuale al centro (1,0) e `heard = 0`. Regole vincolanti:

  - si calcola **una sola volta, alla prenotazione**, e si salva nella prenotazione e in `estate["gig"].ticket`;
  - **non si ricalcola** se il CPI cambia prima della serata;
  - **nessun tiro casuale**: è il valore centrale, senza il fattore `h` di `Art.tip`;
  - paga solo chi è davvero presente;
  - il controllo del bilancio (`affordable` sul bilancio familiare condiviso) si fa **prima** di mettere la persona nel pubblico. Chi non può pagare non entra nel pubblico e non paga niente.

  Motivo: ancora il prezzo alla scala di spesa che il paese già accetta per una serata, segue l'inflazione, e non usa valori inventati né stime del pubblico atteso. Il prezzo non dipende dal livello del performer: un prezzo basato sulla qualità sarebbe una regola nuova, da decidere a parte. L'alternativa `Orders.quote_at` per 1,5 ore del performer diviso il pubblico atteso richiederebbe di stimare il pubblico, ed è scartata.
  - **Mance oltre al biglietto:** restano come oggi, con la formula `Art.tip`.
- **Libro settimanale:** un campo `evenings_in`, accanto a `lessons_in`. Entra nelle vendite della settimana per la regola di chiusura.
- **Prenotazione senza pagamento anticipato.** Nessuno paga prima della serata, quindi non esistono serate pagate e non eseguite, né rimborsi. Annullare una serata non sposta denaro.

### 3.6 Bilancio familiare: solo misura (decisione 4)

- Biglietti, lezioni e prodotti usano lo stesso `Products.budget`. Nessun budget nuovo, nessuna priorità, nessuna protezione della prossima lezione.
- **Misure nelle simulazioni:**
  - biglietti acquistati e rifiutati per bilancio;
  - cicli interrotti per mancanza di soldi;
  - quota di quelle interruzioni attribuibile ai biglietti: un ciclo fermato per soldi la cui famiglia ha comprato almeno un biglietto nelle 4 settimane prima;
  - tutto diviso per terzile di ricchezza della famiglia.
- Se emerge un problema concreto, sarà una decisione separata.

### 3.7 Servizi spenti e salvataggi

- **Servizi spenti:** nessuna chiamata nuova. `drop_in` e `perform` ricevono i filtri e il conto come parametri facoltativi, con i valori di oggi come predefiniti. `estate["gig"]` non riceve campi nuovi. Impronte, mance e giri al bar identici [P; criterio verificabile].
- **`estate["gig"]` con un organizzatore:** campi facoltativi `firm`, `ticket`, `booking`.
- **Versione 4 (decisione 6; emendamento approvato il 10 dicembre 2026).** Il controllo dei salvataggi (`world_save.gd:85`) guarda `enterprise.v` contro `ENTERPRISE_VERSION`, non `work.v` [V]. Quindi:
  1. `enterprise.v` passa da 3 a 4, solo con i servizi accesi;
  2. `ENTERPRISE_VERSION` passa da 3 a 4; il gioco precedente rifiuta il salvataggio con il controllo esistente;
  3. `work.v` passa a 4. La migrazione è conservativa: nasce solo `evenings` vuoto; imprese, prenotazioni e registro restano invariati;
  4. la copia permanente `pre-serate` si crea in `world.gd` **prima della prima modifica P5 del salvataggio** e non viene mai sovrascritta (`WorldSave.keep_copy`, come le tre copie esistenti).
  - Il test da v2 a v3 resta distinto e necessario.
- **Caricamento con una serata prenotata:** la prenotazione è nel registro, che è già salvato. Se la data è passata senza esecuzione, `Lessons.settle` (o un `Evenings.settle` analogo) la chiude come `missed` e restituisce le ore. Nessun pagamento.

## 4. Piano di implementazione a blocchi

> **Nota di rimando (A2, approvata l'11 dicembre 2026).** Questa tabella è superata dal piano tecnico (`P5_PIANO_TECNICO.md`, sezioni 4-7): blocchi B0, B4a, B1, B2, B3, B4b, B5, i loro file e i loro test. Il testo qui sotto resta invariato per tracciabilità.

| Blocco | Contenuto | File | Dipende da | Si chiude quando |
|---|---|---|---|---|
| 0 | Test diretto della migrazione da v2 a v3 (sezione 6); misura dei tempi sequenziale; confronto servizi accesi e spenti a 260 giorni | `tests/unit/test_services.gd`, strumenti fuori dal repository | – | Test verde; tempi e soldi riportati, non giudicati |
| 1 | Serata nel registro: tipo `evening`, proposta con `find_peek`, prenotazione con `book`, annullamento | `enterprise/evenings.gd` (nuovo, puro), `hours.gd` senza modifiche | 0 | Test E1-E6, E22 |
| 2 | Esecuzione: una serata al giorno, serata vista o non vista con lo stesso `perform`, filtri di `drop_in` | `world/artists.gd`, `world/art_desk.gd`, `world/services_port.gd` | 1 | Test E7-E11, E20, E23; test D-175/D-176 identici; impronte con i servizi spenti identiche |
| 3 | Contabilità: biglietto, conto dell'impresa, `evenings_in`, bilancio unico | `art_desk.gd`, `manager.gd`, `evenings.gd` | 2 | Test E12-E16, E21, E24 |
| 4 | Salvataggio v4 e caricamento con una serata prenotata | `services.gd`, `registry.gd` | 1-3 | Test E17-E19 |
| – | Domanda di svago: rimandata a un blocco autonomo dopo il passo 5 (decisione 5) | – | – | – |
| 6 | Misure: 4 paesi, 260 giorni, servizi accesi e spenti; rapporto | strumenti fuori dal repository, `docs/` dopo approvazione | 1-4 | Criteri della sezione 5 |

Ogni blocco è un commit separato, dopo approvazione. Niente merge, push o pubblicazione.

## 5. Test e criteri di accettazione

> **Nota di prevalenza (R2, 11 dicembre 2026).** I testi dei test riportati in questa sezione costituiscono documentazione storica della proposta tecnica. Per assegnazione ai blocchi, file coinvolti, formulazione aggiornata dei test e criteri di accettazione, fa fede il documento `P5_PIANO_TECNICO.md`, revisione 4.

### Test automatici proposti

Tutti nuovi, con il paese di prova.

| # | Cosa controlla |
|---|---|
| E1 | La proposta non scrive niente (`find_peek`; JSON dello stato identico) |
| E2 | La prenotazione fallisce per tutti se un solo partecipante non è libero; registro identico |
| E3 | Le ore d'arte occupano la sera: la serata va in un'altra sera, o non si propone |
| E4 | Un performer con `total_room` < 1,5 non viene proposto, anche se `48 − busy` basterebbe |
| E5 | Serata e lezione nella stessa fascia della stessa persona: la seconda prenotazione fallisce |
| E6 | Annullamento: ore e fascia tornano, nessun denaro si muove |
| E7 | Chi ha una serata d'impresa nel tratto non fa la serata personale |
| E8 | Chi non è al corrente non è nel pubblico |
| E9 | Chi non può permettersi il biglietto non è nel pubblico |
| E10 | Malati, in lutto e fuori casa sono esclusi come oggi |
| E11 | La serata vista paga solo i presenti secondo `npc_where`, una volta |
| E12 | Biglietto e mance vanno al conto dell'impresa, il giro al `BAR`, la quota del bar all'impresa |
| E13 | Conservazione del denaro: somma dei conti invariata, a parte `OUTSIDE`, in ogni combinazione (organizzatore sì/no, biglietto sì/no, presente/assente) |
| E14 | `spent` del bilancio familiare cresce del biglietto; tetto annuale rispettato |
| E15 | Serata senza pubblico: incasso 0, nessun denaro inventato, `evenings_in` 0 |
| E16 | `evenings_in` > 0 evita la chiusura per `no_clients` |
| E17 | Salvataggio e caricamento con una serata prenotata: identici |
| E18 | Una serata chiusa `missed` sopravvive a salvataggio e caricamento (blocco B4b) |
| E19 | Migrazione da v3 a v4: imprese, prenotazioni e registro identici byte per byte, aggiunto solo `evenings` vuoto, `work.v` 4; seconda migrazione nulla; un salvataggio con `enterprise.v` 4 viene rifiutato con `ENTERPRISE_VERSION` 3; con i servizi spenti `enterprise.v` invariato; la copia `pre-serate` nasce una volta e non viene sovrascritta |
| E20 | Due serate d'impresa nella stessa data e una persona idonea per entrambe: è nel pubblico di una sola, la prima per id; non entra nella serata personale della stessa data |
| E21 | Prezzo del biglietto: uguale a `round(tips.like × cpi / 10) × 10`, invariato fra prenotazione e serata, uguale dopo salvataggio e caricamento |
| E22 | Ordine: una lezione già prenotata nella fascia 19-23 non viene mai spostata né annullata da una serata; la serata va in un'altra sera o non si propone |
| E23 | Al corrente: la famiglia di chi ha un legame diretto è al corrente; un amico di quella famiglia, senza legami propri e senza passaggio nel luogo, non lo è |
| E24 | Dipendente performer: riceve solo il salario esistente, nessuna riga di compenso per la serata, nessuna quota degli utili |
| E25 | Una persona già nel pubblico di una serata d'impresa non viene scelta per la serata personale della stessa data, nemmeno se `drop_in` la sceglierebbe; senza serate d'impresa la serata personale ha lo stesso pubblico di oggi |
| E26 | Il prezzo non cambia se il CPI cambia fra prenotazione e serata; nessun tiro casuale nel prezzo |
| E27 | Chi non supera il controllo del bilancio non è nel pubblico e non ha righe di pagamento |
| E28 | Data passata senza esecuzione: `missed`, ore restituite, nessun pagamento; idempotente: una seconda chiusura non restituisce di nuovo le ore; una serata con data futura, o del giorno corrente non ancora eseguita, resta prenotata e non diventa `missed` (blocco B2, decisione dell'11 dicembre 2026) |

### Simulazioni

- 4 paesi, 104 e 260 giorni, servizi spenti e accesi;
- impronte con i servizi spenti identiche a quelle attuali (`9a0d8e12c541`, `3c2223d6444e`, `60cdc969b4a5`, `83181ce6a52c`);
- tempi in esecuzione sequenziale.

### Criteri di accettazione del passo 5

1. Suite completa verde; prove A, B e C invariate; test di D-175 e D-176 invariati.
2. Impronte con i servizi spenti identiche, mance e giri al bar compresi.
3. 0 denaro creato o perso, a parte i flussi `OUTSIDE` dei turisti già esistenti.
4. Nessuna persona con due serate nello stesso giorno; nessuna serata e lezione sovrapposte.
5. Nessun performer prenotato oltre il suo `total_room`.
6. Nessun pubblico senza conoscenza della serata o oltre il bilancio familiare.
7. 0 problemi fra salvataggio e caricamento a 260 giorni.
8. Le misure (serate proposte, pubblico, incassi, cicli fermati per soldi) sono riportate, non giudicate a priori.

Senza il segnale di domanda, rimandato, nel gioco vero le serate d'impresa saranno probabilmente 0 (fatto 2) [D]. È un esito accettato (decisione 5), non un errore. I blocchi 1-4 si verificano quindi con i test e con il paese di prova, dove ci sono imprese con `entertain` (prova B).

**Misure del bilancio da riportare:** quelle della sezione 3.6.

## 6. Test diretto della migrazione da v2 a v3 (blocco 0)

> **Nota di rimando (A4, approvata l'11 dicembre 2026).** Il testo di questa sezione è superato dal piano tecnico, sezione 2.4. I test effettivi sono quelli nel repository (`tests/unit/test_services.gd`). Il testo qui sotto resta invariato per tracciabilità.

Testo proposto per `tests/unit/test_services.gd`. Gli helper `_state()`, `reg`, `caps` e `town` vanno presi da quelli del file. Non è stato aggiunto al repository.

```gdscript
## The work state without the keys the migration may add or change.
func _kept(s: Dictionary) -> String:
	var c := s.duplicate(true)
	c.erase("v")
	c.erase("hours")
	return JSON.stringify(c, "", true)


## A save of D-181a (work.v 2, no register) moves to version 3 with an
## empty register at the first week; everything else stays exactly as it was.
func test_v2_save_moves_to_v3_with_empty_register() -> void:
	Hours.off = false
	var s := _state()
	s["v"] = 2
	s.erase("hours")
	var before := _kept(s)
	Services.migrate_only_for_test(s)  # see the note: the migration alone, not a whole week
	assert_eq(int(s["v"]), 3, "versione 3")
	assert_true(s.has("hours"), "registro creato")
	for wk: Dictionary in s["hours"]["weeks"].values():
		assert_eq((wk["books"] as Dictionary).size(), 0, "nessuna prenotazione inventata")
		assert_eq((wk["load"] as Dictionary).size(), 0, "nessun carico scritto")
	assert_eq(_kept(s), before, "tutto il resto identico, imprese comprese")
	var again: Dictionary = JSON.parse_string(JSON.stringify(s))
	var once := JSON.stringify(again, "", true)
	Services.migrate_only_for_test(again)
	assert_eq(JSON.stringify(again, "", true), once, "una seconda conversione non cambia niente")


## Services off: no register, no version change, no new field.
func test_v2_save_with_services_off_gets_nothing_new() -> void:
	Hours.off = true
	var s := _state()
	s["v"] = 2
	s.erase("hours")
	var before := JSON.stringify(s, "", true)
	Services.week(reg, s, caps, town)
	Hours.off = false
	assert_false(s.has("hours"), "nessun registro")
	assert_eq(int(s["v"]), 2, "versione invariata")
	var keys_before: Array = (JSON.parse_string(before) as Dictionary).keys()
	var keys_after: Array = s.keys()
	keys_before.sort()
	keys_after.sort()
	assert_eq(keys_after, keys_before, "nessun campo nuovo")
```

**Nota tecnica.** Oggi la migrazione non è una funzione a sé: sta dentro `Services.week` (`services.gd:78-80`). Lì, nella stessa chiamata, vengono anche `Lessons.settle`, `Hours.advance` e la settimana delle imprese, che cambiano legittimamente le imprese. Ci sono due modi per confrontare le imprese "byte per byte":

- **(a) approvata:** estrarre le tre righe di migrazione in una funzione `Services.migrate(s)`, chiamata da `week` nello stesso punto. Il test la chiama al posto di `migrate_only_for_test`. Condizioni vincolanti:
  1. è idempotente;
  2. è chiamata nello stesso punto del flusso attuale, senza cambiare l'ordine delle operazioni;
  3. modifica solo `v` e `hours`, mai imprese, denaro, personale o ordini;
  4. con `enterprise.services` spento non viene chiamata;
  5. impronte e risultati economici precedenti restano identici;
- **(b)** lasciare il codice com'è e usare uno stato senza imprese aperte, in cui la settimana non scrive niente. Questo però non verifica la conservazione delle imprese.

Il secondo test usa `Services.week` intero perché con i servizi spenti (`Hours.off`) la migrazione è saltata, e la settimana delle imprese non deve creare `hours` né cambiare `v`. Se nello stato ci sono imprese aperte, la settimana può comunque cambiarle: il test confronta quindi solo l'insieme dei campi, non i valori.

## 7. Decisioni del committente (revisione 2)

| # | Decisione | Esito | Dove |
|---|---|---|---|
| 1 | Serate d'impresa alle 19:00 per 90 minuti, serate personali alle 18:30 | Approvata | Fatto 1, sezione 3.2 |
| 2 | Solo titolare, socio, dipendente; il dipendente con il suo salario, senza compenso per serata | Approvata | Sezione 3.1, test E24 |
| 3 | Al corrente: tre criteri, propagazione familiare di un solo livello | Approvata con precisazione | Sezione 3.4, test E23 |
| 4 | Protezione della prossima lezione | Non implementata, solo misurata | Sezione 3.6 |
| 5 | Domanda di svago | Rimandata a un blocco autonomo | Sezioni 3.1 e 4 |
| 6 | `work.v` 4 anticipata | Approvata, migrazione conservativa | Sezione 3.7, test E19 |

## 8. Punti chiusi nella revisione 3

| Punto | Decisione |
|---|---|
| Prezzo del biglietto | Formula D-175 (prezzo di riferimento derivato dalla mancia), calcolata e salvata alla prenotazione, mai ricalcolata, senza tiro casuale (sezione 3.5; test E21, E26, E27) |
| Migrazione separata | `Services.migrate(s)` approvata, con le cinque condizioni (sezione 6) |
| Serate personali non viste | Comportamento precedente conservato. Il vincolo nuovo vale solo così: al massimo una serata d'impresa al giorno per spettatore; esclusione dalle serate d'impresa successive e dalla personale della stessa data (sezione 3.4; test E20, E25) |
| Domanda di svago | Rimandata |
| Protezione della prossima lezione | Solo misurata |
| Registro v4 | Confermato |
