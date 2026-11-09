"""Monstres des Fouilles d'Égypte (style « chunky et assumé », voir relic_kit3) : scarabée, momie, momie lourde, boss Anubis.
Chaque monstre = un corps + (pour les humanoïdes) deux bras SÉPARÉS : le client les fait pivoter (marche, annonce d'un coup). Repère commun du monstre conservé (pieds à z = 0, avant = -Y).
Usage (Blender live via MCP) :
    exec(open(r"D:/dev/RelicRush/tools/blender/monsters_egy.py", encoding="utf-8").read())
    print(run()); print(export())"""
import importlib, math, sys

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


def wrap_stripes(ob, step, a, b, axis="z"):
    """Bandelettes : bandes alternées de deux couleurs sur toute la pièce."""
    if axis == "z":
        lpm.paint(ob, c(a), where=lambda cc, n, i: int(max(cc.z, 0) / step) % 2 == 0)
        lpm.paint(ob, c(b), where=lambda cc, n, i: int(max(cc.z, 0) / step) % 2 == 1)
    else:
        lpm.paint(ob, c(a), where=lambda cc, n, i: int(abs(cc.y) / step) % 2 == 0)
        lpm.paint(ob, c(b), where=lambda cc, n, i: int(abs(cc.y) / step) % 2 == 1)


# ----------------------------------------------------------------------------------------------------------------------- scarabée ennemi
def scarab():
    p = [blob("shell", (0.72, 0.74, 0.36), (0, 0.1, 0.1), "lapis_dark", 10, 5),
         box("ridge", (0.05, 0.62, 0.04), (0, 0.1, 0.45), "gold"),
         box("stripe1", (0.5, 0.04, 0.04), (0, -0.0, 0.41), "gold"), box("stripe2", (0.46, 0.04, 0.04), (0, 0.24, 0.4), "gold"),
         blob("pron", (0.5, 0.3, 0.28), (0, -0.22, 0.1), "jackal", 10, 4),
         blob("head", (0.3, 0.26, 0.2), (0, -0.42, 0.08), "black", 8, 4),
         box("eyeL", (0.07, 0.05, 0.06), (-0.1, -0.53, 0.2), "carn"), box("eyeR", (0.07, 0.05, 0.06), (0.1, -0.53, 0.2), "carn"),
         box("mandL", (0.06, 0.2, 0.06), (-0.08, -0.62, 0.1), "gold", (0.5, 1.0)), box("mandR", (0.06, 0.2, 0.06), (0.08, -0.62, 0.1), "gold", (0.5, 1.0))]
    for s in (-1, 1):
        for y in (-0.22, 0.05, 0.3):
            p.append(box(f"leg{s}{y}", (0.3, 0.07, 0.07), (s * 0.33, y, 0.14), "black"))
            p.append(box(f"foot{s}{y}", (0.07, 0.08, 0.14), (s * 0.5, y, 0.0), "gold_dark"))
    return {"body": p}


# ----------------------------------------------------------------------------------------------------------------------- momie (et momie lourde)
def mummy(heavy=False):
    sh = 0.3 if heavy else 0.22            # demi-largeur d'épaules
    tw = 0.46 if heavy else 0.36
    skin1, skin2 = ("sand", "stone") if heavy else ("cream", "sand")
    body = []
    for s in (-1, 1):
        leg = prism(f"leg{s}", 8, 0.085 if heavy else 0.072, 0.4, (s * (0.1 if heavy else 0.075), 0, 0), skin1, 0.075 if heavy else 0.064)
        wrap_stripes(leg, 0.07, skin1, skin2)
        body += [leg, box(f"foot{s}", (0.12, 0.2, 0.05), (s * (0.1 if heavy else 0.075), -0.04, 0), skin2)]
    pelvis = blob("pelvis", (tw * 0.9, 0.22, 0.15), (0, 0, 0.36), skin1)
    torso = blob("torso", (tw, 0.24, 0.38), (0, -0.01, 0.44), skin1)
    wrap_stripes(torso, 0.07, skin1, skin2)
    lpm.rotate(torso, 12, "X", about=(0, 0, 0.4))
    head = blob("head", (0.21, 0.21, 0.23), (0, -0.09, 0.73), skin1)
    wrap_stripes(head, 0.06, skin1, skin2)
    body += [pelvis, torso, head,
             box("eyeL", (0.045, 0.03, 0.04), (-0.05, -0.185, 0.83), "carn"), box("eyeR", (0.045, 0.03, 0.04), (0.05, -0.185, 0.83), "carn"),
             box("mouth", (0.09, 0.03, 0.02), (0, -0.185, 0.76), "black"),
             box("strip1", (0.03, 0.014, 0.16), (-0.13, -0.13, 0.4), skin2), box("strip2", (0.03, 0.014, 0.18), (0.12, -0.12, 0.38), skin2),
             box("strip3", (0.1, 0.012, 0.13), (0.0, 0.03, 0.7), skin2), box("strip4", (0.04, 0.012, 0.2), (0.05, 0.12, 0.45), skin2)]
    if heavy:
        body += [blob("padL", (0.2, 0.18, 0.12), (-0.27, -0.02, 0.7), "gold", 8, 4), blob("padR", (0.2, 0.18, 0.12), (0.27, -0.02, 0.7), "gold", 8, 4),
                 prism("belt", 10, 0.21, 0.05, (0, 0, 0.35), "gold", 0.2),
                 box("plate", (0.3, 0.05, 0.22), (0, -0.13, 0.48), "gold"), blob("scarab", (0.1, 0.05, 0.08), (0, -0.16, 0.52), "lapis", 8, 4),
                 box("mask", (0.2, 0.05, 0.22), (0, -0.19, 0.74), "gold"), box("maskeyeL", (0.05, 0.04, 0.035), (-0.05, -0.215, 0.83), "carn"), box("maskeyeR", (0.05, 0.04, 0.035), (0.05, -0.215, 0.83), "carn")]
        for s in (-1, 1):
            body.append(prism(f"guard{s}", 8, 0.1, 0.12, (s * 0.1, 0, 0.1), "gold", 0.09))
    arms = {}
    for s, name in ((-1, "armL"), (1, "armR")):
        x = s * sh
        arm = [box("upper", (0.085, 0.24, 0.085), (x, -0.17, 0.665), skin1), box("fore", (0.08, 0.22, 0.08), (x, -0.4, 0.655), skin1),
               blob("hand", (0.11, 0.12, 0.1), (x, -0.54, 0.64), skin2, 8, 4), box("dangle", (0.03, 0.014, 0.12), (x, -0.42, 0.56), skin2)]
        if heavy:
            arm.append(prism("fist_guard", 8, 0.065, 0.06, (x, -0.0, 0.64), "gold", 0.065))
            lpm.rotate(arm[-1], 90, "X", about=(x, 0, 0.67))
        for o in arm[:2]:
            wrap_stripes(o, 0.07, skin1, skin2, axis="y")
        arms[name] = arm
    out = {"body": body}
    out.update(arms)
    return out


# ----------------------------------------------------------------------------------------------------------------------- Anubis (boss)
def anubis():
    body = []
    for s in (-1, 1):
        body += [prism(f"leg{s}", 8, 0.09, 0.42, (s * 0.1, 0, 0), "jackal", 0.075),
                 prism(f"greave{s}", 8, 0.098, 0.07, (s * 0.1, 0, 0.1), "gold", 0.098), prism(f"greave2{s}", 8, 0.085, 0.05, (s * 0.1, 0, 0.3), "gold", 0.085),
                 box(f"foot{s}", (0.14, 0.24, 0.05), (s * 0.1, -0.06, 0), "gold_dark")]
    kilt = lpm.lathe("kilt", [(0.0, 0.3), (0.2, 0.3), (0.255, 0.4), (0.23, 0.52), (0.0, 0.52)], segments=10, color=c("white"))
    lpm.paint(kilt, c("gold"), where=lambda cc, n, i: int(max(cc.z - 0.3, 0) / 0.044) % 2 == 1)
    torso = blob("torso", (0.42, 0.26, 0.36), (0, 0, 0.5), "jackal")
    body += [kilt, torso, prism("belt", 10, 0.215, 0.05, (0, 0, 0.5), "gold", 0.205),
             box("plate", (0.17, 0.04, 0.2), (0, -0.135, 0.56), "gold", (1.0, 1.0)), blob("scarab", (0.1, 0.05, 0.09), (0, -0.16, 0.63), "lapis", 8, 4),
             prism("collar", 12, 0.19, 0.06, (0, 0, 0.76), "gold", 0.13), prism("collar2", 12, 0.15, 0.04, (0, 0, 0.81), "lapis", 0.11),
             blob("padL", (0.22, 0.22, 0.17), (-0.28, 0, 0.84), "gold", 8, 4), blob("padR", (0.22, 0.22, 0.17), (0.28, 0, 0.84), "gold", 8, 4),
             blob("skull", (0.27, 0.32, 0.27), (0, -0.04, 0.84), "jackal"),
             box("snout", (0.14, 0.34, 0.12), (0, -0.28, 0.88), "jackal", (0.6, 0.7)), box("jaw", (0.1, 0.26, 0.05), (0, -0.25, 0.85), "black"), box("nose", (0.08, 0.06, 0.07), (0, -0.45, 0.92), "black"),
             box("earL", (0.1, 0.05, 0.32), (-0.09, 0.05, 1.0), "jackal", (0.35, 1.0)), box("earR", (0.1, 0.05, 0.32), (0.09, 0.05, 1.0), "jackal", (0.35, 1.0)),
             box("eyeL", (0.07, 0.04, 0.05), (-0.085, -0.2, 1.0), "gold"), box("eyeR", (0.07, 0.04, 0.05), (0.085, -0.2, 1.0), "gold"),
             box("lapL", (0.05, 0.1, 0.22), (-0.17, 0.04, 0.78), "lapis"), box("lapR", (0.05, 0.1, 0.22), (0.17, 0.04, 0.78), "lapis")]
    halo = prism("halo", 16, 0.27, 0.03, (0, 0, 0), "gold", 0.27)
    lpm.rotate(halo, 90, "X")
    lpm.move(halo, 0, 0.22, 0.98)
    inner = prism("halo_in", 16, 0.2, 0.034, (0, 0, 0), "carn", 0.2)
    lpm.rotate(inner, 90, "X")
    lpm.move(inner, 0, 0.22, 0.98)
    body += [halo, inner, box("tail", (0.06, 0.26, 0.06), (0, 0.24, 0.48), "jackal")]
    arms = {}
    for s, name in ((-1, "armL"), (1, "armR")):
        x = s * 0.32
        arm = [box("upper", (0.1, 0.1, 0.26), (x, -0.02, 0.6), "jackal"), box("fore", (0.09, 0.11, 0.24), (x, -0.07, 0.38), "jackal"),
               prism("bracer", 8, 0.07, 0.09, (x, -0.07, 0.34), "gold", 0.065), blob("hand", (0.11, 0.1, 0.11), (x, -0.1, 0.24), "jackal", 8, 4)]
        for k in range(3):
            arm.append(box(f"claw{k}", (0.025, 0.03, 0.07), (x + (k - 1) * 0.035, -0.14, 0.2), "black", (0.4, 0.4)))
        if name == "armR":
            staff = prism("staff", 8, 0.026, 1.25, (x + 0.02, -0.14, 0.02), "turq", 0.024)
            sband = prism("staff_band", 8, 0.04, 0.05, (x + 0.02, -0.14, 0.5), "gold", 0.04)
            shead = blob("staff_head", (0.12, 0.2, 0.13), (x + 0.02, -0.16, 1.24), "gold", 8, 4)
            ssnout = box("staff_snout", (0.06, 0.12, 0.06), (x + 0.02, -0.3, 1.27), "gold", (0.6, 0.7))
            sears = [box("staff_ear1", (0.05, 0.03, 0.12), (x + 0.0, -0.1, 1.33), "gold", (0.5, 1.0)), box("staff_ear2", (0.05, 0.03, 0.12), (x + 0.04, -0.1, 1.33), "gold", (0.5, 1.0))]
            fork = [box("fork1", (0.03, 0.03, 0.12), (x + 0.0, -0.14, -0.1), "gold"), box("fork2", (0.03, 0.03, 0.12), (x + 0.04, -0.14, -0.1), "gold")]
            arm += [staff, sband, shead, ssnout] + sears
        arms[name] = arm
    out = {"body": body}
    out.update(arms)
    return out


RECIPES = {"scarab": scarab, "mummy": lambda: mummy(False), "heavy_mummy": lambda: mummy(True), "anubis": anubis}
BUDGET = 3000


def run(names=None):
    names = names or list(RECIPES)
    K.clear("MON_EGY_")
    built = []
    for idx, n in enumerate(names):
        groups = RECIPES[n]()
        for part_name, parts in groups.items():
            ob = K.done(f"{n}_{part_name}", parts, BUDGET, rig=True, z_range=(0.0, 1.2))
            ob.location = (idx * 3.0, 0, 0)
            built.append(ob.name)
    return K.report(built)


def export(names=None):
    names = names or [o.name for o in bpy.data.objects if o.name.startswith("MON_EGY_")]
    return K.export_all("EGY", names, tag="monsters")
