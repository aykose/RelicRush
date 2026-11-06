"""Outils de modélisation des reliques (Blender, Python). Style : LOW-POLY monochrome (la couleur finale vient de la rareté, appliquée par le jeu sur le MeshPart).

Conventions (à respecter pour TOUT modèle de relique) :
  * taille normalisée : la plus grande dimension vaut 1,0 unité Blender (le jeu l'agrandit : ~2,2 studs), origine au CENTRE DU DESSOUS, axe Z vers le haut ;
  * moins de ~800 faces par modèle (mobile) ; ombrage plat ;
  * nom de l'objet = identifiant de la relique dans Config/Relics (ex. art_amphora) ; export FBX + GLB dans assets/3d/relics/.
Utilisation depuis le serveur MCP de Blender : `import sys; sys.path.append(r"D:\\dev\\RelicRush\\tools\\blender"); import relic_kit as K`.
"""
import bpy, bmesh, math, os
from mathutils import Vector, Matrix

OUT = r"D:\dev\RelicRush\assets\3d\relics"
os.makedirs(OUT, exist_ok=True)


def reset():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete()
    for me in list(bpy.data.meshes):
        bpy.data.meshes.remove(me)


def mat(name, rgb):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.diffuse_color = (*rgb, 1)
    m.use_nodes = True
    bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (*rgb, 1)
    bsdf.inputs["Roughness"].default_value = 0.6
    return m


STONE = None


def default_mat():
    global STONE
    if STONE is None or STONE.name not in bpy.data.materials:
        STONE = mat("stone", (0.82, 0.78, 0.70))
    return STONE


def to_obj(bm, name, material=None):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    ob.data.materials.append(material or default_mat())
    return ob


def lathe(profile, segments=14, material=None, name="lathe"):
    """Surface de révolution autour de Z. profile = [(rayon, hauteur), ...] du bas vers le haut."""
    bm = bmesh.new()
    rings = []
    for (r, z) in profile:
        rings.append([bm.verts.new((r * math.cos(2 * math.pi * i / segments), r * math.sin(2 * math.pi * i / segments), z)) for i in range(segments)])
    for k in range(len(rings) - 1):
        for i in range(segments):
            j = (i + 1) % segments
            bm.faces.new((rings[k][i], rings[k][j], rings[k + 1][j], rings[k + 1][i]))
    for idx, up in ((0, False), (len(profile) - 1, True)):
        if profile[idx][0] > 1e-4:
            c = bm.verts.new((0, 0, profile[idx][1]))
            ring = rings[idx]
            for i in range(segments):
                j = (i + 1) % segments
                bm.faces.new((c, ring[i], ring[j]) if up else (c, ring[j], ring[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return to_obj(bm, name, material)


def box(size, loc=(0, 0, 0), rot=(0, 0, 0), material=None, name="box"):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=size, verts=bm.verts)
    bmesh.ops.rotate(bm, verts=bm.verts, cent=(0, 0, 0), matrix=Matrix.Rotation(rot[2], 3, "Z") @ Matrix.Rotation(rot[1], 3, "Y") @ Matrix.Rotation(rot[0], 3, "X"))
    bmesh.ops.translate(bm, verts=bm.verts, vec=loc)
    return to_obj(bm, name, material)


def sphere(radius, loc=(0, 0, 0), scale=(1, 1, 1), segments=10, rings=6, material=None, name="sphere"):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=segments, v_segments=rings, radius=radius)
    bmesh.ops.scale(bm, vec=scale, verts=bm.verts)
    bmesh.ops.translate(bm, verts=bm.verts, vec=loc)
    return to_obj(bm, name, material)


def cylinder(radius, depth, loc=(0, 0, 0), rot=(0, 0, 0), segments=10, material=None, name="cyl", radius2=None):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=segments, radius1=radius, radius2=radius if radius2 is None else radius2, depth=depth)
    bmesh.ops.rotate(bm, verts=bm.verts, cent=(0, 0, 0), matrix=Matrix.Rotation(rot[2], 3, "Z") @ Matrix.Rotation(rot[1], 3, "Y") @ Matrix.Rotation(rot[0], 3, "X"))
    bmesh.ops.translate(bm, verts=bm.verts, vec=loc)
    return to_obj(bm, name, material)


def tube(points, section=0.04, material=None, name="tube"):
    """Tube à section carrée le long d'une polyligne (anses, bras, cordes...)."""
    bm = bmesh.new()
    prev = None
    for (x, y, z) in points:
        ring = [bm.verts.new((x, y + dy, z + dz)) for dy, dz in ((-section, -section), (section, -section), (section, section), (-section, section))]
        if prev:
            for i in range(4):
                j = (i + 1) % 4
                bm.faces.new((prev[i], prev[j], ring[j], ring[i]))
        prev = ring
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return to_obj(bm, name, material)


def join(objs, name):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    ob = bpy.context.view_layer.objects.active
    ob.name = name
    return ob


def finish(ob, name, height=1.0):
    """Origine au centre du dessous, hauteur normalisée, ombrage plat."""
    bpy.context.view_layer.objects.active = ob
    ob.select_set(True)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bb = [ob.matrix_world @ Vector(c) for c in ob.bound_box]
    minz = min(v.z for v in bb)
    maxz = max(v.z for v in bb)
    cx = (min(v.x for v in bb) + max(v.x for v in bb)) / 2
    cy = (min(v.y for v in bb) + max(v.y for v in bb)) / 2
    s = height / (maxz - minz)
    ob.data.transform(Matrix.Translation((-cx, -cy, -minz)))
    ob.data.transform(Matrix.Scale(s, 4))
    ob.name = name
    ob.data.name = name
    bpy.ops.object.shade_flat()
    return ob


def export(ob, name=None):
    name = name or ob.name
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.export_scene.fbx(filepath=os.path.join(OUT, name + ".fbx"), use_selection=True, apply_scale_options="FBX_SCALE_ALL", axis_forward="-Z", axis_up="Y")
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), use_selection=True, export_format="GLB")
    return len(ob.data.polygons)


def finish(ob, name, export=True):
    """Normalise (hauteur 1,0, origine au centre du dessous, ombrage plat) puis exporte FBX + GLB dans OUT. Rend l'objet."""
    ob.name = name
    ob.data.name = name
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    ob.rotation_euler = (0, 0, 0)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    corners = [Vector(c) for c in ob.bound_box]
    lo = Vector((min(c.x for c in corners), min(c.y for c in corners), min(c.z for c in corners)))
    hi = Vector((max(c.x for c in corners), max(c.y for c in corners), max(c.z for c in corners)))
    # Le modèle tient dans un cube de 1 : la plus grande dimension (hauteur, largeur ou profondeur) vaut 1. Un objet plat (scarabée) reste donc plus bas que 1 au lieu de devenir géant.
    height = max(hi.z - lo.z, hi.x - lo.x, hi.y - lo.y, 1e-6)
    center_bottom = Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, lo.z))
    for v in ob.data.vertices:
        v.co = (v.co - center_bottom) / height
    for p in ob.data.polygons:
        p.use_smooth = False
    ob.data.update()
    faces = len(ob.data.polygons)
    if export:
        base = os.path.join(OUT, name)
        bpy.ops.object.select_all(action="DESELECT")
        ob.select_set(True)
        bpy.ops.export_scene.fbx(filepath=base + ".fbx", use_selection=True, apply_unit_scale=True)
        bpy.ops.export_scene.gltf(filepath=base + ".glb", use_selection=True, export_format="GLB")
    return faces
