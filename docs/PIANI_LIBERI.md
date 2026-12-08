# Motore dei piani liberi: progetto

Stato: **approvato; tappe A e B fatte** (2026-12-08, D-160). Prossima: C, paese in ombra. Nasce dalla richiesta del committente: abitanti che dimostrano intelligenza con le decisioni di ogni giorno, e un gioco che risponde bene quando il giocatore esce dai binari. Amplia GDD §18 e anticipa nella beta parte delle Fasi 5 e 6.

## 1. Scelte principali

1. **Un motore solo per abitanti e giocatore.** Cambia solo chi propone il piano: per l'abitante il pianificatore, per il giocatore il testo scritto e tradotto dall'interprete. Validatore ed esecutore sono gli stessi, quindi stesse regole, stessi rischi, stesse conseguenze.
2. **Prima senza IA.** Il motore deterministico deve superare i criteri del §9 prima di collegare un modello.
3. **L'IA consegna solo una proposta**, cioè un piano in JSON. Non ha accesso allo stato del mondo. Una proposta sbagliata viene scartata e l'abitante continua con il pianificatore normale.
4. **Ogni fallimento ha una causa scritta** ("negozio chiuso", "soldi insufficienti"). La causa decide come ripianificare e si può raccontare in un dialogo.

## 2. Cosa c'è già e cosa manca

| Esiste | Uso nel motore |
|---|---|
| Routine, bisogni, imprevisti del giorno (`npc_where`) | Restano la base: un piano occupa solo il tempo libero, salvo urgenze |
| Sogni (lavoro, casa, amore, attività, pace) | Diventano i primi obiettivi veri; oggi alzano solo una probabilità |
| Feste, gruppi, idee, patti, reati, prestiti, attività | Le loro funzioni diventano effetti delle azioni, senza riscriverle |
| Catalogo di 32 operazioni e validatore dei piani IA | Catalogo da estendere con precondizioni, durata ed effetti |
| Interprete con modello locale: 55 intenzioni giuste su 60, circa 16 s | Traduce il testo del giocatore; non ancora collegato al gioco |

Mancano: lo stato di un piano che dura nel tempo, le precondizioni leggibili dal codice, le prenotazioni, la ripianificazione, le misure.

## 3. I tre livelli

```
bisogni, sogni, eventi ──> PIANIFICATORE <── consulente IA (facoltativo)
testo del giocatore ─────> interprete ──┐
                                        v
                     piano ──> VALIDATORE ──> ESECUTORE ──> mondo
                       ^                          |
                       └──── causa del problema ──┘
```

- **Pianificatore** (`scripts/plans/planner.gd`): sceglie l'obiettivo e costruisce i passi. Legge una fotografia del mondo, non lo modifica.
- **Validatore** (`scripts/plans/checker.gd`): risponde sì, oppure no con una causa. Lavora due volte: sul piano intero quando nasce, su ogni passo subito prima di eseguirlo, perché nel frattempo il mondo cambia.
- **Esecutore** (`scripts/plans/runner.gd`): porta la persona sul posto, fa passare il tempo, applica gli effetti, avvisa il pianificatore. È l'unico livello che chiede modifiche al mondo, tramite le funzioni già esistenti.

I primi due sono logica pura, provabile senza scena di gioco.

## 4. Dati

**Azione** (`data/definitions/plans/actions.json`):

```json
{"id": "comprare", "target": "item", "where": "seller_of_target", "minutes": 15,
 "needs": ["place_open", "has_money", "in_stock"],
 "gives": ["has_item"], "takes": ["money"],
 "undo": "none", "sensitive": false}
```

`needs` e `gives` usano un vocabolario chiuso di circa 30 **fatti** (luogo aperto, persona presente, persona libera, soldi sufficienti, oggetto posseduto, luogo prenotato, invito accettato, relazione minima, età, non in cella, non malato...). Ogni fatto ha una sola funzione di controllo e una causa di fallimento. Aggiungere un'azione richiede dati; aggiungere un fatto richiede codice e un test.

**Obiettivo** (`goals` nello stesso formato): quando nasce, quanto vale per quella persona (tratti, bisogni, relazioni), fatti da raggiungere, metodi noti, scadenza, tentativi massimi.

**Piano** (nel salvataggio):

```json
{"id": 412, "who": "npc_031", "goal": "festa_compleanno", "steps": [...], "at": 3,
 "state": "active", "due_day": 18, "replans": 1, "tried": ["bar:pieno"],
 "held": [{"kind": "place", "id": "bld_bar_campanile"}, {"kind": "money", "cents": 8000}]}
```

Stati: `active`, `waiting` (aspetta un orario o una risposta), `paused` (malattia, arresto, lutto), `done`, `failed`, `dropped`. Ogni persona ha al massimo un piano attivo e due in attesa.

## 5. Come si costruisce un piano

1. **Metodi già scritti.** Ogni obiettivo ha uno o più schemi a passi ("festa: luogo, inviti, spesa, preparazione, festa"). Sono veloci e danno piani credibili.
2. **Ricerca all'indietro per i buchi.** Se un passo ha un fatto mancante, il pianificatore cerca un'azione che lo dia: mancano i soldi, quindi lavorare di più, chiedere un prestito, vendere, farsi aiutare, oppure rubare se l'onestà è bassa.
3. **Costo personale.** Ogni azione costa tempo, soldi, rischio e disagio, pesati dai tratti: un prudente evita il prestito, un timido evita di chiedere. Persone diverse fanno piani diversi per lo stesso obiettivo.
4. **Limiti:** 12 passi, 4 livelli di ricerca, 200 nodi. Oltre il limite si rinuncia e si sceglie un altro obiettivo.

## 6. Imprevisti

| Causa | Risposta |
|---|---|
| Temporanea (negozio chiuso, persona occupata) | Aspettare l'orario utile, al massimo due volte |
| Passo impossibile (locale pieno, rifiuto) | Cambiare quel passo: altro luogo, altra persona |
| Obiettivo in crisi (soldi finiti) | Ricostruire il resto del piano, in versione ridotta se c'è |
| Obiettivo morto (festeggiato in lutto, persona morta) | Abbandonare e liberare le prenotazioni |
| Urgenza (malattia, arresto, aggressione) | Pausa; alla fine si ricontrolla e si riprende |

**Contro i cicli:** la coppia azione e causa già fallita non si ritenta nello stesso piano (`tried`); al massimo 4 ripianificazioni; un obiettivo fallito riposa 4 settimane di paese.

**Reversibilità:** non si torna indietro nel tempo. Prima dell'uso, soldi, luoghi e oggetti sono solo *prenotati* e si liberano se il piano salta. Dopo l'uso vale un rimedio dichiarato in `undo`: rimborso, disdetta, scuse agli invitati. Furti, denunce e violenze non si annullano. Ogni effetto finisce in un registro con piano, passo e causa; gli effetti di un passo si applicano tutti o nessuno.

## 7. Tempo

Una giornata giocata vale da un giorno a due mesi di paese.

- **Di giorno** i passi avvengono davvero, nel tempo libero, e il giocatore può vederli, aiutarli od ostacolarli.
- **Al risveglio** i piani avanzano anche per il tempo saltato: ogni settimana passata vale un turno di passi risolti con gli stessi controlli, senza movimento.
- Le scadenze sono in giorni di paese, quindi restano coerenti cambiando durata.

## 8. Il giocatore e l'IA

**Campo «Cosa vuoi fare?»** Il testo diventa un piano; il gioco mostra passi, costi e rischi noti; il giocatore conferma. I passi a distanza o lunghi vanno avanti nei giorni, quelli di persona richiedono la presenza. Il diario mostra lo stato e la causa dei blocchi.

**Correzione prima della conferma** (D-173, richiesta del committente). Come nel diario: «Non intendevo questo» mostra altre interpretazioni oppure trasforma il testo in appunto, che si può riprendere; il testo scritto resta sempre e si può modificare. Finché il giocatore non conferma, nessun costo e nessuna conseguenza. Annullare un piano già avviato dice prima cosa si perde.

**Impresa libera**, per ciò che non rientra nel catalogo ("addestro i piccioni per portare messaggi"). L'IA sceglie tra valori ammessi: tratto che conta, materiali, durata, difficoltà da 1 a 5, effetti presi da un elenco chiuso con tetti massimi (soldi, reputazione, relazioni, pettegolezzo, oggetto, evento). Le regole calcolano costo ed esito. Non può creare soldi dal nulla, obbligare una persona o superare i limiti di contenuto.

**Senza IA** il giocatore compone gli stessi piani dal menu, scegliendo obiettivo e metodo.

**Consulente degli abitanti**, facoltativo: poche chiamate, solo quando un piano importante è bloccato e il pianificatore non trova alternative. Il gioco non aspetta mai la risposta.

**Modelli:** normale verso i servizi esterni, freellmapi compreso e solo per lo sviluppo; malevolo solo sul modello locale (D-100). Ogni proposta registra modello, tempo ed esito. Sul telefono il modello locale non c'è: menu, servizio esterno oppure PC acceso.

**Limiti fissi**, applicati dal validatore a ogni fonte: nessun contenuto sessuale o romantico con minori di 18 anni, nessuna violenza sessuale.

## 9. Prove e criteri di accettazione

Banco di prova separato dai test attuali: `tools/plans_eval`, semi fissi, rapporto in tabella. Venti scenari scritti a mano, ognuno con imprevisti forzati, più partite lunghe con tutta la popolazione.

| Prova | Misura | Soglia |
|---|---|---|
| Validità | Azioni eseguite con una precondizione falsa, verificate da un controllo indipendente | 0 |
| Coerenza | Soldi e oggetti creati o persi; doppie prenotazioni | 0 |
| Autonomia | Adulti con almeno un piano concluso in 10 giornate, senza giocatore | 70% |
| Completamento | Piani conclusi sul totale dei chiusi, partite normali | 60-85% |
| Imprevisti | Scenari in cui il piano cambia e arriva a una fine sensata | 18 su 20 |
| Persistenza | Salva e ricarica a ogni passo: stesso seguito | 100% |
| Anti-ciclo | Stessa azione, stessa causa, stesso piano più di due volte | 0 |
| Recupero | Piani ripresi o chiusi con causa dopo malattia, arresto, lutto | 100% |
| Varietà | Metodi diversi usati per lo stesso obiettivo, tra persone diverse | almeno 3 |
| Prestazioni | 220 abitanti sul PC di sviluppo: tempo per fotogramma, caso peggiore | 4 ms |
| Prestazioni | Costruire un piano: mediana e caso peggiore | 2 ms e 10 ms |
| Risveglio | Tempo in più con giornate da due mesi | 1 s |

Il completamento ha anche un tetto: se riesce quasi tutto, gli imprevisti non contano. Si misurano inoltre ripianificazioni per piano e cause più frequenti. Le soglie sono valori di partenza; si cambiano solo scrivendo il motivo in DECISIONS.md. Il telefono si misura a parte, su un apparecchio vero.

**Confronto tra modelli:** stessi 60 testi già esistenti più 40 fuori catalogo. Si registrano piani validi, piani giusti, tempo e modello. Entra nella catena chi ha almeno il 90% di piani validi.

## 10. Tappe

| Tappa | Contenuto | Si passa quando |
|---|---|---|
| A. Regole | Circa 30 fatti, 25 azioni, 6 obiettivi, banco di prova | Ogni fatto e azione ha un test |
| B. Motore | Pianificatore, validatore, esecutore su un mondo finto | Validità, coerenza, anti-ciclo, persistenza |
| C. Paese in ombra | Nel mondo vero si pianifica ma non si applica niente: solo registro | Prestazioni con 220 abitanti, piani credibili a lettura |
| D. Abitanti | Piani veri, dietro un interruttore; i sogni passano al motore | Tutte le soglie del §9 |
| E. Giocatore | Campo libero, conferma, diario, menu senza IA | Scenari di GDD §18.8 giocabili |
| F. IA | Impresa libera, consulente, confronto tra modelli | 90% di piani validi; gioco intero anche senza rete |

**Primi sei obiettivi:** festa di compleanno, trovare lavoro, riparare un oggetto rotto, fare pace, aiutare un amico in difficoltà, pagare un debito. Coprono soldi, luoghi, persone, orari e un possibile reato. Poi casa, amore, attività, vendetta, elezioni.

## 11. Rischi

- **Piani invisibili.** Se il giocatore non li nota, non servono. Perciò gli abitanti ne parlano nei dialoghi, invitano, chiedono aiuto, e il giornale ne riporta gli esiti.
- **Sistemi doppi.** Finché sogni e piani convivono, la stessa cosa può accadere due volte. Ogni obiettivo passato al motore spegne la vecchia probabilità.
- **Economia.** Più iniziative muovono più soldi: la prova lunga di due anni si ripete alla tappa D.
- **Dimensione di `world.gd`.** Il motore sta in `scripts/plans/`; `world.gd` offre solo lettura dei fatti ed effetti.

## 12. Decisioni confermate

1. **Popolazione.** Oggi il paese ha circa 150 abitanti. Proposta: motore provato a 220, paese lasciato a 150 fino alla tappa D; poi si decide se crescere, perché servono anche case e lavori.
2. **Reati nati dai piani.** Proposta: sì, solo per adulti con onestà bassa e senza alternative migliori.
3. **Ordine.** Proposta: abitanti (A-D) prima del campo libero del giocatore (E).
