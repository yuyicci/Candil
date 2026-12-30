#!/usr/bin/env python3
"""Cuts the public-domain works listed in tools/pictures.json and writes them, with their credits.

Usage: python3 -I tools/build_art.py FOLDER [--fetch]
FOLDER keeps the originals; --fetch downloads from Wikimedia Commons, slowly, the ones that are missing.
Output: data/art/**.art (WebP), data/compendium/art.json, CREDITS.md and the credits of data/app.json
"""
import json, re, sys, time, urllib.request
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
LIMITS = {"scenes": (1000, 1300), "heroes": (520, 720), "monsters": (560, 560), "adventure": (1000, 1000)}
SRD = """Esta obra incluye materiales extraídos del Documento de referencia del sistema 5.1 ("SRD 5.1") de Wizards of the Coast LLC, que está disponible en https://dnd.wizards.com/es/resources/systems-reference-document. El SRD 5.1 tiene la licencia Creative Commons Atribución/Reconocimiento 4.0 Licencia Pública Internacional, que está disponible en https://creativecommons.org/licenses/by/4.0/legalcode.es."""


def fetch(work, path):
    address = work["url"].split("?")[0]
    # Commons serves small copies in a few sizes only, and asks not to take the large ones.
    size = next((side for side in (1280, 960, 500) if work["width"] > side), 0)
    if size:
        name = address.rsplit("/", 1)[1]
        address = address.replace("//upload.wikimedia.org/wikipedia/commons/", "//upload.wikimedia.org/wikipedia/commons/thumb/") + "/%dpx-" % size + name
    request = urllib.request.Request(address, headers={"User-Agent": "public-domain-art-finder/1.0"})
    path.write_bytes(urllib.request.urlopen(request, timeout=60).read())
    time.sleep(1)


def main():
    folder = Path(sys.argv[1])
    works = json.loads((ROOT / "tools/pictures.json").read_text())
    kinds = {}
    for work in works:
        source = folder / (work["id"] + ".img")
        if not source.exists():
            if "--fetch" not in sys.argv:
                sys.exit("falta " + work["id"])
            fetch(work, source)
        original = Image.open(source).convert("RGB")
        for use in work["uses"]:
            x0, y0, x1, y1 = use.get("cut", [0, 0, 1, 1])
            w, h = original.size
            picture = original.crop((int(x0 * w), int(y0 * h), int(x1 * w), int(y1 * h)))
            group = use["to"].split("/")[0]
            picture.thumbnail(LIMITS[group], Image.LANCZOS)
            path = ROOT / "data/art" / (use["to"] + ".art")
            path.parent.mkdir(parents=True, exist_ok=True)
            picture.save(path, "WEBP", quality=82, method=5)
            for kind in use.get("kinds", []):
                kinds[kind] = use["to"].split("/")[1]
    (ROOT / "data/compendium/art.json").write_text(json.dumps(kinds, ensure_ascii=False, indent=1) + "\n")
    works.sort(key=lambda work: (work["by"], work["date"], work["title"]))
    lines = ["%s, «%s»%s" % (work["by"], work["title"], " (%s)" % work["date"] if work["date"] else "") for work in works]
    app = json.loads((ROOT / "data/app.json").read_text())
    app["credits"] = [
        ["Reglas", SRD + "\n\nLos textos se han reordenado y adaptado para esta app. Candil es compatible con quinta edición."],
        ["Ilustraciones", "Obras de dominio público, recortadas para la app:\n" + ";\n".join(lines) + "."],
        ["Aventura, mapas y consejos", "Originales de Candil, con licencia Creative Commons Atribución 4.0."],
        ["Letra e iconos", "Alegreya y Alegreya Sans, de Juan Pablo del Peral (Huerta Tipográfica), con licencia SIL Open Font License 1.1. Iconos de Lucide, con licencia ISC."],
        ["Motor", "Hecho con Godot Engine, con licencia MIT. Copyright © 2014 en adelante, colaboradores de Godot Engine; © 2007-2014, Juan Linietsky y Ariel Manzur. godotengine.org/license"],
    ]
    (ROOT / "data/app.json").write_text(json.dumps(app, ensure_ascii=False, indent=1) + "\n")
    table = ["# Créditos", "", "## Reglas", "", SRD, "", "Los textos se han reordenado y adaptado para la app.", "", "## Ilustraciones", "", "Todas son de dominio público y se han recortado. La lista vive en `tools/pictures.json`.", "", "| Autor | Obra | Fecha | Origen | Usada en |", "|---|---|---|---|---|"]
    for work in works:
        table.append("| %s | %s | %s | [Wikimedia Commons](%s) | %s |" % (work["by"], work["title"].replace("|", "/"), work["date"], work["page"].replace("(", "%28").replace(")", "%29"), ", ".join("`%s`" % use["to"] for use in work["uses"])))
    table += ["", "## Mapas, aventura, consejos y sonidos", "", "Originales de este proyecto, [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/legalcode.es). Los mapas y los sonidos salen de `tools/draw_maps.py` y `tools/make_sounds.py`.", "", "## Letra, iconos y motor", "", "- Alegreya y Alegreya Sans, de Juan Pablo del Peral (Huerta Tipográfica): SIL OFL 1.1, en `assets/fonts/OFL.txt`.", "- Iconos de Lucide: ISC, en `assets/icons/LICENSE.txt`.", "- [Godot Engine](https://godotengine.org/license): MIT.", ""]
    (ROOT / "CREDITS.md").write_text("\n".join(table))
    print("%d obras, %d dibujos" % (len(works), sum(len(work["uses"]) for work in works)))


if __name__ == "__main__":
    main()
