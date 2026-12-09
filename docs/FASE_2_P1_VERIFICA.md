# Fase 2, P1: verifica economica di D-181a

Questa verifica è solo osservativa: il codice del gioco non è stato toccato. Confronta i tre semi di cinque anni del paese di prova prima delle correzioni (D-181, commit 77dbd4b) e dopo (D-181a, commit 6ac740b). Domanda, prezzi, categorie e probabilità sono rimasti come sono. Nel conto entrano anche le imprese chiuse. Servizi (D-180) e produttori (P1) sono contati a parte.

Come si legge:
- **utile di cassa:** vendite meno materiali, attrezzi e paghe. Recupera il capitale chi ha un utile di cassa di almeno zero, perché alla chiusura la cassa che resta torna ai soci.
- **utile dopo il lavoro:** l'utile di cassa meno le ore dei titolari, pagate al valore orario del mestiere.
- Due limiti della misura. Alle imprese chiuse manca l'ultima settimana del libro, e pesa poco. Il valore del lavoro dei titolari è una stima: ore registrate per il valore orario del mestiere, non un costo pagato davvero.

## Produttori, prima e dopo

| | D-181 (semi 1 / 2 / 3) | D-181a (semi 1 / 2 / 3) |
|---|---|---|
| Imprese aperte nei cinque anni | 25 / 23 / 23 | 15 / 19 / 17 |
| Utile di cassa mediano | −30 / −24 / −31 € | −38 / −37 / −45 € |
| Imprese con utile di cassa | 0 / 1 / 1 | 5 / 6 / 5 |
| Somma degli utili di cassa | −2.095 / −3.106 / −1.500 € | +59 / +75 / −104 € |
| Recuperano il capitale | 0% / 13% / 4% | 33% / 32% / 29% |
| Utile dopo il lavoro: imprese positive | 0 / 0 / 0 | 1 / 2 / 3 |
| Durata mediana | 7 / 7 / 9 settimane | 25 / 25 / 25 settimane |

L'utile mediano resta negativo, di qualche decina di euro. A cambiare sono le code: prima perdevano quasi tutte; ora un terzo chiude in attivo o resta aperta in attivo, e nel complesso i produttori vanno in pari. La perdita più grande è la merce buttata alla chiusura (300-400 € per seme), soprattutto mobili fatti in un pezzo solo e mai venduti. Il lavoro dei titolari è pagato per intero solo da 1-3 imprese per seme.

## Sopravvivenza

Imprese attive alla fine dell'anno, sul totale di quelle aperte fino a quel momento:

| | Anno 1 | Anno 3 | Anno 5 |
|---|---|---|---|
| D-181, seme 1 / 2 / 3 | 0/3, 2/9, 0/4 | 3/17, 3/18, 0/14 | 0/25, 1/23, 2/23 |
| D-181a, seme 1 / 2 / 3 | 3/3, 6/9, 1/4 | 6/11, 5/17, 3/12 | 5/15, 4/19, 4/17 |

## Liquidità

Delle 13 imprese aperte alla fine, nessuna è a rischio: la cassa copre sempre più di quattro settimane di spese, e tutte hanno un utile di cassa positivo (da 3 a 443 €). Prima delle correzioni una delle tre imprese rimaste aperte aveva la cassa negativa.

## Vendite per categoria

| | Seme 1 | Seme 2 | Seme 3 |
|---|---|---|---|
| Sedie | 42 pezzi, 1.552 €, 47% | 25 pezzi, 1.032 €, 35% | 21 pezzi, 927 €, 36% |
| Cibo | 243 pezzi, 1.294 €, 39% | 139 pezzi, 760 €, 26% | 152 pezzi, 829 €, 33% |
| Giochi | 16 pezzi, 368 €, 11% | 26 pezzi, 674 €, 23% | 23 pezzi, 529 €, 21% |
| Decorazioni | 2 pezzi, 74 €, 2% | 12 pezzi, 453 €, 16% | 5 pezzi, 202 €, 8% |
| Tavoli | — | — | 1 pezzo, 53 €, 2% |
| Armadi | — | — | — |
| **Totale** | **303 pezzi, 3.289 €** | **202 pezzi, 2.918 €** | **202 pezzi, 2.541 €** |

Prima armadi e tavoli facevano dal 19 al 40% dell'incasso, perché si vendevano a un decimo del loro valore. Con il prezzo che copre il lavoro non li compra quasi nessuno: è l'effetto atteso, e non va corretto. Il valore totale venduto cambia di poco (da −27% a +17% per seme). Il cibo si vende di più perché viene fatto su ordinazione.

## Concentrazione

Ogni seme ha da 13 a 17 venditori. Il primo prende dal 20 al 33% dell'incasso, i primi tre dal 44 al 56%, con un indice di Herfindahl tra 1.000 e 1.600. Il mercato è poco concentrato. Prima, in un seme, il primo venditore prendeva il 40% e l'indice era a 2.332.

## Servizi (D-180), per controllo

I servizi sono gli stessi di prima. In ogni seme:
- recuperano il capitale dal 98 al 99% delle imprese;
- l'utile di cassa complessivo va da 37.000 a 50.500 €;
- restano aperte alla fine dalle 9 alle 14 imprese, nessuna a rischio.

La loro regola di chiusura non è cambiata.

## Verdetto

**P1 chiusa con riserve.**

**Tiene:**
- prezzi onesti;
- cibo senza spreco strutturale;
- chiusure per cause economiche reali;
- un terzo dei produttori che recupera il capitale;
- nessuna impresa aperta senza liquidità;
- mercato non concentrato;
- nessuna domanda aggiunta;
- servizi invariati.

**Riserve da seguire nelle prossime simulazioni, senza correggerle ora:**
1. Il produttore tipico perde ancora qualche decina di euro, e il lavoro dei titolari è ripagato per intero solo da poche imprese.
2. La perdita maggiore è la merce invenduta smaltita alla chiusura. Il prototipo di un mobile costa e poi si butta. Se in P2 o P3 nascerà un mercato dell'usato o la vendita a fine attività, questa perdita si ridurrà da sola.
3. Le vendite si concentrano su sedie e cibo. È la domanda reale del paese di prova; nei paesi veri va ricontrollata con la stessa misura.

## Verifica aggiuntiva: distribuzione delle vendite nei paesi reali

Anche questa verifica è solo osservativa. Usa i salvataggi dei quattro paesi veri dopo due anni con D-181a, la stessa prova che aveva dato zero problemi tra salvataggio e caricamento, e la classificazione per categoria usata per i tre semi.

| Paese | Prodotti nati | Pezzi venduti | Incasso | Vendite per categoria | Venditori | Quota del primo |
|---|---|---|---|---|---|---|
| 1 | 6 | 87 | 1.555 € | giochi 83%, cibo 17% | 5 | 27% |
| 2 | 13 | 150 | 5.055 € | sedie 54%, giochi 39%, cibo 7% | 10 | 54% |
| 3 | 8 | 31 | 812 € | giochi 100% | 4 | 46% |
| 4 | 5 | 47 | 1.179 € | giochi 100% | 4 | 36% |
| **Totale** | 32 | 315 | 8.601 € | giochi 61%, sedie 32%, cibo 7% | | |

**Confronto con i semi.** Nel paese di prova i prodotti nati sono stati 51-88 per seme, con 13-17 venditori. Le vendite si dividevano tra sedie (35-47%), cibo (26-39%), giochi (11-23%) e decorazioni (2-16%), e il primo venditore prendeva il 20-33%. Nei paesi veri i prodotti sono meno, le categorie due o tre e i venditori da quattro a dieci.

**Causa.** Un prodotto nasce dalle abilità di chi lo fa. Nei paesi veri i residenti che aprono un'attività di produzione sanno soprattutto fare giochi:
- nei paesi 3 e 4 tutti i prodotti nati sono giochi;
- c'è un falegname solo nel paese 2, e solo lì si vendono sedie;
- nessuno ha fatto decorazioni, tavoli o armadi.

Il limite sta nell'offerta, non nella domanda. I motivi di mancato acquisto più frequenti restano «sotto la riserva», «troppo caro» e «niente che gli interessi».

**Concentrazione.** Nel paese 2 il primo venditore prende il 54% dell'incasso. Con pochi produttori è un risultato atteso, ma quattro paesi e due anni non bastano per escludere un problema strutturale. Resta un dato da seguire.

**Limiti della prova.** La prova dura due anni, non cinque, e i paesi sono quattro. In questi salvataggi sono state misurate solo le vendite, non utili e capitale per impresa.

**Riserva per P2.** Bisogna verificare se l'evoluzione autonoma dei mestieri può ampliare da sola la varietà di ciò che si produce: abitanti che imparano un mestiere nuovo, apprendisti, figli che non fanno il lavoro dei genitori. La varietà non va ottenuta allargando il catalogo o forzando la distribuzione delle vendite.

Con questa verifica P1 è chiusa con riserve.
