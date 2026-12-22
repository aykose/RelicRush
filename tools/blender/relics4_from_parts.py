"""Reliques v4 (refonte « plus Roblox », 2026-12-20) : UN maillage par relique, reconstruit d'après les brouillons en Parts
(tools/studio/build_relics_parts.luau, exportés dans tools/blender/relics4_parts.txt).

Format d'une ligne : id|forme|sx|sy|sz|x,y,z,R00..R22 (CFrame Roblox par rapport au haut du socle)|r,g,b|neon|tag
forme = block, wedge, ball, cyl (axe X), ell (ellipsoïde), head (tête Roblox) ; tag = face (visage classique) ou canvas (toile).

Sortie : une scène « Relics4 » (la scène de l'utilisateur n'est pas touchée), un objet REL4_<id> par relique, un quad
REL4_canvas (toile unité, UV 0-1, la peinture s'y pose en texture), un atlas de couleurs unies, et un FBX groupé.
Repères : Roblox (X, Y haut, avant -Z) -> Blender (-X, Z haut, avant -Y). Chaque objet est centré sur sa boîte et mis à
l'échelle pour que sa plus grande dimension vaille 1 (comme Config/RelicModels)."""
import bpy, bmesh, math, os, json
from mathutils import Matrix, Vector

ROOT = r"C:/Users/alexi/Perso/Projets/RelicRush"
SRC = os.path.join(ROOT, "tools/blender/relics4_parts.txt")
OUT = os.path.join(ROOT, "assets/relics4")
CELL, COLS = 8, 16  # atlas : cases de 8 px, 16 colonnes


def to_blender(v):
    return Vector((-v.x, v.z, v.y))


def parse():
    relics = {}
    for line in open(SRC, encoding="utf-8"):
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        rid, kind, sx, sy, sz, cf, rgb, neon, tag = line.split("|")
        c = [float(t) for t in cf.split(",")]
        rot = Matrix(((c[3], c[4], c[5]), (c[6], c[7], c[8]), (c[9], c[10], c[11])))
        relics.setdefault(rid, []).append({
            "kind": kind, "size": Vector((float(sx), float(sy), float(sz))), "pos": Vector(c[0:3]), "rot": rot,
            "rgb": tuple(int(t) for t in rgb.split(",")), "neon": neon == "neon", "tag": tag,
        })
    return relics


# ---------- primitives, construites dans le repère LOCAL Roblox de la Part (taille réelle) ----------

def prim_box(bm, s):
    geom = bmesh.ops.create_cube(bm, size=1.0)["verts"]
    for v in geom:
        v.co = Vector((v.co.x * s.x, v.co.y * s.y, v.co.z * s.z))
    m = min(s)
    if m >= 0.1:
        edges = list({e for v in geom for e in v.link_edges})
        bmesh.ops.bevel(bm, geom=edges + geom, offset=min(0.07, m * 0.22), segments=2, affect="EDGES", profile=0.5)
    return geom


def prim_wedge(bm, s):
    hx, hy, hz = s.x / 2, s.y / 2, s.z / 2
    # pente de l'arête haute arrière (+Z) vers l'arête basse avant (-Z)
    pts = [(-hx, -hy, -hz), (hx, -hy, -hz), (hx, -hy, hz), (-hx, -hy, hz), (-hx, hy, hz), (hx, hy, hz)]
    vs = [bm.verts.new(p) for p in pts]
    for f in ((0, 3, 2, 1), (3, 4, 5, 2), (0, 1, 5, 4), (0, 4, 3), (1, 2, 5)):
        bm.faces.new([vs[i] for i in f])
    return vs


def prim_sphere(bm, s, seg=16):
    seg = 10 if max(s) < 0.45 else (12 if max(s) < 0.9 else seg)
    geom = bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=max(6, seg // 2 + 2), radius=0.5)["verts"]
    for v in geom:
        v.co = Vector((v.co.x * s.x, v.co.y * s.y, v.co.z * s.z))
    return geom


def prim_cyl(bm, length, diam, axis="X", seg=18, round_caps=0.0):
    seg = 10 if diam < 0.35 else seg
    geom = bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=diam / 2, radius2=diam / 2, depth=length)["verts"]
    if round_caps > 0:
        caps = [e for e in bm.edges if all(v in geom for v in e.verts) and abs(e.verts[0].co.z - e.verts[1].co.z) < 1e-6
                and abs(abs(e.verts[0].co.z) - length / 2) < 1e-6]
        bmesh.ops.bevel(bm, geom=caps, offset=round_caps, segments=3, affect="EDGES", profile=0.5)
        geom = bm.verts[:]  # bmesh neuf par Part : tous ses sommets sont ceux du cylindre
    if axis == "X":
        R = Matrix.Rotation(math.radians(90), 3, "Y")
    else:  # Y
        R = Matrix.Rotation(math.radians(-90), 3, "X")
    for v in geom:
        v.co = R @ v.co
    return geom


def build_part(p):
    """Renvoie un bmesh de la Part dans le repère Roblox du modèle, et la liste (bmesh, couleur) des détails (visage)."""
    bm = bmesh.new()
    s, k = p["size"], p["kind"]
    if k == "block":
        prim_box(bm, s)
    elif k == "wedge":
        prim_wedge(bm, s)
    elif k == "ball":
        d = min(s)
        prim_sphere(bm, Vector((d, d, d)))
    elif k == "ell":
        prim_sphere(bm, s)
    elif k == "cyl":
        prim_cyl(bm, s.x, min(s.y, s.z), "X")
    elif k == "head":
        d = s.x * 0.98
        prim_cyl(bm, s.y * 0.98, d, "Y", seg=20, round_caps=d * 0.28)
    bmesh.ops.transform(bm, matrix=Matrix.Translation(p["pos"]) @ p["rot"].to_4x4(), verts=bm.verts[:])
    out = [(bm, p["rgb"])]
    if p["tag"] == "face":
        out += face_details(p)
    return out


def face_details(p):
    """Visage Roblox classique (deux yeux ovales, sourire) posé sur l'avant (-Z) de la tête."""
    s, r = p["size"], p["size"].x * 0.49
    M = Matrix.Translation(p["pos"]) @ p["rot"].to_4x4()
    black = (26, 24, 30)
    res = []

    def blob(x, y, size):
        bm = bmesh.new()
        prim_sphere(bm, size, seg=12)
        z = -math.sqrt(max(r * r - x * x, 0.0)) + size.z * 0.2
        bmesh.ops.transform(bm, matrix=M @ Matrix.Translation((x, y, z)), verts=bm.verts[:])
        res.append((bm, black))

    for sx in (-1, 1):
        blob(sx * 0.17 * s.x, 0.12 * s.y, Vector((0.1 * s.x, 0.2 * s.y, 0.08)))
    for i in range(7):
        a = math.radians(-60 + i * 20)
        blob(math.sin(a) * 0.24 * s.x, -0.1 * s.y - math.cos(a) * 0.1 * s.y, Vector((0.08 * s.x, 0.07 * s.y, 0.07)))
    return res


# ---------- atlas de couleurs ----------

class Atlas:
    def __init__(self):
        self.colors = []

    def index(self, rgb):
        if rgb not in self.colors:
            self.colors.append(rgb)
        return self.colors.index(rgb)

    def uv(self, rgb):
        i = self.index(rgb)
        rows = 16
        col, row = i % COLS, i // COLS
        return ((col + 0.5) / COLS, 1.0 - (row + 0.5) / rows)

    def save(self, path):
        size = COLS * CELL
        img = bpy.data.images.get("relics4_palette") or bpy.data.images.new("relics4_palette", size, size, alpha=False)
        if img.size[0] != size:
            img.scale(size, size)
        px = [0.0] * (size * size * 4)
        for i, (r, g, b) in enumerate(self.colors):
            col, row = i % COLS, i // COLS
            for yy in range(CELL):
                y = size - 1 - (row * CELL + yy)
                for xx in range(CELL):
                    o = (y * size + col * CELL + xx) * 4
                    px[o:o + 4] = [r / 255, g / 255, b / 255, 1.0]  # image en octets : valeurs sRGB directes
        img.pixels[:] = px
        img.filepath_raw = path
        img.file_format = "PNG"
        img.save()
        return img


def material(img):
    mat = bpy.data.materials.get("REL4_palette") or bpy.data.materials.new("REL4_palette")
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    tex = next((n for n in nt.nodes if n.type == "TEX_IMAGE"), None) or nt.nodes.new("ShaderNodeTexImage")
    tex.image = img
    tex.interpolation = "Closest"
    if not tex.outputs[0].links:
        nt.links.new(tex.outputs[0], bsdf.inputs[0])
    return mat


# ---------- assemblage ----------

def face_outward(bm):
    """2026-12-22 : recalc_face_normals laissait des morceaux entiers à l'envers, que Roblox n'affiche pas (l'anneau de la Couronne était
    transparent). On retourne chaque morceau fermé dont le volume signé est négatif."""
    seen, flip = set(), []
    for f in bm.faces:
        if f in seen:
            continue
        stack, island = [f], []
        seen.add(f)
        while stack:
            g = stack.pop()
            island.append(g)
            for e in g.edges:
                for h in e.link_faces:
                    if h not in seen:
                        seen.add(h)
                        stack.append(h)
        ref = island[0].verts[0].co.copy()
        volume = 0.0
        for g in island:
            vs = [v.co - ref for v in g.verts]
            for i in range(1, len(vs) - 1):
                volume += vs[0].dot(vs[i].cross(vs[i + 1]))
        if volume < 0:
            flip += island
    if flip:
        bmesh.ops.reverse_faces(bm, faces=flip)
    bm.normal_update()
    return len(flip)


def assemble(rid, parts, atlas, scene):
    bm_all = bmesh.new()
    uvl = bm_all.loops.layers.uv.new("UVMap")
    canvas = None
    for p in parts:
        if p["tag"] == "canvas":
            canvas = p
            continue
        for bm, rgb in build_part(p):
            u, v = atlas.uv(rgb)
            me = bpy.data.meshes.new("tmp")
            bm.to_mesh(me)
            bm.free()
            n0 = len(bm_all.faces)
            bm_all.from_mesh(me)
            bpy.data.meshes.remove(me)
            bm_all.faces.ensure_lookup_table()
            for f in bm_all.faces[n0:]:
                for lp in f.loops:
                    lp[uvl].uv = (u, v)
    # Roblox -> Blender
    for v in bm_all.verts:
        v.co = to_blender(v.co)
    bmesh.ops.recalc_face_normals(bm_all, faces=bm_all.faces[:])
    face_outward(bm_all)
    lo = Vector([min(v.co[i] for v in bm_all.verts) for i in range(3)])
    hi = Vector([max(v.co[i] for v in bm_all.verts) for i in range(3)])
    center, dims = (lo + hi) / 2, hi - lo
    k = 1.0 / max(dims)
    for v in bm_all.verts:
        v.co = (v.co - center) * k
    me = bpy.data.meshes.new("REL4_" + rid)
    bm_all.to_mesh(me)
    bm_all.free()
    for poly in me.polygons:
        poly.use_smooth = True
    me.set_sharp_from_angle(angle=math.radians(48))
    ob = bpy.data.objects.new("REL4_" + rid, me)
    scene.collection.objects.link(ob)
    info = {"size": [dims.x * k, dims.z * k, dims.y * k], "tris": sum(len(p.vertices) - 2 for p in me.polygons)}
    if canvas is not None:
        c = to_blender(canvas["pos"]) - center
        # repère Roblox du modèle normalisé : X = -bx, Y = bz, Z = by ; la face avant de la toile est à -Z
        front = c.y - canvas["size"].z / 2  # face avant (vers -Y Blender = -Z Roblox)
        info["canvas"] = {
            "size": [canvas["size"].x * k, canvas["size"].y * k],
            "offset": [-c.x * k, c.z * k, (front - 0.004) * k],
        }
    return ob, info


def canvas_quad(scene):
    """Quad unité 1 x 1 face à l'avant (-Y Blender = -Z Roblox), UV 0-1 : la peinture s'y pose en TextureID."""
    me = bpy.data.meshes.new("REL4_canvas")
    me.from_pydata([(-0.5, 0, -0.5), (0.5, 0, -0.5), (0.5, 0, 0.5), (-0.5, 0, 0.5)], [], [(0, 1, 2, 3)])
    uv = me.uv_layers.new(name="UVMap")
    for i, co in enumerate(((0, 0), (1, 0), (1, 1), (0, 1))):
        uv.data[i].uv = co
    ob = bpy.data.objects.new("REL4_canvas", me)
    scene.collection.objects.link(ob)
    return ob


def run(only=None, export=True):
    os.makedirs(OUT, exist_ok=True)
    scene = bpy.data.scenes.get("Relics4") or bpy.data.scenes.new("Relics4")
    for ob in [o for o in scene.collection.objects if o.name.startswith("REL4_")]:
        me = ob.data
        bpy.data.objects.remove(ob, do_unlink=True)
        if me and me.users == 0:
            bpy.data.meshes.remove(me)
    relics = parse()
    atlas = Atlas()
    for rid in sorted(relics):  # ordre stable des couleurs
        for p in relics[rid]:
            if p["tag"] != "canvas":
                atlas.index(p["rgb"])
    atlas.index((26, 24, 30))
    img = atlas.save(os.path.join(OUT, "palette_v4.png"))
    mat = material(img)
    report, objs = {}, []
    for i, rid in enumerate(sorted(relics)):
        if only and rid not in only:
            continue
        ob, info = assemble(rid, relics[rid], atlas, scene)
        ob.data.materials.append(mat)
        ob.location = ((i % 8) * 1.4, -(i // 8) * 1.6, 0.5)
        objs.append(ob)
        report[rid] = info
    q = canvas_quad(scene)
    q.location = (-1.6, 0, 0.5)
    objs.append(q)
    with open(os.path.join(OUT, "relics4_report.json"), "w", encoding="utf-8") as f:
        json.dump(report, f, indent=1)
    if export:
        export_fbx(objs, os.path.join(OUT, "relics4_all.fbx"), scene)
    return report


def export_fbx(objs, path, scene):
    win = bpy.context.window
    old = win.scene
    win.scene = scene
    try:
        bpy.ops.object.select_all(action="DESELECT")
        saved = [o.location.copy() for o in objs]
        for o in objs:
            o.select_set(True)
        # mêmes réglages que le préréglage « roblox » des anciennes reliques (export_asset.py), qui s'importaient dans le bon sens
        bpy.ops.export_scene.fbx(filepath=path, use_selection=True, object_types={"MESH"},
                                 apply_scale_options="FBX_SCALE_UNITS", use_tspace=False, mesh_smooth_type="FACE",
                                 path_mode="AUTO", embed_textures=False)
        for o, l in zip(objs, saved):
            o.location = l
    finally:
        win.scene = old
