# P5 B2, revisione V3: rapporto di validazione (bozza)

Commit verificato: `0f192ad` (ramo `wip/p5-b2`). Godot 4.7.stable.official.5b4e0cb0f.
Tutte le prove sono diagnostiche: script e dati in una cartella temporanea, APPDATA di prova,
nessuna modifica a codice, test, configurazione o salvataggi del repository.

## 1. Impronte

- Suite: 709/709.
- OFF 104, semi 1-4: identiche ai riferimenti B4a.
- ON 104, semi 1-4: diverse dai riferimenti (seme 1: `36788f88b5ee` invece di `6c3df9a8727c`), 0 problemi, 0 errori di script.
- Controllo del metodo: lo stesso comando su `cb3c9fc` riproduce `6c3df9a8727c`. La differenza viene dal codice V3, non dall'ambiente.

## 2. Causa della differenza (seme 1, ON 104, confronto notte per notte B2/V3)

- Identici in tutti i 104 giorni: conti, attività, persone, lavori, relazioni, cicli di lezione e relativi risultati, prenotazioni per tipo, stato e durata. Le sessioni di lezione mantengono gli stessi contenuti, ma cambiano giorno/orario e ID perché in V3 le prenotazioni fisse vengono decise prima.
- Diversi solo nel registro delle imprese: campi nuovi `fixed`, `ord`, `quota`, `recorded`.
- In quella simulazione la quota non diventa mai vincolante: nessuna settimana a cavallo, solo titolari nelle squadre.

## 3. Prove sotto pressione (turni da 30 giorni, non allineati alla griglia)

Scenario: 10 imprese con collaboratori pagati, titolari ridotti a 3 h, un ciclo di lezioni annullato,
ordini sintetici aperti con `Orders.open` e contati a parte da quelli spontanei.
Tutto il lavoro delle imprese sotto pressione viene dagli ordini sintetici: la prova verifica le regole, non la capacità produttiva.

| Verifica | Esito |
|---|---|
| Lavoro ordinario entro Q | 86 casi vincolanti (21 per collaboratori pagati), 0 superamenti |
| Ore fisse prima del lavoro ordinario | 0 quote che ignorano le ore fisse |
| F + O ≤ H | Nessuna nuova allocazione ha violato F + O ≤ H. Due settimane sono risultate successivamente oltre il limite per effetto della riduzione delle ore disponibili: V3 non ha assegnato loro altre ore e non ha cancellato impegni già eseguiti |
| Ripartizione fra settimane | 1.057 parti su notti a cavallo, somma sempre esatta |
| Ore fisse delle notti precedenti | mai restituite (40 controlli) |
| Stipendi su used − fixed | 78/78 esatti al centesimo, registrati al momento del pagamento; caso con 10 h fisse escluse (`ent_22`) |
| Riproducibilità | due esecuzioni identiche |

## 4. Serate (impresa musicale sintetica in memoria)

- 11 serate prenotate: 9 suonate, 2 annullate nella stessa notte con restituzione completa (1,5 h di used, fisse dell'impresa, fisse della settimana).
- Annullamento di una serata già suonata: rifiutato, nessuna ora restituita.
- Biglietto fissato alla prenotazione con la formula del gioco.
- Nessuna violazione delle regole delle ore; stipendi 42/42 esatti; due esecuzioni identiche.

## 5. Fuori copertura e questioni separate

1. **Biglietti e incassi**: non esistono in B2 (passo 3 della proposta tecnica, B3).
2. **Nascita delle imprese musicali**: bloccata. La musica non è fra i servizi che un fondatore può offrire, e `music` è un'arte, non una competenza: il compilatore rifiuta gli ordini dei servizi musicali (`skill_unknown:music`). La prova ha usato un servizio `stage` per gli ordini.
3. **Pubblico**: quasi nullo (0-1 persone) con un esecutore poco conosciuto. Da verificare con un esecutore noto e più serate.
4. **D3** (`total_room ≥ 1,5`, approvata in B1): chi dà all'impresa tutte le ore libere, pratica dello strumento compresa, non può mai esibirsi. Da valutare con il sistema musicale.
5. **Serate perse** (prenotate e non eseguite fino alla fine della settimana): caso integrato non osservato; coperto solo dai test di unità.

## Riepilogo della copertura

| Area | Come è stata verificata |
|---|---|
| Impronte OFF, causa della differenza ON | direttamente, villaggio reale senza interventi |
| Quota, ore fisse, ripartizione, annullamenti, stipendi | villaggio reale con condizioni di prova costruite in memoria: collaboratori aggiunti, ore ridotte, ordini sintetici e annullamento di un ciclo di lezioni |
| Serate | impresa musicale sintetica in memoria |
| Biglietti, incassi, nascita delle imprese musicali, pubblico reale, serate perse | non verificati |

## 6. Conclusione

V3 è validato sul piano funzionale: quota ordinaria, precedenza delle ore fisse, ripartizione,
annullamenti, stipendi dei collaboratori, prenotazione ed esecuzione delle serate, riproducibilità.
I punti del §5 restano aperti come sviluppi separati; nessuno autorizza B3 o modifiche alla generazione delle imprese.
