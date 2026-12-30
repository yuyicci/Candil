"""Looks for traces of a bad reading in the built data: cut paragraphs, loose marks, joined words.
Usage: python3 tools/check_srd.py"""
import json, re, statistics
from pathlib import Path

DATA = Path(__file__).resolve().parent.parent / "data"
COUNTS = {"spells": 319, "monsters": 317, "items": 240}


def load(name):
    return json.loads((DATA / name).read_text("utf8"))


def texts():
    options = load("compendium/options.json")
    for ident, job in options["classes"].items():
        for part in job["features"] + job["subclasses"] + job["subclasses"][0]["features"]:
            yield ident + "/" + part["name"], part["text"]
    for ident, race in options["races"].items():
        for name, text in race["traits"] + [t for s in race["subraces"] for t in s["traits"]]:
            yield ident + "/" + name, [text]
    for group in ("spells", "items"):
        for one in load("compendium/%s.json" % group):
            yield one["name"], one["text"]
    for one in load("compendium/monsters.json"):
        yield one["name"], [t for kind, t in one["text"] if kind == "p"]


suspicious = []
beasts = {one["name"] for one in load("compendium/monsters.json")}
for name, parts in texts():
    is_creature = name in beasts
    for text in parts:
        clean = text.strip("*• ")
        if not clean:
            suspicious.append((name, "vacío", text))
        elif clean[0].islower() and not text.startswith("•"):
            if not re.match(r"d\d+ ", clean) and not (is_creature and clean.startswith("*")):
                suspicious.append((name, "empieza en minúscula", text[:70]))
        elif re.search(r"[a-záéíóúñ,]$", clean) and len(clean) > 90 and not is_creature and "= " not in clean:
            suspicious.append((name, "acaba sin punto", text[-70:]))
        if re.search(r"\*\*.+\*\*.+|[a-z]\.[A-ZÁÉ]|\bDocumento de referencia|�|[a-záéíóú]-\s[a-z]", text):
            suspicious.append((name, "marca suelta", re.search(r".{0,30}(\*\*.+\*\*.|[a-z]\.[A-ZÁÉ]|Documento de ref|�|[a-záéíóú]-\s[a-z]).{0,30}", text)[0][:90]))
for name, amount in COUNTS.items():
    built = load("compendium/%s.json" % name)
    if len(built) != amount or len({one["name"] for one in built}) != amount:
        suspicious.append((name, "cuenta", "%d, %d nombres" % (len(built), len({one["name"] for one in built}))))
# The average of the hit dice is printed next to them: a wrong digit would show.
for one in load("compendium/monsters.json"):
    number = re.match(r"(\d+)d(\d+)([+-]\d+)?$", one["dice"])
    if not number or int(number[1]) * (int(number[2]) + 1) // 2 + int(number[3] or 0) != one["hp"]:
        suspicious.append((one["name"], "dados de golpe", "%s = %d" % (one["dice"], one["hp"])))
for one in suspicious:
    print("%s | %s | %s" % one)
print("%d avisos" % len(suspicious))
