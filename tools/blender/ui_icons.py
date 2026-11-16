"""Icônes 3D de l'interface (thème Classique) : objets chunky, bords biseautés, contour sombre (coque inversée), rendu transparent 256 px.
Usage dans le Blender live : exec(open(r'D:\\dev\\RelicRush\\tools\\blender\\ui_icons.py').read()); render_all(r'D:\\dev\\RelicRush\\assets\\ui\\icons3d') ou build('coin') puis look.
"""
import bpy, bmesh, math, os
from mathutils import Vector

PAL = {
    'gold': (0.94, 0.70, 0.18), 'gold_d': (0.70, 0.42, 0.08), 'gold_l': (1.0, 0.88, 0.45),
    'blue': (0.20, 0.55, 0.95), 'blue_l': (0.55, 0.85, 1.0), 'purple': (0.55, 0.25, 0.85), 'purple_l': (0.80, 0.55, 1.0),
    'green': (0.25, 0.80, 0.30), 'green_d': (0.10, 0.45, 0.15), 'red': (0.90, 0.22, 0.25), 'red_d': (0.55, 0.10, 0.15),
    'wood': (0.55, 0.30, 0.14), 'wood_d': (0.32, 0.16, 0.07), 'cream': (0.98, 0.93, 0.78), 'white': (1, 1, 1),
    'orange': (0.98, 0.55, 0.12), 'steel': (0.72, 0.76, 0.85), 'ink': (0.07, 0.04, 0.12),
}


def _srgb(c):
    return tuple(x ** 2.2 for x in c)


def mat(name, color, rough=0.45, metal=0.0):
    m = bpy.data.materials.get(name)
    if m is None:
        m = bpy.data.materials.new(name)
        m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
    b.inputs['Base Color'].default_value = (*_srgb(PAL[color] if isinstance(color, str) else color), 1)
    b.inputs['Roughness'].default_value = rough
    b.inputs['Metallic'].default_value = metal
    return m


def outline_mat():
    m = bpy.data.materials.get('ico_outline')
    if m is None:
        m = bpy.data.materials.new('ico_outline')
        m.use_nodes = True
        m.use_backface_culling = True
        nt = m.node_tree
        for n in list(nt.nodes):
            nt.nodes.remove(n)
        out = nt.nodes.new('ShaderNodeOutputMaterial')
        em = nt.nodes.new('ShaderNodeEmission')
        em.inputs['Color'].default_value = (*_srgb(PAL['ink']), 1)
        nt.links.new(em.outputs[0], out.inputs[0])
    return m


def finish(obj, color, bevel=0.04, outline=0.035, rough=0.4, metal=0.0, smooth=True):
    obj.data.materials.clear()
    obj.data.materials.append(mat('ico_' + (color if isinstance(color, str) else 'c%d' % hash(color)), color, rough, metal))
    if bevel:
        m = obj.modifiers.new('bev', 'BEVEL')
        m.width = bevel
        m.segments = 3
        m.limit_method = 'ANGLE'
    if smooth:
        for p in obj.data.polygons:
            p.use_smooth = True
    return obj


def add_outline(objs, t=0.035):
    for o in objs:
        s = o.modifiers.new('outl', 'SOLIDIFY')
        s.thickness = t
        s.offset = 1
        s.use_flip_normals = True
        s.material_offset = len(o.data.materials)
        o.data.materials.append(outline_mat())


def box(size, loc=(0, 0, 0), color='gold', **k):
    bpy.ops.mesh.primitive_cube_add(location=loc)
    o = bpy.context.object
    o.scale = (size[0] / 2, size[1] / 2, size[2] / 2)
    bpy.ops.object.transform_apply(scale=True)
    return finish(o, color, **k)


def cyl(r, h, loc=(0, 0, 0), color='gold', v=32, rot=(0, 0, 0), **k):
    bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=h, vertices=v, location=loc, rotation=rot)
    return finish(bpy.context.object, color, **k)


def sph(r, loc=(0, 0, 0), color='gold', scale=(1, 1, 1), **k):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=r, location=loc, segments=32, ring_count=16)
    o = bpy.context.object
    o.scale = scale
    bpy.ops.object.transform_apply(scale=True)
    return finish(o, color, bevel=0, **k)


def tor(R, r, loc=(0, 0, 0), color='gold', rot=(0, 0, 0), **k):
    bpy.ops.mesh.primitive_torus_add(major_radius=R, minor_radius=r, location=loc, rotation=rot, major_segments=40, minor_segments=14)
    return finish(bpy.context.object, color, bevel=0, **k)


def cone(r1, r2, h, loc=(0, 0, 0), color='gold', v=24, **k):
    bpy.ops.mesh.primitive_cone_add(radius1=r1, radius2=r2, depth=h, vertices=v, location=loc)
    return finish(bpy.context.object, color, **k)


def poly_prism(points, depth, color='gold', **k):
    """Prisme extrudé d'un polygone 2D (plan XZ, épaisseur le long de Y)."""
    me = bpy.data.meshes.new('prism')
    bm = bmesh.new()
    vs = [bm.verts.new((x, -depth / 2, z)) for x, z in points]
    bm.faces.new(vs)
    bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
    r = bmesh.ops.extrude_face_region(bm, geom=bm.faces[:])
    vv = [e for e in r['geom'] if isinstance(e, bmesh.types.BMVert)]
    bmesh.ops.translate(bm, vec=(0, depth, 0), verts=vv)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new('prism', me)
    bpy.context.collection.objects.link(o)
    return finish(o, color, **k)


def clear():
    for o in list(bpy.data.objects):
        if o.name.startswith(('Camera', 'Sun', 'Fill')) is False:
            bpy.data.objects.remove(o, do_unlink=True)
    for m in list(bpy.data.meshes):
        if m.users == 0:
            bpy.data.meshes.remove(m)


def setup_scene(size=256):
    sc = bpy.context.scene
    for e in ('BLENDER_EEVEE_NEXT', 'BLENDER_EEVEE'):
        try:
            sc.render.engine = e
            break
        except TypeError:
            pass
    sc.render.film_transparent = True
    sc.render.resolution_x = sc.render.resolution_y = size
    sc.render.image_settings.file_format = 'PNG'
    sc.render.image_settings.color_mode = 'RGBA'
    try:
        sc.view_settings.view_transform = 'Standard'
    except TypeError:
        pass
    w = sc.world or bpy.data.worlds.new('W')
    sc.world = w
    w.use_nodes = True
    bg = next(n for n in w.node_tree.nodes if n.type == 'BACKGROUND')
    bg.inputs['Color'].default_value = (0.9, 0.92, 1.0, 1)
    bg.inputs['Strength'].default_value = 0.9
    for o in [o for o in bpy.data.objects if o.type in ('CAMERA', 'LIGHT') and o.name.startswith(('Cam', 'Sun', 'Fill', 'Light'))]:
        bpy.data.objects.remove(o, do_unlink=True)
    cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam'))
    bpy.context.collection.objects.link(cam)
    cam.data.type = 'ORTHO'
    cam.data.ortho_scale = 2.6
    cam.location = (0, -6, 2.2)
    cam.rotation_euler = (math.radians(75), 0, 0)
    sc.camera = cam
    sun = bpy.data.objects.new('Sun', bpy.data.lights.new('Sun', 'SUN'))
    bpy.context.collection.objects.link(sun)
    sun.data.energy = 4.0
    sun.rotation_euler = (math.radians(50), math.radians(10), math.radians(-35))
    fill = bpy.data.objects.new('Fill', bpy.data.lights.new('Fill', 'SUN'))
    bpy.context.collection.objects.link(fill)
    fill.data.energy = 1.2
    fill.rotation_euler = (math.radians(60), 0, math.radians(140))


def group(objs, name):
    root = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(root)
    for o in objs:
        o.parent = root
    return root


# ---------------------------------------------------------------- les icônes
def i_coin():
    a = cyl(1.0, 0.28, color='gold', v=40, rot=(math.radians(90), 0, 0), metal=0.3, rough=0.35)
    b = tor(0.86, 0.07, (0, -0.15, 0), 'gold_d', rot=(math.radians(90), 0, 0))
    c = cyl(0.62, 0.05, (0, -0.15, 0), 'gold_l', rot=(math.radians(90), 0, 0), bevel=0.01)
    star = poly_prism([(math.sin(i * math.pi / 5) * (0.42 if i % 2 == 0 else 0.18), math.cos(i * math.pi / 5) * (0.42 if i % 2 == 0 else 0.18)) for i in range(10)], 0.06, 'gold_d', bevel=0.01)
    star.location = (0, -0.2, 0)
    return [a, b, c, star]


def i_gem():
    top = cone(0.95, 0.55, 0.5, (0, 0, 0.55), 'blue', v=8, bevel=0.02)
    bot = cone(0.0, 0.95, 0.9, (0, 0, -0.2), 'blue', v=8, bevel=0.0)
    bot.rotation_euler = (0, 0, 0)
    sh = sph(0.12, (-0.35, -0.5, 0.65), 'white', scale=(1, 0.4, 1.4))
    return [top, bot, sh]


def i_chest():
    base = box((1.7, 1.1, 0.8), (0, 0, -0.25), 'wood', bevel=0.06)
    lid = cyl(0.55, 1.7, (0, 0, 0.2), 'wood', v=24, rot=(0, math.radians(90), 0), bevel=0.02)
    lid.scale = (1, 1, 1)
    band1 = box((0.18, 1.18, 0.9), (-0.55, 0, -0.25), 'gold', bevel=0.03, metal=0.3)
    band2 = box((0.18, 1.18, 0.9), (0.55, 0, -0.25), 'gold', bevel=0.03, metal=0.3)
    lock = box((0.3, 0.1, 0.34), (0, -0.58, 0.05), 'gold_l', bevel=0.03, metal=0.3)
    return [base, lid, band1, band2, lock]


def i_chest_choice():
    """Caisse « Aile au choix » : coffre violet à bandes dorées et grosse étoile sur le devant."""
    base = box((1.7, 1.1, 0.8), (0, 0, -0.25), 'purple', bevel=0.06)
    lid = cyl(0.55, 1.7, (0, 0, 0.2), 'purple', v=24, rot=(0, math.radians(90), 0), bevel=0.02)
    b1 = box((0.18, 1.18, 0.9), (-0.55, 0, -0.25), 'gold', bevel=0.03, metal=0.3)
    b2 = box((0.18, 1.18, 0.9), (0.55, 0, -0.25), 'gold', bevel=0.03, metal=0.3)
    star = poly_prism([(math.sin(i * math.pi / 5) * (0.34 if i % 2 == 0 else 0.15), math.cos(i * math.pi / 5) * (0.34 if i % 2 == 0 else 0.15)) for i in range(10)], 0.1, 'gold_l', bevel=0.02)
    star.location = (0, -0.6, 0.0)
    return [base, lid, b1, b2, star]


def _disk(x, y, z, r=0.5, tilt=0.0):
    a = cyl(r, 0.14, (x, y, z), 'gold', v=32, rot=(math.radians(90) + tilt, 0, 0), metal=0.3, rough=0.35)
    b = tor(r * 0.72, 0.035, (x, y - 0.08, z), 'gold_d', rot=(math.radians(90) + tilt, 0, 0))
    return [a, b]


def i_coins_s():
    """Petite pile : 3 pièces empilées en quinconce."""
    out = []
    for k, (x, z) in enumerate([(-0.45, -0.55), (0.35, -0.5), (-0.05, -0.05)]):
        a = cyl(0.62, 0.22, (x, 0, z), 'gold', v=32, metal=0.3, rough=0.35)
        b = tor(0.46, 0.04, (x, 0, z + 0.12), 'gold_d')
        out += [a, b]
    return out


def i_coins_m():
    """Sac de pièces : sac rebondi, col ficelé, pièce collée devant."""
    body = sph(0.95, (0, 0, -0.25), 'wood', scale=(1, 0.85, 0.95), rough=0.7)
    neck = cyl(0.34, 0.35, (0, 0, 0.62), 'wood', v=24, bevel=0.03, rough=0.7)
    tie = tor(0.36, 0.07, (0, 0, 0.5), 'gold', metal=0.3)
    top = cone(0.5, 0.3, 0.35, (0, 0, 0.95), 'wood', v=24, bevel=0.03, rough=0.7)
    front = cyl(0.42, 0.12, (0, -0.72, -0.25), 'gold', v=32, rot=(math.radians(90), 0, 0), metal=0.3)
    star = poly_prism([(math.sin(i * math.pi / 5) * (0.26 if i % 2 == 0 else 0.11), math.cos(i * math.pi / 5) * (0.26 if i % 2 == 0 else 0.11)) for i in range(10)], 0.05, 'gold_d', bevel=0.01)
    star.location = (0, -0.82, -0.25)
    return [body, neck, tie, top, front, star]


def i_coins_l():
    """Grand pack : coffre ouvert qui déborde de pièces."""
    base = box((1.9, 1.2, 0.9), (0, 0, -0.55), 'wood', bevel=0.06)
    b1 = box((0.2, 1.28, 1.0), (-0.65, 0, -0.55), 'gold', bevel=0.03, metal=0.3)
    b2 = box((0.2, 1.28, 1.0), (0.65, 0, -0.55), 'gold', bevel=0.03, metal=0.3)
    fill = box((1.7, 1.0, 0.2), (0, 0, -0.08), 'gold_d', bevel=0.04, metal=0.3)
    out = [base, b1, b2, fill]
    for x, y, z, t in [(-0.55, -0.1, 0.25, 0.3), (0.0, -0.15, 0.4, -0.2), (0.55, -0.1, 0.25, 0.25), (-0.25, 0.1, 0.65, 0.1), (0.3, 0.05, 0.7, -0.1)]:
        out += _disk(x, y, z, 0.42, t)
    return out


def i_gift():
    b = box((1.4, 1.4, 1.0), (0, 0, -0.2), 'red', bevel=0.07)
    lid = box((1.55, 1.55, 0.3), (0, 0, 0.45), 'red', bevel=0.06)
    r1 = box((0.28, 1.58, 1.1), (0, 0, -0.15), 'gold', bevel=0.04)
    r2 = box((1.58, 0.28, 1.1), (0, 0, -0.15), 'gold', bevel=0.04)
    bow1 = tor(0.3, 0.12, (-0.32, 0, 0.82), 'gold', rot=(math.radians(90), 0, math.radians(30)))
    bow2 = tor(0.3, 0.12, (0.32, 0, 0.82), 'gold', rot=(math.radians(90), 0, math.radians(-30)))
    knot = sph(0.17, (0, 0, 0.78), 'gold_l')
    return [b, lid, r1, r2, bow1, bow2, knot]


def i_ticket():
    pts = []
    w, h = 1.15, 0.65
    pts = [(-w, -h), (w, -h), (w, -0.15), (w - 0.15, 0), (w, 0.15), (w, h), (-w, h), (-w, 0.15), (-w + 0.15, 0), (-w, -0.15)]
    t = poly_prism(pts, 0.22, 'orange', bevel=0.04)
    s = poly_prism([(math.sin(i * math.pi / 5) * (0.32 if i % 2 == 0 else 0.14), math.cos(i * math.pi / 5) * (0.32 if i % 2 == 0 else 0.14)) for i in range(10)], 0.08, 'cream', bevel=0.01)
    s.location = (0, -0.14, 0)
    d = box((0.06, 0.08, 1.0), (0.62, -0.12, 0), 'cream', bevel=0.01)
    d.scale = (1, 1, 1)
    return [t, s, d]


def i_flask():
    body = sph(0.8, (0, 0, -0.2), 'purple', rough=0.2)
    neck = cyl(0.26, 0.7, (0, 0, 0.62), 'blue_l', v=24, bevel=0.03, rough=0.15)
    cork = cyl(0.3, 0.22, (0, 0, 1.05), 'wood', v=24, bevel=0.03)
    liq = sph(0.62, (0, -0.02, -0.28), 'purple_l', scale=(1, 0.9, 0.8))
    bub = sph(0.13, (-0.3, -0.55, 0.0), 'white', scale=(1, 0.5, 1))
    return [body, neck, cork, bub]


def i_star():
    pts = [(math.sin(i * math.pi / 5) * (1.0 if i % 2 == 0 else 0.46), math.cos(i * math.pi / 5) * (1.0 if i % 2 == 0 else 0.46)) for i in range(10)]
    s = poly_prism(pts, 0.35, 'gold', bevel=0.08, metal=0.2)
    s.location = (0, 0, 0.05)
    i = poly_prism([(x * 0.55, z * 0.55) for x, z in pts], 0.12, 'gold_l', bevel=0.03)
    i.location = (0, -0.2, 0.05)
    return [s, i]


def i_crown():
    band = cyl(0.85, 0.55, (0, 0, -0.4), 'gold', v=32, bevel=0.05, metal=0.3)
    out = [band]
    for k in range(5):
        a = k * 2 * math.pi / 5
        x, y = math.sin(a) * 0.6, -math.cos(a) * 0.6
        out.append(cone(0.34, 0.06, 0.95, (x, y, 0.3), 'gold', v=16, bevel=0.02, metal=0.3))
        out.append(sph(0.15, (x, y, 0.82), ['red', 'blue', 'green', 'purple', 'orange'][k]))
    out.append(sph(0.17, (0, -0.84, -0.4), 'red', scale=(1, 0.6, 1)))
    out.append(sph(0.13, (-0.5, -0.69, -0.4), 'blue', scale=(1, 0.6, 1)))
    out.append(sph(0.13, (0.5, -0.69, -0.4), 'blue', scale=(1, 0.6, 1)))
    return out


def i_bag():
    b = cone(0.85, 1.0, 1.6, (0, 0, -0.15), 'blue', v=4, bevel=0.05)
    b.rotation_euler = (0, 0, math.radians(45))
    b.scale = (1.0, 0.55, 1.0)
    h = tor(0.4, 0.07, (0, -0.1, 0.75), 'cream', rot=(math.radians(90), 0, 0))
    st = poly_prism([(math.sin(i * math.pi / 5) * (0.3 if i % 2 == 0 else 0.13), math.cos(i * math.pi / 5) * (0.3 if i % 2 == 0 else 0.13)) for i in range(10)], 0.06, 'gold', bevel=0.01)
    st.location = (0, -0.62, -0.1)
    return [b, h, st]


def i_lock():
    body = box((1.4, 0.9, 1.1), (0, 0, -0.35), 'gold', bevel=0.12, metal=0.3)
    sh = tor(0.45, 0.14, (0, 0, 0.35), 'steel', rot=(math.radians(90), 0, 0), metal=0.5)
    key = cyl(0.14, 0.1, (0, -0.48, -0.3), 'gold_d', rot=(math.radians(90), 0, 0))
    key2 = box((0.1, 0.1, 0.34), (0, -0.48, -0.5), 'gold_d', bevel=0.02)
    return [body, sh, key, key2]


def i_check():
    pts = [(-1.0, 0.0), (-0.6, 0.4), (-0.25, -0.05), (0.7, 0.95), (1.1, 0.55), (-0.25, -0.85)]
    c = poly_prism(pts, 0.4, 'green', bevel=0.07)
    c.location = (0, 0, -0.1)
    return [c]


def i_question():
    bpy.ops.object.text_add(location=(0, 0, 0))
    t = bpy.context.object
    t.data.body = '?'
    t.data.extrude = 0.16
    t.data.size = 1.9
    t.data.align_x = 'CENTER'
    t.data.bevel_depth = 0.04
    t.rotation_euler = (math.radians(90), 0, 0)
    bpy.context.view_layer.objects.active = t
    t.select_set(True)
    bpy.ops.object.convert(target='MESH')
    t = bpy.context.object
    t.location = (0, 0, -0.95)
    finish(t, 'purple', bevel=0, rough=0.3)
    return [t]



def _star_pts(r1, r2, n=5):
    return [(math.sin(i * math.pi / n) * (r1 if i % 2 == 0 else r2), math.cos(i * math.pi / n) * (r1 if i % 2 == 0 else r2)) for i in range(2 * n)]


def i_bell():
    """Bouclier (alarme) : écu bleu à bord doré, étoile sur le devant."""
    pts = [(-0.85, 0.85), (0.85, 0.85), (0.85, 0.0), (0.7, -0.5), (0.0, -1.05), (-0.7, -0.5), (-0.85, 0.0)]
    rim = poly_prism(pts, 0.3, 'gold', bevel=0.06, metal=0.3)
    inner = poly_prism([(x * 0.78, z * 0.78 + 0.02) for x, z in pts], 0.12, 'blue', bevel=0.03)
    inner.location = (0, -0.18, 0)
    st = poly_prism(_star_pts(0.34, 0.15), 0.06, 'gold_l', bevel=0.01)
    st.location = (0, -0.28, 0.05)
    return [rim, inner, st]


def i_book():
    cover = box((1.5, 0.5, 1.9), (0, 0, 0), 'red', bevel=0.07)
    pages = box((1.38, 0.38, 1.72), (0.07, -0.04, 0), 'cream', bevel=0.03)
    spine = box((0.2, 0.56, 1.95), (-0.72, 0, 0), 'red_d', bevel=0.04)
    st = poly_prism(_star_pts(0.3, 0.13), 0.06, 'gold', bevel=0.01)
    st.location = (0.08, -0.27, 0.15)
    band = box((1.0, 0.07, 0.12), (0.08, -0.27, -0.45), 'gold', bevel=0.01)
    return [cover, pages, spine, st, band]


def _arc(r_in, r_out, a0, a1, n=18):
    outer = [(math.cos(a0 + (a1 - a0) * i / n) * r_out, math.sin(a0 + (a1 - a0) * i / n) * r_out) for i in range(n + 1)]
    inner = [(math.cos(a1 - (a1 - a0) * i / n) * r_in, math.sin(a1 - (a1 - a0) * i / n) * r_in) for i in range(n + 1)]
    return outer + inner


def _head(angle, r_mid, w, l):
    """Pointe de flèche tangente au cercle, au bout d'un arc tournant dans le sens horaire."""
    cx, cy = math.cos(angle) * r_mid, math.sin(angle) * r_mid
    tx, ty = math.sin(angle), -math.cos(angle)
    nx, ny = math.cos(angle), math.sin(angle)
    return [(cx + nx * w, cy + ny * w), (cx + tx * l, cy + ty * l), (cx - nx * w, cy - ny * w)]


def i_rebirth():
    out = []
    for k, color in enumerate(['green', 'orange']):
        a0 = math.radians(25 + 180 * k)
        a1 = math.radians(135 + 180 * k)
        arc = poly_prism(_arc(0.55, 0.85, a0, a1), 0.3, color, bevel=0.05)
        # sens horaire : l'arc va de a1 vers a0 ; la pointe est en a0
        head = poly_prism(_head(a0, 0.7, 0.34, 0.5), 0.3, color, bevel=0.05)
        out += [arc, head]
    return out


def i_bolt():
    pts = [(0.15, 1.1), (-0.65, -0.1), (-0.05, -0.1), (-0.3, -1.1), (0.7, 0.2), (0.08, 0.2), (0.5, 1.1)]
    b = poly_prism(pts, 0.35, 'orange', bevel=0.07)
    c = poly_prism([(x * 0.55, z * 0.55) for x, z in pts], 0.12, 'gold_l', bevel=0.03)
    c.location = (0.02, -0.2, 0)
    return [b, c]


def i_arrow_up():
    pts = [(0, 1.1), (0.85, 0.1), (0.35, 0.1), (0.35, -1.0), (-0.35, -1.0), (-0.35, 0.1), (-0.85, 0.1)]
    return [poly_prism(pts, 0.35, 'green', bevel=0.07)]


def i_arrow_white():
    pts = [(1.1, 0), (0.1, 0.85), (0.1, 0.35), (-1.0, 0.35), (-1.0, -0.35), (0.1, -0.35), (0.1, -0.85)]
    return [poly_prism(pts, 0.35, 'cream', bevel=0.07)]


def i_frame():
    """Trophée (vitrines)."""
    cup = cone(0.9, 0.6, 1.2, (0, 0, 0.45), 'gold', v=32, bevel=0.03, metal=0.3)
    cup.rotation_euler = (math.radians(180), 0, 0)
    rim = tor(0.9, 0.07, (0, 0, 1.05), 'gold_l', metal=0.3)
    h1 = tor(0.38, 0.08, (-0.95, 0, 0.5), 'gold', rot=(math.radians(90), 0, 0), metal=0.3)
    h2 = tor(0.38, 0.08, (0.95, 0, 0.5), 'gold', rot=(math.radians(90), 0, 0), metal=0.3)
    stem = cyl(0.14, 0.5, (0, 0, -0.35), 'gold', bevel=0.02, metal=0.3)
    base = box((1.1, 0.8, 0.28), (0, 0, -0.75), 'wood', bevel=0.05)
    plate = box((0.5, 0.06, 0.14), (0, -0.42, -0.75), 'gold_l', bevel=0.01)
    return [cup, rim, h1, h2, stem, base, plate]


def i_clover():
    out = []
    for x, z in [(-0.42, 0.42), (0.42, 0.42), (-0.42, -0.2), (0.42, -0.2)]:
        out.append(sph(0.52, (x, 0, z), 'green', scale=(1, 0.5, 1)))
    out.append(sph(0.3, (0, 0, 0.1), 'green_d', scale=(1, 0.5, 1)))
    out.append(cyl(0.07, 0.9, (0.12, 0, -0.85), 'green_d', rot=(0, math.radians(15), 0), bevel=0.01))
    return out


def i_person():
    head = sph(0.45, (0, 0, 0.7), 'cream')
    body = sph(0.8, (0, 0, -0.55), 'blue', scale=(1, 0.7, 0.85))
    return [head, body]


def i_friends():
    out = []
    for x, c in [(-0.5, 'orange'), (0.5, 'blue')]:
        out.append(sph(0.38, (x, 0, 0.6), 'cream'))
        out.append(sph(0.65, (x, 0, -0.5), c, scale=(1, 0.7, 0.85)))
    return out


def i_home():
    body = box((1.4, 1.1, 0.95), (0, 0, -0.45), 'cream', bevel=0.05)
    roof = poly_prism([(-1.0, 0.0), (1.0, 0.0), (0.0, 0.85)], 1.3, 'red', bevel=0.05)
    roof.location = (0, 0, 0.0)
    door = box((0.34, 0.1, 0.55), (0, -0.55, -0.7), 'wood', bevel=0.02)
    win = box((0.3, 0.08, 0.3), (-0.45, -0.55, -0.3), 'blue_l', bevel=0.02)
    return [body, roof, door, win]


def i_net():
    """Filet : cercle de bois, poche conique bleu clair, long manche."""
    pouch = cone(0.15, 0.85, 1.2, (0, 0, -0.1), 'blue_l', v=24, bevel=0.0)
    ring = tor(0.85, 0.1, (0, 0, 0.5), 'wood_d')
    handle = cyl(0.1, 1.5, (1.46, 0, 0.07), 'wood', bevel=0.01)
    handle.rotation_euler = (0, math.radians(125), 0)
    return [pouch, ring, handle]


def i_amphora():
    body = sph(0.75, (0, 0, -0.15), 'orange', scale=(1, 1, 1.15))
    neck = cyl(0.25, 0.6, (0, 0, 0.8), 'orange', v=24, bevel=0.02)
    lip = tor(0.3, 0.07, (0, 0, 1.12), 'wood_d')
    band = tor(0.76, 0.06, (0, 0, 0.0), 'wood_d')
    h1 = tor(0.32, 0.07, (-0.38, 0, 0.7), 'orange', rot=(math.radians(90), 0, 0))
    h2 = tor(0.32, 0.07, (0.38, 0, 0.7), 'orange', rot=(math.radians(90), 0, 0))
    return [body, neck, lip, band, h1, h2]



# ---------------------------------------------------------------- icônes du thème Égypte
def i_eg_ankh():
    loop = tor(0.42, 0.13, (0, 0, 0.62), 'gold', metal=0.3, rot=(math.radians(90), 0, 0))
    loop.scale = (0.85, 1, 1.1)
    stem = box((0.26, 0.26, 1.2), (0, 0, -0.35), 'gold', bevel=0.05, metal=0.3)
    arm = box((1.15, 0.26, 0.26), (0, 0, 0.02), 'gold', bevel=0.05, metal=0.3)
    jewel = sph(0.1, (0, -0.15, 0.62), 'blue_l', scale=(1, 0.5, 1))
    return [loop, stem, arm, jewel]


def i_eg_eye():
    """Oeil d'Horus : amande dorée, iris turquoise, sourcil et larme."""
    almond = poly_prism([(-1.1, 0.0), (-0.55, 0.38), (0.1, 0.5), (0.7, 0.32), (1.1, 0.0), (0.7, -0.3), (0.1, -0.42), (-0.55, -0.34)], 0.28, 'cream', bevel=0.05)
    iris = cyl(0.36, 0.12, (0.0, -0.18, 0.02), 'blue', v=24, rot=(math.radians(90), 0, 0), bevel=0.02)
    pupil = cyl(0.17, 0.08, (0.0, -0.26, 0.02), 'ink', v=20, rot=(math.radians(90), 0, 0), bevel=0.0)
    brow = poly_prism([(-1.15, 0.62), (-0.4, 0.82), (0.5, 0.82), (1.15, 0.62), (0.5, 0.62), (-0.4, 0.62)], 0.24, 'gold', bevel=0.04, metal=0.3)
    tear = poly_prism([(0.3, -0.45), (0.75, -0.45), (0.85, -0.95), (0.45, -1.05), (0.05, -0.8)], 0.24, 'gold', bevel=0.04, metal=0.3)
    rim = poly_prism([(-1.2, 0.0), (-0.55, 0.45), (0.1, 0.57), (0.75, 0.38), (1.2, 0.0), (0.75, -0.36), (0.1, -0.5), (-0.55, -0.4)], 0.2, 'gold_d', bevel=0.03)
    rim.location = (0, 0.08, 0)
    return [rim, almond, iris, pupil, brow, tear]


def i_eg_scarab():
    body = sph(0.8, (0, 0, 0), 'blue', scale=(1, 0.85, 1.15), rough=0.25)
    head = sph(0.38, (0, -0.1, 0.95), 'blue', scale=(1.2, 0.8, 0.8))
    sun = cyl(0.3, 0.1, (0, -0.55, 1.35), 'gold', v=24, rot=(math.radians(90), 0, 0), metal=0.3)
    line = box((0.06, 0.1, 1.4), (0, -0.7, 0), 'gold', bevel=0.01, metal=0.3)
    wl = poly_prism([(-0.7, 0.3), (-1.55, 0.7), (-1.45, 0.1), (-0.7, -0.2)], 0.2, 'gold', bevel=0.03, metal=0.3)
    wr = poly_prism([(0.7, 0.3), (1.55, 0.7), (1.45, 0.1), (0.7, -0.2)], 0.2, 'gold', bevel=0.03, metal=0.3)
    legs = [box((0.22, 0.22, 0.5), (x, 0, -0.95), 'ink', bevel=0.02) for x in (-0.5, 0.5)]
    return [body, head, sun, line, wl, wr] + legs


def i_eg_pyramid():
    p = cone(1.15, 0.0, 1.5, (0, 0, -0.05), 'orange', v=4, bevel=0.0)
    p.rotation_euler = (0, 0, math.radians(45))
    cap = cone(0.3, 0.0, 0.4, (0, 0, 0.6), 'gold', v=4, bevel=0.0, metal=0.3)
    cap.rotation_euler = (0, 0, math.radians(45))
    base = box((2.4, 2.4, 0.18), (0, 0, -0.85), 'gold_d', bevel=0.03)
    sun = cyl(0.38, 0.08, (0, -0.8, 0.9), 'red', v=24, rot=(math.radians(90), 0, 0))
    return [base, p, cap, sun]


ICONS = {'eg_ankh': i_eg_ankh, 'eg_eye': i_eg_eye, 'eg_scarab': i_eg_scarab, 'eg_pyramid': i_eg_pyramid, 'bell': i_bell, 'book': i_book, 'rebirth': i_rebirth, 'bolt': i_bolt, 'arrow_up': i_arrow_up, 'arrow_white': i_arrow_white, 'frame': i_frame, 'clover': i_clover, 'person': i_person, 'friends': i_friends, 'home': i_home, 'net': i_net, 'amphora': i_amphora, 'coin': i_coin, 'gem': i_gem, 'chest': i_chest, 'coins_s': i_coins_s, 'coins_m': i_coins_m, 'coins_l': i_coins_l, 'chest_choice': i_chest_choice, 'gift': i_gift, 'ticket': i_ticket, 'flask': i_flask, 'star': i_star,
         'crown': i_crown, 'bag': i_bag, 'lock': i_lock, 'check': i_check, 'question': i_question}
# rotation de présentation (trois quarts)
POSE = {'coin': (0, 0, math.radians(-25)), 'gem': (0, 0, math.radians(15)), 'chest': (math.radians(-8), 0, math.radians(-28)), 'coins_s': (math.radians(-6), 0, math.radians(-15)), 'coins_m': (0, 0, math.radians(-12)), 'coins_l': (math.radians(-6), 0, math.radians(-22)), 'chest_choice': (math.radians(-8), 0, math.radians(-28)), 'gift': (0, 0, math.radians(-25)),
        'ticket': (0, 0, math.radians(-18)), 'flask': (0, 0, math.radians(0)), 'star': (0, 0, math.radians(-20)), 'crown': (0, 0, 0),
        'bag': (0, 0, math.radians(-20)), 'lock': (0, 0, math.radians(-20)), 'check': (0, 0, math.radians(-12)), 'question': (0, 0, math.radians(-15))}


def build(name):
    clear()
    setup_scene()
    objs = ICONS[name]()
    add_outline(objs, 0.035)
    root = group(objs, 'icon_' + name)
    root.rotation_euler = POSE.get(name, (0, 0, 0))
    bpy.context.view_layer.update()
    # cadrage automatique : centre de la boîte englobante à l'origine, caméra pointée dessus, 12 % de marge
    pts = []
    for o in objs:
        for c in o.bound_box:
            pts.append(o.matrix_world @ Vector(c))
    lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    root.location -= (lo + hi) / 2
    bpy.context.view_layer.update()
    cam = bpy.context.scene.camera
    cam.location = Vector((0, -6, 2.2))
    cam.rotation_euler = (-cam.location).to_track_quat('-Z', 'Y').to_euler()
    ext = max(hi.x - lo.x, hi.z - lo.z, (hi.y - lo.y) * 0.6)
    cam.data.ortho_scale = max(1.0, ext * 1.22)
    return root


def render_all(folder, names=None, size=256):
    os.makedirs(folder, exist_ok=True)
    for n in names or ICONS:
        build(n)
        bpy.context.scene.render.resolution_x = bpy.context.scene.render.resolution_y = size
        bpy.context.scene.render.filepath = os.path.join(folder, n + '.png')
        bpy.ops.render.render(write_still=True)
    return sorted(os.listdir(folder))
