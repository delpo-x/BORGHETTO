# Fase 2, P1: domanda di prodotti

Piano da approvare prima di scrivere codice. Tutto resta dietro l'interruttore `enterprise.services`, spento. Il nucleo già provato (mansioni, ordini, conservazione del denaro, prove A, B e C) non cambia: P1 si aggiunge accanto.

## 1. Cosa esiste già e si riusa

| Sistema | Dove | Cosa dà a P1 |
|---|---|---|
| Mansione `make`, banco, materiali | `capabilities.json`, `orders.gd` | La produzione, con ore, attrezzi e materiali pagati alla ferramenta o fuori |
| Pezzi dell'impresa | `stock.gd` (`pieces`, proprietà, custodia) | Il magazzino: un prodotto fatto è un pezzo dell'impresa finché non è venduto |
| Cose delle famiglie e usura | `wear.json`, `estate["wear"]` | Cosa una famiglia possiede già e quanto è vecchio |
| Gusti personali, prezzo massimo | `art.gd`: `taste`, `would_pay` | La stessa formula, già usata per i quadri: gusto fisso per persona, fama dell'autore, quanti ne ha già, soldi in casa |
| Tratti, età, sogni | persone, `goals` | Curiosità, impulsività, prudenza, fase della vita |
| Spesa libera delle famiglie | `villager_money.gd` (`other_share`, `wealth_share`) | Il bilancio da cui escono gli acquisti: nessun soldo in più |
| Forbice di Marshall | `market.gd` | Il modo in cui un'impresa muove i suoi prezzi |
| Fondatore e scelta di carriera | `founder.gd`, `career.gd` | Chi apre un'impresa che produce |

## 2. Come è fatto un prodotto

Non c'è un elenco di prodotti. Esiste un elenco di **dimensioni**, in un file di dati (`products.json`), e ogni prodotto è una combinazione inventata da chi lo fa:

- **funzione**: sostituisce una cosa di casa (una sedia, un letto), fa esercitare un'abilità (come gli oggetti di D-171), si mangia, oppure decora;
- **materiale**: dai materiali di `wear.json` (legno, tessuto, metallo, elettrico) più quelli alimentari; decide il costo e la durata;
- **lavorazione**: ore e abilità usate; danno la qualità, da 1 a 100, con un po' di fortuna come per i quadri;
- **stile** o **gusto**: preso dagli stili e dai generi già presenti per l'arte e il cibo; decide a chi piace;
- **misura** e **durata**: ingombro (serve il furgone o no), quanto dura, se deperisce e in quante settimane;
- **per chi**: adulti, famiglie con bambini, anziani. Niente prodotti per minori legati ad alcol, fumo o simili.

Il nome deriva dalle dimensioni, come oggi deriva dalle mansioni: «Sedia di legno, rustica, robusta». Due prodotti con lo stesso nome base differiscono davvero, perché cambiano costo, qualità, durata, ingombro e destinatari.

Un'impresa inventa un prodotto partendo dalle abilità della persona (come `founder.gd` fa con i servizi). Poi lo varia: se un prodotto non vende cambia stile o materiale, se vende ne prova uno simile. Così compaiono prodotti che nessuno ha scritto.

## 3. Domanda

**Reattiva:** quando una cosa si rompe, il cliente confronta già la riparazione dell'artigiano, la riparazione dell'impresa, l'usato e il nuovo da fuori. Si aggiunge il nuovo fatto in paese.

**Propositiva:** una volta a settimana ogni famiglia può guardarsi intorno. Lo fa più spesso chi ha soldi oltre la riserva, chi è curioso o impulsivo, e chi ha visto qualcosa: in casa di un amico, nella vetrina dell'impresa, dal racconto di un conoscente. Per ogni prodotto che conosce calcola quanto lo vorrebbe:

- gusto della persona per stile e materiale (stessa funzione dei quadri);
- qualità e fama di chi lo fa;
- utilità: ne ha già uno simile? Quanto è vecchio il suo?
- età e fase della vita (una culla a chi aspetta un figlio, un tavolo grande a una famiglia numerosa);
- alternative: lo stesso tipo di oggetto da altre imprese o da fuori.

Ne esce un prezzo massimo. Se il prezzo chiesto è più basso, compra quello che conviene di più. Altrimenti non compra e il motivo resta registrato: troppo caro, non gli piace, ne ha già uno, non lo conosce.

## 4. Produzione e magazzino

- **Su ordinazione:** come oggi. L'ordine parte quando il cliente accetta il preventivo; il cliente aspetta.
- **In anticipo:** l'impresa produce per il magazzino quando ha ore libere e i soldi per i materiali. Quanto produrre lo decide guardando le vendite delle ultime settimane, senza superare quanto può pagare.
- **Magazzino:** i pezzi finiti restano dell'impresa, con un limite di spazio (casa o locale). Il cibo deperisce: buttarlo è una perdita già pagata.
- **Prezzi:** ogni settimana il prezzo fa metà strada verso il punto in cui il magazzino si svuota al ritmo previsto, come la forbice di Marshall già usata nei negozi. Mai sotto il costo dei materiali, se non per svuotare il magazzino prima di ritirare il prodotto.
- **Ritiro:** un prodotto che non vende per otto settimane esce dall'assortimento. Le scorte si svendono o diventano usato.

## 5. Niente acquisti artificiali

- Ogni acquisto esce dal conto della famiglia e va all'impresa. Materiali e attrezzi vanno alla ferramenta o fuori.
- Il bilancio è la **spesa libera** che le famiglie hanno già in `villager_money.gd`. Quello che spendono in prodotti si toglie da quella spesa della settimana, non si aggiunge. Così il denaro che gira nel paese è lo stesso; cambia solo dove va.
- Nessuna quota di vendite, nessuna probabilità legata all'impresa, nessun aiuto alle imprese nuove. Un acquisto avviene solo se il prezzo massimo della persona supera il prezzo.
- Un test controlla che, con le imprese ma senza prodotti interessanti (gusto negativo o prezzo altissimo), nessuno compri.

## 6. Prove

Test automatici:

1. Due prodotti con lo stesso nome base hanno costi, qualità, durata e acquirenti diversi.
2. Nessuno compra sopra il proprio prezzo massimo o oltre la spesa libera.
3. Denaro, pezzi e materiali si conservano: produzione, vendita, deperimento, svendita, ritiro.
4. Un prodotto che non vende cala di prezzo, poi esce; uno che va a ruba sale.
5. Il magazzino non supera lo spazio; il cibo scaduto sparisce e conta come perdita.
6. Senza cataloghi il risultato è lo stesso (prova C).
7. Il motore non nomina mestieri né prodotti (il test esistente si estende ai file nuovi).
8. Salva e carica in ogni stato, compresi magazzino e prodotti ritirati.

Simulazioni:

- **Paese di prova, cinque anni, tre semi**, con e senza prodotti: imprese aperte e chiuse, durata, utili e cassa, artigiani, concorrenza, clienti, prodotti nati, venduti e ritirati, quanti ne nascono senza che nessuno li abbia previsti.
- **Gioco vero, due anni, quattro paesi accesi e quattro spenti.** Il risveglio si confronta su media, mediana e 90° percentile.

## 7. Compatibilità con D-179

- Con l'interruttore spento nessun file nuovo viene chiamato. Il salvataggio resta identico, e il controllo dell'impronta lo verifica sugli stessi semi di P0.
- Con l'interruttore acceso i prodotti stanno nel registro di fase 2 (`enterprise["work"]`), alla versione 3, con la stessa copia di sicurezza prima del primo salvataggio.
- La spesa libera spostata verso i prodotti si misura: i soldi medi delle famiglie devono restare entro il 10% di D-179 e i negozi esistenti non devono chiudere per questo senza una causa leggibile.

## 8. Fuori da P1

Lezioni e svago legati agli abitanti veri (P2), debiti e insolvenza (P3), la nuova prova di cinque anni completa (P4).

## 9. Integrazioni richieste all'approvazione (9 dicembre 2026)

Approvato con queste aggiunte, che fanno parte della specifica.

**A. Desiderio, scoperta, valutazione, acquisto.** Sono quattro passi distinti.
1. **Interesse.** Una persona sviluppa un interesse per una funzione: una cosa di casa vecchia o rotta, un'abilità che pratica, una fase della vita, un gusto forte. L'interesse resta salvato con lei e svanisce se non trova niente.
2. **Scoperta.** Senza interesse si può comunque scoprire un prodotto: in vetrina, in casa di qualcuno che lo possiede, dal racconto di un conoscente. La curiosità rende la scoperta più probabile, non l'acquisto.
3. **Valutazione.** Si calcola il prezzo massimo, confrontando il prodotto con le alternative.
4. **Acquisto.** Avviene solo se il prezzo massimo supera il prezzo e il bilancio lo permette.

**B. Bilancio della famiglia.** Ogni settimana una famiglia può spendere in prodotti al massimo una parte della sua spesa libera (`products.json`, `max_share`), e mai il denaro sotto la riserva. Inoltre, in un anno, non più di una quota del denaro che eccede la riserva. Il resto rimane per le altre spese e per gli imprevisti.

**C. Invenduto.** Un prodotto fuori assortimento passa per stati registrati:
- **ritirato**: l'impresa non lo propone più e non ne produce altri;
- **in magazzino**: i pezzi rimasti hanno ancora il loro valore (il costo pagato) nei conti dell'impresa;
- **in liquidazione**: si vende a prezzo calante, fino al costo dei materiali e poi sotto;
- **smaltito**: dopo un tempo fissato, o quando deperisce, il pezzo si butta.

Ogni passaggio resta nel libro dell'impresa con il valore perso. Niente sparisce senza una riga.

**D. Prezzi.** Il prezzo cambia una volta a settimana, di una frazione della distanza dall'obiettivo, e mai oltre un limite (`price_step_max`, per esempio 10%). Quando la direzione si inverte, la variazione si dimezza, così il prezzo non oscilla di continuo. Il prezzo non scende sotto il costo dei materiali più un margine minimo, tranne in liquidazione. È un limite che si può verificare, non una garanzia di guadagno: un'impresa può comunque sbagliare.

**E. Prodotti salvati.** Una volta creato, un prodotto è una definizione con un identificativo che non si riusa, salvata nel registro come i servizi. Contiene nome, dimensioni, materiali, lavorazioni, qualità, costo, autore e data. Ogni pezzo prodotto ha qualità e costo propri. Ogni vendita, ritiro e smaltimento ha una riga nella storia del prodotto. Al caricamento non si rigenera niente.

**Settimana.** «Una volta a settimana» vuol dire una volta per ogni settimana del paese. Oggi una giornata giocata vale `time.days_per_played_day` giorni (7 di default), e la domanda si aggiorna nello stesso passo delle imprese a ordini, una volta per giornata giocata. Le probabilità e i bilanci si moltiplicano per le settimane passate (`port.weeks()`), con un tetto, così cambiando il rapporto la domanda resta la stessa per settimana di paese.

**Test minimi.** Oltre a quelli del §6:

| Caso | Atteso |
|---|---|
| Famiglia interessata, prodotto accessibile | Può comprare |
| Famiglia non interessata | Non compra |
| Prezzo oltre la disponibilità | Non compra |
| Famiglia sotto la riserva | Nessun acquisto non necessario |
| Prodotto senza clienti | Nessuna domanda creata |
| Prodotto deperibile | Perdita registrata |
| Prodotto fuori assortimento | Scorte nei quattro stati |
| Acquisto | Denaro spostato, non creato |
| Salva e carica | Identico, prodotti compresi |
| Interruttore spento | Salvataggio identico a D-179 sugli stessi semi |

**Specifica congelata il 9 dicembre 2026.** Le modifiche successive si discutono prima.
