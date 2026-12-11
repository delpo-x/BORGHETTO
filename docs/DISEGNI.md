# Disegni da fare

Elenco dei disegni che mancano al gioco, in ordine di utilità. Aggiornato al 7 dicembre 2026.

Regola: meno disegni possibile. Prima si prova con quelli che ci sono, specchiati o ridimensionati. Se ne fa uno nuovo solo quando serve a più posti o quando niente gli somiglia.

## Già pronti, da riusare

In `assets/sprites/furniture/`:

| File | Cosa può fare oltre al suo uso |
|---|---|
| `table` | scrivania, banco di scuola, banco da lavoro |
| `chair`, `bistro_chair`, `bistro_chair_side` | ogni sedia; quella di lato si specchia |
| `bistro_table` | tavoli del ristorante |
| `bed` | lettino del medico e del veterinario, stretto |
| `wardrobe` | armadi di scuola, sartoria, sacrestia, falegnameria |
| `fridge` | banco frigo di alimentari, macelleria, negozio di animali |
| `bar_shelf`, `bar_counter` | solo il bar, o un locale che serve da bere |
| `plant`, `rug`, `kitchen`, `door` | ovunque |
| `floor_wood`, `wall_front`, `wall_top` | stanze con il parquet |

## 1. Interni: 6 disegni per 14 posti

Con questi sei e quelli già pronti si arredano tutti gli interni rimasti.

| Fatto | File | Disegno | Dove serve |
|---|---|---|---|
| [x] | `floor_tile` | pavimento di piastrelle chiare, si ripete nei due versi | tutti tranne chiesa e falegnameria |
| [x] | `counter` | pezzo di bancone di legno chiaro, si affianca a destra e a sinistra | tutti tranne autosalone; in chiesa fa da altare |
| [x] | `shelf` | scaffale basso con scatole e barattoli senza scritte, si affianca | alimentari, portici, Via Roma, officina, falegnameria, rifugio, farmacia |
| [x] | `bookshelf` | scaffale con libri e faldoni, si affianca | biblioteca del Municipio, uffici, scuola |
| [x] | `bench` | panca di legno vista di fronte | chiesa, poliambulatorio, piazza |
| [x] | `car` | utilitaria vista di lato, grigio chiaro, senza marchi né targa | autosalone, officina; poi il parcheggio |

Tutti inseriti nel gioco (D-123), sbarre comprese.

## 2. Strada: 9 disegni

| Fatto | File | Disegno | Note |
|---|---|---|---|
| [x] | `grass` | erba, si ripete | fa anche da base a campo, lotti e vigna |
| [x] | `road` | asfalto, si ripete | anche parcheggio; le strisce le disegna il gioco |
| [x] | `paving` | lastre di pietra, si ripete | piazza |
| [x] | `roof` | tetto in coppi, si ripete | tutte le case, chiesa e cantina |
| [x] | `house_wall` | facciata chiara con una finestra con persiane, si affianca | tutte le case; la porta è `door` |
| [x] | `tree` | albero tondo | |
| [x] | `hedge` | siepe, si affianca | anche filari della vigna |
| [x] | `fountain` | fontanella di pietra | |
| [x] | `church_front` | facciata della chiesa in pietra con portone e rosone | unica: è il riferimento del paese |

Lo stile da seguire è in `art_ref/stile_piazza_chiesa.webp`. I cartelli li disegna il gioco.

Tutti inseriti (D-123), auto nel parcheggio comprese (D-124).

## 3. Persone: dopo

- [x] Passo: una seconda posa con le gambe aperte, per le viste di fronte, di retro e di lato. Va fatta per 26 corpi, quindi conviene ricavarla con uno script dalle immagini che ci sono, non con Gemini.
  Fatto: `art_ref/arredi/persone/passo/` (104 file: fronte, retro, destra, sinistra per i 26 corpi, stesse misure e stesso nome della posa ferma). Nel gioco (D-123) le pose sono ricavate da `build_villager_sheet.py` con le stesse mosse, per avere anche i corpi senza capelli.
- [x] Seduti: una posa sola, sempre con lo script. Serve quando le sedie si potranno usare.
  Fatto: `art_ref/arredi/persone/seduto/` (26 file, solo vista frontale, gambe accorciate). Nel gioco (D-123). Le altre viste sono arrivate con D-124.

## 4. Solo se avanza tempo

- [x] `computer`: schermo e tastiera da appoggiare sui tavoli (uffici, redazione, negozio di PC).
- [x] `crucifix`: crocifisso per l'altare.
- [x] `bars`: sbarre disegnate.

## Come si chiedono a Gemini

Nella stessa chat degli arredi già fatti, da tre a quattro pezzi per immagine. Inizio della richiesta, uguale ogni volta:

> Create a new image in the same pixel art style and with the same large pixel size as the first furniture images (bed, table and chair), same front view seen slightly from above, same flat pure green #00FF00 background with no shadows and no text. Separate objects in a row with wide empty green space between them, all standing on the same base line. From left to right:

Se la chat è nuova, si allega `art_ref/arredi/arredi_002_gemini.jpg` e si scrive "as the attached image".

Prima immagine, scaffali e bancone:

> a straight piece of light wood shop counter with a plain top, flat cut left and right ends so that copies can be placed side by side; a low wooden shop shelf with two rows of plain boxes and jars without labels, flat cut ends; a low wooden bookcase with two rows of books and folders, flat cut ends.

Seconda immagine, panca e auto:

> a simple wooden bench seen from the front, three times wider than tall; a small light grey hatchback car seen exactly from the side, no logo and no plate.

Per pavimenti e tetti, che si ripetono, la frase cambia:

> Three separate flat squares in a row with wide empty green space between them, every edge perfectly straight, no outline, seamless texture that repeats in both directions:

Terza immagine: `light beige square floor tiles with thin grout lines; short green grass; grey asphalt.`

Quarta immagine: `irregular light stone paving; terracotta roof tiles seen from the front; a cream plaster house wall with one window with green shutters in the middle.`

Niente foto di Google Maps o Street View: non vanno caricate né messe nel progetto.

## Dopo il disegno

1. Salvare l'originale in `art_ref/arredi/` con il numero successivo (`arredi_006_gemini.jpg`).
2. Riportarlo a pixel reali con `tools/sprites/furniture_to_native.py`; in cima al file c'è come si usa. Controllare `prev.png`.
3. Copiare il PNG in `assets/sprites/furniture/` con il nome della tabella.
4. Segnare la casella qui e aggiungere una riga in `art_ref/README.md`.

Misure nel gioco: una cella è 16 px, una persona adulta è alta circa 24. I pezzi da affiancare sono larghi una o due celle, cioè circa 32 o 64 pixel disegnati.

## 5. Secondo elenco (richiesto dopo)

- [x] `bench_back`, `chair_back`, `bed_single`: panca e sedia da dietro, letto singolo.
- [x] `door_side`, `bars_side`, `vine`: porta di casa di lato (da specchiare), sbarre di lato, filare con uva.
- [x] `altar`, `blackboard`, `food_case`: altare, lavagna, vetrina con pane e salumi.
- [x] `market_stall`, `lamp_post`, `winery_door`: bancarella, lampione, portone ad arco.
- [x] `taxi`, `truck` (già fatti prima).
- [x] Auto di altri colori con lo script: `car_red`, `car_blue`, `car_green`, `car_white`.
- [x] Persone sedute di lato e di spalle (`persone/seduto/`), sdraiate a letto (`persone/sdraiato/`, solo testa e busto, da mettere sotto la coperta).

Tutti inseriti (D-124), tranne `car_green` e le persone sdraiate: nel gioco nessuno si sdraia ancora.

## 6. Animali

- [x] `dog`, `dog_sit`, `cat`, `cat_sit`: cane e gatto di profilo, in piedi e seduti, rivolti a destra (in gioco si specchiano). Alti 18 e 13 pixel circa, così stanno accanto a una persona di 24.
- [x] Varianti di pelo ricavate con lo script: `dog_black`, `dog_cream`, `cat_black`, `cat_grey` (e le versioni `_sit`). Il pelo base è marrone per il cane e rosso tigrato per il gatto.
- [x] `pet_cage`: gabbia con coniglio grigio per il negozio di animali.
- Inseriti (D-125).
- [x] Rari, per il contrabbando (D-126): `wolf`, `lynx`, `eagle`, `white_deer`. Cuccioli o giovani, una posa di profilo rivolta a destra, alti 14-18 pixel. Il gioco li usa appena il file esiste.
- Non disegnati: galline, cavalli, mucche, piccioni. Se servono, vanno chiesti.
- [x] Fattoria, di profilo verso destra: `hen`, `rooster`, `pig`, `sheep`, `goat`, `cow`, `horse`, `donkey`. Scala ridotta in modo che la gallina sia alta 9 pixel e il cavallo 19.
- [x] Selvatici rari (richiesti per il contrabbando, niente creature fantastiche): `wolf`, `lynx`, `eagle` (posata su un ramo), `white_deer`. Stessa scala di cane e gatto.
- [x] Divise per mestiere, capi soli di fronte (Gemini rifiuta i prompt con persone): `outfit_doctor` (camice, anche per infermiere e farmacista), `outfit_police`, `outfit_overalls` (meccanico, idraulico, muratore), `outfit_apron` (panettiere, macellaio, barista, cuoco), `outfit_suit` (impiegato, avvocato, notaio, banca), `outfit_cassock` (prete, sagrestano). Alti 24-30 pixel: vanno sovrapposti al corpo e ridimensionati dalla sessione principale.
- [x] Copricapi: `hat_police`, `hat_chef`, `hat_hardhat` (muratore, elettricista), `hat_nurse`, `hat_postman` (anche corriere), `hat_clergy`.
- Mestieri senza divisa propria: usano i vestiti normali del villager.


## 7. Auto di fantasia

- [x] Undici auto viste dall'alto a 3/4, ognuna rivolta in basso a sinistra, larghe 48-74 pixel (la Bestia 4x4 è la più grossa): `car_fulmine` (supercar rossa), `car_r6` (coupé argento a goccia), `car_executive` (berlina blu scuro), `car_compact` (5 porte grigio chiaro), `car_petite` (citycar arancione), `car_mini` (citycar bianco perla), `car_bestia` (fuoristrada grigio antracite alto da terra), `car_cargo` (furgoncino bianco con cassone aperto), `car_urban` (SUV nero), `car_urban_plus` (SUV antracite più lungo), `car_family` (SUV verde salvia).
- Sono nel gioco (D-134): le viste di lato nel parcheggio, quattro diagonali in autosalone e officina. Le viste di fronte, da dietro e da dietro in diagonale non sono ancora usate: servono quando le auto si muoveranno.
- Difetti noti: Gemini le ha disegnate molto vicine a modelli reali (supercar, coupé anni '60, berlina tedesca, citycar giapponesi, pick-up americano). Su ogni auto resta un rettangolo chiaro dove andrebbe la targa, vuoto, senza lettere. Ombre e riflessi sono più realistici dello stile degli altri arredi.
- [x] Le altre viste delle stesse undici auto (sempre in `assets/sprites/furniture/`), così l'auto si può girare in tutte e otto le direzioni: `car_<nome>_side` (di lato, rivolta a sinistra), `car_<nome>_front` (di fronte), `car_<nome>_back` (da dietro), `car_<nome>_back_left` (da dietro in diagonale). `car_<nome>` resta la diagonale davanti-sinistra. Le viste a destra non esistono: in gioco si specchiano.
- Le nuove viste sono state chieste a Gemini allegando ogni volta l'immagine delle stesse auto già disegnate: le auto restano uguali da una vista all'altra.
- Difetti noti delle viste nuove: i SUV (`car_urban`, `car_urban_plus`, `car_family`) da dietro sono un po' più piccoli delle altre auto (le viste di fronte dei SUV sono state rifatte con camera bassa, `arredi_038`). Gemini ha scritto lettere e marchi su alcune auto (griglia della Bestia, simbolo sulla Petite): li ho cancellati a mano dove si leggevano, ma a piena risoluzione qualche segno resta su Executive e Fulmine.

### 8. Icone armi
- [x] 8 icone inventario 32 px (`item_pistola_p9`, `item_tamburo_38`, `item_doppia_canna`, `item_fucile_k`, `item_carabina_t4`, `item_lama_da_campo`, `item_mazza`, `item_coccio`). Originale `arredi_039`. Ridotte da immagine a bassa risoluzione, non pixel nativi: bordi un po' morbidi.

## 9. Terzo elenco: 38 disegni, fatti

In ordine di utilità. Ogni gruppo è una sola immagine di Gemini. Prima si incolla l'inizio uguale per tutte ("Come si chiedono a Gemini"), poi la riga in inglese del gruppo. La larghezza è quella del disegno in pixel; nel gioco si vede a circa metà.

### Priorità A: cose che nel gioco ci sono già ma non si vedono

**Immagine 1, piazza e case**

- [x] `bells` (12 px): pulsantiera dei campanelli, per gli appartamenti sopra i negozi.
- [x] `notice_board` (40 px): bacheca con fogli, per eventi ed elezioni.
- [x] `ballot_box` (20 px): urna per votare, al Municipio.
- [x] `crate` (28 px): cassa di legno chiusa con fori, per il contrabbando.

> a small brass doorbell panel with six buttons and no text; a wooden outdoor notice board on two posts with blank paper sheets; a plain white ballot box with a slot on top; a closed wooden crate with round air holes.

**Immagine 2, case**

- [x] `sofa` (56 px), `tv` (32 px), `washbasin` (24 px), `toilet` (20 px): salotto e bagno, nella casa del giocatore e in quelle degli abitanti.

> a simple two-seat fabric sofa seen from the front; a small television on a low wooden stand, screen off; a white bathroom washbasin with a mirror above it; a white toilet seen from the front.

**Immagine 3, soccorsi**

- [x] `police_car_side` (60 px): auto della polizia locale, per arresti e Municipio.
- [x] `ambulance_side` (70 px): ambulanza, per chi perde i sensi in una lotta.

Si allega anche `car_compact_side.png`, così restano nella stessa scala.

> a small white hatchback with one plain blue stripe and a blue roof light, seen exactly from the side, facing left; a white van with one plain orange stripe and a blue roof light, seen exactly from the side, facing left. No logo, no letters, no plate.

### Priorità B: negozi che oggi si somigliano tutti

**Immagine 4, parrucchiere e sartoria** (anche per le attività in casa)

- [x] `barber_chair` (24 px), `mirror` (24 px), `sewing_machine` (24 px, si appoggia sul tavolo), `mannequin` (18 px).

> a barber chair seen from the front; a tall wall mirror with a wooden frame; an old black sewing machine without any base table; a headless tailor's dress form on a wooden stand.

**Immagine 5, falegnameria, officina, banca**

- [x] `workbench` (48 px), `forge` (40 px), `car_lift` (70 px, l'auto ci va sopra), `safe` (28 px).

> a carpenter's workbench with a vise and a hand saw on top; a small brick blacksmith forge with glowing coals; an empty low two-post car lift seen from the side; a grey steel safe with a round dial.

**Immagine 6, portici e radio**

- [x] `flower_stand` (40 px), `newspaper_rack` (32 px), `bread_oven` (40 px), `microphone` (14 px, si appoggia sul tavolo).

> a wooden stand with buckets of colourful flowers; a newspaper and magazine rack with blank covers and no text; a baker's oven with a brick front and an iron door; a radio studio microphone on a short desk arm.

### Priorità C: eventi, cantina, chiesa

**Immagine 7, feste e cantina**

- [x] `stage` (64 px): palco basso, per assemblee, feste ed elezioni.
- [x] `party_table` (64 px): tavolo con tovaglia e cibo, anche per le cene del circolo.
- [x] `bunting` (64 px, si affianca): festone di bandierine.
- [x] `barrel` (28 px): botte, per la cantina e per il bar.

> a low empty wooden stage with two steps; a long table with a white tablecloth, plates of food and bottles without labels; a straight string of small coloured triangular flags, flat cut ends so that copies can be placed side by side; an upright oak wine barrel.

**Immagine 8, cantina, funerali, neonati**

- [x] `wine_press` (36 px): torchio, per quando la cantina avrà un interno.
- [x] `coffin` (48 px): bara chiusa con fiori, per i funerali in chiesa.
- [x] `gravestone` (20 px): lapide senza scritte, per un futuro cimitero.
- [x] `crib` (28 px): culla vuota, nelle case dove nasce qualcuno.

> an old wooden wine press with an iron screw; a closed simple wooden coffin with a bunch of white flowers on top, seen from the side; a plain grey gravestone without text; an empty wooden baby crib.

### Priorità D: icone per la Tasca, 32 px come le armi

**Immagine 9**

- [x] `item_bread`, `item_cheese`, `item_fruit`, `item_chocolate`.

> four small inventory icons, all the same size: a loaf of bread; a wedge of cheese; a red apple with a pear; an unwrapped chocolate bar.

**Immagine 10**

- [x] `item_wine_bottle`, `item_flowers`, `item_sweets`, `item_kitchen_knife`.

> four small inventory icons, all the same size: a red wine bottle without label; a small bunch of flowers; a paper tray of pastries; a kitchen knife with a wooden handle.

### Senza Gemini: si ricavano da quello che c'è

- Armi in mano: dalle icone `item_*`, rimpicciolite, ruotate e specchiate.
- Posa di chi colpisce e di chi cade a terra: con lo script dei corpi.
- Persone a letto: ci sono già in `persone/sdraiato/`.
- Divise e cappelli: i file ci sono, vanno adattati ai corpi.
- Luce dei lampioni di notte e fiamma degli spari: le disegna il gioco.

## 10. Vestiti, attrezzi e oggetti (ramo `grafica/sprite`)

Fatti l'8 dicembre 2026 insieme al terzo elenco, otto pezzi per immagine (`arredi_040` - `arredi_052`). Tutti insieme in `art_ref/arredi/tavola_040_052.png`. Quelli collegati al gioco sono elencati in D-138.

- [x] Vestiti, icone 32 px, `cloth_`: tshirt, shirt, sweater, hoodie, leather_jacket, coat, raincoat, dress, jeans, shorts, skirt, shoes, rubber_boots, sneakers, scarf, gloves, straw_hat, beanie, flat_cap, cap, glasses, handbag, backpack.
- [x] Abiti speciali e da lavoro, icone 32 px, `cloth_`: wedding_dress, tuxedo, football_shirt, firefighter, postman, hivis, dungarees, chef.
- [x] Attrezzi, icone 32 px, `item_`: hammer, wrench, saw, screwdriver, shovel, hoe, rake, axe, shears, watering_can, broom, fishing_rod, paint_roller, toolbox, flashlight, pickaxe, umbrella.
- [x] Oggetti, icone 32 px, `item_`: phone, keys, wallet, newspaper, medicine, coffee, gift, letter.
- [x] Mezzi di lato, verso sinistra: `bicycle_side` (40 px), `scooter_side` (36 px).
- [ ] Vestiti indossati: queste sono icone. Per vederli addosso servono strati per i 26 corpi, nelle viste e nelle pose del foglio.
- Difetti noti: il cestino della bicicletta è vuoto e quasi solo contorno; la pulsantiera dei campanelli ha un piedistallo; il festone ha i pali, quindi non si affianca; auto, furgone e scooter somigliano a modelli veri; i fiori e il giornalaio hanno poco dettaglio a questa misura.

## 11. Oggetti della vita di tutti i giorni (D-171)

Fogli originali in `art_ref/arredi/oggetti/`, venti icone per foglio, ritagliate a 32 px con `tools/sprites/sheet_to_native.py --rows 4 --icon 32 --holes`. Ogni icona è `assets/sprites/furniture/item_<nome>.png`; quelle che si possono comprare sono in `data/definitions/economy/catalogue.json`.

- [x] Icone: kitchen, fruit, pantry, home, bath, tech, school, health, camp, toys, build, value, sport, misc.
- [x] Mobili (`f_home`): armchair, coffee_table, floor_lamp, bunk_bed, desk, nightstand, bathtub, shower, washing_machine, dishwasher, stove, microwave. Vista di tre quarti, diversa da quella frontale degli arredi già in gioco.
- [x] Mezzi di lato, verso sinistra (`f_cars`): motorcycle, kick_scooter, van, bus, fire_truck, camper, tractor, excavator, tutti `_side`.
- [x] Mobili (`f_home2`): fireplace, piano, grandfather_clock, chest_of_drawers, shoe_rack, coat_stand, ironing_board, high_chair, stroller, dog_house, aquarium, radiator.
- [x] Parco e cortile (`f_park`): swing, slide, seesaw, sandbox, picnic_table, trash_bin, dumpster, mailbox, barbecue, beehive, well, clothesline.
- [x] Locali (`f_shop`): treadmill, weight_bench, pool_table, table_football, arcade, slot_machine, hospital_bed, dentist_chair, cash_register, vending_machine, cash_machine, shopping_trolley.
- [x] Campagna e strada (`f_farm`): fence, gate, tall_ladder, scarecrow, greenhouse, hay_bale, traffic_cone, road_barrier, rowing_boat, lion_statue, flag_pole, wood_stack.
- [x] Natura (`f_nature`): bush, pine, dead_tree, tree_stump, rock, pond, wild_flowers, cypress, olive_tree, fallen_log, red_mushrooms, berry_bush.
- [ ] Mobili e mezzi nuovi non sono ancora piazzati nelle mappe.
- [x] Pittura: icone item_canvas, item_tempera, item_oil_paints; i quadri sono disegnati dal gioco (`art_picture.gd`).
- [x] Suoni degli strumenti (`assets/audio`): guitar, violin, trumpet, accordion, flute, keyboard, drum, generati da `tools/audio/make_notes.py`.

## Oggetti in uso (`<nome>_on.png`)
- [x] `tv_on`, `washbasin_on`, `stove_on`, `fireplace_on`, `forge_on`, `washing_machine_on`, `computer_on`, `shower_on`. Stessa larghezza dell'originale; `stove_on` è più alto (54 contro 43) per pentola e vapore, va ancorato in basso. Da inserire nel gioco.
- [x] `fireplace_off`, `forge_off`: stato spento, ricavato dagli originali con uno script (niente Gemini).
