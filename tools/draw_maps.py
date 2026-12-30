#!/usr/bin/env python3
"""Draws the maps of the adventure: ink and watercolour over paper.

Usage: python3 tools/draw_maps.py      Output: data/art/adventure/{camino,vadogris,molino,torre}.art (WebP)
"""
import math, random
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path
import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "data/art/adventure"
W, H, BIG = 1200, 1600, 2
INK = (45, 38, 32)
FONT = ROOT / "assets/fonts/alegreya-latin-800-normal.woff2"


def noise(width, height, cell, seed):
    """Soft clouds between 0 and 1."""
    rng = np.random.default_rng(seed)
    total, weight = np.zeros((height, width)), 0
    for step in range(4):
        size = max(4, cell >> step)
        small = Image.fromarray((rng.random((height // size + 2, width // size + 2)) * 255).astype("uint8"))
        layer = np.asarray(small.resize((width, height), Image.BICUBIC), dtype=float) / 255
        total, weight = total + layer / (step + 1), weight + 1 / (step + 1)
    total /= weight
    return (total - total.min()) / (total.max() - total.min())


class Sheet:
    def __init__(self, base, seed):
        self.rng = random.Random(seed)
        self.seed = seed
        self.size = (W * BIG, H * BIG)
        self.image = self.wash(base, 26, 200)

    def wash(self, color, depth=22, cell=120, size=(W, H)):
        """A layer of one colour with the uneven look of watercolour."""
        self.seed += 1
        width, height = size
        shade = (noise(width, height, cell, self.seed) - .5) * 2 * depth + (np.random.default_rng(self.seed).random((height, width)) - .5) * 9
        pixels = np.clip(np.array(color, dtype=float)[None, None, :] + shade[:, :, None], 0, 255).astype("uint8")
        return Image.fromarray(pixels).resize((width * BIG, height * BIG), Image.BICUBIC)

    def scaled(self, points):
        return [(x * BIG, y * BIG) for x, y in points]

    def wobbly(self, points, amount=5, closed=True):
        """The same line drawn by a hand: more points, a little out of place."""
        out, pairs = [], list(zip(points, points[1:] + (points[:1] if closed else [])))
        for (ax, ay), (bx, by) in pairs:
            steps = max(2, int(math.hypot(bx - ax, by - ay) / 16))
            for step in range(steps):
                t = step / steps
                out.append((ax + (bx - ax) * t + self.rng.uniform(-amount, amount), ay + (by - ay) * t + self.rng.uniform(-amount, amount)))
        if not closed:
            out.append(points[-1])
        return out

    def smooth(self, points, rounds=3, closed=True):
        for _ in range(rounds):
            fresh = []
            for (ax, ay), (bx, by) in zip(points, points[1:] + (points[:1] if closed else [])):
                fresh += [(ax * .75 + bx * .25, ay * .75 + by * .25), (ax * .25 + bx * .75, ay * .25 + by * .75)]
            points = fresh
        return points

    def fill(self, points, color, edge=INK, line=3.0, depth=18, cell=70, shadow=0):
        """Paints a shape. Only its own corner of the paper is touched, to go fast."""
        pad = 24 + shadow * 3
        left, top = max(0, int(min(p[0] for p in points)) - pad), max(0, int(min(p[1] for p in points)) - pad)
        right, bottom = min(W, int(max(p[0] for p in points)) + pad), min(H, int(max(p[1] for p in points)) + pad)
        size = ((right - left) * BIG, (bottom - top) * BIG)
        at = (left * BIG, top * BIG)
        part = Image.new("L", size, 0)
        ImageDraw.Draw(part).polygon([((x - left) * BIG, (y - top) * BIG) for x, y in points], fill=255)
        if shadow:
            dark = ImageChops.offset(part, shadow * BIG, shadow * BIG).filter(ImageFilter.GaussianBlur(shadow * BIG * .7)).point(lambda v: int(v * .42))
            self.image.paste((25, 22, 20), at, dark)
        self.image.paste(self.wash(color, depth, cell, (right - left, bottom - top)), at, part)
        if edge:
            # Paint gathers at the borders.
            inner = ImageChops.subtract(part, part.filter(ImageFilter.GaussianBlur(9 * BIG))).point(lambda v: int(v * .55))
            self.image.paste(tuple(int(c * .55) for c in color), at, inner)
            self.line(points + points[:1], edge, line)
        mask = Image.new("L", self.size, 0)
        mask.paste(part, at)
        return mask

    def line(self, points, color=INK, width=3.0):
        draw = ImageDraw.Draw(self.image)
        spots = self.scaled(points)
        draw.line(spots, fill=color, width=max(1, round(width * BIG)), joint="curve")
        r = width * BIG / 2
        for x, y in (spots[0], spots[-1]):
            draw.ellipse((x - r, y - r, x + r, y + r), fill=color)

    def disc(self, x, y, r, color, edge=INK, line=2.5, shadow=0):
        points = [(x + r * math.cos(a / 24 * math.tau), y + r * math.sin(a / 24 * math.tau)) for a in range(24)]
        self.quick(points, color, shadow, edge, line)

    def tree(self, x, y, r, color):
        points = []
        bumps = self.rng.randint(7, 10)
        for a in range(bumps * 6):
            t = a / (bumps * 6) * math.tau
            far = r * (.86 + .14 * abs(math.sin(t * bumps / 2)))
            points.append((x + far * math.cos(t), y + far * math.sin(t)))
        tone = self.rng.randint(-14, 14)
        color = tuple(max(0, min(255, c + tone)) for c in color)
        self.quick(points, color, 8)
        for _ in range(5):
            a, far = self.rng.uniform(0, math.tau), r * self.rng.uniform(.15, .6)
            cx, cy = x + far * math.cos(a), y + far * math.sin(a)
            self.arc(cx, cy, r * .2, self.rng.uniform(150, 250), tuple(int(c * .62) for c in color))

    def quick(self, points, color, shadow=0, edge=INK, line=2.4):
        """A small thing in flat colour: many of them must be drawn fast."""
        if shadow:
            left, top = min(p[0] for p in points), min(p[1] for p in points)
            right, bottom = max(p[0] for p in points), max(p[1] for p in points)
            pad = 14
            box = (int((left - pad) * BIG), int((top - pad) * BIG), int((right + pad + shadow) * BIG), int((bottom + pad + shadow) * BIG))
            mask = Image.new("L", (box[2] - box[0], box[3] - box[1]), 0)
            ImageDraw.Draw(mask).polygon([(x * BIG - box[0] + shadow * BIG, y * BIG - box[1] + shadow * BIG) for x, y in points], fill=105)
            self.image.paste((22, 24, 20), box[:2], mask.filter(ImageFilter.GaussianBlur(4 * BIG)))
        draw = ImageDraw.Draw(self.image)
        draw.polygon(self.scaled(points), fill=color)
        if edge:
            draw.line(self.scaled(points + points[:2]), fill=edge, width=round(line * BIG), joint="curve")

    def arc(self, x, y, r, start, color, width=2.0, sweep=110):
        ImageDraw.Draw(self.image).arc([(x - r) * BIG, (y - r) * BIG, (x + r) * BIG, (y + r) * BIG], start, start + sweep, fill=color, width=round(width * BIG))

    def ripples(self, mask, amount, color):
        spots = np.argwhere(np.asarray(mask.resize((W, H))) > 200)
        for _ in range(amount):
            y, x = spots[self.rng.randrange(len(spots))]
            length = self.rng.uniform(14, 40)
            if x + length < W and mask.getpixel((int((x + length) * BIG), int(y) * BIG)) > 200:
                self.line([(x + length * t / 6, y + math.sin(t * 1.3) * 2.4) for t in range(7)], color, 1.7)

    def reeds(self, x, y, amount=6):
        for _ in range(amount):
            cx, lean, tall = x + self.rng.uniform(-13, 13), self.rng.uniform(-7, 7), self.rng.uniform(16, 32)
            self.line([(cx, y), (cx + lean * .4, y - tall * .6), (cx + lean, y - tall)], (74, 84, 48), 2.2)
            if self.rng.random() < .4:
                self.line([(cx + lean, y - tall), (cx + lean * 1.1, y - tall - 8)], (96, 62, 38), 4.6)

    def planks(self, start, end, width, color=(150, 118, 82), step=17, missing=0.0):
        (ax, ay), (bx, by) = start, end
        length = math.hypot(bx - ax, by - ay)
        ux, uy = (bx - ax) / length, (by - ay) / length
        for index in range(int(length / step)):
            if self.rng.random() < missing:
                continue
            at, turn, wide = index * step, self.rng.uniform(-.06, .06), width / 2 + self.rng.uniform(-5, 5)
            cx, cy = ax + ux * (at + step / 2), ay + uy * (at + step / 2)
            px, py = -uy + turn * ux, ux + turn * uy
            half = step * .45
            tone = self.rng.randint(-16, 16)
            self.quick([(cx + px * wide - ux * half, cy + py * wide - uy * half), (cx + px * wide + ux * half, cy + py * wide + uy * half), (cx - px * wide + ux * half, cy - py * wide + uy * half), (cx - px * wide - ux * half, cy - py * wide - uy * half)], tuple(c + tone for c in color), 4, INK, 1.8)

    def stones(self, x, y, amount, spread, big=12):
        for _ in range(amount):
            cx, cy, r = x + self.rng.gauss(0, spread), y + self.rng.gauss(0, spread), self.rng.uniform(big * .4, big)
            turn = self.rng.uniform(0, 6)
            tone = self.rng.randint(-14, 14)
            self.quick([(cx + r * self.rng.uniform(.8, 1.15) * math.cos(turn + a), cy + r * .8 * math.sin(turn + a)) for a in (0, 1.1, 2, 3.1, 4.2, 5.3)], (146 + tone, 143 + tone, 134 + tone), 3, INK, 1.8)

    def tiles(self, mask, color, step=50, brick=True):
        """The joints between the stones of a floor."""
        layer = Image.new("RGBA", self.size, (0, 0, 0, 0))
        draw = ImageDraw.Draw(layer)
        for row in range(H // step + 1):
            y = row * step
            draw.line([(x * BIG, (y + self.rng.uniform(-1.5, 1.5)) * BIG) for x in range(0, W + 1, 30)], fill=color + (120,), width=3)
            for col in range(W // step + 2):
                x = col * step + (step / 2 if brick and row % 2 else 0) + self.rng.uniform(-4, 4)
                draw.line([(x * BIG, y * BIG), ((x + self.rng.uniform(-2, 2)) * BIG, (y + step) * BIG)], fill=color + (120,), width=3)
        self.image.paste(layer.convert("RGB"), mask=ImageChops.multiply(layer.getchannel("A"), mask))

    def boards(self, box, step=26, across=False):
        x0, y0, x1, y1 = box
        lines = range(int((y0 if across else x0) + step), int(y1 if across else x1), step)
        for at in lines:
            self.line([(x0, at), (x1, at)] if across else [(at, y0), (at, y1)], (104, 78, 52), 1.7)
            cut = self.rng.uniform(.2, .8)
            if across:
                self.line([(x0 + (x1 - x0) * cut, at), (x0 + (x1 - x0) * cut, at + step)], (104, 78, 52), 1.7)
            else:
                self.line([(at, y0 + (y1 - y0) * cut), (at + step, y0 + (y1 - y0) * cut)], (104, 78, 52), 1.7)

    def room(self, points, floor, wall=(92, 84, 76), thick=16):
        """A floor with its thick wall around."""
        self.line(points + points[:1], INK, thick + 7)
        mask = self.fill(points, floor, None, depth=14)
        self.line(points + points[:1], wall, thick)
        return mask

    def door(self, x, y, wide, is_flat=True, color=(171, 128, 78)):
        w, h = (wide, 22) if is_flat else (22, wide)
        self.quick([(x - w / 2, y - h / 2), (x + w / 2, y - h / 2), (x + w / 2, y + h / 2), (x - w / 2, y + h / 2)], color, 0, INK, 2.5)

    def house(self, x, y, w, h, color, turn=0.0):
        def spin(px, py):
            a = math.radians(turn)
            return x + px * math.cos(a) - py * math.sin(a), y + px * math.sin(a) + py * math.cos(a)
        for px, py in ((-w / 2, -h / 2), (w / 2, -h / 2), (w / 2, h / 2), (-w / 2, h / 2)):
            self.disc(*spin(px * 1.08, py * 1.1), 6, (96, 72, 50), line=2)
        half = [spin(-w / 2, -h / 2), spin(w / 2, -h / 2), spin(w / 2, 0), spin(-w / 2, 0)]
        other = [spin(-w / 2, 0), spin(w / 2, 0), spin(w / 2, h / 2), spin(-w / 2, h / 2)]
        self.quick(half + [], tuple(int(c * 1.08) for c in color), 12)
        self.quick(other, tuple(int(c * .8) for c in color), 0)
        for row in range(1, 6):
            for sign in (-1, 1):
                py = sign * h / 2 * row / 6
                self.line([spin(-w / 2 + 4, py), spin(w / 2 - 4, py)], tuple(int(c * .58) for c in color), 1.4)
        self.line([spin(-w / 2, 0), spin(w / 2, 0)], INK, 3.4)
        self.quick([spin(w * .22 + a, -h * .2 + b) for a, b in ((-9, -9), (9, -9), (9, 9), (-9, 9))], (120, 108, 98), 4)

    def lamp(self, x, y, r=60):
        self.glow(x, y, r, r, (255, 214, 120), 150, r * .38)
        self.disc(x, y, 7, (255, 236, 170), (120, 70, 20), 2.4)

    def glow(self, x, y, wide, tall, color, strength, blur):
        pad = int(blur * 3)
        box = Image.new("L", (int((wide + pad) * 2 * BIG), int((tall + pad) * 2 * BIG)), 0)
        ImageDraw.Draw(box).ellipse([pad * BIG, pad * BIG, (pad + wide * 2) * BIG, (pad + tall * 2) * BIG], fill=strength)
        self.image.paste(color, (int((x - wide - pad) * BIG), int((y - tall - pad) * BIG)), box.filter(ImageFilter.GaussianBlur(blur * BIG)))

    def label(self, x, y, text, size=40):
        font = ImageFont.truetype(str(FONT), size * BIG)
        draw = ImageDraw.Draw(self.image)
        if text.isdigit():
            r = size * .74
            self.disc(x, y, r, (247, 243, 230), (138, 28, 28), 4)
            draw.text((x * BIG, y * BIG), text, font=font, fill=(138, 28, 28), anchor="mm")
        else:
            draw.text((x * BIG, y * BIG), text, font=font, fill=(52, 40, 30), anchor="mm", stroke_width=5 * BIG, stroke_fill=(243, 236, 214))

    def grid(self, step=50):
        layer = Image.new("RGBA", self.size, (0, 0, 0, 0))
        draw = ImageDraw.Draw(layer)
        for x in range(step, W, step):
            draw.line([(x * BIG, 0), (x * BIG, H * BIG)], fill=(20, 20, 20, 34), width=2)
        for y in range(step, H, step):
            draw.line([(0, y * BIG), (W * BIG, y * BIG)], fill=(20, 20, 20, 34), width=2)
        self.image.paste(layer.convert("RGB"), mask=layer.getchannel("A"))

    def save(self, name):
        picture = self.image.resize((W, H), Image.LANCZOS)
        shade = 1 - .34 * np.clip(np.hypot(*np.meshgrid(np.linspace(-1, 1, W), np.linspace(-1, 1, H))) - .72, 0, 1)
        picture = Image.fromarray((np.asarray(picture) * shade[:, :, None]).astype("uint8"))
        OUT.mkdir(parents=True, exist_ok=True)
        picture.save(OUT / (name + ".art"), "WEBP", quality=84, method=5)


GRASS, MARSH, MUD, STONE, WOOD = (138, 150, 96), (96, 126, 116), (158, 138, 100), (172, 166, 150), (176, 142, 100)
LEAVES = (92, 118, 70)


def draw_road():
    s = Sheet(GRASS, 11)
    left = s.smooth([(-60, -60), (250, -60), (200, 200), (300, 420), (170, 640), (240, 880), (120, 1100), (210, 1340), (150, 1660), (-60, 1660)])
    right = s.smooth([(1260, 240), (1040, 330), (1000, 560), (1090, 760), (980, 960), (1060, 1200), (930, 1400), (1000, 1660), (1260, 1660)])
    for pond in (left, right):
        s.ripples(s.fill(s.wobbly(pond, 3), MARSH), 90, (150, 176, 164))
    road = [(690, -40), (640, 200), (560, 430), (620, 700), (560, 960), (640, 1230), (600, 1650)]
    edge = s.smooth([(x - 78, y) for x, y in road] + [(x + 78, y) for x, y in reversed(road)])
    s.fill(s.wobbly(edge, 5), MUD, (110, 92, 62), 2.4)
    for side in (-26, 26):
        s.line(s.smooth([(x + side, y) for x, y in road], closed=False), (124, 104, 72), 4)
    for x, y, r in ((420, 560, 46), (760, 1000, 40), (450, 1240, 34)):
        s.ripples(s.fill(s.smooth(s.wobbly([(x - r * 1.5, y), (x, y - r), (x + r * 1.5, y), (x, y + r)], 6)), (122, 142, 128)), 5, (164, 184, 172))
    # The alder across the road, with its branches.
    s.line([(395, 640), (840, 560)], INK, 47)
    s.line([(395, 640), (840, 560)], (122, 96, 70), 40)
    for a, b in (((420, 628), (800, 560)), ((430, 646), (810, 578))):
        s.line(s.wobbly([a, b], 3, False), (86, 66, 48), 2.4)
    for x, y in ((820, 500), (880, 540), (860, 610), (930, 570), (800, 640)):
        s.tree(x, y, 44, (118, 134, 78))
    for x, y in ((330, 150), (420, 70), (400, 300), (860, 120), (960, 200), (840, 300), (900, 420), (400, 860), (330, 1000), (840, 820), (880, 1120), (780, 1330), (350, 1400), (440, 1500), (820, 1500), (900, 60), (1120, 110), (330, 760)):
        s.tree(x, y, s.rng.uniform(42, 66), LEAVES)
    for x, y in ((470, 480), (720, 470), (450, 740), (740, 720)):
        s.tree(x, y, 28, (126, 138, 74))
    s.stones(500, 1090, 9, 26)
    s.stones(730, 260, 7, 22)
    for x, y in ((215, 300), (255, 700), (200, 960), (230, 1240), (1010, 480), (1030, 860), (990, 1290), (240, 520), (1000, 1080)):
        s.reeds(x, y, 9)
    # The oil cart.
    s.quick([(560, 1290), (670, 1290), (670, 1450), (560, 1450)], (156, 116, 74), 9)
    for x in (585, 615, 645):
        for y in (1315, 1350, 1385, 1420):
            s.disc(x, y, 13, (118, 84, 54), line=2)
    for x, y in ((551, 1320), (679, 1320), (551, 1425), (679, 1425)):
        s.quick([(x - 6, y - 24), (x + 6, y - 24), (x + 6, y + 24), (x - 6, y + 24)], (96, 72, 50))
    s.grid()
    s.save("camino")


def draw_village():
    s = Sheet(GRASS, 23)
    river = s.smooth([(-60, 820), (200, 780), (430, 860), (700, 800), (930, 880), (1260, 800), (1260, 1660), (-60, 1660)])
    water = s.fill(s.wobbly(river, 3), MARSH)
    s.ripples(water, 200, (150, 176, 164))
    for points in ([(700, -40), (670, 180), (600, 380), (590, 640), (600, 830)], [(600, 520), (380, 540), (180, 480)], [(596, 560), (800, 580), (1010, 500)]):
        edge = s.smooth([(x - 26, y + 14) for x, y in points] + [(x + 26, y - 14) for x, y in reversed(points)])
        s.fill(s.wobbly(edge, 3), MUD, (120, 100, 68), 1.8)
    s.planks((600, 800), (600, 1180), 62)
    s.planks((600, 1120), (300, 1130), 44)
    s.planks((600, 1050), (890, 1060), 44)
    s.planks((890, 1060), (1120, 1230), 30, missing=.12)
    for x, y, w, h, c, t in ((240, 330, 130, 92, (150, 92, 70), 8), (400, 250, 116, 86, (142, 104, 72), -6), (150, 600, 120, 88, (128, 100, 78), 4), (340, 670, 128, 92, (158, 100, 74), -4),
                             (820, 260, 132, 92, (150, 96, 72), 5), (980, 340, 116, 84, (134, 104, 80), -8), (900, 690, 126, 90, (152, 98, 70), 3), (1070, 620, 112, 82, (140, 106, 76), 10),
                             (430, 400, 112, 80, (146, 100, 74), 12), (300, 1050, 118, 82, (138, 104, 78), 0), (420, 1220, 112, 80, (150, 96, 70), 0), (880, 960, 122, 84, (144, 98, 72), 0), (780, 1190, 112, 80, (132, 102, 78), 0)):
        s.house(x, y, w, h, c, t)
    s.house(740, 480, 190, 128, (166, 84, 62), -3)
    # The chapel, with its bell tower.
    s.house(480, 100, 96, 156, (124, 122, 128), 0)
    s.disc(480, 196, 27, (150, 148, 150), line=3, shadow=6)
    s.line([(480, 178), (480, 214)], INK, 4)
    s.line([(468, 190), (492, 190)], INK, 4)
    for x, y in ((90, 180), (150, 90), (60, 330), (270, 130), (1100, 150), (1010, 90), (1150, 260), (900, 90), (90, 720), (560, 40), (1140, 470), (240, 470), (1020, 760), (480, 760), (330, 60)):
        s.tree(x, y, s.rng.uniform(34, 54), LEAVES)
    for x, y in ((120, 900), (260, 880), (1080, 930), (1150, 1050), (80, 1300), (200, 1500), (500, 1480), (820, 1400), (1000, 1520), (680, 1330)):
        s.reeds(x, y, 10)
    for x, y, t in ((505, 1010, 0), (700, 1150, 1), (240, 1180, 0)):
        boat = [(-46, 0), (-20, -16), (30, -14), (50, 0), (30, 14), (-20, 16)]
        s.quick([(x + (a if not t else b), y + (b if not t else a)) for a, b in boat], (150, 112, 72), 6)
        s.quick([(x + (a if not t else b) * .7, y + (b if not t else a) * .6) for a, b in boat], (108, 78, 50), 0, INK, 1.4)
    for x, y in ((740, 560), (600, 1190), (400, 330), (980, 410), (480, 230), (300, 1000), (880, 1010), (250, 400), (900, 745)):
        s.lamp(x, y, 46)
    for x, y, text in ((740, 400, "Posada"), (585, 100, "Capilla"), (740, 1255, "Embarcadero"), (640, 1430, "El Cenagal"), (930, 1290, "a la torre"), (120, 400, "al molino")):
        s.label(x, y, text, 46 if text == "El Cenagal" else 34)
    s.save("vadogris")


def draw_mill():
    s = Sheet(MARSH, 37)
    s.ripples(Image.new("L", s.size, 255), 230, (142, 168, 156))
    s.fill(s.wobbly(s.smooth([(-60, 1150), (260, 1180), (420, 1290), (760, 1260), (1000, 1340), (1260, 1300), (1260, 1660), (-60, 1660)]), 4), GRASS)
    s.planks((560, 1400), (560, 1130), 70, missing=.06)
    # Ground floor: the wheel room.
    low = [(330, 700), (900, 700), (900, 1140), (330, 1140)]
    s.room(low, WOOD)
    s.boards((340, 710, 890, 1130))
    s.door(560, 1140, 78)
    for x, y, r in ((560, 850, 82), (690, 800, 48), (640, 940, 40)):
        teeth = []
        for a in range(48):
            far = r * (1.1 if a % 4 < 2 else .95)
            teeth.append((x + far * math.cos(a / 48 * math.tau), y + far * math.sin(a / 48 * math.tau)))
        s.quick(teeth, (138, 104, 70), 8)
        for a in range(3):
            s.line([(x - r * .8 * math.cos(a * 1.047), y - r * .8 * math.sin(a * 1.047)), (x + r * .8 * math.cos(a * 1.047), y + r * .8 * math.sin(a * 1.047))], (88, 64, 42), 7)
        s.disc(x, y, r * .2, (90, 86, 82))
    for x, y in ((390, 760), (430, 760), (470, 760), (390, 800), (430, 800), (390, 840), (430, 840), (470, 800), (390, 880)):
        s.disc(x, y, 18, (118, 84, 54), line=2.2, shadow=4)
    for ax, ay, bx, by, c in ((760, 900, 880, 960, (168, 88, 70)), (760, 1010, 880, 1070, (110, 128, 132)), (370, 1010, 470, 1090, (176, 156, 96))):
        s.quick([(ax, ay), ((ax + bx) / 2 + 8, (ay + by) / 2 - 24), (bx, by), ((ax + bx) / 2 - 8, (ay + by) / 2 + 24)], c, 6)
    # The great wheel, outside.
    s.quick([(912, 760), (1010, 760), (1010, 1090), (912, 1090)], (120, 92, 64), 10)
    for y in range(770, 1090, 32):
        s.line([(914, y), (1008, y)], INK, 3)
    s.line([(690, 925), (1000, 925)], (84, 62, 44), 13)
    # Upper floor and cellar, apart.
    high = [(120, 120), (610, 120), (610, 520), (120, 520)]
    s.room(high, (186, 152, 108))
    s.boards((130, 130, 600, 510), across=True)
    s.quick([(300, 170), (430, 170), (446, 260), (284, 260)], (214, 200, 168), 9)
    s.quick([(330, 185), (400, 185), (400, 240), (330, 240)], (150, 60, 50), 0)
    for x, y in ((180, 180), (210, 230), (170, 280), (540, 180), (560, 230), (520, 270)):
        s.tree(x, y, 26, (206, 192, 160))
    s.disc(500, 420, 38, (112, 100, 92), shadow=6)
    s.disc(500, 420, 26, (206, 150, 86), line=2)
    for x in (280, 320, 360, 400, 440):
        s.lamp(x, 285, 26)
    s.quick([(150, 420), (230, 420), (230, 500), (150, 500)], (96, 70, 48))
    for y in range(432, 500, 14):
        s.line([(152, y), (228, y)], (176, 140, 98), 5)
    cave = [(720, 130), (1090, 130), (1090, 500), (720, 500)]
    wet = s.room(cave, (104, 128, 122), (84, 80, 76), 20)
    s.tiles(wet, (60, 72, 70), 46)
    s.ripples(wet, 34, (160, 184, 176))
    s.quick([(1000, 150), (1070, 150), (1070, 230), (1000, 230)], (150, 146, 136), 5)
    s.quick([(1015, 170), (1056, 170), (1056, 208), (1015, 208)], (150, 106, 62), 3)
    for x, y in ((800, 390), (930, 300)):
        s.disc(x, y, 30, (112, 140, 82), shadow=6)
        for sign in (-1, 1):
            s.disc(x + sign * 15, y - 23, 8, (226, 212, 120), line=2)
    for x, y, text in ((365, 90, "Desván"), (905, 90, "Sótano"), (260, 640, "Planta baja")):
        s.label(x, y, text, 34)
    for x, y in ((90, 1240), (200, 1330), (330, 1420), (800, 1400), (950, 1460), (1110, 1410), (120, 1500), (700, 1530), (1080, 1560)):
        s.tree(x, y, s.rng.uniform(38, 58), LEAVES)
    for x, y in ((420, 1330), (300, 1230), (720, 1310), (860, 1330), (1130, 1300), (200, 700), (180, 960), (1100, 720), (1120, 1130), (660, 620), (230, 1120)):
        s.reeds(x, y, 9)
    for x, y in ((490, 1230), (630, 1230), (490, 1330), (630, 1330), (400, 1200), (740, 1200)):
        s.lamp(x, y, 44)
    for x, y, text in ((560, 1430, "1"), (520, 1020, "2"), (365, 370, "3"), (850, 210, "4")):
        s.label(x, y, text, 40)
    s.grid()
    s.save("molino")


def draw_tower():
    s = Sheet((78, 104, 100), 53)
    s.ripples(Image.new("L", s.size, 255), 230, (120, 146, 138))
    s.fill(s.wobbly(s.smooth([(120, 660), (300, 540), (620, 560), (760, 720), (740, 960), (560, 1110), (300, 1100), (110, 930)]), 9), (134, 132, 118), INK, 4, 22, shadow=14)
    s.stones(180, 800, 14, 40, 26)
    s.stones(640, 1000, 14, 42, 26)
    s.stones(610, 620, 10, 34, 22)
    path = [(980, 1640), (900, 1460), (760, 1330), (560, 1260), (450, 1090)]
    for a, b in zip(path, path[1:]):
        s.planks(a, b, 54, (138, 112, 82), missing=.13)
    circle = lambda x, y, r: [(x + r * math.cos(a / 40 * math.tau), y + r * math.sin(a / 40 * math.tau)) for a in range(40)]
    # Ground floor.
    base = s.room(circle(430, 820, 200), STONE, (104, 98, 92), 30)
    s.tiles(base, (110, 104, 94), 44)
    s.door(446, 1020, 74)
    for step in range(11):
        a = math.radians(190 + step * 13)
        s.line([(430 + 112 * math.cos(a), 820 + 112 * math.sin(a)), (430 + 180 * math.cos(a), 820 + 180 * math.sin(a))], (92, 86, 78), 5)
    s.quick([(370, 800), (500, 800), (500, 870), (370, 870)], (150, 110, 70), 8)
    for x, y in ((345, 835), (525, 835), (435, 775), (435, 895)):
        s.disc(x, y, 13, (132, 96, 62), line=2, shadow=3)
    # The crypt, below: twelve niches.
    crypt = [(760, 120), (1120, 120), (1120, 640), (760, 640)]
    low = s.room(crypt, (138, 134, 126), (82, 78, 74), 26)
    s.tiles(low, (92, 88, 82), 52)
    for index in range(12):
        x, y = (800, 1080)[index % 2], 170 + index // 2 * 78
        s.quick([(x - 26, y - 23), (x + 26, y - 23), (x + 26, y + 23), (x - 26, y + 23)], (106, 102, 98) if index != 11 else (54, 48, 46), 5)
        if index != 11:
            s.line([(x - 13, y), (x + 13, y)], (70, 66, 62), 3)
            s.disc(x + (36 if index % 2 == 0 else -36), y, 6, (176, 124, 78), line=1.8)
    s.quick([(900, 300), (980, 300), (980, 440), (900, 440)], (160, 156, 146), 9)
    s.quick([(912, 314), (968, 314), (968, 426), (912, 426)], (136, 132, 124), 0, INK, 1.6)
    s.door(760, 580, 66, False)
    s.planks((740, 640), (690, 700), 34)
    # The lantern, at the top.
    s.lamp(330, 260, 250)
    top = s.room(circle(330, 260, 185), (206, 190, 150), (150, 176, 184), 22)
    s.tiles(top, (150, 134, 100), 40)
    for a in range(12):
        t = a / 12 * math.tau
        s.disc(330 + 185 * math.cos(t), 260 + 185 * math.sin(t), 9, (98, 82, 60), line=2)
    s.disc(330, 260, 62, (150, 146, 138), shadow=9)
    s.disc(330, 260, 44, (92, 88, 84))
    s.lamp(330, 260, 50)
    for x, y, r in ((420, 350, 30), (240, 340, 22), (400, 170, 20)):
        s.ripples(s.fill(s.smooth(s.wobbly([(x - r * 1.4, y), (x, y - r * .7), (x + r * 1.4, y), (x, y + r * .7)], 3)), (112, 136, 134), (84, 100, 98), 1.8), 3, (160, 184, 178))
    # The drowned, asleep under the water.
    for x, y in ((1010, 1240), (640, 1450), (420, 1330), (1080, 1420), (760, 1520), (230, 1240), (880, 1160), (300, 1480), (1000, 1000), (120, 1400)):
        s.glow(x, y, 19, 25, (186, 206, 194), 120, 5)
        for sign in (-1, 1):
            s.arc(x + sign * 7, y - 4, 5, 20, (54, 74, 72), 2, 140)
        s.line([(x - 5, y + 11), (x + 5, y + 11)], (54, 74, 72), 2)
    for x, y in ((80, 1120), (640, 1190), (820, 900), (1130, 800), (1110, 1100), (560, 1560), (90, 600), (900, 760), (180, 1570)):
        s.reeds(x, y, 10)
    s.lamp(560, 1400, 34)
    for x, y, text in ((330, 484, "Linterna"), (940, 690, "Cripta"), (215, 1050, "Planta baja")):
        s.label(x, y, text, 34)
    for x, y, text in ((830, 1390, "1"), (580, 1035, "2"), (940, 230, "3"), (330, 130, "4")):
        s.label(x, y, text, 40)
    s.grid()
    s.save("torre")


if __name__ == "__main__":
    with ProcessPoolExecutor(4) as pool:
        for job in [pool.submit(draw) for draw in (draw_road, draw_village, draw_mill, draw_tower)]:
            job.result()
