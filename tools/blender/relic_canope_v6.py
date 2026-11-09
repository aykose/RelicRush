"""Relic Rush - Vase canope (Imsety) v6 : CHUNKY ET ASSUMÉ. Peu de gros volumes, aplats francs, facettes visibles (ombrage plat), silhouette lisible de loin. ~800 triangles.
Skills : blender-lowpoly-style, blender-lpm-skill. Usage : exec(open(r"D:/dev/RelicRush/tools/blender/relic_canope_v6.py", encoding="utf-8").read()) dans le Blender live (scène « RelicTest »).
Avant = -Y, Z haut, 1 unité = 1 m, base au sol."""
import bpy, math, sys, importlib

sys.path.insert(0, r"D:/dev/RelicRush/.claude/skills/blender-lpm-skill/scripts")
import lpm, lpm_kit
importlib.reload(lpm); importlib.reload(lpm_kit)

sc = bpy.data.scenes.get("RelicTest") or bpy.data.scenes.new("RelicTest")
bpy.context.window.scene = sc
for old in [o for o in bpy.data.objects if o.name.startswith("Canope")]:
    bpy.data.objects.remove(old, do_unlink=True)

# 6 couleurs seulement (blocs de couleur francs)
PAL = [("cream", "#f0e2bf", 0.0, 0.8), ("gold", "#e9b53f", 0.0, 0.5), ("lapis", "#2748b8", 0.0, 0.5), ("turq", "#27b3a2", 0.0, 0.5),
       ("dark", "#1d1612", 0.0, 0.6), ("red", "#c23a2c", 0.0, 0.6), ("gold_dark", "#a8741f", 0.0, 0.6)]
P = lpm.Palette(PAL)
S = 12                                                 # facettes visibles : 12 côtés pour le corps

# ------------------------------------------------------------------------------------------------------------------ corps : un oeuf trapu
BODY = [(0.0, 0.0), (0.085, 0.0), (0.115, 0.03), (0.15, 0.12), (0.145, 0.2), (0.105, 0.27), (0.09, 0.3), (0.0, 0.3)]
body = lpm.lathe("body", BODY, segments=S, color=P["cream"])


def r_at(z):
    pts = BODY[1:-1]
    for (r0, z0), (r1, z1) in zip(pts, pts[1:]):
        if z0 <= z <= z1 and z1 > z0:
            return r0 + (r1 - r0) * (z - z0) / (z1 - z0)
    return pts[-1][0]


def band(name, z0, z1, color, grow=0.008):
    return lpm.prism(name, S, r_at(z0) + grow, z1 - z0, at=(0, 0, z0), color=color, radius_top=r_at(z1) + grow)


parts = [body,
         lpm.prism("foot", S, 0.11, 0.028, at=(0, 0, 0), color=P["gold"], radius_top=0.1),
         band("band_gold_low", 0.07, 0.095, P["gold"], 0.01),
         band("band_lapis", 0.105, 0.175, P["lapis"], 0.01),
         band("band_gold", 0.18, 0.2, P["gold"], 0.01)]
# un seul signe sur le devant : un gros oeil d'Horus (bloc blanc + pupille), lisible de loin
py = -(r_at(0.235) + 0.003)
parts.append(lpm.box("eye_plate", (0.085, 0.012, 0.062), at=(0, py, 0.208), color=P["gold"]))
parts.append(lpm.box("eye_white", (0.06, 0.012, 0.03), at=(0, py - 0.008, 0.226), color=P["cream"]))
parts.append(lpm.box("eye_pupil", (0.022, 0.012, 0.022), at=(0.004, py - 0.014, 0.23), color=P["dark"]))
# collier : un anneau d'or large
parts.append(lpm.prism("collar", S, 0.118, 0.04, at=(0, 0, 0.275), color=P["gold"], radius_top=0.098))
parts.append(lpm.prism("collar_lapis", S, 0.108, 0.016, at=(0, 0, 0.3), color=P["turq"], radius_top=0.098))

# ------------------------------------------------------------------------------------------------------------------ tête : grosse (presque la moitié de la hauteur)
HZ = 0.315
head = lpm_kit.blob("head", (0.21, 0.205, 0.25), at=(0, 0, HZ), color=P["gold"], segments=10, rings=5)
parts.append(head)
# visage : deux gros yeux sombres, un nez en coin, une petite bouche
for sx in (-1, 1):
    parts.append(lpm.box(f"eye{sx}", (0.044, 0.03, 0.03), at=(sx * 0.044, -0.082, HZ + 0.125), color=P["dark"]))
    parts.append(lpm.box(f"eyeshine{sx}", (0.012, 0.03, 0.012), at=(sx * 0.044 + 0.006, -0.1, HZ + 0.14), color=P["cream"]))
    kohl = lpm.box(f"kohl{sx}", (0.04, 0.026, 0.012), at=(sx * 0.09, -0.07, HZ + 0.132), color=P["dark"])
    parts.append(kohl)
parts.append(lpm.box("nose", (0.04, 0.07, 0.06), at=(0, -0.098, HZ + 0.06), color=P["gold"], taper=(0.4, 0.6)))
parts.append(lpm.box("mouth", (0.056, 0.03, 0.016), at=(0, -0.082, HZ + 0.03), color=P["red"]))

# ------------------------------------------------------------------------------------------------------------------ nemes : calotte à 5 grosses rayures + deux grands pans
DOME = [(0.116, 0.468), (0.126, 0.5), (0.122, 0.532), (0.102, 0.56), (0.062, 0.58), (0.0, 0.592)]
dome = lpm.lathe("nemes", DOME, segments=10, color=P["lapis"])
for row, col in enumerate((P["gold"], P["lapis"], P["gold"], P["lapis"], P["gold"])):
    z_lo, z_hi = DOME[row][1], DOME[row + 1][1]
    lpm.paint(dome, col, where=lambda c, n, i, a=z_lo, b=z_hi: a - 1e-6 <= c.z <= b + 1e-6 and c.z < 0.6)
parts.append(dome)
parts.append(lpm.prism("headband", 10, 0.124, 0.024, at=(0, 0, 0.462), color=P["gold"], radius_top=0.124))
parts.append(lpm.box("uraeus", (0.03, 0.026, 0.05), at=(0, -0.118, 0.472), color=P["gold_dark"], taper=(0.5, 0.8)))
for sx in (-1, 1):                                       # pans : 4 blocs empilés or / lapis, légèrement évasés
    for k in range(4):
        parts.append(lpm.box(f"lap{sx}_{k}", (0.07, 0.09, 0.05), at=(sx * 0.118, -0.01, 0.46 - (k + 1) * 0.05), color=P["gold"] if k % 2 == 0 else P["lapis"]))
# barbe : un bloc effilé sous le menton
beard = lpm.box("beard", (0.05, 0.05, 0.11), at=(0, -0.09, HZ - 0.075), color=P["lapis"], taper=(0.55, 0.9))
parts.append(beard)

ob = lpm.finish("Canope", parts, P, budget=1500)
print("tris", lpm.tri_count(ob), "dims", tuple(round(v, 3) for v in ob.dimensions))
