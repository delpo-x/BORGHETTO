# Riferimenti di stile (non usati nel gioco)

Immagini generate con Gemini dall'utente, usate solo come riferimento di stile per gli sprite e le tessere.
Le viste di Google Maps e Street View usate per ottenerle restano un riferimento privato e non sono in questa cartella.

- `stile_piazza_chiesa.webp`: piazza della chiesa, approvata come stile (pixel art vista dall'alto, contorni scuri, pochi colori).
  Difetto noto: il muretto in pietra del sagrato ha la prospettiva sbagliata. Le tessere vere avranno il muretto visto di fronte, come le facciate.
- `stile_parcheggio_campo.webp`: zona a nord-ovest della chiesa, stessa scala e stesso stile dell'immagine della chiesa. Utile per i tipi di elementi: case in pietra con orto, strada con incrocio, parcheggio, campo da calcio con recinzione.
  La disposizione non è quella vera: manca la strada diagonale, le villette moderne con le piscine sono diventate case in pietra e in alto a destra c'è la chiesa invece del Comune. La disposizione vera si fa nella mappa del gioco.
- `zona_a_parcheggio.webp`: pezzo A, parcheggio e incrocio a nord-ovest del Comune. Disposizione vicina alla realtà: strada diagonale, incrocio con la strada nord-sud, parcheggio con stalli obliqui al centro, casa moderna dal tetto grigio tra gli alberi, tetto del Comune in basso a destra.
  Differenze: in basso a sinistra c'è un bosco al posto delle villette, e il tetto del Comune è più semplice di quello dell'immagine della chiesa.
- `zona_b_villette.webp`: pezzo B, villette a sud-ovest del parcheggio. Tre villette a due piani con tetto in coppi e una casa moderna con tetto piano e pannelli solari; giardini recintati con cancelletto, piscine, olivi, vialetto pedonale in pietra.
  Differenze: la strada è dritta invece che diagonale. Il tetto piano della casa moderna si vede dall'alto, a differenza degli altri tetti.
- `zona_c_campo.webp`: pezzo C, campo da calcio a est della strada nord-sud. Strada con marciapiede, campo con linee, porta, rete metallica, muretto in pietra, cancelletto sul marciapiede, fila di cipressi, sterrato sul bordo destro.
  Differenze: la fila di cipressi è schiacciata in una sola macchia. Le proporzioni del campo (circa 40 m di larghezza rispetto alle persone) sono plausibili per un campo di paese.

## Body master (cartella `body_master/`)
Corpo di riferimento per le corporature procedurali, generato con Gemini partendo da `spritecook/abitante_base_x6.png`.
- `body_master_001_gemini.png`: uscita di Gemini, 1024x1024 su fondo verde, griglia di circa 13,5 px per pixel.
- `body_master_001.png`: la stessa riportata a pixel reali con `tools/sprites/gemini_to_native.py`, 36x74, fondo trasparente. Sagoma identica a `abitante_base.png`; senza barba, con naso e bocca.
- `body_master_001_confronto_x6.png`: abitante attuale e body master affiancati.
- Difetto noto: naso e bocca un po' spostati a sinistra, da ritoccare a mano. Solo vista frontale.
- `body_002.png` (con `_gemini` e `_confronto_x6`): uomo adulto robusto, 50x74, ricavato dal master con Gemini. Testa identica al master fino al mento (righe 0-31), stessa altezza e stessi piedi; cambiano solo busto, pancia, braccia e gambe.
- `body_003.png` (con `_gemini`): uomo adulto magro, 36x74. Testa identica al master, busto 26-30 px e gambe sottili; le braccia restano larghe come nel master.
- `body_004.png` (con `_gemini`): uomo adulto muscoloso, 40x74, spalle larghe e busto squadrato. Gemini aveva rimesso barba e tolto la bocca: il viso del master è stato ricopiato a mano sui pixel (righe 0-30 intere, sotto solo il viso).
- `corpi_x6.png` e `corpi_24px.png`: robusto, master, magro e muscoloso affiancati, ingranditi e alla misura del gioco.
- `altezze/`: i 4 corpi in tre altezze, `_basso` (68 px), `_normale` (74) e `_alto` (80), fatti con `tools/sprites/body_height.py`: 6 righe dritte aggiunte o tolte, metà nel busto e metà nelle gambe; testa e piedi invariati. Per l'alto il riquadro del gioco (80 px, piedi a 2 px dal fondo) va alzato, per esempio a 88.
- Le altezze ci sono per tutte le viste (`<corpo><vista>_<altezza>.png`, 48 immagini). Tavola completa: `tavola_48_x3.png` (righe robusto, master, magro, muscoloso; tre blocchi basso, normale, alto; in ogni blocco fronte, retro, destra, sinistra).
- `griglia_12_x4.png` e `griglia_12_24px.png`: le 12 varianti (righe basso, normale, alto; colonne robusto, master, magro, muscoloso).
- Altre viste del master (con `_gemini`): `body_master_001_retro.png` (36x74, sagoma uguale al 98% al retro attuale), `body_master_001_destra.png` (33x74, profilo puro invece dei tre quarti di SpriteCook: maschera di lato da rifare), `body_master_001_sinistra.png` (la destra specchiata). Anteprima: `body_master_001_4viste_x6.png`.
- Viste dei corpi 002-004 (`_retro`, `_destra`, `_sinistra`, con `_gemini` dove c'è): fatte modificando con Gemini la sola vista del master (una immagine per volta: con due immagini Gemini cambia scala). Testa sempre identica al master; il blu del maglione riportato a quello del master dove Gemini lo aveva acceso. `body_004_destra.png` è un ritocco a mano della destra del master (petto avanti 3 px, schiena 2 px): Gemini aggiungeva rosso a ogni tentativo. Tavola: `corpi_4viste_x4.png` (righe robusto, master, magro, muscoloso; colonne fronte, retro, destra, sinistra).
- `tools/sprites/check_view.py` confronta una vista nuova con la testa del master e con un'altra vista dello stesso corpo.
- `body_f001.png` (con `_gemini` e `_confronto_x6`): donna adulta di corporatura media, 36x74, master dei corpi femminili. Fatta modificando con Gemini la sola `body_master_001_gemini.png`: capelli alle spalle, viso femminile senza barba, stessi colori, stessa altezza e stessi piedi del master. Le spalle sono rimaste quasi uguali. `body_f001_retro.png` (con `_gemini` e `_confronto_x6`): la stessa da dietro, 36x74, fatta dalla sola `body_master_001_retro_gemini.png`; da dietro i capelli sono un po' più stretti che di fronte. `body_f001_destra.png` (con `_gemini` e `_confronto_x6`): profilo destro, 32x74, dalla sola `body_master_001_destra_gemini.png`; l'orecchio resta scoperto. `body_f001_sinistra.png`: la destra specchiata.
- `body_f002.png` (con `_gemini` e `_confronto_x6`): donna robusta, 44x74, dalla sola `body_f001_gemini.png`. Testa ricopiata pixel per pixel dal master femminile (Gemini aveva cambiato 33 pixel di colore). `body_f002_retro.png` (con `_gemini` e `_confronto_x6`): la stessa da dietro, 44x74, dalla sola `body_f001_retro_gemini.png`; testa identica senza ritocchi. `body_f002_destra.png` (con `_gemini` e `_confronto_x6`): profilo destro, 32x74, busto fino a 7 px più profondo del master; 2 pixel della testa ricopiati. `body_f002_sinistra.png`: la destra specchiata.
- `body_f003.png` (con `_gemini` e `_confronto_x6`): donna magra, 36x74, dalla sola `body_f001_gemini.png`. Busto 20-24 px, gambe 10-14 px; testa ricopiata dal master femminile (28 pixel di colore). `body_f003_retro.png` (con `_gemini` e `_confronto_x6`): la stessa da dietro, 36x74; busto 2-4 px più largo che di fronte, braccia più aperte; 33 pixel della testa ricopiati. `body_f003_destra.png` (con `_gemini` e `_confronto_x6`): profilo destro, 32x74, busto 3-4 px meno profondo del master; 2 pixel della testa ricopiati. `body_f003_sinistra.png`: la destra specchiata.
- `body_f004.png` (con `_gemini` e `_confronto_x6`): donna atletica con spalle larghe, 46x74 (spalle 44 px), dalla sola `body_f001_gemini.png` al secondo tentativo (il primo non allargava le spalle). Testa ricopiata dal master femminile (14 pixel di colore). `body_f004_retro.png` (con `_gemini` e `_confronto_x6`): la stessa da dietro, 48x74. Gemini aveva accorciato i capelli: rimessi quelli del master da dietro sopra le spalle; mani tornate color pelle (la riduzione a 24 colori le aveva rese grigie). `body_f004_destra.png` (con `_gemini` e `_confronto_x6`): profilo destro, 32x74, petto e schiena 2-4 px più profondi del master, meno massiccia che di fronte; 9 pixel della testa ricopiati. `body_f004_sinistra.png`: la destra specchiata.
- `riferimenti/`: retro e destra attuali ingranditi su fondo verde alla scala di Gemini, da caricare insieme al master.
- Regola per i corpi successivi: la testa resta quella del master, l'altezza e la riga dei piedi non cambiano.

## SpriteCook (cartella `spritecook/`)
- `abitante_base.png` (fronte), `abitante_retro.png`, `abitante_destra.png`: abitante adulto di prova, 74-76 px, sfondo trasparente. 36 crediti in tutto (12 a immagine).
- `abitante_sinistra.png`: la vista destra specchiata, senza costi.
- `abitante_4dir.png`: le quattro viste in fila, 80x80 per riquadro, piedi allineati in basso. `abitante_4dir_x4.png`: anteprima ingrandita su fondo neutro.
- Non ci sono animazioni: con il piano gratuito il set di camminata non è alla portata.
