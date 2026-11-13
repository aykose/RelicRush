"""Génère les guides du musée affichés derrière les plaques du hub (style cartoon : aplats colorés, contour foncé, reflet clair).

Usage : python tools/icons/make_guides.py   ->  assets/ui/guides/guide_<menu>.png (512 x 768, fond transparent).
Un guide par plaque (shop, catalogue, daily, quests, season, rebirth) : même personnage, UNIFORME et casquette de la couleur de la plaque, un accessoire dans la main
qui rappelle le menu. Dessiné à 1024 x 1536 puis réduit (anticrénelage). Les identifiants Roblox des images téléversées sont dans src/shared/Config/Icons.luau
(écrits à la main après l'upload ; clés guide_<menu>).
"""

import os

from PIL import Image, ImageDraw

W_, H_ = 1024, 1536
OUT = (58, 31, 51)
LINE = 22
GOLD = (255, 196, 40)
GOLD_D = (222, 148, 20)
WHITE = (255, 255, 255)
CREAM = (255, 244, 214)
NAVY = (40, 52, 96)
SHOE = (70, 44, 40)

# Couleur de la plaque (identique à PlatesView.PLATES), teint de peau et cheveux de chaque guide.
GUIDES = {
    "shop": {"color": (232, 60, 148), "skin": (255, 214, 176), "hair": (92, 52, 40)},
    "catalogue": {"color": (66, 196, 92), "skin": (224, 172, 128), "hair": (40, 32, 36)},
    "daily": {"color": (64, 172, 255), "skin": (255, 224, 190), "hair": (214, 150, 60)},
    "quests": {"color": (255, 154, 31), "skin": (196, 138, 98), "hair": (52, 34, 30)},
    "season": {"color": (130, 84, 232), "skin": (255, 208, 170), "hair": (170, 60, 50)},
    "rebirth": {"color": (240, 76, 86), "skin": (236, 184, 140), "hair": (60, 60, 70)},
}


def mix(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def light(c, t=0.35):
    return mix(c, WHITE, t)


def dark(c, t=0.3):
    return mix(c, OUT, t)


def rrect(d, box, r, fill, outline=OUT, width=LINE):
    d.rounded_rectangle(box, radius=r, fill=fill, outline=outline, width=width)


def ellipse(d, box, fill, outline=OUT, width=LINE):
    d.ellipse(box, fill=fill, outline=outline, width=width)


def poly(d, pts, fill, outline=OUT, width=LINE):
    d.polygon(pts, fill=fill, outline=outline, width=width)
    # PIL ne ferme pas toujours le contour des polygones : on trace aussi les arêtes.
    d.line(pts + [pts[0]], fill=outline, width=width, joint="curve")


def prop(d, kind, color):
    """Accessoire tenu dans la main droite du guide (à droite sur l'image), centré vers (770, 930)."""
    if kind == "shop":  # sac de courses
        d.arc((710, 770, 850, 900), 180, 360, fill=OUT, width=LINE)
        rrect(d, (690, 850, 880, 1040), 22, GOLD)
        rrect(d, (710, 870, 740, 1020), 10, light(GOLD, 0.5), outline=GOLD, width=1)
        ellipse(d, (770, 905, 810, 945), WHITE, width=12)
    elif kind == "catalogue":  # livre
        rrect(d, (680, 800, 880, 1040), 18, (70, 110, 190))
        rrect(d, (700, 820, 868, 1020), 10, CREAM, width=10)
        d.line((784, 825, 784, 1015), fill=OUT, width=10)
        for y in (870, 920, 970):
            d.line((716, y, 770, y), fill=(170, 150, 110), width=8)
            d.line((800, y, 852, y), fill=(170, 150, 110), width=8)
    elif kind == "daily":  # cadeau
        rrect(d, (690, 860, 880, 1040), 14, color_gift(color))
        rrect(d, (676, 820, 894, 884), 14, light(color_gift(color), 0.25))
        d.rectangle((763, 822, 807, 1038), fill=GOLD)
        ellipse(d, (712, 770, 786, 840), GOLD, width=14)
        ellipse(d, (784, 770, 858, 840), GOLD, width=14)
    elif kind == "quests":  # presse-papiers avec coche
        rrect(d, (690, 780, 870, 1040), 18, (170, 110, 60))
        rrect(d, (710, 820, 850, 1020), 8, WHITE, width=10)
        rrect(d, (750, 762, 810, 820), 14, GOLD_D)
        d.line((732, 890, 760, 920, 812, 850), fill=(60, 180, 90), width=26, joint="curve")
        for y in (950, 988):
            d.line((732, y, 828, y), fill=(190, 190, 205), width=10)
    elif kind == "season":  # couronne
        pts = [(690, 1010), (690, 840), (745, 900), (785, 810), (825, 900), (880, 840), (880, 1010)]
        poly(d, pts, GOLD)
        d.rectangle((690, 980, 880, 1010), fill=GOLD_D)
        for cx in (718, 785, 852):
            ellipse(d, (cx - 14, 936, cx + 14, 964), (236, 70, 84), width=8)
    elif kind == "rebirth":  # flèche circulaire
        d.arc((690, 800, 880, 990), 40, 330, fill=OUT, width=70)
        d.arc((690, 800, 880, 990), 40, 330, fill=(255, 140, 40), width=36)
        poly(d, [(850, 815), (905, 880), (820, 890)], (255, 140, 40))


def color_gift(c):
    return mix(c, (64, 172, 255), 0.0)


def draw_guide(name, spec):
    color, skin, hair = spec["color"], spec["skin"], spec["hair"]
    img = Image.new("RGBA", (W_, H_), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    cx = 512

    # Ombre au sol.
    d.ellipse((290, 1440, 734, 1500), fill=(0, 0, 0, 60))

    # Jambes et chaussures.
    rrect(d, (392, 1000, 500, 1420), 30, NAVY)
    rrect(d, (524, 1000, 632, 1420), 30, NAVY)
    rrect(d, (366, 1380, 506, 1470), 40, SHOE)
    rrect(d, (518, 1380, 658, 1470), 40, SHOE)

    # Bras gauche (le long du corps) puis main.
    rrect(d, (252, 690, 352, 1000), 48, color)
    ellipse(d, (256, 960, 350, 1054), skin)

    # Corps : veste d'uniforme à la couleur de la plaque, reflet clair à gauche, ombre à droite.
    rrect(d, (326, 640, 698, 1060), 60, color)
    d.rounded_rectangle((350, 664, 400, 1030), radius=24, fill=light(color, 0.35))
    d.rounded_rectangle((640, 700, 676, 1030), radius=18, fill=dark(color, 0.25))
    # Revers et chemise.
    poly(d, [(430, 640), (512, 790), (594, 640)], WHITE)
    poly(d, [(430, 640), (512, 800), (470, 850), (400, 690)], light(color, 0.2))
    poly(d, [(594, 640), (512, 800), (554, 850), (624, 690)], dark(color, 0.1))
    # Boutons dorés, ceinture, badge.
    for y in (880, 950):
        ellipse(d, (cx - 20, y - 20, cx + 20, y + 20), GOLD, width=10)
    d.rectangle((326, 1020, 698, 1056), fill=dark(color, 0.35))
    rrect(d, (574, 760, 664, 820), 10, WHITE, width=10)
    d.line((590, 782, 648, 782), fill=(170, 170, 190), width=8)
    d.line((590, 800, 634, 800), fill=(170, 170, 190), width=8)

    # Bras droit plié vers l'accessoire.
    rrect(d, (672, 690, 772, 960), 48, color)
    ellipse(d, (690, 920, 790, 1020), skin)
    prop(d, name, color)
    ellipse(d, (696, 930, 784, 1018), skin)  # la main passe devant l'accessoire

    # Cou et tête.
    rrect(d, (452, 560, 572, 660), 30, skin)
    ellipse(d, (cx - 190, 270, cx + 190, 650), skin)
    # Oreilles, cheveux (mèches sur les côtés sous la casquette).
    ellipse(d, (cx - 214, 430, cx - 150, 520), skin)
    ellipse(d, (cx + 150, 430, cx + 214, 520), skin)
    poly(d, [(cx - 190, 400), (cx - 130, 330), (cx - 150, 500), (cx - 196, 520)], hair)
    poly(d, [(cx + 190, 400), (cx + 130, 330), (cx + 150, 500), (cx + 196, 520)], hair)
    # Visage : yeux, sourcils, joues, sourire.
    for ex in (cx - 78, cx + 78):
        ellipse(d, (ex - 30, 440, ex + 30, 520), WHITE, width=12)
        ellipse(d, (ex - 16, 462, ex + 16, 508), OUT, width=1)
        d.ellipse((ex - 4, 468, ex + 8, 480), fill=WHITE)
        d.line((ex - 40, 420, ex + 36, 410 if ex < cx else 430), fill=hair, width=16)
    ellipse(d, (cx - 160, 520, cx - 100, 566), (255, 150, 150), outline=(255, 150, 150), width=1)
    ellipse(d, (cx + 100, 520, cx + 160, 566), (255, 150, 150), outline=(255, 150, 150), width=1)
    d.arc((cx - 70, 500, cx + 70, 600), 20, 160, fill=OUT, width=16)
    d.ellipse((cx - 14, 480, cx + 14, 506), fill=dark(skin, 0.18))

    # Casquette de guide : dôme à la couleur de la plaque, visière, écusson doré.
    d.pieslice((cx - 205, 190, cx + 205, 540), 180, 360, fill=color, outline=OUT, width=LINE)
    d.pieslice((cx - 205, 190, cx - 40, 540), 180, 280, fill=light(color, 0.3))
    d.line((cx - 205, 365, cx + 205, 365), fill=OUT, width=LINE)
    rrect(d, (cx - 235, 345, cx + 235, 400), 26, dark(color, 0.25))
    ellipse(d, (cx - 38, 268, cx + 38, 344), GOLD, width=14)
    poly(d, [(cx, 280), (cx + 12, 308), (cx + 40, 308), (cx + 18, 326), (cx + 26, 340),
             (cx, 324), (cx - 26, 340), (cx - 18, 326), (cx - 40, 308), (cx - 12, 308)], WHITE, width=1)

    return img.resize((512, 768), Image.LANCZOS)


def main():
    out_dir = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "ui", "guides")
    os.makedirs(out_dir, exist_ok=True)
    for name, spec in GUIDES.items():
        path = os.path.join(out_dir, f"guide_{name}.png")
        draw_guide(name, spec).save(path)
        print(path)


if __name__ == "__main__":
    main()
