"""Kit v3 des reliques « chunky et assumé » (style v6 du canope). Outils communs : palette par Aile, scène séparée, grille de présentation, export groupé.
Skills : blender-lowpoly-style (silhouette d'abord, gros volumes), blender-lpm-skill (primitives, palette unique, ombrage plat), blender-export-pipelines (préréglage roblox).
JAMAIS lpm.reset() : il efface la session Blender de l'utilisateur. Tout se passe dans la scène « RelicTest ». Avant = -Y, Z haut, base au sol, 1 unité = 1 m."""
import bpy, math, os, sys, importlib

sys.path.insert(0, r"D:/dev/RelicRush/.claude/skills/blender-lpm-skill/scripts")
sys.path.insert(0, r"D:/dev/RelicRush/.claude/skills/blender-export-pipelines/scripts")
import lpm, lpm_kit
importlib.reload(lpm); importlib.reload(lpm_kit)

ROOT = r"D:/dev/RelicRush/assets"

PALETTES = {
    "EGY": [("cream", "#f0e2bf"), ("gold", "#e9b53f"), ("gold_dark", "#a8741f"), ("lapis", "#2748b8"), ("turq", "#27b3a2"), ("carn", "#c23a2c"), ("black", "#1d1612"),
            ("white", "#fbf7ee"), ("sand", "#cdb27a"), ("green", "#3a9a4a"), ("red", "#d4332a"), ("stone", "#8d8576"), ("lapis_dark", "#16286e"), ("jackal", "#2a2420")],
    "CLA": [("cream", "#f0e2bf"), ("gold", "#e9b53f"), ("marble", "#e8e4da"), ("marble_dark", "#b5afa0"), ("wood", "#8a5a2b"), ("wood_dark", "#5a3a1c"), ("black", "#1d1612"),
            ("red", "#c23a2c"), ("blue", "#2b5fb8"), ("terracotta", "#c8683a"), ("white", "#fbf7ee"), ("bronze", "#9a6a2c"), ("green", "#3a8a4a"), ("canvas", "#efe3c7")],
}
P = None
parts_stack = []


def use_world(world):
    """Prépare la scène séparée et la palette de l'Aile (EGY ou CLA)."""
    global P, WORLD
    WORLD = world
    sc = bpy.data.scenes.get("RelicTest") or bpy.data.scenes.new("RelicTest")
    bpy.context.window.scene = sc
    base = PALETTES[world]
    def scaled(hx, k):
        v = [max(0, min(255, round(int(hx.lstrip("#")[i:i + 2], 16) * k))) for i in (0, 2, 4)]
        return "#%02x%02x%02x" % tuple(v)
    # indices : [0, n) base (P[nom] reste l'indice de base), [n, 2n) variante sombre, [2n, 3n) variante claire
    entries = list(base) + [(n_ + "_d", scaled(h, 0.8)) for n_, h in base] + [(n_ + "_l", scaled(h, 1.14)) for n_, h in base]
    P = lpm.Palette([(n_, h, 0.0, 0.6) for n_, h in entries])
    return P


def clear(prefix="REL_"):
    for o in [o for o in bpy.data.objects if o.name.startswith(prefix)]:
        bpy.data.objects.remove(o, do_unlink=True)


def torus(name, R, rho, at=(0, 0, 0), color=0, seg=12, rseg=4, axis="z"):
    """Anneau (tore) ; axis='x' ou 'y' le couche. R = rayon moyen, rho = rayon du tube."""
    verts, faces = [], []
    for i in range(seg):
        a = 2 * math.pi * i / seg
        for k in range(rseg):
            b = 2 * math.pi * k / rseg
            r = R + rho * math.cos(b)
            verts.append((r * math.cos(a), r * math.sin(a), rho * math.sin(b)))
    for i in range(seg):
        for k in range(rseg):
            faces.append((i * rseg + k, ((i + 1) % seg) * rseg + k, ((i + 1) % seg) * rseg + (k + 1) % rseg, i * rseg + (k + 1) % rseg))
    ob = lpm._object(name, lpm._bm_from(verts, faces), color)
    if axis == "x":
        lpm.rotate(ob, 90, "Y")
    elif axis == "y":
        lpm.rotate(ob, 90, "X")
    lpm.move(ob, *at)
    return ob


def stripes_z(ob, z0, step, colors):
    """Peint des rayures horizontales de hauteur `step` à partir de z0 (les couleurs alternent)."""
    for k, col in enumerate(colors):
        lpm.paint(ob, col, where=lambda c, n, i, k=k: int(max(c.z - z0, 0) / step) % len(colors) == k)


def tilt(ob, deg, axis, about):
    lpm.rotate(ob, deg, axis, about=about)
    return ob


def done(name, parts, budget=1500, rig=False, z_range=None):
    """Assemble les pièces en un objet REL_<MONDE>_<nom> (ombrage plat, palette de l'Aile)."""
    prefix = "MON" if rig else "REL"
    ob = lpm.finish(f"{prefix}_{WORLD}_{name}", parts, P, budget=budget, ground=not rig, center=not rig)
    if rig:
        ob.data.polygons  # noqa : le repère du monstre est conservé tel quel
    shade(ob, z0=z_range[0] if z_range else None, z1=z_range[1] if z_range else None)
    return ob


def lay_out(names, spacing=0.9, per_row=8):
    """Pose les objets REL_* en grille pour la planche de contact (ne change pas leurs maillages)."""
    objs = [bpy.data.objects[n] for n in names if n in bpy.data.objects]
    for i, o in enumerate(objs):
        o.location = ((i % per_row) * spacing, -(i // per_row) * spacing, 0)
    return objs


def export_all(world, names, tag="v3"):
    """Exporte UN FBX groupé (préréglage roblox) + la palette de l'Aile en PNG. Les objets restent à leur place de grille."""
    import export_asset
    importlib.reload(export_asset)
    out_dir = os.path.join(ROOT, world, "REL3")
    os.makedirs(out_dir, exist_ok=True)
    fbx = os.path.join(out_dir, f"_all_{world}_{tag}.fbx")
    res = export_asset.run(preset="roblox", objects=names, out=fbx)
    # palette PNG (une case par couleur, grille 8 colonnes)
    base, _mask = P.images(f"pal_{world}")
    png = os.path.join(out_dir, f"palette_{world}_{tag}.png")
    base.filepath_raw = png
    base.file_format = "PNG"
    base.save()
    return {"fbx": fbx, "png": png, "ok": res["ok"], "kb": res["files"][0]["kb"], "cols": P.cols, "rows": P.rows}


def report(names):
    rows = []
    for n in names:
        o = bpy.data.objects.get(n)
        if o:
            rows.append((n, lpm.tri_count(o), tuple(round(v, 3) for v in o.dimensions)))
    return rows


def shade(ob, dark_share=0.22, light_share=0.22, ground_band=0.10, z0=None, z1=None):
    """« Grain voxel » (références de boss : surfaces en petits carrés, volumes ancrés) : chaque face prend l'une des trois teintes de sa couleur (sombre / normale / claire) selon un tirage stable ;
    le bas de l'objet (bande de contact avec le socle) est surtout sombre. Passe par les UV de la palette : Roblox ignore les couleurs de sommets, pas les UV."""
    me = ob.data
    n = len(PALETTES[WORLD])
    attr = me.attributes.get("lpm_color")
    uv = me.uv_layers["UVMap"]
    zs = [v.co.z for v in me.vertices]
    z0 = min(zs) if z0 is None else z0
    z1 = max(zs) if z1 is None else z1
    span = max(z1 - z0, 1e-6)
    for poly in me.polygons:
        base = attr.data[poly.index].value if attr else 0
        h = ((poly.index * 2654435761 + 40503) & 0xFFFFFFFF) / 0xFFFFFFFF
        t = (poly.center.z - z0) / span
        if t < ground_band:
            variant = 1 if h < 0.7 else 0
        else:
            variant = 1 if h < dark_share else (2 if h > 1.0 - light_share else 0)
        u, v = P.uv(base + variant * n)
        for li in poly.loop_indices:
            uv.data[li].uv = (u, v)
    me.update()
    return ob
