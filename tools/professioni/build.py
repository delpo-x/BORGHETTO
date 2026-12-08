"""Builds professioni.json from fonti/. Run: python tools/professioni/build.py"""
import collections, csv, json, pathlib, re

from collegamenti import AFFINI, VOCI

HERE = pathlib.Path(__file__).parent
SRC = HERE / "fonti"
# One letter per historical trade, in file order. A judgement, not a source:
# n = niche or traditional craft today, r = re-enactment or museum, x = not as it was.
HISTORICAL = ("nnrrnnrrrrrrrnx" "nnnnrrnnnnnrxrnrnnnnnr" "nrnnnnnnnnrnrrxnnrrxnn"
              "rrnrxnxrnnnrxnrnnnrrrrrnr" "rrnrxrxrrnnrrnr" "nrnrnrrnnnnnnrnn")
CONTEXT = {"n": "nicchia", "r": "rievocazione", "x": "non_praticabile"}
STOP = set("delle degli della dello nella nelle nell dell alla alle altri altre assimilati assimilate professioni specialisti tecnici addetti "
           "operai operatori qualificate specializzati artigiani personale attivita generali grandi piccole".split())


def rows(name):
    with open(SRC / name, encoding="utf-8-sig", newline="") as f:
        return list(csv.DictReader(f, delimiter=";"))


def stems(text):
    return {w[:7] for w in re.findall(r"[^\W\d_]{4,}", text.lower()) if w not in STOP}


def main():
    official = {k: v for part in json.loads((SRC / "istat_cp2021.json").read_text("utf-8")) for k, v in part.items()}
    groups = {r[0]: r[1] for r in official["gruppi"]}
    out = [{"id": "istat_" + c.replace(".", "_"), "nome": n, "sinonimi": [], "sezione": "contemporanea", "settore": groups[c[:3]],
            "descrizione": d, "fonte": "ISTAT CP2021 " + c} for c, n, d in official["unita"]]
    names = {p["id"]: stems(p["nome"]) for p in out}
    freq = collections.Counter(s for v in names.values() for s in v)
    by_id = {p["id"]: p for p in out}

    def units(codes):
        out = []
        for c in codes.split():
            found = [i for i in by_id if i[6:].replace("_", "").startswith(c)]
            assert found, c
            out += found
        return out

    links = []
    for n, r in enumerate(rows("committente_contemporanee.csv")):
        name, code = r["Unita_Professionale"], r["Codice_Unita_Professionale"]
        mine = stems(name)
        # Rare words weigh more; both names must be mostly covered.
        def score(i):
            both = sum(1 / freq[s] for s in mine & names[i])
            return 2 * both / (sum(1 / freq.get(s, 1) for s in mine) + sum(1 / freq[s] for s in names[i]) or 1)
        # Entries read by hand are in VOCI; the others have one sure match by name.
        best = max(names, key=lambda i: (score(i), i))
        assert n in VOCI or score(best) >= 0.75, name
        to = units(VOCI[n]) if n in VOCI else [best]
        links.append({"voce": name, "codice_nel_csv": code, "collegata_a": to, "codice_corretto": any(by_id[i]["fonte"].endswith(" " + code) for i in to),
                      "collegamento": "letto" if n in VOCI else "automatico"})
        if len(to) == 1 and name.lower() != by_id[to[0]]["nome"].lower():
            by_id[to[0]]["sinonimi"].append(name)
    past = rows("committente_storiche.csv")
    assert len(past) == len(HISTORICAL)
    for n, (r, c) in enumerate(zip(past, HISTORICAL), 1):
        first, *more = [x.strip() for x in r["Mestiere_Storico"].split(" / ")]
        out.append({"id": "storico_%03d" % n, "nome": first, "sinonimi": more, "sezione": "storica", "settore": r["Settore"],
                    "descrizione": r["Descrizione_Mansione"], "fonte": "committente_storiche.csv riga %d" % (n + 1), "epoca": r["Epoca_Storica"],
                    "scomparsa": r["Causa_Estinzione_o_Sostituzione"], "contesto_oggi": CONTEXT[c], "contesto_fonte": "valutazione da rivedere", "affini_oggi": units(AFFINI.get(n, ""))})
    assert len({p["id"] for p in out}) == len(out)
    (HERE / "professioni.json").write_text(json.dumps({"schema_version": 1, "professioni": out, "voci_committente": links}, ensure_ascii=False, indent=1) + "\n", "utf-8", newline="\n")
    print(len(out), collections.Counter(p["sezione"] for p in out), collections.Counter(x["collegamento"] for x in links),
          "codici giusti", sum(x["codice_corretto"] for x in links), collections.Counter(p.get("contesto_oggi") for p in out))
    same = collections.defaultdict(list)
    for p in out:
        same[p["nome"].lower()].append(p["id"])
    print("nomi ripetuti", [v for v in same.values() if len(v) > 1])


main()
