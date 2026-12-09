# Fase 2, P1: analisi economica

Analisi osservativa dopo il commit 77dbd4b, senza modifiche al codice del gioco. Fonti:
- tre semi di cinque anni nel paese di prova, rifatti con uno script di raccolta che registra pezzo per pezzo e impresa per impresa;
- i salvataggi dei quattro paesi veri dopo due anni, in tre versioni (tutto spento; servizi senza prodotti; servizi con prodotti);
- `FASE_2_RAPPORTO.md`.

## In breve

- **La domanda è vera.** Gli acquisti nascono da interesse, scoperta e prezzo. I prodotti mai venduti avevano avuto una possibilità reale: li conoscevano da 13 a 47 famiglie su 60.
- **Le imprese che producono non stanno in piedi.** Nel paese di prova tutte chiudono, quasi tutte in perdita, con una durata mediana di 7-9 settimane. Due cause sono strutturali: il prezzo non copre il lavoro, e la regola di chiusura è quella dei servizi.
- **I soldi in più delle famiglie non vengono da P1.** Vengono dai servizi di D-180. L'effetto dei prodotti sulle famiglie è −1.321 € su quattro paesi, cioè nullo.
- **Concorrenza:** in un seme su tre il falegname del paese perde un terzo dei guadagni. Nel gioco vero i negozi esistenti non perdono niente per colpa dei prodotti.

## Domanda

| | Seme 1 | Seme 2 | Seme 3 |
|---|---|---|---|
| Prodotti nati | 25 | 23 | 23 |
| Mai venduti | 10 | 9 | 6 |
| Famiglie che conoscevano un prodotto mai venduto | 13-37 | 17-39 | 16-47 |
| Famiglie che conoscevano un prodotto venduto (mediana) | 29 | 31 | 28 |

Il cibo vende più pezzi (da 144 a 731 per seme), ma incassa poco. Giochi e mobili incassano di più per pezzo. Nel gioco vero quasi tutto è giochi per bambini: 20 prodotti su 24. Un mobile entra nella domanda solo quando quello di casa supera il 70% di usura, quindi lì la domanda è rara.

Chi compra, per quinto di ricchezza iniziale (somma dei tre semi):

| Quinto | Acquisti | Famiglie che hanno comprato |
|---|---|---|
| 1 (più povere) | 273 € | 2 su 36 |
| 2 | 1.592 € | 19 su 36 |
| 3 | 4.432 € | 30 su 36 |
| 4 | 5.583 € | 32 su 36 |
| 5 | 4.309 € | 35 su 36 |

Il quinto più povero resta quasi sempre sotto la riserva e non compra niente. È l'effetto voluto dell'integrazione B. I motivi di mancato acquisto più frequenti sono «sotto la riserva», «troppo caro» e «niente che gli interessi»: la persona conosce il prodotto, ma non ha un interesse che corrisponda.

## Magazzino

- I pezzi venduti escono dal magazzino dopo una settimana di mediana, al massimo dopo sette.
- I pezzi buttati sono più di un terzo: 271 su 705, 335 su 1.032, 114 su 297. Quasi tutto è cibo che scade dopo una settimana. L'impresa ne rifà uno ogni settimana anche quando non vende, perché nel primo mese tiene sempre almeno un pezzo in vetrina.
- Le perdite su scorte vanno da 520 a 616 € per seme, divise tra cibo scaduto e scorte buttate alla chiusura. Ogni perdita ha la sua riga.

## Prezzi e margini

| Esempio (paese di prova) | Materiali | Lavoro stimato | Prezzo medio di vendita | Valore di riferimento |
|---|---|---|---|---|
| Armadio di legno, sobrio, medio | 24 € | 31 € | 34 € | 300 € |
| Tavolo di legno, fantasioso, piccolo | 24 € | 27 € | 31 € | 160 € |
| Sedia di legno, rustico, medio | 12 € | 27 € | 44 € | 60 € |
| Oggetto decorativo di stoffa | 8 € | 24 € | 9 € | 60 € |
| Cibo fatto a mano | 3 € | 2 € | 4-6 € | 6 € |

Il margine sui soli materiali è positivo, dal 12 al 73%. Contando anche le ore di lavoro, però, la maggior parte dei prodotti vende in perdita: fino a −249% per l'oggetto decorativo.

Ci sono due cause, e sono nel motore:
1. Il prezzo di partenza parte dal costo, non dal valore che il prodotto ha per chi lo compra. Un armadio che nuovo costa 300 € esce a 43 €.
2. Il prezzo minimo protegge solo i materiali (+5%). Ogni settimana senza vendite il prezzo scende, e può restare per sempre sotto il costo del lavoro. Nel gioco vero è successo, per esempio, a un gioco che è passato da 21 a 8 €.

## Imprese

| | Seme 1 | Seme 2 | Seme 3 |
|---|---|---|---|
| Imprese produttrici aperte | 25 | 23 | 23 |
| Durata mediana | 7 sett | 7 sett | 9 sett |
| Ricavi | 1.356 € | 2.058 € | 1.304 € |
| Materiali | 3.451 € | 5.164 € | 2.805 € |
| In perdita | 25 su 25 | 20 su 23 | 22 su 23 |
| Chiuse per mancanza di clienti | 25 | 22 | 21 |

I ricavi sono contati sulle righe settimanali del libro, quindi manca l'ultima settimana di ogni impresa chiusa.

Circa metà delle imprese produttrici chiude dopo 7-8 settimane senza aver incassato niente. Il motivo è la regola dei servizi: «otto settimane senza clienti, si chiude». Un servizio riceve ordini da subito; un prodotto deve prima essere scoperto. Nel gioco vero, invece, le imprese vendono nelle prime settimane e chiudono dopo 8-39 settimane. Le famiglie con bambini che lo vogliono l'hanno comprato, e chi ha già un prodotto ne vuole meno un secondo: è saturazione, una causa plausibile.

Distinguo così:
- **Insostenibili per costruzione:** quelle che vendono sotto il costo del lavoro, e quelle del cibo che buttano un pezzo a settimana.
- **Chiuse troppo presto:** quelle chiuse a 7-8 settimane con 0 € di incassi; la regola non lascia il tempo di farsi conoscere.
- **Chiuse per domanda finita, plausibile:** quelle del gioco vero che vendono e poi si fermano.

## Da dove vengono i soldi in più delle famiglie

Differenze di saldo dopo due anni, sommate sui quattro paesi veri:

| Conto | Effetto dei servizi (D-180) | Effetto dei prodotti (P1) |
|---|---|---|
| Famiglie | +101.378 € | −1.321 € |
| Fuori paese | −112.899 € | −1.500 € |
| Comune | +11.859 € | +171 € |
| Banca | +10.180 € | +381 € |
| Negozi e locali | −5.770 € | +86 € |
| Imprese dei residenti | −5.091 € | +2.181 € |

Il denaro in più arriva dai servizi di D-180: le famiglie pagano il vicino invece di un artigiano di fuori, quindi esce meno denaro dal paese. I prodotti spostano pochi soldi e lasciano la distribuzione quasi uguale. Il totale si conserva in tutti e tre i casi.

## Verdetto su P1

**Funziona:**
- domanda senza quote;
- scoperta reale;
- bilancio familiare protetto;
- conti in ordine;
- salvataggi stabili;
- nessun danno ai negozi.

**Debole:**
- quasi solo giochi nel gioco vero;
- mobili rari;
- il quinto più povero escluso, come previsto.

**Da correggere prima di P2.** Sono tre interventi mirati, nessuno dei quali aggiunge domanda:
1. Il prezzo minimo deve coprire anche le ore di lavoro, non solo i materiali; sotto quel prezzo si vende solo in liquidazione. Il prezzo di partenza può guardare anche il valore per chi compra (il nuovo da fuori, la qualità), non solo il costo.
2. Il cibo si fa su prenotazione o in quantità legate alle vendite, non un pezzo a settimana quando nessuno compra.
3. Un'impresa che produce non chiude per «otto settimane senza clienti» finché ha cassa e magazzino. Chiude quando finisce i soldi o quando il titolare decide che non conviene. Questo tocca P3 (debiti e insolvenza): si può anticipare solo questa regola o aspettare P3.

Restano aperti, senza urgenza: desideri di sostituzione e di miglioramento per i mobili (non solo quando sono consumati) e una varietà di prodotti più ampia nel gioco vero.

## Esito

Il committente ha approvato tutti e tre gli interventi, il terzo come anticipo circoscritto di P3. Sono descritti in D-181a con i risultati delle nuove simulazioni.
