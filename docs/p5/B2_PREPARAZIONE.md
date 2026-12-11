# B2, preparazione: chi può davvero esibirsi

Data: 11 dicembre 2026. Revisione 3. Stato: **preparazione**. B2 non è autorizzato all'implementazione e nessun file di codice è stato modificato.

## Decisioni del committente (revisione 2)

| N. | Esito | Precisazione |
|---|---|---|
| D8, solo la musica | Approvata | `no_rule` per le altre abilità. L'impresa potrà svilupparle in futuro, con una decisione a parte |
| D9, lo strumento | Approvata | `p.art.id`; controllo di `obj_<id>` in `gear`, senza chiamare `_gear` e senza acquisti |
| D10, il livello | Approvata | `Art.playing` e `bar_min`, senza nuove soglie |
| D11, le condizioni | Approvata | Esclusioni coerenti con le serate personali |
| D12, `why_not` | Approvata | Funzione pura, motivi stabili, ordine deterministico. Test isolati e test integrati separati (sezione 3) |
| D13, l'esclusione | **Riformulata** | Solo nella giornata della serata d'impresa, non nella settimana, in qualsiasi ordine nascano le due serate (sezione 2, D13) |
| D14, il ricontrollo | Approvata | Ricontrollo all'evento; se la persona non è idonea, cancellazione, ore restituite, nessun pagamento |

## 0. Verifica della documentazione di B1

`b1/B1_RAPPORTO.md` contiene tutti i punti richiesti:

| Punto | Dove |
|---|---|
| Chiusura formale di B1 (11 dicembre 2026) | sezione 8 |
| Atomicità di `Hours.person` e `Hours.book` | sezione 7 |
| Motivazione della mutazione M7, equivalente | sezione 5 |
| 675 test su 675 | sezione 4 |
| 12 impronte su 12 | sezione 1 |

## 1. Audit: come il gioco rappresenta oggi l'arte

Le serate personali esistono già, in `artists.week`. Ogni requisito che B2 deve controllare ha quindi una rappresentazione nel codice.

| Tema | Rappresentazione attuale | Dove |
|---|---|---|
| Arte della persona | `p["art"]["id"]`: uno strumento di `art.json` `instruments` (guitar, violin, trumpet, accordion, drum, flute, keyboard) oppure `"painting"` | `artists.gd:76`; `art.json:36` |
| Livello | `Art.playing(skills, p, id)` = livello dello strumento × 0,65 + `music` × 0,25 + `creativity` × 0,1 | `art.gd:45`; `art.json:4` |
| Soglia | `bar_min` = 20, sia per i paesani sia per il giocatore | `art.json:15`; `artists.gd:87`; `art_desk.gd:129` |
| Attrezzo | `p["gear"]` contiene `"obj_" + id` (pennello per la pittura) | `artists.gd:81`, `_gear` alla riga 150 |
| Lutto | la chiave `p["mourning_until"]`, tolta da `lifecycle` a fine lutto | `artists.gd:81`; `lifecycle.gd:123` |
| Malattia | `w.quirk_today(p) == "sick"`: dipende dal giorno e dal seme, nessun caso | `artists.gd:81`; `world.gd:6958` |
| Età | `age >= 18` | `artists.gd:87` |
| Ricontrollo all'evento | la serata vista è in `estate["gig"]`; `_settle` chiude la serata non vista | `artists.gd:239`, `artists.gd:61` |

Le abilità dichiarate dall'impresa vengono da `founder.gd:35-36`. Un servizio «Intrattenimento» nasce per una qualsiasi abilità della lista `founding.entertain`: creativity, sport, culture, literature, stage, communication, music. `Evenings.skills()` di B1 restituisce proprio quella abilità.

### Tre fatti che pesano sulla proposta

1. **Solo la musica ha uno spettacolo nel gioco.** Gli strumenti, i generi, `playing`, `bar_min`, le mance e le reazioni riguardano solo la musica. Per sport, culture, literature, stage, communication e creativity non c'è un'esibizione, né una regola di livello o di attrezzo. Mappare queste abilità significherebbe inventare regole nuove.
2. **`_gear` non è un controllo: compra.** Se l'attrezzo manca, prova ad acquistarlo (`_buy`) e lo aggiunge a `gear`. Il filtro di B2 non deve chiamarlo. Deve leggere solo se `"obj_" + id` è in `p["gear"]`, senza effetti.
3. **La pittura non è un'esibizione.** Una persona con `art.id == "painting"` dipinge e vende quadri, ma non suona. Non può fare una serata.

## 2. Proposta tecnica per B2 (da decidere)

### D8: la mappatura delle abilità

| Abilità del servizio | Competenza effettiva richiesta | Proposta |
|---|---|---|
| `music` | `p.art.id` è uno strumento di `instruments`, quindi non `painting` | **Ammessa** |
| `creativity`, `sport`, `culture`, `literature`, `stage`, `communication` | Nessuna regola nel gioco | **Rifiutata**, con il motivo `no_rule`, finché una decisione a parte non definisce lo spettacolo |

Motivo: si applica il principio del committente («abilità dichiarata ≠ competenza effettiva») senza inventare strumenti né soglie. Conseguenza dichiarata: un'impresa di sport o di teatro non avrà serate in B2.

Alternativa scartata: trattare ogni abilità come una musica generica con `bar_min`. Sarebbe una regola nuova e senza dati.

### D9: lo strumento

Lo strumento non si sceglie: è `p.art.id`, cioè quello che la persona studia e possiede. Per l'idoneità serve `"obj_" + p.art.id` in `p["gear"]`, letto senza comprare. Il genere della serata resta quello di oggi (`_genre(p)`).

### D10: il livello

`Art.playing(skills, p, p.art.id) >= bar_min`, con la stessa funzione e la stessa soglia delle serate personali. Nessun nuovo coefficiente e nessuna soglia diversa per le imprese.

### D11: le condizioni personali

Le stesse esclusioni di `artists.week:81`: persona viva, maggiorenne, membro dell'impresa (già in B1), non in lutto (`mourning_until`), non malata oggi (`quirk_today == "sick"`), attrezzo presente.

### D12: la forma del filtro

Il filtro è una funzione pura in `evenings.gd`, che restituisce un motivo:

```
Evenings.why_not(p, skills, art_data, level, sick) -> String
```

- **Argomenti:**
  - `level` è già calcolato con `Art.playing`;
  - `sick` è già calcolato con `quirk_today`;
  - il modulo resta puro e testabile nel paese finto.
- **Risultato:** `""` se la persona può esibirsi, altrimenti il primo motivo, in quest'ordine: `dead`, `minor`, `no_rule`, `no_art`, `painter`, `no_gear`, `level`, `mourning`, `sick`.
- **Uso:**
  - `artists.gd` costruisce `ok = func(who, sk): return why_not(...) == ""` e lo passa a `Evenings.performers` di B1;
  - all'ora della serata richiama `why_not`;
  - se il motivo non è vuoto, chiude la serata con `Evenings.cancel`, cioè `cancelled`, ore restituite e nessun denaro (A11, E6b).

### D13: un performer con anche serate personali (riformulata nella revisione 2)

**Regola approvata:**
- se una persona ha una serata d'impresa `booked` in una giornata, non può avere una serata personale nella stessa giornata;
- negli altri giorni le serate personali restano possibili;
- le serate personali tra loro mantengono le regole di oggi;
- con `enterprise.services` spento il comportamento è identico a prima.

**Fatto del codice che serve alla regola.** `artists.week` decide le serate personali una volta, nel giorno in cui gira, `w.clock.day()`.
- La prima va in `estate["gig"]` con `"day": w.clock.day()` (`artists.gd:239`).
- Le altre, «non viste», sono eseguite subito con `desk.perform`, che usa `w.clock.total_minutes` (`art_desk.gd:180`). Anche loro avvengono quindi in quel giorno.

Applicazione: con i servizi accesi, prima di mettere una persona in `gigs`, `artists.week` controlla se ha una serata d'impresa `booked` con data `week + day == w.clock.day()`. Se ce l'ha, quel giorno non entra in `gigs`. Nessun altro giorno è toccato.

**I due ordini possibili (revisione 3).** La sovrapposizione va impedita in qualsiasi ordine nascano le due serate.

Fatti:
- in B2 l'unico punto che prenota serate d'impresa è `artists.week`; nessun altro file chiama `Evenings.book`;
- le serate personali nascono solo in `artists.week` e solo per il giorno in cui gira, mai per giorni futuri;
- `Evenings.propose` (B1) non propone mai un giorno passato.

Uno stesso giorno può quindi avere entrambe le serate solo dentro una singola esecuzione di `artists.week`, quando la prenotazione d'impresa cade proprio su oggi. In un'esecuzione successiva i giorni delle serate personali precedenti sono già passati, e non possono essere prenotati.

Regola nell'esecuzione di `artists.week`:
1. **La serata d'impresa è già `booked` per oggi:** la persona non entra in `gigs` (il caso di prima).
2. **La serata personale è già assegnata per oggi:** una prenotazione d'impresa di quella persona per oggi non viene confermata. Il controllo sta nel chiamante, come previsto da D7: `artists.week` sceglie il giorno di `at` e non passa a `Evenings.book` il giorno di oggi per chi ha già una serata personale oggi. L'elenco di chi ha suonato oggi è locale all'esecuzione, perché basta lì, e non si salva niente. `evenings.gd` di B1 non cambia.
3. **La serata d'impresa è `cancelled`:** non blocca la giornata. Il controllo guarda solo le prenotazioni `booked`.
4. **Gli altri giorni:** nessun effetto.

L'ordine di lavoro dentro `artists.week` diventa: prenotazioni d'impresa, poi scelta delle serate personali con la regola 1. La regola 2 protegge comunque, anche se l'ordine venisse invertito in futuro.

**Serata d'impresa annullata.** Se la serata è `cancelled` prima del passaggio di `artists.week`, non blocca niente e la serata personale torna possibile. Se è annullata dopo, la serata personale di quel giorno non c'è stata. In nessun caso ci sono due incassi: la serata d'impresa non paga niente in B2 (gli incassi sono in B3) e una serata `cancelled` non paga mai.

### D14: il ricontrollo e gli imprevisti

| Momento | Controllo | Esito se fallisce |
|---|---|---|
| Proposta e prenotazione | `why_not` tramite `ok` | nessuna prenotazione |
| Ora della serata | `why_not`, più la presenza secondo `npc_where` (piano 3.2) | `cancelled` con `Evenings.cancel`, con il motivo scritto nel log |
| Settimana finita con la serata ancora `booked` | `Evenings.settle` | `missed` (A11, E28) |

## 3. Piano dei test (revisione 2)

### 3a. `why_not` isolata: tutti i motivi, uno per caso

La funzione è chiamata direttamente, con una persona costruita per ogni caso. Ogni motivo dell'ordine `dead`, `minor`, `no_rule`, `no_art`, `painter`, `no_gear`, `level`, `mourning`, `sick` è verificato da solo. È verificato anche l'ordine: per una persona con due difetti si ottiene il primo.

### 3b. Filtro integrato: solo i motivi raggiungibili

`Evenings.performers` di B1 scarta i morti e i minorenni (`_person_ok`) prima di chiamare `ok`, e restituisce `[]` se l'impresa non offre spettacolo. `dead` e `minor` quindi non sono raggiungibili attraverso `performers`, e nei test integrati non vengono dichiarati coperti. Da lì si coprono: `no_rule`, `no_art`, `painter`, `no_gear`, `level`, `mourning` e `sick`.

Nel ricontrollo all'ora della serata `why_not` è chiamata direttamente. Lì sono raggiungibili anche `dead`, perché la persona è morta dopo la prenotazione. `minor` non lo è, perché l'età non diminuisce.

### 3c. Casi

| Test | Caso | Atteso |
|---|---|---|
| E7a | Musicista con chitarra, `obj_guitar` e `playing` ≥ 20 | `""`, accettato |
| E7b | Membro senza `art`, oppure pittore | `no_art` oppure `painter` |
| E7c | Chitarrista con `playing` < 20 | `level` |
| E7d | Chitarrista qualificato senza `obj_guitar` | `no_gear`, e `gear` resta invariato (nessun acquisto) |
| E10 | In lutto oppure malato oggi | `mourning` oppure `sick` |
| E7e | Servizio con un'abilità diversa da `music` (per esempio `stage`) | `no_rule` per tutti i membri |
| E6b | Qualificato alla prenotazione, malato all'ora della serata | `cancelled`, ore e fascia restituite, nessun denaro |
| E7f | Ogni motivo, uno per caso | motivo preciso, in ordine fisso |
| E7g | Impresa creata da `founder.gd`, cioè un servizio generato | `Evenings.skills` dà `["music"]`, il filtro funziona senza dati scritti a mano |
| E7h | Serata d'impresa `booked` lunedì, `artists.week` che gira lunedì | Nessuna serata personale lunedì |
| E7i | La stessa persona, `artists.week` che gira martedì | Serata personale ancora possibile |
| E7j | Persona senza serate d'impresa | `gigs` identico a quello di oggi |
| E7k | Serata d'impresa `cancelled` prima del giorno | Non blocca; nessun doppio pagamento |
| E7l | Servizi spenti | Serate personali identiche a prima |
| E7m | Serata personale già assegnata oggi, poi tentativo di prenotare la serata d'impresa oggi | Prenotazione per oggi non confermata, nessuna scrittura; un altro giorno della settimana resta prenotabile |
| E7n | Serata d'impresa `booked` oggi, poi annullata, poi `artists.week` | La serata personale di oggi è di nuovo possibile |
| Invarianza | `test_art.gd` identico; impronte spente identiche; impronte accese identiche al riferimento B4a | nessuna modifica alle serate personali |

Restano come previsto dal piano: E8, E9, E11, E20, E23, E25 (pubblico, mance, legami) ed E28 (`settle`).

## 4. Decisioni

D8–D12 e D14 sono approvate. D13 è riformulata: l'esclusione vale solo per la stessa giornata. Le decisioni sono nella tabella iniziale.

## 5. Confini

Autorizzati: preparazione, audit, proposta e piano dei test. Non autorizzati: implementazione di B2, modifiche al codice, commit, merge e pubblicazione.
