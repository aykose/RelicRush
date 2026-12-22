"""Les 16 VARIANTES de l'Aile Secrète (2026-12-22, demande du propriétaire) : par Aile, une relique de base par rareté a un double drôle.
Chaque variante = les pièces de sa relique de base (relics4_parts.txt), recolorées, plus quelques pièces. Même palette v4 : aucune image nouvelle ;
les tableaux gardent la peinture de leur base (RelicModels.Canvases). Sortie : scène « Relics6 », assets/relics6. Repère : Roblox, avant = -Z."""
import bpy, importlib.util, json, math, os
from mathutils import Matrix, Vector

ROOT = r"C:/Users/alexi/Perso/Projets/RelicRush"
OUT = os.path.join(ROOT, "assets/relics6")
spec = importlib.util.spec_from_file_location("relics4", os.path.join(ROOT, "tools/blender/relics4_from_parts.py"))
R4 = importlib.util.module_from_spec(spec)
spec.loader.exec_module(R4)
BASE = R4.parse()

GOLD, BRONZE, BLACK, WHITE = (240, 186, 60), (196, 140, 34), (26, 24, 30), (250, 248, 240)
RED, BLUE, GREEN, TEAL = (200, 44, 44), (36, 70, 190), (70, 160, 70), (44, 196, 186)
PINK, YELLOW, ORANGE, TAN, LIME = (240, 140, 130), (255, 230, 90), (222, 112, 50), (196, 128, 86), (60, 190, 80)
POO, POO2, GREY, STEEL, PURPLE, WOOD = (104, 64, 36), (90, 56, 30), (196, 188, 176), (150, 150, 160), (190, 120, 255), (150, 98, 54)
UP = Matrix(((0, -1, 0), (1, 0, 0), (0, 0, 1)))  # cylindre debout
FRONT = Matrix.Rotation(math.radians(90), 3, "Y")  # cylindre face à l'avant


def rx(a): return Matrix.Rotation(math.radians(a), 3, "X")
def ry(a): return Matrix.Rotation(math.radians(a), 3, "Y")
def rz(a): return Matrix.Rotation(math.radians(a), 3, "Z")


def P(kind, size, pos, rgb, rot=None):
    return {"kind": kind, "size": Vector(size), "pos": Vector(pos), "rot": rot or Matrix.Identity(3), "rgb": rgb, "neon": False, "tag": ""}


def ball(d, pos, rgb): return P("ball", (d, d, d), pos, rgb)
def cyl(h, d, pos, rgb): return P("cyl", (h, d, d), pos, rgb, UP)


def base(rid, colors=None, drop=None, above=-99):
    """Copie des pièces de `rid` ; `colors` recolore celles dont le centre est au-dessus de `above` ; `drop(p)` en retire."""
    out = []
    for p in BASE[rid]:
        if drop and drop(p):
            continue
        q = dict(p)
        if colors and p["tag"] != "canvas" and p["pos"].y > above:
            q["rgb"] = colors.get(p["rgb"], p["rgb"])
        out.append(q)
    return out


def eyes(x, y, z, gap, d):
    out = []
    for s in (-1, 1):
        out += [P("ell", (d, d * 1.2, d * 0.5), (x + s * gap, y, z), WHITE), P("ell", (d * 0.5, d * 0.65, d * 0.3), (x + s * gap, y, z - d * 0.22), BLACK)]
    return out


def brush():
    p = base("art_gold_brush", {GOLD: WOOD}, lambda q: q["pos"].y > 4, above=1)
    x = -0.4
    p += [P("ell", (2.5, 0.95, 2.5), (x, 4.2, 0), POO), P("ell", (1.95, 0.85, 1.95), (x, 4.75, 0), POO), P("ell", (1.35, 0.75, 1.35), (x, 5.3, 0), POO),
          P("ell", (0.7, 0.8, 0.7), (x + 0.08, 5.8, 0), POO)]
    p += eyes(x, 4.85, -0.95, 0.38, 0.5)
    for i in range(7):
        a = math.radians(-60 + i * 20)
        p.append(ball(0.15, (x + math.sin(a) * 0.5, 4.42 - math.cos(a) * 0.16, -1.2 + abs(math.sin(a)) * 0.12), WHITE))
    for q in ((-1.7, 5.6, -0.3), (0.95, 5.9, 0.1), (1.05, 4.9, -0.6)):
        p += [ball(0.2, q, BLACK), P("ell", (0.36, 0.08, 0.16), (q[0], q[1] + 0.12, q[2]), GREY)]
    return p


def amphora():
    p = base("art_amphora") + [P("ell", (1.6, 2.8, 1.6), (0, 5.2, 0), GREEN)]
    for s, y in ((-1, 5.3), (1, 4.9)):
        p += [P("ell", (1.0, 0.5, 0.5), (s * 0.95, y, 0), GREEN), P("ell", (0.5, 1.2, 0.5), (s * 1.3, y + 0.45, 0), GREEN)]
    for i in range(5):
        a = math.radians(i * 72)
        p.append(ball(0.4, (math.sin(a) * 0.28, 6.65, math.cos(a) * 0.28), PINK))
    p.append(ball(0.32, (0, 6.78, 0), YELLOW))
    for y in (4.7, 5.2, 5.7):
        for a in range(0, 360, 60):
            r = 0.8 * math.sqrt(max(0.0, 1 - ((y - 5.2) / 1.4) ** 2))
            p.append(ball(0.12, (math.sin(math.radians(a + y * 60)) * r, y, math.cos(math.radians(a + y * 60)) * r), WHITE))
    return p + eyes(0, 5.45, -0.74, 0.26, 0.34)


def wave():
    x, y, z = -0.9, -0.15, -0.85
    return base("art_great_wave") + [
        P("ell", (1.7, 0.95, 1.2), (x, y, z), YELLOW), ball(0.95, (x - 0.5, y + 0.8, z - 0.05), YELLOW), P("ell", (0.55, 0.2, 0.45), (x - 1.02, y + 0.72, z - 0.1), ORANGE),
        P("ell", (0.7, 0.5, 0.25), (x + 0.2, y + 0.15, z - 0.58), GOLD), P("ell", (0.55, 0.5, 0.5), (x + 0.85, y + 0.3, z), YELLOW, rz(35)),
        ball(0.2, (x - 0.62, y + 0.98, z - 0.46), BLACK)]


def night():
    x, y, z = 0.55, 2.0, -0.95
    p = base("art_starry_night") + [P("ell", (2.6, 0.6, 1.7), (x, y, z), STEEL), P("ell", (2.65, 0.2, 1.75), (x, y, z), PURPLE), P("ell", (1.2, 1.1, 1.0), (x, y + 0.35, z), TEAL),
                                    P("ell", (0.5, 0.6, 0.25), (x, y + 0.5, z - 0.48), LIME)]
    p += eyes(x, y + 0.55, z - 0.6, 0.12, 0.2)
    for i in range(8):
        a = math.radians(i * 45)
        p.append(ball(0.26, (x + math.sin(a) * 1.0, y - 0.22, z + math.cos(a) * 0.62), YELLOW if i % 2 else LIME))
    return p


def thinker():
    p = base("art_thinker", drop=lambda q: q["rgb"] == (92, 96, 104))
    return p + [cyl(0.5, 1.3, (0, -0.8, 0.5), WHITE), P("ell", (2.0, 1.7, 2.1), (0, -0.05, 0.35), WHITE), cyl(0.2, 2.25, (0, 0.52, 0.3), GREY),
                P("block", (2.3, 1.9, 0.75), (0, 1.35, 1.35), WHITE), P("block", (2.45, 0.22, 0.9), (0, 2.38, 1.35), GREY), ball(0.35, (0.7, 2.55, 1.35), GOLD),
                P("cyl", (0.6, 0.75, 0.75), (1.35, -0.62, -0.75), WHITE), P("cyl", (0.64, 0.28, 0.28), (1.35, -0.62, -0.75), WOOD), P("block", (0.55, 0.05, 0.9), (1.35, -0.97, -1.15), WHITE)]


def david():
    p = base("art_david")
    for i in range(16):
        a = math.radians(i * 22.5)
        p.append(P("ell", (0.85, 0.72, 0.72), (math.sin(a) * 1.5 - 0.05, 1.35, math.cos(a) * 1.25), RED if (i // 2) % 2 else WHITE, ry(i * 22.5)))
    hx, hy, hz = 0.111, 3.93, -0.82
    for s in (-1, 1):
        p += [P("block", (0.52, 0.36, 0.14), (hx + s * 0.31, hy, hz), BLACK), P("block", (0.1, 0.1, 0.7), (hx + s * 0.62, hy + 0.08, hz + 0.35), BLACK)]
    return p + [P("block", (0.2, 0.1, 0.12), (hx, hy + 0.08, hz), BLACK)]


def lady():
    x, y, z = 0.1, 0.35, -0.75
    p = base("art_vitruvian") + [ball(1.55, (x, y, z), PINK), P("cyl", (0.3, 0.72, 0.72), (x, y - 0.1, z - 0.82), (240, 196, 150), FRONT)]
    for s in (-1, 1):
        p += [P("ell", (0.12, 0.2, 0.1), (x + s * 0.15, y - 0.1, z - 1.0), BLACK), P("ell", (0.5, 0.6, 0.2), (x + s * 0.55, y + 0.72, z - 0.1), PINK, rz(-s * 30)),
              ball(0.2, (x + s * 0.4, y + 0.28, z - 0.62), BLACK)]
    return p


def mona():
    # Visage de la peinture : bouche à u = 0,47 et v = 0,30 de l'image (mesuré dans Studio).
    x, y, z = 0.08, 2.04, -0.12
    p = base("art_mona_lisa")
    for s in (-1, 1):
        p += [P("ell", (0.62, 0.24, 0.16), (x + s * 0.26, y, z), BLACK, rz(s * 14)), P("ell", (0.36, 0.17, 0.14), (x + s * 0.58, y + 0.16, z), BLACK, rz(s * 50)),
              ball(0.15, (x + s * 0.68, y + 0.32, z), BLACK)]
    # Un béret posé sur le cadre, de travers.
    return p + [P("ell", (2.1, 0.6, 1.5), (0.95, 3.95, -0.05), RED, rz(-18)), ball(0.25, (1.05, 4.28, -0.05), RED)]


def scarab():
    p = base("egypt_scarab", {TEAL: RED, GOLD: BLACK, BLUE: BLACK, (240, 90, 50): GREEN}, above=-0.75)
    body = next(q for q in p if q["kind"] == "ell" and q["rgb"] == RED)
    for sx, sz in ((0.5, 0.35), (0.5, -0.3), (0.62, 0.02), (0.25, 0.68), (0.28, -0.62)):
        for s in (-1, 1):
            n = Vector((s * sx, math.sqrt(max(0.05, 1 - sx * sx - sz * sz)), sz))
            local = Vector((n.x * body["size"].x / 2, n.y * body["size"].y / 2, n.z * body["size"].z / 2))
            p.append(ball(0.42, body["pos"] + body["rot"] @ local * 0.97, BLACK))
    return p + eyes(0, -0.42, -1.78, 0.32, 0.36)


def canopic():
    p = base("egypt_canopic", {(240, 228, 200): PINK, BLUE: WHITE}, lambda q: q["pos"].y > 2.6, above=-0.7)
    colors = (RED, YELLOW, LIME, TEAL, PURPLE, ORANGE, WHITE)
    for i in range(18):
        a, ring = math.radians(i * 137.5), 0.62 * math.sqrt((i % 9 + 0.5) / 9)
        p.append(ball(0.5, (math.sin(a) * ring, 2.72 + (0.32 if i > 8 else 0) + 0.15 * (1 - ring), math.cos(a) * ring), colors[i % 7]))
    for x, h, c, d in ((-0.35, 4.25, RED, -14), (0.45, 3.95, TEAL, 16)):
        p += [P("cyl", (1.3, 0.14, 0.14), (x * 0.8, h - 0.75, 0), WHITE, rz(-d) @ UP), P("cyl", (0.3, 1.15, 1.15), (x * 1.3, h + 0.2, 0), c, FRONT),
              P("cyl", (0.34, 0.65, 0.65), (x * 1.3, h + 0.2, 0), WHITE, FRONT), P("cyl", (0.38, 0.3, 0.3), (x * 1.3, h + 0.2, 0), c, FRONT)]
    return p


def anubis():
    p = base("egypt_anubis_statue", {BLACK: TAN, GOLD: WHITE}, above=0.3)
    for q in p:
        if q["kind"] == "cyl":
            q["rgb"] = RED
    p += [ball(0.32, (0, 1.92, -1.02), GOLD), ball(0.3, (0, 2.55, -1.72), BLACK), P("ell", (0.3, 0.14, 0.62), (0, 2.16, -1.6), PINK, rx(25)),
          P("cyl", (1.3, 0.24, 0.24), (-0.75, 0.42, -1.25), WHITE, ry(20)), ball(0.62, (1.05, 0.55, -0.75), YELLOW), P("ell", (0.25, 0.25, 0.9), (0, 1.15, 1.45), TAN, rx(-45))]
    for s in (-1, 1):
        for dz in (-0.14, 0.14):
            c = Vector((-0.75, 0.42, -1.25)) + ry(20) @ Vector((s * 0.65, 0, dz))
            p.append(ball(0.34, c, WHITE))
        p.append(ball(0.2, (s * 0.2, 2.72, -1.02), BLACK))
    return p


def crook():
    return base("egypt_crook_flail", {BLUE: RED, GOLD: WHITE, (200, 58, 48): GREEN}, above=-0.7) + [
        P("ell", (1.0, 0.6, 0.35), (-0.05, 0.95, -0.35), GREEN, rz(22)), P("ell", (1.0, 0.6, 0.35), (-0.85, 0.95, -0.35), GREEN, rz(-22)), ball(0.42, (-0.45, 0.95, -0.42), GOLD)]


def mask():
    p = base("egypt_mask_tut", drop=lambda q: q["rgb"] in ((196, 140, 34), (214, 120, 70)))
    p.append(ball(0.75, (0, 2.2, -1.2), RED))
    for i in range(9):
        a = math.radians(-64 + i * 16)
        p.append(ball(0.24, (math.sin(a) * 0.68, 1.9 - math.cos(a) * 0.42, -1.02 + abs(math.sin(a)) * 0.1), RED))
    for i, (x, y) in enumerate(((1.65, 2.4), (1.95, 3.0), (1.75, 3.65), (1.3, 4.2), (2.25, 3.55), (0.65, 4.5))):
        for s in (-1, 1):
            p.append(ball(1.15, (s * x, y, 0.1), (LIME, ORANGE, PURPLE, YELLOW, TEAL, RED)[i]))
    return p


def pschent():
    p = base("egypt_pschent", {RED: PINK, GOLD: WHITE}, above=-0.7)
    for i in range(10):
        a = math.radians(i * 36)
        p.append(ball(0.42, (math.sin(a) * 1.25, 0.72, math.cos(a) * 1.25), WHITE if i % 2 else RED))
        p.append(ball(0.2, (math.sin(a + 0.3) * 1.3, -0.1 + 0.3 * (i % 2), math.cos(a + 0.3) * 1.3), (YELLOW, TEAL, LIME, PURPLE, ORANGE)[i % 5]))
    for x, z, c in ((-0.75, -0.65, TEAL), (0.75, -0.65, YELLOW), (0, -1.0, LIME)):
        p += [cyl(0.9, 0.2, (x, 1.15, z), c), P("ell", (0.24, 0.4, 0.24), (x, 1.75, z), (250, 196, 72))]
    return p + [ball(0.7, (0, 3.85, 0), RED), P("cyl", (0.5, 0.1, 0.1), (0.06, 4.35, 0), GREEN, rz(-15) @ UP)]


def eye():
    p = base("egypt_eye_ra", {(230, 50, 40): ORANGE, WHITE: YELLOW}, lambda q: q["rgb"] == BLACK)
    p.append(P("ell", (0.34, 1.0, 0.3), (0, 2.14, -0.32), BLACK))
    for s in (-1, 1):
        p += [P("block", (1.15, 1.15, 0.4), (s * 1.2, 3.75, 0.1), GOLD, rz(45 - s * 12)), P("block", (0.7, 0.7, 0.44), (s * 1.2, 3.72, 0.06), PINK, rz(45 - s * 12))]
        for k, a in enumerate((-12, 0, 12)):
            p.append(P("block", (1.3, 0.08, 0.08), (s * 1.05, 1.3 + (k - 1) * 0.2, -0.38), BLACK, rz(s * a)))
    return p + [P("ell", (0.4, 0.28, 0.25), (0, 1.38, -0.34), PINK)]


def book():
    glow = (160, 250, 255)
    p = base("egypt_book_thoth", {glow: WHITE, BLUE: RED}, lambda q: q["pos"].y > 1.8, above=-0.7)
    for side, page in enumerate(q for q in p if q["rgb"] == WHITE and q["size"].x > 2):
        def on(x, h, z, page=page): return page["pos"] + page["rot"] @ Vector((x, h, z))
        if side == 0:  # un œuf au plat
            p += [P("ell", (1.7, 0.16, 1.5), on(0, 0.12, 0), (246, 232, 200), page["rot"]), P("ell", (0.75, 0.5, 0.75), on(0.05, 0.22, 0), GOLD, page["rot"])]
        else:  # une carotte
            for i in range(5):
                p.append(P("ell", (0.62 - i * 0.1,) * 3, on(0, 0.24, -0.45 + i * 0.32), ORANGE, page["rot"]))
            p.append(P("ell", (0.45, 0.2, 0.6), on(0, 0.25, -0.95), GREEN, page["rot"]))
    x, y, z = 0, 2.75, 0.6  # la toque
    p += [cyl(0.9, 1.5, (x, y, z), WHITE), cyl(0.2, 1.56, (x, y - 0.4, z), RED), ball(1.3, (x, y + 0.85, z), WHITE)]
    for i in range(6):
        a = math.radians(i * 60)
        p.append(ball(1.0, (x + math.sin(a) * 0.62, y + 0.72, z + math.cos(a) * 0.62), WHITE))
    return p


VARIANTS = {"variant_brush": brush(), "variant_amphora": amphora(), "variant_wave": wave(), "variant_night": night(), "variant_thinker": thinker(), "variant_david": david(),
            "variant_lady": lady(), "variant_mona": mona(), "variant_scarab": scarab(), "variant_canopic": canopic(), "variant_anubis": anubis(), "variant_crook": crook(),
            "variant_mask": mask(), "variant_pschent": pschent(), "variant_eye": eye(), "variant_book": book()}


def run():
    os.makedirs(OUT, exist_ok=True)
    scene = bpy.data.scenes.get("Relics6") or bpy.data.scenes.new("Relics6")
    for ob in list(scene.collection.objects):
        bpy.data.objects.remove(ob, do_unlink=True)
    atlas = R4.Atlas()
    for rid in sorted(BASE):  # même ordre que relics4 : mêmes cases de l'atlas
        for p in BASE[rid]:
            if p["tag"] != "canvas":
                atlas.index(p["rgb"])
    atlas.index(BLACK)
    for rid, parts in VARIANTS.items():
        for p in parts:
            assert p["tag"] == "canvas" or p["rgb"] in atlas.colors, (rid, p["rgb"], "absente de la palette v4")
    img = bpy.data.images.load(os.path.join(ROOT, "assets/relics4/palette_v4.png"), check_existing=True)
    mat = R4.material(img)
    report, objs = {}, []
    for i, rid in enumerate(VARIANTS):
        ob, info = R4.assemble(rid, VARIANTS[rid], atlas, scene)
        ob.data.materials.append(mat)
        ob.location = ((i % 8) * 1.3, -(i // 8) * 1.4, 0.5)
        objs.append(ob)
        report[rid] = info
    with open(os.path.join(OUT, "relics6_report.json"), "w", encoding="utf-8") as f:
        json.dump(report, f, indent=1)
    R4.export_fbx(objs, os.path.join(OUT, "relics6_all.fbx"), scene)
    return report


print({k: v["tris"] for k, v in run().items()})
