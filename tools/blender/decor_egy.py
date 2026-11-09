"""Décor des Fouilles d'Égypte (style « chunky et assumé », voir relic_kit3). 1 unité Blender = 1 stud Roblox (pas de mise à l'échelle à l'import). Pièces statiques : colonne (chapiteau + base), torche,
portique de porte, plaque de porte, statue d'Anubis, sarcophage, urne, obélisque, brasero, estrade, bannière, relief solaire, frise, gravats, coffre.
Usage (Blender live via MCP) :
    exec(open(r"D:/dev/RelicRush/tools/blender/decor_egy.py", encoding="utf-8").read())
    print(run()); print(export())"""
import importlib, math, sys

sys.path.insert(0, r"D:/dev/RelicRush/tools/blender")
import relic_kit3 as K
importlib.reload(K)
import relics3_egy as RE
importlib.reload(RE)                           # réutilise les recettes des reliques (Anubis, sarcophage, canope) à grande échelle

lpm, lpm_kit = K.lpm, K.lpm_kit
K.use_world("EGY")
P = K.P


def c(name):
    return P[name]


def blob(name, size, at, color, seg=10, rings=5):
    return lpm_kit.blob(name, size, at=at, color=c(color), segments=seg, rings=rings)


def box(name, size, at, color, taper=(1.0, 1.0)):
    return lpm.box(name, size, at=at, color=c(color), taper=taper)


def prism(name, sides, r, h, at, color, r_top=None):
    return lpm.prism(name, sides, r, h, at=at, color=c(color), radius_top=r_top if r_top is not None else r)


def scaled(parts, k):
    for o in parts:
        lpm.scale(o, k, k, k, about=(0, 0, 0))
    return parts


# ----------------------------------------------------------------------------------------------------------------------- colonne : chapiteau et base (le fût est le pilier fonctionnel)
def pillar_cap():
    p = [lpm.lathe("cap", [(2.1, 0.0), (2.3, 0.5), (2.9, 1.5), (3.2, 2.4), (2.8, 2.9), (0.0, 2.9)], segments=8, color=c("sand")),
         prism("ring_l", 8, 2.35, 0.35, (0, 0, 0.55), "lapis", 2.3), prism("ring_g", 8, 2.5, 0.25, (0, 0, 0.95), "gold", 2.5)]
    for k in range(8):                                                                      # pétales de papyrus
        a = 2 * math.pi * k / 8
        pet = blob(f"petal{k}", (1.1, 0.9, 1.7), (0, 0, 0), "turq" if k % 2 else "stone", 6, 3)
        lpm.move(pet, 2.55 * math.cos(a), 2.55 * math.sin(a), 1.2)
        p.append(pet)
    return p


def pillar_base():
    return [prism("b1", 8, 3.1, 0.7, (0, 0, 0), "stone", 3.0), prism("b2", 8, 2.6, 0.7, (0, 0, 0.7), "sand", 2.4), prism("b3", 8, 2.3, 0.35, (0, 0, 1.4), "gold_dark", 2.2)]


# ----------------------------------------------------------------------------------------------------------------------- torche murale
def torch_holder():
    return [box("plate", (1.4, 0.4, 2.6), (0, 0, 0), "gold_dark"), box("arm", (0.5, 1.4, 0.5), (0, -0.7, 0.6), "gold_dark"),
            lpm.lathe("bowl", [(0.0, 0.0), (0.5, 0.0), (0.9, 0.5), (1.0, 0.9), (0.0, 0.9)], segments=8, color=c("gold")),
            prism("rim", 8, 1.05, 0.2, (0, 0, 0.85), "lapis", 1.05)]


# ----------------------------------------------------------------------------------------------------------------------- portique de porte (s'ouvre sur X, épaisseur Y)
def gate_frame():
    p = []
    for s in (-1, 1):
        py = box(f"pylon{s}", (3.0, 3.6, 16.0), (s * 6.8, 0, 0), "stone", (0.82, 0.9))
        p += [py, box(f"band{s}", (3.1, 3.7, 0.7), (s * 6.8, 0, 4.0), "gold"), box(f"band2{s}", (2.9, 3.5, 0.5), (s * 6.8, 0, 9.0), "lapis"),
              box(f"foot{s}", (3.6, 4.2, 1.0), (s * 6.8, 0, 0), "gold_dark")]
    p += [box("lintel", (17.0, 3.8, 2.6), (0, 0, 13.4), "sand"), box("lintel_g", (17.2, 4.0, 0.6), (0, 0, 15.6), "gold"), box("lintel_b", (14.0, 3.9, 0.7), (0, 0, 13.0), "lapis")]
    disc = prism("disc", 14, 1.8, 0.5, (0, 0, 0), "gold", 1.8)
    lpm.rotate(disc, 90, "X")
    lpm.move(disc, 0, -2.0, 13.9)
    p += [disc, blob("disc_c", (1.8, 0.6, 1.8), (0, -2.15, 13.0), "carn", 8, 4)]
    for s in (-1, 1):
        for k in range(2):
            p.append(blob(f"cobra{s}{k}", (0.7, 0.6, 1.4), (s * (3.0 + k * 2.2), -2.1, 12.8), "gold", 6, 3))
    return p


# ----------------------------------------------------------------------------------------------------------------------- plaque de porte (ankh + soleil)
def door_art():
    ring = prism("ring", 14, 3.2, 0.5, (0, 0, 0), "gold", 3.2)
    lpm.rotate(ring, 90, "X")
    lpm.move(ring, 0, 0, 3.6)
    p = [box("plate", (7.4, 0.5, 7.4), (0, 0, 0), "stone"), ring,
         K.torus("loop", 1.0, 0.45, at=(0, -0.55, 4.9), color=c("lapis"), seg=12, rseg=4, axis="y"),
         box("stem", (0.9, 0.5, 3.4), (0, -0.55, 0.6), "lapis"), box("arms", (3.4, 0.5, 0.9), (0, -0.55, 2.4), "lapis"),
         blob("gem", (0.9, 0.5, 0.9), (0, -0.8, 2.4), "carn", 8, 4)]
    return p


# ----------------------------------------------------------------------------------------------------------------------- statues et mobilier (recettes des reliques, à grande échelle)
def anubis_statue_big():
    return scaled(RE.anubis_statue(), 13.0)


def sarcophagus():
    return scaled(RE.sarcophagus(), 9.0)


def urn():
    return scaled(RE.canopic(), 4.0)


# ----------------------------------------------------------------------------------------------------------------------- obélisque
def obelisk():
    p = [box("plinth", (4.0, 4.0, 1.0), (0, 0, 0), "gold_dark"), prism("shaft", 4, 1.7, 11.0, (0, 0, 1.0), "sand", 0.95),
         prism("tip", 4, 1.0, 1.9, (0, 0, 12.0), "gold", 0.02)]
    lpm.rotate(p[1], 45, "Z")
    lpm.rotate(p[2], 45, "Z")
    for k in range(5):
        p.append(box(f"glyph{k}", (0.6, 2.4, 0.9), (0, 0, 2.4 + k * 1.8), "lapis" if k % 2 == 0 else "carn"))
    p.append(prism("collar", 4, 1.25, 0.5, (0, 0, 9.0), "gold", 1.2))
    lpm.rotate(p[-1], 45, "Z")
    return p


# ----------------------------------------------------------------------------------------------------------------------- brasero
def brazier():
    p = [prism("stand", 6, 1.3, 0.5, (0, 0, 0), "gold_dark", 1.3), prism("stem", 6, 0.5, 2.2, (0, 0, 0.5), "gold", 0.55),
         lpm.lathe("bowl", [(0.0, 2.6), (0.8, 2.6), (1.7, 3.3), (1.9, 4.0), (0.0, 4.0)], segments=8, color=c("gold")),
         prism("rim", 8, 1.95, 0.3, (0, 0, 3.9), "lapis", 1.95), blob("embers", (2.6, 2.6, 0.9), (0, 0, 3.85), "carn", 8, 3)]
    for s in range(3):
        a = 2 * math.pi * s / 3
        leg = box(f"leg{s}", (0.3, 0.3, 2.6), (0, 0, 0), "gold_dark")
        lpm.rotate(leg, 12, "X", about=(0, 0, 0))
        lpm.rotate(leg, math.degrees(a), "Z")
        lpm.move(leg, 0.9 * math.cos(a), 0.9 * math.sin(a), 0.2)
        p.append(leg)
    for k in range(3):
        p.append(blob(f"flame{k}", (0.9 - k * 0.2, 0.9 - k * 0.2, 2.2 - k * 0.5), (0, 0, 4.05 + k * 0.35), "gold" if k < 2 else "white", 6, 3))
    return p


# ----------------------------------------------------------------------------------------------------------------------- estrade du boss (3 marches + soleil incrusté)
def dais():
    p = [box("s1", (14.0, 10.0, 0.9), (0, 0, 0), "stone"), box("s2", (12.0, 8.0, 0.9), (0, 0, 0.9), "sand"), box("s3", (10.0, 6.0, 0.9), (0, 0, 1.8), "stone"),
         box("trim1", (14.2, 10.2, 0.25), (0, 0, 0.9), "lapis"), box("trim2", (12.2, 8.2, 0.25), (0, 0, 1.8), "gold"), box("trim3", (10.2, 6.2, 0.25), (0, 0, 2.7), "lapis")]
    sun = prism("sun", 16, 2.4, 0.15, (0, 0, 2.7), "gold", 2.4)
    p += [sun, prism("sun_in", 16, 1.3, 0.2, (0, 0, 2.75), "carn", 1.3)]
    return p


# ----------------------------------------------------------------------------------------------------------------------- bannière
def banner():
    p = [box("rod", (4.6, 0.5, 0.45), (0, 0, 9.0), "gold"), box("cloth", (4.0, 0.3, 8.4), (0, 0, 0.6), "lapis"), box("edgeL", (0.3, 0.34, 8.4), (-1.85, 0, 0.6), "gold"),
         box("edgeR", (0.3, 0.34, 8.4), (1.85, 0, 0.6), "gold")]
    p += [K.torus("loop", 0.7, 0.28, at=(0, -0.2, 6.0), color=c("gold"), seg=10, rseg=4, axis="y"), box("stem", (0.5, 0.34, 2.8), (0, -0.2, 2.6), "gold"), box("arms", (2.0, 0.34, 0.5), (0, -0.2, 4.2), "gold")]
    for k in range(5):
        p.append(box(f"tassel{k}", (0.35, 0.3, 1.0), (-1.5 + k * 0.75, 0, -0.4), "gold"))
    return p


# ----------------------------------------------------------------------------------------------------------------------- relief solaire (mur du boss) et frise
def relief_sun():
    p = [box("panel", (12.0, 0.9, 8.0), (0, 0, 0), "sand"), box("frame", (12.4, 1.0, 0.5), (0, 0, 0), "gold_dark"), box("frame_t", (12.4, 1.0, 0.5), (0, 0, 7.5), "gold_dark")]
    disc = prism("disc", 16, 2.6, 0.6, (0, 0, 0), "gold", 2.6)
    lpm.rotate(disc, 90, "X")
    lpm.move(disc, 0, -0.5, 4.0)
    p += [disc, blob("core", (2.2, 0.6, 2.2), (0, -0.85, 2.9), "carn", 10, 5)]
    for k in range(12):
        a = 2 * math.pi * k / 12
        ray = box(f"ray{k}", (0.35, 0.4, 1.4), (0, 0, 0), "gold")
        lpm.rotate(ray, math.degrees(a), "Y")
        lpm.move(ray, 3.5 * math.sin(a), -0.45, 4.0 + 3.5 * math.cos(a) - 0.7)
        p.append(ray)
    for s in (-1, 1):
        p += [blob(f"cobra{s}", (1.3, 0.8, 3.0), (s * 4.6, -0.5, 0.8), "gold", 8, 4), blob(f"cobra_h{s}", (1.0, 0.8, 1.0), (s * 4.6, -0.55, 3.6), "gold", 8, 4),
              box(f"wing{s}", (2.2, 0.5, 0.6), (s * 2.0, -0.45, 6.2), "lapis")]
    return p


def frieze():
    p = [box("strip", (16.0, 0.6, 2.4), (0, 0, 0), "sand"), box("edge1", (16.0, 0.7, 0.3), (0, 0, 0), "gold_dark"), box("edge2", (16.0, 0.7, 0.3), (0, 0, 2.1), "gold_dark")]
    cols = ("lapis", "carn", "gold", "turq")
    for k in range(10):
        p.append(box(f"g{k}", (0.7, 0.7, 1.0 + (k % 3) * 0.2), (-7.2 + k * 1.6, 0, 0.7), cols[k % 4]))
    return p


# ----------------------------------------------------------------------------------------------------------------------- gravats (monticule de sable + colonne brisée)
def rubble():
    p = [blob("mound", (6.0, 5.0, 2.2), (0, 0, 0), "sand", 10, 4)]
    for k, (x, y, ang) in enumerate(((1.6, 0.4, 70), (-1.4, -0.8, -20))):
        piece = prism(f"piece{k}", 8, 0.9, 2.6, (0, 0, 0), "stone", 0.8)
        lpm.rotate(piece, ang, "Y")
        lpm.move(piece, x, y, 1.0)
        p.append(piece)
    for k in range(3):
        p.append(blob(f"rock{k}", (0.9, 0.8, 0.6), (-2.2 + k * 2.0, 1.6 - k * 0.7, 0.2), "stone", 6, 3))
    return p


# ----------------------------------------------------------------------------------------------------------------------- coffre au trésor
def chest():
    p = [box("body", (4.0, 2.8, 1.8), (0, 0, 0), "gold_dark"), box("lid", (4.2, 3.0, 0.9), (0, 0, 1.8), "gold", (0.9, 0.7)),
         box("band1", (0.5, 3.0, 1.8), (-1.3, 0, 0), "lapis"), box("band2", (0.5, 3.0, 1.8), (1.3, 0, 0), "lapis"),
         box("lock", (0.9, 0.4, 0.9), (0, -1.5, 1.3), "gold"), blob("gem", (0.5, 0.3, 0.5), (0, -1.75, 1.4), "carn", 6, 3),
         box("corner1", (0.6, 0.6, 2.0), (-1.9, -1.3, 0), "gold"), box("corner2", (0.6, 0.6, 2.0), (1.9, -1.3, 0), "gold"),
         box("corner3", (0.6, 0.6, 2.0), (-1.9, 1.3, 0), "gold"), box("corner4", (0.6, 0.6, 2.0), (1.9, 1.3, 0), "gold")]
    return p


RECIPES = {"pillar_cap": pillar_cap, "pillar_base": pillar_base, "torch_holder": torch_holder, "gate_frame": gate_frame, "door_art": door_art,
           "anubis_statue_big": anubis_statue_big, "sarcophagus": sarcophagus, "urn": urn, "obelisk": obelisk, "brazier": brazier, "dais": dais, "banner": banner,
           "relief_sun": relief_sun, "frieze": frieze, "rubble": rubble, "chest": chest}
BUDGET = 6000


def run(names=None):
    names = names or list(RECIPES)
    for o in [o for o in bpy.data.objects if o.name.startswith("DEC_EGY_")]:
        bpy.data.objects.remove(o, do_unlink=True)
    built = []
    for idx, n in enumerate(names):
        ob = K.done(f"{n}", RECIPES[n](), BUDGET, rig=False)
        ob.name = f"DEC_EGY_{n}"
        ob.location = ((idx % 6) * 18.0, -(idx // 6) * 18.0, 0)
        built.append(ob.name)
    return K.report(built)


def export(names=None):
    names = names or [o.name for o in bpy.data.objects if o.name.startswith("DEC_EGY_")]
    return K.export_all("EGY", names, tag="decor")
