# Fase 2, rapporto delle prove

Ramo `fase2/servizi`, interruttore `enterprise.services` spento di default. Niente pubblicato.

## Risultati

| Prova | Esito |
|---|---|
| Test automatici | 554 su 554 |
| A, laboratorio itinerante nel gioco vero, 26 settimane, due paesi | Resta aperto, 24-25 ordini pagati, 0 errori. Perde la maggior parte dei clienti perché costa il 25-30% più dell'artigiano del paese; la causa è registrata |
| B, dieci attività ibride scritte come dati | 6 lavorano, 4 chiudono per mancanza di clienti, presi da altre imprese o dagli artigiani. Risultati identici anche dopo le modifiche generali al codice successive al congelamento |
| C, senza cataloghi | Identica a B e alla prova di cinque anni |
| Cinque anni nel paese di prova, tre semi | 0 soldi creati o persi, 0 errori. 25-32 aperture l'anno, 10-16 imprese attive, durata mediana 75-161 settimane, artigiani ancora in guadagno, 10-12 persone lasciano il lavoro e circa 120 provano nel tempo libero, ognuna con il suo motivo |

## Confronto con D-179 nel gioco vero

Quattro paesi (semi 1-4), 104 giornate da una settimana, servizi accesi contro spenti.

| Misura | Spenti (D-179) | Accesi |
|---|---|---|
| Errori di script, problemi dopo il caricamento | 0 | 0 |
| Soldi medi delle famiglie | 710.800 € | 736.100 € (+3,6%) |
| Salvataggio | 1,77-1,86 MB | 1,71-1,81 MB |
| Risveglio più lento | 3,1-3,6 s | 3,0-4,1 s |
| Ordini presi da imprese a ordini | – | 8-95 per paese |
| Scelte di restare o aprire | – | 8-15 per paese |

A prima vista nel paese 3 il risveglio peggiore saliva di circa 1 secondo (4,1 s contro 3,1 s), oltre il limite di 0,5 s. Negli altri paesi la differenza andava da -0,4 a +0,1 s.

**Indagine sul paese 3.** Il paese 3 è stato rifatto quattro volte: due con i servizi accesi e due spenti, sempre seme 3, 104 risvegli ciascuno, con il tempo di ogni risveglio.

| Prova | Media | Mediana | 90° percentile | Massimo |
|---|---|---|---|---|
| Accesi, 1 | 2,40 s | 2,36 s | 2,91 s | 4,83 s |
| Accesi, 2 | 2,42 s | 2,42 s | 2,99 s | 4,53 s |
| Spenti, 1 | 2,42 s | 2,42 s | 2,94 s | 5,13 s |
| Spenti, 2 | 2,41 s | 2,41 s | 2,92 s | 4,09 s |

Media, mediana e 90° percentile coincidono. Il massimo cambia di più di un secondo anche tra due prove identiche con i servizi spenti: è un picco isolato, dovuto al carico della macchina mentre giravano più paesi insieme, non al motore. Le imprese a ordini costano in media 33 ms per risveglio (27 ms per i guasti, 6 ms per la settimana delle imprese), circa l'1,4%. Il risveglio peggiore non va più confrontato da solo: d'ora in poi si guardano anche mediana e 90° percentile. Non è una regressione e non serve correggere niente.

## Problemi aperti

1. **Nessun fallimento per debiti.** Senza affitto, debiti e scadenze un'impresa senza clienti non va mai in rosso: tutte le chiusure sono per mancanza di clienti.
2. **Gli oggetti fatti a mano non si vendono.** Esiste solo la domanda che nasce da un guasto; manca quella che nasce da desideri e acquisti programmati, quindi nessuno chiede un prodotto finché qualcuno non lo offre.
3. **Lezioni e svago** funzionano nel paese di prova, ma non sono ancora collegati agli abitanti, agli orari e alle relazioni del gioco vero.
4. Nel gioco vero gli abitanti aprono poco: 8-15 scelte in due anni.

## Prossimi passi decisi dal committente

1. Domanda propositiva di prodotti.
2. Lezioni e svago legati agli abitanti veri.
3. Insolvenza e debiti: liquidità, costi proporzionati, debiti con scadenze e interessi, ristrutturazione, vendita o ingresso di soci. Ogni impresa ha tre stati: sana, in difficoltà, insolvente.
4. Una nuova simulazione di cinque anni.

Il nucleo che ha passato le prove sulla conservazione del denaro e quella senza cataloghi non si tocca.

## P1: prodotti e domanda propositiva (9 dicembre 2026)

Specifica in [FASE_2_P1_PRODOTTI.md](FASE_2_P1_PRODOTTI.md), decisione D-181. Completo per quanto chiesto da P1; P2, P3 e P4 non sono iniziati.

**Test:** 566 su 566, di cui 12 nuovi in `test_products.gd`. Coprono i dieci casi della specifica: interessato che compra, non interessato, prezzo troppo alto, famiglia sotto la riserva, prodotto senza clienti, deperibile, quattro stati dell'invenduto, denaro conservato, salvataggio e caricamento, prezzi graduali.

**Paese di prova, cinque anni, tre semi:** nessun soldo creato o perso, nessun errore.

| Seme | Prodotti nati | Venduti | Incasso | Perdite su scorte | Motivo di non acquisto più frequente |
|---|---|---|---|---|---|
| 1 | 25 | 632 | 2.808 € | 520 € | sotto la riserva |
| 2 | 23 | 909 | 2.978 € | 548 € | troppo caro |
| 3 | 23 | 262 | 3.462 € | 616 € | sotto la riserva |

Nel seme 2 il falegname del paese guadagna in cinque anni circa un terzo in meno (da 21.914 a 14.496 €): le sedie e i tavoli fatti in paese gli fanno concorrenza. Nessuno lo ha programmato.

**Gioco vero, due anni, quattro paesi accesi e quattro spenti:**
- errori 0, problemi 0, salvataggio e caricamento identici ogni 13 settimane;
- da 4 a 10 prodotti nati per paese, da 47 a 151 pezzi venduti, quasi tutti ritirati entro i due anni;
- soldi delle famiglie da +1,4% a +6,8% rispetto ai paesi spenti, entro il limite del 10%;
- risveglio medio da 2,14 a 2,19 s con le imprese accese, da 2,07 a 2,16 s con quelle spente; il 90° percentile resta sotto i 2,7 s in tutti i paesi.

**Corretto durante la prova:** al caricamento l'interesse per una cosa consumata cambiava all'ultimo decimale, perché copiava l'usura senza arrotondarla. Inoltre il registro tornava alla versione 2. Ora l'interesse è arrotondato al centesimo e la versione salvata si conserva.

**Limiti noti:**
- i prodotti durano poco, e la maggior parte delle imprese che li fanno chiude per mancanza di clienti entro un anno;
- i giochi per bambini e il cibo vendono più dei mobili, perché un mobile si compra solo quando quello di casa è consumato;
- il motivo di non acquisto più frequente è «sotto la riserva»: molte famiglie non hanno denaro libero. È voluto (integrazione B), ma limita la domanda.
