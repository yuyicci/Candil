#!/usr/bin/env python3
"""Draws the icon: an oil lamp seen from the side, with its flame.

Usage: python3 tools/draw_icon.py      Output: assets/icon*.png
"""
from pathlib import Path
from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parent.parent / "assets"
CRIMSON, PAPER, FLAME = (138, 28, 28, 255), (247, 248, 243, 255), (244, 190, 92, 255)
BIG = 4


def curve(points, rounds=5):
    """Rounds the corners of a closed shape."""
    for _ in range(rounds):
        fresh = []
        for (ax, ay), (bx, by) in zip(points, points[1:] + points[:1]):
            fresh += [(ax * .75 + bx * .25, ay * .75 + by * .25), (ax * .25 + bx * .75, ay * .25 + by * .75)]
        points = fresh
    return points


def lamp(side, scale, ink, flame):
    """The lamp over nothing, centred. Its measures go from -1 to 1."""
    size = side * BIG
    image = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(image)
    at = lambda points: [(size / 2 + x * scale * size, size / 2 + y * scale * size) for x, y in points]
    # Handle: a ring at the left.
    (x0, y0), (x1, y1) = at([(-1.02, .02), (-.44, .60)])
    draw.ellipse((x0, y0, x1, y1), outline=ink, width=round(.13 * scale * size))
    # Body: a bowl that ends in a spout at the right.
    draw.polygon(at(curve([(-.70, .16), (-.2, .10), (.35, .14), (.72, -.10), (1.06, -.12), (1.0, .10), (.62, .50), (.30, .72), (-.34, .72), (-.66, .52)])), fill=ink)
    draw.polygon(at(curve([(-.34, .14), (-.26, -.06), (.10, -.06), (.18, .14)], 3)), fill=ink)
    # Foot.
    draw.polygon(at([(-.16, .66), (.14, .66), (.34, .92), (-.36, .92)]), fill=ink)
    # Flame.
    draw.polygon(at(curve([(.88, -.20), (.62, -.34), (.66, -.62), (.90, -1.04), (.98, -.72), (1.18, -.50), (1.10, -.26)])), fill=flame)
    return image.resize((side, side), Image.LANCZOS)


if __name__ == "__main__":
    # Android trims the borders of this one: the drawing stays in the middle.
    lamp(432, .25, PAPER, FLAME).save(OUT / "icon_foreground.png")
    lamp(432, .25, (255,) * 4, (255,) * 4).save(OUT / "icon_monochrome.png")
    Image.new("RGBA", (432, 432), CRIMSON).save(OUT / "icon_background.png")
    for side, name in ((192, "icon_192"), (512, "icon")):
        plate = Image.new("RGBA", (side * BIG, side * BIG), (0, 0, 0, 0))
        ImageDraw.Draw(plate).rounded_rectangle((0, 0, side * BIG - 1, side * BIG - 1), side * BIG * .22, fill=CRIMSON)
        plate = plate.resize((side, side), Image.LANCZOS)
        plate.alpha_composite(lamp(side, .33, PAPER, FLAME))
        plate.save(OUT / f"{name}.png")
