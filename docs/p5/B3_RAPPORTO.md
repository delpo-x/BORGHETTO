# P5 B3: rapporto (contabilità delle serate d'impresa)

Commit: `1c6508f` su `wip/p5-b2`. Specifica: approvata il 12 dicembre 2026 con le decisioni A1-A5 e le precisazioni A (mance), B (pagamento atomico) e C (chiusura con incasso pendente).

## 1. Regole implementate

| Voce | Da | A |
|---|---|---|
| Biglietto (prezzo fissato alla prenotazione) | famiglia dello spettatore; turista: `OUTSIDE` | conto dell'impresa |
| Mancia (`Art.tip`, come prima) | stessa | conto dell'impresa |
| Giro al bar | spettatore | `BAR` |
| Quota del bar, `int(giri × 0,4 / 10) × 10` | `BAR` | conto dell'impresa |
| Compenso al performer per la serata | – | nessuno |

- A1: il denaro passa subito sul conto dell'impresa; `evenings_in` lo registra e la `Manager.week` successiva lo somma alle vendite e lo azzera.
- A2: si paga solo nella transizione `booked` → `done`, in un solo punto (`ArtDesk._firm_evening` → `Evenings.play`), prima di ogni movimento. `done`, `cancelled` e `missed` non incassano mai.
- A3: la famiglia del performer non paga biglietto né mance; i giri al bar restano.
- A4: i turisti pagano da `OUTSIDE`; oggi `drop_in` li esclude dal pubblico.
- A5: serate personali invariate.
- Precisazione A — Mance: le mance vanno all'impresa e non entrano nel tetto annuale `spent`; vi entra solo il biglietto.
- Precisazione B — Pagamento atomico: pagamento unico nella transizione `booked` → `done`; in `evenings_in` entra solo quanto `_pay` ha davvero pagato; un pagamento fallito vale 0; nessuna `done` incompleta salvata.
- Precisazione C — Chiusura con incasso pendente: un'impresa chiusa con incasso pendente non riceve né distribuisce di nuovo il conteggio.
- Guardia aggiunta in revisione: una seconda chiamata a `perform` nello stesso giorno, dopo una serata d'impresa già suonata, non muove denaro (prima sarebbe stata trattata come serata personale).

File: `scripts/world/art_desk.gd`, `scripts/enterprise/evenings.gd`, `scripts/enterprise/manager.gd`, `tests/unit/test_evenings.gd`. Nessun altro file di produzione.

## 2. Test

| Test | Copertura |
|---|---|
| `test_b3_e12_e13_money` | E12, E13, E14, E21b, E26 e verifica sul titolare relativa all'assenza di compenso alla famiglia. Non copre il caso del dipendente previsto da E24 |
| `test_b3_a3_family`, `test_b3_a3_family_round` | A3, con un giro della famiglia e il 40% all'impresa (seme 1) |
| `test_b3_a2_once_and_after_load` | A2, anche dopo una copia JSON dello stato; nessun movimento alla seconda chiamata |
| `test_b3_p2_failed_payment_is_zero` | Precisazione B |
| `test_b3_e27_budget` | E27 |
| `test_b3_e15_empty` | E15 |
| `test_b3_e16_next_week` | A1, E16 |
| `test_b3_p3_close_pending` | Precisazione C |

Suite alla chiusura: 718/718.

## 3. Impronte

- Spente, 104 giorni, semi 1-4: `9a0d8e12c541`, `3c2223d6444e`, `60cdc969b4a5`, `83181ce6a52c`, identiche ai riferimenti.
- Accese, 104 giorni, semi 1-4: `36788f88b5ee`, `0c5819a58f1d`, `1d4c9a324a34`, `30d1f3b40ad5`, identiche a V3, anche dopo la guardia.

## 4. Limiti

- Nel gioco vero non nascono imprese musicali (`music` è un'arte, non una competenza; `compiler.gd:67`, `capabilities.json`): B3 non ha effetti visibili nel paese. Decisione separata, dopo P5.
- Il caso del dipendente performer previsto da E24 è stato aggiunto successivamente in `test_pre_b5_e24_employee_performer`, attualmente non ancora incluso in un commit. Il test verifica salario ordinario, assenza di compenso per la serata e assenza di quota degli utili.
- La suite 718/718 è il risultato alla chiusura di B3; i conteggi successivi appartengono ad altri momenti.
