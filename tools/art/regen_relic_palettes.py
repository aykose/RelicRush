"""Régénère les palettes PNG des reliques avec le MÊME codage que l'export Blender d'origine (valeurs LINÉAIRES écrites telles quelles, lues comme du sRGB par Roblox : c'est ce qui donne ces
couleurs profondes et saturées), mais avec des blancs et marbres assombris (ils étaient brûlés par l'éclairage de la rotonde). Cases de 16 px, 8 colonnes, rangée 0 en haut."""
import re
from PIL import Image

s = open(r"D:/dev/RelicRush/tools/blender/relic_kit3.py", encoding="utf-8").read()
ns = {}
exec(re.search(r"PALETTES = \{.*?\n\}\n", s, re.S).group(0), ns)

# couleurs données directement en valeurs affichées (après codage) : blancs et marbres plus sombres
DIRECT = {"white": (206, 200, 186), "marble": (178, 171, 156)}


def to_lin(c):
    c = c / 255.0
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def scaled(rgb, k):
    return tuple(max(0, min(255, round(v * k))) for v in rgb)


for world, base in ns["PALETTES"].items():
    cells = []
    for factor in (1.0, 0.8, 1.14):                       # base, sombre, claire (même ordre que relic_kit3.use_world)
        for name, hx in base:
            if name in DIRECT:
                rgb = scaled(DIRECT[name], 0.85 if factor < 1 else (1.07 if factor > 1 else 1.0))
            else:
                src = tuple(int(hx.lstrip("#")[k:k + 2], 16) for k in (0, 2, 4))
                rgb = tuple(round(to_lin(max(0, min(255, round(v * factor)))) * 255) for v in src)
            cells.append(rgb)
    cols, rows, cell = 8, -(-len(cells) // 8), 16
    img = Image.new("RGB", (cols * cell, rows * cell))
    for i, rgb in enumerate(cells):
        r_, c_ = divmod(i, cols)
        img.paste(rgb, (c_ * cell, r_ * cell, (c_ + 1) * cell, (r_ + 1) * cell))
    out = rf"D:/dev/RelicRush/assets/{world}/REL3/palette_{world}_v3c.png"
    img.save(out)
    print(world, img.size, len(cells), "cases")

# contrôle : une case non modifiée doit être identique à l'ancien PNG
for w in ("EGY", "CLA"):
    old = Image.open(rf"D:/dev/RelicRush/assets/{w}/REL3/palette_{w}_v3.png").convert("RGB")
    new = Image.open(rf"D:/dev/RelicRush/assets/{w}/REL3/palette_{w}_v3c.png").convert("RGB")
    for cell in (1, 3):
        r, c = divmod(cell, 8)
        print(w, "case", cell, "ancien", old.getpixel((c * 16 + 8, r * 16 + 8)), "nouveau", new.getpixel((c * 16 + 8, r * 16 + 8)))
