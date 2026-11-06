"""Lot 1 de reliques (Blender, Python) : objets simples construits avec les primitives de relic_kit (low-poly monochrome, voir les conventions dans relic_kit.py).

Lancement depuis le serveur MCP de Blender :
    exec(open(r"D:\\dev\\RelicRush\\tools\\blender\\relics_batch1.py", encoding="utf-8").read())
Chaque relique est construite, jointe en UN objet nommé comme son identifiant (Config/Relics), normalisée (hauteur 1, origine au centre du dessous) et exportée en FBX + GLB.
"""
import sys

sys.path.append(r"D:\dev\RelicRush\tools\blender")
import importlib
import math

import relic_kit as K

importlib.reload(K)
from mathutils import Vector

PI = math.pi


def bar(p1, p2, t=0.06):
    """Barre carrée entre deux points."""
    a, b = Vector(p1), Vector(p2)
    d = b - a
    e = Vector((0, 0, 1)).rotation_difference(d).to_euler()
    return K.box((t, t, d.length), tuple((a + b) / 2), tuple(e))


def ring(center, radius, t=0.05, n=10, plane="xz"):
    """Anneau fait de n barres (boucle de l'ankh, etc.)."""
    parts = []
    cx, cy, cz = center
    for i in range(n):
        a0, a1 = 2 * PI * i / n, 2 * PI * (i + 1) / n
        if plane == "xz":
            p0 = (cx + radius * math.cos(a0), cy, cz + radius * math.sin(a0))
            p1 = (cx + radius * math.cos(a1), cy, cz + radius * math.sin(a1))
        else:
            p0 = (cx + radius * math.cos(a0), cy + radius * math.sin(a0), cz)
            p1 = (cx + radius * math.cos(a1), cy + radius * math.sin(a1), cz)
        parts.append(bar(p0, p1, t))
    return parts


def base(r=0.3, h=0.06):
    return K.cylinder(r, h, (0, 0, h / 2), segments=14)


def palette():
    p = [K.box((0.5, 0.3, 0.08), (0, 0, 0.04)), K.box((0.08, 0.08, 0.22), (0, 0, 0.17))]
    p.append(K.cylinder(0.5, 0.08, (0, 0, 0.62), (PI / 2, 0, 0), segments=18))
    for x, z in ((0.22, 0.85), (0.38, 0.62), (0.22, 0.4), (-0.12, 0.88)):
        p.append(K.cylinder(0.07, 0.12, (x, -0.06, z), (PI / 2, 0, 0), segments=8))
    p.append(K.cylinder(0.08, 0.12, (-0.28, -0.05, 0.55), (PI / 2, 0, 0), segments=8))
    return p


def easel():
    return [
        bar((-0.28, 0, 0), (-0.06, 0, 1.0)),
        bar((0.28, 0, 0), (0.06, 0, 1.0)),
        bar((0, 0.38, 0), (0, 0.04, 0.95)),
        K.box((0.66, 0.06, 0.06), (0, 0, 0.3)),
        K.box((0.52, 0.05, 0.46), (0, -0.06, 0.62)),
        K.box((0.34, 0.07, 0.05), (0, -0.02, 1.0)),
    ]


def plaster_bust():
    prof = [(0.34, 0), (0.34, 0.08), (0.28, 0.3), (0.14, 0.4), (0.11, 0.46)]
    return [
        K.lathe(prof, 12),
        K.sphere(0.18, (0, 0, 0.62), (0.9, 1, 1.18), 10, 7),
        K.box((0.05, 0.08, 0.12), (0, -0.17, 0.6)),
        K.box((0.26, 0.05, 0.1), (0, -0.05, 0.74)),
    ]


def greek_mask():
    p = [base(0.34, 0.06), K.box((0.08, 0.08, 0.2), (0, 0, 0.14))]
    p.append(K.sphere(0.4, (0, 0, 0.62), (1, 0.34, 1.25), 12, 8))
    for s in (-1, 1):
        p.append(K.box((0.17, 0.08, 0.05), (0.16 * s, -0.12, 0.7)))
        p.append(K.box((0.1, 0.06, 0.04), (0.16 * s, -0.13, 0.62)))
    p.append(K.box((0.07, 0.08, 0.2), (0, -0.14, 0.55)))
    p.append(K.box((0.22, 0.06, 0.05), (0, -0.14, 0.38)))
    return p


def gold_brush():
    cup = K.lathe([(0.2, 0), (0.24, 0.26), (0.2, 0.26), (0.17, 0.04)], 12)
    handle = K.lathe([(0.02, 0.0), (0.045, 0.1), (0.05, 0.62), (0.035, 0.72)], 8)
    handle.location = (0, 0, 0.1)
    ferrule = K.cylinder(0.045, 0.14, (0, 0, 0.86), segments=8)
    hair = K.cylinder(0.05, 0.22, (0, 0, 1.04), segments=8, radius2=0.006)
    for o in (handle, ferrule, hair):
        o.rotation_euler = (0, 0.12, 0)
    return [cup, handle, ferrule, hair]


def charcoal():
    tin = K.lathe([(0.22, 0), (0.26, 0.24), (0.22, 0.24), (0.19, 0.04)], 12)
    sticks = []
    for i, (x, y, tilt) in enumerate(((0.0, 0.0, 0.0), (0.09, 0.04, 0.2), (-0.08, -0.05, -0.18))):
        s = K.box((0.07, 0.07, 0.62), (x, y, 0.5), (tilt, tilt * 0.5, 0.3 * i))
        sticks.append(s)
    return [tin] + sticks


def sketchbook():
    p = [
        K.box((0.46, 0.04, 0.72), (-0.22, 0, 0.38), (0, 0, 0.32)),
        K.box((0.46, 0.04, 0.72), (0.22, 0, 0.38), (0, 0, -0.32)),
        K.box((0.1, 0.06, 0.74), (0, 0.03, 0.38)),
        base(0.4, 0.04),
    ]
    for i in range(5):
        p.append(K.cylinder(0.035, 0.12, (0, 0.02, 0.1 + i * 0.14), (PI / 2, 0, 0), segments=6))
    return p


def amphora():
    prof = [(0.0, 0), (0.17, 0), (0.2, 0.03), (0.36, 0.34), (0.4, 0.5), (0.33, 0.7), (0.18, 0.82), (0.14, 0.9), (0.2, 0.95), (0.2, 0.99)]
    p = [K.lathe(prof, 14)]
    for s in (-1, 1):
        p.append(bar((0.15 * s, 0, 0.9), (0.4 * s, 0, 0.82), 0.05))
        p.append(bar((0.4 * s, 0, 0.82), (0.38 * s, 0, 0.56), 0.05))
    return p


def scarab():
    p = [base(0.5, 0.05)]
    p.append(K.sphere(0.3, (0, 0.04, 0.2), (1, 1.3, 0.62), 12, 7))
    p.append(K.sphere(0.13, (0, -0.4, 0.15), (1.1, 0.8, 0.55), 8, 5))
    p.append(K.box((0.02, 0.5, 0.04), (0, 0.04, 0.38)))
    for s in (-1, 1):
        for y in (-0.15, 0.08, 0.3):
            p.append(bar((0.2 * s, y, 0.12), (0.42 * s, y + 0.06, 0.05), 0.04))
    return p


def ankh():
    p = [base(0.3, 0.05)]
    p.append(bar((0, 0, 0.05), (0, 0, 0.6), 0.1))
    p.append(K.box((0.52, 0.1, 0.1), (0, 0, 0.5)))
    p += ring((0, 0, 0.8), 0.21, 0.09, 10)
    return p


def ushabti():
    prof = [(0.0, 0), (0.16, 0), (0.2, 0.2), (0.22, 0.5), (0.2, 0.66), (0.13, 0.74)]
    return [
        K.lathe(prof, 12),
        K.sphere(0.15, (0, 0, 0.86), (1, 1, 1.1), 10, 6),
        K.box((0.36, 0.22, 0.3), (0, 0.03, 0.84)),
        K.box((0.34, 0.06, 0.08), (0, -0.2, 0.55)),
        K.box((0.08, 0.06, 0.2), (0.06, -0.2, 0.62)),
    ]


def djed():
    p = [K.box((0.4, 0.3, 0.08), (0, 0, 0.04)), K.box((0.14, 0.14, 1.0), (0, 0, 0.5))]
    for i, z in enumerate((0.72, 0.8, 0.88, 0.96)):
        p.append(K.box((0.56 - i * 0.04, 0.1, 0.06), (0, 0, z)))
    return p


def oudjat():
    return [
        K.box((0.44, 0.2, 0.06), (0, 0, 0.03)),
        K.sphere(0.46, (0, 0, 0.55), (1, 0.14, 0.52), 14, 8),
        K.sphere(0.17, (0.02, -0.06, 0.55), (1, 0.4, 1), 8, 6),
        K.box((0.84, 0.08, 0.07), (0, 0, 0.88)),
        bar((0.08, 0, 0.3), (0.2, 0, 0.1), 0.07),
        ring((0.34, 0, 0.12), 0.1, 0.05, 6),
    ]


def canopic():
    jar = K.lathe([(0, 0), (0.2, 0), (0.28, 0.1), (0.3, 0.5), (0.24, 0.62), (0.2, 0.66)], 12)
    lid = K.lathe([(0.22, 0.66), (0.22, 0.72), (0.17, 0.8), (0.0, 0.86)], 12)
    p = [jar, lid]
    for s in (-1, 1):
        p.append(K.box((0.05, 0.06, 0.16), (0.09 * s, 0, 0.92)))
    p.append(K.box((0.06, 0.16, 0.06), (0, -0.12, 0.84)))
    return p


def painting_generic():
    """Tableau encadré sur son pied (modèle commun aux tableaux de l'Aile Classique ; l'image se pose en texture)."""
    p = [K.box((0.74, 0.3, 0.06), (0, 0.05, 0.03)), bar((0, 0.24, 0.05), (0, 0.06, 0.8), 0.05)]
    p.append(K.box((0.8, 0.07, 0.07), (0, -0.04, 0.2)))
    p.append(K.box((0.8, 0.06, 0.07), (0, -0.04, 0.99)))
    p.append(K.box((0.07, 0.06, 0.8), (-0.37, -0.04, 0.6)))
    p.append(K.box((0.07, 0.06, 0.8), (0.37, -0.04, 0.6)))
    p.append(K.box((0.68, 0.03, 0.72), (0, -0.02, 0.6)))
    return p


BATCH = {
    "art_palette": palette,
    "art_easel": easel,
    "art_plaster_bust": plaster_bust,
    "art_greek_mask": greek_mask,
    "art_gold_brush": gold_brush,
    "art_charcoal": charcoal,
    "art_sketchbook": sketchbook,
    "art_amphora": amphora,
    "egypt_scarab": scarab,
    "egypt_ankh": ankh,
    "egypt_ushabti": ushabti,
    "egypt_djed": djed,
    "egypt_oudjat": oudjat,
    "egypt_canopic": canopic,
    "art_painting_generic": painting_generic,
}


def run(only=None):
    report = {}
    for name, builder in BATCH.items():
        if only and name not in only:
            continue
        K.reset()
        parts = []
        for item in builder():
            parts.extend(item if isinstance(item, list) else [item])
        ob = K.join(parts, name)
        report[name] = K.finish(ob, name)
    return report
