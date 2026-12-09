# Fase 2, P2, passo 4: piano tecnico (lezioni nel gioco vero)

9 dicembre 2026, dopo `87a8215`. Solo audit e piano: nessun codice, test, configurazione o salvataggio è stato modificato.

Obiettivo: le abilità degli abitanti crescono dalle ore di lezione **fatte**, mai da quelle prenotate, con al massimo 3 ore a settimana per abilità e senza contare due volte la stessa ora.

## Audit

### 1. Quando gira `_skills_week`

- `world.gd`, nel blocco di fine tratto (righe 6110-6154), una volta per tratto di vita del paese. Il tratto vale `_span_passed` giorni (`time.days_per_played_day`, 7 di default), quindi `weeks = _span_passed / 7`, minimo 0,01.
- Nello stesso blocco l'ordine è:
  1. `_firms.services_week()` (riga 6115), cioè `enterprise_desk._services_week`, che chiama `Services.week`: saldo delle settimane finite (`Lessons.settle`), registro, imprese, prenotazioni (`Lessons.book`);
  2. gli altri conti della settimana;
  3. `_skills_week()` (riga 6154).
- Quindi le ore saldate in `lessons.taught` esistono già quando `_skills_week` gira, nello stesso tratto. Non serve spostare nulla.
- Attenzione: `services_week` sta dentro `if not economy.is_empty() and not _vmoney.data.is_empty()`, `_skills_week` no. Se l'economia è vuota, `_skills_week` gira senza che ci sia stato un saldo: la parte nuova deve controllarlo da sola.

### 2. `Skills.learn` e le fonti

- `skills.gd:99` `learn(p, id, source, hours, focus, by)`. La fonte sceglie guadagni e tetti da `skills.json` `sources`: `read`, `practice`, `mentor`, `course`, `degree`, `work`, `school`, `life`. `by` è il livello di chi insegna, oltre il quale non si sale.
- `services_port.learn` chiama `Skills.learn` con focus 1. `Lessons.study` passa la fonte (`mentor` per la lezione singola, `course` per il gruppo) e il livello del docente.
- Le fonti sono già distinte nei dati: nessun cambiamento a `skills.gd` o `skills.json`.

### 3. Oggi, per ogni abitante, in `_skills_week`

`work` (mestiere), `degree` (studi), `live` (vita), poi `Skills.choice`: una volta l'anno (seme = anno) sceglie un'abilità e una strada (`mentor` se un familiare è più bravo di 15, altrimenti `read` o `practice`), e applica `improve.hours` = 3 ore × settimane. Il giocatore non passa da qui: per lui solo `live` e `sync`.

### 4. `lessons.taught` nel gioco

- Nel gioco nessuno chiama `Services.want(..., "learn")`, quindi gli ordini `teach` occasionali non nascono mai. È anche il motivo per cui le quattro città del passo 3 non hanno lezioni.
- Nel gioco nessuno chiama `Lessons.choose` o `Lessons.start`: nessun ciclo parte. Oggi `lessons.taught` resta vuoto.
- Al passo 4 le lezioni nel gioco nascono solo dai cicli.

## Piano

### A. `_skills_week` a servizi accesi

Per ogni abitante, al posto del solo `Skills.learn(c)`:

1. `c = Skills.choice(...)`, invariata.
2. Se `c` non è vuota, non c'è un ciclo aperto per `c.id` e l'abitante può decidere (vedi «Cicli: inizio, fine, rinnovo»): `Lessons.choose` confronta lo studio da solo e le imprese. Se vince l'impresa, `Lessons.start`. La strada familiare non passa da qui (decisione 1).
3. `Lessons.study(s, port, who, c.id, settimane, 3, c.way)`: per **ogni settimana di calendario** del tratto, prima le ore di lezione fatte in quella settimana, poi il resto fino al tetto di quella settimana con la strada di oggi (`read`, `practice` o `mentor`). Vedi «Tetto settimana per settimana».
4. Per ogni altra abilità con ore in `taught` (un ciclo partito l'anno prima su un'abilità che `choice` ha poi cambiato): `Lessons.study(..., self_source = "")`, cioè solo le ore di lezione, sempre entro il tetto di ciascuna settimana.
5. Chi non ha `c` (poca voglia) e non ha ore in `taught` resta com'è.

Il tetto di 3 ore vale per abilità, qualunque sia la fonte (impresa, familiare, libro, pratica): la stessa abilità non riceve mai lezione più studio oltre 3 ore a settimana, e la stessa ora non viene contata due volte, perché `study` cancella le ore che applica.

#### Tetto settimana per settimana

Il gioco può far passare più settimane in un tratto (`time.days_per_played_day` 14, o un salto). Un tetto aggregato di 3 × settimane non basta: con 14 giorni permetterebbe 4 ore in W1 e 2 in W2. Quindi:

- **Ogni ora sa a che settimana appartiene.** Ogni voce di `taught` porta `week`, la data di inizio della sua settimana di calendario (lunedì), presa dalla prenotazione saldata. Anche gli ordini `teach` occasionali la scrivono, dalla data in cui sono fatti.
- **`study` riceve l'elenco delle settimane del tratto**, non un numero: per ciascuna la data di inizio e quanti giorni del tratto ci cadono (`Calendar.weeks_starting`, già usato da `world.gd`).
- **Per ogni settimana W, da sola:** tetto di W = 3 × giorni di W nel tratto / 7 (3 ore per una settimana intera). Ore di lezione di W applicate = min(lezioni di W, tetto di W). Studio da solo in W = tetto di W − lezioni applicate. Le ore di lezione di W oltre il tetto di W si scartano: non passano a W2.
- **Lo studio di una settimana si applica una volta, quando la settimana è chiusa.** Le ore di lezione di W si conoscono solo a fine W, perché il saldo avviene quando W è finita (`Hours.ended`). Se W fosse studiata a pezzi, un avanzamento a metà settimana applicherebbe già parte dello studio da solo, e la lezione saldata dopo non troverebbe più posto nel tetto. Quindi, a servizi accesi:
  - `_skills_week` non applica lo studio delle settimane ancora aperte: conta solo i giorni del paese vissuti in ciascuna (`lessons.days[inizio]`);
  - all'avanzamento che chiude W (dopo il saldo di W nello stesso tick), applica lo studio di W intero: tetto = 3 × giorni vissuti in W / 7, che fa 3 per una settimana intera e meno solo per la prima settimana del paese, se non comincia di lunedì;
  - poi segna W come studiata (`studied_to`) e la toglie da `lessons.days`.
  - Con un tratto di 7 giorni che parte di lunedì non cambia nulla rispetto al resto del piano: ogni avanzamento chiude una settimana. Con tratti più corti (1-6 giorni) o non allineati, lo studio di W arriva tutto all'avanzamento che la chiude.
- **Le chiamate a `Skills.learn`.** Per ogni settimana chiusa, una chiamata per fonte: al massimo una per le ore di lezione (`mentor` o `course`) e una per lo studio da solo (`read`, `practice` o `mentor` familiare). Mai due chiamate per la stessa fonte e la stessa settimana, anche se W è passata in tre avanzamenti: quelli intermedi non chiamano niente. Un tratto che chiude due settimane fa le chiamate di W1 e poi quelle di W2.
- **La chiusura della settimana non dipende da `Services.week`.** Lo studio di W lo applica `_skills_week`, che gira a ogni avanzamento anche con l'economia vuota. Se `Services.week` salta all'avanzamento che chiude W: W viene studiata lo stesso, con lo studio da solo fino al tetto (in `taught` non ci sono ore di W, perché nessun saldo è avvenuto) e segnata come studiata. Quando l'economia riparte, le sessioni ancora prenotate di W diventano `cancelled_late` (A3): nessun pagamento, nessun apprendimento retroattivo. Nessuna settimana resta sospesa.
- **Una chiamata per fonte e settimana, anche quando due strade hanno la stessa fonte.** La lezione singola d'impresa usa la fonte `mentor`; anche lo studio con un familiare scelto da `Skills.choice` usa `mentor`. Nella stessa settimana le ore si raggruppano per fonte prima della chiamata:
  - ore di lezione e ore con il familiare, entrambe `mentor`, si sommano in una sola chiamata; il totale resta nel tetto della settimana (lezione prima, familiare per il resto);
  - il livello massimo (`by`) della chiamata è il più basso dei due insegnanti, così nessuna ora porta l'allievo oltre il livello di chi gliel'ha data. Tutte le ore valide vengono applicate; si perde solo, per quella settimana, la parte di guadagno che il docente d'impresa, più bravo, avrebbe dato oltre il livello del familiare. Il familiare è per regola almeno 15 punti sopra l'allievo, quindi la perdita è piccola;
  - le fonti diverse restano chiamate separate: `course` (gruppo), `read`, `practice`.
- **Cosa cambia per chi gioca, a servizi accesi.** Con tratti più corti di una settimana, la crescita dello studio da solo arriva a fine settimana invece che a ogni giorno giocato. A servizi spenti nulla cambia.
- **Esito registrato.** `study` restituisce e annota, per settimana, ore di lezione e da solo applicate: è la base dei test e del rapporto.
- A servizi spenti nulla di questo gira: `_skills_week` resta quello di oggi.

### A2. Cicli: inizio, fine, rinnovo

- **Inizio.** Un ciclo parte solo da una decisione dell'abitante in `_skills_week`, mai da solo.
- **Conclusione** (otto settimane fatte). Nessun rinnovo automatico. Nella settimana in cui il ciclo si chiude, l'abitante decide una volta sola, con `Lessons.choose`, se rinnovare. La decisione usa quello che sa ora: il suo livello cresciuto (meno da guadagnare), la fiducia nel docente e i risultati aggiornati da `Lessons.stop`, il budget dell'anno ridotto da quanto ha speso. Se vince ancora l'impresa, parte un ciclo nuovo segnato come rinnovo (`renew_of`); altrimenti torna allo studio di oggi. Se rinuncia, non ci ripensa fino al cambio d'anno.
- **Interruzione** (docente assente o senza tempo, soldi finiti, impresa chiusa, abitante che raggiunge il docente). Nessun ciclo nuovo in automatico, e nessuna decisione di rinnovo: per quella abilità l'abitante torna allo studio di oggi fino al cambio d'anno.
- **Cambio d'anno.** `Skills.choice` può scegliere un'abilità nuova; per qualunque abilità l'abitante può di nuovo decidere.
- Stato nel ciclo: `renew_of` (id del ciclo precedente) e, per abitante e abilità, l'anno dell'ultima rinuncia o interruzione (`lessons.pause`). Un ciclo non si rinnova mai due volte nella stessa decisione, quindi niente corsi perpetui: ogni rinnovo è una scelta nuova che può perdere contro lo studio da solo.

### A3. Economia ferma e sessioni arretrate

**Come funziona oggi il tempo delle lezioni.** Al tick che chiude la settimana W succede, in quest'ordine:

1. `Services.week` chiama `Lessons.settle`, che salda le sessioni di W (`Hours.ended`: inizio + 7 ≤ data); poi `Hours.advance` toglie W dal registro;
2. `_skills_week` applica lo studio di W: prima le ore di lezione di W, poi il resto fino a 3.

Quindi le lezioni di W entrano nello studio di W, non in quello della settimana dopo.

**Il problema.** Se a quel tick `Services.week` salta (economia vuota), il passo 2 gira lo stesso: lo studio di W è già fatto, con 3 ore da solo. Se al tick successivo le sessioni di W venissero saldate come fatte, le loro ore finirebbero nello studio della settimana dopo, o sopra le 3 ore di W.

**La regola.** Una settimana il cui studio è già stato applicato è chiusa anche per le lezioni.

- `_skills_week` segna la data fino a cui ha applicato lo studio: `lessons.studied_to`, la data del tick.
- In `Lessons.settle`, una settimana W con inizio + 7 ≤ `studied_to` è arretrata. Le sue sessioni ancora «booked» si chiudono come **annullate per economia ferma** (`cancelled_late`):
  - nessun pagamento e nessuna ora in `taught`;
  - fasce liberate e ore del docente restituite con `Crew.unbook` (il monte ore di quella settimana, se il manager non l'ha già azzerato);
  - il ciclo non perde la settimana: `weeks_left` non scende, `h_done` non sale;
  - non è colpa di nessuno: niente fiducia persa, il ciclo non si ferma.
- Le sessioni di una settimana non ancora studiata si saldano con la regola di sempre (presenza per tutto l'intervallo, fascia ancora sua, pagamento possibile).

**Le sei garanzie.**

| Garanzia | Come |
|---|---|
| 1. Ogni sessione conserva la settimana originale | La prenotazione sta in `hours.weeks[inizio]` e nel ciclo sotto `weeks[inizio]`; il saldo legge solo quella chiave |
| 2. Una sessione finita non occupa fasce nelle settimane dopo | Le fasce sono per settimana (`weeks[inizio].slots`); `Hours.advance` toglie la settimana intera dopo il saldo |
| 3. Il saldo ritardato avviene una volta | `settle` tocca solo sessioni «booked»; `Hours.close` le chiude come done, missed o cancelled_late; la settimana sparisce con `advance` |
| 4. Pagamento e apprendimento non duplicati | Pagamento e scrittura in `taught` avvengono solo nel saldo, una volta per sessione; `study` cancella le ore che applica; le sessioni arretrate non pagano e non insegnano |
| 5. Le ore arretrate non superano le 3 ore | Le sessioni arretrate non producono ore. Le ore in `taught` portano la loro settimana e si applicano solo nel tetto di quella settimana; quelle di una settimana già studiata si scartano (D) |
| 6. Rinnovo o interruzione non cancellano sessioni svolte | Le ore già in `taught` restano finché `study` non le applica, anche se il ciclo si è chiuso; `stop` non tocca `taught` né le settimane saldate; il registro della formazione resta |

**Test.**

1. Una settimana senza `Services.week`, poi una normale: la sessione della settimana ferma è `cancelled_late`, nessun pagamento, abilità cresciuta solo delle 3 ore da solo; la sessione della settimana dopo si salda normalmente; `weeks_left` scende di uno solo.
2. Due e tre settimane consecutive senza `Services.week`: tutte le sessioni arretrate annullate una volta, nessuna fascia occupata nelle settimane successive.
3. Ripresa dell'economia con più sessioni arretrate e una normale: un solo pagamento (quello normale), una sola scrittura in `taught`.
4. Saldo ripetuto (`settle` chiamato due volte sulla stessa settimana): nessun effetto la seconda volta.
5. Tetto: in ogni settimana del recupero, lezione più studio per abilità ≤ 3 ore, controllato sull'esito per settimana di `study` e sulle chiamate a `Skills.learn`.
6. Ciclo chiuso o interrotto con ore fatte non ancora studiate: le ore vengono applicate allo studio successivo, una volta.
7. Prenotazioni senza saldo: nessuna crescita di abilità (prova in negativo).
8. Tratto di 14 giorni, lezioni asimmetriche: W1 con 2 sessioni saldate (4 ore), W2 con nessuna. Atteso: W1 = 3 ore di lezione e 0 da solo (1 ora di lezione scartata), W2 = 3 da solo; mai 4 ore in W1. Variante: W1 con 2 ore, W2 con 2 ore, ciascuna completata a 3 con lo studio da solo.
9. Tratto di 14 giorni che non comincia di lunedì: chiude la settimana in corso, che riceve il suo studio intero, e apre la successiva, che resta in `lessons.days` fino alla sua chiusura. Solo la prima settimana del paese, se comincia a metà, ha un tetto ridotto (3 × giorni / 7).
10. Salvataggio intermedio: `taught` con ore di due settimane, W1 già studiata (data prima di `studied_to`) e W2 no. Atteso dopo il caricamento e il primo `_skills_week`: le ore di W1 scartate senza pagamento né apprendimento; le ore di W2 applicate una volta, nel tetto di W2.
11. Stessa settimana in tre avanzamenti (3, 2 e 2 giorni), con una sessione saldata alla chiusura. Atteso: i primi due avanzamenti non chiamano `Skills.learn` per W e non toccano le abilità; il terzo chiama una volta la fonte della lezione e una volta lo studio da solo; lezione + studio = 3 ore esatte; nessuna ora applicata due volte; `taught` di W vuoto alla fine. Varianti: lezione non fatta (3 ore da solo in una chiamata); salvataggio e caricamento tra il secondo e il terzo avanzamento, con lo stesso esito.
12. Economia vuota all'avanzamento che chiude W: `Services.week` non gira, `_skills_week` sì. Atteso: W studiata con 3 ore da solo, una chiamata; W segnata come studiata; all'avanzamento dopo, con l'economia di nuovo piena, le sessioni di W sono `cancelled_late`, nessun pagamento, nessuna ora aggiunta a W né alla settimana dopo.
13. Lezione singola d'impresa (`mentor`, docente a 80) e familiare scelto da `Skills.choice` (`mentor`, livello 60) nella stessa settimana, allievo a 30, una sessione da 2 ore. Atteso: una sola chiamata `mentor` per W con 3 ore e `by` 60; nessuna seconda chiamata `mentor`; abilità mai sopra 60 per effetto di W. Variante: lezione di gruppo (`course`) e familiare (`mentor`): due chiamate, 2 + 1 ore, ciascuna con il suo livello.

**Limite dichiarato.** Con l'economia ferma una lezione prenotata non conta, anche se docente e allievo erano liberi. È voluto: quella settimana è già stata studiata, e senza economia non c'è pagamento. Nel gioco normale l'economia non è vuota dopo la nascita del paese; il caso riguarda salvataggi rotti o test.

### B. Interruttore

- Il ramo nuovo gira solo se `enterprise.services` è vero e `enterprise.work` esiste. Il controllo non deve passare da `services_on()`, che a servizi accesi crea lo stato: serve una lettura senza effetti.
- A servizi spenti `_skills_week` esegue esattamente le righe di oggi, nello stesso ordine e con gli stessi argomenti. Prova: impronte e livelli dei quattro paesi identici a `06e3c3d`.

### C. Giocatore

- Non passa da `Skills.choice`, `free_for` lo esclude sempre e nessun ciclo può avere il giocatore come allievo o docente. Il passo 4 non tocca `_train`, `_mentor` né il menu delle abilità.
- Controllo da aggiungere: `Lessons.start` rifiuta `PLAYER_ID` come allievo, e `Lessons.teacher` lo esclude.

### D. Salvataggi

- `lessons.days` (giorni vissuti per settimana aperta) si salva come il resto; un salvataggio senza la chiave riparte contando da zero i giorni della settimana in corso, e quella settimana ha il tetto ridotto. Succede una volta, al primo caricamento dopo il passo 4.
- Salvataggio senza `lessons`: `study` e `settle` lo trattano come vuoto; lo stato nasce solo quando parte il primo ciclo.
- Ore in `taught` di un abitante morto o partito: si scartano al primo `_skills_week`, senza insegnare.
- Ore in `taught`, sempre con la loro settimana (`week`). Tre casi, senza ambiguità:
  - **settimana già studiata** (`week` + 7 ≤ `studied_to`): le ore si scartano; niente pagamento retroattivo, perché il pagamento è già avvenuto al saldo e non si ripete, e niente apprendimento;
  - **settimana non ancora studiata**: le ore si applicano al primo `_skills_week`, una volta, nel tetto di quella settimana;
  - **ciclo concluso o interrotto**: le ore già saldate restano valide e seguono una delle due regole sopra; la fine del ciclo non le cancella.
- Voce di `taught` senza `week`: può esserci solo in un salvataggio fatto a servizi accesi tra il passo 3 e il passo 4, e nel gioco di allora `taught` restava sempre vuoto (nessun ordine `teach` e nessun ciclo). Se capita lo stesso, la voce si scarta: senza settimana non si può rispettare il tetto. Lo conta il rapporto.
- Questa regola e la A3 sono la stessa: una settimana già studiata è chiusa per le lezioni. A3 riguarda le sessioni ancora prenotate, D le ore già saldate.
- Cicli aperti di un'impresa chiusa o di un docente sparito: già fermati da `Lessons.book` (`firm_gone`, `gone`).
- `work.v` resta 3: i campi nuovi sono facoltativi.

### E. File

| File | Cosa |
|---|---|
| `scripts/world/world.gd` | `_skills_week`: ramo a servizi accesi (A), pulizia di `taught` per chi non c'è più |
| `scripts/world/enterprise_desk.gd` | Una funzione senza effetti che dice se i servizi sono accesi; un passaggio verso `lessons.gd` con il port |
| `scripts/enterprise/lessons.gd` | Esclusione del giocatore; nessun altro cambiamento previsto |
| Test | Prova 16 nel gioco vero; servizi spenti identici; nessun apprendimento da sola prenotazione; salvataggi vecchi e incompleti |

## Verifica proposta

- Due anni di gioco (104 giorni giocati da 7 giorni) in quattro paesi a servizi accesi e quattro a servizi spenti. Spenti: impronte identiche a `06e3c3d` e livelli di abilità identici. Accesi: cicli partiti, rinnovati e interrotti; sessioni fatte, mancate e `cancelled_late`; ore applicate per abilità e settimana, mai oltre 3; chiamate a `Skills.learn` per fonte e settimana, mai più di una.

- Suite completa, A/B/C invariati.
- Servizi spenti: quattro paesi con impronte identiche a `06e3c3d` e livelli di abilità identici.
- Servizi accesi, due anni di gioco: quanti cicli partono, quante sessioni fatte e mancate, ore applicate per abilità e settimana (mai oltre 3), nessuna abilità che cresce in una settimana senza lezione fatta né studio.
- Prova in negativo: prenotare senza saldare non deve far crescere nulla.

## Decisioni approvate (9 dicembre 2026)

| Decisione | Esito |
|---|---|
| Apprendimento familiare invariato, sempre entro le 3 ore a settimana per abilità | Approvata |
| Cicli solo tramite imprese | Approvata |
| Nessun rinnovo automatico | Approvata |
| Rinnovo possibile solo con una nuova decisione esplicita | Approvata |
| Il docente non impara insegnando; può migliorare con il suo studio, entro il tetto | Approvata |

| Nessun nuovo ciclo dopo rinuncia o interruzione fino al cambio d'anno | Approvata |
| Giocatore escluso dai cicli | Approvata |
| `skills.gd` e `skills.json` invariati, salvo necessità emersa nell'implementazione | Approvata |
| Tetto di 3 ore verificato settimana per settimana, anche con tratti di più settimane | Richiesta, nel piano (A, «Tetto settimana per settimana») |
| Ore saldate con la loro settimana: scartate se la settimana è già studiata, applicate nel suo tetto se non lo è | Richiesta, nel piano (D) |
| Tetto cumulativo tra avanzamenti della stessa settimana, una chiamata a `Skills.learn` per fonte e settimana | Approvata (A, studio a settimana chiusa; test 11) |
| Chiusura della settimana anche senza `Services.week` | Richiesta, nel piano (A; test 12) |
| Fonti uguali da due strade raggruppate in una chiamata, livello massimo del docente più basso | Richiesta, nel piano (A; test 13) |

Le regole di dettaglio di inizio, fine e rinnovo sono in A2.

## Proposte di partenza (storia)

1. **Strada «familiare».** `Skills.choice` ha già la strada `mentor` con un familiare, gratuita e senza orari. Anche `Lessons.ways` ha una strada `family`, che prenota le ore del familiare nel registro. Proposta: nel gioco la strada familiare resta quella di oggi, e `Lessons` apre cicli solo con le imprese. Così il passo 4 non cambia il comportamento delle famiglie. In alternativa, i cicli familiari passano dal registro, ma diventano un cambiamento di comportamento da misurare.
2. **Dopo la fine di un ciclo.** Quando un ciclo finisce o si ferma, la settimana dopo `choice` dà la stessa abilità (cambia solo una volta l'anno) e potrebbe ripartire subito un nuovo ciclo. Proposta: niente nuovo ciclo d'impresa per la stessa abilità fino al cambio d'anno. Alternativa: una pausa fissa di alcune settimane.
3. **Ore insegnate dal docente.** Oggi chi insegna non impara nulla dalla lezione. Proposta: resta così.
