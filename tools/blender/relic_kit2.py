"""Kit v2 de modélisation des reliques (Blender, Python), conforme à STYLE_GUIDE.md : low poly à FACETTES, flat shading, 3 à 5 couleurs par objet tirées de la palette du MONDE.

Principes :
  * chaque primitive porte une CLÉ DE COULEUR de la palette du monde (ex. "gold", "lapis") ; les familles à trois tons (or, ivoire, bordeaux...) sont ombrées AUTOMATIQUEMENT par face :
    face éclairée = ton clair, côté = ton moyen, face à l'ombre = ton sombre (le guide demande « or clair / moyen / sombre ») ;
  * à l'export, chaque face reçoit un UV au centre de sa couleur dans un ATLAS de palette (une petite image par monde) : Roblox ne garde pas les couleurs de matériau, mais il garde une texture.
    Dans Roblox : MeshPart.TextureID = l'image de l'atlas du monde (aucune couleur à régler) ;
  * le modèle est normalisé : sa plus grande dimension vaut 1, pivot au centre du dessous, axe Z (Blender) vers le haut = Y vers le haut dans Roblox (l'export FBX convertit) ;
  * triangulé avant export (le compteur de triangles est exact) ; nom de l'objet = REL_<MONDE>_<NUM>_<nom> ; fichiers dans assets/<MONDE>/REL/.
Utilisation depuis le serveur MCP de Blender : exec(open(r"D:\\dev\\RelicRush\\tools\\blender\\relics_egy.py", encoding="utf-8").read()).
"""
import math
import os

import bmesh
import bpy
from mathutils import Matrix, Vector

ROOT = r"D:\dev\RelicRush\assets"
PI = math.pi

# --- Palettes (STYLE_GUIDE.md) ------------------------------------------------------------------------------------------------------------------------------------------------
PALETTES = {
    "EGY": {
        "gold_l": "F5C84C", "gold_m": "D9A227", "gold_d": "A87714",
        "lapis": "1F4FA0", "lapis_d": "163A78",
        "turq": "2FB5A8", "carn": "C0402A", "black": "1E1410",
    },
    "CLA": {
        "burg": "7A1E2A", "burg_l": "9A2E3A", "green": "3E5A3A",
        "ivory": "F2E6D0", "marble_s": "D8C8AA", "marble_d": "BCA884",
        "gold_m": "D9A227", "gold_l": "F0C44E", "brown": "3A2416",
    },
}
# Familles ombrées par face : clé -> (clair, moyen, sombre)
FAMILIES = {
    "EGY": {"gold": ("gold_l", "gold_m", "gold_d"), "lapis": ("lapis", "lapis", "lapis_d")},
    "CLA": {
        "ivory": ("ivory", "marble_s", "marble_d"),
        "burgundy": ("burg_l", "burg", "burg"),
        "gold": ("gold_l", "gold_m", "gold_m"),
    },
}
LIGHT = Vector((0.45, -0.55, 0.70)).normalized()

BOOST = 1.6  # finesse globale : multiplie le nombre de segments des surfaces courbes (le guide vise 1 500 à 3 000 triangles par relique)
BEVEL_STEPS = 2  # pas des chanfreins


def _n(count):
    """Nombre de segments après finesse globale (pair, au moins 6)."""
    return max(6, int(round(count * BOOST / 2)) * 2)


WORLD = "EGY"  # monde en cours de construction (fixé par use_world)


def use_world(code):
    global WORLD
    WORLD = code


def hex_rgb(hexstr):
    return tuple(int(hexstr[i : i + 2], 16) / 255 for i in (0, 2, 4))


def _srgb_to_linear(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def mat(key):
    """Matériau Blender d'une clé de couleur (palette du monde ou famille). Les familles prennent leur ton moyen pour l'affichage."""
    name = f"{WORLD}_{key}"
    m = bpy.data.materials.get(name)
    if m is None:
        pal = PALETTES[WORLD]
        fam = FAMILIES[WORLD]
        real = fam[key][1] if key in fam else key
        rgb = hex_rgb(pal[real])
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        lin = tuple(_srgb_to_linear(c) for c in rgb)
        m.diffuse_color = (*lin, 1)
        bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        bsdf.inputs["Base Color"].default_value = (*lin, 1)
        bsdf.inputs["Roughness"].default_value = 0.8
    return m


# --- Scène ------------------------------------------------------------------------------------------------------------------------------------------------------------------------
def reset():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete()
    for me in list(bpy.data.meshes):
        bpy.data.meshes.remove(me)


def to_obj(bm, name, colors):
    """Crée l'objet depuis un bmesh ; `colors` = liste de clés ; face.material_index indexe cette liste."""
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    for key in colors:
        ob.data.materials.append(mat(key))
    return ob


def _xform(bm, loc, rot, scale=(1, 1, 1)):
    if scale != (1, 1, 1):
        bmesh.ops.scale(bm, vec=scale, verts=bm.verts)
    if rot != (0, 0, 0):
        m = Matrix.Rotation(rot[2], 3, "Z") @ Matrix.Rotation(rot[1], 3, "Y") @ Matrix.Rotation(rot[0], 3, "X")
        bmesh.ops.rotate(bm, verts=bm.verts, cent=(0, 0, 0), matrix=m)
    bmesh.ops.translate(bm, verts=bm.verts, vec=loc)


def box(size, loc=(0, 0, 0), rot=(0, 0, 0), color="gold", bevel=0.0):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=size, verts=bm.verts)
    if bevel > 0:
        bmesh.ops.bevel(bm, geom=bm.edges[:], offset=bevel, segments=BEVEL_STEPS, affect="EDGES")
    _xform(bm, loc, rot)
    return to_obj(bm, "box", [color])


def sphere(r, loc=(0, 0, 0), scale=(1, 1, 1), color="gold", seg=12, rings=8, rot=(0, 0, 0)):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=_n(seg), v_segments=_n(rings), radius=r)
    _xform(bm, loc, rot, scale)
    return to_obj(bm, "sphere", [color])


def cyl(r, h, loc=(0, 0, 0), rot=(0, 0, 0), color="gold", seg=12, r2=None):
    """Cylindre ou cône tronqué, centré sur `loc` (axe Z avant rotation)."""
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=_n(seg), radius1=r, radius2=r if r2 is None else r2, depth=h)
    _xform(bm, loc, rot)
    return to_obj(bm, "cyl", [color])


def lathe(profile, colors="gold", seg=16, loc=(0, 0, 0), scale=(1, 1, 1)):
    """Surface de révolution autour de Z. profile = [(rayon, hauteur), ...] du bas vers le haut. `colors` : une clé ou une liste (une par bande entre deux anneaux, répétée si plus courte)."""
    bm = bmesh.new()
    seg = _n(seg)
    keys = [colors] if isinstance(colors, str) else list(colors)
    rings = []
    for r, z in profile:
        rings.append([bm.verts.new((r * math.cos(2 * PI * i / seg), r * math.sin(2 * PI * i / seg), z)) for i in range(seg)])
    for k in range(len(rings) - 1):
        for i in range(seg):
            j = (i + 1) % seg
            f = bm.faces.new((rings[k][i], rings[k][j], rings[k + 1][j], rings[k + 1][i]))
            f.material_index = k % len(keys)
    for idx, up in ((0, False), (len(profile) - 1, True)):
        if profile[idx][0] > 1e-4:
            c = bm.verts.new((0, 0, profile[idx][1]))
            for i in range(seg):
                j = (i + 1) % seg
                f = bm.faces.new((c, rings[idx][i], rings[idx][j]) if up else (c, rings[idx][j], rings[idx][i]))
                f.material_index = (idx if idx < len(keys) else len(keys) - 1) % len(keys)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    _xform(bm, loc, (0, 0, 0), scale)
    return to_obj(bm, "lathe", keys)


def torus(R, r, loc=(0, 0, 0), rot=(0, 0, 0), color="gold", seg=16, tseg=6, scale=(1, 1, 1)):
    bm = bmesh.new()
    seg, tseg = _n(seg), max(4, int(round(tseg * 1.3)))
    rings = []
    for i in range(seg):
        a = 2 * PI * i / seg
        ring = []
        for j in range(tseg):
            b = 2 * PI * j / tseg
            rad = R + r * math.cos(b)
            ring.append(bm.verts.new((rad * math.cos(a), rad * math.sin(a), r * math.sin(b))))
        rings.append(ring)
    for i in range(seg):
        for j in range(tseg):
            bm.faces.new((rings[i][j], rings[(i + 1) % seg][j], rings[(i + 1) % seg][(j + 1) % tseg], rings[i][(j + 1) % tseg]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    _xform(bm, loc, rot, scale)
    return to_obj(bm, "torus", [color])


def gem(loc, size=0.1, color="carn", rot=(0, 0, 0), sides=4, flat=1.0):
    """Gemme en losange (bipyramide) : « gemmes en losange » du guide."""
    bm = bmesh.new()
    top = bm.verts.new((0, 0, size * 1.1))
    bot = bm.verts.new((0, 0, -size * 1.1))
    ring = [bm.verts.new((size * math.cos(2 * PI * i / sides), size * flat * math.sin(2 * PI * i / sides), 0)) for i in range(sides)]
    for i in range(sides):
        j = (i + 1) % sides
        bm.faces.new((top, ring[i], ring[j]))
        bm.faces.new((bot, ring[j], ring[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    _xform(bm, loc, rot)
    return to_obj(bm, "gem", [color])


def bar(p1, p2, t=0.05, color="gold", bevel=0.0):
    a, b = Vector(p1), Vector(p2)
    d = b - a
    e = Vector((0, 0, 1)).rotation_difference(d).to_euler()
    return box((t, t, d.length), tuple((a + b) / 2), tuple(e), color, bevel)


def arc(center, radius, a0, a1, t=0.05, steps=10, color="gold", plane="xz", depth=None):
    """Arc fait de barres (anses, boucles, cornes)."""
    parts = []
    cx, cy, cz = center
    for i in range(steps):
        u0 = a0 + (a1 - a0) * i / steps
        u1 = a0 + (a1 - a0) * (i + 1) / steps
        if plane == "xz":
            p0 = (cx + radius * math.cos(u0), cy, cz + radius * math.sin(u0))
            p1 = (cx + radius * math.cos(u1), cy, cz + radius * math.sin(u1))
        else:
            p0 = (cx + radius * math.cos(u0), cy + radius * math.sin(u0), cz)
            p1 = (cx + radius * math.cos(u1), cy + radius * math.sin(u1), cz)
        parts.append(bar(p0, p1, t, color))
    return parts


def radial(n, fn, start=0.0):
    """Répète `fn(angle)` n fois autour de Z (rayons, plumes, pétales...). `fn` rend un objet ou une liste."""
    out = []
    for i in range(n):
        item = fn(start + 2 * PI * i / n)
        out.extend(item if isinstance(item, list) else [item])
    return out


def flat(items):
    out = []
    for it in items:
        out.extend(flat(it) if isinstance(it, list) else [it])
    return out


def join(objs, name):
    bpy.ops.object.select_all(action="DESELECT")
    objs = flat(objs)
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    ob = bpy.context.view_layer.objects.active
    ob.name = name
    ob.data.name = name
    return ob


# --- Finition : ombrage par face, UV d'atlas, triangulation, normalisation, export ----------------------------------------------------------------------------------
def atlas_order(world):
    """Ordre des cases de l'atlas (grille 4 x 4) : les couleurs de la palette dans l'ordre du dictionnaire."""
    return list(PALETTES[world].keys())


def cell_uv(world, color_key):
    index = atlas_order(world).index(color_key)
    col, row = index % 4, index // 4
    return ((col + 0.5) / 4, 1 - (row + 0.5) / 4)


LAST_NORM = None  # (cx, cy, cz, taille) de la dernière normalisation : une toile se normalise comme son cadre


def finish(ob, name, world, out_dir=None, export=True, norm=None, keep_uv=False):
    """Ombre les faces des familles, pose les UV de l'atlas, triangule, normalise (plus grande dimension = 1, pivot centre du dessous) et exporte en FBX. Rend le nombre de triangles."""
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    ob.name = name
    ob.data.name = name
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    me = ob.data
    slots = [s.material.name[len(world) + 1 :] if s.material else None for s in ob.material_slots]
    fam = FAMILIES[world]
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    bm.faces.ensure_lookup_table()
    bm.normal_update()
    uv_layer = bm.loops.layers.uv.verify()
    resolved_keys = []
    for f in bm.faces:
        key = slots[f.material_index] if f.material_index < len(slots) else "gold"
        if key in fam:
            d = f.normal.dot(LIGHT)
            tone = fam[key][0] if d > 0.35 else (fam[key][2] if d < -0.05 else fam[key][1])
        else:
            tone = key
        if tone not in resolved_keys:
            resolved_keys.append(tone)
        f.material_index = resolved_keys.index(tone)
        if not keep_uv:
            u, v = cell_uv(world, tone)
            for loop in f.loops:
                loop[uv_layer].uv = (u, v)
    # Normalisation : plus grande dimension = 1, pivot au centre du dessous.
    xs = [v.co.x for v in bm.verts]
    ys = [v.co.y for v in bm.verts]
    zs = [v.co.z for v in bm.verts]
    global LAST_NORM
    if norm is None:
        size = max(max(xs) - min(xs), max(ys) - min(ys), max(zs) - min(zs), 1e-6)
        cx, cy, cz = (max(xs) + min(xs)) / 2, (max(ys) + min(ys)) / 2, min(zs)
    else:
        cx, cy, cz, size = norm
    LAST_NORM = (cx, cy, cz, size)
    for v in bm.verts:
        v.co = ((v.co.x - cx) / size, (v.co.y - cy) / size, (v.co.z - cz) / size)
    indices = [f.material_index for f in bm.faces]
    bm.to_mesh(me)
    bm.free()
    me.materials.clear()  # remet tous les indices à 0 : on les réécrit juste après
    for key in resolved_keys:
        pal = PALETTES[world][key]
        m = mat_exact(world, key, pal)
        me.materials.append(m)
    for p, index in zip(me.polygons, indices):
        p.material_index = index
        p.use_smooth = False
    me.update()
    tris = len(me.polygons)
    if export:
        folder = out_dir or os.path.join(ROOT, world, "REL")
        os.makedirs(folder, exist_ok=True)
        bpy.ops.object.select_all(action="DESELECT")
        ob.select_set(True)
        loc = ob.location.copy()
        ob.location = (0, 0, 0)
        bpy.ops.export_scene.fbx(filepath=os.path.join(folder, name + ".fbx"), use_selection=True, apply_unit_scale=True, mesh_smooth_type="FACE")
        ob.location = loc
    return tris


def mat_exact(world, key, hexstr):
    name = f"{world}_{key}"
    m = bpy.data.materials.get(name)
    if m is None:
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        lin = tuple(_srgb_to_linear(c) for c in hex_rgb(hexstr))
        m.diffuse_color = (*lin, 1)
        bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        bsdf.inputs["Base Color"].default_value = (*lin, 1)
        bsdf.inputs["Roughness"].default_value = 0.8
    return m


def write_atlas(world):
    """Écrit l'atlas de palette du monde : assets/<MONDE>/palette_<MONDE>.png (128 x 128, grille 4 x 4, une couleur par case)."""
    size = 128
    cell = size // 4
    img = bpy.data.images.new(f"palette_{world}", size, size, alpha=False)
    pixels = [0.0] * (size * size * 4)
    for index, key in enumerate(atlas_order(world)):
        r, g, b = hex_rgb(PALETTES[world][key])
        col, row = index % 4, index // 4
        for y in range(cell):
            for x in range(cell):
                px = col * cell + x
                py = size - 1 - (row * cell + y)
                o = (py * size + px) * 4
                pixels[o : o + 4] = [r, g, b, 1.0]
    img.pixels = pixels
    path = os.path.join(ROOT, world, f"palette_{world}.png")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)
    return path


def make_canvas(shape, cx, cz, w, h, y=-0.03, seg=32):
    """Toile plane (rectangle ou ellipse) tournée vers l'avant (-Y), UV 0-1 plaqués : la peinture 2D s'applique en texture (TextureID) sur cette pièce. Coordonnées d'avant normalisation."""
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.verify()
    if shape == "rect":
        pts = [(-w / 2, -h / 2), (w / 2, -h / 2), (w / 2, h / 2), (-w / 2, h / 2)]
        verts = [bm.verts.new((cx + px, y, cz + pz)) for px, pz in pts]
        faces = [bm.faces.new(verts)]
    else:
        verts = [bm.verts.new((cx + (w / 2) * math.cos(2 * PI * i / seg), y, cz + (h / 2) * math.sin(2 * PI * i / seg))) for i in range(seg)]
        center = bm.verts.new((cx, y, cz))
        faces = [bm.faces.new((center, verts[(i + 1) % seg], verts[i])) for i in range(seg)]
    for f in faces:
        f.material_index = 0
        for loop in f.loops:
            co = loop.vert.co
            loop[uv_layer].uv = ((co.x - cx) / w + 0.5, (co.z - cz) / h + 0.5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    for f in bm.faces:
        if f.normal.y > 0:
            f.normal_flip()
    return to_obj(bm, "canvas", ["ivory"])


def export_combined(world, objs):
    """Un seul FBX avec toutes les pièces du monde (rangées en grille) : assets/<MONDE>/REL/_all_<MONDE>.fbx. Un seul téléversement Roblox ; chaque MeshPart garde le nom de son objet."""
    folder = os.path.join(ROOT, world, "REL")
    os.makedirs(folder, exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    for ob in objs:
        ob.select_set(True)
    path = os.path.join(folder, f"_all_{world}.fbx")
    bpy.ops.export_scene.fbx(filepath=path, use_selection=True, apply_unit_scale=True, mesh_smooth_type="FACE")
    return path
