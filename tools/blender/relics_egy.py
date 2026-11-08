"""Reliques du monde ÉGYPTE (« or et lapis ») : modélisation Blender selon STYLE_GUIDE.md. Or dominant, lapis secondaire, turquoise et cornaline en accents, détails noirs.

Lancement depuis le serveur MCP de Blender :
    exec(open(r"D:\\dev\\RelicRush\\tools\\blender\\relics_egy.py", encoding="utf-8").read())
    print(run())                      # construit et exporte tout (assets/EGY/REL/*.fbx + palette_EGY.png + _all_EGY.fbx)
    print(run(["scarabee"]))          # un seul modèle
Numérotation = ordre de Config/Relics (Aile Égypte). Pas de socle ajouté : chaque objet tient debout par sa propre forme.
"""
import importlib
import sys

sys.path.append(r"D:\dev\RelicRush\tools\blender")
import relic_kit2 as K

importlib.reload(K)
from math import cos, pi, sin, sqrt

K.use_world("EGY")

G, L, T, C, B = "gold", "lapis", "turq", "carn", "black"


def stripes_lathe(profile, seg=18, a="gold", b="lapis"):
    return K.lathe(profile, [a, b], seg)


# 001 scarabée : élytres lapis rayés d'or, tête et corselet or, cornaline au centre, six pattes.
def scarabee():
    o = [K.sphere(0.34, (0, 0.05, 0.2), (1, 1.3, 0.62), L, 18, 11)]
    o.append(K.box((0.025, 0.7, 0.03), (0, 0.06, 0.4), color=G))
    for y in (-0.12, 0.08, 0.28, 0.46):
        t = (y - 0.05) / 0.44
        h = sqrt(max(0.0, 1 - t * t))
        o.append(K.box((0.62 * h + 0.04, 0.03, 0.03), (0, y, 0.2 + 0.2 * h), color=G))
    o.append(K.sphere(0.2, (0, -0.33, 0.21), (1.25, 0.75, 0.55), G, 14, 8))
    o.append(K.sphere(0.13, (0, -0.52, 0.16), (1.15, 0.9, 0.7), G, 12, 8))
    for s in (-1, 1):
        o.append(K.bar((0.06 * s, -0.6, 0.2), (0.14 * s, -0.7, 0.3), 0.04, G))
        for y, ang in ((-0.28, 0.5), (0.0, 0.0), (0.3, -0.5)):
            o.append(K.bar((0.3 * s, y, 0.14), (0.52 * s, y + ang * 0.15, 0.08), 0.06, G))
            o.append(K.bar((0.52 * s, y + ang * 0.15, 0.08), (0.58 * s, y + ang * 0.2, 0.0), 0.06, G))
    o.append(K.gem((0, -0.18, 0.45), 0.07, C, (0, 0, 0), 4, 1.0))
    return o


# 002 ankh : croix ansée or, bande lapis, gemmes cornaline.
def ankh():
    o = [K.box((0.2, 0.12, 0.72), (0, 0, 0.36), color=G, bevel=0.015)]
    o.append(K.box((0.2, 0.14, 0.08), (0, 0, 0.0 + 0.04), color=G))
    o.append(K.box((0.7, 0.12, 0.17), (0, 0, 0.56), color=G, bevel=0.015))
    o.append(K.box((0.6, 0.125, 0.06), (0, 0, 0.56), color=L))
    o.append(K.torus(0.19, 0.055, (0, 0, 0.85), (pi / 2, 0, 0), G, 20, 6))
    o.append(K.torus(0.19, 0.03, (0, -0.045, 0.85), (pi / 2, 0, 0), L, 20, 5))
    o.append(K.gem((0, -0.08, 0.56), 0.055, C))
    o.append(K.gem((0, -0.08, 0.28), 0.045, T))
    for s in (-1, 1):
        o.append(K.gem((0.3 * s, -0.08, 0.56), 0.04, C))
    return o


# 003 ouchebti : figurine funéraire momiforme, némès rayé or/lapis, bras croisés tenant deux outils.
def ouchebti():
    prof = [(0.0, 0), (0.17, 0), (0.2, 0.1), (0.22, 0.4), (0.21, 0.58), (0.17, 0.7), (0.1, 0.76)]
    o = [K.lathe(prof, [G, L, G, L, G, L], 16)]
    o.append(K.sphere(0.15, (0, 0, 0.86), (1, 0.95, 1.1), G, 14, 10))
    o.append(K.box((0.42, 0.28, 0.12), (0, 0.04, 1.0), color=L, bevel=0.01))
    for s in (-1, 1):
        o.append(K.box((0.1, 0.26, 0.46), (0.17 * s, 0.05, 0.84), color=L if s > 0 else G, bevel=0.01))
    o.append(K.box((0.2, 0.2, 0.06), (0, 0.02, 1.07), color=G))
    o.append(K.box((0.34, 0.07, 0.09), (0, -0.2, 0.52), color=G, bevel=0.01))
    o.append(K.bar((-0.12, -0.24, 0.46), (-0.2, -0.3, 0.66), 0.045, T))
    o.append(K.bar((0.12, -0.24, 0.46), (0.2, -0.3, 0.66), 0.045, T))
    o.append(K.box((0.16, 0.04, 0.05), (0, -0.14, 0.9), color=B))
    o.append(K.box((0.05, 0.06, 0.16), (0, -0.18, 0.82), color=G))
    o.append(K.gem((0, -0.22, 0.38), 0.05, C))
    o.append(K.box((0.1, 0.06, 0.26), (0, 0.22, 0.88), (0.3, 0, 0), L))
    return o


# 004 djed : pilier d'Osiris, quatre traverses or sur fût lapis, base à gradins.
def djed():
    o = [K.box((0.5, 0.36, 0.08), (0, 0, 0.04), color=G, bevel=0.01), K.box((0.4, 0.28, 0.08), (0, 0, 0.12), color=L, bevel=0.01)]
    shaft = [(0.14, 0.16), (0.12, 0.3), (0.12, 0.6), (0.1, 0.68)]
    o.append(K.lathe(shaft, [L, G, L], 8))
    for i, z in enumerate((0.7, 0.8, 0.9, 1.0)):
        w = 0.62 - 0.07 * i
        o.append(K.box((w, 0.12, 0.07), (0, 0, z), color=G if i % 2 == 0 else L, bevel=0.012))
        o.append(K.gem((w / 2 + 0.01, 0, z), 0.04, C if i % 2 == 0 else T))
        o.append(K.gem((-w / 2 - 0.01, 0, z), 0.04, C if i % 2 == 0 else T))
    o.append(K.box((0.2, 0.16, 0.06), (0, 0, 1.06), color=G))
    return o


# 005 palette de scribe : planche or, deux godets d'encre (cornaline, noir), calame et rainure lapis.
def palette_scribe():
    o = [K.box((0.9, 0.3, 0.1), (0, 0, 0.05), color=G, bevel=0.02)]
    o.append(K.box((0.62, 0.1, 0.03), (-0.05, 0.0, 0.105), color=L))
    for i in range(5):
        o.append(K.box((0.01, 0.12, 0.035), (-0.3 + i * 0.12, 0.0, 0.108), color=G))
    o.append(K.cyl(0.07, 0.07, (0.34, 0.07, 0.12), color=C, seg=12))
    o.append(K.cyl(0.07, 0.07, (0.34, -0.07, 0.12), color=B, seg=12))
    o.append(K.torus(0.07, 0.015, (0.34, 0.07, 0.155), color=G, seg=12, tseg=4))
    o.append(K.torus(0.07, 0.015, (0.34, -0.07, 0.155), color=G, seg=12, tseg=4))
    o.append(K.bar((-0.2, 0.2, 0.14), (0.15, 0.22, 0.14), 0.035, T))
    o.append(K.gem((-0.4, 0.0, 0.14), 0.06, C))
    return o


# 006 oudjat : œil d'Horus (amande or, iris lapis, sourcil et larme noirs/turquoise), debout sur sa spirale.
def oudjat():
    o = [K.sphere(0.46, (0, 0, 0.6), (1, 0.16, 0.5), G, 20, 10)]
    o.append(K.sphere(0.2, (0.02, -0.075, 0.6), (1, 0.4, 1), L, 14, 10))
    o.append(K.sphere(0.09, (0.02, -0.12, 0.6), (1, 0.4, 1), B, 10, 7))
    o.append(K.box((0.92, 0.1, 0.09), (0, 0, 0.93), color=B, bevel=0.01))
    o.append(K.box((0.8, 0.1, 0.05), (0, 0, 0.86), color=L))
    o.append(K.bar((0.12, 0, 0.36), (0.22, 0, 0.1), 0.09, T))
    o += K.arc((0.34, 0, 0.12), 0.1, 0.5 * pi, 2.2 * pi, 0.06, 9, G)
    o.append(K.box((0.4, 0.14, 0.1), (0.0, 0, 0.05), color=L, bevel=0.01))
    for s in (-1, 1):
        o.append(K.gem((0.4 * s, -0.08, 0.6), 0.04, C))
    return o


# 007 vase canope : jarre rayée or/lapis, couvercle à tête de chacal (oreilles dressées).
def canope():
    jar = [(0, 0), (0.2, 0), (0.28, 0.08), (0.31, 0.25), (0.3, 0.4), (0.26, 0.54), (0.22, 0.6)]
    o = [K.lathe(jar, [G, L, G, L, G, L], 18)]
    o.append(K.lathe([(0.24, 0.6), (0.24, 0.66), (0.19, 0.74), (0.13, 0.78)], [G], 18))
    o.append(K.sphere(0.15, (0, 0, 0.84), (0.9, 1.1, 1.0), G, 14, 9))
    o.append(K.box((0.09, 0.2, 0.09), (0, -0.19, 0.82), (0.15, 0, 0), G, 0.01))
    o.append(K.box((0.05, 0.05, 0.05), (0, -0.3, 0.8), color=B))
    for s in (-1, 1):
        o.append(K.box((0.05, 0.05, 0.2), (0.1 * s, 0.03, 1.0), (0, 0.15 * s, 0), G, 0.008))
        o.append(K.box((0.04, 0.03, 0.12), (0.1 * s, -0.005, 0.99), (0, 0.15 * s, 0), L))
        o.append(K.sphere(0.03, (0.08 * s, -0.12, 0.88), color=B, seg=6, rings=4))
    o.append(K.torus(0.29, 0.02, (0, 0, 0.3), color=C, seg=18, tseg=4))
    o.append(K.gem((0, -0.3, 0.3), 0.045, T))
    return o


# 008 tyet (nœud d'Isis) : boucle, bras repliés, pied.
def tyet():
    o = [K.box((0.2, 0.11, 0.55), (0, 0, 0.275), color=C, bevel=0.012)]
    o.append(K.box((0.26, 0.12, 0.06), (0, 0, 0.03), color=G))
    o.append(K.torus(0.16, 0.055, (0, 0, 0.75), (pi / 2, 0, 0), C, 18, 6))
    for s in (-1, 1):
        o.append(K.bar((0.1 * s, 0, 0.52), (0.34 * s, 0, 0.56), 0.1, C))
        o.append(K.bar((0.34 * s, 0, 0.56), (0.42 * s, 0, 0.3), 0.1, C))
        o.append(K.box((0.1, 0.12, 0.05), (0.42 * s, 0, 0.27), color=G))
    o.append(K.box((0.28, 0.12, 0.05), (0, 0, 0.56), color=G))
    o.append(K.gem((0, -0.07, 0.4), 0.05, L))
    o.append(K.gem((0, -0.06, 0.75), 0.04, T))
    return o


# 009 sistre : cadre ajouré, traverses mobiles, manche à tête d'Hathor.
def sistre():
    o = [K.cyl(0.07, 0.38, (0, 0, 0.19), color=G, seg=8)]
    o.append(K.lathe([(0.07, 0.38), (0.13, 0.42), (0.13, 0.5), (0.08, 0.54)], [L, G], 12))
    o.append(K.sphere(0.09, (0, 0, 0.62), (1.2, 0.8, 1.0), G, 12, 8))
    for s in (-1, 1):
        o.append(K.box((0.07, 0.07, 0.1), (0.15 * s, 0, 0.68), (0, 0.4 * s, 0), L))
    o += K.arc((0, 0, 0.84), 0.3, -0.3 * pi, 1.3 * pi, 0.06, 18, G)
    for i, z in enumerate((0.72, 0.84, 0.96)):
        w = 0.58 - abs(z - 0.84) * 0.5
        o.append(K.box((w, 0.035, 0.035), (0, 0, z), color=T if i == 1 else L))
        o.append(K.sphere(0.03, (w / 2, 0, z), color=C, seg=6, rings=4))
        o.append(K.sphere(0.03, (-w / 2, 0, z), color=C, seg=6, rings=4))
    o.append(K.gem((0, 0, 1.17), 0.06, C))
    return o


# 010 Livre des morts : papyrus enroulé sur deux rouleaux, colonnes de texte bleues, étui or.
def livre_morts():
    o = [K.box((0.9, 0.3, 0.42), (0, 0, 0.21), color=G, bevel=0.02)]
    o.append(K.box((0.8, 0.31, 0.3), (0, 0, 0.22), color=G, bevel=0.01))
    for i in range(6):
        o.append(K.box((0.1, 0.012, 0.22), (-0.32 + i * 0.128, -0.158, 0.22), color=L if i % 2 == 0 else T))
    o.append(K.box((0.8, 0.012, 0.025), (0, -0.158, 0.355), color=C))
    o.append(K.box((0.8, 0.012, 0.025), (0, -0.158, 0.085), color=C))
    for s in (-1, 1):
        o.append(K.cyl(0.11, 0.34, (0.46 * s, 0, 0.3), (pi / 2, 0, 0), G, 12))
        o.append(K.cyl(0.04, 0.4, (0.46 * s, 0, 0.3), (pi / 2, 0, 0), L, 8))
        o.append(K.cyl(0.07, 0.04, (0.46 * s, -0.2, 0.3), (pi / 2, 0, 0), C, 8))
    o.append(K.gem((0, -0.17, 0.22), 0.06, C))
    return o


# 011 pierre de Rosette : stèle à sommet arrondi, trois registres de signes, gradin.
def rosette():
    o = [K.box((0.66, 0.34, 0.1), (0, 0, 0.05), color=L, bevel=0.015)]
    o.append(K.box((0.52, 0.18, 0.7), (0, 0, 0.45), color=G, bevel=0.015))
    o.append(K.cyl(0.26, 0.18, (0, 0, 0.8), (pi / 2, 0, 0), G, 14))
    for i, z in enumerate((0.3, 0.5, 0.7)):
        o.append(K.box((0.44, 0.012, 0.14), (0, -0.095, z), color=L if i != 1 else T))
        for j in range(5):
            o.append(K.box((0.045, 0.014, 0.045), (-0.17 + j * 0.085, -0.1, z), color=B))
    o.append(K.sphere(0.07, (0, -0.1, 0.86), (1, 0.3, 1), C, 10, 6))
    o.append(K.box((0.14, 0.01, 0.05), (0.18, 0.095, 0.4), color=B))
    return o


# 012 statue d'Anubis : chacal assis, collier lapis, oreilles dressées, base sous les pattes.
def anubis():
    o = [K.box((0.34, 0.5, 0.34), (0, 0.05, 0.17), color=B, bevel=0.03)]
    o.append(K.box((0.3, 0.3, 0.3), (0, -0.06, 0.48), color=B, bevel=0.025))
    o.append(K.box((0.34, 0.1, 0.1), (0, -0.14, 0.64), color=L, bevel=0.01))
    o.append(K.box((0.27, 0.27, 0.27), (0, -0.1, 0.78), color=B, bevel=0.02))
    o.append(K.box((0.15, 0.3, 0.13), (0, -0.33, 0.74), (0.1, 0, 0), B, 0.015))
    o.append(K.box((0.07, 0.07, 0.07), (0, -0.48, 0.72), color=G))
    for s in (-1, 1):
        o.append(K.box((0.08, 0.06, 0.34), (0.09 * s, -0.04, 1.05), (0, 0.06 * s, 0), B, 0.01))
        o.append(K.box((0.05, 0.04, 0.22), (0.09 * s, -0.07, 1.04), color=G))
        o.append(K.box((0.08, 0.28, 0.08), (0.1 * s, -0.22, 0.04), color=B, bevel=0.01))
        o.append(K.sphere(0.03, (0.07 * s, -0.22, 0.82), color=G, seg=6, rings=4))
    o.append(K.box((0.1, 0.06, 0.34), (0.2, 0.3, 0.2), color=G, bevel=0.01))
    o.append(K.box((0.32, 0.2, 0.06), (0, -0.08, 0.57), color=G))
    o.append(K.gem((0, -0.26, 0.6), 0.05, C))
    return o


# 013 cartouche : anneau de corde allongé enserrant un nom (bande or/lapis), nœud de base.
def cartouche():
    o = [K.box((0.5, 0.16, 0.08), (0, 0, 0.04), color=G, bevel=0.015)]
    o.append(K.box((0.36, 0.1, 0.84), (0, 0, 0.5), color=L, bevel=0.02))
    for z in (0.28, 0.5, 0.72):
        o.append(K.box((0.2, 0.012, 0.1), (0, -0.056, z), color=G))
        o.append(K.sphere(0.04, (0, -0.062, z), color=B, seg=6, rings=4))
    for s in (-1, 1):
        o.append(K.cyl(0.07, 0.86, (0.2 * s, 0, 0.5), color=G, seg=10))
    o.append(K.torus(0.2, 0.07, (0, 0, 0.92), (0, 0, 0), G, 16, 6, (1, 0.5, 1)))
    o.append(K.torus(0.2, 0.07, (0, 0, 0.1), (0, 0, 0), G, 16, 6, (1, 0.5, 1)))
    o.append(K.box((0.62, 0.12, 0.07), (0, 0, 0.2), color=G, bevel=0.015))
    for s in (-1, 1):
        o.append(K.gem((0.34 * s, 0, 0.2), 0.05, C))
    o.append(K.gem((0, -0.07, 0.95), 0.045, T))
    return o


# 014 ouas : sceptre à tête de canidé, tige fourchue au pied, bandes or/lapis.
def ouas():
    o = [K.lathe([(0.06, 0.1), (0.07, 0.3), (0.07, 0.5), (0.06, 0.7), (0.05, 0.86)], [G, L, G, L], 8)]
    o.append(K.box((0.06, 0.06, 0.12), (-0.07, 0, 0.06), (0, 0.4, 0), G))
    o.append(K.box((0.06, 0.06, 0.12), (0.07, 0, 0.06), (0, -0.4, 0), G))
    o.append(K.box((0.26, 0.1, 0.1), (0.05, 0, 0.9), (0, -0.2, 0), G, 0.015))
    o.append(K.sphere(0.08, (0.15, 0, 0.98), (1.3, 0.8, 1), G, 10, 7))
    o.append(K.box((0.06, 0.1, 0.06), (0.26, 0, 0.98), color=B))
    o.append(K.box((0.06, 0.05, 0.12), (-0.05, 0, 1.02), (0, -0.3, 0), G))
    o.append(K.box((0.06, 0.05, 0.12), (0.03, 0, 1.06), (0, 0.3, 0), G))
    o.append(K.box((0.2, 0.025, 0.06), (0, -0.06, 0.9), color=L))
    o.append(K.gem((0.1, -0.07, 0.98), 0.03, C))
    o.append(K.torus(0.07, 0.025, (0, 0, 0.6), color=C, seg=10, tseg=4))
    return o


# 015 crochet et fléau : deux sceptres croisés, perles du fléau en lapis/or.
def crochet_fleau():
    o = []
    o.append(K.bar((-0.2, 0, 0.0), (0.18, 0, 0.92), 0.075, G))
    o += K.arc((0.1, 0, 1.0), 0.12, 0.2 * pi, 1.4 * pi, 0.075, 8, G)
    for i in range(3):
        o.append(K.box((0.1, 0.1, 0.06), (-0.08 + i * 0.1, 0, 0.1 + i * 0.28), (0, 0.4, 0), L))
    o.append(K.bar((0.2, 0, 0.0), (-0.14, 0, 0.78), 0.075, G))
    o.append(K.box((0.12, 0.12, 0.08), (-0.14, 0, 0.8), color=C, bevel=0.01))
    for k, s in enumerate((-0.13, -0.04, 0.05)):
        o.append(K.bar((-0.14, 0, 0.82), (-0.14 + s * 1.2, 0, 0.6), 0.025, G))
        o.append(K.sphere(0.045, (-0.14 + s * 1.2, 0, 0.56), color=L if k % 2 == 0 else T, seg=8, rings=5))
    o.append(K.gem((0.18, -0.05, 0.93), 0.05, C))
    return o


# 016 pectoral : plaque en ailes déployées, scarabée central, rangs or/lapis, perles.
def pectoral():
    o = [K.box((0.92, 0.1, 0.07), (0, 0, 0.035), color=G, bevel=0.012)]
    o.append(K.box((0.06, 0.09, 0.36), (0, 0, 0.18), color=G))
    o.append(K.sphere(0.18, (0, -0.02, 0.62), (1, 0.4, 0.95), L, 14, 9))
    o.append(K.sphere(0.07, (0, -0.07, 0.7), (1, 0.7, 0.8), G, 10, 6))
    o.append(K.gem((0, -0.1, 0.58), 0.06, C))
    for s in (-1, 1):
        for k in range(5):
            w = 0.34 - k * 0.025
            o.append(K.box((w, 0.05, 0.075), (0.28 * s, 0, 0.5 - k * 0.075), (0, 0, 0.25 * s), color=G if k % 2 == 0 else L, bevel=0.008))
        for k in range(4):
            o.append(K.sphere(0.04, (0.12 * s + 0.12 * s * k * 0.7, -0.03, 0.14), color=T if k % 2 else C, seg=6, rings=4))
        o.append(K.box((0.14, 0.05, 0.08), (0.4 * s, 0, 0.68), (0, 0, -0.4 * s), color=G))
    return o


# 017 masque de Toutânkhamon : némès rayé or/lapis, visage or, barbe tressée, uræus.
def masque_tout():
    o = [K.box((0.6, 0.4, 0.76), (0, 0.1, 0.5), color=G, bevel=0.03)]
    for i in range(7):
        o.append(K.box((0.64, 0.01, 0.075), (0, -0.095, 0.2 + i * 0.1), color=L if i % 2 == 0 else G))
    for s in (-1, 1):
        o.append(K.box((0.2, 0.34, 0.5), (0.4 * s, 0.1, 0.38), (0, 0, 0.12 * s), L if s > 0 else L, 0.02))
        for i in range(4):
            o.append(K.box((0.22, 0.34, 0.035), (0.4 * s, 0.1, 0.22 + i * 0.12), (0, 0, 0.12 * s), G))
    o.append(K.sphere(0.2, (0, -0.14, 0.58), (0.95, 0.55, 1.2), G, 16, 10))
    for s in (-1, 1):
        o.append(K.box((0.1, 0.03, 0.045), (0.08 * s, -0.27, 0.66), color=B))
        o.append(K.box((0.12, 0.03, 0.03), (0.08 * s, -0.27, 0.72), color=L))
    o.append(K.box((0.045, 0.06, 0.12), (0, -0.28, 0.56), color=G))
    o.append(K.box((0.12, 0.03, 0.035), (0, -0.28, 0.44), color=C))
    o.append(K.box((0.1, 0.14, 0.34), (0, -0.2, 0.2), (0.2, 0, 0), L, 0.01))
    for i in range(4):
        o.append(K.box((0.12, 0.04, 0.035), (0, -0.23 + i * 0.01, 0.32 - i * 0.07), (0.2, 0, 0), G))
    o.append(K.box((0.36, 0.06, 0.1), (0, 0, 0.9), color=G))
    o.append(K.box((0.3, 0.1, 0.06), (0, 0.12, 0.08), color=L))
    o.append(K.sphere(0.04, (0, -0.2, 0.94), color=C, seg=8, rings=5))
    o.append(K.gem((0, -0.18, 0.9), 0.05, T))
    return o


# 018 sarcophage : cuve lapis, couvercle anthropoïde or, bandes, gemmes.
def sarcophage():
    o = [K.box((0.56, 1.0, 0.16), (0, 0, 0.08), color=G, bevel=0.025)]
    o.append(K.box((0.5, 0.94, 0.22), (0, 0, 0.27), color=L, bevel=0.025))
    o.append(K.box((0.44, 0.84, 0.1), (0, 0.02, 0.43), color=G, bevel=0.02))
    o.append(K.sphere(0.2, (0, -0.34, 0.5), (1, 1, 0.65), G, 14, 9))
    o.append(K.box((0.34, 0.22, 0.04), (0, -0.4, 0.58), color=L))
    for s in (-1, 1):
        o.append(K.box((0.045, 0.05, 0.03), (0.07 * s, -0.5, 0.58), color=B))
    o.append(K.box((0.36, 0.16, 0.06), (0, -0.14, 0.5), color=L, bevel=0.01))
    for i in range(4):
        o.append(K.box((0.46, 0.05, 0.03), (0, 0.06 + i * 0.16, 0.5), color=L if i % 2 == 0 else T))
    o.append(K.box((0.34, 0.06, 0.07), (0, 0.0, 0.52), (0.1, 0, 0), color=C))
    o.append(K.box((0.1, 0.4, 0.05), (0.0, 0.24, 0.5), color=G))
    for y in (-0.3, 0.0, 0.3):
        o.append(K.gem((0.26, y, 0.27), 0.05, C))
        o.append(K.gem((-0.26, y, 0.27), 0.05, T))
    return o


# 019 buste de Néfertiti : couronne bleue haute à bande or, collier large à rangs, visage fin.
def nefertiti():
    o = [K.lathe([(0.0, 0), (0.28, 0), (0.34, 0.12), (0.26, 0.3), (0.15, 0.42), (0.12, 0.5)], [G, L, G, T, G], 16)]
    for i in range(3):
        o.append(K.torus(0.24 + i * 0.035, 0.018, (0, 0, 0.2 - i * 0.045), color=[C, T, L][i], seg=20, tseg=4, scale=(1, 0.8, 1)))
    o.append(K.sphere(0.15, (0, 0, 0.64), (0.85, 1.0, 1.15), G, 14, 10))
    o.append(K.box((0.04, 0.06, 0.1), (0, -0.14, 0.6), color=G))
    for s in (-1, 1):
        o.append(K.box((0.07, 0.03, 0.025), (0.06 * s, -0.12, 0.7), color=B))
    o.append(K.box((0.1, 0.025, 0.025), (0, -0.12, 0.54), color=C))
    o.append(K.lathe([(0.16, 0.75), (0.2, 0.9), (0.2, 1.05), (0.16, 1.18), (0.12, 1.2)], [L], 14, (0, 0.02, 0), (1, 1.1, 1)))
    o.append(K.box((0.36, 0.28, 0.04), (0, 0.02, 1.2), color=G, bevel=0.01))
    o.append(K.torus(0.17, 0.025, (0, 0.02, 0.8), color=G, seg=14, tseg=4, scale=(1, 1.1, 1)))
    o.append(K.torus(0.19, 0.022, (0, 0.02, 1.0), color=G, seg=14, tseg=4, scale=(1, 1.1, 1)))
    o.append(K.gem((0, -0.12, 0.85), 0.045, C))
    return o


# 020 pschent : double couronne, blanche (or clair) emboîtée dans la rouge (cornaline), uræus.
def pschent():
    o = [K.lathe([(0.0, 0), (0.3, 0), (0.34, 0.1), (0.3, 0.3), (0.24, 0.34)], [L, C, C], 18)]
    o.append(K.box((0.24, 0.1, 0.42), (0, 0.22, 0.52), color=C, bevel=0.015))
    o.append(K.box((0.07, 0.07, 0.25), (0.0, 0.3, 0.9), (0.4, 0, 0), C))
    o.append(K.lathe([(0.2, 0.3), (0.22, 0.46), (0.2, 0.7), (0.15, 0.9), (0.1, 1.0), (0.0, 1.06)], [G, G, L, G], 14))
    o.append(K.sphere(0.07, (0, -0.02, 1.08), color=G, seg=10, rings=6))
    o.append(K.torus(0.215, 0.025, (0, 0, 0.46), color=L, seg=18, tseg=4))
    o.append(K.torus(0.195, 0.025, (0, 0, 0.66), color=L, seg=18, tseg=4))
    o.append(K.box((0.07, 0.08, 0.16), (0, -0.3, 0.38), (-0.25, 0, 0), G))
    o.append(K.sphere(0.06, (0, -0.33, 0.48), (1, 0.8, 1), G, 8, 6))
    o.append(K.gem((0, -0.28, 0.2), 0.05, T))
    return o


# 021 barque solaire : coque en croissant or, étrave et poupe lapis, naos central, disque solaire.
def barque():
    hull = [(0.0, 0.04), (0.2, 0.06), (0.34, 0.18), (0.3, 0.3), (0.2, 0.3)]
    o = [K.lathe(hull, [G, G, L, G], 14, (0, 0, 0), (1.9, 0.62, 1))]
    o.append(K.box((0.7, 0.2, 0.06), (0, 0, 0.3), color=G, bevel=0.01))
    for s in (-1, 1):
        o.append(K.box((0.12, 0.2, 0.52), (0.62 * s, 0, 0.45), (0, 0.45 * s, 0), L, 0.02))
        o.append(K.sphere(0.1, (0.72 * s, 0, 0.7), color=G, seg=10, rings=7))
        o.append(K.gem((0.62 * s, -0.1, 0.4), 0.045, C))
    o.append(K.box((0.3, 0.2, 0.3), (0, 0, 0.48), color=L, bevel=0.015))
    o.append(K.box((0.34, 0.24, 0.05), (0, 0, 0.66), color=G, bevel=0.01))
    o.append(K.cyl(0.13, 0.04, (0, 0, 0.7), color=C, seg=14))
    o.append(K.sphere(0.1, (0, 0, 0.8), color=G, seg=12, rings=8))
    for s in (-1, 1):
        o.append(K.box((0.025, 0.6, 0.025), (0.14 * s, 0.0, 0.34), color=B))
        o.append(K.bar((0.35 * s, 0.3, 0.3), (0.5 * s, 0.5, 0.18), 0.04, G))
    o += K.radial(8, lambda a: K.bar((0.15 * cos(a), -0.09, 0.8 + 0.15 * sin(a)), (0.21 * cos(a), -0.09, 0.8 + 0.21 * sin(a)), 0.025, G))
    return o


# 022 œil de Rê : disque solaire entouré de rayons, œil lapis/noir au centre, uræus flanquants.
def oeil_ra():
    o = [K.cyl(0.42, 0.1, (0, 0, 0.55), (pi / 2, 0, 0), G, 24)]
    o.append(K.cyl(0.3, 0.12, (0, 0, 0.55), (pi / 2, 0, 0), C, 24))
    o.append(K.sphere(0.2, (0, -0.06, 0.55), (1, 0.4, 0.75), L, 16, 10))
    o.append(K.sphere(0.09, (0, -0.1, 0.55), (1, 0.4, 1), B, 10, 7))
    o.append(K.box((0.42, 0.05, 0.03), (0, -0.07, 0.69), color=B))
    o.append(K.bar((0.1, -0.08, 0.45), (0.14, -0.08, 0.34), 0.04, B))
    o += K.radial(
        16,
        lambda a: K.box((0.07, 0.06, 0.16), (0.52 * cos(a), 0, 0.55 + 0.52 * sin(a)), (0, -a + pi / 2, 0), G if int(a * 16 / (2 * pi) + 0.5) % 2 == 0 else L, 0.008),
    )
    for s in (-1, 1):
        o.append(K.box((0.12, 0.1, 0.5), (0.18 * s, 0, 0.25), color=L, bevel=0.01))
        o.append(K.sphere(0.07, (0.18 * s, -0.02, 0.5), (1, 0.8, 1), G, 8, 6))
    o.append(K.box((0.62, 0.22, 0.08), (0, 0, 0.04), color=G, bevel=0.015))
    o.append(K.gem((0, -0.07, 0.99), 0.05, T))
    return o


# 023 plume de Maât : grande plume découpée en facettes triangulaires, tige, base en gradin.
def plume_maat():
    o = [K.box((0.4, 0.3, 0.06), (0, 0, 0.03), color=G, bevel=0.012), K.box((0.28, 0.2, 0.06), (0, 0, 0.09), color=L, bevel=0.01)]
    o.append(K.bar((0, 0, 0.12), (0, 0, 1.05), 0.05, G))
    for k in range(9):
        z = 0.3 + k * 0.085
        w = 0.28 - abs(k - 3.5) * 0.028
        for s in (-1, 1):
            o.append(K.box((w, 0.04, 0.09), (s * (w / 2 + 0.02), 0, z), (0, s * 0.3, s * 0.0), G if k % 2 == 0 else L, 0.006))
    o.append(K.sphere(0.05, (0, 0, 1.08), color=C, seg=8, rings=5))
    o.append(K.gem((0, -0.06, 0.18), 0.05, T))
    return o


# 024 Livre de Thot : grand codex fermé, ibis stylisé en relief, fermoirs, tranche lapis.
def livre_thot():
    o = [K.box((0.74, 0.3, 0.92), (0, 0, 0.46), color=L, bevel=0.025)]
    o.append(K.box((0.78, 0.34, 0.07), (0, 0, 0.035), color=G, bevel=0.012))
    o.append(K.box((0.78, 0.34, 0.07), (0, 0, 0.885), color=G, bevel=0.012))
    o.append(K.box((0.1, 0.34, 0.92), (-0.34, 0, 0.46), color=G, bevel=0.012))
    o.append(K.box((0.56, 0.02, 0.78), (0.03, -0.155, 0.46), color=G, bevel=0.01))
    o.append(K.box((0.46, 0.025, 0.68), (0.03, -0.165, 0.46), color=L))
    o.append(K.sphere(0.08, (0.03, -0.18, 0.62), (1, 0.4, 1.2), G, 10, 7))
    o.append(K.box((0.05, 0.05, 0.2), (0.03, -0.18, 0.46), (0.25, 0, 0), color=G))
    o.append(K.box((0.18, 0.04, 0.025), (0.03, -0.19, 0.34), color=G))
    o.append(K.gem((0.03, -0.2, 0.74), 0.05, C))
    for z in (0.2, 0.72):
        o.append(K.box((0.1, 0.02, 0.06), (0.4, -0.15, z), color=G))
        o.append(K.sphere(0.03, (0.4, -0.17, z), color=C, seg=6, rings=4))
    for z in (0.18, 0.74):
        o.append(K.box((0.06, 0.02, 0.22), (-0.22, -0.16, z), color=T))
    return o


# --- Ornements supplémentaires (atteindre la richesse visée par le guide sans changer les silhouettes) ---------------------------------------------------------------------------
def ring_gems(radius, z, n, size=0.03, color=C, sides=6, flat_y=1.0):
    """Rangée de gemmes en losange autour de l'axe Z."""
    return K.radial(n, lambda a: K.gem((radius * cos(a), radius * flat_y * sin(a), z), size, color, (0, 0, a), sides))


def ribs(radius, z0, z1, n, color=G, t=0.022):
    """Nervures verticales autour de l'axe Z."""
    return K.radial(n, lambda a: K.box((t, t, z1 - z0), (radius * cos(a), radius * sin(a), (z0 + z1) / 2), (0, 0, a), color))


def row_gems(x0, x1, y, z, n, size=0.03, colors=(C, T, L), sides=6):
    out = []
    for i in range(n):
        x = x0 + (x1 - x0) * i / max(1, n - 1)
        out.append(K.gem((x, y, z), size, colors[i % len(colors)], (0, 0, 0), sides))
    return out


EXTRA = {
    "djed": lambda: ribs(0.128, 0.2, 0.66, 12) + ring_gems(0.16, 0.3, 12, 0.03, C) + ring_gems(0.16, 0.5, 12, 0.03, T) + ring_gems(0.17, 0.2, 12, 0.025, L),
    "livre_morts": lambda: row_gems(-0.36, 0.36, -0.17, 0.39, 12) + row_gems(-0.36, 0.36, -0.17, 0.05, 12),
    "tyet": lambda: [K.gem((0, -0.07, 0.1 + i * 0.07), 0.028, [C, T, L][i % 3], (0, 0, 0), 6) for i in range(6)]
    + K.radial(14, lambda a: K.gem((0.16 * cos(a), -0.07, 0.75 + 0.16 * sin(a)), 0.022, T, (0, 0, 0), 6)),
    "rosette": lambda: row_gems(-0.2, 0.2, -0.1, 0.18, 8, 0.025, (G, C, T)) + [K.sphere(0.05, (0.2 * s, -0.1, 0.9), color=C, seg=8, rings=6) for s in (-1, 1)]
    + [K.box((0.5, 0.2, 0.025), (0, 0, 0.1 + 0.2 * k), color=G, bevel=0.01) for k in range(3)],
    "palette": lambda: row_gems(-0.4, 0.4, -0.16, 0.06, 12) + row_gems(-0.4, 0.4, 0.16, 0.06, 12) + [K.sphere(0.04, (-0.45 + 0.09 * k, 0.0, 0.13), color=[C, T, L][k % 3], seg=8, rings=6) for k in range(10)],
    "ouas": lambda: ribs(0.075, 0.12, 0.84, 10, G, 0.02) + ring_gems(0.09, 0.4, 10, 0.03, C) + ring_gems(0.09, 0.75, 10, 0.03, T),
    "crochet_fleau": lambda: [K.sphere(0.035, (-0.14 + s * 1.2 * 1, 0, 0.5 - 0.06 * k), color=[L, T, G][k % 3], seg=8, rings=6) for s in (-0.13, -0.04, 0.05) for k in range(3)]
    + [K.gem((0.0 + 0.07 * k, 0, 0.1 + 0.28 * k), 0.04, C, (0, 0, 0), 6) for k in range(4)],
    "anubis": lambda: ring_gems(0.2, 0.62, 12, 0.03, C, 6, 0.8) + row_gems(-0.12, 0.12, -0.15, 0.64, 5, 0.03, (T,)) + [K.sphere(0.04, (0.12 * s, -0.2, 0.9), color=G, seg=8, rings=6) for s in (-1, 1)]
    + [K.box((0.32, 0.5, 0.05), (0, 0.05, 0.02), color=L, bevel=0.01), K.box((0.3, 0.12, 0.2), (0, 0.32, 0.55), (0.3, 0, 0), B, 0.02)],
    "livre_thot": lambda: row_gems(-0.3, 0.34, -0.17, 0.12, 9) + row_gems(-0.3, 0.34, -0.17, 0.8, 9)
    + [K.box((0.72, 0.012, 0.012), (0, -0.152, 0.2 + 0.1 * k), color=G) for k in range(6)],
    "sarcophage": lambda: row_gems(-0.4, 0.4, -0.27, 0.12, 9, 0.03, (C, T)) + row_gems(-0.4, 0.4, 0.27, 0.12, 9, 0.03, (C, T))
    + [K.sphere(0.045, (0.0, -0.1 + 0.18 * k, 0.55), (1, 1, 0.7), [T, C, L][k % 3], 8, 6) for k in range(5)]
    + [K.box((0.1, 0.1, 0.5), (0.25 * s, 0.0, 0.06), color=G, bevel=0.01) for s in (-1, 1)],
}


BATCH = [
    ("scarabee", scarabee),
    ("ankh", ankh),
    ("ouchebti", ouchebti),
    ("djed", djed),
    ("palette", palette_scribe),
    ("oudjat", oudjat),
    ("canope", canope),
    ("tyet", tyet),
    ("sistre", sistre),
    ("livre_morts", livre_morts),
    ("rosette", rosette),
    ("anubis", anubis),
    ("cartouche", cartouche),
    ("ouas", ouas),
    ("crochet_fleau", crochet_fleau),
    ("pectoral", pectoral),
    ("masque_tout", masque_tout),
    ("sarcophage", sarcophage),
    ("nefertiti", nefertiti),
    ("pschent", pschent),
    ("barque", barque),
    ("oeil_ra", oeil_ra),
    ("plume_maat", plume_maat),
    ("livre_thot", livre_thot),
]
# Identifiant du jeu (Config/Relics) de chaque modèle, dans le même ordre.
GAME_IDS = [
    "egypt_scarab", "egypt_ankh", "egypt_ushabti", "egypt_djed", "egypt_palette", "egypt_oudjat", "egypt_canopic", "egypt_tyet", "egypt_sistrum", "egypt_book_dead", "egypt_rosetta",
    "egypt_anubis_statue", "egypt_cartouche", "egypt_was", "egypt_crook_flail", "egypt_pectoral", "egypt_mask_tut", "egypt_sarcophagus", "egypt_nefertiti", "egypt_pschent",
    "egypt_barque", "egypt_eye_ra", "egypt_feather_maat", "egypt_book_thoth",
]


def with_extra(short, fn):
    extra = EXTRA.get(short)
    if extra is None:
        return fn
    return lambda: K.flat([fn(), extra()])


BATCH = [(short, with_extra(short, fn)) for short, fn in BATCH]


def model_name(index, short):
    return f"REL_EGY_{index:03d}_{short}"


def build_all(only=None, export=True, layout=False):
    import bpy

    K.reset()
    report = {}
    objs = []
    for i, (short, fn) in enumerate(BATCH, start=1):
        if only and short not in only:
            continue
        before = set(bpy.data.objects)
        parts = K.flat(fn())
        ob = K.join(parts, "tmp")
        name = model_name(i, short)
        report[name] = K.finish(ob, name, "EGY", export=export)
        objs.append(ob)
    if layout:
        for n, ob in enumerate(objs):
            ob.location = ((n % 8) * 1.5, -(n // 8) * 1.5, 0)
    return report, objs


def run(only=None):
    K.write_atlas("EGY")
    report, objs = build_all(only, True, True)
    if not only:
        K.export_combined("EGY", objs)
    return report
