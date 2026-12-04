# Riferimento cartografico — Borghetto

Base della mappa esterna del prototipo (Fase 1). Borghetto è un comune immaginario (D-013); la sua geografia deriva da quella di Torbiato (Adro, BS). Regola di tutela: D-002 e D-013 (struttura derivata dalla realtà, nomi e contenuti inventati).

## 1. Fonte e licenza

- **Fonte:** OpenStreetMap, estrazione via Overpass API del 2026-12-02, area attorno al centro di Torbiato (lat 45.6115, lon 9.9844, frazione di Adro, BS).
- **Licenza:** Open Database License (ODbL) 1.0. **Attribuzione obbligatoria**: "© contributori di OpenStreetMap". Il testo è salvato nel campo `attribution` di `data/zones/ext_borghetto.json` e andrà mostrato nei crediti del gioco.
- La mappa di gioco è un'opera derivata e semplificata: nessun dato OSM grezzo è incluso nel progetto.

## 2. Cosa viene dalla realtà (solo struttura; i nomi sono inventati)

Nessun nome reale compare nel gioco. I nomi OSM restano solo qui e nei commenti del generatore, per ritrovare la corrispondenza.

| Elemento reale (nome OSM) | Nel gioco |
|---|---|
| Incrocio centrale e piazza | piazza lastricata con fontanella e panchina |
| Chiesa dei Santi Faustino e Giovita (circa 60 m a nord-est dell'incrocio) | "Chiesa parrocchiale", porta chiusa |
| Via Castello (diagonale da nord-ovest) | Via del Castello |
| Via Vittorio Emanuele III (verso est) | Via Roma |
| Via Dosso in Torbiato (verso sud-ovest) | Via del Dosso |
| Via Lovera (verso ovest) | Via dei Vigneti |
| Via Santi Faustino e Giovita (verso nord) | Via della Pieve |
| Via Aldo Moro (verso nord) | Via dei Gelsi |
| Via San Zeno e parcheggio a ovest | Via San Rocco e parcheggio |
| Campo da calcio a est | campo, non interagibile |
| Grande cantina a sud-est, vigneti | edificio chiuso ("cantina"), filari |

## 3. Cosa è inventato

- Tutte le case private (porte "Bussa / Nessuno risponde").
- **Bar Al Campanile**, **Alimentari La Dispensa**, **Casa tua**: nomi, insegne e interni inventati. Non corrispondono ad attività reali. Le attività reali presenti nei dati OSM sono state lette solo per evitare omonimie e **non** compaiono nel gioco.
- Abitanti, testi di interazione, arredi.
- **Edifici delle attività** (GDD §17.10, D-021): Municipio, Palazzo degli uffici, Portici nord e sud, Poliambulatorio, Casa dei media, Negozi di Via Roma, Scuola. Sono case della mappa (o nuovi edifici sui bordi della piazza) con porta chiusa e cartello: l'interno arriva nelle fasi successive.
- **Ampliamento a sud-ovest** (righe 48–63, D-021): prosegue Via del Dosso; contiene la zona artigianale (falegnameria, officina di meccanico e fabbro, autosalone), il rifugio con il veterinario e tre lotti edificabili (tile `lot`, calpestabile, D-020). Non corrisponde alla realtà: è inventato, come l'assegnazione delle attività.

## 4. Scala e semplificazioni

- 1 tile = 16 px ≈ 5 m. Mappa esterna 64 × 64 tile ≈ 320 × 320 m (64 × 48 dal centro reale, più 16 righe di ampliamento a sud-ovest). Anteprima: `docs/map_preview.png`.
- Strade portate a larghezza 1–2 tile; curve approssimate a gradini; edifici ridotti a rettangoli.
- Distanze relative e orientamento (nord in alto) rispettati; i dettagli minori (vicoli, cortili, recinzioni) omessi.
- Gli interni non hanno riferimento reale e sono più grandi dell'ingombro esterno, convenzione comune del genere.

## 5. Generatore

La mappa esterna non si modifica a mano: si cambia lo script e si rigenera.

```powershell
python tools/mapgen/borghetto_exterior.py
python tools/mapgen/borghetto_exterior.py --preview map.png   # anteprima, richiede Pillow
```

Lo script usa solo la libreria standard e si ferma con un errore se un edificio si sovrappone a una strada o se una porta non ha una cella libera davanti. Dopo la rigenerazione vanno rieseguiti i test (`test_world_content.gd` verifica porte, ritorni e raggiungibilità).
