"""Reliques de l'Aile ÉGYPTE, version 3 « chunky et assumé » (voir relic_kit3). Une recette par relique : 4 à 12 gros volumes, aplats francs, silhouette lisible.
Usage (Blender live via MCP) :
    exec(open(r"D:/dev/RelicRush/tools/blender/relics3_egy.py", encoding="utf-8").read())
    print(run(["scarab", "ankh"]))     # construit, pose en grille, rend la liste des triangles
    print(export())                    # un FBX groupé + palette PNG dans assets/EGY/REL3/
Les clés suivent Config/Relics (« egypt_<clé> »)."""
import importlib, math, re, sys

sys.path.insert(0, r"D:/dev/RelicRush/tools/blender")
import relic_kit3 as K
importlib.reload(K)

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


# ----------------------------------------------------------------------------------------------------------------------- 001 scarabée
def scarab():
    p = [blob("shell", (0.36, 0.5, 0.2), (0, 0.03, 0.02), "lapis"),
         box("ridge", (0.025, 0.4, 0.02), (0, 0.03, 0.205), "gold"),
         blob("pron", (0.3, 0.18, 0.15), (0, -0.17, 0.04), "gold"),
         blob("head", (0.2, 0.14, 0.11), (0, -0.3, 0.04), "gold", 8, 4),
         blob("gem", (0.08, 0.08, 0.05), (0, -0.03, 0.205), "carn", 8, 3)]
    for s in (-1, 1):
        p.append(box(f"horn{s}", (0.05, 0.07, 0.04), (s * 0.06, -0.37, 0.05), "gold"))
        for y in (-0.15, 0.03, 0.2):
            p.append(box(f"leg{s}{y}", (0.12, 0.05, 0.04), (s * 0.21, y, 0.03), "gold"))
    return p


# ----------------------------------------------------------------------------------------------------------------------- 002 ankh
def ankh():
    return [box("base", (0.2, 0.12, 0.03), (0, 0, 0), "gold_dark"),
            box("stem", (0.1, 0.07, 0.36), (0, 0, 0.03), "gold"),
            box("arms", (0.42, 0.07, 0.1), (0, 0, 0.27), "gold"),
            box("band", (0.42, 0.076, 0.04), (0, 0, 0.3), "lapis"),
            K.torus("loop", 0.1, 0.045, at=(0, 0, 0.5), color=c("gold"), seg=14, rseg=4, axis="y"),
            blob("gem", (0.075, 0.05, 0.075), (0, -0.04, 0.265), "carn", 8, 4)]


# ----------------------------------------------------------------------------------------------------------------------- 003 ouchebti (statuette funéraire)
def ushabti():
    p = [lpm.lathe("body", [(0, 0), (0.08, 0), (0.1, 0.04), (0.12, 0.2), (0.1, 0.32), (0.085, 0.38), (0, 0.38)], segments=10, color=c("cream")),
         prism("base", 10, 0.11, 0.03, (0, 0, 0), "gold_dark", 0.1),
         prism("wrap1", 10, 0.123, 0.03, (0, 0, 0.12), "turq", 0.123),
         prism("wrap2", 10, 0.118, 0.03, (0, 0, 0.2), "turq", 0.118),
         blob("head", (0.17, 0.17, 0.2), (0, 0, 0.36), "gold"),
         lpm.lathe("wig", [(0.095, 0.455), (0.102, 0.495), (0.082, 0.54), (0.04, 0.56), (0, 0.568)], segments=10, color=c("lapis")),
         box("lapL", (0.05, 0.07, 0.11), (-0.1, -0.01, 0.35), "lapis"), box("lapR", (0.05, 0.07, 0.11), (0.1, -0.01, 0.35), "lapis"),
         box("armL", (0.1, 0.045, 0.045), (-0.05, -0.105, 0.27), "gold"), box("armR", (0.1, 0.045, 0.045), (0.05, -0.105, 0.24), "gold"),
         box("hoeL", (0.03, 0.03, 0.07), (-0.085, -0.115, 0.28), "carn"), box("hoeR", (0.03, 0.03, 0.07), (0.085, -0.115, 0.25), "carn"),
         box("eyeL", (0.03, 0.02, 0.022), (-0.035, -0.083, 0.46), "black"), box("eyeR", (0.03, 0.02, 0.022), (0.035, -0.083, 0.46), "black"),
         box("nose", (0.025, 0.04, 0.04), (0, -0.088, 0.42), "gold", (0.5, 0.7)),
         box("beard", (0.04, 0.04, 0.07), (0, -0.075, 0.33), "lapis", (0.6, 0.9))]
    return p


# ----------------------------------------------------------------------------------------------------------------------- 004 djed
def djed():
    p = [box("base", (0.34, 0.24, 0.05), (0, 0, 0), "gold_dark"),
         prism("shaft", 8, 0.085, 0.5, (0, 0, 0.05), "lapis", 0.07)]
    for k in range(4):
        p.append(box(f"bar{k}", (0.3 - k * 0.012, 0.075, 0.042), (0, 0, 0.36 + k * 0.058), "gold" if k % 2 == 0 else "carn"))
    p.append(box("top", (0.12, 0.075, 0.05), (0, 0, 0.6), "gold"))
    p.append(box("band", (0.19, 0.19, 0.03), (0, 0, 0.12), "gold"))
    return p


# ----------------------------------------------------------------------------------------------------------------------- 005 palette du scribe
def palette():
    p = [box("slab", (0.56, 0.22, 0.05), (0, 0, 0), "sand"),
         box("edge_f", (0.56, 0.025, 0.07), (0, -0.1, 0), "gold"), box("edge_b", (0.56, 0.025, 0.07), (0, 0.1, 0), "gold"),
         box("end_l", (0.03, 0.22, 0.08), (-0.265, 0, 0), "gold_dark"), box("end_r", (0.03, 0.22, 0.08), (0.265, 0, 0), "gold_dark"),
         prism("ink_red", 10, 0.04, 0.035, (0.15, -0.02, 0.05), "red"), prism("ink_black", 10, 0.04, 0.035, (0.05, -0.02, 0.05), "black"),
         box("pen1", (0.34, 0.028, 0.026), (-0.12, 0.03, 0.05), "gold"), box("pen2", (0.3, 0.028, 0.026), (-0.1, -0.025, 0.05), "lapis")]
    return p


# ----------------------------------------------------------------------------------------------------------------------- 006 oudjat (oeil d'Horus)
def oudjat():
    disc = prism("disc", 16, 0.25, 0.05, (0, 0, 0), "gold", 0.25)
    lpm.rotate(disc, 90, "X"); lpm.move(disc, 0, 0.02, 0.33)
    p = [box("base", (0.22, 0.12, 0.05), (0, 0, 0), "gold_dark"), box("stem", (0.1, 0.06, 0.1), (0, 0, 0.04), "gold"), disc,
         blob("white", (0.34, 0.03, 0.14), (0, -0.045, 0.26), "white", 14, 6),
         blob("iris", (0.13, 0.04, 0.13), (0, -0.06, 0.265), "lapis", 12, 5),
         blob("pupil", (0.055, 0.046, 0.055), (0, -0.07, 0.3), "black", 8, 4),
         box("brow", (0.38, 0.03, 0.045), (0, -0.04, 0.42), "black"),
         box("tail", (0.07, 0.03, 0.12), (0.05, -0.04, 0.12), "black"),
         box("spiral", (0.14, 0.03, 0.045), (0.12, -0.04, 0.11), "black")]
    return p


# ----------------------------------------------------------------------------------------------------------------------- 007 vase canope (recette v6, palette de l'Aile)
def canopic():
    src = open(r"D:/dev/RelicRush/tools/blender/relic_canope_v6.py", encoding="utf-8").read()
    pre = src.split("ob = lpm.finish")[0]
    pre = re.sub(r"PAL = \[.*?\]\nP = lpm\.Palette\(PAL\)\n", "", pre, flags=re.S)
    for old, new in (('P["dark"]', 'P["black"]'), ('P["red"]', 'P["carn"]')):
        pre = pre.replace(old, new)
    ns = {"P": P}
    exec(pre, ns)
    return ns["parts"]


# ----------------------------------------------------------------------------------------------------------------------- 008 tyet (noeud d'Isis)
def tyet():
    p = [box("base", (0.2, 0.12, 0.03), (0, 0, 0), "gold_dark"),
         box("stem", (0.1, 0.07, 0.34), (0, 0, 0.03), "carn"),
         K.torus("loop", 0.095, 0.042, at=(0, 0, 0.5), color=c("carn"), seg=14, rseg=4, axis="y")]
    for s in (-1, 1):
        arm = box(f"arm{s}", (0.2, 0.07, 0.09), (s * 0.12, 0, 0.24), "carn")
        lpm.rotate(arm, s * 28, "Y", about=(0, 0, 0.3))
        tip = box(f"tip{s}", (0.07, 0.076, 0.1), (s * 0.235, 0, 0.17), "gold")
        lpm.rotate(tip, s * 28, "Y", about=(0, 0, 0.3))
        p += [arm, tip]
    p.append(box("band", (0.105, 0.076, 0.035), (0, 0, 0.12), "gold"))
    return p


# ----------------------------------------------------------------------------------------------------------------------- 009 sistre d'Hathor
def sistrum():
    p = [prism("handle", 8, 0.04, 0.22, (0, 0, 0), "gold", 0.035), prism("grip", 8, 0.05, 0.04, (0, 0, 0.07), "lapis", 0.05),
         blob("face", (0.15, 0.09, 0.16), (0, 0, 0.2), "gold"),
         blob("earL", (0.055, 0.05, 0.075), (-0.105, 0, 0.29), "gold", 8, 4), blob("earR", (0.055, 0.05, 0.075), (0.105, 0, 0.29), "gold", 8, 4),
         box("wigL", (0.045, 0.07, 0.14), (-0.085, 0.005, 0.18), "lapis"), box("wigR", (0.045, 0.07, 0.14), (0.085, 0.005, 0.18), "lapis"),
         box("eyeL", (0.03, 0.02, 0.02), (-0.03, -0.045, 0.3), "black"), box("eyeR", (0.03, 0.02, 0.02), (0.03, -0.045, 0.3), "black"),
         K.torus("arch", 0.14, 0.03, at=(0, 0, 0.5), color=c("gold"), seg=14, rseg=4, axis="y")]
    for k, z in enumerate((0.44, 0.5, 0.56)):
        p.append(box(f"rod{k}", (0.27, 0.035, 0.028), (0, 0, z - 0.014), "lapis" if k % 2 == 0 else "turq"))
    return p


# ----------------------------------------------------------------------------------------------------------------------- 010 statue d'Anubis (chacal assis)
def anubis_statue():
    p = [box("base", (0.34, 0.52, 0.05), (0, 0.02, 0), "gold_dark"),
         blob("body", (0.22, 0.3, 0.34), (0, 0.06, 0.05), "jackal", 10, 5),
         box("legL", (0.06, 0.06, 0.22), (-0.06, -0.11, 0.05), "jackal"), box("legR", (0.06, 0.06, 0.22), (0.06, -0.11, 0.05), "jackal"),
         blob("head", (0.15, 0.2, 0.15), (0, -0.12, 0.34), "jackal", 10, 5),
         box("snout", (0.075, 0.16, 0.07), (0, -0.25, 0.37), "jackal", (0.7, 0.7)),
         box("earL", (0.045, 0.035, 0.17), (-0.05, -0.08, 0.44), "jackal", (0.6, 1.0)), box("earR", (0.045, 0.035, 0.17), (0.05, -0.08, 0.44), "jackal", (0.6, 1.0)),
         prism("collar", 10, 0.1, 0.05, (0, -0.06, 0.29), "gold", 0.085),
         box("eyeL", (0.025, 0.02, 0.02), (-0.045, -0.2, 0.43), "gold"), box("eyeR", (0.025, 0.02, 0.02), (0.045, -0.2, 0.43), "gold"),
         box("nose", (0.04, 0.03, 0.035), (0, -0.325, 0.395), "black"),
         box("tail", (0.05, 0.22, 0.05), (0, 0.27, 0.06), "jackal")]
    return p


# ----------------------------------------------------------------------------------------------------------------------- 011 livre des morts (papyrus déroulé)
def book_dead():
    p = [box("base", (0.5, 0.18, 0.03), (0, 0, 0), "gold_dark"),
         prism("rollL", 10, 0.055, 0.42, (-0.2, 0, 0.03), "cream", 0.055), prism("rollR", 10, 0.055, 0.42, (0.2, 0, 0.03), "cream", 0.055),
         prism("capLb", 10, 0.065, 0.03, (-0.2, 0, 0.03), "gold", 0.065), prism("capLt", 10, 0.065, 0.03, (-0.2, 0, 0.42), "gold", 0.065),
         prism("capRb", 10, 0.065, 0.03, (0.2, 0, 0.03), "gold", 0.065), prism("capRt", 10, 0.065, 0.03, (0.2, 0, 0.42), "gold", 0.065),
         box("sheet", (0.34, 0.012, 0.38), (0, 0, 0.05), "cream")]
    cols = ("black", "carn", "lapis", "black", "carn")
    for k, z in enumerate((0.1, 0.17, 0.24, 0.31, 0.38)):
        p.append(box(f"line{k}", (0.26 - (k % 2) * 0.06, 0.016, 0.028), (-(k % 2) * 0.03, -0.004, z), cols[k]))
    p.append(box("vignette", (0.12, 0.016, 0.07), (0, -0.004, 0.43 - 0.06), "gold"))
    return p


# ----------------------------------------------------------------------------------------------------------------------- 012 cartouche royal
def cartouche():
    p = [box("foot", (0.22, 0.12, 0.03), (0, 0, 0), "gold_dark"),
         lpm.plate("ring", 0.28, 0.5, 0.05, corner=0.13, at=(0, 0, 0.03), color=c("gold"), corner_cuts=3),
         lpm.plate("inner", 0.2, 0.42, 0.058, corner=0.09, at=(0, 0, 0.07), color=c("cream"), corner_cuts=3),
         box("bar", (0.36, 0.06, 0.04), (0, 0, 0.1), "gold")]
    for k, (z, col, w) in enumerate(((0.2, "lapis", 0.1), (0.29, "carn", 0.07), (0.38, "lapis", 0.1), (0.47, "black", 0.06))):
        p.append(box(f"g{k}", (w, 0.066, 0.045), (0, -0.003, z), col))
    return p


# ----------------------------------------------------------------------------------------------------------------------- 013 pierre de Rosette
def rosetta():
    slab = lpm.sweep("stone", [(-0.2, 0), (0.2, 0), (0.2, 0.4), (0.13, 0.5), (-0.04, 0.53), (-0.2, 0.36)], 0.13, at=(0, 0, 0.03), color=c("stone"), axis="y")
    p = [box("base", (0.36, 0.2, 0.03), (0, 0, 0), "gold_dark"), slab]
    for k, (z, col, w) in enumerate(((0.07, "cream", 0.3), (0.13, "sand", 0.3), (0.19, "cream", 0.3), (0.28, "sand", 0.3), (0.34, "cream", 0.28), (0.4, "sand", 0.2))):
        p.append(box(f"l{k}", (w, 0.016, 0.03), (0.0, -0.066, z + 0.03), col))
    p.append(box("crack", (0.03, 0.02, 0.2), (0.12, -0.066, 0.3), "black"))
    return p


# ----------------------------------------------------------------------------------------------------------------------- 014 sceptres crosse et fléau
def crook_flail():
    def rod(name, length, col_a, col_b, n=5, r=0.034):
        out = []
        for k in range(n):
            out.append(prism(f"{name}{k}", 8, r, length / n + 0.001, (0, 0, k * length / n), col_a if k % 2 == 0 else col_b, r))
        return out

    crook = rod("crook", 0.62, "gold", "lapis")
    crook.append(K.torus("hook", 0.075, 0.032, at=(0.075, 0, 0.62), color=c("gold"), seg=12, rseg=4, axis="y"))
    crook.append(blob("knob", (0.08, 0.08, 0.08), (0, 0, 0.62), "carn", 8, 4))
    flail = rod("flail", 0.5, "gold", "carn")
    flail.append(blob("fh", (0.07, 0.07, 0.07), (0, 0, 0.5), "gold", 8, 4))
    for k in range(2):
        for j in range(3):
            flail.append(box(f"bead{k}{j}", (0.05, 0.05, 0.065), ((k - 0.5) * 0.09 + 0.025 * j, 0, 0.44 - j * 0.075), "lapis" if j % 2 == 0 else "carn"))
    for o in crook:
        lpm.rotate(o, 12, "Y", about=(0, 0, 0))
        lpm.move(o, -0.03, 0, 0.03)
    for o in flail:
        lpm.rotate(o, -14, "Y", about=(0, 0, 0))
        lpm.move(o, 0.03, 0.0, 0.03)
    return [box("base", (0.3, 0.14, 0.03), (0, 0, 0), "gold_dark"), box("tie", (0.1, 0.07, 0.05), (0, 0, 0.14), "turq")] + crook + flail


# ----------------------------------------------------------------------------------------------------------------------- 015 pectoral
def pectoral():
    plate = lpm.sweep("plate", [(-0.3, 0), (0.3, 0), (0.25, 0.34), (-0.25, 0.34)], 0.05, at=(0, 0, 0.12), color=c("gold"), axis="y")
    p = [box("foot", (0.3, 0.12, 0.04), (0, 0, 0), "gold_dark"), box("stem", (0.08, 0.06, 0.1), (0, 0, 0.04), "gold"), plate,
         lpm.sweep("frame", [(-0.26, 0.02), (0.26, 0.02), (0.21, 0.3), (-0.21, 0.3)], 0.058, at=(0, 0, 0.12), color=c("lapis"), axis="y"),
         blob("scarab", (0.17, 0.06, 0.15), (0, -0.04, 0.2), "turq", 10, 5), blob("gem", (0.06, 0.07, 0.05), (0, -0.07, 0.24), "carn", 8, 3)]
    sun = prism("sun", 12, 0.05, 0.05, (0, 0, 0), "carn", 0.05)
    lpm.rotate(sun, 90, "X")
    lpm.move(sun, 0, -0.04, 0.37)
    p.append(sun)
    for s in (-1, 1):
        for k, col in enumerate(("gold", "lapis", "turq")):
            p.append(box(f"wing{s}{k}", (0.12 - k * 0.012, 0.062, 0.04), (s * 0.15, 0.0, 0.2 + k * 0.045), col))
    for k in range(7):
        p.append(blob(f"drop{k}", (0.04, 0.04, 0.07), (-0.24 + k * 0.08, 0.0, 0.07), "carn" if k % 2 else "lapis", 6, 3))
    return p


# ----------------------------------------------------------------------------------------------------------------------- 016 sceptre ouas
def was():
    p = [prism("shaft", 8, 0.03, 0.62, (0, 0, 0.1), "turq", 0.025), prism("band", 8, 0.04, 0.04, (0, 0, 0.34), "gold", 0.04), prism("band2", 8, 0.038, 0.03, (0, 0, 0.5), "gold", 0.038),
         blob("head", (0.11, 0.2, 0.12), (0, -0.03, 0.66), "gold", 10, 5),
         box("snout", (0.055, 0.15, 0.055), (0, -0.17, 0.7), "gold", (0.6, 0.7)),
         box("earL", (0.045, 0.03, 0.14), (-0.03, 0.03, 0.7), "gold", (0.6, 0.9)), box("earR", (0.045, 0.03, 0.14), (0.03, 0.03, 0.7), "gold", (0.6, 0.9)),
         box("eyeL", (0.02, 0.02, 0.02), (-0.04, -0.1, 0.74), "black"), box("eyeR", (0.02, 0.02, 0.02), (0.04, -0.1, 0.74), "black"),
         box("nose", (0.035, 0.03, 0.035), (0, -0.25, 0.71), "black")]
    for s in (-1, 1):
        prong = box(f"fork{s}", (0.04, 0.04, 0.16), (0, 0, 0), "gold")
        lpm.rotate(prong, s * 14, "Y", about=(0, 0, 0))
        lpm.move(prong, s * 0.012, 0, 0.0)
        p.append(prong)
    return p


# ----------------------------------------------------------------------------------------------------------------------- 017 masque de Toutânkhamon
def nemes_dome(hz, name="nemes"):
    D = [(0.116, hz + 0.153), (0.126, hz + 0.185), (0.122, hz + 0.217), (0.102, hz + 0.245), (0.062, hz + 0.265), (0.0, hz + 0.277)]
    dome = lpm.lathe(name, D, segments=10, color=c("lapis"))
    for row, col in enumerate(("gold", "lapis", "gold", "lapis", "gold")):
        lo, hi = D[row][1], D[row + 1][1]
        lpm.paint(dome, c(col), where=lambda cc, n, i, a=lo, b=hi: a - 1e-6 <= cc.z <= b + 1e-6)
    return dome


def mask_tut():
    hz = 0.26
    p = [box("stand", (0.46, 0.34, 0.04), (0, 0, 0), "gold_dark"),
         lpm.lathe("collar", [(0, 0.04), (0.24, 0.04), (0.26, 0.08), (0.2, 0.16), (0.11, 0.2), (0, 0.2)], segments=12, color=c("gold")),
         prism("ring_l", 12, 0.232, 0.022, (0, 0, 0.075), "lapis", 0.228), prism("ring_t", 12, 0.2, 0.022, (0, 0, 0.115), "turq", 0.196),
         prism("neck", 10, 0.09, 0.1, (0, 0, 0.18), "gold", 0.085),
         blob("head", (0.21, 0.205, 0.25), (0, 0, hz), "gold"), nemes_dome(hz),
         prism("headband", 10, 0.124, 0.024, (0, 0, hz + 0.147), "gold", 0.124),
         box("uraeus", (0.03, 0.026, 0.05), (0, -0.118, hz + 0.157), "gold_dark", (0.5, 0.8)),
         box("nose", (0.04, 0.07, 0.06), (0, -0.098, hz + 0.06), "gold", (0.4, 0.6)),
         box("mouth", (0.056, 0.03, 0.016), (0, -0.082, hz + 0.03), "carn"),
         box("beard", (0.05, 0.05, 0.12), (0, -0.09, hz - 0.1), "lapis", (0.55, 0.9))]
    for s in (-1, 1):
        p.append(box(f"eye{s}", (0.044, 0.03, 0.03), (s * 0.044, -0.082, hz + 0.125), "black"))
        p.append(box(f"kohl{s}", (0.04, 0.026, 0.012), (s * 0.09, -0.07, hz + 0.132), "black"))
        for k in range(4):
            p.append(box(f"lap{s}{k}", (0.07, 0.09, 0.05), (s * 0.118, -0.01, hz + 0.145 - (k + 1) * 0.05), "gold" if k % 2 == 0 else "lapis"))
    return p


# ----------------------------------------------------------------------------------------------------------------------- 018 buste de Néfertiti
def nefertiti():
    hz = 0.3
    p = [box("stand", (0.42, 0.3, 0.04), (0, 0, 0), "gold_dark"),
         lpm.lathe("shoulders", [(0, 0.04), (0.2, 0.04), (0.22, 0.09), (0.17, 0.16), (0.07, 0.2), (0, 0.2)], segments=12, color=c("sand")),
         prism("collar1", 12, 0.205, 0.026, (0, 0, 0.1), "carn", 0.2), prism("collar2", 12, 0.18, 0.026, (0, 0, 0.14), "turq", 0.172), prism("collar3", 12, 0.15, 0.024, (0, 0, 0.17), "gold", 0.13),
         prism("neck", 10, 0.05, 0.2, (0, 0, 0.18), "sand", 0.042),
         blob("head", (0.17, 0.19, 0.22), (0, 0, hz), "sand"),
         prism("crown", 10, 0.085, 0.26, (0, 0, hz + 0.13), "lapis", 0.115),
         prism("crown_top", 10, 0.116, 0.03, (0, 0, hz + 0.39), "lapis_dark", 0.116),
         prism("band", 10, 0.092, 0.03, (0, 0, hz + 0.12), "gold", 0.092),
         box("uraeus", (0.025, 0.026, 0.07), (0, -0.095, hz + 0.145), "gold", (0.5, 0.8)),
         box("nose", (0.03, 0.06, 0.05), (0, -0.088, hz + 0.05), "sand", (0.4, 0.6)),
         box("mouth", (0.045, 0.026, 0.014), (0, -0.075, hz + 0.022), "carn"),
         box("browL", (0.05, 0.02, 0.012), (-0.04, -0.076, hz + 0.118), "black"), box("browR", (0.05, 0.02, 0.012), (0.04, -0.076, hz + 0.118), "black"),
         box("eyeL", (0.036, 0.024, 0.02), (-0.04, -0.078, hz + 0.1), "black"), box("eyeR", (0.036, 0.024, 0.02), (0.04, -0.078, hz + 0.1), "black")]
    return p


# ----------------------------------------------------------------------------------------------------------------------- 019 sarcophage doré
def sarcophagus():
    p = [box("base", (0.4, 0.3, 0.04), (0, 0, 0), "gold_dark"),
         lpm.lathe("body", [(0, 0.04), (0.1, 0.04), (0.13, 0.25), (0.145, 0.5), (0.125, 0.64), (0, 0.64)], segments=10, color=c("gold")),
         prism("band1", 10, 0.123, 0.04, (0, 0, 0.1), "lapis", 0.126), prism("band2", 10, 0.14, 0.04, (0, 0, 0.3), "lapis", 0.141), prism("band3", 10, 0.142, 0.03, (0, 0, 0.4), "turq", 0.142),
         blob("head", (0.21, 0.2, 0.24), (0, 0, 0.6), "gold"), nemes_dome(0.6 - 0.0),
         box("armL", (0.12, 0.04, 0.05), (-0.04, -0.142, 0.47), "lapis"), box("armR", (0.12, 0.04, 0.05), (0.04, -0.142, 0.47), "lapis"),
         box("crook", (0.03, 0.04, 0.2), (-0.075, -0.168, 0.4), "carn"), box("flail", (0.03, 0.04, 0.2), (0.075, -0.168, 0.4), "carn"),
         box("nose", (0.04, 0.07, 0.06), (0, -0.098, 0.66), "gold", (0.4, 0.6)), box("mouth", (0.056, 0.03, 0.016), (0, -0.082, 0.63), "carn")]
    for s in (-1, 1):
        p.append(box(f"eye{s}", (0.044, 0.03, 0.03), (s * 0.044, -0.082, 0.725), "black"))
        for k in range(4):
            p.append(box(f"lap{s}{k}", (0.07, 0.09, 0.05), (s * 0.118, -0.01, 0.745 - (k + 1) * 0.05), "gold" if k % 2 == 0 else "lapis"))
    return p


# ----------------------------------------------------------------------------------------------------------------------- 020 barque solaire
def barque():
    hull = lpm.sweep("hull", [(-0.42, 0.14), (-0.34, 0.03), (0, 0.0), (0.34, 0.03), (0.42, 0.14), (0.37, 0.2), (0, 0.09), (-0.37, 0.2)], 0.17, at=(0, 0, 0.06), color=c("gold"), axis="y")
    p = [box("stand", (0.5, 0.2, 0.06), (0, 0, 0), "gold_dark"), hull,
         box("deck", (0.62, 0.15, 0.03), (0, 0, 0.14), "lapis"),
         box("cabin", (0.18, 0.13, 0.15), (0, 0, 0.17), "cream"), box("roof", (0.22, 0.17, 0.035), (0, 0, 0.32), "gold"),
         box("bow", (0.07, 0.1, 0.18), (-0.4, 0, 0.18), "gold", (0.7, 1.0)), box("stern", (0.07, 0.1, 0.18), (0.4, 0, 0.18), "gold", (0.7, 1.0)),
         blob("bow_tip", (0.09, 0.1, 0.07), (-0.41, 0, 0.34), "turq", 8, 4), blob("stern_tip", (0.09, 0.1, 0.07), (0.41, 0, 0.34), "turq", 8, 4)]
    sun = prism("sun", 12, 0.075, 0.04, (0, 0, 0), "carn", 0.075)
    lpm.rotate(sun, 90, "X")
    lpm.move(sun, 0, 0.0, 0.43)
    p.append(sun)
    p.append(box("sun_stem", (0.04, 0.04, 0.1), (0, 0, 0.34), "gold"))
    for s in (-1, 1):
        for x in (-0.18, 0.0, 0.18):
            p.append(box(f"oar{s}{x}", (0.03, 0.18, 0.03), (x, s * 0.14, 0.1), "turq"))
    return p


# ----------------------------------------------------------------------------------------------------------------------- 021 pschent (double couronne)
def pschent():
    p = [box("stand", (0.34, 0.34, 0.04), (0, 0, 0), "gold_dark"),
         lpm.lathe("red_base", [(0, 0.04), (0.13, 0.04), (0.14, 0.1), (0.12, 0.18), (0, 0.18)], segments=10, color=c("red")),
         prism("band", 10, 0.145, 0.03, (0, 0, 0.04), "gold", 0.145),
         lpm.lathe("white", [(0.085, 0.16), (0.1, 0.24), (0.11, 0.34), (0.1, 0.44), (0.065, 0.5), (0.03, 0.53), (0, 0.54)], segments=10, color=c("white")),
         box("spike", (0.04, 0.04, 0.22), (0, 0.09, 0.16), "red", (0.5, 0.5)),
         box("curl_stem", (0.035, 0.035, 0.12), (0, -0.115, 0.2), "red"),
         K.torus("curl", 0.045, 0.02, at=(0, -0.12, 0.34), color=c("red"), seg=10, rseg=4, axis="y"),
         box("uraeus", (0.04, 0.04, 0.06), (0, -0.14, 0.14), "gold", (0.5, 0.8)),
         prism("white_band", 10, 0.103, 0.025, (0, 0, 0.3), "gold", 0.103)]
    return p


# ----------------------------------------------------------------------------------------------------------------------- 022 oeil de Rê
def eye_ra():
    disc = prism("disc", 16, 0.27, 0.06, (0, 0, 0), "gold", 0.27)
    lpm.rotate(disc, 90, "X")
    lpm.move(disc, 0, 0.03, 0.34)
    rim = K.torus("rim", 0.26, 0.03, at=(0, -0.0, 0.34), color=c("turq"), seg=16, rseg=4, axis="y")
    p = [box("base", (0.26, 0.14, 0.05), (0, 0, 0), "gold_dark"), box("stem", (0.1, 0.07, 0.1), (0, 0, 0.04), "gold"), disc, rim,
         blob("white", (0.38, 0.03, 0.17), (0, -0.05, 0.255), "white", 14, 6), blob("iris", (0.15, 0.04, 0.15), (0, -0.065, 0.26), "carn", 12, 5),
         blob("pupil", (0.06, 0.046, 0.06), (0, -0.075, 0.3), "black", 8, 4),
         box("brow", (0.44, 0.03, 0.05), (0, -0.045, 0.46), "black"),
         blob("cobra_c", (0.08, 0.05, 0.14), (0, -0.04, 0.6), "gold", 8, 4), blob("cobra_c_head", (0.06, 0.05, 0.06), (0, -0.045, 0.72), "gold", 8, 4)]
    for s in (-1, 1):
        p.append(blob(f"cobra{s}", (0.07, 0.05, 0.12), (s * 0.22, -0.04, 0.5), "gold", 8, 4))
        p.append(blob(f"cobra_h{s}", (0.055, 0.05, 0.055), (s * 0.22, -0.045, 0.6), "gold", 8, 4))
    return p


# ----------------------------------------------------------------------------------------------------------------------- 023 plume de Maât
def feather_maat():
    feather = lpm.sweep("feather", [(0, 0), (0.07, 0.1), (0.09, 0.3), (0.06, 0.5), (0, 0.64), (-0.06, 0.5), (-0.09, 0.3), (-0.07, 0.1)], 0.045, at=(0, 0, 0.14), color=c("white"), axis="y")
    p = [box("stand", (0.3, 0.3, 0.04), (0, 0, 0), "gold_dark"),
         lpm.lathe("cup", [(0, 0.04), (0.1, 0.04), (0.12, 0.1), (0.14, 0.15), (0.0, 0.15)], segments=10, color=c("gold")),
         prism("cup_ring", 10, 0.135, 0.03, (0, 0, 0.12), "lapis", 0.14),
         feather, box("rib", (0.02, 0.052, 0.62), (0, 0, 0.14), "gold"),
         box("grip", (0.05, 0.06, 0.08), (0, 0, 0.14), "turq")]
    for k, (z, w) in enumerate(((0.3, 0.14), (0.42, 0.12), (0.54, 0.09))):
        p.append(box(f"bar{k}", (w, 0.052, 0.02), (0, 0, z), "sand"))
    return p


# ----------------------------------------------------------------------------------------------------------------------- 024 livre de Thot
def book_thoth():
    p = [box("stand", (0.4, 0.26, 0.04), (0, 0, 0), "gold_dark"),
         box("pages", (0.34, 0.1, 0.5), (0.0, 0.0, 0.04), "cream"),
         box("cover", (0.38, 0.03, 0.54), (0, -0.065, 0.03), "lapis"), box("back", (0.38, 0.03, 0.54), (0, 0.065, 0.03), "lapis_dark"),
         box("spine", (0.04, 0.16, 0.54), (-0.19, 0, 0.03), "gold"),
         box("plate", (0.22, 0.012, 0.3), (0.0, -0.088, 0.16), "gold"),
         blob("ibis_body", (0.1, 0.012, 0.1), (0, -0.1, 0.19), "white", 10, 5), blob("ibis_head", (0.055, 0.014, 0.055), (0.02, -0.101, 0.27), "white", 8, 4),
         box("beak", (0.02, 0.014, 0.1), (0.07, -0.102, 0.255), "black", (0.4, 1.0)), box("legs", (0.02, 0.014, 0.09), (0.0, -0.1, 0.1), "black"),
         box("clasp", (0.05, 0.02, 0.08), (0.19, -0.075, 0.28), "carn")]
    for sx in (-1, 1):
        for z in (0.03, 0.51):
            p.append(box(f"corner{sx}{z}", (0.07, 0.036, 0.07), (sx * 0.17, -0.065, z), "gold"))
    return p


RECIPES = {"scarab": scarab, "ankh": ankh, "ushabti": ushabti, "djed": djed, "palette": palette, "oudjat": oudjat, "canopic": canopic, "tyet": tyet,
           "sistrum": sistrum, "anubis_statue": anubis_statue, "book_dead": book_dead, "cartouche": cartouche, "rosetta": rosetta, "crook_flail": crook_flail, "pectoral": pectoral, "was": was,
           "mask_tut": mask_tut, "nefertiti": nefertiti, "sarcophagus": sarcophagus, "barque": barque, "pschent": pschent, "eye_ra": eye_ra, "feather_maat": feather_maat, "book_thoth": book_thoth}
BUDGET = 1800


def run(names=None):
    names = names or list(RECIPES)
    K.clear(f"REL_EGY_")
    built = []
    for n in names:
        built.append(K.done(n, RECIPES[n](), BUDGET).name)
    K.lay_out(built)
    return K.report(built)


def export(names=None):
    names = names or [o.name for o in bpy.data.objects if o.name.startswith("REL_EGY_")]
    return K.export_all("EGY", names)
