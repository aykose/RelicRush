"""Monstres des Fouilles CLASSIQUES, « Les Réserves du musée » (style « chunky et assumé », voir relic_kit3) : buste animé, armure vivante, statue de marbre, boss Conservateur Fantôme.
Chaque monstre = un corps + (pour les humanoïdes) deux bras SÉPARÉS : le client les fait pivoter (marche, annonce d'un coup). Repère commun du monstre conservé (pieds à z = 0, avant = -Y).
Palette de l'Aile Classique (CLA) ; ton « sérieux sans être trop sombre » : marbre, bois, bronze, un peu d'or, yeux rouges discrets.
Usage (Blender live via MCP) :
    exec(open(r"D:/dev/RelicRush/tools/blender/monsters_cla.py", encoding="utf-8").read())
    print(run()); print(export())"""
import bpy, importlib, math, sys

sys.path.insert(0, r"D:/dev/RelicRush/tools/blender")
import relic_kit3 as K
importlib.reload(K)

lpm, lpm_kit = K.lpm, K.lpm_kit
K.use_world("CLA")
P = K.P


def c(name):
    return P[name]


def blob(name, size, at, color, seg=10, rings=5):
    """`at` = CENTRE de la pièce (lpm prend le centre de la base : on descend d'une demi-hauteur)."""
    return lpm_kit.blob(name, size, at=(at[0], at[1], at[2] - size[2] / 2), color=c(color), segments=seg, rings=rings)


def box(name, size, at, color, taper=(1.0, 1.0)):
    """`at` = CENTRE de la pièce (lpm prend le centre de la base : on descend d'une demi-hauteur)."""
    return lpm.box(name, size, at=(at[0], at[1], at[2] - size[2] / 2), color=c(color), taper=taper)


def prism(name, sides, r, h, at, color, r_top=None):
    return lpm.prism(name, sides, r, h, at=at, color=c(color), radius_top=r_top if r_top is not None else r)


def eyes(y, z, spread, color="red", size=0.06):
    return [box("eyeL", (size, 0.04, size * 0.8), (-spread, y, z), color), box("eyeR", (size, 0.04, size * 0.8), (spread, y, z), color)]


# ----------------------------------------------------------------------------------------------------------------------- buste animé (petit, rapide : il trotte sur son socle)
def bust():
    p = [box("plinth", (0.62, 0.46, 0.34), (0, 0, 0.2), "wood_dark", (0.9, 0.9)),
         box("plinth_top", (0.7, 0.54, 0.08), (0, 0, 0.4), "wood"),
         blob("shoulders", (0.62, 0.36, 0.3), (0, 0, 0.58), "marble", 10, 4),
         blob("neck", (0.2, 0.2, 0.16), (0, -0.02, 0.76), "marble", 8, 3),
         blob("head", (0.4, 0.38, 0.46), (0, -0.04, 0.98), "marble", 10, 5),
         box("nose", (0.07, 0.12, 0.16), (0, -0.25, 0.96), "marble_dark", (0.6, 0.8)),
         box("brow", (0.34, 0.06, 0.05), (0, -0.2, 1.06), "marble_dark"),
         box("chip", (0.1, 0.06, 0.1), (0.15, -0.2, 1.1), "black"),
         box("laurel", (0.44, 0.4, 0.05), (0, -0.04, 1.16), "gold")]
    p += eyes(-0.22, 1.01, 0.1)
    for s in (-1, 1):
        p.append(box(f"foot{s}", (0.14, 0.2, 0.1), (s * 0.2, -0.04, 0.05), "wood_dark"))
        p.append(box(f"crack{s}", (0.04, 0.05, 0.2), (s * 0.17, -0.18, 0.62), "marble_dark"))
    return {"body": p}


# ----------------------------------------------------------------------------------------------------------------------- armure vivante (équilibrée : épée à la main)
def armor():
    body = [box("boot_l", (0.15, 0.24, 0.12), (-0.1, -0.02, 0.06), "marble_dark"), box("boot_r", (0.15, 0.24, 0.12), (0.1, -0.02, 0.06), "marble_dark"),
            box("greave_l", (0.13, 0.15, 0.3), (-0.1, 0, 0.27), "marble_dark", (1.0, 0.9)), box("greave_r", (0.13, 0.15, 0.3), (0.1, 0, 0.27), "marble_dark", (1.0, 0.9)),
            box("knee_l", (0.14, 0.17, 0.08), (-0.1, -0.02, 0.4), "bronze"), box("knee_r", (0.14, 0.17, 0.08), (0.1, -0.02, 0.4), "bronze"),
            box("tasset", (0.36, 0.2, 0.18), (0, 0, 0.5), "bronze", (1.0, 0.8)),
            blob("chest", (0.44, 0.28, 0.4), (0, 0, 0.74), "marble_dark", 10, 5),
            box("plate", (0.3, 0.06, 0.28), (0, -0.14, 0.74), "marble", (0.8, 1.0)),
            box("belt", (0.4, 0.26, 0.05), (0, 0, 0.58), "gold"),
            blob("pauldron_l", (0.2, 0.2, 0.14), (-0.3, 0, 0.9), "bronze", 8, 4), blob("pauldron_r", (0.2, 0.2, 0.14), (0.3, 0, 0.9), "bronze", 8, 4),
            blob("helm", (0.3, 0.3, 0.32), (0, -0.01, 1.06), "marble_dark", 10, 5),
            box("visor", (0.22, 0.05, 0.07), (0, -0.16, 1.06), "black"),
            box("crest", (0.05, 0.3, 0.1), (0, 0, 1.24), "red", (0.6, 1.0)), box("crest_tail", (0.05, 0.1, 0.18), (0, 0.18, 1.18), "red", (0.5, 1.0))]
    body += eyes(-0.18, 1.06, 0.06, "red", 0.045)
    arms = {}
    for s, name in ((-1, "armL"), (1, "armR")):
        x = s * 0.31
        arm = [box("upper", (0.1, 0.1, 0.26), (x, -0.02, 0.66), "marble_dark"), box("fore", (0.1, 0.11, 0.24), (x, -0.07, 0.44), "marble_dark"),
               prism("cuff", 8, 0.075, 0.07, (x, -0.07, 0.34), "bronze", 0.07), blob("fist", (0.12, 0.11, 0.12), (x, -0.1, 0.24), "black", 8, 4)]
        if name == "armR":
            arm += [box("blade", (0.04, 0.05, 0.78), (x, -0.13, 0.02), "white", (0.35, 1.0)), box("guard", (0.22, 0.05, 0.04), (x, -0.13, 0.27), "gold"), box("grip", (0.04, 0.04, 0.12), (x, -0.13, 0.34), "wood_dark")]
        else:
            arm += [box("shield", (0.05, 0.3, 0.36), (x - 0.04, -0.18, 0.3), "blue", (1.0, 0.8)), box("shield_rim", (0.06, 0.32, 0.05), (x - 0.04, -0.18, 0.5), "gold")]
        arms[name] = arm
    out = {"body": body}
    out.update(arms)
    return out


# ----------------------------------------------------------------------------------------------------------------------- statue de marbre (lente et lourde : toge, fissures, couronne de laurier)
def statue():
    body = [box("base", (0.58, 0.34, 0.1), (0, 0, 0.05), "marble_dark"),
            box("drape_skirt", (0.56, 0.3, 0.36), (0, 0, 0.28), "marble", (1.0, 0.85)),
            box("fold1", (0.06, 0.32, 0.34), (-0.16, -0.02, 0.28), "marble_dark"), box("fold2", (0.06, 0.32, 0.34), (0.04, -0.02, 0.28), "marble_dark"), box("fold3", (0.06, 0.32, 0.34), (0.2, -0.02, 0.28), "marble_dark"),
            blob("torso", (0.7, 0.4, 0.46), (0, 0, 0.72), "marble", 10, 5),
            box("sash", (0.2, 0.42, 0.62), (-0.08, 0, 0.66), "marble_dark", (1.0, 1.0)),
            blob("pauldron_l", (0.24, 0.26, 0.18), (-0.4, 0, 0.9), "marble", 8, 4), blob("pauldron_r", (0.24, 0.26, 0.18), (0.4, 0, 0.9), "marble", 8, 4),
            blob("head", (0.28, 0.28, 0.32), (0, -0.02, 1.08), "marble", 10, 5),
            box("brow", (0.26, 0.06, 0.05), (0, -0.16, 1.12), "marble_dark"), box("nose", (0.06, 0.1, 0.12), (0, -0.19, 1.07), "marble_dark", (0.6, 0.8)),
            box("laurel", (0.32, 0.3, 0.05), (0, -0.02, 1.22), "gold"),
            box("crack_a", (0.04, 0.05, 0.3), (0.12, -0.2, 0.74), "black"), box("crack_b", (0.04, 0.05, 0.18), (-0.18, -0.2, 0.5), "black")]
    body += eyes(-0.16, 1.09, 0.07, "red", 0.05)
    arms = {}
    for s, name in ((-1, "armL"), (1, "armR")):
        x = s * 0.44
        arm = [box("upper", (0.13, 0.13, 0.3), (x, -0.02, 0.7), "marble"), box("fore", (0.13, 0.15, 0.28), (x, -0.07, 0.44), "marble"),
               blob("fist", (0.17, 0.16, 0.16), (x, -0.1, 0.28), "marble_dark", 8, 4)]
        arms[name] = arm
    out = {"body": body}
    out.update(arms)
    return out


# ----------------------------------------------------------------------------------------------------------------------- boss : le Conservateur Fantôme (haute redingote, canne à pommeau d'or, grand cadre à la main)
def curator():
    body = [blob("hem", (0.7, 0.5, 0.3), (0, 0.02, 0.22), "marble_dark", 10, 3),
            box("tatter1", (0.12, 0.3, 0.26), (-0.26, 0.02, 0.08), "marble_dark", (0.5, 1.0)), box("tatter2", (0.12, 0.3, 0.22), (-0.06, 0.04, 0.06), "marble_dark", (0.5, 1.0)),
            box("tatter3", (0.12, 0.3, 0.26), (0.14, 0.02, 0.08), "marble_dark", (0.5, 1.0)), box("tatter4", (0.12, 0.3, 0.2), (0.3, 0.03, 0.06), "marble_dark", (0.5, 1.0)),
            blob("coat", (0.58, 0.42, 0.62), (0, 0, 0.64), "wood_dark", 10, 5),
            box("lapel_l", (0.12, 0.05, 0.4), (-0.1, -0.2, 0.74), "black"), box("lapel_r", (0.12, 0.05, 0.4), (0.1, -0.2, 0.74), "black"),
            box("shirt", (0.14, 0.04, 0.34), (0, -0.2, 0.76), "white"),
            box("bowtie", (0.16, 0.05, 0.07), (0, -0.22, 0.96), "red"),
            box("badge", (0.1, 0.04, 0.07), (0.2, -0.21, 0.82), "gold"),
            blob("head", (0.3, 0.3, 0.36), (0, -0.02, 1.12), "white", 10, 5),
            box("mustache", (0.2, 0.06, 0.05), (0, -0.17, 1.06), "marble_dark", (1.0, 0.6)),
            box("brow", (0.26, 0.05, 0.04), (0, -0.16, 1.2), "marble_dark"),
            prism("lens_l", 12, 0.07, 0.03, (-0.07, -0.17, 1.14), "gold", 0.07), prism("lens_r", 12, 0.07, 0.03, (0.07, -0.17, 1.14), "gold", 0.07),
            box("hat_brim", (0.46, 0.46, 0.04), (0, -0.02, 1.3), "black"), box("hat", (0.3, 0.3, 0.2), (0, -0.02, 1.42), "black", (0.9, 0.9)),
            box("hat_band", (0.32, 0.32, 0.05), (0, -0.02, 1.34), "red")]
    for k in range(2):
        for s in (-1, 1):
            body.append(prism(f"eye{k}{s}", 8, 0.03, 0.03, (s * 0.07, -0.18, 1.14), "red", 0.03))
    for k in range(4):                                                                       # pans de redingote volants
        body.append(box(f"coattail{k}", (0.1, 0.1, 0.34), (-0.21 + k * 0.14, 0.24, 0.44), "wood_dark", (0.6, 1.0)))
    arms = {}
    for s, name in ((-1, "armL"), (1, "armR")):
        x = s * 0.4
        arm = [box("upper", (0.12, 0.12, 0.3), (x, -0.02, 0.78), "wood_dark"), box("fore", (0.1, 0.11, 0.3), (x, -0.07, 0.52), "wood_dark"),
               box("cuff", (0.11, 0.12, 0.05), (x, -0.07, 0.38), "white"), blob("hand", (0.12, 0.1, 0.12), (x, -0.1, 0.3), "white", 8, 4)]
        if name == "armR":
            arm += [prism("cane", 8, 0.03, 1.2, (x, -0.14, 0.0), "wood", 0.028), blob("knob", (0.14, 0.14, 0.14), (x, -0.14, 1.22), "gold", 8, 4)]
        else:
            frame = [box("f_top", (0.05, 0.5, 0.06), (x, -0.16, 0.7), "gold"), box("f_bot", (0.05, 0.5, 0.06), (x, -0.16, 0.12), "gold"),
                     box("f_l", (0.05, 0.06, 0.64), (x, -0.4, 0.4), "gold"), box("f_r", (0.05, 0.06, 0.64), (x, 0.08, 0.4), "gold"),
                     box("f_canvas", (0.03, 0.42, 0.52), (x, -0.16, 0.4), "canvas")]
            arm += frame
        arms[name] = arm
    out = {"body": body}
    out.update(arms)
    return out


RECIPES = {"bust": bust, "armor": armor, "statue": statue, "curator": curator}
BUDGET = 3000


def run(names=None):
    names = names or list(RECIPES)
    K.clear("MON_CLA_")
    built = []
    for idx, n in enumerate(names):
        groups = RECIPES[n]()
        for part_name, parts in groups.items():
            ob = K.done(f"{n}_{part_name}", parts, BUDGET, rig=True, z_range=(0.0, 1.2))
            ob.location = (idx * 3.0, 0, 0)
            built.append(ob.name)
    return K.report(built)


def export(names=None):
    names = names or [o.name for o in bpy.data.objects if o.name.startswith("MON_CLA_")]
    return K.export_all("CLA", names, tag="monsters")
