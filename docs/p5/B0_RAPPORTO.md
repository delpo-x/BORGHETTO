# Borghetto, P2 passo 5, B0: rapporto

11 dicembre 2026. Base `fase2/servizi` a `12b66d6`. Modifiche non committate. Misure nella cartella di lavoro esterna al repository.

## 1. Esito

B0 soddisfa tutti i criteri di chiusura del piano (revisione 4, sezione 5, B0). Nessuna impronta diversa dal riferimento, nessun problema, nessun errore di script. Niente commit: attende l'esame.

| Criterio | Esito |
|---|---|
| Suite verde, esattamente 2 test in più | 655/655; uguale alla base salvo i 2 test nuovi |
| Diff di `services.gd`: solo `migrate` e la chiamata | Sì (sezione 2) |
| M1: impronte uguali al riferimento | 8/8 uguali |
| Prove A, B, C identiche | Sì; riga della prova A invariata |
| M4 | Passa |
| M2, M3, M5 in tabella, 104 e 260 separati, tempi grezzi salvati | Sì (`b0/times.csv`) |
| Fatto di A1 riportato | Sì (sezione 7) |

## 2. Diff del repository

Solo due file: `scripts/enterprise/services.gd` (+9, −2) e `tests/unit/test_services.gd` (+91). I 3 file `art_ref/*.png.import` già modificati restano fuori. Il diff non contiene segreti né indirizzi email.

```diff
+## A work state of an older version raised to the current one. Changes only
+## "v": the register of hours is made by Hours.advance, in its place in the
+## week. Called by week only while the register is on. Idempotent.
+static func migrate(s: Dictionary) -> void:
+	if int(s.get("v", 2)) < 3:
+		s["v"] = 3
+
 static func week(reg: Dictionary, s: Dictionary, caps: RefCounted, port: RefCounted) -> Dictionary:
 	if not Hours.off:
-		if int(s.get("v", 2)) < 3:
-			s["v"] = 3
+		migrate(s)
 		Lessons.settle(reg, s, caps, port)
 		Hours.advance(s, port)
```

Test nuovi: `test_v2_work_state_moves_to_v3_and_nothing_else` (impresa realistica, confronto integrale esclusa `v`, idempotenza) e `test_v2_week_makes_the_register_after_the_migration` (registro creato da `Hours.advance` dopo la migrazione, chiavi e settimane attese).

## 3. Mutazioni (copertura dei test)

| Mutazione | Esito |
|---|---|
| M1: `migrate` crea anche il registro | Presa: fallisce `test_v2_work_state_moves_to_v3_and_nothing_else` («la migrazione non crea il registro») |
| M2, M3 | Prese |

Il file è stato ripristinato dopo ogni mutazione e confrontato byte per byte con la copia di riserva.

## 4. M1 e M4: verifiche funzionali

**M1, impronte.**

| Servizi | Giorni | Seed 1 | Seed 2 | Seed 3 | Seed 4 |
|---|---|---|---|---|---|
| spenti | 104 | `9a0d8e12c541` | `3c2223d6444e` | `60cdc969b4a5` | `83181ce6a52c` |
| accesi | 260 | `5d4679ab4198` | `581420c5076a` | `59c8011263d1` | `142fb0e68e3d` |

Tutte uguali al riferimento storico.

Impronte senza riferimento storico, registrate come nuovo dato: accesi 104 giorni `b3d3c4af917d`, `8255e0a2114a`, `bb8a353eec52`, `f27cea8f65c3`; spenti 260 giorni seed 1 `7320f39a0a7e`.

**M4.** Partenza: salvataggio a servizi accesi, 104 giorni, seed 1, con `work.v` portato a 2 e `hours` tolto (`enterprise.v` 3).

| Prova | Atteso | Osservato |
|---|---|---|
| Spenti, altri 104 giorni | `enterprise.work` identico | Identico; `work.v` 2, nessun `hours` |
| Accesi, 7 giorni | `work.v` 3 alla prima settimana, registro creato | `work.v` 3; `hours` con una settimana aperta (giorno 777) |

Nella prova accesa il registro contiene 7 prenotazioni (3 `fixed_art`, 4 lezioni), tutte `booked`: le ha scritte la settimana normale dopo la migrazione, non la migrazione.

## 5. Tempi (M2, M3): esplorativi, una sola esecuzione per caso

Macchina usata solo da B0, un processo Godot alla volta. Non sono un criterio.

**104 giorni.**

| Seed | Spenti s | s/giorno | Accesi s | s/giorno |
|---|---|---|---|---|
| 1 | 171,8 | 1,65 | 280,7 | 2,70 |
| 2 | 172,6 | 1,66 | 232,3 | 2,23 |
| 3 | 168,6 | 1,62 | 224,1 | 2,16 |
| 4 | 174,6 | 1,68 | 308,7 | 2,97 |
| Mediana | 172,2 | | 256,5 | |
| Minimo-massimo | 168,6-174,6 | | 224,1-308,7 | |

**260 giorni.**

| Seed | Accesi s | s/giorno | Spenti s | s/giorno |
|---|---|---|---|---|
| 1 | 855,7 | 3,29 | 841,5 | 3,24 |
| 2 | 965,1 | 3,71 | – | – |
| 3 | 874,8 | 3,36 | – | – |
| 4 | 814,2 | 3,13 | – | – |
| Mediana | 865,3 | | – | |

Il p90 non è riportato: con 4 osservazioni non ha senso.

**Anomalie segnalate.**
- A 104 giorni i servizi accesi sono 1,3-1,8 volte più lenti, con forte variazione fra seed (224-309 s); i servizi spenti sono stabili (169-175 s).
- A 260 giorni, seed 1, spenti e accesi hanno quasi lo stesso tempo (841 contro 856 s): il secondo tratto di gioco pesa più dei servizi.
- M4 spento (104 giorni dal giorno 104 al 208): 410 s, 3,94 s/giorno, circa 2,4 volte i 104 giorni da zero. Il paese è più vecchio e il salvataggio più grande (2463 KB); è una corsa funzionale, fuori dalle statistiche.
- Una prima serie era stata interrotta (exit 4, nessun errore di script) ed è conservata in `b0/interrotta`; una serie con gli argomenti in ordine sbagliato è in `b0_invalido`. Nessuna delle due entra nei dati.

## 6. Economia e salvataggio (M5)

Saldi letti su copie dei salvataggi. Cifre in euro (centesimi / 100). «Sotto la riserva»: famiglie con saldo minore della riserva della porta dei servizi.

**104 giorni.**

| Seed | Servizi | Famiglie | Media | Mediana | Sotto la riserva | Salvataggio KB |
|---|---|---|---|---|---|---|
| 1 | spenti | 53 | 14348 | 13753 | 15 (28,3%) | 1799 |
| 1 | accesi | 53 | 14677 | 13538 | 15 (28,3%) | 1983 |
| 2 | spenti | 56 | 13050 | 13365 | 28 (50,0%) | 1864 |
| 2 | accesi | 56 | 13984 | 13396 | 29 (51,8%) | 2005 |
| 3 | spenti | 49 | 12032 | 12492 | 19 (38,8%) | 1775 |
| 3 | accesi | 48 | 12506 | 11814 | 16 (33,3%) | 1975 |
| 4 | spenti | 55 | 13861 | 13970 | 23 (41,8%) | 1773 |
| 4 | accesi | 53 | 14860 | 13722 | 19 (35,8%) | 1958 |

**260 giorni, seed 1.**

| Servizi | Famiglie | Media | Mediana | Sotto la riserva | Salvataggio KB |
|---|---|---|---|---|---|
| spenti | 57 | 11582 | 11818 | 27 (47,4%) | 2504 |
| accesi | 56 | 11703 | 12175 | 24 (42,9%) | 2809 |

Lettura descrittiva, senza giudizio: a pari durata i servizi accesi danno medie un po' più alte e mediane simili; il salvataggio cresce di circa 130-200 KB a 104 giorni e 300 KB a 260.

**Nota sullo strumento.** La prima versione di `b0_econ.gd` caricava `services_port.gd` con `preload`: lo script non compilava (il servizio `Log` non esiste ancora a quel punto) e Godot avviava il gioco normale sulla copia. Corretto con `load` all'esecuzione (versione precedente in `b0_econ_v1.gd.keep`). Caricare il salvataggio avanza l'orologio di 0,075 minuti di gioco e risalva la copia (cambiano `links` e `needs`), ma i conti restano identici all'originale in tutti i 10 casi, verificato. I salvataggi originali di B0 non sono mai stati toccati.

## 7. Fatto di A1

Con i servizi spenti il salvataggio non contiene `work` ed ha `enterprise.v` 1 (salvataggio di B0, 104 giorni, seed 1). Per questo il salvataggio di partenza di M4 è stato ricavato da quello a servizi accesi. B0 non cambia; le conseguenze per B4a sono nel piano (revisione 4).

## 8. File

- Dati grezzi: `b0/times.csv`; log `b0/*.log`; salvataggi `b0/fakeapp_*`.
- M4: `b0/m4_v2.json` (partenza), `b0/fakeapp_m4_*`.
- M5: `b0/econ/v2/*.txt` (saldo e riserva per famiglia), `*.log`.
- Strumenti: `b0_run.sh`, `b0_all.sh`, `b0_resume.sh`, `b0_econ.gd`.
