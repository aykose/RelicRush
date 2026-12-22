"""Les 6 reliques uniques de l'Aile Secrète (2026-12-22, Config/SecretWing). Même style et même atlas de couleurs que les reliques v4
(relics4_from_parts.py) : aucune image nouvelle, chaque couleur DOIT déjà exister dans la palette v4 envoyée sur Roblox.
Sortie : scène « Relics5 », assets/relics5/relics5_all.fbx et relics5_report.json. Repère des pièces : Roblox (Y haut, avant -Z)."""
import bpy, importlib.util, json, math, os
from mathutils import Matrix, Vector

ROOT = r"C:/Users/alexi/Perso/Projets/RelicRush"
OUT = os.path.join(ROOT, "assets/relics5")
spec = importlib.util.spec_from_file_location("relics4", os.path.join(ROOT, "tools/blender/relics4_from_parts.py"))
R4 = importlib.util.module_from_spec(spec)
spec.loader.exec_module(R4)

GOLD, BRONZE, BLACK, WHITE = (240, 186, 60), (196, 140, 34), (26, 24, 30), (250, 248, 240)
RED, BLUE, GREEN, SAND, MARBLE = (200, 44, 44), (36, 70, 190), (70, 160, 70), (226, 192, 132), (218, 214, 206)
TEAL, PINK, GLOW, CLAY, SOIL, CHEESE, GREY = ((44, 196, 186), (240, 140, 130), (255, 240, 170), (176, 118, 66), (50, 32, 20),
                                             (250, 196, 72), (196, 188, 176))
UP = Matrix(((0, -1, 0), (1, 0, 0), (0, 0, 1)))  # cylindre debout


def rx(a): return Matrix.Rotation(math.radians(a), 3, "X")
def ry(a): return Matrix.Rotation(math.radians(a), 3, "Y")
def rz(a): return Matrix.Rotation(math.radians(a), 3, "Z")


def part(kind, size, pos, rgb, rot=None, tag=""):
    return {"kind": kind, "size": Vector(size), "pos": Vector(pos), "rot": rot or Matrix.Identity(3), "rgb": rgb, "neon": False, "tag": tag}


def disc(h, d, y, rgb): return part("cyl", (h, d, d), (0, y, 0), rgb, UP)


def crown():
    p = [disc(0.45, 3.3, 0.22, WHITE), disc(1.0, 3.0, 0.9, GOLD), disc(0.16, 3.12, 1.4, BRONZE), part("ell", (2.6, 2.2, 2.6), (0, 1.5, 0), RED)]
    for i in range(8):
        a = i * 45
        r = ry(a)
        tall = i % 2 == 0
        h = 1.3 if tall else 0.8
        p.append(part("block", (0.6, h, 0.3), r @ Vector((0, 1.4 + h / 2, -1.36)), GOLD, r))
        p.append(part("ball", (0.5,) * 3, r @ Vector((0, 1.5 + h, -1.36)), WHITE if not tall else GOLD))
        p.append(part("ell", (0.46, 0.46, 0.26), r @ Vector((0, 0.9, -1.5)), (RED, BLUE, TEAL, BLUE)[i % 4], r))
    p += [part("ball", (0.75,) * 3, (0, 2.8, 0), GOLD), part("ball", (0.4,) * 3, (0, 3.3, 0), TEAL)]
    return p


def sphinx():
    p = [part("block", (2.6, 0.5, 4.6), (0, 0.25, 0), GREY), part("block", (2.3, 0.14, 4.3), (0, 0.55, 0), GOLD),
         part("ell", (1.8, 1.7, 3.0), (0, 1.4, 0.5), SAND), part("ell", (2.1, 1.7, 1.5), (0, 1.35, 1.4), SAND)]
    for s in (-1, 1):
        p += [part("block", (0.55, 0.5, 2.1), (s * 0.62, 0.87, -1.0), SAND), part("block", (0.6, 0.2, 0.5), (s * 0.62, 0.72, -1.95), GOLD),
              part("block", (0.42, 1.5, 0.95), (s * 0.88, 2.5, -0.55), BLUE, rz(s * 9)), part("block", (0.46, 0.18, 1.0), (s * 0.86, 2.65, -0.55), GOLD, rz(s * 9)),
              part("block", (0.46, 0.18, 1.0), (s * 0.93, 2.2, -0.55), GOLD, rz(s * 9))]
    p += [part("head", (1.45, 1.35, 1.45), (0, 2.75, -0.7), SAND, tag="face"), part("block", (1.75, 0.5, 1.6), (0, 3.5, -0.6), BLUE),
          part("block", (1.8, 0.18, 1.65), (0, 3.3, -0.6), GOLD), part("block", (0.2, 0.6, 0.25), (0, 3.65, -1.45), GOLD),
          part("block", (0.26, 0.5, 0.26), (0, 1.95, -1.25), BLUE)]
    return p


def key():
    p = []
    for i in range(12):
        a = i * 30
        p.append(part("block", (0.62, 0.42, 0.42), (math.sin(math.radians(a)) * 0.95, 3.7 + math.cos(math.radians(a)) * 0.95, 0), GOLD, rz(-a)))
    p += [part("ell", (0.85, 0.85, 0.5), (0, 3.7, 0), TEAL), part("cyl", (3.0, 0.42, 0.42), (0, 1.35, 0), GOLD, UP), disc(0.25, 0.75, 2.6, BRONZE), disc(0.2, 0.62, 2.2, BRONZE),
          part("ball", (0.5,) * 3, (0, -0.15, 0), BRONZE)]
    for y, w in ((0.25, 1.0), (0.65, 0.65), (1.05, 0.9)):
        p.append(part("block", (w, 0.28, 0.3), (w / 2 + 0.1, y, 0), GOLD))
    for s in (-1, 1):
        p.append(part("ball", (0.42,) * 3, (s * 1.25, 3.7, 0), BRONZE))
    p.append(part("ball", (0.42,) * 3, (0, 4.95, 0), BRONZE))
    return p


def mouse():
    p = [part("ell", (1.9, 1.7, 2.4), (0, 0.95, 0.35), GOLD), part("ell", (1.35, 1.25, 1.5), (0, 1.35, -1.0), GOLD),
         part("ball", (0.3,) * 3, (0, 1.3, -1.75), PINK), part("wedge", (1.0, 0.8, 1.1), (0, 0.42, -1.75), CHEESE),
         part("ball", (0.24,) * 3, (0.2, 0.62, -2.0), BRONZE)]
    for s in (-1, 1):
        p += [part("ell", (0.95, 0.95, 0.24), (s * 0.62, 2.05, -0.75), GOLD), part("ell", (0.64, 0.64, 0.16), (s * 0.62, 2.05, -0.87), PINK),
              part("ball", (0.26,) * 3, (s * 0.32, 1.55, -1.58), BLACK), part("ell", (0.45, 0.4, 0.6), (s * 0.45, 0.35, -1.3), BRONZE),
              part("ell", (0.6, 0.35, 0.9), (s * 0.7, 0.2, 0.5), BRONZE)]
    for i in range(9):
        t = i / 8
        p.append(part("ball", (0.34 - 0.14 * t,) * 3, (math.sin(t * 3.2) * 0.7, 0.45 + t * t * 1.5, 1.45 + t * 1.1), PINK))
    return p


def owl():
    p = [disc(0.35, 2.4, 0.17, GOLD), disc(0.3, 2.1, 0.45, GREY), part("ell", (2.0, 2.6, 1.8), (0, 1.8, 0), MARBLE),
         part("ell", (1.4, 1.9, 0.7), (0, 1.6, -0.68), WHITE), part("ell", (2.0, 1.6, 1.7), (0, 3.2, 0), MARBLE),
         part("wedge", (0.36, 0.5, 0.45), (0, 3.0, -0.95), CHEESE, rx(180) @ ry(180))]
    for s in (-1, 1):
        p += [part("ell", (0.86, 0.86, 0.3), (s * 0.44, 3.3, -0.74), GOLD), part("ell", (0.62, 0.62, 0.3), (s * 0.44, 3.3, -0.84), WHITE),
              part("ell", (0.36, 0.36, 0.26), (s * 0.44, 3.3, -0.94), BLACK), part("ell", (0.5, 0.85, 0.5), (s * 0.68, 3.95, -0.05), GREY, rz(-s * 22)),
              part("ell", (0.5, 1.9, 1.3), (s * 0.98, 1.8, 0.1), GREY, rz(s * 8)), part("ell", (0.55, 0.3, 0.7), (s * 0.42, 0.68, -0.65), CHEESE)]
    for i, y in enumerate((1.35, 1.8)):
        for x in ((-0.3, 0.3) if i else (-0.45, 0, 0.45)):
            p.append(part("ell", (0.24, 0.3, 0.12), (x, y, -1.0 if i else -0.97), GREY))
    return p


def seed():
    p = [disc(1.3, 2.0, 0.65, CLAY), disc(0.4, 2.4, 1.4, CLAY), disc(0.12, 2.05, 1.57, SOIL), disc(0.16, 2.12, 0.75, GOLD),
         part("ell", (1.5, 2.0, 1.5), (0, 2.5, 0), GLOW), part("ell", (0.5, 1.5, 0.3), (0, 2.5, -0.68), WHITE),
         part("cyl", (0.8, 0.22, 0.22), (0, 3.7, 0), GREEN, UP)]
    for s in (-1, 1):
        p.append(part("ell", (1.3, 0.28, 0.75), (s * 0.62, 4.15, 0), GREEN, rz(s * 28)))
    for i in range(5):
        a = math.radians(i * 72 + 36)
        p.append(part("ball", (0.24,) * 3, (math.sin(a) * 1.25, 2.6 + 0.35 * (i % 2), -math.cos(a) * 1.25), CHEESE))
    return p


RELICS = {"secret_crown": crown(), "secret_key": key(), "secret_mouse": mouse(), "secret_owl": owl(), "secret_seed": seed(), "secret_sphinx": sphinx()}


def run():
    os.makedirs(OUT, exist_ok=True)
    scene = bpy.data.scenes.get("Relics5") or bpy.data.scenes.new("Relics5")
    for ob in list(scene.collection.objects):
        bpy.data.objects.remove(ob, do_unlink=True)
    v4 = R4.parse()
    atlas = R4.Atlas()
    for rid in sorted(v4):  # même ordre que relics4 : mêmes cases de l'atlas
        for p in v4[rid]:
            if p["tag"] != "canvas":
                atlas.index(p["rgb"])
    atlas.index(BLACK)
    for rid, parts in RELICS.items():
        for p in parts:
            assert p["rgb"] in atlas.colors, (rid, p["rgb"], "absente de la palette v4")
    img = bpy.data.images.load(os.path.join(ROOT, "assets/relics4/palette_v4.png"), check_existing=True)
    mat = R4.material(img)
    report, objs = {}, []
    for i, rid in enumerate(sorted(RELICS)):
        ob, info = R4.assemble(rid, RELICS[rid], atlas, scene)
        ob.data.materials.append(mat)
        ob.location = ((i % 3) * 1.3, -(i // 3) * 1.3, 0.5)
        objs.append(ob)
        report[rid] = info
    with open(os.path.join(OUT, "relics5_report.json"), "w", encoding="utf-8") as f:
        json.dump(report, f, indent=1)
    R4.export_fbx(objs, os.path.join(OUT, "relics5_all.fbx"), scene)
    return report


print(run())
