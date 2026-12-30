#!/usr/bin/env python3
"""Builds the rules, classes, spells, creatures and magic items of the app from the official SRD 5.1 in Spanish.

The document is published under CC BY 4.0 and can be downloaded from Wizards of the Coast:
https://media.wizards.com/2023/downloads/dnd/SRD_CC_v5.1_ES.pdf

Usage: python3 tools/build_srd.py SRD_CC_v5.1_ES.pdf      (needs pdftohtml, from poppler)
Output: data/compendium/{options,spells,monsters,items}.json and data/guides/granted.json, data/equipment.json
"""
import json, re, sys, unicodedata
from pathlib import Path
from srd_reader import read

DATA = Path(__file__).resolve().parent.parent / "data"
CLASSES = {"Bárbaro": "barbaro", "Bardo": "bardo", "Brujo": "brujo", "Clérigo": "clerigo", "Druida": "druida", "Explorador": "explorador", "Guerrero": "guerrero",
           "Hechicero": "hechicero", "Mago": "mago", "Monje": "monje", "Paladín": "paladin", "Pícaro": "picaro"}
# Title of the only speciality of each class: its id, and the level and name of the choice.
SPECIALITIES = {"Senda del Berserker": ("berserker", 3, "Senda primordial"), "Colegio del Conocimiento": ("conocimiento", 3, "Colegio bárdico"), "El Infernal": ("infernal", 1, "Patrón sobrenatural"),
                "Dominio de la Vida": ("vida", 1, "Dominio divino"), "Círculo de la Tierra": ("tierra", 2, "Círculo druídico"), "Cazador": ("cazador", 3, "Arquetipo de explorador"),
                "Campeón": ("campeon", 3, "Arquetipo marcial"), "Linaje Dracónico": ("draconico", 1, "Origen mágico"), "Escuela de Evocación": ("evocacion", 2, "Tradición arcana"),
                "Camino de la Mano Abierta": ("mano", 3, "Tradición monástica"), "Juramento de Entrega": ("entrega", 3, "Juramento sagrado"), "Ladrón": ("ladron", 3, "Arquetipo de pícaro")}
RACES = {"Elfo": "elfo", "Enano": "enano", "Humano": "humano", "Mediano": "mediano", "Dracónido": "draconido", "Gnomo": "gnomo", "Semielfo": "semielfo", "Semiorco": "semiorco", "Tiefling": "tiefling"}
SUBRACES = {"Alto elfo": ("alto", {"int": 1}), "Enano de las colinas": ("colinas", {"sab": 1}), "Piesligeros": ("piesligeros", {"car": 1}), "Gnomo de las rocas": ("rocas", {"con": 1})}
SCHOOLS = ("Abjuración", "Adivinación", "Conjuración", "Encantamiento", "Evocación", "Ilusionismo", "Nigromancia", "Transmutación")
SIZES = r"(Diminut|Pequeñ|Median|Grande|Enorme|Gargantuesc)"
problems = []


def plain(text):
    text = "".join(c for c in unicodedata.normalize("NFD", text.lower()) if not unicodedata.combining(c))
    return re.sub(r"[^a-z0-9/ ]", "", text).strip()


def bare(text):
    """Without the marks of bold, and with a space after the name of a trait."""
    text = re.sub(r"([.:])\s*\*\*\s*", r"\1 ", text)
    text = re.sub(r"([a-záéíóúñ)]\.)(?=[A-ZÁÉÍÓÚ])|(?<=[a-z])(?== )", r"\1 ", re.sub(r"\s+", " ", text.replace("**", "")))
    return re.sub(r"\s+([.,;:])", r"\1", text).strip()


def named(text):
    """A paragraph that starts in bold: (name, rest). Otherwise ("", text)."""
    found = re.match(r"\*\*(.{2,70}?)[.:]?\s*\*\*[.:]?\s*(.*)$", text)
    return (found[1].strip(), bare(found[2])) if found else ("", bare(text))


def joined(rows):
    """Rows of a table or of a side note, with their broken lines put together again."""
    if not rows:
        return []
    amount = sum(bool(re.match(r"[\d—*]", r)) for r in rows[1:])
    is_table = rows[0].startswith("**") and rows[0].endswith("**") or bool(re.match(r"d\d+ ", rows[0]))
    numbered = amount >= 2 and (is_table and bool(re.match(r"\*{0,2}d\d+", rows[0])) or amount >= len(rows) * 0.3)
    out = []
    for row in rows:
        if not out or out[-1].startswith("**") and out[-1].endswith("**"):
            starts = True
        elif numbered:
            starts = bool(re.match(r"[\d—]|\*\*", row))
        elif is_table:
            starts = not row[0].islower()
        else:
            starts = row.startswith("**") or bare(out[-1]).endswith((".", ":"))
        if starts:
            out.append(row)
        else:
            out[-1] = stuck(out[-1], row)
    return [bare(r) for r in out]


def stuck(text, more):
    """Two lines in one, without the hyphen of a broken word."""
    return text[:-1] + more if re.search(r"[a-záéíóúñ]-$", text) and more[:1].islower() else text + " " + more


def paragraphs(part):
    """The text of a section as the app shows it: paragraphs, with bullets, and small headings in **bold**."""
    out, rows = [], []
    for kind, text, _ in part + [("end", "", 0)]:
        if kind != "t" and rows:
            out, rows = out + joined(rows), []
        if kind == "t":
            rows.append(text)
        elif kind == "li":
            out.append("• " + bare(text))
        elif kind == "p":
            out.append(bare(text))
        elif kind != "end":
            out.append("**%s**" % bare(text))
    return mended(out)


def mended(texts):
    """A paragraph cut by a column or a page: the second half starts in lower case."""
    out = []
    for text in texts:
        if out and text[:1].islower() and not out[-1].startswith("**") and not re.search(r"[.:;!?”)]$", out[-1]):
            out[-1] += " " + text
        elif text:
            out.append(text)
    return out


def cut(flow, is_start):
    """Splits a flow in sections: [(title, [pieces])]."""
    sections = []
    for piece in flow:
        if is_start(piece):
            sections.append((bare(piece[1]), []))
        elif sections:
            sections[-1][1].append(piece)
    return sections


def between(flow, first, last):
    return [piece for piece in flow if first <= piece[2] <= last]


def level_of(text):
    """The level at which a feature is won: the first that its text tells."""
    found = re.search(r"nivel(?:es)? (\d+)", text[:260])
    return int(found[1]) if found else 1


def features_of(parts):
    result = []
    for title, part in parts:
        text = paragraphs(part)
        if text:
            result.append({"level": level_of(" ".join(text)), "name": title, "text": text})
    return result


def build_classes(flow):
    chapters = cut(between(flow, 8, 55), lambda p: p[0] == "h1")
    classes, extra = {}, {}
    for title, part in chapters:
        # The lists of invocations and metamagic have their own place in the app.
        table = [bare(t) for k, t, p in part if k == "t"]
        part = without_basics(drop_box(part, "El " + title.lower()))
        parts = []
        for name, inside in cut(part, lambda p: p[0] in ("h2", "h3")):
            parts.append((name, inside))
        basic, special, invocations = [], None, None
        for name, inside in parts:
            if name in SPECIALITIES:
                special = (name, inside)
            elif name == "Invocaciones Sobrenaturales" and invocations is None and any(k == "h4" for k, _, _ in inside):
                invocations = cut(inside, lambda p: p[0] == "h4")
            elif name not in ("Rasgos de clase", "Patrones sobrenaturales", "Arquetipos de explorador", "Arquetipos marciales", "Orígenes mágicos", "Tradiciones arcanas", "Tradiciones monásticas", "Juramentos sagrados", "Arquetipos de pícaro"):
                basic.append((name, inside))
        if invocations:
            extra["invocations"] = [{"name": n, "text": paragraphs(i)} for n, i in invocations]
        for name, inside in basic:
            if name == "Metamagia":
                extra["metamagic"] = [{"name": n, "text": paragraphs(i)} for n, i in cut(inside, lambda p: p[0] == "h4")]
        name, inside = special
        ident, level, sub_title = SPECIALITIES[name]
        features = features_of(cut(inside, lambda p: p[0] == "h4"))
        for one in features:
            one["level"] = max(level, one["level"])
        intro = []
        for piece in inside:
            if piece[0] == "h4":
                break
            intro.append(piece)
        own = features_of(basic)
        for one in own:
            if one["name"] == "Mejora de Característica":
                one["level"] = 4
        classes[CLASSES[title]] = {"features": sorted(own, key=lambda f: f["level"]), "sub_level": level, "sub_title": sub_title,
                                   "subclasses": [{"id": ident, "name": name, "text": paragraphs(intro) or [""], "features": sorted(features, key=lambda f: f["level"])}]}
        check_table(title, table, own)
    return classes, extra


def without_basics(part):
    """The columns of the document put the hit points, training and equipment of the class in the middle of its first features."""
    out, inside = [], False
    for piece in part:
        if piece[0][0] in "hb":
            inside = piece[0] == "h4" and piece[1] in ("Puntos de golpe", "Competencias", "Equipo")
        elif inside and piece[0] == "p" and not piece[1].startswith("**") and not piece[1].startswith("Además del que obtengas"):
            inside = False
        if not inside and not (piece[0] == "p" and re.match(r"\*\*(Armadura|Armas|Herramientas|Tiradas de salvación|Habilidades):", piece[1])):
            out.append(piece)
    return out


def drop_box(part, title):
    out, inside = [], False
    for piece in part:
        if piece[0] == "box":
            inside = piece[1] == title
        elif piece[0] != "t":
            inside = inside and piece[0] in ("li",)
        if not inside:
            out.append(piece)
    return out


def check_table(title, table, features):
    """The table of the class must tell the same levels as the texts."""
    rows, level = {}, 0
    for line in table:
        found = re.match(r"(\d+) \+\d (.*)", line)
        if found and int(found[1]) == level + 1 and level < 20:
            level = int(found[1])
            rows[level] = found[2]
        elif level and level <= 20:
            rows[level] += " " + line
    whole = {n: plain(r) for n, r in rows.items()}
    for one in features:
        words = [w for w in plain(one["name"]).split() if len(w) > 3]
        at = [n for n, r in whole.items() if all(w[:5] in r for w in words)]
        # The table of the monk comes by columns, so its rows cannot be read.
        if title != "Monje" and one["level"] not in at:
            problems.append("%s: «%s» a nivel %d, la tabla dice %s" % (title, one["name"], one["level"], at))


def build_races(flow):
    result = {}
    for title, part in cut(between(flow, 2, 7), lambda p: p[0] == "h2"):
        race = {"traits": [], "subraces": []}
        target = race["traits"]
        for kind, text, _ in part:
            name, rest = named(text)
            if kind == "h4" and bare(text) in SUBRACES:
                ident, bonus = SUBRACES[bare(text)]
                race["subraces"].append({"id": ident, "name": bare(text).title().replace(" De Las ", " de las "), "bonus": bonus, "traits": []})
                target = race["subraces"][-1]["traits"]
            elif kind == "p" and name:
                target.append([name, rest])
            elif kind in ("t", "li", "p") and target:
                target[-1][1] = (target[-1][1] + " " + bare(text)).strip()
        result[RACES[title]] = race
    return result


def build_background(flow):
    part = dict(cut(between(flow, 61, 63), lambda p: p[0] == "h3"))["Acólito"]
    one = {"name": "Acólito", "skills": ["Perspicacia", "Religión"], "text": [], "tools": "", "languages": "dos de tu elección.", "gear": "", "feature": "", "feature_text": [], "traits": [], "ideals": [], "bonds": [], "flaws": []}
    lists, target, heading = {"Rasgo de personalidad": "traits", "Ideal": "ideals", "Vínculo": "bonds", "Defecto": "flaws"}, None, ""
    for kind, text, page in part:
        if kind in ("h1", "h2"):
            break
        name, rest = named(text)
        if kind == "h4":
            heading = bare(text)
            if heading.startswith("Rasgo: "):
                one["feature"] = heading[7:]
        elif kind == "t":
            clean = bare(text)
            found = re.match(r"d\d (.*)", clean)
            if found:
                target = one[lists[found[1]]]
            elif re.match(r"\d ", clean):
                target.append(clean[2:])
            else:
                target[-1] += " " + clean
        elif name == "Equipo":
            one["gear"] = rest
        elif not name and heading.startswith("Rasgo"):
            one["feature_text"].append(rest)
        elif not name and not heading:
            one["text"].append(rest)
    return one


def build_spells(flow):
    spells = []
    pieces = between(flow, 120, 209)
    start = next(i for i, p in enumerate(pieces) if p[1] == "Descripciones de conjuros")
    end = next(i for i, p in enumerate(pieces) if p[1] == "Trampas")
    head = re.compile(r"^(%s)(?: de)? (?:nivel (\d)|\(truco\))\s*(\(ritual\))?" % "|".join(SCHOOLS), re.I)
    pieces = pieces[start + 1:end]
    for index, (title, part) in enumerate(cut_by_next(pieces, head)):
        found = head.match(bare(part[0][1]))
        facts, text = {}, []
        waiting = part[1:]
        body = []
        for piece in waiting:
            if len(facts) < 4 and piece[0] == "p":
                labels = re.split(r"(Tiempo de lanzamiento|Alcance|Componentes|Duración):", bare(piece[1]))
                if len(labels) > 1:
                    if labels[0].strip() and facts:
                        facts[list(facts)[-1]] += " " + labels[0].strip()
                    for name, value in zip(labels[1::2], labels[2::2]):
                        facts[name] = value.strip()
                    continue
                if facts:
                    facts[list(facts)[-1]] += " " + bare(piece[1])
                    continue
            body.append(piece)
        if len(facts) != 4:
            problems.append("conjuro «%s»: faltan datos %s" % (title, list(facts)))
            continue
        duration = facts["Duración"]
        spells.append({"name": title, "level": int(found[2] or 0), "school": found[1].lower(), "ritual": bool(found[3]), "concentration": duration.lower().startswith("concentración"),
                       "time": facts["Tiempo de lanzamiento"], "range": facts["Alcance"], "components": facts["Componentes"], "duration": duration, "text": paragraphs(body), "classes": [], "page": part[0][2]})
    spells.sort(key=lambda s: plain(s["name"]))
    for index, one in enumerate(spells):
        one["id"] = "c%d" % index
        one["key"] = plain(one["name"])
    add_lists(flow, spells)
    for one in spells:
        del one["key"]
        if not one["classes"]:
            problems.append("conjuro «%s»: en ninguna lista" % one["name"])
    return spells


def cut_by_next(pieces, head):
    """A spell starts at a title followed by its school and level."""
    sections = []
    for index, piece in enumerate(pieces):
        after = pieces[index + 1] if index + 1 < len(pieces) else ("", "", 0)
        if piece[0] in ("h3", "h4") and head.match(bare(after[1])):
            sections.append((bare(piece[1]), []))
        elif sections:
            sections[-1][1].append(piece)
    return sections


def names_in(text, known, where):
    """The known names in a text that has nothing between one and the next."""
    words, found, at = plain(text).split(), [], 0
    while at < len(words):
        for size in range(min(8, len(words) - at), 0, -1):
            if " ".join(words[at:at + size]) in known:
                found.append(known[" ".join(words[at:at + size])])
                at += size
                break
        else:
            problems.append("%s: no reconozco «%s»" % (where, " ".join(words[at:at + 4])))
            at += 1
    return found


def add_lists(flow, spells):
    known = {one["key"]: one for one in spells}
    job, level = "", 0
    for kind, text, page in between(flow, 111, 119):
        clean = bare(text)
        if clean.startswith("Conjuros de "):
            job = next(name for name in CLASSES if name.lower() == clean[12:].lower())
        elif kind[0] == "h" and re.match(r"(Trucos|Nivel \d)", clean):
            level = int(re.search(r"\d", clean)[0])
        elif job and kind == "p":
            for one in names_in(clean, known, "lista de " + job):
                one["classes"].append(job)
                if one["level"] != level:
                    problems.append("«%s» es de nivel %d y la lista de %s dice %d" % (one["name"], one["level"], job, level))


def build_items(flow):
    pieces = between(flow, 222, 273)
    start = next(i for i, p in enumerate(pieces) if p[1].startswith("Objetos mágicos de la A"))
    end = next(i for i, p in enumerate(pieces) if p[1] == "Objetos mágicos conscientes")
    kinds = re.compile(r"^(Objeto maravilloso|Poción|Anillo|Arma|Armadura|Bastón|Vara|Varita|Cetro|Pergamino|Escudo)", re.I)
    result = []
    tail = pieces[next(i for i, p in enumerate(pieces) if p[1] == "Artefactos"):]
    for title, part in cut_by_next(pieces[start + 1:end] + [("h1", "", 0)] + tail, kinds):
        kind, body = bare(part[0][1]), part[1:]
        while body and body[0][0] == "p" and body[0][1][:1].islower() and kind.count("(") > kind.count(")"):
            kind, body = kind + " " + bare(body[0][1]), body[1:]
        result.append({"name": title, "kind": kind, "text": paragraphs([p for p in body if p[0] not in ("h1", "h2")]), "page": part[0][2]})
    return sorted(result, key=lambda i: plain(i["name"]))


def build_monsters(flow):
    pieces = between(flow, 282, 388) + between(flow, 397, 437)
    kind = re.compile(r"^(\w+|Enjambre .*?) .*?" + SIZES)
    sections = []
    for index, piece in enumerate(pieces):
        after = " ".join(bare(p[1]) for p in pieces[index + 1:index + 4])
        if piece[0] in ("h2", "h3", "h4", "box") and re.search(SIZES + r"\w*\b", after[:70]) and "Clase de Armadura" in after:
            sections.append((bare(piece[1]), []))
        elif sections:
            # A family title closes the creature before it.
            sections[-1][1].append(piece if piece[0] not in ("h1", "h2", "h3") else ("stop", bare(piece[1]), piece[2]))
    return [one for one in (creature(title, part) for title, part in sections) if one]


ENTRY = re.compile(r"^(\*\*[^*]|Trucos \(|Nivel \d \(|A voluntad|\d/día|\*El |\*La |\*Los )")


def creature(title, part):
    lines, story, stopped = [], [], False
    for kind, text, page in part:
        if kind == "stop":
            stopped = True
        if stopped:
            continue
        if kind == "t":
            lines.append(text)
        elif kind == "box":
            lines.append("#" + bare(text))
        elif kind in ("p", "li", "h4"):
            story.append((kind, text, page))
    if len(lines) < 5:
        return None  # The title of a family, just before its first creature.
    blocks = []
    for line in lines:
        is_whole_bold = blocks and blocks[-1].startswith("**") and blocks[-1].endswith("**") and not re.search(r"[.:]\s*\*\*$", blocks[-1])
        if not blocks or line.startswith("#") or blocks[-1].startswith("#") or ENTRY.match(line) and not is_whole_bold:
            blocks.append(line)
        elif is_whole_bold:
            blocks[-1] = blocks[-1][:-2] + " " + line.removeprefix("**")
        else:
            blocks[-1] = stuck(blocks[-1], line)
    blocks = [b if b.startswith("#") else bare(b) for b in blocks]
    one = {"name": title, "kind": blocks[0]}
    text = []
    for block in blocks[1:]:
        found = re.match(r"(Clase de Armadura|Puntos de golpe|Velocidad|Desafío): (.*)", block, re.I)
        label = found[1].lower() if found else ""
        if label == "clase de armadura" and "ac" not in one:
            one["ac"] = int(re.match(r"\d+", found[2])[0])
            if "(" in found[2]:
                text.append(["p", "Armadura: " + found[2]])
        elif label == "puntos de golpe" and "hp" not in one:
            number = re.match(r"(\d+)\s*(?:\((.*?)\))?", found[2])
            one["hp"], one["dice"] = int(number[1]), (number[2] or "").replace(" ", "").replace("−", "-")
        elif label == "velocidad" and "speed" not in one:
            one["speed"] = found[2]
        elif block.startswith("FUE DES") and "scores" not in one:
            one["scores"] = [int(n) for n in re.findall(r"(\d+)\s*\(", block)]
        elif block.startswith("#"):
            text.append(["#", block[1:].upper()])
        else:
            if label == "desafío":
                one["cr"] = re.match(r"[\d/]+|—", found[2])[0]
            text.append(["p", block])
    if story:
        text += [["#", "SOBRE ESTA CRIATURA"]] + [["p", p] for p in mended([bare(t) for _, t, _ in story])]
    one["text"], one["page"], one["book"] = text, part[0][2], "SRD 5.1"
    lacks = [key for key in ("ac", "hp", "dice", "scores", "cr", "speed") if key not in one]
    if lacks or len(one.get("scores", [])) != 6:
        problems.append("criatura «%s»: falta %s %s" % (title, lacks, one.get("scores")))
        return None
    return one


PACKS = {
    "Paquete de artista": ("40 po", ["Mochila", "Petate", "Ropas de disfraz*2", "Vela*5", "Raciones (1 día)*5", "Cantimplora", "Útiles para disfrazarse"]),
    "Paquete de diplomático": ("39 po", ["Cofre", "Estuche para mapas o pergaminos*2", "Ropas de calidad", "Tinta (frasco de 30 ml)", "Pluma para escribir", "Lámpara", "Aceite (frasco)*2", "Papel (una hoja)*5", "Perfume (un vial)", "Lacre", "Jabón"]),
    "Paquete de erudito": ("40 po", ["Mochila", "Libro", "Tinta (frasco de 30 ml)", "Pluma para escribir", "Pergamino (una hoja)*10"]),
    "Paquete de explorador": ("10 po", ["Mochila", "Petate", "Utensilios de cocina", "Yesquero", "Antorcha*10", "Raciones (1 día)*10", "Cantimplora", "Cuerda de cáñamo (15 m)"]),
    "Paquete de explorador de mazmorras": ("12 po", ["Mochila", "Palanqueta", "Martillo", "Pitón*10", "Antorcha*10", "Yesquero", "Raciones (1 día)*10", "Cantimplora", "Cuerda de cáñamo (15 m)"]),
    "Paquete de ladrón": ("16 po", ["Mochila", "Bolas de metal (bolsa de 1000)", "Campana", "Vela*5", "Palanqueta", "Martillo", "Pitón*10", "Linterna sorda", "Aceite (frasco)*2", "Raciones (1 día)*5", "Yesquero", "Cantimplora", "Cuerda de cáñamo (15 m)"]),
    "Paquete de sacerdote": ("19 po", ["Mochila", "Manta", "Vela*10", "Yesquero", "Raciones (1 día)*2", "Cantimplora", "Túnica"]),
}
FAMILIES = {"Canalizadores arcanos": "Canalizador arcano: ", "Canalizadores druídicos": "Canalizador druídico: ", "Símbolos sagrados": "Símbolo sagrado: ", "Silla": "Silla: "}
FAMILY_SIZE = {"Canalizadores arcanos": 5, "Canalizadores druídicos": 4, "Símbolos sagrados": 3, "Silla": 4}
RENAMED = {"Ropas, disfraz": "Ropas de disfraz", "Pluma (para escribir)": "Pluma para escribir", "Estuche para mapa o pergamino": "Estuche para mapas o pergaminos", "Tienda para dos personas": "Tienda para dos"}


def pounds(text):
    """The app keeps weights in half kilos, whatever the unit of the document."""
    found = re.match(r"([\d,]+) (kg|g)", text)
    return round(float(found[1].replace(",", ".")) * (2 if found[2] == "kg" else 0.002), 3) if found else 0.0


def build_equipment(flow):
    rows = [bare(t) for k, t, p in between(flow, 65, 74) if k == "t"]
    result, halves, groups = [], [], {"Armas cuerpo a cuerpo sencillas": ("sencilla", False), "Armas a distancia sencillas": ("sencilla", True), "Armas cuerpo a cuerpo marciales": ("marcial", False), "Armas a distancia marciales": ("marcial", True)}
    group = None
    price = r"(\d+ p(?:c|p|o|e))"
    for row in rows:
        weapon = re.match(r"(.+?) ?" + price + r" (?:(\d+d\d+|\d+) (\w+)|—)$", row)
        if row in groups:
            group = groups[row]
        elif weapon and group and weapon[4] in ("contundente", "perforante", "cortante", None) and len(result) < 37:
            result.append({"name": weapon[1], "kind": "arma", "group": group[0], "ranged": group[1], "cost": weapon[2], "damage": weapon[3] or "", "damage_kind": weapon[4] or ""})
    start = next(i for i, r in enumerate(rows) if r == "Peso Propiedades")
    for row in rows[start + 1:]:
        found = re.match(r"([\d,]+ k?g|—) (.+)", row)
        if found and len(halves) < 37 and not re.search(price, row):
            halves.append([found[1], found[2]])
        elif halves and row == "pesada, recarga":
            halves[-1][1] += " " + row
    for one, (weight, notes) in zip(result, halves):
        notes = re.sub(r"alcance ", "", notes).replace("Arrojadizo", "Arrojadiza").replace("ligero", "ligera").replace("Ligero", "Ligera").replace("pesado", "pesada")
        one.update(weight=pounds(weight), notes="" if notes == "—" else re.sub(r"\((\d[\d,]*/\d[\d,]*)\)", r"(\1 m)", notes))
    if len(result) != 37 or len(halves) != 37:
        problems.append("armas: %d y %d propiedades" % (len(result), len(halves)))
    armour, group, limits = [], "", {"ligera": 99, "media": 2, "pesada": 0}
    weights = [r for r in rows if re.match(r"(—|Fue \d+|Desventaja)?.*\d kg$", r) and re.match(r"(—|Fue|Desventaja)", r)]
    for row in rows:
        if row.startswith("Armaduras "):
            group = row.split()[1].rstrip("s")
        found = re.match(r"(.+?) (\d+ po) \+?(\d+)(?: \+ modificador por Des.*)?$", row)
        if found and group and len(armour) < 13:
            is_shield = found[1] == "Escudo"
            armour.append({"name": found[1], "kind": "escudo" if is_shield else "armadura", "group": "escudo" if is_shield else group, "cost": found[2], "base": int(found[3]), "dex": 0 if is_shield else limits[group]})
    for one, row in zip(armour, weights[:13]):
        strength = re.search(r"Fue (\d+)", row)
        one.update(strength=int(strength[1]) if strength else 0, noisy="Desventaja" in row, weight=pounds(re.search(r"[\d,]+ kg", row)[0]))
    if len(armour) != 13 or len(weights) < 13:
        problems.append("armaduras: %d y %d pesos" % (len(armour), len(weights)))
    result += armour
    family, left = "", 0
    for piece in between(flow, 70, 74):
        row = bare(piece[1])
        if piece[0] != "t":
            continue
        if row in FAMILIES:
            family, left = FAMILIES[row], FAMILY_SIZE[row]
            continue
        row = re.sub(r"^((?:Burro|Mula|Caballo|Camello|Poni|Mastín|Bote).* p[oc]) .*$", r"\1", row)  # Speed and load, not weight.
        found = re.match(r"(.+?) " + price + r"(?: (—|[\d,]+ k?g)(?: \(llena\))?)?$", row)
        if not found or found[1].startswith("Paquete") or "por día" in found[1]:
            continue
        name = RENAMED.get(found[1], found[1])
        if left:
            name, left = family + name[0].lower() + name[1:], left - 1
        if name not in [one["name"] for one in result]:
            result.append({"name": name, "kind": "equipo", "cost": found[2], "weight": pounds(found[3] or "")})
    names = {one["name"] for one in result}
    for name, (cost, holds) in PACKS.items():
        for inside in holds:
            if inside.split("*")[0] not in names:
                problems.append("%s: no existe «%s»" % (name, inside))
        result.append({"name": name, "kind": "paquete", "cost": cost, "weight": 0, "holds": holds})
    return result


def build_granted(flow, spells):
    """Spells that a speciality gives."""
    known = {plain(one["name"]): one for one in spells}

    def rows(title, first, last, start=0):
        out, inside = [], False
        for kind, text, _ in between(flow, first, last):
            if kind == "box" or kind[0] == "h":
                inside = kind == "box" and bare(text) == title
            elif inside and kind == "t" and not text.startswith("**"):
                found = re.match(r"(\d+) (.*)", bare(text))
                if found:
                    out.append([int(found[1]), found[2]])
                elif out:
                    out[-1][1] += " " + bare(text)
        if not out:
            problems.append("sin filas: " + title)
        result = []
        for level, names in out:
            for name in names.split(","):
                if plain(name) in known:
                    result.append([level, known[plain(name)]["name"]])
                else:
                    problems.append("%s: no reconozco «%s»" % (title, name))
        return result

    return {"always": {"clerigo/vida": rows("Conjuros de dominio de la Vida", 21, 25), "paladin/entrega": rows("Conjuros del Juramento de Entrega", 48, 53)},
            "terrain": {land: rows(land, 28, 29) for land in ("Ártico", "Bosque", "Costa", "Desierto", "Montaña", "Pantano", "Pradera")},
            "also": {"brujo/infernal": [name for _, name in rows("Conjuros adicionales del Infernal", 19, 21)]}}


def write(name, value):
    path = DATA / name
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, ensure_ascii=False, separators=(",", ":")), encoding="utf8")


def main():
    flow = [tuple(p) for p in json.loads(Path(sys.argv[1]).read_text("utf8"))] if sys.argv[1].endswith(".json") else read(sys.argv[1])
    classes, extra = build_classes(flow)
    own = json.loads((DATA / "guides/backgrounds.json").read_text("utf8")) if (DATA / "guides/backgrounds.json").exists() else []
    feats = [{"name": n, "text": paragraphs(p)} for n, p in cut(between(flow, 78, 78), lambda p: p[0] == "h3")]
    spells, monsters, items = build_spells(flow), build_monsters(flow), build_items(flow)
    monsters.sort(key=lambda m: plain(m["name"]))
    for index, one in enumerate(monsters):
        one["id"] = "m%d" % index
    write("compendium/options.json", {"classes": classes, "races": build_races(flow), "backgrounds": [build_background(flow)] + own, "feats": feats,
                                      "invocations": extra["invocations"], "metamagic": extra["metamagic"], "manoeuvres": [], "disciplines": []})
    write("compendium/spells.json", spells)
    write("compendium/monsters.json", monsters)
    write("compendium/items.json", items)
    gear = build_equipment(flow)
    write("equipment.json", gear)
    write("guides/granted.json", build_granted(flow, spells))
    print("%d conjuros, %d criaturas, %d objetos mágicos, %d clases, %d objetos comunes" % (len(spells), len(monsters), len(items), len(classes), len(gear)))
    print("\n".join(problems) or "sin problemas")


if __name__ == "__main__":
    main()
