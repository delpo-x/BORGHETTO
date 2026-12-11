# Borghetto, P2 passo 5: piano tecnico definitivo delle serate d'impresa

**Revisione 4 documentale, 11 dicembre 2026.** Base: `fase2/servizi` a `12b66d6`.

Questa revisione integra le decisioni A1-A15 approvate l'11 dicembre 2026 (`P5_TRIAGE_AMBIGUITA.md`, sezione «Decisioni del secondo esame»). Non cambia codice e non riapre decisioni già prese. Dove questo piano e il triage divergono, vale il triage. La revisione 3 con le correzioni documentali è in `P5_PIANO_TECNICO_v3_corr.md`.

Specifica: `P5A_PROPOSTA_TECNICA.md`, revisione 3 congelata, con l'emendamento approvato alla sezione 3.7 e al test E19 e con le due note di rimando approvate (A2 nella sezione 4, A4 nella sezione 6). **Per blocchi, file e test vale questo piano**: i test della sezione 5 della specifica sono il requisito minimo, quelli della sezione 7 di questo piano la versione vincolante.

Revisioni precedenti di questo piano: `P5_PIANO_TECNICO_v1.md`, `P5_PIANO_TECNICO_v2.md` e la bozza della revisione 3, `P5_PIANO_TECNICO_v3_bozza.md`.

**Stato delle autorizzazioni**

| Voce | Stato |
|---|---|
| Specifica P5-A rev. 3 | Congelata; ammesse solo le note di rimando A2 e A4 |
| Sezione 3.7 della specifica (versione 4) | Approvata |
| Divisione di B4 in B4a e B4b | Approvata |
| Sequenza B0, B4a, B1, B2, B3, B4b, B5 | Approvata |
| Sezione 2 (migrazione e registro), con il test 2 rafforzato | Approvata |
| Protocollo ridotto di B0 (15 esecuzioni) | Approvato l'11 dicembre 2026 |
| Protocollo di B5 (66 esecuzioni: B5-a 15, B5-b 51) | Approvato l'11 dicembre 2026 |
| Versione 4: `enterprise.v`, `ENTERPRISE_VERSION`, `work.v`, `evenings` vuoto, copia `pre-serate` | Approvata; condizione della copia corretta da A1 |
| Decisioni A1-A15 | Approvate l'11 dicembre 2026 |
| B0 | Autorizzato l'11 dicembre 2026; misure concluse, rapporto in preparazione |
| B4a | In attesa dell'esame del rapporto di B0; autorizzazione separata |
| B1-B5 | Non autorizzati |
| Codice dei blocchi successivi a B0 e commit | Non autorizzati |
| Modifiche a D-179, D-181a, P2 consolidato | Non autorizzate |
| Merge, push, pubblicazione | Esclusi |

Marche: [V] verificato sul codice, [D] dedotto, [P] proposta.

**Correzioni documentali dell'11 dicembre 2026** (chieste dal committente prima di B4a, nessuna modifica al codice):

1. la costante `ENTERPRISE_VERSION` è sempre aggiornata; solo le modifiche allo stato del salvataggio dipendono da `services_on()` (sezione 3.4 e sezione 8);
2. la chiusura `missed` passa in B2, con un nuovo test E28; B4b contiene solo test di persistenza e caricamento (E17, E18), quindi le impronte di B3 e B4b restano identiche.

La revisione approvata prima di queste correzioni è in `P5_PIANO_TECNICO_v3_def.md`.

**Novità della revisione 4 (decisioni A1-A15)**

| Decisione | Dove nel piano |
|---|---|
| A1: `work` non esiste con i servizi spenti; copia `pre-serate` anche senza `work`; motivo corretto di `Stock.VERSION` | 2.1, 3.2, 3.3, 3.5 (E19c, E19d), B4a (M4) |
| A2, A4: note di rimando nella specifica | Intestazione; specifica, sezioni 4 e 6 |
| A3: `Evenings.settle` prima del controllo sull'economia, con sequenza vincolante | 4, B2, 8 |
| A5: B5 in due parti, 66 esecuzioni, gruppi T1-T4 | B0, B5 |
| A6: criteri finali espliciti | 9 |
| A7: tabella delle autorizzazioni | Intestazione |
| A8: E11 in B2 verifica mance e giri; E12 i conti d'impresa | B2, B3, 7 |
| A9: persistenza del prezzo spostata da E21 a E17 | B3, B4b, 7 |
| A10: formula del prezzo in B1 (E21a), invarianza in B3 (E21b) | B1, B3, 7 |
| A11: performer assente = `cancelled`; `booked` a settimana finita = `missed` | B2, 7 |
| A12: soak di 260 giorni con salvataggi e ricaricamenti periodici | B4b |
| A13: `slot_only` delle lezioni, da verificare sul codice prima di B1 | B1 |
| A14: pulizia di `audience` in `Evenings.settle` | B2 |
| A15: misure del bilancio raccolte e riportate in B5 (M6) | B3, B5 |
| Test rafforzati E1, E2, E6, E23, E28 | B1, B2, 7 |

**Novità della revisione 3 definitiva**

- Sequenza B0, B4a, B1, B2, B3, B4b, B5 applicata alle dipendenze (sezione 4), ai blocchi (sezione 5), ai file (sezione 6) e ai test (sezione 7). B4 non compare più come blocco unico.
- Il test 2 di B0 dimostra che il registro è stato davvero inizializzato (sezione 2.4).
- Le responsabilità delle due versioni sono separate (sezione 3.2).
- La copia `pre-serate` viene verificata anche dopo un secondo salvataggio (E19c).
- Il protocollo di misura conserva i tempi grezzi e separa 104 e 260 giorni (sezione 5).
- `Stock.VERSION` resta 3, perché l'impronta dei servizi spenti contiene lo stato `work` (sezione 3.3). **Motivo superato dalla revisione 4 (A1): vedi la sezione 3.3.**

## 1. Regole che valgono per ogni blocco

1. **Servizi spenti** (`enterprise.services = false`, l'interruttore di `EnterpriseDesk.services_on()`).
   - Impronte a 104 giorni identiche in tutti i blocchi: `9a0d8e12c541`, `3c2223d6444e`, `60cdc969b4a5`, `83181ce6a52c`.
2. **Servizi accesi.**
   - Impronte a 260 giorni di riferimento fino a B0: `5d4679ab4198`, `581420c5076a`, `59c8011263d1`, `142fb0e68e3d`.
   - B4a le cambia, solo per versioni ed `evenings` vuoto.
   - Le nuove impronte diventano il riferimento di B1, B2 e B3 (sezione 4).
   - Ogni differenza va spiegata prima del commit.
3. **Prove A, B e C** invariate rispetto al blocco precedente, tranne le voci previste dal blocco, spiegate una per una.
4. **Test di D-175 e D-176** (`test_art.gd`) invariati.
   - Restano invariate anche le esibizioni del giocatore (`art_desk.gd:142` e `:234`).
5. **Fuori perimetro:**
   - D-179, D-181a e D-180 (`firm_room`, `capacity`);
   - `career.gd`, `skills.gd` e `skills.json`;
   - P1 e le regole consolidate di P2 (lezioni, registro, 4C);
   - unica eccezione: l'emendamento sulla versione 4, solo in B4a;
   - `enterprise.services` resta `false` in `config.json`.
6. **Denaro:** nessuna somma creata o persa.
   - Unica eccezione: i flussi `OUTSIDE` dei turisti, che esistono già.
7. **Strumentazione** solo nella copia esterna, mai nel repository.
8. **Prima di ogni commit:**
   - ricerca di segreti e indirizzi email nel diff;
   - i 3 file `art_ref/*.png.import` restano fuori;
   - aislop prima del rilascio.
9. Se un controllo non coincide ci si ferma: niente correzioni improvvisate per inseguire un numero.

## 2. Migrazione e registro: come funziona oggi [V]

### 2.1 Il flusso

`EnterpriseDesk._services_week` (`enterprise_desk.gd:509-512`):

```
if not services_on() or _work().is_empty() or w.economy.is_empty(): return
Services.week(w.enterprise, _work(), caps, port)
Founder.week(...)
```

- Con i servizi spenti `Services.week` non viene mai chiamata.
- **Correzione A1.** Con i servizi spenti lo stato `work` **non esiste**. Lo crea `EnterpriseDesk.services_on()` (`enterprise_desk.gd:444-460`) solo con i servizi accesi, alla prima chiamata, con `Stock.empty()` (`v = Stock.VERSION = 3`, nessun `hours`), insieme a `moves = []` ed `enterprise.v = 2` (3 con i prodotti). Con i servizi spenti `services_on()` torna `false` prima di quelle righe [V]. Verificato anche sul salvataggio di B0 a servizi spenti: `enterprise.v = 1`, nessuna chiave `work` [V].
- Tre stati da non confondere: `work` assente (paese solo a servizi spenti); `work` appena creato (`Stock.empty()`, prima della prima settimana); `work` in uso (con `hours`). Un `work` uguale a `{}` non nasce mai dal codice.

`Services.week` (`services.gd:77-83`):

```
1. if not Hours.off:
2.     if int(s.get("v", 2)) < 3: s["v"] = 3      ← la migrazione: due righe
3.     Lessons.settle(reg, s, caps, port)
4.     Hours.advance(s, port)                     ← qui nasce "hours"
5. prodotti (P1), poi la settimana di ogni impresa, ...
```

### 2.2 La migrazione non crea il registro

- La migrazione sono solo le due righe del punto 2: alzano `v` a 3.
- `hours` nasce in `Hours.advance`, attraverso `Hours.ensure` (`hours.gd:30-31` e `:36-39`), dopo `Lessons.settle`.
- `Hours.advance` torna subito, senza scrivere niente, se `Hours.off` è vero.
- `Hours.off` è un interruttore solo per i test (`hours.gd:22-23`), non quello dei servizi.

### 2.3 Posizione di `Services.migrate(s)` in B0 [P]

```gdscript
## A work state of an older version, raised to the current one. Changes only
## "v": the register is made by Hours.advance, in its place. Idempotent.
static func migrate(s: Dictionary) -> void:
	if int(s.get("v", 2)) < 3:
		s["v"] = 3
```

In `week` prende il posto delle due righe, nello stesso punto:

```
if not Hours.off:
    migrate(s)
    Lessons.settle(reg, s, caps, port)
    Hours.advance(s, port)
```

- L'ordine rispetto a `Lessons.settle`, `Hours.advance`, prodotti e imprese resta identico.
- `migrate` non crea `hours`.
- Con i servizi spenti, o con `Hours.off` vero, `migrate` non viene chiamata. Succede lo stesso oggi con le due righe.

### 2.4 I due test di B0

Vanno in `tests/unit/test_services.gd`.

**Nota della revisione 4.** I test scritti in B0 (non ancora committati) sono `test_v2_work_state_moves_to_v3_and_nothing_else` e `test_v2_week_makes_the_register_after_the_migration`. Il testo qui sotto è lo schema approvato; il riferimento è il testo nel repository.

```gdscript
## A D-181a work state (v 2, no register) moves to version 3: only "v" changes,
## everything else is exactly as it was; a second migration changes nothing.
func test_v2_work_state_moves_to_v3_and_nothing_else() -> void:
	var s := Stock.empty()
	# filled with a firm, crew, book, moves and orders through the helpers
	# the file already uses (Manager.found and the fake town)
	s["v"] = 2
	s.erase("hours")
	var before: Dictionary = s.duplicate(true)
	Services.migrate(s)
	assert_eq(int(s["v"]), 3, "versione 3")
	assert_false(s.has("hours"), "la migrazione non crea il registro")
	var a := s.duplicate(true)
	var b := before.duplicate(true)
	a.erase("v")
	b.erase("v")
	assert_eq(JSON.stringify(a, "", true), JSON.stringify(b, "", true), "tutto il resto identico")
	var once := JSON.stringify(s, "", true)
	Services.migrate(s)
	assert_eq(JSON.stringify(s, "", true), once, "seconda migrazione: nessun cambiamento")


## In the week, the register is born after the migration, empty, in Hours.advance.
func test_v2_week_makes_an_empty_register_after_the_migration() -> void:
	var s := Stock.empty()
	s["v"] = 2
	s.erase("hours")
	Services.week(reg, s, caps, port)  # file helpers: town without firms
	assert_eq(int(s["v"]), 3)
	assert_true(s.has("hours"), "registro creato da Hours.advance")
	var h: Dictionary = s["hours"]
	for k: String in ["next", "upto", "weeks"]:
		assert_true(h.has(k), "chiave del registro: " + k)
	# Hours.advance opens one week per 7 days of the stretch, from port.date()
	var first := int(port.date())
	var want := maxi(1, roundi(float(port.weeks())))
	assert_eq((h["weeks"] as Dictionary).size(), want, "settimane aperte attese")
	assert_true((h["weeks"] as Dictionary).has(str(first)), "la prima settimana attesa c'è")
	assert_eq(int(h["upto"]), first + 7 * (want - 1), "upto all'ultima settimana aperta")
	for k: String in h["weeks"]:
		var wk: Dictionary = h["weeks"][k]
		for key: String in ["start", "load", "slots", "books", "unplaced"]:
			assert_true(wk.has(key), "chiave della settimana: " + key)
		assert_eq(int(wk["start"]), int(k), "start coerente con la chiave")
		assert_eq((wk["books"] as Dictionary).size(), 0, "nessuna prenotazione")
		assert_eq((wk["load"] as Dictionary).size(), 0, "nessun carico")
```

- Il primo test confronta l'intero stato ed esclude solo `v`, perché `migrate` non tocca nient'altro.
- Il secondo test non si limita a dire che non ci sono prenotazioni, cosa vera anche per un registro senza settimane: verifica l'esistenza di `hours`, le chiavi `next`, `upto` e `weeks`, il numero e la data delle settimane aperte secondo la regola di `Hours.advance` (`hours.gd:43-47`) e le cinque chiavi di ogni settimana, con `books` e `load` vuoti.

## 3. Versione 4 in B4a [V + emendamento approvato]

### 3.1 Il controllo che protegge i salvataggi

- `world_save.gd:85` rifiuta un salvataggio con `enterprise.v` maggiore di `ENTERPRISE_VERSION`, che oggi vale 3.
- `work.v` è interno: nessuno lo controlla.
- `enterprise.v` vale 2 con i servizi e 3 con i prodotti (`enterprise_desk.gd:457-459`).
- Le copie permanenti si fanno al caricamento, in `world.gd:1111-1115`, prima di ogni modifica.
  - Usano `WorldSave.keep_copy`, che non sostituisce mai una copia esistente (`world_save.gd:58-59`).

### 3.2 Le modifiche di B4a

| # | Dove | Cosa | Quando |
|---|---|---|---|
| 1 | `world_save.gd` | `ENTERPRISE_VERSION := 4` | sempre, perché è il limite di lettura |
| 2 | `world.gd`, accanto alle tre copie esistenti | `keep_copy(file, "<salvataggio>.pre-serate-<seed>")` | al caricamento, prima di ogni modifica; solo con i servizi accesi e il **file salvato** con `enterprise.v` minore di 4 (o assente). **Non si richiede la chiave `work`** (A1) |
| 3 | `enterprise_desk.gd`, accanto all'innalzamento a 3 | `enterprise.v` a 4 | solo con i servizi accesi |
| 4 | `services.gd`, in `migrate` | `work.v` da 3 a 4, nasce `evenings` vuoto | solo con i servizi accesi, nella settimana, nello stesso punto di B0 |

**Due versioni, due responsabilità distinte:**

| | `work.v` (stato interno) | `enterprise.v` (compatibilità del salvataggio) |
|---|---|---|
| A cosa serve | Dice quale forma ha lo stato di lavoro delle imprese | Dice quale gioco può leggere il salvataggio; il controllo è `world_save.gd:85` |
| Chi la cambia | Solo `Services.migrate(s)`, in `services.gd` | Solo `EnterpriseDesk`, al caricamento, in `enterprise_desk.gd`, accanto all'innalzamento a 3 |
| Quando | Nella settimana, prima di `Lessons.settle`, solo con i servizi accesi | Al caricamento, dopo la copia `pre-serate` fatta da `world.gd`, solo con i servizi accesi |
| Cosa scrive | `work.v` a 4 e `work.evenings` vuoto | Solo `enterprise.v` a 4 |
| Cosa non fa | Non tocca `enterprise.v`, né il registro, né le imprese | Non tocca `work`, quindi non crea `evenings` |

- `evenings` nasce **solo** in `Services.migrate`.
- `enterprise.v` cambia **solo** in `EnterpriseDesk`.
- `ENTERPRISE_VERSION` è una costante di lettura di `world_save.gd` e non scrive stato.
- L'ordine al caricamento è: copia `pre-serate`, poi `enterprise.v`; la prima settimana porta poi a `work.v` ed `evenings`.
- **Caso C5 (A1): paese giocato a servizi spenti e riaperto a servizi accesi.** Il file non ha `work`. Al caricamento nascono `pre-servizi` (regola esistente) e `pre-serate`, entrambe identiche byte per byte al file originale; poi `services_on()` crea `work` v3 ed `enterprise.v` passa a 4; la prima settimana porta `work.v` a 4 con `evenings` vuoto. Due copie identiche sono innocue.
- Casi di riferimento C1-C7: `P5_TRIAGE_AMBIGUITA.md`, sezione 3.1.

`evenings` vuoto ha la forma `{"booked": {}, "audience": {}}`. Sono le chiavi che useranno B1 e B2; B4a non scrive altro.

### 3.3 `Stock.VERSION` non cambia

Questa è una correzione rispetto alla revisione 2.

**Motivo corretto dalla revisione 4 (A1).** La revisione 3 diceva che `Stock.VERSION` entra nelle impronte a servizi spenti: è falso, perché con i servizi spenti `work` non esiste. Il motivo valido è questo:

- se `Stock.VERSION` fosse 4, un paese nuovo a servizi accesi avrebbe `work` già v4 senza passare da `migrate`;
- `evenings` avrebbe allora due punti di nascita (`Stock.empty` e `migrate`), contro la regola «`evenings` nasce solo in `migrate`» (3.2);
- le impronte accese cambierebbero in B4a per una via non prevista.
- Quindi `Stock.VERSION` resta 3. Solo `migrate`, che gira solo con i servizi accesi, porta `work.v` a 4. Le impronte spente non dipendono da `Stock.VERSION`.
- La revisione 2 elencava `stock.gd` fra i file di B4: adesso non c'è più.

### 3.4 Le cinque condizioni del committente

| Condizione | Come si rispetta | Verifica |
|---|---|---|
| Copia `pre-serate` prima della prima modifica, mai sovrascritta | Si fa al caricamento, prima dell'innalzamento di `enterprise.v` e della prima settimana; `keep_copy` non sostituisce copie esistenti | E19c |
| Solo `evenings` vuoto e versioni | `migrate` aggiunge una chiave vuota e cambia `work.v`; `enterprise_desk` cambia solo `enterprise.v` | E19a |
| Nessun comportamento dei blocchi successivi | B4a non chiama niente di nuovo; nessuno legge `evenings` | Impronte accese diverse solo nelle versioni e in `evenings`, confrontando lo stato |
| Servizi spenti senza stato nuovo | `ENTERPRISE_VERSION := 4` è una costante globale, sempre aggiornata: è solo il limite di lettura e non scrive stato. Sono condizionate a `services_on()` le tre modifiche allo stato del salvataggio: copia `pre-serate`, `enterprise.v` e `work.v` con `evenings`. `Stock.VERSION` resta invariato | Impronte spente identiche; E19d |
| Il gioco precedente rifiuta la v4 anche senza serate | `enterprise.v = 4` appena i servizi sono accesi, anche senza serate; il gioco precedente ha `ENTERPRISE_VERSION = 3` | E19b |

### 3.5 I test di B4a: E19 in quattro parti

- **E19a, migrazione da v3 a v4:**
  - nasce solo `evenings` vuoto;
  - `work.v` diventa 4;
  - il resto è identico byte per byte;
  - una seconda migrazione non cambia nulla;
  - un salvataggio v2 arriva a v4 passando per v3, e il registro lo crea sempre `Hours.advance`.
- **E19b, rifiuto:**
  - un salvataggio con `enterprise.v = 4` ed `evenings` vuoto viene rifiutato con `ENTERPRISE_VERSION = 3`;
  - con `ENTERPRISE_VERSION = 4` viene letto;
  - lo schema è quello di `test_notice_is_saved_and_newer_saves_are_refused`.
- **E19c, copia `pre-serate`:**
  - nasce una sola volta, prima della prima modifica;
  - il contenuto è uguale byte per byte al salvataggio prima della conversione;
  - dopo un secondo salvataggio e un secondo caricamento la copia è ancora identica all'originale (confronto byte per byte e dell'impronta del file);
  - **caso C5 (A1):** con un file senza `work` e i servizi accesi nascono `pre-servizi` e `pre-serate`, entrambe identiche al file originale.
- **E19d, servizi spenti:**
  - con un file con `work` (C2): `enterprise.v` e `work.v` restano invariati, non nasce `evenings`;
  - con un file senza `work` (C1, A1): non nasce la chiave `work`, `enterprise.v` resta invariato;
  - in entrambi i casi non nasce nessuna copia.

## 4. Sequenza e dipendenze (approvate)

```
B0   migrate (solo v a 3) + 2 test + misure di riferimento
 └─ B4a  versione 4: ENTERPRISE_VERSION, enterprise.v, work.v, evenings vuoto, copia pre-serate, E19
     └─ B1   evenings.gd: proposta e prenotazione (scrive evenings.booked)
         └─ B2   esecuzione e pubblico (evenings.audience, estate["gig"]); Evenings.settle (missed, pulizia audience)
             └─ B3   contabilità
                 └─ B4b  persistenza: E17, E18, soak di 260 giorni con salvataggi e ricaricamenti
                     └─ B5   B5-a (15 esecuzioni, confronto con B0) e B5-b (51 ripetizioni); bilancio (M6)
```

- **B4a dopo B0:** estende `migrate`, che nasce in B0.
- **B4a prima di B1:** B1 è il primo blocco che scrive dati delle serate. Dopo B4a, ogni salvataggio che può contenere quei dati ha `enterprise.v = 4` e la copia `pre-serate` esiste già.
- **B4b dopo B3:** E17 ed E18 caricano serate prenotate, con il biglietto salvato, eseguite o perse. Servono quindi B1, B2 e B3.

### Impronte di riferimento per blocco

| Blocco | Servizi spenti | Servizi accesi |
|---|---|---|
| B0 | Identiche al riferimento storico | Identiche al riferimento storico |
| B4a | Identiche | **Cambiano** solo in `enterprise.v`, `work.v` ed `evenings` vuoto. Diventano il «riferimento B4a» |
| B1 | Identiche | Identiche al riferimento B4a: il gioco non chiama ancora `Evenings` |
| B2 | Identiche | Identiche al riferimento B4a se non ci sono imprese con `entertain`; se cambiano, ci si ferma |
| B3 | Identiche | Come B2 |
| B4b | Identiche | Identiche a B3, perché il blocco aggiunge solo test |
| B5 | Identiche | Si misurano |

### Che cosa cambia nel comportamento

| Blocco | Servizi accesi | Servizi spenti |
|---|---|---|
| B0 | Niente | Niente |
| B4a | Solo lo stato salvato: versioni e una chiave vuota | Niente |
| B1 | Niente | Niente |
| B2 | Solo se ci sono imprese con `entertain` | Niente |
| B3 | Come B2 | Niente |
| B4b | Niente: solo test | Niente |
| B5 | Niente | Niente |

## 5. I blocchi

### B0: migrazione e misure di riferimento

**File:**
- `scripts/enterprise/services.gd` (sezione 2.3);
- `tests/unit/test_services.gd` (sezione 2.4).

Nient'altro.

**Protocollo di misura ridotto, approvato l'11 dicembre 2026 ed eseguito.** Sostituisce il protocollo di 64 esecuzioni della revisione 3; le ripetizioni rinviate sono in B5-b.
- Si lavora fuori dal repository, con `tools/enterprise_eval` in copia esterna.
- Un solo processo Godot alla volta, macchina scarica.

| Gruppo | Durata | Servizi | Seed | Ripetizioni | Esecuzioni | Misure |
|---|---|---|---|---|---|---|
| 1 | 104 | spenti | 1-4 | 1 | 4 | M1, M2, M5 |
| 2 | 104 | accesi | 1-4 | 1 | 4 | M2, M5 |
| 3 | 260 | accesi | 1-4 | 1 | 4 | M1, M3 |
| 4 | 260 | spenti | 1 | 1 | 1 | M5 |
| 5 | M4: 104 spenti, poi 7 accesi | spenti, accesi | 1 | 1 | 2 | M4 (verifica, non tempi) |
| | | | | **Totale** | **15** | |

- **M1:** impronte uguali alla sezione 1 (104 giorni spenti, 260 giorni accesi).
- **M2, M3:** tempi, esplorativi e non statistici; si conservano tutti i tempi grezzi e si segnalano le anomalie.
- **M4:** salvataggio di partenza con `work` v2, ricavato dal salvataggio a servizi accesi di 104 giorni, seed 1 (con i servizi spenti `work` non esiste: A1). Spento: `enterprise.work` identico. Acceso: `work.v` 3 alla prima settimana, registro creato.
- **M5:** soldi medi e mediani delle famiglie, quota sotto la riserva, dimensione del salvataggio, letti in sola lettura sulle copie dei salvataggi.
- **Tempi grezzi** in un CSV fuori dal repository. **104 e 260 giorni separati**, mai mediati insieme.
- I tempi descrivono la macchina: **non sono mai un criterio automatico** di chiusura o bocciatura di un blocco.

**Si chiude quando:**
- la suite è verde, con esattamente 2 test in più;
- il diff di `services.gd` contiene solo `migrate` e la chiamata;
- M1 coincide;
- A, B e C sono identiche;
- M4 passa;
- M2, M3 e M5 sono riportate in tabella, 104 e 260 giorni separati, con i tempi grezzi salvati;
- il rapporto riporta il fatto di A1 (nessun `work` a servizi spenti).

### B4a: versione 4

**File:**
- `scripts/persistence/world_save.gd`;
- `scripts/world/world.gd`;
- `scripts/world/enterprise_desk.gd`;
- `scripts/enterprise/services.gd`;
- `tests/unit/test_services.gd` (E19a, E19d);
- `tests/unit/test_registry.gd` (E19b, E19c).

`stock.gd` non si tocca (sezione 3.3).

**Si chiude quando:**
- E19a-d sono verdi e i test di B0 lo restano;
- `evenings` nasce solo in `migrate` e `enterprise.v` cambia solo in `EnterpriseDesk`: lo si verifica sul diff;
- le impronte spente sono identiche;
- le impronte accese cambiano solo nelle chiavi della sezione 3.2. Lo si verifica confrontando lo stato salvato prima e dopo, chiave per chiave;
- A, B e C cambiano solo in quelle chiavi;
- M4 ripetuta in due configurazioni fissate (R5):

  | Prova | Servizi | Prodotti | `work` iniziale | Risultato da verificare |
  |---|---|---|---|---|
  | M4-A | spenti | spenti | assente | nessuna chiave `work` creata; nessuna copia `pre-serate` né `pre-prodotti`; versioni invariate |
  | M4-B | accesi | accesi | presente (`work.v` 2, `enterprise.v` 2) | `pre-serate` e `pre-prodotti` create una volta ciascuna, entrambe identiche byte per byte allo stesso salvataggio originale, prima di ogni migrazione; arrivo a `enterprise.v` = 4 e `work.v` = 4 |

  Le copie seguono solo le regole esistenti, verificate sul codice (`world.gd:1111-1116`): `pre-prodotti` richiede servizi accesi, prodotti attivi, `work` presente ed `enterprise.v` < 3 nel file salvato; `pre-serate` richiede servizi accesi ed `enterprise.v` < 4 (A1). Per questo il salvataggio di M4-B ha `enterprise.v` 2: un file già a 3 non produrrebbe `pre-prodotti`, e non si aggiunge una regola nuova per ottenerla. I casi C1, C2 e C5 (senza `work` con i servizi accesi) restano coperti dai test E19c ed E19d, non da M4;
- sono registrate le impronte «riferimento B4a».

### B1: la serata nel registro

**File:**
- `scripts/enterprise/evenings.gd`, nuovo e puro: vede il mondo solo dalla porta;
- `tests/unit/test_evenings.gd`, nuovo.

**Non si toccano:** `hours.gd`, `lessons.gd`, `services.gd`. Se uno di questi va modificato, ci si ferma.

**Verifica prima del codice (A13).** `slot_only` segue la regola già usata dalle lezioni: le ore già contate nel carico dell'impresa occupano solo la fascia. La regola esatta va letta sul codice di `lessons.gd` e `hours.gd` e riportata prima di scrivere `book`; se non coincide con la sezione 3.2 della specifica, ci si ferma.

**Funzioni:**
- `performers`;
- `propose`, in sola lettura:
  - `find_peek` nella fascia 19-23, dalle 19:00, per 90 minuti, con `slot_only`;
  - `total_room` di almeno 1,5 ore;
  - `Crew.hours_left_peek`;
- `book`:
  - ripete il controllo, poi `Hours.book` tutto o niente;
  - calcola il prezzo una volta sola e lo salva;
  - scrive `evenings.booked`;
- `cancel`.

**Test:** E1-E6, E21a (valore della formula alla prenotazione, A10), E22, E26 (calcolo una volta, senza tiro casuale).
- E1 verifica anche fascia 19-23, inizio alle 19:00 e durata di 90 minuti.
- E2 verifica tutti i campi della prenotazione: `what = "evening"`, `of`, `day`, `from = 1140`, `to = 1230`, `hours`.

**Si chiude quando:**
- la suite è verde;
- le impronte spente sono identiche;
- le impronte accese sono identiche al riferimento B4a;
- A, B e C sono identiche;
- nella prova C non compaiono nomi di mestieri.

### B2: esecuzione

**File:**
- `scripts/world/artists.gd`;
- `scripts/world/art_desk.gd`;
- `scripts/world/services_port.gd`;
- `scripts/world/enterprise_desk.gd`: solo l'accesso a `Evenings`, dietro `services_on()`, compresa la chiamata a `Evenings.settle` con la sequenza vincolante qui sotto;
- `tests/unit/test_evenings.gd`;
- `tests/support/fake_town.gd`, se serve.

**Modifiche:**
- in `artists.week`, solo con i servizi accesi:
  1. proposta e prenotazione;
  2. esecuzione in ordine di id;
  3. esclusione dei performer dalle serate personali;
- `drop_in` e `perform` ricevono parametri facoltativi, con i valori predefiniti di oggi;
- `evenings.audience[data]` viene passato come `there`;
- la serata vista va in `estate["gig"]`;
- il biglietto si controlla ma non si incassa;
- al ricontrollo all'ora della serata, un performer assente, malato o in lutto chiude la prenotazione come `cancelled` (A11), con `Hours.close(id, "cancelled")`;
- chiusura `missed` e pulizia di `audience` in `Evenings.settle` (A3, A11, A14), descritte qui sotto.

**Stati terminali (A11).**

| Stato | Condizione | Ore | Denaro |
|---|---|---|---|
| `booked` | Prenotazione valida, futura o della settimana ancora aperta | impegnate | nessuno |
| `cancelled` | Problema visto prima o all'ora della serata, compreso il performer assente, malato o in lutto | restituite | nessuno |
| `done` | Serata eseguita, anche senza pubblico | usate | in B3 |
| `missed` | Settimana della serata finita (`Hours.ended`) e prenotazione ancora `booked` | restituite | nessuno |

`Hours.close` agisce solo su prenotazioni `booked` e torna `false` altrimenti [V]: ogni prenotazione ha un solo stato terminale, e un `cancelled` non diventa mai `missed`.

**`Evenings.settle(work, port)`** (in `evenings.gd`, pura):
- per ogni settimana di `Hours.ended`, ogni prenotazione `what == "evening"` ancora `booked` passa a `missed` con `Hours.close`; lo stato si annota in `evenings.booked` solo se `close` riesce;
- toglie da `evenings.audience` le date delle settimane finite, solo quelle (A14);
- non genera pagamenti;
- se `work` non ha `evenings` (`work.v` 3, prima della prima settimana dopo B4a) non fa niente.

**Sequenza vincolante in `EnterpriseDesk._services_week` (A3).** Prevale sulla posizione proposta nel triage, sezione 3.2.

1. Verifica che i servizi siano attivi (`services_on()`).
2. Recupera lo stato `work` e verifica che sia utilizzabile (non vuoto).
3. Esegue `Evenings.settle`.
4. Se `w.economy.is_empty()`, interrompe la settimana come oggi.
5. Altrimenti esegue `Services.week`, che non cambia.

Effetti: le serate scadute si regolano anche con l'economia vuota; il controllo economico continua a fermare la settimana delle imprese; le ore si restituiscono una volta sola. Con l'economia vuota `Hours.advance` non gira e le settimane finite restano nel registro: al turno dopo `Evenings.settle` le ritrova già chiuse e non le richiude, grazie all'idempotenza [D].

**Test:** E6b, E7-E11, E20, E23, E25, E28.
- E6b (A11): performer malato all'ora della serata: `cancelled`, ore e fascia restituite, nessun denaro. Il ricontrollo nasce in B2, per questo il caso sta qui e non con E6 in B1.
- E11 (A8): la serata vista paga mance e giri al bar ai soli presenti secondo `npc_where`, una volta, con i conti di oggi. I conti d'impresa sono di E12 in B3.
- E23: casi positivi espliciti per il criterio 1 (legame diretto) e per il criterio 3 (routine nel luogo), oltre al caso negativo.
- E28, senza salvataggio: una prenotazione ancora `booked` a settimana finita diventa `missed`, ore restituite, nessuna riga di pagamento; idempotente, una seconda chiusura non restituisce di nuovo le ore; una serata di un giorno passato ma della settimana ancora aperta resta `booked`; una serata futura o del giorno corrente non ancora eseguita resta `booked`; una prenotazione `cancelled` non diventa mai `missed`; con l'economia vuota la chiusura avviene comunque; `audience` perde solo le date delle settimane finite.

**Si chiude quando:**
- `test_art.gd` è identico;
- le impronte spente sono identiche;
- le impronte accese sono identiche al riferimento B4a; se cambiano, ci si ferma;
- la prova B cambia solo nelle voci delle serate.

### B3: contabilità

**File:**
- `art_desk.gd` (`perform`);
- `scripts/enterprise/manager.gd`;
- `evenings.gd`;
- `services_port.gd`;
- i test.

**Modifiche:**
- biglietto, mance e quota del bar vanno all'impresa; il giro al bar resta com'è;
- il biglietto entra in `spent` del bilancio;
- `evenings_in` si aggiunge accanto a `lessons_in` (`manager.gd:83`);
- il dipendente riceve solo `_wages`;
- le misure del bilancio si fanno fuori dal repository e si riportano in B5 come M6 (A15).

**Test:** E12-E16, E21b (prezzo invariato fra prenotazione e incasso, A10), E24, E26 (prezzo invariato con il CPI), E27. La parte di E21 «uguale dopo salvataggio e caricamento» è in E17 (A9).
- E12 (A8): biglietto e mance al conto dell'impresa, giro al `BAR`, quota del bar all'impresa.

**Si chiude quando:**
- E13 è verde;
- le impronte spente sono identiche;
- `test_art.gd` è identico;
- A e C sono identiche;
- le impronte accese si comportano come in B2.

### B4b: caricamento con serate

**File:**
- `tests/unit/test_evenings.gd`;
- Nessun file di codice: la chiusura `missed` è implementata in B2. B4b verifica solo persistenza e caricamento.

**Test:**
- E17: salvataggio e caricamento con una serata prenotata e il biglietto salvato; tutto deve restare identico, prezzo compreso (parte spostata da E21, A9);
- E18: una serata persa (chiusa `missed` da B2) sopravvive a salvataggio e caricamento, con lo stesso stato e le stesse ore restituite.

**Si chiude quando:**
- E17 ed E18 sono verdi e E19 resta verde;
- le impronte spente sono identiche;
- le impronte accese sono identiche a B3;
- il soak di 260 giorni con salvataggi e ricaricamenti a intervalli fissi (A12) dà 0 problemi e uno stato identico dopo ogni ricaricamento. Lo strumento si fa nella copia esterna, a partire da `tools/enterprise_eval`, e **va verificato prima di B4b**: intervallo, confronto dello stato e criterio si fissano e si approvano prima di eseguirlo.

### B5: misure finali e rapporto

**Protocollo (A5, approvato l'11 dicembre 2026): 66 esecuzioni.**
- **B5-a, 15 esecuzioni:** identiche a B0 per seed, durata, configurazione e ordine; confronto uno a uno con B0.
- **B5-b, 51 esecuzioni:** ripetizioni aggiuntive.
- La matrice esatta è in `P5_TRIAGE_AMBIGUITA.md` (sezione A5) e va riconfermata prima di B5.

| Gruppo | Durata | Servizi | Seed | Osservazioni per seed | Totale | Da B5-a | Da B5-b |
|---|---|---|---|---|---|---|---|
| T1 | 104 | spenti | 1-4 | 5 | 20 | 4 | 16 |
| T2 | 104 | accesi | 1-4 | 5 | 20 | 4 | 16 |
| T3 | 260 | accesi | 1-4 | 3 | 12 | 4 | 8 |
| T4 | 260 | spenti | 1-4 | 3 | 12 | 1 (seed 1) | 11 (seed 1: 2; seed 2-4: 3) |
| M4 | 104 spenti, 7 accesi | spenti, accesi | 1 | – | 2, fuori dai tempi | 2 | 0 |
| **Totale** | | | | | **66** | **15** | **51** |

- Per ogni gruppo e per ogni seed: tempi grezzi, mediana, minimo, massimo e p90 con il numero di osservazioni. Il p90 su 3 osservazioni è solo descrittivo.
- 104 e 260 giorni sono gruppi separati. I tempi restano esplorativi, mai criteri automatici.
- **M6, bilancio familiare (A15):** le misure della sezione 3.6 della specifica (biglietti comprati e rifiutati, cicli fermati per soldi, quota attribuibile ai biglietti, per terzile di ricchezza), raccolte con lo strumento esterno.
- Prova B con le serate.
- Rapporto con i limiti, a partire dal fatto che nel gioco vero sono attese zero serate d'impresa, perché la domanda di svago è rimandata.
- I documenti entrano nel repository solo con un commit documentale approvato.

## 6. File coinvolti

| File | B0 | B4a | B1 | B2 | B3 | B4b |
|---|---|---|---|---|---|---|
| `scripts/enterprise/services.gd` | `migrate` (v3) | `migrate` (v4, `evenings` vuoto) | | | | |
| `scripts/persistence/world_save.gd` | | `ENTERPRISE_VERSION` | | | | |
| `scripts/world/world.gd` | | copia `pre-serate` | | | | |
| `scripts/world/enterprise_desk.gd` | | `enterprise.v` | | accesso a `Evenings`, `Evenings.settle` (A3) | | |
| `scripts/enterprise/evenings.gd` (nuovo) | | | sì | sì, con `settle` (`missed`, `audience`) | sì | |
| `scripts/enterprise/manager.gd` | | | | | `evenings_in` | |
| `scripts/world/artists.gd` | | | | sì | | |
| `scripts/world/art_desk.gd` | | | | parametri facoltativi | pagamenti | |
| `scripts/world/services_port.gd` | | | | letture | bilancio | |
| `tests/unit/test_services.gd` | 2 test | E19a, E19d | | | | |
| `tests/unit/test_registry.gd` | | E19b, E19c | | | | |
| `tests/unit/test_evenings.gd` (nuovo) | | | E1-E6, E21a, E22, E26 | E6b, E7-E11, E20, E23, E25, E28 | E12-E16, E21b, E24, E26, E27 | E17, E18 |
| `tests/support/fake_town.gd` | | | | se serve | | |

**Non si toccano mai:**
- `stock.gd`, `hours.gd`, `lessons.gd`, `founder.gd`;
- `crew.gd`, `orders.gd`, `products.gd`, `registry.gd`;
- `career.gd`, `skills.*`, `config.json`.

`world.gd` e `world_save.gd` si toccano solo in B4a, e solo per le righe della sezione 3.2. Se servisse altro, ci si ferma.

## 7. Dove sono i test

| Test | Blocco |
|---|---|
| 2 test di migrazione v2→v3 | B0 |
| E19a-d | B4a |
| E1-E6, E21a (formula), E22, E26 (prezzo alla prenotazione) | B1 |
| E6b, E7-E11, E20, E23, E25, E28 | B2 |
| E12-E16, E21b (invarianza), E24, E26 (prezzo invariato con il CPI), E27 | B3 |
| E17 (con il prezzo dopo il caricamento), E18 | B4b |

- Nessun test resta nella posizione della sequenza precedente.
- E26 è diviso in due: il calcolo del prezzo sta in B1, il prezzo invariato fino all'incasso in B3.
- E21 è diviso in tre (A9, A10): E21a in B1 (valore della formula), E21b in B3 (invariato fino all'incasso), la parte «dopo salvataggio e caricamento» in E17.
- E6b è il caso di E6 che richiede il ricontrollo di B2 (A11).

**Testi rafforzati (approvati l'11 dicembre 2026).**

| Test | Che cosa aggiunge |
|---|---|
| E1 | Fascia 19-23, inizio alle 19:00, durata di 90 minuti |
| E2 | Tutti i campi della prenotazione, compresi `from = 1140` e `to = 1230` |
| E6 / E6b | Performer malato all'ora della serata: `cancelled` |
| E11 | Mance e giri al bar ai soli presenti, con i conti di oggi (A8) |
| E12 | Conti d'impresa (A8) |
| E23 | Casi positivi espliciti per il criterio 1 e per il criterio 3 |
| E28 | Settimana aperta resta `booked`; `cancelled` mai `missed`; idempotenza; economia vuota; pulizia di `audience` |

## 8. Rischi e controlli

| Rischio | Controllo |
|---|---|
| `migrate` cambia l'ordine o crea stato | Stesso punto, solo `v` in B0; confronto integrale; M1 |
| Registro creato in anticipo | Nasce solo in `Hours.advance`; primo test di B0 |
| Salvataggi con serate leggibili dal gioco precedente | B4a prima di B1; E19b |
| Copia `pre-serate` sovrascritta o mancante | `keep_copy`; E19c; M4 ripetuta |
| Stato nuovo con i servizi spenti | Modifiche allo stato dietro `services_on()` (la costante `ENTERPRISE_VERSION` no, ma non scrive stato); `Stock.VERSION` invariato; E19d; impronte spente |
| Serate personali o del giocatore cambiate | Parametri facoltativi; `test_art.gd`; impronte spente |
| Una serata toglie la fascia a una lezione | Prenotazione dopo `_skills_week`; E22 |
| Performer sovraccarico | `total_room`; E4 |
| Denaro dal nulla | `_pay` con controllo del saldo; E13 |
| Uno spettatore a due serate | `audience` più `there`; E20, E25 |
| Misure non confrontabili | B5-a identica a B0 per seed, durata, configurazione e ordine; gruppi T1-T4 separati per durata; tempi grezzi |
| Serata scaduta mai chiusa con l'economia vuota | `Evenings.settle` prima del controllo sull'economia (A3); E28 |
| Ore restituite due volte | `Hours.close` solo su `booked`; annotazione solo se `close` riesce; E28 |
| `audience` che cresce nel salvataggio | Pulizia in `Evenings.settle` per le settimane finite (A14); E28 |
| Copia `pre-serate` mancante per un paese nato a servizi spenti | Condizione sul file salvato senza richiedere `work` (A1); E19c caso C5 |

## 9. Criteri di accettazione del passo 5

Testo approvato (A6):

- Sono verdi: i 2 test di B0; E1-E18, con E6b; E19a-d; E20-E28, con E21a ed E21b.
- Valgono i criteri della sezione 5 della specifica.
- B0 e B5 sono confrontati con il protocollo di B5-a; B5-b completa le ripetizioni (gruppi T1-T4).
- Il soak di 260 giorni con salvataggi e ricaricamenti dà 0 problemi (A12).
- Le misure del bilancio (M6) sono riportate, non giudicate a priori (A15).
- Nessuna modifica a D-179, D-181a e P2 consolidato, a parte l'emendamento sulla versione 4.

## 10. Decisioni registrate e passo successivo

Decisioni approvate, incorporate in questa revisione:

1. sezione 2, con il test 2 rafforzato;
2. versione 4 e divisione B4a/B4b, con la sequenza B0, B4a, B1, B2, B3, B4b, B5;
3. protocollo di misura, con i tempi grezzi conservati e le durate separate;
4. `Stock.VERSION` resta 3 (motivo corretto in 3.3);
5. protocollo ridotto di B0 (15 esecuzioni) e protocollo di B5 (66 esecuzioni);
6. decisioni A1-A15 dell'11 dicembre 2026, con la sequenza vincolante di A3 (`P5_TRIAGE_AMBIGUITA.md`).

Punto aperto: **l'autorizzazione di B4a**, da dare separatamente dopo l'esame del rapporto di B0.
