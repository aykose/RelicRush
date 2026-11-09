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


for world, entries in ns["PALETTES"].items():
    cols, rows, cell = min(8, len(entries)), -(-len(entries) // 8), 16
    img = Image.new("RGB", (cols * cell, rows * cell))
    for i, (name, hx) in enumerate(entries):
        r, c = divmod(i, cols)
        if name in DIRECT:
            rgb = DIRECT[name]
        else:
            src = tuple(int(hx.lstrip("#")[k:k + 2], 16) for k in (0, 2, 4))
            rgb = tuple(round(to_lin(v) * 255) for v in src)          # même codage que Palette.images()
        img.paste(rgb, (c * cell, r * cell, (c + 1) * cell, (r + 1) * cell))
    out = rf"D:/dev/RelicRush/assets/{world}/REL3/palette_{world}_v3b.png"
    img.save(out)
    print(world, img.size)

# contrôle : une case non modifiée doit être identique à l'ancien PNG
for w in ("EGY", "CLA"):
    old = Image.open(rf"D:/dev/RelicRush/assets/{w}/REL3/palette_{w}_v3.png").convert("RGB")
    new = Image.open(rf"D:/dev/RelicRush/assets/{w}/REL3/palette_{w}_v3b.png").convert("RGB")
    for cell in (1, 3):
        r, c = divmod(cell, 8)
        print(w, "case", cell, "ancien", old.getpixel((c * 16 + 8, r * 16 + 8)), "nouveau", new.getpixel((c * 16 + 8, r * 16 + 8)))
