#!/usr/bin/env python3
"""Generate data/zones/ext_borghetto.json, the exterior map of Borghetto.

Borghetto is the invented comune of the game (docs/DECISIONS.md, D-013). Its
street layout is derived from Torbiato (Adro, BS) in OpenStreetMap
(c) OpenStreetMap contributors, ODbL 1.0, simplified as described in
docs/MAP_REFERENCE.md. One tile = 16 px, about 5 m. Every name shown in game
(streets, church, houses, shops) is invented.

WARNING: the map has been edited by hand since (parked cars, lamps, D-124).
Running this script overwrites those edits.

Standard library only. Usage, from the project root:
    python tools/mapgen/borghetto_exterior.py
    python tools/mapgen/borghetto_exterior.py --preview map.png   (needs Pillow)

The script fails loudly if a building overlaps a road or a door has no free
tile in front of it, so layout mistakes cannot reach the game data.
"""
import json
import os
import sys

W, H = 64, 64                                   # rows 48-63: south-west expansion (D-021)
WALKABLE = set(".=:PfDl")
g = [["."] * W for _ in range(H)]


def put(x, y, ch, allow=None):
    if not (0 <= x < W and 0 <= y < H):
        raise ValueError(f"({x},{y}) outside the map")
    if allow is not None and g[y][x] not in allow:
        raise ValueError(f"({x},{y}) is {g[y][x]!r}: cannot place {ch!r}")
    g[y][x] = ch


def put_if_grass(x, y, ch):
    if 0 <= x < W and 0 <= y < H and g[y][x] == ".":
        g[y][x] = ch


def rect(x0, y0, x1, y1, ch, allow=None):
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            if 0 <= x < W and 0 <= y < H:
                put(x, y, ch, allow)


# --- vineyards (Franciacorta): rows of vines with walkable lanes ----------
for y in range(35, H):
    for x in range(46, W):
        if y % 2 == 1:
            g[y][x] = "v"
for y in range(0, 13):
    for x in range(50, W):
        if y % 2 == 1:
            g[y][x] = "v"

# --- roads -----------------------------------------------------------------
ROAD = "="
rect(30, 0, 31, 22, ROAD)                      # north road (OSM: Via San Zeno)
for x in range(0, 30):                         # diagonal from north-west (OSM: Via Castello)
    y = 6 + round(x * 16 / 29)
    rect(x, y, x, y + 2, ROAD)
rect(32, 24, 46, 25, ROAD)                     # east road (OSM: Via Vittorio Emanuele III)
for x in range(46, W):
    y = 24 + min(4, round((x - 46) * 4 / 6))
    rect(x, y, x, y + 1, ROAD)
for y in range(26, H):                         # south-west road (OSM: Via Dosso in Torbiato)
    x = 28 - round((y - 26) * 12 / 21)
    rect(x, y, x + 2, y, ROAD)
rect(0, 36, 22, 37, ROAD)                      # west road (OSM: Via Lovera)
rect(12, 4, 29, 5, ROAD)                       # north side road (OSM: Via Santi Faustino e Giovita)
rect(12, 6, 13, 13, ROAD)                      # north-west side road (OSM: Via Aldo Moro)

# --- piazza, parking, sports field -----------------------------------------
rect(26, 20, 37, 28, ":")
rect(25, 23, 25, 28, ":")
rect(23, 12, 29, 17, "P")
rect(33, 2, 42, 13, "h")
rect(34, 3, 41, 12, "f")
put(33, 7, "f")
put(33, 8, "f")

# --- church and bell tower (public building, real name) --------------------
rect(34, 15, 39, 19, "C", allow={"."})
rect(40, 14, 41, 17, "C", allow={"."})
put(36, 19, "d")
put(33, 22, "F", allow={":"})                  # drinking fountain
put(35, 23, "b", allow={":"})                  # bench
put(37, 21, "T", allow={":"})
put(37, 27, "T", allow={":"})


def building(x0, y0, x1, y1, door, open_door=False, ch="#", on=(".", "v")):
    rect(x0, y0, x1, y1, ch, allow=set(on))
    put(door[0], door[1], "D" if open_door else "d")


# --- the three prototype buildings (invented names) ------------------------
building(19, 23, 24, 27, (24, 25), open_door=True)   # Bar Al Campanile
building(39, 27, 44, 31, (41, 27), open_door=True)   # Alimentari La Dispensa
building(14, 9, 18, 12, (16, 12), open_door=True)    # Casa del giocatore

# --- other houses: closed doors (the ones that host activities are in ACTIVITY) ----------------------------------------------
HOUSES = [
    ((2, 1, 6, 4), (4, 4)), ((7, 4, 10, 7), (8, 7)), ((14, 0, 18, 2), (16, 2)),
    ((20, 0, 25, 2), (22, 2)), ((1, 12, 5, 15), (3, 12)),
    ((13, 19, 17, 22), (15, 19)), ((10, 25, 15, 29), (15, 27)),
    ((17, 29, 21, 33), (21, 31)), ((12, 39, 17, 43), (14, 39)), ((2, 40, 7, 44), (4, 40)),
    ((2, 28, 7, 32), (4, 32)), ((23, 41, 27, 44), (23, 43)), 
    ((47, 30, 51, 33), (49, 30)), ((54, 31, 58, 34), (56, 31)),
]
for r, door in HOUSES:
    building(*r, door)

# --- activity buildings (GDD 17.10, D-021): fixed places, invented names ----
# Interiors come in later phases: the door is closed and says so openly.
ACTIVITY = [
    ("bld_municipio", "Municipio", "Uffici comunali, polizia locale, ufficio postale, biblioteca al piano di sopra.",
     (42, 18, 46, 22), (44, 22)),
    ("bld_palazzo_uffici", "Palazzo degli uffici", "Banca al piano terra; studi di avvocato e notaio, agenzia immobiliare.",
     (29, 29, 32, 31), (30, 29)),
    ("bld_portici_nord", "Portici nord", "Panetteria, pasticceria, macelleria, edicola-tabaccheria.",
     (26, 20, 29, 21), (27, 21)),
    ("bld_portici_sud", "Portici sud", "Fioreria, parrucchiere, sartoria, ristorante.",
     (34, 29, 37, 31), (36, 29)),
    ("bld_poliambulatorio", "Poliambulatorio", "Farmacia al piano terra; medico, dentista, oculista, psicologo, infermiere.",
     (20, 8, 23, 11), (21, 11)),
    ("bld_casa_media", "Casa dei media", "Redazione del giornale, studio della radio, studio della TV locale.",
     (7, 16, 11, 19), (9, 16)),
    ("bld_negozi_via_roma", "Negozi di Via Roma", "Ferramenta, negozio di PC e ricambi, negozio di animali.",
     (48, 19, 51, 22), (49, 22)),
    ("bld_scuola", "Scuola", "Scuola e asilo, accanto al campo sportivo.",
     (43, 8, 48, 12), (45, 12)),
    ("bld_falegnameria", "Falegnameria", "Zona artigianale.", (18, 49, 23, 52), (18, 50)),
    ("bld_officina", "Officina", "Meccanico e fabbro, con cortile comune.", (18, 54, 24, 57), (18, 55)),
    ("bld_autosalone", "Autosalone", "Auto usate: compravendita e permuta.", (18, 59, 24, 62), (18, 60)),
    ("bld_rifugio", "Rifugio e veterinario", "Rifugio per cani e gatti, ambulatorio veterinario.",
     (1, 50, 6, 54), (6, 52)),
]
for bid, _name, _text, r, door in ACTIVITY:
    # Portici nord close the north-west corner of the piazza, on its paving.
    building(*r, door, on=(".", ":") if bid == "bld_portici_nord" else (".", "v"))
# Building lots (D-020): walkable, buyable and buildable during the game.
LOTS = [(26, 50, 31, 54), (26, 57, 31, 61), (1, 57, 6, 62)]
for x0, y0, x1, y1 in LOTS:
    rect(x0, y0, x1, y1, "l", allow={"."})
building(30, 33, 39, 42, (34, 33), ch="K")             # cantina (generic winery)

# --- street signs -----------------------------------------------------------
SIGNS = {
    (25, 49): "Zona artigianale",
    (25, 19): "Via del Castello", (29, 18): "Via San Rocco",
    (38, 23): "Via Roma", (25, 29): "Via del Dosso",
    (21, 35): "Via dei Vigneti", (29, 3): "Via della Pieve", (11, 6): "Via dei Gelsi",
}
for (x, y) in SIGNS:
    put(x, y, "S", allow={"."})

# --- trees -------------------------------------------------------------------
for x in range(46, W, 3):
    put_if_grass(x, 34, "T")
for y in range(14, 34, 3):
    put_if_grass(63, y, "T")
for p in [(0, 20), (0, 23), (8, 22), (9, 33), (16, 46), (26, 31), (28, 9), (44, 15), (46, 13),
          (45, 2), (47, 6), (1, 46), (10, 46), (5, 34), (27, 47), (43, 41), (45, 44)]:
    put_if_grass(*p, "T")

# --- zone metadata -------------------------------------------------------------
SPAWNS = {"start": [16, 13], "casa_out": [16, 13], "bar_out": [25, 25], "alimentari_out": [41, 26]}
DOORS = [
    {"id": "door_bar", "at": [24, 25], "building": "bld_bar_campanile",
     "to_zone": "int_bar_campanile", "to_spawn": "entrance"},
    {"id": "door_alimentari", "at": [41, 27], "building": "bld_alimentari",
     "to_zone": "int_alimentari", "to_spawn": "entrance"},
    {"id": "door_casa", "at": [16, 12], "building": "bld_casa_giocatore",
     "to_zone": "int_casa_giocatore", "to_spawn": "entrance"},
]
INTERACTABLES = [
    {"id": "church_door", "at": [36, 19], "kind": "door_closed", "verb": "Bussa",
     "title": "Chiesa parrocchiale",
     "text": "Il portone è chiuso. Sopra l'ingresso, il campanile segna il tempo del paese."},
    {"id": "fountain", "at": [33, 22], "kind": "fountain", "verb": "Bevi",
     "title": "Fontanella", "text": "Acqua fresca. Un signore di passaggio ti fa un cenno di saluto."},
    {"id": "bench", "at": [35, 23], "kind": "bench", "verb": "Siediti",
     "title": "Panchina", "text": "Ti siedi un momento a guardare la piazza."},
    {"id": "cantina_door", "at": [34, 33], "kind": "door_closed", "verb": "Bussa",
     "title": "Cantina", "text": "Un cartello avvisa: «Visite su appuntamento»."},
]
for i, ((x, y), name) in enumerate(sorted(SIGNS.items())):
    INTERACTABLES.append({"id": f"sign_{i}", "at": [x, y], "kind": "sign", "verb": "Leggi",
                          "title": "Cartello stradale", "text": name})
for bid, name, text, _r, door in ACTIVITY:
    INTERACTABLES.append({"id": bid + "_door", "at": list(door), "kind": "door_closed", "verb": "Guarda",
                          "title": name, "text": text + " L'interno non è ancora disponibile."})
for i, (x0, y0, x1, y1) in enumerate(LOTS):
    INTERACTABLES.append({"id": f"lot_{i}", "at": [x0, y0], "kind": "lot", "verb": "Guarda",
                          "title": "Lotto edificabile",
                          "text": "Terreno libero. Un giorno qui si potrà costruire e aprire un'attività."})
for i, (_, door) in enumerate(HOUSES):
    INTERACTABLES.append({"id": f"house_{i}", "at": list(door), "kind": "door_closed",
                          "verb": "Bussa", "title": "Porta di casa", "text": "Nessuno risponde."})

LEGEND = {".": "grass", "=": "road", ":": "paving", "#": "house", "C": "church", "D": "door",
          "d": "door_closed", "T": "tree", "F": "fountain", "b": "bench", "P": "parking",
          "f": "pitch", "v": "vineyard", "h": "hedge", "S": "sign", "K": "winery", "l": "lot"}


def check():
    for name, (x, y) in SPAWNS.items():
        if g[y][x] not in WALKABLE or g[y][x] == "D":
            raise ValueError(f"spawn {name} at ({x},{y}) is {g[y][x]!r}")
    for d in DOORS:
        x, y = d["at"]
        if g[y][x] != "D":
            raise ValueError(f"door {d['id']} at ({x},{y}) is {g[y][x]!r}")
    for it in INTERACTABLES:
        x, y = it["at"]
        if not any(0 <= x + dx < W and 0 <= y + dy < H and g[y + dy][x + dx] in WALKABLE
                   for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
            raise ValueError(f"interactable {it['id']} at ({x},{y}) has no free side")


def main():
    check()
    root = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    zone = {
        "schema_version": 1,
        "id": "ext_borghetto",
        "name": "Borghetto",
        "kind": "exterior",
        "attribution": "Struttura stradale derivata da OpenStreetMap (c) contributori OSM, ODbL 1.0",
        "legend": LEGEND,
        "rows": ["".join(r) for r in g],
        "spawns": SPAWNS,
        "doors": DOORS,
        "interactables": INTERACTABLES,
    }
    out = os.path.join(root, "data", "zones", "ext_borghetto.json")
    os.makedirs(os.path.dirname(out), exist_ok=True)
    with open(out, "w", encoding="utf-8", newline="\n") as f:
        json.dump(zone, f, ensure_ascii=False, indent="\t")
        f.write("\n")
    print("written", out)
    if "--preview" in sys.argv:
        from PIL import Image  # optional, preview only
        colors = {".": (106, 156, 74), "=": (92, 92, 98), ":": (201, 183, 156), "#": (181, 101, 62),
                  "C": (216, 207, 192), "D": (107, 66, 38), "d": (74, 45, 26), "T": (47, 107, 47),
                  "F": (127, 184, 216), "b": (138, 106, 67), "P": (122, 122, 128), "f": (79, 154, 60),
                  "v": (93, 122, 46), "h": (61, 107, 51), "S": (224, 192, 112), "K": (160, 138, 112),
                  "l": (160, 140, 98)}
        im = Image.new("RGB", (W, H))
        im.putdata([colors[c] for row in g for c in row])
        im.resize((W * 8, H * 8), Image.NEAREST).save(sys.argv[sys.argv.index("--preview") + 1])


if __name__ == "__main__":
    main()
