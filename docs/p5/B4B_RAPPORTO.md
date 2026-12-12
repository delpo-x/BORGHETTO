# P5 B4b: rapporto (caricamento con serate)

Commit dei test: `5af68b2` su `wip/p5-b2`. Nessun file di produzione modificato.

## 1. Test

- E17 (`test_b4b_e17_booked_survives_load`): una serata prenotata attraversa salvataggio JSON e `Registry.from_saved` identica, biglietto compreso; suonata dopo il caricamento con il CPI triplicato, incassa al prezzo salvato, una volta; una `done` ricaricata non si paga più.
- E18 (`test_b4b_e18_missed_survives_load`): una serata `missed` resta tale, con le stesse ore restituite e la fascia libera; una seconda chiusura non cambia niente.
- E19a-d invariati e verdi. Suite alla chiusura: 720/720.

## 2. Soak di 260 giorni con ricaricamenti

Strumento: copia esterna di `tools/enterprise_eval/soak.gd`, con un salvataggio e ricaricamento ogni 13 giorni. A ogni ricaricamento:

- **A–B0, fedeltà del salvataggio:** A prima di distruggere il mondo; B0 subito dopo il caricamento, prima del primo fotogramma (`World._ready` è sincrono). Confronto JSON completo, senza arrotondamenti né esclusioni; normalizzati solo l'ordine delle chiavi e intero/decimale.
- **B0–B4, ripresa della simulazione:** stato dopo 4 fotogrammi. Documentato, non contato come errore di salvataggio.
- **Controllo snap dello strumento originale:** `snap()` di `soak.gd`; è la metrica del criterio A12 originario.

| Partita | Ricaricamenti | Controllo snap dello strumento originale | A–B0 `jail_case` | A–B0 altre | B0–B4 | Impronta finale |
|---|---|---|---|---|---|---|
| ON 1 con | 20 | 0 | 2 | 6 | Non verificato | `3e0b5f964761` |
| ON 1 senza | 0 | – | – | – | – | `c60cf5494428` |
| ON 2 con | 20 | 0 | 2 | 7 | Non verificato | `d13b92798cc3` |
| ON 2 senza | 0 | – | – | – | – | `d356f5a930ba` |
| ON 3 con | 20 | 0 | 2 | 3 | Non verificato | `cecf545c1775` |
| ON 3 senza | 0 | – | – | – | – | `a02c7d5c2e4f` |
| ON 4 con | 20 | 0 | 2 | 1 | Non verificato | `9a4019a24a68` |
| ON 4 senza | 0 | – | – | – | – | `07471d884c8c` |
| OFF 1 con | 20 | 0 | 2 | 6 | Non verificato | `7320f39a0a7e` |
| OFF 1 senza | 0 | – | – | – | – | `caef67e0b8df` |

0 errori di script in tutte le partite.

**Nota sui valori B0–B4.** Valori provvisori, da ricontrollare nei file `on1_r.txt` … `on4_r.txt` e `off1_r.txt`: ON 1 2882, ON 2 2795, ON 3 2959, ON 4 2652, OFF 1 3042. Finché non sono confrontati con quei file non sono risultati verificati.

## 3. Tre fenomeni distinti

1. **Perdita di dati (A–B0).** Anomalie note della persistenza generale, fuori da P5, non corrette:
   - `jail_case.tried/visited`: aggiunti dal caricamento con `false` (`world.gd:1186` contro `4629`); forma diversa, stesso significato.
   - `links.<coppia>.was_cool`: non ripristinato (`npc_interactions.gd:280-298`). Residuo mai riletto: ogni nuovo incontro lo cancella prima che `_tempers` possa leggerlo. Nessun effetto verificato nel codice.
   - `crimes[].why`: non ripristinato (`crimes.gd:99-110`). Mai letto dal registro; i pettegolezzi lo copiano al momento del crimine. Solo descrittivo.
   - `links.X|X.log`: aggiunto `[]` a relazioni di una persona con sé stessa. Le crea con ogni probabilità `_affair_found` quando tradito e amante coincidono; possibile sintomo di un problema logico distinto nella gestione dei tradimenti, non una semplice differenza di serializzazione; da indagare a parte.
2. **Rielaborazione alla ripresa (B0–B4).** `_last_meet_quarter` e `_last_needs_quarter` non sono salvati: dopo il caricamento il quarto d'ora corrente viene elaborato una seconda volta (incontri e bisogni). Non corretto.
3. **Impronte finali con e senza ricaricamenti.** Diverse in tutte e 5 le coppie. Raccolte e non classificate: vi contribuiscono almeno il fenomeno 2 e, in misura non misurata, il fenomeno 1.

## 4. Criteri

- E17, E18, E19a-d e suite: soddisfatti.
- 20 ricaricamenti per partita, 0 errori di script: soddisfatti.
- A12 (specifica, punto 7, «0 problemi fra salvataggio e caricamento a 260 giorni»): soddisfatto secondo la metrica originale (controllo snap dello strumento originale: 0 problemi). Il confronto completo A–B0 di B4b rileva le differenze strutturali sopra: restano documentate, non cancellate.
- Impronte accese a 260 giorni: non esistono riferimenti V3; a 104 giorni sono identiche a V3 (B3).
