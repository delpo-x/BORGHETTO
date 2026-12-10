# Fase 2, P2: osservazione economica delle lezioni (5 anni)

9 dicembre 2026, su `2b28007`. Sola osservazione: nessuna modifica al gioco, nessuna regola o incentivo nuovo.

## Come

- Gli stessi quattro paesi (semi 1-4), servizi accesi, 260 giorni giocati: 5 anni, perché un giorno giocato vale una settimana.
- Una copia di `soak.gd`, tenuta fuori dal repository, scrive ogni giorno una riga con i cicli d'impresa aperti, il budget di lezioni di ogni famiglia (saldo, riserva, quota settimanale), i cicli appena finiti e il libro di ogni impresa che insegna.
- L'osservatore non cambia la simulazione: i rapporti al giorno 104 sono identici a quelli della verifica del passo 4b. In 5 anni: 0 errori, 0 problemi, denaro conservato in tutti e quattro.

Le durate qui sotto sono in **settimane** (giorni giocati).

## 1. Cicli interrotti per mancanza di soldi

| Paese | Cicli finiti | Completi | Senza soldi | Di cui rinnovi | Sessioni fatte prima dello stop (mediana) | Budget / prezzo all'inizio: fermati | completi |
|---|---|---|---|---|---|---|---|
| 1 | 129 | 88 | 26 | 15 | 3 | 6,1 | 12,9 |
| 2 | 67 | 38 | 12 | 9 | 5 | 9,0 | 11,1 |
| 3 | 106 | 78 | 17 | 10 | 3 | 5,5 | 11,5 |
| 4 | 77 | 47 | 11 | 8 | 3 | 5,1 | 9,3 |

In tutto 66 cicli su 379 (17%) si fermano per i soldi. I motivi:

- **Il controllo all'inizio copre un tratto, non il ciclo.** `Lessons.ways` accetta un'impresa se la famiglia può pagare `prezzo × weeks()`, ma un ciclo dura 8 sessioni. I cicli che si fermano partono con un budget pari a 5-6 sessioni; quelli completi con 9-13. Il dato coincide: le famiglie che si fermano hanno pagato circa le sessioni per cui avevano margine.
- **Il limite che morde di più è il tetto annuale**, non la riserva. Il budget di lezioni è lo stesso dei prodotti di P1: al massimo il 10% dei risparmi sopra la riserva in un anno (`year_share`), meno quanto già speso. Dove la riga del giorno prima permette di capirlo, il tetto annuale ferma 29 cicli, la riserva 7, la quota settimanale 1. Per gli altri 29 la riga del giorno prima mostrava ancora soldi sufficienti: la spesa che ha esaurito il budget è avvenuta nella stessa settimana, quindi l'osservazione non vede quale limite ha fermato il ciclo.
- **I rinnovi pesano molto:** 42 dei 66 cicli fermati sono rinnovi. Chi rinnova ha già speso il primo ciclo nello stesso anno, quindi arriva al tetto annuale a metà del secondo.

Non è un errore di conti (il denaro è conservato), ma una differenza tra quanto si controlla all'inizio e quanto costa il ciclo intero. Se e come correggerlo è una decisione separata.

## 2. Imprese di lezioni part-time

| Paese | Nate in 5 anni | Mai un incasso | Con incassi | Vive a fine | Chiuse dopo aver incassato | Vita delle chiuse (mediana, settimane) | Oltre un anno | Ai titolari, € a settimana (mediana / massimo) |
|---|---|---|---|---|---|---|---|---|
| 1 | 37 | 17 | 20 | 5 | 16 | 27 | 2 | 18 / 29 |
| 2 | 37 | 20 | 17 | 0 | 17 | 22 | 2 | 11 / 22 |
| 3 | 49 | 32 | 17 | 5 | 12 | 41 | 9 | 15 / 24 |
| 4 | 46 | 28 | 18 | 4 | 14 | 27 | 5 | 13 / 29 |

«Ai titolari» somma la parte dei titolari e i loro stipendi, divisa per le settimane di vita dell'impresa.

Cosa si vede:

- **Più della metà delle imprese (97 su 169) non incassa mai** e chiude dopo 8 settimane senza ordini (`close_after`). Erano nate da una domanda reale: persone che non trovavano un docente e potevano pagare il prezzo del candidato. Però, quando l'impresa apre, quelle persone scelgono con `Lessons.choose`, che confronta il valore di ogni strada. La domanda conta chi *potrebbe* essere cliente, non chi lo *sceglierà*. (Correzione dopo la revisione del codice: fiducia e risultati a zero non svantaggiano l'impresa nuova rispetto allo studio da solo, che parte anch'esso da zero. La causa probabile è un'altra: vedi `FASE_2_P2_PASSO4C_ANALISI.md`.)
- **Le imprese che incassano vivono di pochi clienti**, da 1 a 6, e molto dei rinnovi: per le più longeve i rinnovi sono il 60-90% delle settimane di lezione. Quando quei clienti completano, rinunciano o vanno in pausa per l'anno, l'impresa resta senza ordini e chiude. La vita tipica è di 5-10 mesi.
- **Guadagni modesti ma reali:** 11-18 € a settimana ai titolari, con lezioni da 2 ore a cliente su 12 ore offerte. Nessuna impresa va in perdita o lascia debiti: la cassa iniziale di 500 € resta quasi intatta.
- **Il ricambio è continuo:** in 5 anni nascono 37-49 imprese di lezioni per paese, ma a fine prova ne restano vive 0-5. Il paese ha quasi sempre qualche docente, raramente lo stesso.
- Fanno eccezione poche imprese che offrono anche altri servizi oltre alle lezioni: la più forte incassa 8.935 € in 195 settimane e ne distribuisce 4.000 ai titolari.

## Lettura

L'economia è **credibile nei conti** (nessun denaro creato, nessuna perdita nascosta, chiusure ordinate) ma **fragile nelle scelte**:

1. I cicli si fermano perché all'inizio si controlla una sola sessione su otto, e il tetto annuale è condiviso con i prodotti.
2. La nascita delle imprese sopravvaluta i clienti, perché la domanda non tiene conto di come l'allievo sceglierà davvero.
3. In un paese piccolo i clienti si esauriscono in pochi mesi: le imprese durano quanto un gruppo di cicli.

Il terzo punto è un comportamento sensato per un borgo. I primi due sono scarti tra ciò che il sistema promette e ciò che succede, da valutare prima del passo 5.

## Dati

Script e log sono nella cartella temporanea della sessione (`observe.gd`, `obs_an.js`, `obs_sum.js`, `obs5y/`) e non entrano nel repository.
