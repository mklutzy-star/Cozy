"""Paints weapons.png and models weapons.glb: the eight weapons, what they shoot, and the
stand, the practice dummy and the target on the market. What each is modelled on is in
docs/research/weapons.md. Needs numpy and Pillow:

    python3 weapons/source/make_weapons.py

Then open the project once, so that Godot imports both again."""
import os

import numpy as np
from PIL import Image

from kit import Part, V, oval, turned, unit, write_glb

HERE = os.path.dirname(os.path.abspath(__file__))
SIDE = 128

# --- The picture --------------------------------------------------------------------------

# Every material has a few tones, from dark to light.
TONES = {
    "steel": "39414f 5a6576 818c9d a9b3c0 cfd6de f4f7fa",
    "old steel": "35343a 504f57 717178 94959c babcc2 dfe1e4",
    "blued": "0d0f15 171a24 232836 383f54 6f7a93",
    "iron": "15161a 24262c 363941 4e525c 737884",
    "brass": "46300f 7b571c b08430 d8ae4a f4da88 fff4c8",
    "silver": "4b4d53 7b7f86 a8acb2 d3d6d9 f7f8f8",
    "fish skin": "0c0b0f 191720 292733 454352",
    "rubber": "110d0c 1f1816 312723 4a3e39",
    "stag": "46341f 775d3c a7895f ceb488 e9dab8",
    "horn": "14100e 2a211c 4b3b30 7a6452",
    "pearl": "b8c4cc dfe8ec ffffff",
    "plush": "0f3526 1a503b 296c52 469171",
    "leather": "17100c 2a1b14 3f291d 5a3c2a",
    "walnut": "29150c 402214 5b3520 7b4b2d 9d6842",
    "ash": "7b6343 9b8058 ba9d71 d6bd90",
    "yew": "6b381b 8d4e25 af6934 ca864b",
    "sapwood": "bd9a63 d5b782 e9d2a2",
    "oak": "3a281b 553e2a 705438 8c6d4a a6885f",
    "straw": "6b5226 8e7034 ad8c48 cbae6a",
    "sacking": "53422a 6e5a3b 8a734d a68e63",
    "hemp": "6e5a3c 957f58 b8a276",
    "linen": "a79b80 cfc5aa efe8d3",
    "grey goose": "6d6f75 9b9ea3 c6c8ca ececea",
}
# x, y, wide, tall
SPOTS = {
    "sword": (0, 0, 10, 64), "claymore": (10, 0, 8, 64), "bowie": (18, 0, 10, 32), "pike": (18, 32, 10, 32),
    "worn": (28, 0, 16, 16), "diamond": (28, 16, 16, 16), "iron": (28, 32, 16, 16), "blued": (28, 48, 16, 16),
    "brass": (44, 0, 16, 16), "cypher": (44, 16, 16, 16), "silver": (44, 32, 8, 8), "pearl": (52, 32, 8, 8), "wire grip": (44, 40, 8, 24), "rubber": (52, 40, 8, 24),
    "stag": (60, 0, 16, 16), "horn": (60, 16, 8, 8), "plush": (68, 16, 8, 8), "string": (60, 24, 4, 16), "cock feather": (64, 24, 6, 16), "feather": (70, 24, 6, 16), "leather": (60, 40, 16, 24),
    "walnut": (76, 0, 24, 48), "ash": (100, 0, 12, 64), "yew": (112, 0, 16, 64), "brass end": (76, 48, 24, 16),
    "oak": (0, 64, 32, 64), "target": (32, 64, 48, 48), "straw": (80, 64, 24, 32), "sacking": (104, 64, 24, 32), "face": (80, 96, 24, 32), "rope": (104, 96, 12, 32), "crest": (116, 96, 12, 32), "straw rim": (32, 112, 48, 16),
}
BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0 - 0.47


class Sheet:
    def __init__(self):
        self.pixels = np.zeros((SIDE, SIDE, 3), dtype=np.uint8)
        self.dice = np.random.default_rng(1893)

    def paint(self, spot, tones, shade, dither=0.7):
        """`shade` gives how light each pixel is, from 0 to 1, for where it is across and down."""
        x, y, w, h = SPOTS[spot] if isinstance(spot, str) else spot
        colours = np.array([[int(c[k:k + 2], 16) for k in (0, 2, 4)] for c in TONES[tones].split()])
        v, u = np.mgrid[0:h, 0:w]
        light = np.broadcast_to(shade((u + 0.5) / w, (v + 0.5) / h, u, v), (h, w)) * (len(colours) - 1)
        grid = np.tile(BAYER, (h // 4 + 1, w // 4 + 1))[:h, :w]
        self.pixels[y:y + h, x:x + w] = colours[np.clip(np.round(light + grid * dither), 0, len(colours) - 1).astype(int)]

    def dot(self, spot, u, v, colour):
        x, y, w, h = SPOTS[spot]
        if 0 <= u < w and 0 <= v < h:
            self.pixels[y + int(v), x + int(u)] = [int(colour[k:k + 2], 16) for k in (0, 2, 4)]

    def grain(self, h, w, rough=1.0):
        return (self.dice.random((h, w)) - 0.5) * rough

    def streaks(self, w, h, rough=1.0):
        """Noise that is drawn out downwards, as wood and forged steel have it."""
        rows = self.dice.random((h, w)) - 0.5
        for _ in range(3):
            rows = (rows + np.roll(rows, 1, 0) + np.roll(rows, -1, 0) + np.roll(rows, 2, 0)) / 4 * 1.35
        return rows * rough


def paint():
    s = Sheet()
    # The sword: a bright back, a wide fuller with leaves etched into its lower half, a bright edge.
    across = np.array([0.72, 0.5, 0.3, 0.42, 0.55, 0.62, 0.36, 0.7, 0.86, 1.0])
    s.paint("sword", "steel", lambda u, v, x, y: across[x] + s.streaks(10, 64, 0.16), 0.5)
    for n in range(10):
        for u, v in ((3, 0), (4, 1), (5, 0), (4, 2)) if n % 2 else ((5, 0), (4, 1), (3, 1), (5, 2)):
            s.dot("sword", u, 30 + n * 3 + v, "e8edf2")
    for u in range(3, 7):
        s.dot("sword", u, 61, "d8ae4a"); s.dot("sword", u, 60, "b08430")
    # The claymore: older, darker, with a narrow fuller only near the hilt, and nicks.
    across = np.array([0.35, 0.52, 0.5, 0.56, 0.62, 0.7, 0.84, 0.98])
    s.paint("claymore", "old steel", lambda u, v, x, y: across[x] - 0.3 * ((x < 2) & (v > 0.62)) + s.streaks(8, 64, 0.3), 0.7)
    for v in (7, 16, 19, 33, 41, 52):
        s.dot("claymore", 7, v, "717178")
    for u, v in ((3, 12), (4, 13), (5, 27), (2, 38), (3, 38), (4, 46), (1, 22), (5, 55), (4, 56)):
        s.dot("claymore", u, v, "504f57")
    # The bowie: polished, with a dark back.
    across = np.array([0.5, 0.36, 0.52, 0.62, 0.68, 0.62, 0.45, 0.78, 0.9, 1.0])
    s.paint("bowie", "steel", lambda u, v, x, y: across[x] + s.streaks(10, 32, 0.12), 0.5)
    # The maker's name, too small to read: two lines of it, along the blade.
    for k in range(7):
        if k != 3:
            s.dot("bowie", 5, 23 + k, "5a6576")
        if 0 < k < 6:
            s.dot("bowie", 3, 23 + k, "6b7688")
    s.paint("pike", "old steel", lambda u, v, x, y: 0.42 + 0.5 * np.abs(((u * 4) % 1) - 0.5) + s.streaks(10, 32, 0.25))
    s.paint("worn", "old steel", lambda u, v, x, y: 0.5 + 0.12 * np.sin(u * 9) + s.grain(16, 16, 0.42) + 0.4 * (x == 15) - 0.2 * (x == 0))
    s.paint("diamond", "old steel", lambda u, v, x, y: 0.62 - 0.5 * (((x + y) % 4 == 0) | ((x - y) % 4 == 0)) + 0.3 * ((x + y) % 4 == 2) * ((x - y) % 4 == 2), 0.2)
    s.paint("iron", "iron", lambda u, v, x, y: 0.45 + s.grain(16, 16, 0.55) + 0.25 * (y == 0) + 0.2 * (x == 0))
    s.paint("blued", "blued", lambda u, v, x, y: 0.36 + 0.42 * np.exp(-((u - 0.3) * 6) ** 2) + s.grain(16, 16, 0.2))
    s.paint("brass", "brass", lambda u, v, x, y: 0.55 + 0.22 * np.cos(u * 6.28) + s.grain(16, 16, 0.16) - 0.35 * ((y % 8 == 0) & (x % 3 != 0)))
    # The royal cypher: a crown over VR, raised in a frame.
    s.paint("cypher", "brass", lambda u, v, x, y: 0.2 + 0.7 * (np.hypot(u - 0.5, v - 0.5) > 0.42), 0.3)
    for row, line in enumerate(("....1.1.1....", "....11111....", ".............", ".1...1.1111..", ".1...1.1...1.", ".1...1.1111..", "..1.1..1.1...", "...1...1..1..")):
        for k, one in enumerate(line):
            if one == "1":
                s.dot("cypher", 1 + k, 4 + row, "fff4c8" if row != 1 else "f4da88")
    s.paint("silver", "silver", lambda u, v, x, y: 0.6 + 0.3 * np.cos(u * 6.28) + s.grain(8, 8, 0.2))
    s.paint("pearl", "pearl", lambda u, v, x, y: s.dice.random((8, 8)))
    # Black fish skin, bound with twisted wire.
    s.paint("wire grip", "fish skin", lambda u, v, x, y: 0.35 + s.grain(24, 8, 0.6))
    for v in range(24):
        for u in range(8):
            if (v * 2 + u) % 8 == 0:
                s.dot("wire grip", u, v, "d8ae4a")
            elif (v * 2 + u) % 8 == 1:
                s.dot("wire grip", u, v, "7b571c")
    s.paint("rubber", "rubber", lambda u, v, x, y: 0.4 + 0.45 * ((x + y) % 2 == 0) - 0.3 * ((y < 2) | (y > 21)), 0.3)
    s.paint("stag", "stag", lambda u, v, x, y: 0.62 + 0.3 * np.sin(u * 17 + np.sin(v * 7) * 1.2) + s.streaks(16, 16, 0.8))
    s.paint("horn", "horn", lambda u, v, x, y: 0.4 + 0.4 * np.exp(-((u - 0.35) * 4) ** 2) + s.streaks(8, 8, 0.4))
    s.paint("plush", "plush", lambda u, v, x, y: 0.5 + s.grain(8, 8, 0.8))
    s.paint("string", "linen", lambda u, v, x, y: 0.5 + 0.5 * ((x + y) % 3 == 0) - 0.4 * ((x + y) % 3 == 1), 0.2)
    s.paint("feather", "grey goose", lambda u, v, x, y: 0.75 - 0.5 * ((x + y) % 5 == 0) - 0.55 * (x == 0) + s.grain(16, 6, 0.2), 0.3)
    s.paint("cock feather", "plush", lambda u, v, x, y: 0.75 - 0.4 * ((x + y) % 5 == 0) - 0.6 * (x == 0) + s.grain(16, 6, 0.2), 0.3)
    # Leather wound round and round, with the seam showing.
    s.paint("leather", "leather", lambda u, v, x, y: 0.62 - 0.55 * ((y * 2 + x) % 10 < 2) + 0.2 * ((y * 2 + x) % 10 == 3) + s.grain(24, 16, 0.3))
    wavy = lambda u, v, times, bend: np.sin((u * times + bend * np.sin(v * 5 + 1) + 0.25 * np.sin(v * 13)) * 6.28)
    s.paint("walnut", "walnut", lambda u, v, x, y: 0.48 + 0.2 * wavy(u, v, 2.4, 0.5) + s.streaks(24, 48, 0.55))
    s.paint("ash", "ash", lambda u, v, x, y: 0.6 + 0.12 * wavy(u, v, 2.0, 0.2) + s.streaks(12, 64, 0.8))
    s.paint((112, 0, 8, 64), "yew", lambda u, v, x, y: 0.5 + 0.16 * wavy(u, v, 1.5, 0.2) + s.streaks(8, 64, 0.8))
    s.paint((120, 0, 8, 64), "sapwood", lambda u, v, x, y: 0.55 + s.streaks(8, 64, 0.8))
    s.paint("brass end", "brass", lambda u, v, x, y: 0.5 + 0.2 * np.cos(v * 6.28) + s.grain(16, 24, 0.2))
    # Planks, with the gaps between them and a nail at each end.
    s.paint("oak", "oak", lambda u, v, x, y: 0.55 + 0.14 * wavy((x % 16) / 16, v + (x // 16) * 0.37, 2.2, 0.35) + s.streaks(32, 64, 0.6) - 0.75 * (x % 16 == 0) + 0.12 * (x % 16 == 1))
    for x in (4, 12, 20, 28):
        for y in (3, 60):
            s.dot("oak", x, y, "24262c"); s.dot("oak", x, y - 1, "4e525c")
    # The colours of an archery target since 1844: gold, red, blue, black and white.
    straw = s.dice.random((48, 48))
    x0, y0, w, h = SPOTS["target"]
    for y in range(48):
        for x in range(48):
            far = np.hypot(x - 23.5, y - 23.5) + (straw[y, x] - 0.5) * 0.7
            ring = int(far // 4.4)
            rings = ["e9b93c", "b8392f", "3f6ea3", "2b2a30", "ddd5c0"]
            colour = rings[ring] if ring < 5 else ("a27c36" if (x * 3 + y) % 7 else "785923")
            shade = 0.88 if straw[y, x] < 0.18 else 1.0
            s.pixels[y0 + y, x0 + x] = [int(int(colour[k:k + 2], 16) * shade) for k in (0, 2, 4)]
    s.paint("straw", "straw", lambda u, v, x, y: 0.55 + s.streaks(24, 32, 1.5))
    s.paint("straw rim", "straw", lambda u, v, x, y: 0.55 + 0.35 * ((x + y) % 8 < 2) - 0.4 * ((x + y) % 8 == 2) + s.grain(16, 48, 0.4))
    weave = lambda x, y: 0.55 + 0.16 * (((x // 1) + (y // 1)) % 2 == 0)
    s.paint("sacking", "sacking", lambda u, v, x, y: weave(x, y) + s.grain(32, 24, 0.35) - 0.4 * ((y % 11 == 0)), 0.5)
    for y in range(3, 30, 4):
        s.dot("sacking", 12, y, "321e14"); s.dot("sacking", 11, y + 1, "321e14"); s.dot("sacking", 13, y + 1, "321e14")
    # A sack for a head, with stitched eyes and a stitched mouth.
    s.paint("face", "sacking", lambda u, v, x, y: weave(x, y) + 0.12 + s.grain(32, 24, 0.3), 0.5)
    for left in (6, 14):
        for u, v in ((0, 0), (1, 1), (2, 2), (3, 3), (3, 0), (2, 1), (1, 2), (0, 3)):
            s.dot("face", left + u, 11 + v, "321e14")
    for u in range(7, 18):
        s.dot("face", u, 21 + (1 if u in (8, 9, 15, 16) else 0) - (1 if u in (7, 17) else 0), "321e14")
        if u % 3 == 1:
            s.dot("face", u, 20, "4c2e1e"); s.dot("face", u, 22, "4c2e1e")
    s.paint("rope", "hemp", lambda u, v, x, y: 0.35 + 0.5 * ((x + y) % 4 < 2) - 0.3 * ((x + y) % 4 == 0), 0.3)
    # The rings of colour by which archers knew their arrows, above the feathers.
    s.paint("crest", "ash", lambda u, v, x, y: 0.75 + s.streaks(12, 32, 0.4))
    for y, colour in ((8, "1a503b"), (9, "1a503b"), (11, "d8ae4a"), (13, "1a503b"), (14, "1a503b")):
        for x in range(12):
            s.dot("crest", x, y, colour)
    return s


# --- The weapons ---------------------------------------------------------------------------

S = SPOTS


def sword():
    """A British infantry officer's sword with the Gothic hilt."""
    p = Part()
    bend = lambda t: 0.02 * t * t
    rows = []
    for t, wide in ((0, 0.030), (0.12, 0.029), (0.35, 0.0275), (0.6, 0.0255), (0.8, 0.0235), (0.9, 0.0215)):
        rows.append((0.066 + 0.83 * t, bend(t) - wide * 0.5, bend(t) + wide * 0.5, 0.0046 - 0.002 * t, 0.42, 1 - t))
    rows += [(0.066 + 0.83 * 0.955, bend(0.955) - 0.006, bend(0.955) + 0.0095, 0.0022, 0.42, 0.05), (0.896, bend(1) + 0.0055, bend(1) + 0.0085, 0.0008, 0.5, 0.0)]
    p.blade(rows, S["sword"])
    # Black fish skin and wire, a brass strap down its back, a stepped pommel.
    p.loft([oval((0, y, z), w, d, 8) for y, z, w, d in ((-0.066, 0.004, 0.0105, 0.0135), (-0.03, 0.001, 0.0118, 0.0158), (0.02, 0, 0.0115, 0.0155), (0.054, 0, 0.0105, 0.0135))], S["wire grip"])
    p.tube([(0, 0.055, 0.0145), (0, 0.02, 0.0172), (0, -0.03, 0.0182), (0, -0.068, 0.0165)], [0.0055] * 4, 4, S["brass"], flat=0.5, side_way=(1, 0, 0), shine=0.8)
    p.loft([oval((0, y, 0.004), r, r * 1.15, 8) for y, r in ((-0.064, 0.0145), (-0.072, 0.0168), (-0.079, 0.0150), (-0.083, 0.0105), (-0.09, 0.0055))], S["brass"], shine=0.8)
    # The half basket: a plate below the blade, a bow in front of the knuckles, three bars on the
    # outer side, and the royal cypher in a frame between them.
    p.loft([oval((0.006, y, -0.006), w, d, 10) for y, w, d in ((0.0535, 0.027, 0.036), (0.0575, 0.030, 0.041), (0.062, 0.024, 0.034))], S["brass"], shine=0.8)
    bow = [(0.004, 0.057, -0.044), (0.006, 0.030, -0.064), (0.006, -0.010, -0.067), (0.003, -0.050, -0.051), (0, -0.076, -0.022), (0, -0.080, -0.004)]
    p.tube(bow, [0.0062, 0.0062, 0.0058, 0.0052, 0.0046, 0.004], 4, S["brass"], flat=0.45, side_way=(1, 0, 0), shine=0.8)
    for bar in ([(0.034, 0.057, 0.014), (0.050, 0.022, -0.008), (0.044, -0.018, -0.032), (0.022, -0.050, -0.046), (0.003, -0.062, -0.040)],
                [(0.032, 0.057, -0.012), (0.048, 0.030, -0.030), (0.040, -0.004, -0.050), (0.018, -0.030, -0.060), (0.004, -0.040, -0.057)],
                [(0.018, 0.057, -0.036), (0.032, 0.036, -0.052), (0.026, 0.014, -0.063), (0.006, 0.0, -0.067)]):
        p.tube(bar, 0.0030, 4, S["brass"], shine=0.8, caps=(False, False))
    out = unit(V(0.9, 0.0, -0.45))
    frame = [V(0.0475, 0.012, -0.0235) + V(0, np.cos(a), 0) * 0.018 + unit(np.cross(out, V(0, 1, 0))) * np.sin(a) * 0.0145 for a in np.linspace(0, 2 * np.pi, 8, endpoint=False)]
    p.fan(np.array(frame), S["cypher"], out, 0.8)
    p.fan(np.array(frame) - out * 0.0015, S["brass"], -out, 0.8)
    return {"sword": p}


def claymore():
    """A two-handed Highland sword. The hand next to the guard is at the origin, and the other
    has the rest of the grip."""
    p = Part()
    rows = [(0.082, -0.026, 0.026, 0.0062, 0.5, 1.0), (0.30, -0.0255, 0.0255, 0.0055, 0.5, 0.8), (0.65, -0.023, 0.023, 0.0048, 0.5, 0.46), (0.98, -0.0195, 0.0195, 0.0038, 0.5, 0.14),
            (1.09, -0.013, 0.013, 0.003, 0.5, 0.04), (1.15, -0.001, 0.001, 0.001, 0.5, 0.0)]
    p.blade(rows, S["claymore"], two_edged=True, shine=0.8)
    # The guard: two arms that slope towards the point, each with four rings at its end.
    p.box((-0.0125, 0.058, -0.022), (0.0125, 0.086, 0.022), S["worn"], 0.5)
    for way in (-1, 1):
        p.tube([(0, 0.072, way * 0.018), (0, 0.092, way * 0.075), (0, 0.116, way * 0.134)], [0.0098, 0.0082, 0.0066], 4, S["worn"], smooth=False, shine=0.5)
        middle = V(0, 0.126, way * 0.150)
        for a in (0.4, 0.4 + np.pi / 2, 0.4 + np.pi, 0.4 + 1.5 * np.pi):
            hub = middle + V(0, np.cos(a), np.sin(a) * way) * 0.0125
            ring = [hub + V(0, np.cos(b), np.sin(b)) * 0.0088 for b in np.linspace(0, 2 * np.pi, 7)]
            p.tube(ring, 0.0036, 3, S["worn"], caps=(False, False), shine=0.5)
        # A tongue of the guard that lies on the blade.
        p.triangle([V(way * 0.0098, 0.084, -0.014), V(way * 0.0098, 0.084, 0.014), V(way * 0.007, 0.165, 0)][::way], [(30, 2), (42, 2), (36, 14)], None, 0.5)
    # Leather over wood, thicker in the middle, with an iron collar at each end.
    p.loft([oval((0, y, 0), w, w * 1.18, 8) for y, w in ((-0.190, 0.0118), (-0.14, 0.0142), (-0.070, 0.0168), (-0.01, 0.0150), (0.058, 0.0128))], S["leather"])
    for y, w in ((-0.190, 0.0166), (-0.070, 0.0190), (0.050, 0.0166)):
        p.loft([oval((0, y + k, 0), w, w * 1.15, 8) for k in (-0.005, 0.005)], S["iron"], shine=0.3)
    # A wheel for a pommel, and the nut that holds it all together.
    wheel = lambda x, r: np.array([V(x, -0.222 + np.cos(a) * r, np.sin(a) * r) for a in np.linspace(0, 2 * np.pi, 10, endpoint=False)])
    p.loft([wheel(-0.0165, 0.020), wheel(-0.011, 0.0295), wheel(0.011, 0.0295), wheel(0.0165, 0.020)], S["worn"], smooth=False, shine=0.5)
    p.loft([oval((0, y, 0), r, r, 6) for y, r in ((-0.250, 0.010), (-0.259, 0.0085), (-0.266, 0.003))], S["worn"], shine=0.5)
    return {"claymore": p}


def spear():
    """A naval boarding pike. The rear hand is at the origin."""
    p = Part()
    p.tube([(0, -0.50, 0), (0, 0.1, 0), (0, 0.8, 0), (0, 1.49, 0)], [0.0165, 0.0175, 0.0172, 0.0160], 8, S["ash"], caps=(False, False))
    p.loft([oval((0, y, 0), r, r, 8) for y, r in ((-0.49, 0.0192), (-0.535, 0.0185), (-0.585, 0.0035))], S["iron"], shine=0.4)
    # Two straps hold the head on, so that nobody can hack it off.
    for way in (-1, 1):
        low, high = sorted((way * 0.0150, way * 0.0205))
        p.box((low, 1.03, -0.0075), (high, 1.50, 0.0075), S["iron"], 0.3)
    p.loft([oval((0, y, 0), r, r, 8) for y, r in ((1.47, 0.0195), (1.515, 0.0178), (1.55, 0.0105))], S["worn"], shine=0.5)
    square = lambda y, w, d: np.array([V(w, y, 0), V(0, y, d), V(-w, y, 0), V(0, y, -d)])
    p.loft([square(1.545, 0.0095, 0.0095), square(1.60, 0.0105, 0.0215), square(1.66, 0.0085, 0.0155), square(1.735, 0.0008, 0.0008)], S["pike"], smooth=False, shine=1.0, round_=1.0)
    return {"spear": p}


def mace():
    """A flanged mace of about 1550."""
    p = Part()
    p.loft([oval((0, y, 0), r, r, 8, 22.5) for y, r in ((0.075, 0.0118), (0.20, 0.0108), (0.345, 0.0112))], S["worn"], smooth=False, shine=0.6, caps=(False, False))
    p.loft([oval((0, y, 0), r, r, 8) for y, r in ((-0.098, 0.0125), (-0.02, 0.0140), (0.072, 0.0128))], S["diamond"], shine=0.4, round_=2.0, caps=(False, False))
    p.loft([oval((0, y, 0), r, r, 10) for y, r in ((0.068, 0.0135), (0.073, 0.0225), (0.078, 0.0225), (0.083, 0.0125))], S["worn"], shine=0.6)
    p.loft([oval((0, y, 0), r, r, 10) for y, r in ((-0.112, 0.010), (-0.108, 0.0195), (-0.100, 0.0215), (-0.094, 0.0135))], S["worn"], shine=0.6)
    # Eight flanges, each drawn out to a blunt point.
    for n in range(8):
        side = [V(0.009, 0.338, 0), V(0.030, 0.348, 0), V(0.0415, 0.386, 0), V(0.0505, 0.402, 0), V(0.0415, 0.418, 0), V(0.029, 0.458, 0), V(0.009, 0.468, 0)]
        for z, order in ((0.0026, 1), (-0.0026, -1)):
            ring = np.array([q + V(0, 0, z * (0.7 if q[0] < 0.02 else 1.3)) for q in side])
            ring = turned(ring, "y", 45 * n)
            out = turned([V(0, 0, z)], "y", 45 * n)[0]
            p.fan(ring, S["worn"], out, 0.8)
        for one, other in zip(side[:-1], side[1:]):
            thick = lambda q: 0.0026 * (0.7 if q[0] < 0.02 else 1.3)
            corners = turned([one + V(0, 0, thick(one)), one - V(0, 0, thick(one)), other - V(0, 0, thick(other)), other + V(0, 0, thick(other))], "y", 45 * n)
            middle = turned([V(0.02, 0.402, 0)], "y", 45 * n)[0]
            if np.dot(np.cross(corners[1] - corners[0], corners[2] - corners[0]), corners.mean(0) - middle) < 0:
                corners = corners[::-1]
            p.quad(corners, [(43, 1), (43, 4), (43, 12), (43, 14)], None, 1.0)
    p.loft([oval((0, y, 0), r, r, 8) for y, r in ((0.462, 0.0135), (0.475, 0.0085), (0.486, 0.0125), (0.499, 0.0105), (0.51, 0.003))], S["worn"], shine=0.6)
    # A thong for the wrist.
    p.tube([(0, -0.106, 0.006), (0.006, -0.135, 0.012), (0.010, -0.165, 0.004), (0.004, -0.178, -0.006), (-0.005, -0.150, -0.006), (0, -0.106, -0.004)], 0.0026, 3, S["leather"], caps=(False, False))
    return {"mace": p}


def dagger():
    """A Sheffield bowie knife."""
    p = Part()
    p.blade([(0.064, -0.0185, 0.0165, 0.0034, 0.45, 1.0), (0.12, -0.0205, 0.0170, 0.0033, 0.45, 0.74), (0.182, -0.0220, 0.0170, 0.0031, 0.45, 0.46), (0.205, -0.0215, 0.0098, 0.0028, 0.5, 0.35),
             (0.238, -0.0180, 0.0022, 0.0024, 0.5, 0.2), (0.268, -0.0105, -0.0022, 0.0017, 0.5, 0.07), (0.286, -0.0042, -0.0036, 0.0006, 0.5, 0.0)], S["bowie"])
    p.loft([oval((x, y, z), w, d, 8) for x, y, z, w, d in ((0, -0.056, 0.0025, 0.0125, 0.0165), (0.0008, -0.03, 0, 0.0108, 0.0148), (-0.0006, 0.0, -0.001, 0.0118, 0.0162), (0, 0.03, 0, 0.0108, 0.0146), (0, 0.056, 0, 0.0112, 0.0155))], S["stag"])
    p.loft([oval((0, y, 0.0025), w, d, 8) for y, w, d in ((-0.053, 0.0130, 0.0172), (-0.062, 0.0130, 0.0170), (-0.066, 0.0085, 0.0120))], S["silver"], shine=0.9)
    p.loft([oval((0, y, 0), w, d, 8) for y, w, d in ((0.055, 0.0100, 0.034), (0.0595, 0.0115, 0.037), (0.0645, 0.0095, 0.034))], S["silver"], shine=0.9)
    for y in (-0.03, 0.025):
        for way in (-1, 1):
            p.loft([np.array([V(way * x, y + np.cos(a) * r, np.sin(a) * r) for a in np.linspace(0, 2 * np.pi, 5, endpoint=False)]) for x, r in ((0.0105, 0.0032), (0.0128, 0.0026))], S["silver"], shine=0.9)
    return {"dagger": p}


BENDS = (0.075, 0.30, 0.55)


def bow():
    """A Victorian longbow of yew, strung. Each arm of it bends in three places."""
    grip = Part()
    curve = lambda y: 0.150 * max((abs(y) - 0.05) / 0.80, 0) ** 1.8
    thick = lambda y: 0.0155 - 0.0085 * (abs(y) / 0.85) ** 1.3
    grip.loft([oval((0, y, 0.0), w, w * 1.15, 8) for y, w in ((-0.078, 0.0150), (0.078, 0.0150))], S["yew"], caps=(False, False))
    grip.loft([oval((0, y, 0.001), w, w * 1.2, 8) for y, w in ((-0.052, 0.0160), (0.0, 0.0185), (0.052, 0.0160))], S["plush"])
    grip.box((-0.0168, 0.060, -0.006), (-0.0140, 0.078, 0.006), S["pearl"], 0.5)
    made = {"bow": grip}
    for way, name in ((1, "up"), (-1, "low")):
        above = "bow"
        for n, start in enumerate(BENDS):
            end = BENDS[n + 1] if n + 1 < len(BENDS) else 0.815
            p = Part((0, way * start, curve(start)), above)
            rings = [oval((0, way * y, curve(y)), thick(y), thick(y) * 1.1, 8) for y in np.linspace(start - (0.004 if n else 0.0), end, 3)]
            region = (112, S["yew"][1] + int(60 * n / 3), 16, 20)
            p.loft(rings, region, caps=(False, False))
            if n == 2:
                # Tips of horn, with a groove for the string.
                p.loft([oval((0, way * y, curve(y) + z), r, r, 6) for y, r, z in ((0.800, 0.0082, 0), (0.818, 0.0088, 0), (0.826, 0.0062, 0), (0.833, 0.0076, -0.001), (0.858, 0.0026, -0.004))], S["horn"], shine=0.4)
            above = "bow_%s_%d" % (name, n + 1)
            made[above] = p
    tip = curve(0.826)
    made["bow_string"] = string("bow", [(0, 0.826, tip), (0, 0.06, tip), (0, -0.06, tip), (0, -0.826, tip)])
    return made


def string(on, path):
    """The string of a weapon at rest. While somebody holds it the game draws one that moves."""
    p = Part(path[len(path) // 2], on)
    p.tube(path, 0.0024, 3, S["string"])
    return p


def arrow():
    """It points along -Z, and the string goes in at +Z."""
    p = Part()
    p.tube([(0, 0, 0.30), (0, 0, 0.0), (0, 0, -0.38)], [0.0042, 0.0046, 0.0044], 5, S["ash"])
    p.tube([(0, 0, 0.312), (0, 0, 0.292)], [0.0052, 0.005], 5, S["horn"])
    p.tube([(0, 0, 0.12), (0, 0, 0.068)], [0.0049, 0.0049], 5, (116, 102, 12, 12), caps=(False, False))
    p.tube([(0, 0, -0.372), (0, 0, -0.392), (0, 0, -0.41)], [0.0056, 0.0054, 0.0006], 5, S["worn"], shine=0.8)
    feathers(p, 0.0045, ((0.285, 0.004), (0.275, 0.024), (0.235, 0.024), (0.165, 0.004)), 3)
    return {"arrow": p}


def feathers(p, out, shape, many):
    for n in range(many):
        spot = S["cock feather"] if n == 0 else S["feather"]
        long = shape[0][0] - shape[-1][0]
        for (z1, h1), (z2, h2) in zip(shape[:-1], shape[1:]):
            corners = [V(0, out, z1), V(0, out, z2), V(0, out + h2, z2), V(0, out + h1, z1)]
            uvs = [p.spot(spot, h, (shape[0][0] - z) / long) for z, h in ((z1, 0), (z2, 0), (z2, min(h2 / 0.024, 1)), (z1, min(h1 / 0.024, 1)))]
            corners = list(turned(corners, "z", 90 + 360 / many * n))
            p.quad(corners, uvs)
            p.quad(corners[::-1], uvs[::-1])


def crossbow():
    """An English sporting crossbow. The hand is behind the trigger, at the origin."""
    p = Part()
    def section(z, y, w, h, top=0.0):
        """Flat sides, with the corners taken off."""
        c = min(w, h) * 0.4
        return np.array([V(x, y + v, z) for x, v in ((w, -h + c), (w, h - c + top), (w - c, h + top), (-w + c, h + top), (-w, h - c + top), (-w, -h + c), (-w + c, -h), (w - c, -h))])
    p.loft([section(z, y, w, h) for z, y, w, h in ((-0.425, 0.014, 0.0090, 0.0100), (-0.40, 0.012, 0.0155, 0.0170), (-0.25, 0.010, 0.0170, 0.0200), (-0.13, 0.006, 0.0185, 0.0260), (-0.055, 0.004, 0.0195, 0.0280),
            (-0.02, 0.002, 0.0175, 0.0235), (0.03, -0.004, 0.0150, 0.0185), (0.075, -0.016, 0.0160, 0.0235), (0.13, -0.030, 0.0185, 0.0350), (0.285, -0.048, 0.0195, 0.0500))], S["walnut"], smooth=False)
    p.loft([section(z, -0.048, w, h) for z, w, h in ((0.283, 0.0200, 0.0510), (0.291, 0.0195, 0.0500))], S["brass end"], smooth=False, shine=0.8)
    # The groove for the bolt, in steel, and plates on both sides of the lock.
    p.box((-0.0055, 0.029, -0.40), (0.0055, 0.0345, -0.075), S["blued"], 0.8, along="z")
    for way in (-1, 1):
        low, high = sorted((way * 0.0185, way * 0.0212))
        p.box((low, -0.014, -0.125), (high, 0.026, -0.030), S["worn"], 0.7, along="z")
        p.box((min(low, way * 0.0165), -0.004, -0.415), (max(high, way * 0.0165) if way > 0 else high, 0.022, -0.362), S["iron"], 0.5, along="z")
    p.box((-0.0065, 0.028, -0.085), (0.0065, 0.044, -0.060), S["worn"], 0.7)
    p.tube([(0, -0.022, -0.082), (0, -0.047, -0.070), (0, -0.050, -0.040), (0, -0.034, -0.020), (0, -0.020, -0.012)], 0.0032, 4, S["brass"], shine=0.8)
    p.tube([(0, -0.020, -0.050), (0, -0.034, -0.048), (0, -0.042, -0.053)], [0.0028, 0.0024, 0.0018], 4, S["worn"], shine=0.7)
    # Sights that fold: a fork in front, a small plate behind.
    for way in (-1, 1):
        p.tube([(way * 0.0045, 0.033, -0.385), (way * 0.0085, 0.050, -0.385), (way * 0.0075, 0.066, -0.385)], 0.0016, 3, S["iron"])
    p.tube([(-0.0075, 0.060, -0.385), (0.0075, 0.060, -0.385)], 0.0008, 3, S["silver"], shine=1.0)
    p.box((-0.011, 0.043, -0.074), (0.011, 0.068, -0.0715), S["brass"], 0.8)
    made = {"crossbow": p}
    for way, name in ((-1, "left"), (1, "right")):
        arm = Part((way * 0.017, 0.022, -0.388), "crossbow")
        rows = [(0.012, -0.388, 0.0125, 0.0050), (0.11, -0.387, 0.0115, 0.0046), (0.21, -0.378, 0.0098, 0.0040), (0.30, -0.358, 0.0075, 0.0034), (0.326, -0.350, 0.0070, 0.0034)]
        rings = [np.array([V(way * x, 0.022 + h, z + t), V(way * x, 0.022 - h, z + t), V(way * x, 0.022 - h, z - t), V(way * x, 0.022 + h, z - t)]) for x, z, h, t in rows]
        arm.loft(rings, S["blued"], smooth=False, shine=0.9)
        made["crossbow_" + name] = arm
    # The lever that pulls the string back lies along the top of the stock, under a catch.
    lever = Part((0, 0.030, -0.045), "crossbow")
    lever.tube([(0, 0.031, -0.047), (0, 0.027, 0.02), (0, 0.017, 0.10), (0, 0.016, 0.185)], [0.0062, 0.0050, 0.0046, 0.0040], 4, S["worn"], shine=0.8, smooth=False)
    lever.loft([oval((0, y, 0.19), r, r, 8) for y, r in ((0.006, 0.003), (0.012, 0.0095), (0.021, 0.0115), (0.029, 0.0075), (0.032, 0.002))], S["brass"], shine=0.8)
    for way in (-1, 1):
        lever.tube([(way * 0.0085, 0.029, -0.045), (way * 0.0095, 0.038, -0.075), (way * 0.0085, 0.040, -0.098)], [0.0034, 0.0030, 0.0022], 4, S["worn"], shine=0.8)
    made["crossbow_lever"] = lever
    made["crossbow_string"] = string("crossbow", [(-0.324, 0.024, -0.345), (-0.02, 0.037, -0.338), (0.02, 0.037, -0.338), (0.324, 0.024, -0.345)])
    return made


def bolt():
    p = Part()
    p.tube([(0, 0, 0.125), (0, 0, 0.0), (0, 0, -0.105)], [0.0048, 0.0062, 0.0052], 5, S["ash"])
    square = lambda z, r: np.array([V(r, 0, z), V(0, r, z), V(-r, 0, z), V(0, -r, z)])
    p.loft([square(-0.095, 0.0068), square(-0.115, 0.0082), square(-0.142, 0.0004)], S["worn"], smooth=False, shine=0.9)
    feathers(p, 0.0045, ((0.120, 0.006), (0.105, 0.016), (0.065, 0.014), (0.045, 0.002)), 2)
    return {"bolt": p}


def revolver():
    """A Webley Mark I. The hand is on the butt, at the origin."""
    p = Part()
    p.loft([oval((0, y, z), w, d, 8) for y, z, w, d in ((0.034, -0.004, 0.0105, 0.0200), (0.012, 0.004, 0.0128, 0.0170), (-0.014, 0.012, 0.0138, 0.0165), (-0.038, 0.020, 0.0152, 0.0185), (-0.054, 0.022, 0.0135, 0.0170), (-0.063, 0.020, 0.0070, 0.0095))], S["rubber"])
    p.tube([(0, 0.036, 0.0160), (0, 0.012, 0.0215), (0, -0.014, 0.0290), (0, -0.038, 0.0390)], [0.0052, 0.0050, 0.0050, 0.0045], 4, S["blued"], flat=0.6, side_way=(1, 0, 0), shine=0.8)
    ring = [V(np.cos(a) * 0.0085, -0.073 + np.sin(a) * 0.0085, 0.019) for a in np.linspace(0, 2 * np.pi, 7)]
    p.tube(ring, 0.0019, 3, S["blued"], caps=(False, False), shine=0.8)
    # The frame below the cylinder, the shield behind it, and the guard round the trigger.
    p.box((-0.0085, 0.021, -0.066), (0.0085, 0.040, 0.006), S["blued"], 0.8, along="z")
    disc = lambda z, r, y=0.060: np.array([V(np.cos(a) * r, y + np.sin(a) * r, z) for a in np.linspace(0, 2 * np.pi, 10, endpoint=False)])
    p.loft([disc(-0.010, 0.0215), disc(-0.002, 0.0205), disc(0.006, 0.0120)], S["blued"], shine=0.8)
    p.tube([(0, 0.022, -0.056), (0, -0.002, -0.054), (0, -0.010, -0.040), (0, -0.006, -0.022), (0, 0.010, -0.012)], 0.0024, 4, S["blued"], shine=0.8)
    p.tube([(0, 0.022, -0.032), (0, 0.010, -0.030), (0, 0.000, -0.034)], [0.0026, 0.0022, 0.0016], 4, S["worn"], shine=0.8)
    # The stirrup that locks it shut, with its thumb piece on the left.
    p.tube([(-0.0125, 0.052, 0.002), (-0.0135, 0.078, 0.002), (0, 0.090, 0.002), (0.0135, 0.078, 0.002), (0.0125, 0.052, 0.002)], 0.0028, 4, S["worn"], shine=0.8)
    p.tube([(-0.0135, 0.054, 0.002), (-0.0165, 0.044, 0.008)], [0.0036, 0.0030], 4, S["worn"], shine=0.8)
    made = {"gun": p}
    # Barrel, top strap and cylinder tip down together about a pin in front.
    b = Part((0, 0.029, -0.068), "gun")
    six = lambda z, r: np.array([V(np.sin(a) * r, 0.066 + np.cos(a) * r, z) for a in np.linspace(0, 2 * np.pi, 6, endpoint=False)])
    b.loft([six(-0.056, 0.0125), six(-0.080, 0.0112), six(-0.168, 0.0096)], S["blued"], smooth=False, shine=1.0)
    b.fan(np.array([V(np.cos(a) * 0.0056, 0.066 + np.sin(a) * 0.0056, -0.1685) for a in np.linspace(0, 2 * np.pi, 6, endpoint=False)]), (28, 32, 3, 3), V(0, 0, -1))
    b.box((-0.0062, 0.0835, -0.062), (0.0062, 0.0905, 0.001), S["blued"], 0.9, along="z")
    b.box((-0.0085, 0.024, -0.078), (0.0085, 0.062, -0.057), S["blued"], 0.8)
    b.box((-0.0014, 0.075, -0.164), (0.0014, 0.0865, -0.150), S["silver"], 0.8)
    made["gun_barrel"] = b
    c = Part((0, 0.062, -0.034), "gun_barrel")
    def drum(z, r, flute):
        a = np.linspace(0, 2 * np.pi, 12, endpoint=False)
        return np.array([V(np.cos(t) * (r if n % 2 else r - flute), 0.062 + np.sin(t) * (r if n % 2 else r - flute), z) for n, t in enumerate(a)])
    c.loft([drum(-0.0115, 0.0208, 0.0004), drum(-0.024, 0.0208, 0.0010), drum(-0.034, 0.0206, 0.0040), drum(-0.0555, 0.0200, 0.0044)], S["blued"], smooth=False, shine=1.0)
    for n in range(6):
        a = 2 * np.pi * n / 6
        hub = V(np.cos(a) * 0.0125, 0.062 + np.sin(a) * 0.0125, -0.0112)
        c.fan(np.array([hub + V(np.cos(t), np.sin(t), 0) * 0.0052 for t in np.linspace(0, 2 * np.pi, 6, endpoint=False)]), S["brass"], V(0, 0, 1), 0.8)
    made["gun_cylinder"] = c
    h = Part((0, 0.042, 0.004), "gun")
    h.tube([(0, 0.040, 0.004), (0, 0.062, 0.010), (0, 0.078, 0.010), (0, 0.086, 0.022)], [0.0046, 0.0046, 0.0040, 0.0024], 4, S["worn"], shine=0.8)
    made["gun_hammer"] = h
    return made


# --- On the market ---------------------------------------------------------------------------

def stand():
    """A stand for the eight: a shelf for the short ones, and a rail with pegs for the long ones."""
    p = Part()
    oak = lambda wide=16, tall=64: (0, 64, wide, tall)
    for x in (-1.0, 1.0):
        p.box((x - 0.04, 0, -0.30), (x + 0.04, 1.42, -0.22), oak(8))
        p.box((x - 0.035, 0, 0.20), (x + 0.035, 0.80, 0.27), oak(8))
        p.box((x - 0.045, 0.0, -0.36), (x + 0.045, 0.07, 0.36), oak(8), along="z")
        p.box((x - 0.03, 0.70, -0.24), (x + 0.03, 0.765, 0.24), oak(8), along="z")
    p.box((-1.08, 0.765, -0.03), (1.08, 0.80, 0.30), oak(32), along="x")
    p.box((-1.08, 1.27, -0.305), (1.08, 1.37, -0.225), oak(16), along="x")
    p.box((-1.04, 0.13, -0.31), (1.04, 0.20, -0.21), oak(16), along="x")
    p.box((-1.04, 0.10, -0.30), (1.04, 0.13, -0.02), oak(16), along="x")
    for x in (-0.86, -0.66, -0.46, -0.26, 0.16, 0.36, 0.56, 0.76):
        p.tube([(x, 1.325, -0.23), (x, 1.335, -0.17), (x, 1.36, -0.13)], [0.013, 0.012, 0.010], 5, oak(6))
    for x in (-1.0, 1.0):
        for y in (0.785, 1.32):
            p.box((x - 0.012, y - 0.012, 0.299 if y < 1 else -0.226), (x + 0.012, y + 0.012, 0.305 if y < 1 else -0.219), S["iron"])
    return {"weapon_stand": p}


def dummy():
    """A straw man on a post, to practise on."""
    p = Part()
    post = (0, 64, 8, 64)
    p.box((-0.045, -0.35, -0.045), (0.045, 1.50, 0.045), post)
    for turn in (0, 90):
        for way in (-1, 1):
            p.tube(turned([(way * 0.42, 0.02, 0), (way * 0.04, 0.44, 0)], "y", turn), 0.03, 4, post, smooth=False)
        p.box((-0.48, 0.0, -0.045), (0.48, 0.06, 0.045), post, turn=("y", turn, (0, 0, 0)), along="x")
    body = [(0.62, 0.13, 0.11), (0.70, 0.185, 0.15), (0.88, 0.175, 0.145), (1.05, 0.205, 0.155), (1.20, 0.215, 0.145), (1.29, 0.13, 0.11), (1.33, 0.065, 0.065)]
    p.loft([oval((0, y, 0), w, d, 10, 18) for y, w, d in body], S["sacking"], round_=2.0)
    p.tube([(0, 0.70, 0), (0, 0.60, 0), (0, 0.55, 0)], [0.10, 0.145, 0.165], 9, S["straw"], caps=(False, False), smooth=False)
    # Arms of straw on a cross pole, bound at the wrists.
    p.tube([(-0.62, 1.17, 0), (0.62, 1.17, 0)], 0.024, 5, post)
    for way in (-1, 1):
        p.tube([(way * 0.17, 1.17, 0), (way * 0.32, 1.17, 0), (way * 0.47, 1.17, 0)], [0.085, 0.075, 0.062], 8, S["sacking"], round_=1.0)
        p.tube([(way * 0.465, 1.17, 0), (way * 0.50, 1.17, 0), (way * 0.59, 1.17, 0)], [0.050, 0.058, 0.082], 8, S["straw"], caps=(False, False), smooth=False)
        p.tube([(way * 0.455, 1.17, 0), (way * 0.485, 1.17, 0)], [0.066, 0.064], 8, S["rope"], caps=(False, False))
    p.tube([(0, 0.875, 0), (0, 0.915, 0)], [0.182, 0.182], 10, S["rope"], caps=(False, False), flat=0.83, side_way=(1, 0, 0), round_=3.0)
    # The head: a sack with a face, turned to whoever comes, and an old felt hat.
    head = [(1.30, 0.060, 0.060), (1.36, 0.105, 0.105), (1.46, 0.125, 0.122), (1.55, 0.105, 0.105), (1.60, 0.055, 0.055)]
    sides = 10
    rings = [oval((0, y, 0), w, d, sides, 0) for y, w, d in head]
    face = S["face"]
    for r in range(len(rings) - 1):
        for k in range(sides):
            j = (k + 1) % sides
            corners = [rings[r][k], rings[r + 1][k], rings[r + 1][j], rings[r][j]]
            def place(q):
                front = q[2] < 0.01
                return p.spot(face if front else S["sacking"], np.clip(0.5 - q[0] / 0.27, 0, 1), np.clip((1.62 - q[1]) / 0.34, 0, 1))
            front = sum(c[2] for c in corners) < 0
            spot = face if front else S["sacking"]
            uvs = [p.spot(spot, np.clip(0.5 - c[0] / 0.27, 0, 1), np.clip((1.62 - c[1]) / 0.34, 0, 1)) for c in corners]
            normals = [unit(c - V(0, 1.45, 0)) for c in corners]
            p.quad(corners, uvs, normals)
    p.tube([(0, 1.325, 0), (0, 1.355, 0)], [0.078, 0.082], 8, S["rope"], caps=(False, False))
    hat = Part()
    shape = [(1.545, 0.185, 0.200), (1.552, 0.200, 0.215), (1.562, 0.185, 0.200), (1.568, 0.122, 0.128), (1.650, 0.112, 0.118), (1.690, 0.080, 0.090)]
    hat.loft([oval((0, y, 0), w, d, 12, 0) for y, w, d in shape], S["leather"], round_=2.0)
    hat.turn("z", -7, (0, 1.56, 0)).turn("x", 4, (0, 1.56, 0))
    p.points += hat.points; p.normals += hat.normals; p.uvs += hat.uvs; p.shine += hat.shine
    return {"dummy": p}


def target():
    """A round archery target of coiled straw on an easel."""
    p = Part()
    post = (0, 64, 8, 64)
    lean = 12
    # It leans back on the legs, and two pegs hold it up.
    for way in (-1, 1):
        p.tube([(way * 0.52, 0, 0.01), (way * 0.12, 1.76, 0.394)], 0.032, 4, post, smooth=False)
        p.tube([(way * 0.38, 0.575, 0.13), (way * 0.38, 0.59, -0.07)], 0.018, 4, post, smooth=False)
    p.tube([(0, 0, 0.98), (0, 1.70, 0.43)], 0.030, 4, post, smooth=False)
    p.tube([(-0.44, 0.34, 0.09), (0.44, 0.34, 0.09)], 0.026, 4, post, smooth=False)
    ring = lambda z, r: np.array([V(np.cos(a) * r, 1.0 + np.sin(a) * r, z) for a in np.linspace(0, 2 * np.pi, 16, endpoint=False)])
    disc = Part()
    disc.loft([ring(-0.02, 0.56), ring(0.0, 0.60), ring(0.09, 0.60), ring(0.11, 0.56)], S["straw rim"], round_=1.0, caps=(False, True), cap_region=S["straw"])
    middle = V(0, 1.0, -0.02)
    front = ring(-0.02, 0.56)
    for k in range(16):
        corners = [middle, front[(k + 1) % 16], front[k]]
        disc.triangle(corners, [disc.spot(S["target"], 0.5 - (c[0]) / 1.17, 0.5 - (c[1] - 1.0) / 1.17) for c in corners])
    disc.turn("x", lean, (0, 0.5, 0)).shift((0, 0.06, -0.03))
    p.points += disc.points; p.normals += disc.normals; p.uvs += disc.uvs; p.shine += disc.shine
    return {"target": p}


if __name__ == "__main__":
    folder = os.path.join(HERE, "..")
    sheet = paint()
    Image.fromarray(sheet.pixels).save(os.path.join(folder, "weapons.png"))
    print(len(np.unique(sheet.pixels.reshape(-1, 3), axis=0)), "colours")
    parts = {}
    for make in (sword, claymore, spear, mace, dagger, bow, arrow, crossbow, bolt, revolver, stand, dummy, target):
        parts.update(make())
    write_glb(os.path.join(folder, "weapons.glb"), parts)
