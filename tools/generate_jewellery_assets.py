"""Draws the demo jewellery sprites used by the app (transparent PNGs).

Run from the project root:   python tools/generate_jewellery_assets.py
Needs:                       pip install pillow

NOTE: the leaf studs, chain drops, padlock chain, dewdrop choker, tikka, rings and bangle are
drawn here. The bow-wreath studs, wire-bow earring, pearl layers, emerald choker and pearl
bracelet are real photo cut-outs made with tools/cutout.py (not touched by this script).

These are procedurally drawn placeholders in a delicate gold + pearl style.
For a real product, replace the files in assets/jewellery/ with photos that have a
transparent background (remove.bg / Canva / rembg) and tune lib/data/catalog.dart.

Attachment rule: lib/data/catalog.dart stores an anchor (x, y as a fraction of the
image) for every piece = the spot that sits on the ear lobe / neck / forehead.
"""
import math
import os

from PIL import Image, ImageChops, ImageDraw, ImageFilter

S = 3  # supersampling factor (draw big, shrink = smooth edges)

# palette = (base, highlight, shadow)
GOLD = ((214, 175, 60), (255, 238, 170), (120, 82, 12))
PEARL = ((244, 238, 228), (255, 255, 255), (170, 164, 154))
RUBY = ((176, 18, 45), (255, 140, 150), (64, 0, 10))
EMERALD = ((18, 130, 88), (150, 240, 200), (4, 56, 36))
KUNDAN = ((232, 238, 245), (255, 255, 255), (140, 156, 180))


def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


class Art:
    def __init__(self, w, h):
        self.w, self.h = w, h
        self.img = Image.new("RGBA", (w * S, h * S), (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.img)

    # ---- primitives (coordinates are in final pixels) ----
    def _p(self, pts):
        return [(x * S, y * S) for x, y in pts]

    def ellipse(self, box, fill):
        x0, y0, x1, y1 = box
        self.d.ellipse([x0 * S, y0 * S, x1 * S, y1 * S], fill=fill)

    def polygon(self, pts, fill):
        self.d.polygon(self._p(pts), fill=fill)

    def line(self, pts, fill, width):
        self.d.line(self._p(pts), fill=fill, width=max(1, int(width * S)), joint="curve")

    def rect(self, box, fill):
        x0, y0, x1, y1 = box
        self.d.rectangle([x0 * S, y0 * S, x1 * S, y1 * S], fill=fill)

    def rounded(self, box, radius, fill):
        x0, y0, x1, y1 = box
        self.d.rounded_rectangle([x0 * S, y0 * S, x1 * S, y1 * S], radius=radius * S, fill=fill)

    # ---- shaded shapes ----
    def sphere(self, cx, cy, r, pal):
        base, hi, lo = pal
        steps = 16
        for i in range(steps):
            t = i / (steps - 1)
            rr = r * (1 - 0.8 * t)
            ox, oy = -r * 0.30 * t, -r * 0.32 * t
            col = lerp(lo, base, t * 2) if t < 0.5 else lerp(base, hi, (t - 0.5) * 2)
            self.ellipse((cx + ox - rr, cy + oy - rr, cx + ox + rr, cy + oy + rr), col + (255,))
        sr = max(r * 0.13, 0.8)
        self.ellipse((cx - r * 0.38 - sr, cy - r * 0.40 - sr, cx - r * 0.38 + sr, cy - r * 0.40 + sr), (255, 255, 255, 200))

    def crystal(self, cx, cy, r, bezel=True):
        """A small white stone, optionally set in a gold bezel."""
        if bezel:
            self.sphere(cx, cy, r * 1.22, GOLD)
        self.sphere(cx, cy, r, KUNDAN)

    def metal(self, shape_fn, pal=GOLD, axis="x"):
        """Fill whatever shape_fn draws (using fill=255) with a metallic gradient."""
        base, hi, lo = pal
        mask = Image.new("L", self.img.size, 0)
        old = self.d
        self.d = ImageDraw.Draw(mask)
        shape_fn()
        self.d = old
        bb = mask.getbbox()
        if not bb:
            return
        sub = mask.crop(bb)
        gw, gh = sub.size
        grad = Image.new("RGBA", (gw, gh))
        gd = ImageDraw.Draw(grad)
        stops = [lo, base, hi, base, lo]
        n = gw if axis == "x" else gh
        for i in range(n):
            t = i / max(n - 1, 1) * (len(stops) - 1)
            k = min(int(t), len(stops) - 2)
            col = lerp(stops[k], stops[k + 1], t - k) + (255,)
            if axis == "x":
                gd.line([(i, 0), (i, gh)], fill=col)
            else:
                gd.line([(0, i), (gw, i)], fill=col)
        self.img.paste(grad, bb[:2], sub)
        edge = ImageChops.subtract(mask, mask.filter(ImageFilter.MinFilter(2 * S + 1)))
        rim = Image.new("RGBA", self.img.size, lo + (255,))
        self.img.paste(rim, (0, 0), edge)

    def gold_line(self, pts, w, pal=GOLD):
        """A shiny wire / chain: dark edge, gold body, bright highlight."""
        base, hi, lo = pal
        self.line(pts, lo + (255,), w)
        self.line(pts, base + (255,), w * 0.72)
        self.line(pts, hi + (255,), w * 0.26)

    def chain(self, pts, w, link=11):
        """gold_line plus tiny dark dots so it reads as links of a chain."""
        self.gold_line(pts, w)
        r = w * 0.3
        for x, y in along(pts, link):
            self.ellipse((x - r, y - r, x + r, y + r), GOLD[2] + (255,))

    def save(self, path, fade_top=0, shadow=True):
        out = self.img.resize((self.w, self.h), Image.LANCZOS)
        if shadow:  # soft drop shadow baked in -> jewellery looks like it sits on skin
            alpha = out.getchannel("A")
            blurred = alpha.filter(ImageFilter.GaussianBlur(4)).point(lambda v: int(v * 0.32))
            sh = Image.new("RGBA", out.size, (70, 36, 24, 0))
            sh.putalpha(blurred)
            base = Image.new("RGBA", out.size, (0, 0, 0, 0))
            base.alpha_composite(sh, (3, 5))
            base.alpha_composite(out)
            out = base
        if fade_top:
            ramp = Image.new("L", out.size, 255)
            rd = ImageDraw.Draw(ramp)
            for y in range(fade_top):
                rd.line([(0, y), (out.width, y)], fill=int(255 * y / fade_top))
            out.putalpha(ImageChops.multiply(out.getchannel("A"), ramp))
        out.save(path)


# ---------------------------------------------------------------- helpers
def arc_points(cx, cy, rx, ry, n=800):
    """U-shaped curve from the left end, down through the bottom, to the right end."""
    return [(cx - rx * math.cos(math.pi * i / n), cy + ry * math.sin(math.pi * i / n)) for i in range(n + 1)]


def vcurve(cx, y0, half_w, depth, n=800):
    """Soft V (like a chain hanging from both sides with a pendant at the bottom)."""
    e = 0.02
    g = lambda t: (math.sqrt(t * t + e) - math.sqrt(e)) / (math.sqrt(1 + e) - math.sqrt(e))
    pts = []
    for i in range(n + 1):
        t = -1 + 2 * i / n
        pts.append((cx + half_w * t, y0 + depth * (1 - g(abs(t)))))
    return pts


def along(points, spacing):
    out, last, acc = [points[0]], points[0], 0.0
    for p in points[1:]:
        acc += math.dist(last, p)
        last = p
        if acc >= spacing:
            out.append(p)
            acc = 0.0
    return out


def ellipse_pts(cx, cy, rx, ry, rot=0.0, n=72):
    """Points of a rotated ellipse (rot in degrees, clockwise on screen)."""
    r = math.radians(rot)
    c, s = math.cos(r), math.sin(r)
    pts = []
    for i in range(n + 1):
        t = 2 * math.pi * i / n
        x, y = rx * math.cos(t), ry * math.sin(t)
        pts.append((cx + x * c - y * s, cy + x * s + y * c))
    return pts


def leaf_poly(bx, by, length, width, angle_deg, n=24):
    """Pointed leaf whose base is at (bx, by) and tip points along angle_deg."""
    a = math.radians(angle_deg)
    c, s = math.cos(a), math.sin(a)
    shape = lambda t: width / 2 * math.sin(math.pi * t) ** 0.85
    local = [(t * length, shape(t)) for t in [i / n for i in range(n + 1)]]
    local += [(t * length, -shape(t)) for t in [i / n for i in range(n, -1, -1)]]
    return [(bx + x * c - y * s, by + x * s + y * c) for x, y in local]


def tangent(pts, i):
    a = pts[max(i - 3, 0)]
    b = pts[min(i + 3, len(pts) - 1)]
    d = math.dist(a, b) or 1
    return (b[0] - a[0]) / d, (b[1] - a[1]) / d


def hook(a, x, y, r=14):
    a.metal(lambda: a.ellipse((x - r, y - r, x + r, y + r), 255))
    a.sphere(x, y, r * 0.5, RUBY)


# ---------------------------------------------------------------- earrings
def stud_leaf(path):
    """Gold leaf sprig with crystals and a pearl (asymmetric -> app mirrors it for the other ear)."""
    a = Art(320, 360)
    p0, p1 = (120, 305), (205, 112)
    ang = math.degrees(math.atan2(p1[1] - p0[1], p1[0] - p0[0]))
    stem = lambda t: (p0[0] + (p1[0] - p0[0]) * t, p0[1] + (p1[1] - p0[1]) * t)
    a.gold_line([stem(i / 20) for i in range(21)], 10)

    def leaf(bx, by, length, width, angle):
        poly = leaf_poly(bx, by, length, width, angle)
        a.metal(lambda: a.polygon(poly, 255))
        c, s = math.cos(math.radians(angle)), math.sin(math.radians(angle))
        for f in (0.35, 0.62):
            a.crystal(bx + c * length * f, by + s * length * f, 6.5, bezel=False)

    for t, length, width in [(0.28, 104, 54), (0.52, 96, 50), (0.74, 86, 46)]:
        bx, by = stem(t)
        leaf(bx, by, length, width, ang - 48)
        leaf(bx, by, length, width, ang + 48)
    leaf(p1[0], p1[1], 78, 46, ang)
    a.crystal(78, 318, 12)
    a.sphere(96, 262, 34, PEARL)
    a.save(path)


def stud_bow(path):
    """Bow on a wreath of pearls and crystals."""
    a = Art(320, 340)
    cx, cy, R = 160, 214, 92
    a.metal(lambda: (a.ellipse((cx - R - 9, cy - R - 9, cx + R + 9, cy + R + 9), 255),
                     a.ellipse((cx - R + 9, cy - R + 9, cx + R - 9, cy + R - 9), 0)))
    for k in range(12):
        t = 2 * math.pi * k / 12 - math.pi / 2
        x, y = cx + R * math.cos(t), cy + R * math.sin(t)
        if k % 2 == 0:
            a.sphere(x, y, 21, PEARL)
        else:
            a.crystal(x, y, 14)
    for sgn in (-1, 1):
        loop = ellipse_pts(160 + sgn * 48, 80, 50, 28, rot=-sgn * 22)
        a.metal(lambda loop=loop: a.polygon(loop, 255))
        a.crystal(160 + sgn * 60, 76, 6, bezel=False)
    a.gold_line([(160, 108), (132, 150)], 9)
    a.gold_line([(160, 108), (188, 150)], 9)
    a.metal(lambda: a.ellipse((144, 88, 176, 120), 255))
    a.crystal(160, 104, 7, bezel=False)
    a.save(path)


def wire_bow(path):
    """Twisted-wire bow with a pearl."""
    a = Art(300, 380)
    for sgn, cx in ((-1, 132), (1, 208)):
        for scale in (1.0, 0.68):
            a.gold_line(ellipse_pts(cx, 92, 44 * scale, 26 * scale, rot=-sgn * 26), 8)
    for sgn, cx in ((-1, 138), (1, 202)):
        for scale in (1.0, 0.66):
            a.gold_line(ellipse_pts(cx, 245, 36 * scale, 84 * scale, rot=-sgn * 16), 8)
    a.metal(lambda: a.rounded((148, 128, 192, 170), 10, 255), axis="y")
    for y in (138, 149, 160):
        a.line([(150, y), (190, y)], GOLD[2] + (255,), 2)
    a.sphere(64, 222, 30, PEARL)
    a.save(path)


def chain_drop(path):
    """Long fine chain with little gold balls and a small fringe."""
    a = Art(200, 560)
    a.sphere(100, 26, 18, GOLD)
    a.sphere(100, 26, 7, PEARL)
    a.chain([(100, 44), (100, 440)], 6)
    for y in (130, 210, 290, 370):
        a.sphere(100, y, 10, GOLD)
    for x, y in ((62, 520), (100, 536), (138, 520)):
        a.gold_line([(100, 440), (x, y - 8)], 3.5)
        a.sphere(x, y, 9, GOLD)
    a.sphere(100, 440, 8, GOLD)
    a.save(path)


# ---------------------------------------------------------------- necklaces
def padlock_chain(path):
    """Thin V chain with a little padlock charm."""
    a = Art(1000, 720)
    pts = vcurve(500, 30, 470, 430)
    a.chain(pts, 10)
    cx, ring_y = 500, 470
    a.metal(lambda: (a.ellipse((cx - 24, ring_y - 24, cx + 24, ring_y + 24), 255),
                     a.ellipse((cx - 13, ring_y - 13, cx + 13, ring_y + 13), 0)))
    a.gold_line([(cx + 30 * math.cos(math.pi + math.pi * i / 24), 530 + 30 * math.sin(math.pi + math.pi * i / 24))
                 for i in range(25)], 10)
    a.metal(lambda: a.rounded((cx - 44, 530, cx + 44, 612), 16, 255), axis="y")
    for i in range(14):
        t = 2 * math.pi * i / 14
        a.sphere(cx + 38 * math.cos(t) * 1.0, 571 + 34 * math.sin(t), 4.5, GOLD)
    a.ellipse((cx - 8, 556, cx + 8, 572), RUBY[2] + (255,))
    a.polygon([(cx - 4, 568), (cx + 4, 568), (cx + 7, 590), (cx - 7, 590)], RUBY[2] + (255,))
    a.save(path, fade_top=90)


def pearl_layer(path):
    """Pearl strand over a gold chain with a pearl pendant."""
    a = Art(1000, 720)
    a.chain(arc_points(500, 30, 475, 430), 9)
    for x, y in along(arc_points(500, 30, 410, 270), 34):
        a.sphere(x, y, 16, PEARL)
    a.metal(lambda: (a.ellipse((476, 440, 524, 488), 255), a.ellipse((488, 452, 512, 476), 0)))
    a.metal(lambda: a.ellipse((452, 486, 548, 582), 255))
    a.sphere(500, 534, 36, PEARL)
    a.save(path, fade_top=90)


def wire_choker(path):
    """Rigid gold wire choker with pearls, emerald beads and a textured gold bead."""
    a = Art(1000, 480)
    pts = arc_points(500, 30, 470, 300, n=800)
    a.gold_line(pts, 12)
    for f in (0.2, 0.8):  # pearls
        i = int(f * 800)
        x, y = pts[i]
        a.sphere(x, y, 20, PEARL)
        a.sphere(x, y - 0, 7, GOLD)
    for f in (0.34, 0.66):  # emerald bead + gold caps
        i = int(f * 800)
        x, y = pts[i]
        tx, ty = tangent(pts, i)
        for k in (-9, 0, 9):
            a.sphere(x + k * tx, y + k * ty, 21, EMERALD)
        for k in (-28, 28):
            a.sphere(x + k * tx, y + k * ty, 8, GOLD)
    x, y = pts[400]
    a.sphere(x, y, 42, GOLD)
    for i in range(24):  # tiny dots = textured bead
        r = 9 + (i % 3) * 11
        t = 2.4 * i
        a.ellipse((x + r * math.cos(t) - 3, y + r * math.sin(t) - 3, x + r * math.cos(t) + 3, y + r * math.sin(t) + 3), GOLD[2] + (255,))
    a.save(path, fade_top=80)


def chain_choker(path):
    """Double fine chain choker with tiny drops."""
    a = Art(1000, 480)
    upper = arc_points(500, 30, 470, 140)
    lower = arc_points(500, 30, 470, 250)
    a.chain(upper, 8)
    for x, y in along(upper, 46)[1:-1]:
        a.sphere(x, y, 10, GOLD)
    a.chain(lower, 6)
    for x, y in along(lower, 40)[1:-1]:
        if abs(x - 500) < 330:
            a.gold_line([(x, y), (x, y + 22)], 4)
            a.sphere(x, y + 30, 11, GOLD if int(x) % 80 < 40 else PEARL)
    a.save(path, fade_top=80)


# ---------------------------------------------------------------- tikka
def tikka_gold(path):
    a = Art(280, 520)
    hook(a, 140, 20)
    for y in range(42, 252, 15):
        a.sphere(140, y, 9, GOLD)
    cx, cy = 140, 330
    a.metal(lambda: a.ellipse((cx - 84, cy - 84, cx + 84, cy + 84), 255))
    for k in range(10):
        t = 2 * math.pi * k / 10
        a.sphere(cx + 66 * math.cos(t), cy + 66 * math.sin(t), 9, PEARL)
    a.sphere(cx, cy, 40, RUBY)
    for x, y in [(96, 452), (140, 470), (184, 452)]:
        a.line([(x, cy + 70), (x, y)], GOLD[0] + (255,), 3)
        a.sphere(x, y, 16, PEARL)
    a.save(path)


def tikka_kundan(path):
    a = Art(280, 520)
    hook(a, 140, 20)
    for i, y in enumerate(range(42, 252, 15)):
        a.sphere(140, y, 9, KUNDAN if i % 2 else GOLD)

    def drop():
        a.ellipse((62, 252, 218, 408), 255)
        a.polygon([(66, 340), (214, 340), (140, 478)], 255)
    a.metal(drop)
    cx, cy = 140, 330
    for k in range(10):
        t = 2 * math.pi * k / 10
        a.sphere(cx + 54 * math.cos(t), cy + 54 * math.sin(t), 10, KUNDAN)
    a.sphere(cx, cy, 30, EMERALD)
    a.sphere(140, 420, 10, RUBY)
    a.sphere(140, 498, 14, PEARL)
    a.save(path)


def tikka_pearl(path):
    a = Art(280, 520)
    hook(a, 140, 20)
    for y in range(44, 262, 17):
        a.sphere(140, y, 10, PEARL)
    a.metal(lambda: a.ellipse((112, 262, 168, 318), 255))
    a.sphere(140, 290, 12, RUBY)
    a.sphere(140, 380, 62, PEARL)
    a.sphere(84, 372, 17, PEARL)
    a.sphere(196, 372, 17, PEARL)
    a.save(path)


# ---------------------------------------------------------------- rings & bangle (view-only)
def ring_wave(path):
    a = Art(560, 560)
    a.metal(lambda: (a.ellipse((130, 150, 430, 470), 255), a.ellipse((172, 190, 388, 430), 0)), axis="y")
    for sgn in (-1, 1):
        pts = ellipse_pts(280 + sgn * 38, 150, 84, 36, rot=-sgn * 18)
        a.metal(lambda pts=pts: a.polygon(pts, 255), axis="y")
    a.crystal(168, 188, 15)
    a.save(path, shadow=True)


def ring_solitaire(path):
    a = Art(560, 560)
    a.metal(lambda: (a.ellipse((140, 170, 420, 470), 255), a.ellipse((158, 188, 402, 452), 0)), axis="y")
    gem = [(228, 140), (332, 140), (370, 104), (306, 62), (254, 62), (190, 104)]
    a.polygon(gem, KUNDAN[0] + (255,))
    a.polygon([(254, 62), (306, 62), (332, 140), (228, 140)], KUNDAN[1] + (255,))
    a.polygon([(190, 104), (254, 62), (228, 140)], lerp(KUNDAN[0], KUNDAN[2], 0.5) + (255,))
    a.polygon([(370, 104), (306, 62), (332, 140)], lerp(KUNDAN[0], KUNDAN[2], 0.3) + (255,))
    a.polygon([(190, 104), (370, 104), (332, 140), (228, 140)], lerp(KUNDAN[1], KUNDAN[0], 0.4) + (255,))
    for x, y in ((214, 128), (346, 128), (232, 100), (328, 100)):
        a.sphere(x, y, 7, GOLD)
    a.save(path)


def bangle_plain(path):
    a = Art(560, 560)
    a.metal(lambda: (a.ellipse((60, 130, 500, 450), 255), a.ellipse((110, 172, 450, 410), 0)), axis="y")
    a.gold_line(ellipse_pts(280, 290, 220, 160), 3, pal=GOLD)
    a.save(path)


def main():
    root = os.path.dirname(os.path.abspath(__file__))
    out = os.path.join(root, "..", "assets", "jewellery")
    os.makedirs(out, exist_ok=True)
    jobs = [
        ("earring_stud_leaf.png", stud_leaf),
        ("earring_chain_drop.png", chain_drop),
        ("necklace_padlock.png", padlock_chain),
        ("necklace_chain_choker.png", chain_choker),
        ("tikka_gold.png", tikka_gold),
        ("tikka_kundan.png", tikka_kundan),
        ("tikka_pearl.png", tikka_pearl),
        ("ring_wave.png", ring_wave),
        ("ring_solitaire.png", ring_solitaire),
        ("bangle_plain.png", bangle_plain),
    ]
    # sprites from older versions (replaced by real photo cut-outs, see tools/cutout.py)
    retired = ["earring_hoop.png", "earring_jhumka.png", "earring_pearl_drop.png", "necklace_choker.png",
               "necklace_pearl.png", "necklace_temple.png", "earring_stud_bow.png", "earring_wire_bow.png",
               "necklace_pearl_layer.png", "necklace_wire_choker.png"]
    for f in retired:
        if os.path.exists(os.path.join(out, f)):
            os.remove(os.path.join(out, f))
            print("removed old", f)
    for name, fn in jobs:
        fn(os.path.join(out, name))
        print("wrote", name)


if __name__ == "__main__":
    main()
