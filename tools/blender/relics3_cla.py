"""Reliques de l'Aile CLASSIQUE (objets d'art et sculptures), version 3 « chunky et assumé » (voir relic_kit3). Les 18 tableaux gardent leurs 3 cadres : seuls les objets sont refaits.
Usage (Blender live via MCP) :
    exec(open(r"D:/dev/RelicRush/tools/blender/relics3_cla.py", encoding="utf-8").read())
    print(run()); print(export())
Les clés suivent Config/Relics (« art_<clé> »)."""
import importlib, math, sys

sys.path.insert(0, r"D:/dev/RelicRush/tools/blender")
import relic_kit3 as K
importlib.reload(K)

lpm, lpm_kit = K.lpm, K.lpm_kit
K.use_world("CLA")
P = K.P


def c(name):
    return P[name]


def blob(name, size, at, color, seg=10, rings=5):
    return lpm_kit.blob(name, size, at=at, color=c(color), segments=seg, rings=rings)


def box(name, size, at, color, taper=(1.0, 1.0)):
    return lpm.box(name, size, at=at, color=c(color), taper=taper)


def prism(name, sides, r, h, at, color, r_top=None):
    return lpm.prism(name, sides, r, h, at=at, color=c(color), radius_top=r_top if r_top is not None else r)


def tilt_all(parts, deg, axis, about=(0, 0, 0)):
    for o in parts:
        lpm.rotate(o, deg, axis, about=about)
    return parts


def face(hz, skin, hair, eyes="marble_dark", head_w=0.17):
    """Tête de statue : crâne, cheveux en calotte, nez, deux orbites creusées (couleur sombre), bouche."""
    return [blob("head", (head_w, head_w * 0.95, 0.2), (0, 0, hz), skin),
            lpm.lathe("hair", [(head_w * 0.55, hz + 0.1), (head_w * 0.62, hz + 0.14), (head_w * 0.5, hz + 0.19), (head_w * 0.25, hz + 0.215), (0, hz + 0.222)], segments=10, color=c(hair)),
            box("nose", (0.028, 0.05, 0.05), (0, -head_w * 0.5 - 0.0, hz + 0.07), skin, (0.45, 0.6)),
            box("eyeL", (0.034, 0.024, 0.02), (-0.036, -head_w * 0.46, hz + 0.115), eyes), box("eyeR", (0.034, 0.024, 0.02), (0.036, -head_w * 0.46, hz + 0.115), eyes),
            box("mouth", (0.04, 0.02, 0.014), (0, -head_w * 0.45, hz + 0.04), eyes)]


# ----------------------------------------------------------------------------------------------------------------------- palette de peintre
def palette():
    kidney = lpm.sweep("board", [(-0.3, 0.0), (-0.12, -0.1), (0.15, -0.09), (0.3, 0.0), (0.25, 0.14), (0.0, 0.18), (-0.22, 0.14), (-0.1, 0.06)], 0.03, at=(0, 0, 0), color=c("wood"), axis="z")
    p = [kidney, prism("thumb", 10, 0.032, 0.036, (-0.16, 0.02, 0), "black", 0.032)]
    for k, (col, x, y) in enumerate((("red", -0.02, 0.1), ("blue", 0.1, 0.1), ("gold", 0.2, 0.06), ("green", 0.19, -0.04), ("white", 0.07, -0.06), ("terracotta", -0.05, -0.05))):
        p.append(prism(f"paint{k}", 8, 0.036, 0.022, (x, y, 0.03), col, 0.03))
    p.append(box("brush", (0.34, 0.025, 0.025), (-0.0, 0.03, 0.03), "wood_dark"))
    p.append(box("brush_tip", (0.07, 0.03, 0.03), (0.2, 0.03, 0.03), "red"))
    tilt_all(p, 55, "X")                                                      # inclinée vers le public : la face avant devient lisible
    return p


# ----------------------------------------------------------------------------------------------------------------------- chevalet
def easel():
    p = [box("base", (0.5, 0.36, 0.03), (0, 0, 0), "wood_dark"),
         box("legL", (0.04, 0.05, 0.62), (-0.18, -0.08, 0.03), "wood"), box("legR", (0.04, 0.05, 0.62), (0.18, -0.08, 0.03), "wood"),
         box("legB", (0.05, 0.05, 0.6), (0, 0.14, 0.03), "wood"),
         box("shelf", (0.42, 0.1, 0.035), (0, -0.1, 0.2), "wood_dark"), box("top", (0.3, 0.06, 0.04), (0, -0.1, 0.62), "wood_dark"),
         box("canvas", (0.34, 0.025, 0.4), (0, -0.13, 0.24), "canvas"),
         box("sky", (0.3, 0.02, 0.16), (0, -0.146, 0.44), "blue"), box("hill", (0.3, 0.02, 0.1), (0, -0.146, 0.27), "green"), box("hill2", (0.18, 0.02, 0.07), (-0.05, -0.146, 0.36), "green"),
         prism("sun", 10, 0.04, 0.02, (0.08, 0, 0), "gold", 0.04)]
    sun = p[-1]
    lpm.rotate(sun, 90, "X")
    lpm.move(sun, 0.06, -0.15, 0.5)
    return p


# ----------------------------------------------------------------------------------------------------------------------- buste en plâtre
def plaster_bust():
    p = [box("stand", (0.42, 0.3, 0.05), (0, 0, 0), "wood_dark"), prism("plinth", 12, 0.12, 0.12, (0, 0, 0.05), "marble_dark", 0.12),
         lpm.lathe("shoulders", [(0, 0.17), (0.2, 0.17), (0.21, 0.22), (0.16, 0.3), (0.07, 0.34), (0, 0.34)], segments=12, color=c("white")),
         prism("neck", 10, 0.06, 0.1, (0, 0, 0.32), "white", 0.055)]
    p += face(0.4, "white", "marble_dark")
    p.append(box("toga", (0.3, 0.05, 0.05), (0, -0.14, 0.26), "marble"))
    return p


# ----------------------------------------------------------------------------------------------------------------------- masque de théâtre grec
def greek_mask():
    p = [box("stand", (0.34, 0.24, 0.04), (0, 0, 0), "wood_dark"), box("pole", (0.045, 0.045, 0.3), (0, 0.04, 0.04), "wood"),
         blob("face", (0.36, 0.1, 0.44), (0, -0.0, 0.26), "cream"),
         box("browL", (0.12, 0.03, 0.035), (-0.08, -0.05, 0.54), "black", (1.0, 1.0)), box("browR", (0.12, 0.03, 0.035), (0.08, -0.05, 0.54), "black"),
         box("eyeL", (0.09, 0.03, 0.06), (-0.08, -0.052, 0.45), "black"), box("eyeR", (0.09, 0.03, 0.06), (0.08, -0.052, 0.45), "black"),
         box("nose", (0.05, 0.06, 0.09), (0, -0.06, 0.38), "cream", (0.5, 0.7)),
         box("mouth", (0.17, 0.03, 0.11), (0, -0.052, 0.27), "black"), box("lip", (0.19, 0.028, 0.03), (0, -0.056, 0.38 - 0.1), "red")]
    for k in range(5):
        p.append(blob(f"curl{k}", (0.1, 0.1, 0.1), (-0.17 + k * 0.085, -0.0, 0.62 + (0.02 if k % 2 else 0)), "gold", 8, 4))
    for s in (-1, 1):
        p.append(blob(f"side{s}", (0.08, 0.09, 0.2), (s * 0.19, 0.0, 0.34), "gold", 8, 4))
    return p


# ----------------------------------------------------------------------------------------------------------------------- pinceau d'or
def gold_brush():
    p = [box("stand", (0.3, 0.3, 0.04), (0, 0, 0), "wood_dark"), prism("holder", 10, 0.08, 0.14, (0, 0, 0.04), "wood", 0.07),
         prism("handle", 8, 0.034, 0.62, (0, 0, 0.12), "gold", 0.02), prism("handle_top", 8, 0.04, 0.05, (0, 0, 0.45), "gold", 0.04),
         prism("ferrule", 8, 0.026, 0.1, (0, 0, 0.72), "bronze", 0.04), prism("band", 8, 0.045, 0.02, (0, 0, 0.75), "marble", 0.045),
         blob("bristles", (0.1, 0.1, 0.22), (0, 0, 0.8), "red", 8, 5), blob("tip", (0.045, 0.045, 0.06), (0, 0, 0.99), "black", 6, 3)]
    for k in range(3):
        p.append(prism(f"ring{k}", 8, 0.037, 0.018, (0, 0, 0.2 + k * 0.1), "bronze", 0.037))
    return p


# ----------------------------------------------------------------------------------------------------------------------- fusain
def charcoal():
    p = [box("stand", (0.34, 0.26, 0.04), (0, 0, 0), "wood_dark"), prism("cup", 10, 0.1, 0.17, (0, 0, 0.04), "wood", 0.085),
         prism("cup_band", 10, 0.103, 0.03, (0, 0, 0.12), "bronze", 0.103)]
    for k, ang in enumerate((-18, 0, 20)):
        stick = prism(f"stick{k}", 6, 0.03, 0.42, (0, 0, 0), "black", 0.026)
        lpm.rotate(stick, ang, "Y", about=(0, 0, 0))
        lpm.move(stick, (k - 1) * 0.04, 0, 0.12)
        p.append(stick)
    p.append(box("paper", (0.3, 0.012, 0.2), (0, 0.1, 0.04), "canvas"))
    for k in range(3):
        p.append(box(f"line{k}", (0.2 - k * 0.04, 0.016, 0.014), (0.0, 0.1, 0.07 + k * 0.05), "black"))
    return p


# ----------------------------------------------------------------------------------------------------------------------- carnet de croquis
def sketchbook():
    p = [box("stand", (0.4, 0.22, 0.04), (0, 0, 0), "wood_dark"),
         box("pages", (0.34, 0.08, 0.48), (0, 0, 0.04), "cream"),
         box("cover", (0.38, 0.03, 0.52), (0, -0.055, 0.03), "wood"), box("back", (0.38, 0.03, 0.52), (0, 0.055, 0.03), "wood_dark"),
         box("strap", (0.04, 0.036, 0.52), (0.14, -0.056, 0.03), "red"),
         box("label", (0.2, 0.012, 0.12), (-0.02, -0.078, 0.32), "canvas")]
    for k in range(7):
        p.append(K.torus(f"ring{k}", 0.026, 0.008, at=(-0.0 + (-0.153 + k * 0.05), 0, 0.57), color=c("bronze"), seg=8, rseg=4, axis="y"))
    p.append(box("scribble1", (0.14, 0.014, 0.014), (-0.02, -0.08, 0.37), "black"))
    p.append(box("scribble2", (0.1, 0.014, 0.014), (-0.04, -0.08, 0.35), "black"))
    p.append(prism("sun", 10, 0.04, 0.02, (0, 0, 0), "gold", 0.04))
    lpm.rotate(p[-1], 90, "X")
    lpm.move(p[-1], 0.0, -0.075, 0.22)
    p.append(box("wave", (0.24, 0.014, 0.03), (0, -0.075, 0.1), "blue"))
    p.append(box("wave2", (0.18, 0.014, 0.03), (0.02, -0.075, 0.14), "blue"))
    return p


# ----------------------------------------------------------------------------------------------------------------------- amphore grecque
def amphora():
    body = lpm.lathe("body", [(0, 0.03), (0.07, 0.03), (0.12, 0.08), (0.16, 0.22), (0.14, 0.4), (0.09, 0.5), (0.065, 0.56), (0.075, 0.62), (0.1, 0.66), (0, 0.66)], segments=12, color=c("terracotta"))
    p = [body, prism("foot", 12, 0.09, 0.035, (0, 0, 0), "black", 0.075),
         prism("rim", 12, 0.108, 0.03, (0, 0, 0.64), "black", 0.108),
         prism("band_low", 12, 0.14, 0.03, (0, 0, 0.12), "black", 0.15), prism("band_mid", 12, 0.165, 0.025, (0, 0, 0.26), "black", 0.16), prism("band_up", 12, 0.15, 0.03, (0, 0, 0.42), "black", 0.13)]
    for s in (-1, 1):
        p.append(K.torus(f"handle{s}", 0.075, 0.017, at=(s * 0.1, 0, 0.52), color=c("black"), seg=10, rseg=4, axis="y"))
    # frise : un coureur stylisé en noir sur la panse, devant
    y = -0.162
    p += [box("fig_torso", (0.034, 0.02, 0.07), (0, y, 0.285), "black"), blob("fig_head", (0.034, 0.022, 0.034), (0, y, 0.35), "black", 6, 3),
          box("fig_legA", (0.026, 0.02, 0.07), (-0.026, y, 0.22), "black"), box("fig_legB", (0.026, 0.02, 0.07), (0.028, y, 0.22), "black"),
          box("fig_armA", (0.07, 0.02, 0.022), (-0.045, y, 0.33), "black"), box("fig_armB", (0.07, 0.02, 0.022), (0.04, y, 0.3), "black")]
    return p


# ----------------------------------------------------------------------------------------------------------------------- le Penseur
def thinker():
    p = [box("base", (0.46, 0.34, 0.06), (0, 0, 0), "marble_dark"), blob("rock", (0.36, 0.3, 0.17), (0, 0.02, 0.06), "marble_dark", 8, 4),
         blob("torso", (0.2, 0.18, 0.28), (0.0, 0.0, 0.2), "bronze", 10, 5),
         blob("thighL", (0.09, 0.3, 0.1), (-0.06, -0.1, 0.2), "bronze", 8, 4), blob("thighR", (0.09, 0.3, 0.1), (0.06, -0.1, 0.2), "bronze", 8, 4),
         box("shinL", (0.075, 0.075, 0.18), (-0.06, -0.24, 0.06), "bronze"), box("shinR", (0.075, 0.075, 0.18), (0.06, -0.24, 0.06), "bronze"),
         blob("head", (0.12, 0.13, 0.14), (0.02, -0.12, 0.44), "bronze", 10, 5),
         blob("shoulderL", (0.1, 0.1, 0.1), (-0.12, 0.0, 0.38), "bronze", 8, 4), blob("shoulderR", (0.1, 0.1, 0.1), (0.12, 0.0, 0.38), "bronze", 8, 4),
         box("armR", (0.07, 0.07, 0.17), (0.11, -0.04, 0.22), "bronze"), box("forearm", (0.07, 0.2, 0.07), (0.07, -0.13, 0.3), "bronze"),
         blob("fist", (0.08, 0.08, 0.08), (0.03, -0.17, 0.42), "bronze", 8, 4), box("armL", (0.07, 0.07, 0.2), (-0.14, -0.05, 0.2), "bronze"),
         blob("handL", (0.07, 0.09, 0.07), (-0.12, -0.13, 0.19), "bronze", 8, 4)]
    tilt_all([p[2], p[8], p[9], p[10]], 14, "X", about=(0, 0, 0.2))
    return p


# ----------------------------------------------------------------------------------------------------------------------- Vénus de Milo
def venus_milo():
    p = [box("base", (0.4, 0.34, 0.05), (0, 0, 0), "marble_dark"), prism("plinth", 12, 0.14, 0.08, (0, 0, 0.05), "marble", 0.13),
         lpm.lathe("robe", [(0, 0.13), (0.14, 0.13), (0.15, 0.2), (0.13, 0.36), (0.11, 0.44), (0.0, 0.44)], segments=12, color=c("white")),
         prism("fold", 12, 0.145, 0.04, (0, 0, 0.22), "marble", 0.14), prism("belt", 12, 0.125, 0.03, (0, 0, 0.4), "marble", 0.12),
         lpm.lathe("torso", [(0.0, 0.42), (0.1, 0.42), (0.115, 0.5), (0.095, 0.6), (0.06, 0.66), (0, 0.66)], segments=12, color=c("white")),
         prism("neck", 10, 0.04, 0.08, (0, 0, 0.64), "white", 0.036),
         blob("shoulderL", (0.07, 0.07, 0.09), (-0.115, 0, 0.55), "white", 8, 4), blob("shoulderR", (0.07, 0.07, 0.09), (0.115, 0, 0.55), "white", 8, 4)]
    p += face(0.7, "white", "marble", head_w=0.12)
    p.append(blob("bun", (0.1, 0.1, 0.07), (0, 0.04, 0.9), "marble", 8, 4))
    return p


# ----------------------------------------------------------------------------------------------------------------------- Victoire de Samothrace
def samothrace():
    prow = lpm.sweep("prow", [(-0.3, 0), (0.3, 0), (0.28, 0.07), (0.1, 0.13), (-0.2, 0.15), (-0.3, 0.1)], 0.5, at=(0, 0.0, 0.0), color=c("marble_dark"), axis="y")
    p = [prow, prism("pedestal", 12, 0.11, 0.07, (0, 0, 0.14), "marble", 0.1),
         lpm.lathe("robe", [(0, 0.2), (0.11, 0.2), (0.13, 0.32), (0.1, 0.5), (0.085, 0.62), (0, 0.62)], segments=12, color=c("white")),
         blob("chest", (0.17, 0.14, 0.18), (0, 0, 0.58), "white", 10, 5), prism("neck", 8, 0.03, 0.09, (0, 0, 0.72), "marble", 0.026)]
    for s in (-1, 1):
        wing = lpm.sweep(f"wing{s}", [(0, 0), (0.18 * s, 0.02), (0.36 * s, 0.14), (0.4 * s, 0.34), (0.3 * s, 0.52), (0.1 * s, 0.46)], 0.04, at=(0, 0.1, 0.5), color=c("white"), axis="y")
        lpm.rotate(wing, -s * 8, "Z", about=(0, 0.1, 0.5))
        p.append(wing)
        for k in range(3):
            p.append(box(f"feather{s}{k}", (0.2, 0.05, 0.02), (s * (0.14 + k * 0.08), 0.1, 0.5 + 0.1 + k * 0.07), "marble"))
    p.append(box("drape", (0.22, 0.05, 0.2), (0.0, -0.12, 0.36), "marble", (1.0, 0.8)))
    return p


# ----------------------------------------------------------------------------------------------------------------------- Discobole
def discobolus():
    p = [box("base", (0.4, 0.3, 0.05), (0, 0, 0), "wood_dark"), blob("rockstand", (0.2, 0.2, 0.2), (-0.07, 0.04, 0.04), "marble_dark", 8, 4),
         blob("torso", (0.18, 0.15, 0.26), (0.0, 0.0, 0.26), "bronze", 10, 5),
         box("legF", (0.08, 0.09, 0.3), (0.06, -0.08, 0.05), "bronze"), box("legB", (0.08, 0.09, 0.3), (-0.06, 0.1, 0.05), "bronze", (1.0, 1.0)),
         blob("hips", (0.17, 0.14, 0.1), (0.0, 0.0, 0.26), "bronze", 8, 4),
         blob("head", (0.1, 0.11, 0.12), (0.06, -0.1, 0.52), "bronze", 10, 5),
         box("armFront", (0.065, 0.065, 0.2), (0.11, -0.06, 0.38), "bronze"),
         box("armBack", (0.065, 0.065, 0.28), (-0.14, 0.12, 0.34), "bronze"),
         blob("handB", (0.07, 0.07, 0.07), (-0.16, 0.21, 0.58), "bronze", 8, 4)]
    disc = prism("disc", 14, 0.08, 0.025, (0, 0, 0), "gold", 0.08)
    lpm.rotate(disc, 90, "X")
    lpm.move(disc, -0.16, 0.2, 0.66)
    p.append(disc)
    tilt_all([p[2], p[5], p[6], p[7], p[8], p[9], p[10], disc], 18, "X", about=(0, 0, 0.26))
    return p


# ----------------------------------------------------------------------------------------------------------------------- David
def david():
    p = [box("base", (0.4, 0.36, 0.05), (0, 0, 0), "marble_dark"), prism("plinth", 12, 0.16, 0.06, (0, 0, 0.05), "marble", 0.15),
         box("stump", (0.07, 0.07, 0.3), (0.1, 0.1, 0.11), "marble"),
         box("legL", (0.08, 0.1, 0.34), (-0.05, 0, 0.11), "white"), box("legR", (0.08, 0.1, 0.34), (0.055, 0.0, 0.11), "white"),
         blob("hips", (0.17, 0.12, 0.1), (0.0, 0.0, 0.43), "white", 8, 4), blob("torso", (0.19, 0.12, 0.26), (0.0, 0.0, 0.5), "white", 10, 5),
         blob("shoulderL", (0.09, 0.09, 0.09), (-0.125, 0.0, 0.69), "white", 8, 4), blob("shoulderR", (0.09, 0.09, 0.09), (0.125, 0.0, 0.69), "white", 8, 4),
         box("armL", (0.065, 0.065, 0.26), (-0.14, 0.0, 0.44), "white"), box("armR", (0.065, 0.065, 0.2), (0.14, 0.0, 0.52), "white"),
         box("sling", (0.2, 0.025, 0.025), (0.0, -0.065, 0.76), "marble"), prism("neck", 8, 0.04, 0.07, (0, 0, 0.74), "white", 0.036)]
    p += face(0.8, "white", "marble", head_w=0.13)
    return p


# ----------------------------------------------------------------------------------------------------------------------- Pietà
def pieta():
    p = [box("base", (0.52, 0.4, 0.05), (0, 0, 0), "marble_dark"), blob("rock", (0.4, 0.34, 0.14), (0, 0.0, 0.05), "marble", 8, 4),
         lpm.lathe("robe", [(0, 0.12), (0.16, 0.12), (0.2, 0.2), (0.17, 0.34), (0.11, 0.46), (0, 0.46)], segments=12, color=c("white")),
         blob("lap", (0.34, 0.24, 0.09), (0, -0.04, 0.3), "marble", 10, 4),
         blob("chest", (0.17, 0.13, 0.2), (0, 0.04, 0.42), "white", 10, 5), prism("neck", 8, 0.04, 0.07, (0, 0.04, 0.6), "white", 0.036)]
    p += [blob("veil", (0.17, 0.17, 0.2), (0, 0.04, 0.64), "marble", 10, 5), blob("face", (0.1, 0.1, 0.12), (0, -0.005, 0.64), "white", 8, 4),
          box("nose", (0.02, 0.03, 0.03), (0, -0.05, 0.69), "white"), box("eyeL", (0.025, 0.015, 0.012), (-0.025, -0.05, 0.73), "marble_dark"), box("eyeR", (0.025, 0.015, 0.012), (0.025, -0.05, 0.73), "marble_dark")]
    body = [box("christ", (0.1, 0.4, 0.09), (0.0, -0.18, 0.33), "cream"), blob("christ_head", (0.09, 0.1, 0.1), (0.0, -0.4, 0.28), "cream", 8, 4),
            box("cloth", (0.12, 0.14, 0.1), (0.0, -0.3, 0.33), "marble"),
            box("armDrop", (0.05, 0.06, 0.24), (0.1, -0.2, 0.15), "cream"), box("legs", (0.09, 0.14, 0.09), (0, 0.04, 0.29), "cream")]
    p += body
    p.append(box("hand", (0.07, 0.07, 0.04), (0.0, -0.18, 0.41), "white"))
    return p


RECIPES = {"palette": palette, "easel": easel, "plaster_bust": plaster_bust, "greek_mask": greek_mask, "gold_brush": gold_brush, "charcoal": charcoal, "sketchbook": sketchbook,
           "amphora": amphora, "thinker": thinker, "venus_milo": venus_milo, "samothrace": samothrace, "discobolus": discobolus, "david": david, "pieta": pieta}
BUDGET = 1800


def run(names=None):
    names = names or list(RECIPES)
    K.clear("REL_CLA_")
    built = []
    for n in names:
        built.append(K.done(n, RECIPES[n](), BUDGET).name)
    K.lay_out(built, per_row=7)
    return K.report(built)


def export(names=None):
    names = names or [o.name for o in bpy.data.objects if o.name.startswith("REL_CLA_")]
    return K.export_all("CLA", names)
