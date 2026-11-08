"""Reliques du monde CLASSIQUE (« or et bordeaux ») : modélisation Blender selon STYLE_GUIDE.md. Bordeaux, vert sombre et ivoire DOMINENT ; l'or n'est qu'un accent (filets, ornements). Velours bordeaux
pour les socles et coussins. Les tableaux ne sont PAS générés : trois cadres réutilisables (rectangulaire, ovale, orné) + une toile plane par cadre (UV 0-1) qui reçoit la peinture en texture 2D.

Lancement depuis le serveur MCP de Blender :
    exec(open(r"D:\\dev\\RelicRush\\tools\\blender\\relics_cla.py", encoding="utf-8").read())
    print(run())
Numérotation = ordre de Config/Relics (Aile Classique) ; les cadres et toiles suivent (033 et plus).
"""
import importlib
import sys

sys.path.append(r"D:\dev\RelicRush\tools\blender")
import relic_kit2 as K

importlib.reload(K)
from math import cos, pi, sin, sqrt

K.use_world("CLA")

BU, BL, GR, IV, G, BR = "burgundy", "burg_l", "green", "ivory", "gold", "brown"


def velvet_base(w, d, h=0.12, color=BU, trim=True):
    """Socle de velours bordeaux (ou vert) avec un FILET d'or fin sur le pourtour du dessus (jamais une plaque d'or)."""
    o = [K.box((w, d, h), (0, 0, h / 2), color=color, bevel=0.02)]
    if trim:
        t, z = 0.022, h + 0.004
        o.append(K.box((w + 0.01, t, t), (0, d / 2 - t / 2, z), color=G))
        o.append(K.box((w + 0.01, t, t), (0, -d / 2 + t / 2, z), color=G))
        o.append(K.box((t, d - 2 * t, t), (w / 2 - t / 2, 0, z), color=G))
        o.append(K.box((t, d - 2 * t, t), (-w / 2 + t / 2, 0, z), color=G))
    return o


def diamonds(points, size=0.03, color=G):
    return [K.gem(p, size, color, (0, 0, 0), 4) for p in points]


def ring_gems(radius, z, n, size=0.025, color=G, sides=4):
    return K.radial(n, lambda a: K.gem((radius * cos(a), radius * sin(a), z), size, color, (0, 0, a), sides))


# 001 palette de peintre : bois brun, touches bordeaux/vert/ivoire, posée sur un coussin de velours.
def palette_peintre():
    o = velvet_base(0.9, 0.55, 0.12, BU)
    o.append(K.sphere(0.45, (0, 0, 0.17), (1, 0.62, 0.1), BR, 20, 8))
    o.append(K.sphere(0.07, (-0.28, -0.08, 0.17), (1, 1, 0.3), BU, 10, 6))
    for i, (x, y, c) in enumerate(((0.12, -0.2, BU), (0.3, -0.05, GR), (0.28, 0.14, IV), (0.06, 0.2, BL), (-0.12, 0.2, GR), (-0.1, -0.2, IV))):
        o.append(K.sphere(0.065, (x, y, 0.2), (1, 1, 0.45), c, 10, 6))
    o.append(K.bar((0.2, 0.0, 0.2), (0.55, 0.0, 0.52), 0.035, BR))
    o.append(K.cyl(0.03, 0.07, (0.58, 0.0, 0.56), (0, 0.5, 0), G, 8))
    o.append(K.cyl(0.02, 0.14, (0.62, 0.0, 0.63), (0, 0.5, 0), BU, 8, 0.005))
    o += diamonds([(0.4, -0.2, 0.2), (-0.4, 0.2, 0.2)], 0.03)
    return o


# 002 chevalet : trépied en bois, toile ivoire cadrée de bordeaux, filets d'or.
def chevalet():
    o = [K.bar((-0.3, 0, 0), (-0.06, 0, 1.0), 0.06, BR, 0.01), K.bar((0.3, 0, 0), (0.06, 0, 1.0), 0.06, BR, 0.01), K.bar((0, 0.4, 0), (0, 0.05, 0.95), 0.06, BR, 0.01)]
    o.append(K.box((0.62, 0.05, 0.06), (0, -0.02, 0.28), color=BR, bevel=0.01))
    o.append(K.box((0.56, 0.04, 0.5), (0, -0.06, 0.64), color=IV, bevel=0.01))
    for s in (-1, 1):
        o.append(K.box((0.045, 0.05, 0.56), (0.3 * s, -0.07, 0.64), color=BU, bevel=0.008))
    for z in (0.37, 0.91):
        o.append(K.box((0.64, 0.05, 0.045), (0, -0.07, z), color=BU, bevel=0.008))
    o.append(K.box((0.4, 0.06, 0.05), (0, -0.01, 1.0), color=BR, bevel=0.01))
    o.append(K.box((0.52, 0.01, 0.01), (0, -0.095, 0.39), color=G))
    o.append(K.box((0.52, 0.01, 0.01), (0, -0.095, 0.89), color=G))
    o += diamonds([(0, -0.1, 0.38), (0, -0.1, 0.9), (-0.3, -0.1, 0.64), (0.3, -0.1, 0.64)], 0.03)
    # un paysage stylisé sur la toile
    o.append(K.sphere(0.07, (0.12, -0.085, 0.76), (1, 0.3, 1), G, 8, 6))
    o.append(K.box((0.36, 0.012, 0.1), (0, -0.088, 0.5), color=GR))
    o.append(K.cyl(0.2, 0.012, (-0.05, -0.088, 0.58), (pi / 2, 0, 0), GR, 3, 0.0))
    return o


# 003 buste de plâtre : drapé ivoire, tête à boucles, laurier, sur socle de velours bordeaux.
def buste_platre():
    o = velvet_base(0.62, 0.5, 0.14)
    o.append(K.lathe([(0.0, 0.14), (0.3, 0.14), (0.32, 0.2), (0.28, 0.36), (0.18, 0.46), (0.12, 0.54), (0.1, 0.6)], [IV], 18, (0, 0, 0), (1, 0.8, 1)))
    o.append(K.sphere(0.17, (0, 0, 0.78), (0.85, 0.95, 1.15), IV, 16, 11))
    o.append(K.box((0.04, 0.07, 0.1), (0, -0.14, 0.75), color=IV))
    for s in (-1, 1):
        o.append(K.box((0.06, 0.03, 0.025), (0.06 * s, -0.13, 0.82), color=BR))
    o += K.arc((0, 0, 0.9), 0.17, 0.05 * pi, 0.95 * pi, 0.025, 14, G, "xy")
    o += [K.sphere(0.04, (0.16 * cos(a), 0.13 * sin(a), 0.93), (1, 1, 0.8), IV, 8, 6) for a in (0.2, 1.0, 1.8, 2.6, 3.3, 4.2, 5.0, 5.9)]
    o.append(K.box((0.3, 0.04, 0.05), (0, -0.2, 0.34), color=BU))
    o += diamonds([(0, -0.22, 0.34)], 0.035)
    return o


# 004 masque grec : visage ivoire souriant, sur coussin de velours vert, rubans bordeaux.
def masque_grec():
    o = velvet_base(0.6, 0.45, 0.12, GR)
    o.append(K.sphere(0.34, (0, 0, 0.55), (1, 0.4, 1.2), IV, 20, 14))
    for s in (-1, 1):
        o.append(K.box((0.14, 0.05, 0.09), (0.14 * s, -0.12, 0.64), color=BR, bevel=0.01))
        o.append(K.box((0.15, 0.04, 0.03), (0.14 * s, -0.12, 0.74), (0, 0, 0.2 * s), BR))
        o.append(K.sphere(0.04, (0.2 * s, -0.1, 0.5), color=BL, seg=8, rings=6))
        o.append(K.box((0.1, 0.1, 0.12), (0.34 * s, 0.02, 0.5), (0, 0, 0.25 * s), BU, 0.01))
    o.append(K.box((0.06, 0.08, 0.2), (0, -0.14, 0.56), color=IV, bevel=0.01))
    o.append(K.box((0.22, 0.06, 0.07), (0, -0.12, 0.38), color=BR, bevel=0.01))
    o.append(K.box((0.16, 0.03, 0.025), (0, -0.14, 0.38), color=BU))
    o += K.arc((0, 0.02, 0.8), 0.28, 0.1 * pi, 0.9 * pi, 0.03, 12, G, "xz")
    o += diamonds([(0, -0.2, 0.28), (0.24, -0.1, 0.8), (-0.24, -0.1, 0.8)], 0.03)
    return o


# 005 pinceau doré : manche de bois à bague d'or, poils bordeaux, dans un écrin de velours.
def pinceau_dore():
    o = velvet_base(0.9, 0.3, 0.14, BU)
    o.append(K.box((0.84, 0.24, 0.04), (0, 0, 0.16), color=BL, bevel=0.01))
    o.append(K.lathe([(0.0, 0.0), (0.03, 0.0), (0.05, 0.1), (0.05, 0.5), (0.035, 0.62)], [BR, BR, BR, BR], 10, (-0.3, 0, 0.19)))
    o.append(K.cyl(0.04, 0.1, (-0.28, 0, 0.88), (0, 0, 0), G, 10))
    o.append(K.lathe([(0.0, 0.0), (0.045, 0.04), (0.03, 0.2), (0.0, 0.3)], [BU], 10, (-0.28, 0, 0.93)))
    o.append(K.bar((0.1, 0.0, 0.2), (0.4, 0.0, 0.2), 0.03, BR))
    o.append(K.bar((0.1, 0.06, 0.2), (0.45, 0.06, 0.2), 0.025, GR))
    o += ring_gems(0.06, 0.24, 6, 0.02)
    o += diamonds([(0.35, -0.12, 0.2), (-0.4, -0.12, 0.2)], 0.03)
    return o


# 006 fusain : trois bâtons noirs-bruns dans un étui de velours vert.
def fusain():
    o = velvet_base(0.6, 0.4, 0.1, GR)
    for i, (x, y, tilt, h) in enumerate(((0, 0, 0.0, 0.7), (0.1, 0.07, 0.18, 0.62), (-0.1, -0.06, -0.16, 0.66))):
        o.append(K.box((0.07, 0.07, h), (x, y, 0.1 + h / 2), (tilt, tilt * 0.6, 0.3 * i), BR, 0.012))
        o.append(K.cyl(0.04, 0.05, (x + tilt * h * 0.5, y + tilt * 0.3 * h, 0.12 + h), (0, 0, 0), G, 8))
    o.append(K.box((0.52, 0.04, 0.14), (0, -0.2, 0.17), color=BU, bevel=0.01))
    o += diamonds([(0, -0.23, 0.17), (0.2, -0.23, 0.17), (-0.2, -0.23, 0.17)], 0.025)
    o.append(K.torus(0.1, 0.02, (0, 0.0, 0.22), color=BU, seg=14, tseg=4))
    return o


# 007 carnet de croquis : couverture cuir bordeaux, tranche ivoire, anneaux d'or, ruban vert.
def carnet():
    o = [K.box((0.7, 0.14, 0.9), (0, 0, 0.45), color=BU, bevel=0.025)]
    o.append(K.box((0.62, 0.15, 0.8), (0.02, 0, 0.45), color=IV, bevel=0.01))
    o.append(K.box((0.66, 0.02, 0.84), (0.0, -0.075, 0.45), color=BU, bevel=0.012))
    o.append(K.box((0.54, 0.024, 0.68), (0.0, -0.08, 0.45), color=BL, bevel=0.008))
    o.append(K.box((0.46, 0.012, 0.012), (0, -0.095, 0.15), color=G))
    o.append(K.box((0.46, 0.012, 0.012), (0, -0.095, 0.75), color=G))
    o.append(K.box((0.06, 0.03, 0.9), (-0.33, 0, 0.45), color=BR, bevel=0.01))
    for i in range(7):
        o.append(K.torus(0.05, 0.012, (-0.34, 0.0, 0.1 + i * 0.12), (0, pi / 2, 0), G, 10, 4))
    o.append(K.box((0.05, 0.016, 0.5), (0.18, -0.09, 0.3), color=GR))
    o += diamonds([(0, -0.1, 0.45), (0.24, -0.1, 0.62), (-0.2, -0.1, 0.62)], 0.04)
    o.append(K.sphere(0.12, (0.0, -0.095, 0.45), (1, 0.15, 1), G, 12, 8))
    return o


# 008 amphore : panse de marbre ivoire, bandes bordeaux et vertes, anses, lèvre dorée.
def amphore():
    prof = [(0, 0), (0.16, 0), (0.2, 0.04), (0.34, 0.3), (0.38, 0.46), (0.3, 0.66), (0.16, 0.8), (0.13, 0.9), (0.2, 0.96), (0.2, 1.0)]
    o = [K.lathe(prof, [IV, BU, IV, GR, IV, BU, IV, IV, G], 20)]
    o.append(K.torus(0.19, 0.022, (0, 0, 1.0), color=G, seg=20, tseg=5))
    for s in (-1, 1):
        o += K.arc((0.27 * s, 0, 0.78), 0.14, (0.5 if s < 0 else -0.5) * pi, (1.5 if s < 0 else 0.5) * pi, 0.045, 10, IV)
    o.append(K.torus(0.36, 0.02, (0, 0, 0.36), color=G, seg=20, tseg=4))
    o += ring_gems(0.365, 0.52, 10, 0.03, G)
    o += ring_gems(0.35, 0.24, 8, 0.025, BU)
    return o


def figure_torso(z0, w=0.3, h=0.42, d=0.2, color=IV):
    return K.box((w, d, h), (0, 0, z0 + h / 2), color=color, bevel=0.03)


def limb(a, b, t=0.09, color=IV):
    return [K.bar(a, b, t, color, 0.02), K.sphere(t * 0.7, b, color=color, seg=8, rings=6)]


# 023 le Penseur : homme assis sur un rocher, coude sur le genou, menton sur la main (marbre ivoire sur velours vert).
def penseur():
    o = velvet_base(0.7, 0.6, 0.12, GR)
    o.append(K.box((0.46, 0.4, 0.34), (0, 0.04, 0.29), color=IV, bevel=0.05))
    o.append(K.box((0.34, 0.26, 0.32), (0.0, 0.0, 0.62), (0.35, 0, 0), IV, 0.04))
    o.append(K.sphere(0.12, (-0.02, -0.12, 0.88), (1, 1, 1.1), IV, 12, 9))
    o += limb((-0.14, 0.05, 0.5), (-0.2, -0.26, 0.44)) + limb((-0.2, -0.26, 0.44), (-0.2, -0.3, 0.16))
    o += limb((0.14, 0.05, 0.5), (0.2, -0.26, 0.44)) + limb((0.2, -0.26, 0.44), (0.2, -0.3, 0.16))
    o += limb((0.2, -0.04, 0.7), (0.22, -0.24, 0.56), 0.075) + limb((0.22, -0.24, 0.56), (0.02, -0.14, 0.78), 0.065)
    o += limb((-0.2, -0.04, 0.68), (-0.24, -0.1, 0.5), 0.07)
    o += diamonds([(0.34, -0.3, 0.06), (-0.34, -0.3, 0.06)], 0.03)
    return o


# 024 Vénus de Milo : drapé qui tombe aux hanches, torse nu, bras coupés, sur colonne de velours.
def venus_milo():
    o = velvet_base(0.5, 0.5, 0.14, BU)
    o.append(K.lathe([(0.0, 0.14), (0.2, 0.14), (0.24, 0.3), (0.22, 0.5), (0.18, 0.62), (0.2, 0.7)], [IV, IV, IV, IV, BU], 18))
    o.append(K.lathe([(0.2, 0.7), (0.16, 0.8), (0.14, 0.95), (0.12, 1.05), (0.08, 1.12)], [IV], 14))
    o.append(K.sphere(0.1, (0, 0, 1.2), (0.9, 0.95, 1.15), IV, 12, 9))
    o.append(K.sphere(0.07, (0, 0.05, 1.28), (1, 1, 0.7), IV, 8, 6))
    o.append(K.bar((0.14, 0, 1.05), (0.2, -0.04, 0.88), 0.07, IV, 0.015))
    o.append(K.bar((-0.14, 0, 1.05), (-0.18, -0.02, 0.96), 0.07, IV, 0.015))
    for i in range(5):
        o.append(K.box((0.34, 0.012, 0.014), (0, -0.21, 0.28 + i * 0.09), (0, 0, 0.0), BU))
    o += K.arc((0, 0.0, 0.7), 0.2, 1.1 * pi, 1.9 * pi, 0.03, 10, G, "xy")
    o += diamonds([(0, -0.26, 0.2)], 0.035)
    return o


# 025 Victoire de Samothrace : proue de marbre, silhouette drapée sans tête, grandes ailes en facettes.
def victoire_samothrace():
    o = [K.box((0.9, 0.4, 0.2), (0, 0.05, 0.1), color=BU, bevel=0.03)]
    o.append(K.box((0.4, 0.46, 0.2), (0.3, 0.04, 0.1), color=BU, bevel=0.03))
    o.append(K.box((0.92, 0.02, 0.02), (0, -0.16, 0.19), color=G))
    o.append(K.lathe([(0.0, 0.2), (0.16, 0.2), (0.24, 0.36), (0.2, 0.56), (0.15, 0.74)], [IV], 14, (0, 0, 0), (1, 0.8, 1)))
    o.append(K.box((0.28, 0.16, 0.26), (0, 0.0, 0.84), (0.2, 0, 0), IV, 0.03))
    o.append(K.sphere(0.09, (0.0, -0.02, 1.06), color=IV, seg=10, rings=7))
    for s in (-1, 1):
        for k, (dx, dz, w, ang) in enumerate(((0.26, 0.0, 0.26, 0.5), (0.4, 0.2, 0.26, 0.7), (0.5, 0.42, 0.22, 0.9), (0.54, 0.62, 0.18, 1.1))):
            o.append(K.box((w, 0.035, 0.34), (dx * s, 0.1, 0.9 + dz * 0.5), (0, 0.3 * s, ang * s * 0.4), IV, 0.008))
            o.append(K.box((w * 0.8, 0.012, 0.025), (dx * s, 0.082, 0.9 + dz * 0.5), (0, 0.3 * s, ang * s * 0.4), BU))
    o.append(K.bar((0.1, -0.08, 0.7), (0.34, -0.14, 0.62), 0.07, IV, 0.012))
    o += diamonds([(0.62, -0.16, 0.1), (-0.62, -0.16, 0.1), (0, -0.2, 0.1)], 0.04)
    return o


# 026 Discobole : athlète tordu, disque levé en arrière, sur velours vert.
def discobole():
    o = velvet_base(0.8, 0.46, 0.12, GR)
    o += limb((-0.12, 0.02, 0.12), (-0.18, -0.12, 0.4), 0.1) + limb((-0.18, -0.12, 0.4), (-0.12, -0.18, 0.2), 0.09)
    o += limb((0.16, 0.06, 0.12), (0.2, 0.2, 0.42), 0.09)
    o.append(K.box((0.28, 0.2, 0.34), (-0.04, 0.0, 0.62), (0.5, 0.2, 0.3), IV, 0.03))
    o.append(K.sphere(0.1, (-0.22, -0.14, 0.8), (1, 1, 1.1), IV, 12, 9))
    o += limb((0.06, 0.0, 0.76), (0.3, 0.14, 1.0), 0.07) + limb((0.3, 0.14, 1.0), (0.36, 0.16, 1.1), 0.06)
    o.append(K.cyl(0.17, 0.035, (0.4, 0.16, 1.16), (pi / 2, 0, 0.3), BU, 18))
    o.append(K.torus(0.17, 0.014, (0.4, 0.16, 1.16), (pi / 2, 0, 0.3), G, 18, 4))
    o += limb((-0.1, -0.04, 0.74), (-0.3, -0.12, 0.54), 0.065)
    o += diamonds([(0.34, -0.22, 0.06), (-0.34, -0.22, 0.06)], 0.03)
    return o


# 027 David : contrapposto, fronde sur l'épaule, pose détendue (marbre ivoire sur velours bordeaux).
def david():
    o = velvet_base(0.5, 0.5, 0.12, BU)
    o += limb((-0.08, 0, 0.12), (-0.08, 0, 0.56), 0.1) + limb((0.1, 0, 0.12), (0.13, 0.05, 0.52), 0.1)
    o.append(K.box((0.3, 0.17, 0.44), (0, 0, 0.78), (0, 0, 0.06), IV, 0.035))
    o.append(K.box((0.34, 0.18, 0.1), (0, 0, 0.58), (0, 0, -0.06), IV, 0.03))
    o.append(K.sphere(0.11, (0, 0, 1.12), (0.95, 1, 1.15), IV, 14, 10))
    o += [K.sphere(0.045, (0.07 * cos(a), 0.06 * sin(a) + 0.02, 1.2), color=IV, seg=8, rings=5) for a in (0.3, 1.5, 2.7, 3.9, 5.1)]
    o += limb((0.17, 0, 0.98), (0.2, 0.03, 0.72), 0.065) + limb((0.2, 0.03, 0.72), (0.19, -0.02, 0.56), 0.055)
    o += limb((-0.17, 0, 0.98), (-0.14, -0.1, 1.12), 0.06) + limb((-0.14, -0.1, 1.12), (-0.06, -0.02, 1.02), 0.05)
    o.append(K.bar((-0.12, 0.08, 1.02), (0.12, 0.08, 0.78), 0.02, BU))
    o += diamonds([(0, -0.28, 0.06), (0.2, -0.28, 0.06), (-0.2, -0.28, 0.06)], 0.03)
    return o


# 029 Pietà : Vierge assise drapée tenant le Christ allongé sur ses genoux (marbre ivoire, socle bordeaux).
def pieta():
    o = velvet_base(0.9, 0.7, 0.12, BU)
    o.append(K.lathe([(0.0, 0.12), (0.28, 0.12), (0.4, 0.24), (0.36, 0.5), (0.26, 0.68), (0.2, 0.78)], [IV, IV, IV, IV, IV], 16, (0, 0.05, 0)))
    o.append(K.box((0.34, 0.24, 0.3), (0, 0.06, 0.74), color=IV, bevel=0.04))
    o.append(K.sphere(0.115, (0, 0.04, 1.0), (0.95, 1, 1.15), IV, 12, 9))
    o.append(K.lathe([(0.1, 0.96), (0.14, 1.02), (0.13, 1.1), (0.0, 1.12)], [BU], 12, (0, 0.04, 0), (1.2, 1.2, 1)))
    o.append(K.box((0.78, 0.2, 0.14), (0.0, -0.22, 0.46), (0, 0, 0.12), IV, 0.04))
    o.append(K.sphere(0.1, (-0.44, -0.3, 0.52), (1, 1, 0.9), IV, 10, 8))
    o += limb((0.34, -0.24, 0.5), (0.5, -0.22, 0.28), 0.08)
    o += limb((-0.3, -0.2, 0.52), (-0.18, -0.12, 0.7), 0.06) + limb((0.2, 0.0, 0.72), (0.34, -0.2, 0.64), 0.06)
    o += K.arc((0, 0.04, 1.0), 0.2, 0.0, pi, 0.03, 10, G, "xz")
    o += diamonds([(0.4, -0.34, 0.06), (-0.4, -0.34, 0.06)], 0.035)
    return o


# --- Cadres de tableaux (le guide : 2-3 cadres réutilisables, la toile est une texture 2D séparée) --------------------------------------------------------------------------------
def cadre_rect():
    """Cadre rectangulaire : boiseries bordeaux, filet d'or intérieur, coins ornés, petit pied de dos. Ouverture centrée en (0, 0.65), 0,6 x 0,8."""
    w, h, z0 = 0.8, 1.0, 0.15
    zc = z0 + h / 2
    o = []
    for s in (-1, 1):
        o.append(K.box((0.1, 0.1, h), (s * (w / 2 - 0.05), 0, zc), color=BU, bevel=0.02))
        o.append(K.box((w, 0.1, 0.1), (0, 0, zc + s * (h / 2 - 0.05)), color=BU, bevel=0.02))
        o.append(K.box((0.02, 0.11, h - 0.2), (s * (w / 2 - 0.11), 0, zc), color=G))
        o.append(K.box((w - 0.2, 0.11, 0.02), (0, 0, zc + s * (h / 2 - 0.11)), color=G))
    for sx in (-1, 1):
        for sz in (-1, 1):
            o.append(K.sphere(0.06, (sx * (w / 2 - 0.05), -0.05, zc + sz * (h / 2 - 0.05)), (1, 0.6, 1), G, 8, 6))
    o.append(K.box((w + 0.1, 0.34, 0.1), (0, 0.08, 0.05), color=BU, bevel=0.02))
    o.append(K.bar((0, 0.2, 0.1), (0, 0.06, h * 0.8), 0.05, BR, 0.01))
    o += diamonds([(0, -0.07, z0 + h - 0.05), (0, -0.07, z0 + 0.05), (-(w / 2 - 0.05), -0.07, zc), ((w / 2 - 0.05), -0.07, zc)], 0.045)
    o += [K.box((0.12, 0.02, 0.03), (0.2 * k, -0.06, z0 + h - 0.05), color=G) for k in (-2, -1, 1, 2)]
    o += [K.box((0.12, 0.02, 0.03), (0.2 * k, -0.06, z0 + 0.05), color=G) for k in (-2, -1, 1, 2)]
    return o


def cadre_ovale():
    """Cadre ovale : anneau bordeaux à filet d'or et nœud d'or en haut."""
    o = [K.torus(0.42, 0.06, (0, 0, 0.62), (pi / 2, 0, 0), BU, 28, 6, (1, 1.0, 1.25))]
    o.append(K.torus(0.36, 0.018, (0, -0.02, 0.62), (pi / 2, 0, 0), G, 28, 4, (1, 1.0, 1.25)))
    o.append(K.torus(0.48, 0.016, (0, -0.02, 0.62), (pi / 2, 0, 0), G, 28, 4, (1, 1.0, 1.25)))
    o.append(K.box((0.62, 0.34, 0.1), (0, 0.08, 0.05), color=BU, bevel=0.02))
    o.append(K.bar((0, 0.2, 0.1), (0, 0.06, 0.9), 0.05, BR, 0.01))
    o.append(K.sphere(0.07, (0, -0.04, 1.2), (1, 0.7, 1), G, 10, 8))
    for s in (-1, 1):
        o.append(K.box((0.04, 0.03, 0.2), (0.06 * s, -0.03, 1.12), (0, 0, 0.5 * s), G))
    o += diamonds([(0, -0.08, 0.1 + 0.025), (0.42, -0.07, 0.62), (-0.42, -0.07, 0.62), (0, -0.07, 0.62 + 0.52)], 0.04)
    return o


def cadre_orne():
    """Cadre orné (œuvres rares) : double cadre vert et bordeaux, volutes d'or aux angles, fronton. Ouverture centrée en (0, 0.71), 0,56 x 0,76."""
    w, h, z0 = 0.9, 1.1, 0.16
    zc = z0 + h / 2
    o = []
    for s in (-1, 1):
        o.append(K.box((0.12, 0.12, h), (s * (w / 2 - 0.06), 0, zc), color=GR, bevel=0.025))
        o.append(K.box((0.06, 0.14, h - 0.24), (s * (w / 2 - 0.15), 0, zc), color=BU, bevel=0.012))
        o.append(K.box((w, 0.12, 0.12), (0, 0, zc + s * (h / 2 - 0.06)), color=GR, bevel=0.025))
        o.append(K.box((w - 0.3, 0.14, 0.06), (0, 0, zc + s * (h / 2 - 0.15)), color=BU, bevel=0.012))
        o.append(K.box((0.02, 0.13, h - 0.36), (s * (w / 2 - 0.19), 0, zc), color=G))
        o.append(K.box((w - 0.4, 0.13, 0.02), (0, 0, zc + s * (h / 2 - 0.19)), color=G))
    for sx in (-1, 1):
        for sz in (-1, 1):
            o += K.arc((sx * (w / 2 - 0.03), -0.07, zc + sz * (h / 2 - 0.03)), 0.09, 0, 1.6 * pi, 0.03, 8, G, "xz")
            o.append(K.sphere(0.045, (sx * (w / 2 - 0.03), -0.08, zc + sz * (h / 2 - 0.03)), color=G, seg=8, rings=6))
    o.append(K.box((0.4, 0.14, 0.1), (0, 0, z0 + h + 0.05), color=GR, bevel=0.025))
    o.append(K.box((0.2, 0.15, 0.08), (0, 0, z0 + h + 0.14), color=BU, bevel=0.02))
    o.append(K.sphere(0.07, (0, -0.07, z0 + h + 0.22), color=G, seg=10, rings=8))
    for k in range(5):
        o.append(K.sphere(0.035, (-0.28 + 0.14 * k, -0.08, z0 + 0.04), (1, 0.6, 1), G, 6, 5))
    o.append(K.box((w + 0.12, 0.38, 0.1), (0, 0.1, 0.05), color=BU, bevel=0.025))
    o.append(K.bar((0, 0.22, 0.1), (0, 0.06, h * 0.8), 0.05, BR, 0.01))
    o += diamonds([(0, -0.09, z0 + h - 0.06), (0, -0.09, z0 + 0.06), (w / 2 - 0.06, -0.09, zc), (-(w / 2 - 0.06), -0.09, zc)], 0.045)
    return o


BATCH = [
    (1, "palette_peintre", palette_peintre),
    (2, "chevalet", chevalet),
    (3, "buste_platre", buste_platre),
    (4, "masque_grec", masque_grec),
    (5, "pinceau_dore", pinceau_dore),
    (6, "fusain", fusain),
    (7, "carnet", carnet),
    (8, "amphore", amphore),
    (23, "penseur", penseur),
    (24, "venus_milo", venus_milo),
    (25, "victoire_samothrace", victoire_samothrace),
    (26, "discobole", discobole),
    (27, "david", david),
    (29, "pieta", pieta),
    (33, "cadre_rect", cadre_rect),
    (34, "cadre_ovale", cadre_ovale),
    (35, "cadre_orne", cadre_orne),
]
# Identifiant du jeu (Config/Relics) de chaque modèle d'objet ; les tableaux utilisent un cadre selon PAINTING_FRAME.
GAME_IDS = {
    "palette_peintre": "art_palette", "chevalet": "art_easel", "buste_platre": "art_plaster_bust", "masque_grec": "art_greek_mask", "pinceau_dore": "art_gold_brush",
    "fusain": "art_charcoal", "carnet": "art_sketchbook", "amphore": "art_amphora", "penseur": "art_thinker", "venus_milo": "art_venus_milo",
    "victoire_samothrace": "art_samothrace", "discobole": "art_discobolus", "david": "art_david", "pieta": "art_pieta",
}
# Cadre de chaque tableau : portraits = ovale ; œuvres Divines, Secrètes et Mythiques = orné ; les autres = rectangulaire.
PAINTING_FRAME = {
    "art_milkmaid": "cadre_rect", "art_sunflowers": "cadre_rect", "art_scream": "cadre_rect", "art_gleaners": "cadre_rect", "art_olympia": "cadre_rect",
    "art_great_wave": "cadre_rect", "art_birth_venus": "cadre_orne", "art_liberty": "cadre_rect", "art_water_lilies": "cadre_rect", "art_medusa_raft": "cadre_rect",
    "art_pearl_girl": "cadre_ovale", "art_kiss": "cadre_rect", "art_starry_night": "cadre_rect", "art_impression": "cadre_rect", "art_creation_adam": "cadre_orne",
    "art_last_supper": "cadre_orne", "art_vitruvian": "cadre_orne", "art_mona_lisa": "cadre_ovale",
}


# Toile de chaque cadre : (forme, centre x, centre z, largeur, hauteur) dans les coordonnées du cadre avant normalisation.
CANVAS = {
    "cadre_rect": ("rect", 0.0, 0.65, 0.6, 0.8),
    "cadre_ovale": ("ellipse", 0.0, 0.62, 0.74, 0.92),
    "cadre_orne": ("rect", 0.0, 0.71, 0.56, 0.76),
}


def model_name(index, short):
    return f"REL_CLA_{index:03d}_{short}"


def build_all(only=None, export=True, layout=False):
    K.reset()
    report = {}
    objs = []
    for index, short, fn in BATCH:
        if only and short not in only:
            continue
        parts = K.flat(fn())
        ob = K.join(parts, "tmp")
        name = model_name(index, short)
        report[name] = K.finish(ob, name, "CLA", export=export)
        objs.append(ob)
        if short in CANVAS:
            shape, cx, cz, cw, ch = CANVAS[short]
            norm = K.LAST_NORM
            canvas = K.make_canvas(shape, cx, cz, cw, ch)
            canvas_name = model_name(index + 3, "toile_" + short[len("cadre_") :])
            report[canvas_name] = K.finish(canvas, canvas_name, "CLA", export=export, norm=norm, keep_uv=True)
            objs.append(canvas)
    if layout:
        for n, ob in enumerate(objs):
            ob.location = ((n % 8) * 1.5, -(n // 8) * 1.5, 0)
    return report, objs


def run(only=None):
    K.write_atlas("CLA")
    report, objs = build_all(only, True, True)
    if not only:
        K.export_combined("CLA", objs)
    return report
