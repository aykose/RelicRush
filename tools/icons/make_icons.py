"""Génère les icônes de l'interface « musée » (style cartoon : aplats colorés, contour foncé, reflet clair).

Usage : python tools/icons/make_icons.py   ->  assets/ui/icons/<nom>.png (256 x 256, fond transparent).
Chaque icône est dessinée à 1024 px puis réduite (anticrénelage). Les identifiants Roblox des icônes téléversées
sont dans src/shared/Config/Icons.luau (écrits à la main après l'upload).
"""

import math
import os

from PIL import Image, ImageDraw

S = 1024
OUT = (58, 31, 51)
W = 38  # épaisseur du contour (sur 1024)

GOLD = (255, 196, 40)
GOLD_L = (255, 232, 130)
GOLD_D = (222, 148, 20)
BLUE = (64, 172, 255)
BLUE_L = (160, 220, 255)
PINK = (240, 70, 160)
PINK_L = (255, 160, 210)
PURPLE = (130, 84, 232)
PURPLE_L = (190, 160, 255)
GREEN = (70, 200, 96)
GREEN_L = (150, 236, 150)
RED = (236, 70, 84)
ORANGE = (255, 140, 40)
WHITE = (255, 255, 255)
CREAM = (255, 244, 214)
GREY = (170, 170, 190)
GREY_D = (110, 110, 135)
BROWN = (170, 100, 50)
BROWN_L = (214, 150, 80)


def P(x, y):
    return (x * S, y * S)


def poly(d, pts, fill, outline=OUT, w=W):
    pts = [P(*p) for p in pts]
    d.polygon(pts, fill=fill)
    if outline:
        d.line(pts + [pts[0], pts[1]], fill=outline, width=w, joint="curve")
        for p in pts:
            d.ellipse([p[0] - w / 2, p[1] - w / 2, p[0] + w / 2, p[1] + w / 2], fill=outline)


def ell(d, box, fill, outline=OUT, w=W):
    x0, y0, x1, y1 = box
    d.ellipse([x0 * S, y0 * S, x1 * S, y1 * S], fill=fill, outline=outline, width=w if outline else 0)


def rrect(d, box, r, fill, outline=OUT, w=W):
    x0, y0, x1, y1 = box
    d.rounded_rectangle(
        [x0 * S, y0 * S, x1 * S, y1 * S], radius=r * S, fill=fill, outline=outline, width=w if outline else 0
    )


def line(d, pts, color, w):
    d.line([P(*p) for p in pts], fill=color, width=int(w), joint="curve")
    for p in (pts[0], pts[-1]):
        x, y = P(*p)
        d.ellipse([x - w / 2, y - w / 2, x + w / 2, y + w / 2], fill=color)


def star_pts(cx, cy, r_out, r_in, n=5, rot=-math.pi / 2):
    pts = []
    for i in range(n * 2):
        r = r_out if i % 2 == 0 else r_in
        a = rot + i * math.pi / n
        pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    return pts


# --- Icônes -----------------------------------------------------------------------------------------------------


def coin(d):
    ell(d, (0.08, 0.08, 0.92, 0.92), GOLD)
    ell(d, (0.24, 0.24, 0.76, 0.76), GOLD_L, outline=GOLD_D, w=26)
    poly(d, star_pts(0.5, 0.52, 0.17, 0.075), GOLD, outline=GOLD_D, w=16)


def gem(d):
    poly(d, [(0.5, 0.06), (0.9, 0.38), (0.5, 0.94), (0.1, 0.38)], BLUE)
    poly(d, [(0.5, 0.06), (0.66, 0.38), (0.34, 0.38)], BLUE_L, outline=OUT, w=24)
    line(d, [(0.1, 0.38), (0.9, 0.38)], OUT, 24)
    line(d, [(0.34, 0.38), (0.5, 0.94), (0.66, 0.38)], OUT, 22)


def bell(d):
    poly(d, [(0.5, 0.1), (0.7, 0.2), (0.78, 0.55), (0.9, 0.72), (0.1, 0.72), (0.22, 0.55), (0.3, 0.2)], GOLD)
    line(d, [(0.36, 0.3), (0.32, 0.55)], GOLD_L, 30)
    ell(d, (0.4, 0.76, 0.6, 0.92), GOLD_D)


def bag(d):
    poly(d, [(0.18, 0.32), (0.82, 0.32), (0.9, 0.9), (0.1, 0.9)], PINK)
    d.arc([0.32 * S, 0.1 * S, 0.68 * S, 0.5 * S], 180, 360, fill=OUT, width=W)
    line(d, [(0.26, 0.4), (0.22, 0.8)], PINK_L, 28)
    ell(d, (0.34, 0.45, 0.42, 0.53), WHITE, outline=OUT, w=14)
    ell(d, (0.58, 0.45, 0.66, 0.53), WHITE, outline=OUT, w=14)


def chest(d):
    rrect(d, (0.1, 0.44, 0.9, 0.9), 0.05, BROWN_L)
    rrect(d, (0.1, 0.18, 0.9, 0.5), 0.12, BROWN)
    line(d, [(0.1, 0.5), (0.9, 0.5)], OUT, 30)
    rrect(d, (0.42, 0.42, 0.58, 0.66), 0.03, GOLD, w=26)
    ell(d, (0.48, 0.5, 0.52, 0.58), OUT, outline=None)


def book(d):
    poly(d, [(0.08, 0.2), (0.48, 0.28), (0.48, 0.88), (0.08, 0.8)], GREEN)
    poly(d, [(0.92, 0.2), (0.52, 0.28), (0.52, 0.88), (0.92, 0.8)], GREEN_L)
    line(d, [(0.17, 0.36), (0.4, 0.41)], WHITE, 26)
    line(d, [(0.17, 0.5), (0.4, 0.55)], WHITE, 26)
    line(d, [(0.6, 0.41), (0.83, 0.36)], WHITE, 26)
    line(d, [(0.6, 0.55), (0.83, 0.5)], WHITE, 26)


def gift(d):
    rrect(d, (0.14, 0.44, 0.86, 0.9), 0.04, PINK)
    rrect(d, (0.08, 0.28, 0.92, 0.48), 0.04, PINK_L)
    rrect(d, (0.43, 0.28, 0.57, 0.9), 0.0, GOLD, w=24)
    ell(d, (0.2, 0.06, 0.5, 0.3), GOLD, w=26)
    ell(d, (0.5, 0.06, 0.8, 0.3), GOLD, w=26)
    ell(d, (0.43, 0.2, 0.57, 0.34), GOLD_D, w=22)


def rebirth(d):
    ell(d, (0.1, 0.1, 0.9, 0.9), RED)
    d.arc([0.26 * S, 0.26 * S, 0.74 * S, 0.74 * S], 200, 340, fill=WHITE, width=46)
    d.arc([0.26 * S, 0.26 * S, 0.74 * S, 0.74 * S], 20, 160, fill=WHITE, width=46)
    poly(d, [(0.76, 0.34), (0.64, 0.46), (0.86, 0.5)], WHITE, outline=None)
    poly(d, [(0.24, 0.66), (0.36, 0.54), (0.14, 0.5)], WHITE, outline=None)


def bolt(d):
    poly(d, [(0.58, 0.04), (0.2, 0.54), (0.46, 0.54), (0.36, 0.96), (0.82, 0.4), (0.54, 0.4)], GOLD)


def crown(d):
    poly(
        d,
        [(0.08, 0.34), (0.28, 0.54), (0.5, 0.2), (0.72, 0.54), (0.92, 0.34), (0.84, 0.8), (0.16, 0.8)],
        GOLD,
    )
    ell(d, (0.44, 0.52, 0.56, 0.64), RED, w=18)


def ticket(d):
    poly(d, [(0.06, 0.26), (0.94, 0.26), (0.94, 0.42), (0.88, 0.5), (0.94, 0.58), (0.94, 0.74), (0.06, 0.74), (0.06, 0.58), (0.12, 0.5), (0.06, 0.42)], GOLD)
    line(d, [(0.66, 0.32), (0.66, 0.68)], GOLD_D, 18)
    poly(d, star_pts(0.38, 0.5, 0.13, 0.06), WHITE, outline=OUT, w=14)


def star(d):
    poly(d, star_pts(0.5, 0.54, 0.46, 0.2), GOLD)


def frame(d):
    rrect(d, (0.14, 0.1, 0.86, 0.9), 0.04, GOLD)
    rrect(d, (0.26, 0.22, 0.74, 0.78), 0.02, BLUE_L, w=24)
    poly(d, [(0.26, 0.78), (0.44, 0.5), (0.58, 0.68), (0.66, 0.58), (0.74, 0.78)], GREEN, outline=OUT, w=20)
    ell(d, (0.56, 0.28, 0.68, 0.4), GOLD_L, w=18)


def flask(d):
    poly(d, [(0.4, 0.1), (0.6, 0.1), (0.6, 0.38), (0.86, 0.82), (0.14, 0.82), (0.4, 0.38)], PURPLE_L)
    poly(d, [(0.28, 0.62), (0.72, 0.62), (0.86, 0.82), (0.14, 0.82)], PURPLE, outline=None)
    rrect(d, (0.36, 0.06, 0.64, 0.16), 0.03, BROWN_L, w=24)
    ell(d, (0.42, 0.68, 0.5, 0.76), WHITE, outline=None)


def clover(d):
    for cx, cy in ((0.5, 0.3), (0.5, 0.7), (0.3, 0.5), (0.7, 0.5)):
        ell(d, (cx - 0.2, cy - 0.2, cx + 0.2, cy + 0.2), GREEN)
    ell(d, (0.38, 0.38, 0.62, 0.62), GREEN_L, outline=None)
    line(d, [(0.5, 0.6), (0.56, 0.94)], OUT, 30)


def arrow_up(d):
    poly(d, [(0.5, 0.12), (0.9, 0.82), (0.1, 0.82)], GREEN)


def arrow_white(d):
    poly(d, [(0.5, 0.12), (0.9, 0.82), (0.1, 0.82)], WHITE)


def check(d):
    ell(d, (0.08, 0.08, 0.92, 0.92), GREEN)
    line(d, [(0.28, 0.54), (0.44, 0.7), (0.74, 0.34)], WHITE, 80)


def lock(d):
    d.arc([0.28 * S, 0.08 * S, 0.72 * S, 0.62 * S], 180, 360, fill=OUT, width=70)
    d.arc([0.28 * S, 0.08 * S, 0.72 * S, 0.62 * S], 180, 360, fill=GREY, width=34)
    line(d, [(0.28, 0.35), (0.28, 0.5)], OUT, 70)
    line(d, [(0.72, 0.35), (0.72, 0.5)], OUT, 70)
    rrect(d, (0.18, 0.46, 0.82, 0.92), 0.08, GOLD)
    ell(d, (0.44, 0.58, 0.56, 0.7), OUT, outline=None)
    line(d, [(0.5, 0.66), (0.5, 0.8)], OUT, 22)


def person(d):
    ell(d, (0.32, 0.1, 0.68, 0.46), (240, 170, 110))
    poly(d, [(0.14, 0.92), (0.2, 0.62), (0.8, 0.62), (0.86, 0.92)], GREEN)


def friends(d):
    ell(d, (0.1, 0.18, 0.46, 0.54), (240, 170, 110))
    ell(d, (0.54, 0.18, 0.9, 0.54), (240, 190, 130))
    poly(d, [(0.04, 0.92), (0.1, 0.62), (0.5, 0.62), (0.56, 0.92)], BLUE)
    poly(d, [(0.46, 0.92), (0.52, 0.62), (0.94, 0.62), (0.98, 0.92)], PINK)


def question(d):
    from PIL import ImageFont

    font = ImageFont.truetype("C:/Windows/Fonts/arialbd.ttf", int(S * 0.95))
    d.text((S * 0.5, S * 0.52), "?", font=font, fill=WHITE, anchor="mm", stroke_width=48, stroke_fill=OUT)


def amphora(d):
    poly(d, [(0.38, 0.1), (0.62, 0.1), (0.6, 0.26), (0.8, 0.5), (0.7, 0.86), (0.3, 0.86), (0.2, 0.5), (0.4, 0.26)], (234, 160, 90))
    rrect(d, (0.34, 0.06, 0.66, 0.16), 0.03, (200, 120, 60), w=24)
    line(d, [(0.26, 0.54), (0.74, 0.54)], (170, 90, 40), 24)


def home(d):
    poly(d, [(0.5, 0.1), (0.94, 0.5), (0.8, 0.5), (0.8, 0.88), (0.2, 0.88), (0.2, 0.5), (0.06, 0.5)], PINK_L)
    rrect(d, (0.42, 0.58, 0.58, 0.88), 0.03, BROWN_L, w=22)


def net(d):
    ell(d, (0.14, 0.08, 0.74, 0.6), CREAM)
    for t in (0.34, 0.54):
        line(d, [(0.14 + 0.02, 0.08 + t * 0.9), (0.74 - 0.02, 0.08 + t * 0.9)], OUT, 12)
    for t in (0.34, 0.54):
        line(d, [(0.14 + t * 0.6 - 0.02, 0.1), (0.14 + t * 0.6 - 0.02, 0.58)], OUT, 12)
    line(d, [(0.66, 0.54), (0.88, 0.92)], BROWN, 56)


ICONS = {
    "coin": coin,
    "gem": gem,
    "bell": bell,
    "bag": bag,
    "chest": chest,
    "book": book,
    "gift": gift,
    "rebirth": rebirth,
    "bolt": bolt,
    "crown": crown,
    "ticket": ticket,
    "star": star,
    "frame": frame,
    "flask": flask,
    "clover": clover,
    "arrow_up": arrow_up,
    "arrow_white": arrow_white,
    "check": check,
    "lock": lock,
    "person": person,
    "friends": friends,
    "question": question,
    "amphora": amphora,
    "home": home,
    "net": net,
}


def main():
    root = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "ui", "icons")
    os.makedirs(root, exist_ok=True)
    for name, fn in ICONS.items():
        img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        fn(ImageDraw.Draw(img))
        img = img.resize((256, 256), Image.LANCZOS)
        img.save(os.path.join(root, name + ".png"))
    # Planche de contrôle (non utilisée par le jeu).
    sheet = Image.new("RGBA", (6 * 140, 4 * 140), (255, 244, 214, 255))
    for i, name in enumerate(ICONS):
        icon = Image.open(os.path.join(root, name + ".png")).resize((128, 128), Image.LANCZOS)
        sheet.alpha_composite(icon, ((i % 6) * 140 + 6, (i // 6) * 140 + 6))
    sheet.save(os.path.join(root, "_sheet.png"))
    print(len(ICONS), "icônes ->", os.path.abspath(root))


if __name__ == "__main__":
    main()
