"""Décor des Fouilles CLASSIQUES, « Les Réserves du musée » (style « chunky et assumé », voir relic_kit3). 1 unité Blender = 1 stud Roblox (pas de mise à l'échelle à l'import).
Pièces statiques, palette CLA (marbre, bois, bronze, or, toile) : rayonnage, caisse, pile de caisses, statue sous bâche, chevalet, cadre vide, socle de buste cassé, pilastre, tapis,
morceau du tableau (le butin à chercher). Ton : « sérieux sans être trop sombre ».
Usage (Blender live via MCP) :
    ns = {}; exec(open(r"D:/dev/RelicRush/tools/blender/decor_cla.py", encoding="utf-8").read(), ns)
    print(ns["run"]()); print(ns["export"]())"""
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


# ----------------------------------------------------------------------------------------------------------------------- rayonnage chargé (8 x 2,4 x 9)
def shelf():
    p = [box("post_l", (0.5, 2.4, 9), (-3.75, 0, 4.5), "wood_dark"), box("post_r", (0.5, 2.4, 9), (3.75, 0, 4.5), "wood_dark"),
         box("back", (7.2, 0.2, 8.6), (0, 1.1, 4.5), "wood"), box("top", (8.2, 2.6, 0.4), (0, 0, 9.0), "wood_dark")]
    levels = (0.4, 2.7, 5.0, 7.3)
    for k, z in enumerate(levels):
        p.append(box(f"board{k}", (7.2, 2.2, 0.35), (0, 0, z), "wood"))
    stock = [("cream", 1.2), ("terracotta", 1.0), ("canvas", 1.4), ("blue", 0.9), ("bronze", 1.1), ("green", 1.0)]
    for k, z in enumerate(levels):
        x = -3.0
        for j in range(3):
            col, w = stock[(k * 3 + j) % len(stock)]
            h = 1.2 + 0.5 * ((k + j) % 3)
            p.append(box(f"item{k}{j}", (w, 1.4, h), (x + w / 2, -0.1, z + 0.18 + h / 2), col, (1.0, 0.9)))
            x += w + 0.7
    p.append(box("frame_stack", (0.3, 1.6, 1.6), (3.0, -0.1, 7.3 + 0.18 + 0.8), "gold"))
    return [p]


# ----------------------------------------------------------------------------------------------------------------------- caisse (3 x 3 x 3) et pile de deux
def crate():
    p = [box("body", (3, 3, 3), (0, 0, 1.5), "wood"), box("lid", (3.2, 3.2, 0.3), (0, 0, 3.05), "wood_dark")]
    for s in (-1, 1):
        p.append(box(f"strap{s}", (0.35, 3.1, 3.1), (s * 1.0, 0, 1.5), "bronze"))
        p.append(box(f"post{s}", (0.3, 0.3, 3), (s * 1.45, -1.45, 1.5), "wood_dark"))
    p.append(box("label", (1.0, 0.1, 0.7), (0, -1.58, 1.8), "canvas"))
    return [p]


def crate_stack():
    p = crate()[0]
    top = [box("body2", (2.5, 2.5, 2.5), (0.2, 0.1, 4.55), "wood", (1.0, 1.0)), box("lid2", (2.7, 2.7, 0.25), (0.2, 0.1, 5.9), "wood_dark"),
           box("strap2", (0.3, 2.6, 2.6), (0.7, 0.1, 4.55), "bronze")]
    return [p + top]


# ----------------------------------------------------------------------------------------------------------------------- statue sous bâche (4 x 4 x 8)
def dust_sheet():
    p = [box("plinth", (3.6, 3.6, 1.0), (0, 0, 0.5), "marble_dark"),
         blob("drape_low", (3.8, 3.8, 3.4), (0, 0, 2.6), "canvas", 10, 4),
         blob("drape_mid", (2.8, 2.8, 3.2), (0, 0, 4.6), "canvas", 10, 4),
         blob("drape_head", (1.7, 1.7, 1.9), (0, -0.1, 6.5), "canvas", 8, 4),
         box("rope", (3.0, 3.0, 0.16), (0, 0, 3.7), "bronze", (0.8, 0.8)),
         box("fold1", (0.3, 0.3, 3.2), (-1.5, -1.2, 2.2), "cream", (0.5, 1.0)), box("fold2", (0.3, 0.3, 3.0), (1.3, -1.4, 2.2), "cream", (0.5, 1.0)),
         box("hem_l", (1.2, 0.4, 0.2), (-1.4, -1.8, 1.1), "cream"), box("hem_r", (1.2, 0.4, 0.2), (1.5, -1.7, 1.1), "cream")]
    return [p]


# ----------------------------------------------------------------------------------------------------------------------- chevalet avec toile vierge (2,4 x 2 x 5)
def easel():
    p = [box("leg_l", (0.2, 0.2, 5), (-0.9, -0.3, 2.5), "wood_dark", (1.0, 1.0)), box("leg_r", (0.2, 0.2, 5), (0.9, -0.3, 2.5), "wood_dark"),
         box("leg_b", (0.2, 0.2, 4.6), (0, 0.9, 2.3), "wood_dark"),
         box("ledge", (2.2, 0.7, 0.2), (0, -0.55, 1.2), "wood"), box("bar", (2.0, 0.25, 0.2), (0, -0.4, 4.2), "wood"),
         box("canvas", (1.9, 0.12, 2.5), (0, -0.7, 2.7), "canvas"), box("blot", (0.6, 0.06, 0.5), (0.3, -0.78, 3.0), "terracotta")]
    return [p]


# ----------------------------------------------------------------------------------------------------------------------- cadre vide accroché au mur (6 x 0,6 x 8) ; face vers -Y
def empty_frame():
    p = [box("top", (6, 0.6, 0.7), (0, 0, 7.65), "gold"), box("bottom", (6, 0.6, 0.7), (0, 0, 0.35), "gold"),
         box("left", (0.7, 0.6, 8), (-2.65, 0, 4), "gold"), box("right", (0.7, 0.6, 8), (2.65, 0, 4), "gold"),
         box("inner_l", (0.3, 0.5, 6.6), (-2.1, 0, 4), "bronze"), box("inner_r", (0.3, 0.5, 6.6), (2.1, 0, 4), "bronze"),
         box("wall_shadow", (4.6, 0.2, 6.6), (0, 0.25, 4), "wood_dark"),
         box("rip", (1.2, 0.1, 0.5), (-0.8, 0.1, 5.2), "canvas")]
    return [p]


# ----------------------------------------------------------------------------------------------------------------------- socle de buste cassé (3 x 3 x 4)
def pedestal():
    p = [box("base", (3, 3, 0.5), (0, 0, 0.25), "marble_dark"), box("shaft", (2.4, 2.4, 2.2), (0, 0, 1.6), "marble"),
         box("cap", (3, 3, 0.4), (0, 0, 2.9), "marble_dark"),
         blob("bust_low", (1.8, 1.2, 1.0), (0, 0, 3.6), "marble", 8, 4), blob("neck", (0.7, 0.7, 0.6), (0, 0, 4.2), "marble", 8, 3),
         box("chunk1", (0.8, 0.6, 0.5), (1.5, -1.5, 0.25), "marble"), box("chunk2", (0.5, 0.5, 0.3), (-1.7, -1.3, 0.15), "marble_dark")]
    return [p]


# ----------------------------------------------------------------------------------------------------------------------- pilastre de mur (2 x 1 x 16) : fût, base et chapiteau
def pilaster():
    p = [box("base", (2.4, 1.2, 0.8), (0, 0, 0.4), "marble_dark"), box("shaft", (1.8, 0.9, 13.6), (0, 0.1, 7.6), "marble"),
         box("flute1", (0.2, 0.2, 13), (-0.5, -0.4, 7.6), "marble_dark"), box("flute2", (0.2, 0.2, 13), (0.5, -0.4, 7.6), "marble_dark"),
         box("cap1", (2.2, 1.1, 0.5), (0, 0, 14.6), "marble_dark"), box("cap2", (2.6, 1.3, 0.8), (0, 0, 15.25), "gold")]
    return [p]


# ----------------------------------------------------------------------------------------------------------------------- tapis (10 x 6 x 0,2)
def rug():
    p = [box("border", (10, 6, 0.15), (0, 0, 0.075), "gold"), box("field", (9.2, 5.2, 0.2), (0, 0, 0.1), "red"),
         box("inner", (7.4, 3.6, 0.24), (0, 0, 0.12), "wood_dark"), box("medal", (2.2, 1.2, 0.28), (0, 0, 0.14), "gold")]
    return [p]


# ----------------------------------------------------------------------------------------------------------------------- morceau du tableau (le butin ; 3 x 0,5 x 2,4, debout)
def painting_piece():
    p = [box("canvas", (2.8, 0.3, 2.2), (0, 0, 1.2), "canvas", (1.0, 1.0)),
         box("frame_top", (3.0, 0.5, 0.3), (0, 0, 2.35), "gold"), box("frame_left", (0.3, 0.5, 2.4), (-1.35, 0, 1.2), "gold"),
         box("frame_bot_a", (1.6, 0.5, 0.3), (-0.7, 0, 0.15), "gold"),
         box("spark", (0.5, 0.35, 0.5), (0.5, -0.05, 1.5), "terracotta"), box("spark2", (0.8, 0.35, 0.4), (-0.3, -0.05, 0.8), "blue"),
         box("torn", (0.8, 0.4, 0.5), (0.9, 0, 2.1), "canvas", (0.4, 1.0))]
    return [p]


RECIPES = {"shelf": shelf, "crate": crate, "crate_stack": crate_stack, "dust_sheet": dust_sheet, "easel": easel, "empty_frame": empty_frame,
           "pedestal": pedestal, "pilaster": pilaster, "rug": rug, "painting_piece": painting_piece}
BUDGET = 1500


def run(names=None):
    names = names or list(RECIPES)
    K.clear("REL_CLA_decor_")
    built = []
    for idx, n in enumerate(names):
        for parts in RECIPES[n]():
            ob = K.done(f"decor_{n}", parts, BUDGET)
            ob.location = ((idx % 5) * 12.0, -(idx // 5) * 14.0, ob.location.z)
            built.append(ob.name)
    return K.report(built)


def export(names=None):
    names = names or [o.name for o in bpy.data.objects if o.name.startswith("REL_CLA_decor_")]
    return K.export_all("CLA", names, tag="decor")
