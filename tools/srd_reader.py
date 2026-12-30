"""Turns the official PDF of the SRD 5.1 into an ordered list of (kind, text, page).

Kinds: h1 h2 h3 h4 (red titles), box (black titles of tables and side notes), p (paragraph; it starts with
**bold** when the document does), li (bullet), t (row of a table)."""
import html, re, subprocess

FOOTER = re.compile(r"Prohibida la reventa|o fotocopiar este documento|Documento de referencia del sistema 5\.1\.")
LABEL = re.compile(r"\*\*(Armadura|Armas|Herramientas|Tiradas de salvación|Habilidades):")  # They cut other paragraphs in two.
RED = {"#933634", "#943634"}


def pieces_of(pdf):
    xml = subprocess.run(["pdftohtml", "-xml", "-i", "-hidden", "-stdout", str(pdf)], capture_output=True, check=True).stdout.decode("utf8", "ignore")
    fonts = {}
    for chunk in re.split(r'<page number="', xml)[1:]:
        number, width = int(chunk[:chunk.index('"')]), int(re.search(r'width="(\d+)"', chunk)[1])
        for one in re.finditer(r'<fontspec id="(\d+)" size="(-?\d+)" family="([^"]+)" color="([^"]+)"', chunk):
            fonts[one[1]] = (int(one[2]), one[3].split("+")[-1], one[4])
        pieces = []
        for top, left, wide, high, font, body in re.findall(r'<text top="(-?\d+)" left="(-?\d+)" width="(-?\d+)" height="(-?\d+)" font="(\d+)">(.*?)</text>', chunk):
            text = html.unescape(re.sub(r"<[^>]+>", "", body)).replace("\u00a0", " ").replace("\u00ad", "")
            if text.strip():
                pieces.append({"top": int(top), "left": int(left), "right": int(left) + int(wide), "text": text, "font": fonts[font], "bold": "<b>" in body, "high": int(high)})
        yield number, width, pieces


def lines_of(pieces):
    """Pieces at the same height, joined."""
    lines = []
    for piece in sorted(pieces, key=lambda p: (p["top"], p["left"])):
        if lines and abs(lines[-1]["top"] - piece["top"]) <= 5:
            lines[-1]["parts"].append(piece)
        else:
            lines.append({"top": piece["top"], "parts": [piece]})
    for line in lines:
        line["parts"].sort(key=lambda p: p["left"])
        text, is_bold = "", False
        for part in line["parts"]:
            if part["bold"] != is_bold and part["font"][0] < 17:
                text, is_bold = text + "**", part["bold"]
            text += part["text"]
        line["text"] = re.sub(r"\s+", " ", text + ("**" if is_bold else "")).strip()
        line["left"], line["right"] = line["parts"][0]["left"], max(p["right"] for p in line["parts"])
        line["font"] = max((p["font"] for p in line["parts"] if p["text"].strip("• ")), default=line["parts"][0]["font"])
        line["is_text"] = any(p["font"][1] == "Cambria" for p in line["parts"])
    return lines


def kind_of(line):
    size, family, color = line["font"]
    if color in RED:
        return {39: "h1", 27: "h2", 21: "h3", 18: "h4"}.get(size, "h1" if size > 39 else "h4")
    if line["text"].startswith("•"):
        return "li"
    if line["is_text"]:
        return "p"
    return "box" if size >= 17 else "t"


def tidy(text):
    text = re.sub(r"\*\*(\s*)\*\*", r"\1", text)
    text = re.sub(r"\*\*(\s+)", r"** ", re.sub(r"(\s+)\*\*(?=\S)", r" **", text))
    return re.sub(r"\s+", " ", text).strip()


def read(pdf, first=1, last=9999, by_line=False):
    """With by_line, every line stays on its own: for the lists that have no other mark between entries."""
    out = []
    for number, width, pieces in pieces_of(pdf):
        if not first <= number <= last:
            continue
        ends = [p["top"] for p in pieces if p["text"].startswith("Documento de referencia del sistema 5.1.")]
        pieces = [p for p in pieces if not FOOTER.search(p["text"]) and not (ends and p["text"].strip().isdigit() and p["top"] >= ends[-1] - 6)]
        middle = width / 2
        for left, right in ((0, middle - 8), (middle - 8, width)):
            before = None
            edge = max((p["right"] for p in pieces if left <= p["left"] < right and p["font"][1] == "Cambria"), default=right)
            for line in lines_of([p for p in pieces if left <= p["left"] < right]):
                kind = kind_of(line)
                gap = line["top"] - before["top"] if before else 99
                start = out[-1] if out else ["", "", 0, None]
                indent = line["left"] - min(p["left"] for p in pieces if left <= p["left"] < right)
                is_new = start[0] != kind or kind == "t" or kind == "li" and line["text"].startswith("•")
                if kind == "p":
                    # A paragraph starts after a gap, or in bold as the first words of the line.
                    is_new = start[0] not in ("p", "li") or gap > 24 and before is not None or line["text"].startswith("**") and start[1].rstrip("* ").endswith((".", ":", "”", ")", "!", "?"))
                    # The next word had room in a line that ends in a full stop: the paragraph was over.
                    word = line["text"].replace("**", "").split(" ")[0]
                    if before and start[1].rstrip("* ").endswith((".", ":", "?", "!")) and word[:1].isupper() and before["right"] + 9 * (len(word) + 1) < edge - 12:
                        is_new = True
                    if LABEL.match(line["text"]):
                        is_new = True
                    if start[0] == "li" and indent < 8 and before is not None:
                        is_new = True
                elif kind in ("h1", "h2", "h3", "h4", "box") and start[0] == kind:
                    is_new = gap > 32 or before is None
                if is_new or by_line:
                    out.append([kind, line["text"], number, line])
                else:
                    joint = "" if start[1].endswith("-") and line["text"][:1].islower() else " "
                    start[1] = (start[1][:-1] if joint == "" else start[1]) + joint + line["text"]
                    # Bold that goes on in the next line.
                    start[1] = start[1].replace("** **", " ")
                before = line
    return [(kind, tidy(text).lstrip("• ").strip() if kind == "li" else tidy(text), page) for kind, text, page, _ in out]


if __name__ == "__main__":
    import sys
    for one in read(sys.argv[1], int(sys.argv[2]), int(sys.argv[3])):
        print(one[2], one[0].ljust(3), one[1][:int(sys.argv[4]) if len(sys.argv) > 4 else 150])
