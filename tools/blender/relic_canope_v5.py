"""Relic Rush - Vase canope (Imsety) v5 : version « sans limite » (plafond Roblox : ~20 000 triangles par maillage). Skills : blender-lpm-skill, blender-asset-studio, blender-hardsurface-modeling.
Usage : exec(open(r"D:/dev/RelicRush/tools/blender/relic_canope_v5.py", encoding="utf-8").read()) dans le Blender live (scène « RelicTest », jamais lpm.reset()).
Avant = -Y, Z haut, 1 unité = 1 m. Palette unique de 14 couleurs, ombrage lisse + arêtes vives. Le visage est SCULPTÉ par déformation d'une tête haute résolution."""
import bpy, bmesh, math, sys, importlib
from mathutils import Vector

sys.path.insert(0, r"D:/dev/RelicRush/.claude/skills/blender-lpm-skill/scripts")
import lpm, lpm_kit
importlib.reload(lpm); importlib.reload(lpm_kit)

sc = bpy.data.scenes.get("RelicTest") or bpy.data.scenes.new("RelicTest")
bpy.context.window.scene = sc
for old in [o for o in bpy.data.objects if o.name.startswith("Canope")]:
    bpy.data.objects.remove(old, do_unlink=True)

PAL = [("alabaster", "#f1e6cc", 0.0, 0.8), ("gold", "#eab43e", 0.35, 0.4), ("gold_dark", "#a8741f", 0.3, 0.5), ("gold_light", "#f7d36b", 0.35, 0.4),
       ("lapis", "#1d3f9e", 0.0, 0.45), ("lapis_dark", "#14296b", 0.0, 0.5), ("turq", "#2bb3a3", 0.0, 0.5), ("carnelian", "#b83a2e", 0.0, 0.6),
       ("black", "#17120f", 0.0, 0.5), ("white", "#fbf7ee", 0.0, 0.6), ("sand", "#cdb27a", 0.0, 0.9), ("bronze", "#8a5a1e", 0.3, 0.5),
       ("rose", "#d98a6a", 0.0, 0.6), ("green", "#3a8a4a", 0.0, 0.6)]
P = lpm.Palette(PAL)
SEG = 32
RING = 32


# ----------------------------------------------------------------------------------------------------------------------- outils
def torus(name, R, rho, z, color, seg=RING, rseg=5, squash=1.0, at=(0, 0)):
    verts, faces = [], []
    for i in range(seg):
        a = 2 * math.pi * i / seg
        for k in range(rseg):
            b = 2 * math.pi * k / rseg
            r = R + rho * math.cos(b)
            verts.append((at[0] + r * math.cos(a), at[1] + r * math.sin(a), z + rho * squash * math.sin(b)))
    for i in range(seg):
        for k in range(rseg):
            faces.append((i * rseg + k, ((i + 1) % seg) * rseg + k, ((i + 1) % seg) * rseg + (k + 1) % rseg, i * rseg + (k + 1) % rseg))
    return lpm._object(name, lpm._bm_from(verts, faces), color)


def catmull(points, sub=4):
    out = []
    for i in range(len(points) - 1):
        p0 = points[max(i - 1, 0)]; p1 = points[i]; p2 = points[i + 1]; p3 = points[min(i + 2, len(points) - 1)]
        for s in range(sub):
            t = s / sub
            out.append(tuple(0.5 * ((2 * p1[k]) + (-p0[k] + p2[k]) * t + (2 * p0[k] - 5 * p1[k] + 4 * p2[k] - p3[k]) * t * t + (-p0[k] + 3 * p1[k] - 3 * p2[k] + p3[k]) * t ** 3) for k in (0, 1)))
    out.append(points[-1])
    return out


def gauss(x, z, cx, cz, sx, sz, amp):
    return amp * math.exp(-(((x - cx) / sx) ** 2 + ((z - cz) / sz) ** 2))


def slab(name, w, h, t, cuts, deform, color=0):
    """Plaque subdivisée (w x h x t), centrée en x, dessus à z=0 puis tombant vers -z ; `deform(x,y,z)->(x,y,z)` la courbe."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co.x *= w; v.co.y *= t; v.co.z = v.co.z * h - h / 2
    # on ne coupe QUE les arêtes verticales : les rayures sont horizontales, inutile de subdiviser la largeur
    vertical = [e for e in bm.edges if abs(e.verts[0].co.z - e.verts[1].co.z) > h * 0.5]
    bmesh.ops.subdivide_edges(bm, edges=vertical, cuts=cuts, use_grid_fill=True)
    for v in bm.verts:
        v.co = Vector(deform(v.co.x, v.co.y, v.co.z))
    bm.normal_update()
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return lpm._object(name, bm, color)


def stripes(ob, z_top, step, color_a, color_b):
    lpm.paint(ob, color_a, where=lambda c, n, i: int(max(z_top - c.z, 0) / step) % 2 == 0)
    lpm.paint(ob, color_b, where=lambda c, n, i: int(max(z_top - c.z, 0) / step) % 2 == 1)


parts = []

# ----------------------------------------------------------------------------------------------------------------------- vase
BODY = catmull([(0.074, 0.0), (0.088, 0.010), (0.116, 0.07), (0.148, 0.16), (0.157, 0.21), (0.147, 0.29), (0.119, 0.352), (0.101, 0.388),
                (0.098, 0.401), (0.101, 0.409), (0.105, 0.413), (0.107, 0.416), (0.094, 0.42)], sub=4)
body = lpm.lathe("body", [(0.0, 0.0)] + BODY + [(0.0, 0.42)], segments=SEG, color=P["alabaster"])
parts.append(body)
HZ = 0.418                                   # base de la tête


def r_at(z):
    for (r0, z0), (r1, z1) in zip(BODY, BODY[1:]):
        if z0 <= z <= z1 and z1 > z0:
            return r0 + (r1 - r0) * (z - z0) / (z1 - z0)
    return BODY[-1][0]


def z_for_r_on_shoulder(r):
    pts = [p for p in BODY if 0.21 < p[1] < 0.4]
    for (r0, z0), (r1, z1) in zip(pts, pts[1:]):
        if r1 <= r <= r0:
            return z0 + (z1 - z0) * (r0 - r) / (r0 - r1)
    return pts[-1][1]


# pied : socle d'or sombre, anneau d'or, filet
parts.append(lpm.prism("foot", SEG, 0.108, 0.02, at=(0, 0, 0), color=P["gold_dark"], radius_top=0.1))
parts.append(torus("foot_ring", 0.092, 0.0075, 0.026, P["gold"], rseg=6))


def band(name, z0, z1, color, grow=0.006):
    return lpm.prism(name, SEG, r_at(z0) + grow, z1 - z0, at=(0, 0, z0), color=color, radius_top=r_at(z1) + grow)


# bandes du ventre
parts += [torus("t1", r_at(0.074) + 0.003, 0.0062, 0.074, P["gold"]),
          band("b_lapis", 0.081, 0.12, P["lapis"]),
          torus("t2", r_at(0.124) + 0.003, 0.0062, 0.124, P["gold"]),
          band("b_turq", 0.13, 0.152, P["turq"], grow=0.005),
          torus("t3", r_at(0.156) + 0.003, 0.0062, 0.156, P["gold"])]
# frise de triangles bicolores (deux rangs imbriqués)
NZ = 32
for i in range(NZ):
    a = 2 * math.pi * (i + 0.5) / NZ
    z0 = 0.162
    r = r_at(z0 + 0.012) + 0.0015
    w, h = 0.0155, 0.026
    outline = [(-w, 0), (w, 0), (0, h)] if i % 2 == 0 else [(-w, h), (w, h), (0, 0)]
    tri = lpm.sweep(f"zig{i}", outline, 0.008, at=(0, 0, 0), color=P["turq"] if i % 2 == 0 else P["carnelian"], axis="y")
    lpm.rotate(tri, math.degrees(a) + 90, "Z")
    lpm.move(tri, r * math.cos(a), r * math.sin(a), z0)
    parts.append(tri)
parts.append(torus("t4", r_at(0.194) + 0.003, 0.0062, 0.194, P["gold"]))

# ----------------------------------------------------------------------------------------------------------------------- inscriptions
panel_z = 0.2
py = -(r_at(panel_z + 0.06) - 0.007)
parts.append(lpm.plate("panel", 0.112, 0.124, 0.014, corner=0.018, at=(0, py, panel_z), color=P["gold_dark"], corner_cuts=4))
parts.append(lpm.plate("panel_in", 0.098, 0.11, 0.006, corner=0.014, at=(0, py - 0.0075, panel_z + 0.007), color=P["gold"], corner_cuts=4))
fy = py - 0.0135
parts.append(lpm_kit.blob("glyph_eye", (0.07, 0.009, 0.036), at=(0, fy, panel_z + 0.058), color=P["white"], segments=24, rings=10))
parts.append(lpm_kit.blob("glyph_iris", (0.024, 0.011, 0.024), at=(0, fy - 0.001, panel_z + 0.0645), color=P["lapis_dark"], segments=16, rings=8))
parts.append(lpm_kit.blob("glyph_pupil", (0.01, 0.012, 0.01), at=(0, fy - 0.0015, panel_z + 0.0705), color=P["black"], segments=10, rings=5))
parts.append(lpm.box("glyph_brow", (0.07, 0.007, 0.007), at=(0, fy, panel_z + 0.098), color=P["lapis_dark"]))
parts.append(lpm.box("glyph_tail", (0.024, 0.007, 0.007), at=(0.04, fy, panel_z + 0.054), color=P["lapis_dark"]))
parts.append(lpm.box("glyph_drop", (0.007, 0.007, 0.032), at=(-0.014, fy, panel_z + 0.02), color=P["lapis_dark"]))
parts.append(lpm.box("glyph_spiral", (0.022, 0.007, 0.007), at=(-0.027, fy, panel_z + 0.02), color=P["lapis_dark"]))
parts.append(lpm.box("glyph_line1", (0.078, 0.007, 0.007), at=(0, fy, panel_z + 0.012), color=P["carnelian"]))
parts.append(lpm.box("glyph_line2", (0.078, 0.007, 0.006), at=(0, fy, panel_z + 0.108), color=P["carnelian"]))


def glyph_pair(name, deg, z, scale=1.6):
    """Un signe en relief de chaque côté du panneau (symétrie), à ±deg autour du devant."""
    for side in (-1, 1):
        ang = math.radians(-90 + side * deg)
        r0 = r_at(z + 0.03) - 0.004
        x, y = r0 * math.cos(ang), r0 * math.sin(ang)
        items = []
        if name == "djed":
            for k in range(4):
                items.append(lpm.box(f"d{side}{k}", (0.026 - k * 0.0025, 0.007, 0.006), at=(0, 0, 0.034 - k * 0.0105), color=P["carnelian"]))
            items.append(lpm.box(f"dp{side}", (0.008, 0.007, 0.05), at=(0, 0, 0.0), color=P["carnelian"]))
        else:  # was
            items += [lpm.box(f"wv{side}", (0.007, 0.007, 0.052), at=(0, 0, 0.0), color=P["turq"]), lpm_kit.blob(f"wh{side}", (0.02, 0.008, 0.014), at=(0, 0, 0.048), color=P["turq"], segments=10, rings=5),
                      lpm.box(f"wf1{side}", (0.007, 0.007, 0.016), at=(-0.008, 0, -0.012), color=P["turq"]), lpm.box(f"wf2{side}", (0.007, 0.007, 0.016), at=(0.008, 0, -0.012), color=P["turq"])]
        for it in items:
            lpm.scale(it, scale, 1.0, scale, about=(0, 0, 0))
            lpm.rotate(it, math.degrees(ang) + 90, "Z")
            lpm.move(it, x, y, z)
            parts.append(it)


glyph_pair("djed", 34, 0.205)
glyph_pair("was", 56, 0.212)

# ----------------------------------------------------------------------------------------------------------------------- large collier (ousekh)
for nm, r, rho, col in (("c1", 0.127, 0.0125, P["gold"]), ("c2", 0.115, 0.0125, P["lapis"]), ("c3", 0.103, 0.0125, P["turq"]), ("c4", 0.093, 0.011, P["gold"])):
    parts.append(torus(nm, r, rho, z_for_r_on_shoulder(r) + 0.004, col, seg=RING, rseg=6, squash=0.9))
for i in range(36):
    a = 2 * math.pi * (i + 0.5) / 36
    z = z_for_r_on_shoulder(0.134) - 0.002
    bead = lpm_kit.blob(f"bead{i}", (0.012, 0.012, 0.026), at=(0, 0, 0), color=P["carnelian"] if i % 2 else P["lapis_dark"], segments=6, rings=4)
    lpm.move(bead, 0.136 * math.cos(a), 0.136 * math.sin(a), z - 0.013)
    parts.append(bead)

# ----------------------------------------------------------------------------------------------------------------------- tête sculptée
HA, HB, HC = 0.1, 0.11, 0.125      # demi-axes de la tête (x, y, z)
head = lpm_kit.blob("head", (2 * HA, 2 * HB, 2 * HC), at=(0, 0, HZ), color=P["gold"], segments=40, rings=26)
cz = HZ + HC
for v in head.data.vertices:
    x, y, z = v.co.x, v.co.y, v.co.z - cz
    if y > 0.015:
        continue
    zz = z + HC
    n = Vector((x / HA ** 2, y / HB ** 2, z / HC ** 2))
    if n.length < 1e-9:
        continue
    n.normalize()
    d = 0.0
    d += gauss(x, zz, 0, 0.125, 0.012, 0.036, 0.022)          # pont du nez
    d += gauss(x, zz, 0, 0.07, 0.016, 0.017, 0.032)           # bout du nez
    for s in (-1, 1):
        d += gauss(x, zz, s * 0.016, 0.066, 0.008, 0.01, 0.012)   # ailes du nez
        d += gauss(x, zz, s * 0.042, 0.158, 0.03, 0.008, 0.009)   # arcade sourcilière
        d += gauss(x, zz, s * 0.04, 0.1225, 0.021, 0.012, -0.006)  # orbite
        d += gauss(x, zz, s * 0.056, 0.085, 0.03, 0.03, 0.007)    # pommette
    d += gauss(x, zz, 0, 0.012, 0.026, 0.02, 0.012)           # menton
    d += gauss(x, zz, 0, 0.04, 0.02, 0.006, -0.004)           # pli de la bouche
    if zz < 0.07:
        v.co.x *= 0.88 + 0.12 * (zz / 0.07)                   # mâchoire plus étroite
    v.co += n * d
head.data.update()
parts.append(head)
parts.append(lpm.prism("neck", 20, 0.094, 0.034, at=(0, 0, HZ - 0.02), color=P["gold"], radius_top=0.088))
for sx in (-1, 1):
    parts.append(lpm_kit.blob(f"ear{sx}", (0.018, 0.032, 0.058), at=(sx * 0.098, 0.004, HZ + 0.095), color=P["gold"], segments=12, rings=7))
    parts.append(lpm_kit.blob(f"ear_in{sx}", (0.008, 0.016, 0.03), at=(sx * 0.104, 0.002, HZ + 0.109), color=P["gold_dark"], segments=8, rings=5))
    ex = sx * 0.04
    parts.append(lpm_kit.blob(f"eye{sx}", (0.058, 0.016, 0.023), at=(ex, -0.0905, HZ + 0.1125), color=P["white"], segments=20, rings=8))
    parts.append(lpm_kit.blob(f"iris{sx}", (0.02, 0.014, 0.02), at=(ex + sx * 0.001, -0.0995, HZ + 0.1135), color=P["lapis_dark"], segments=14, rings=7))
    parts.append(lpm_kit.blob(f"pupil{sx}", (0.009, 0.012, 0.009), at=(ex + sx * 0.001, -0.1055, HZ + 0.1175), color=P["black"], segments=10, rings=5))
    lid = lpm_kit.blob(f"lid{sx}", (0.064, 0.018, 0.012), at=(ex, -0.0895, HZ + 0.1355), color=P["gold_dark"], segments=20, rings=6)
    parts.append(lid)
    kohl = lpm.box(f"kohl{sx}", (0.04, 0.014, 0.0075), at=(sx * 0.075, -0.079, HZ + 0.1255), color=P["black"])
    lpm.rotate(kohl, sx * -12, "Y", about=(sx * 0.075, -0.079, HZ + 0.1255))
    parts.append(kohl)
    kohl2 = lpm_kit.blob(f"kohl_low{sx}", (0.05, 0.014, 0.0055), at=(ex, -0.0925, HZ + 0.1115), color=P["black"], segments=16, rings=4)
    parts.append(kohl2)
    brow = lpm_kit.blob(f"brow{sx}", (0.07, 0.018, 0.0135), at=(ex, -0.0845, HZ + 0.1555), color=P["black"], segments=18, rings=5)
    lpm.rotate(brow, sx * 8, "Y", about=(ex, -0.0845, HZ + 0.155))
    parts.append(brow)
    parts.append(lpm_kit.blob(f"nostril{sx}", (0.009, 0.012, 0.007), at=(sx * 0.0105, -0.119, HZ + 0.0585), color=P["gold_dark"], segments=8, rings=4))
# lèvres : deux bourrelets sculptés, ligne de bouche sombre
parts.append(lpm_kit.blob("lip_up", (0.04, 0.018, 0.0085), at=(0, -0.0835, HZ + 0.0385), color=P["carnelian"], segments=24, rings=6))
parts.append(lpm_kit.blob("lip_low", (0.036, 0.018, 0.0095), at=(0, -0.0825, HZ + 0.0255), color=P["carnelian"], segments=24, rings=6))
parts.append(lpm.box("mouth_line", (0.044, 0.01, 0.0025), at=(0, -0.0835, HZ + 0.0385), color=P["bronze"]))

# ----------------------------------------------------------------------------------------------------------------------- nemes : calotte rayée, bandeau, cobra
DOME = catmull([(0.112, 0.585), (0.121, 0.612), (0.118, 0.65), (0.098, 0.684), (0.056, 0.706), (0.0, 0.713)], sub=5)
dome = lpm.lathe("nemes", [(0.112, 0.585)] + DOME[1:], segments=40, color=P["lapis"])
stripes(dome, 0.713, 0.0105, P["lapis"], P["gold"])
parts.append(dome)
parts.append(torus("headband", 0.1145, 0.0095, 0.589, P["gold"], seg=40, rseg=6))
parts.append(torus("headband2", 0.1165, 0.005, 0.576, P["lapis_dark"], seg=40, rseg=5))
# uraeus : capuchon, corps en S, tête
parts.append(lpm_kit.blob("uraeus_hood", (0.03, 0.013, 0.042), at=(0, -0.119, 0.595), color=P["gold"], segments=16, rings=8))
parts.append(lpm_kit.blob("uraeus_hood_in", (0.018, 0.012, 0.03), at=(0, -0.1245, 0.601), color=P["gold_light"], segments=12, rings=6))
parts.append(lpm_kit.blob("uraeus_head", (0.016, 0.014, 0.016), at=(0, -0.123, 0.633), color=P["gold"], segments=10, rings=5))
parts.append(lpm_kit.blob("uraeus_eye", (0.005, 0.004, 0.005), at=(0, -0.1295, 0.638), color=P["black"], segments=6, rings=3))
parts.append(lpm_kit.blob("uraeus_tail", (0.012, 0.012, 0.018), at=(0, -0.118, 0.58), color=P["gold"], segments=8, rings=4))


# pans du nemes : plaques courbes (elles épousent la tête puis s'évasent sur les épaules), rayures peintes
def lappet_deform(side):
    def f(x, y, z):
        t = min(max(-z / 0.2, 0.0), 1.0)                      # 0 en haut, 1 en bas
        wrap = 0.022 * t ** 1.4                                # s'écarte vers l'extérieur
        return (x + side * (0.1085 + wrap), y - 0.03 + 0.012 * t * t - 0.006 * math.sin(t * math.pi), z + 0.598)
    return f


for sx in (-1, 1):
    lap = slab(f"lap{sx}", 0.058, 0.2, 0.013, 11, lappet_deform(sx), P["gold"])
    stripes(lap, 0.598, 0.2 / 12, P["gold"], P["lapis"])
    parts.append(lap)


def tail_deform(x, y, z):
    t = min(max(-z / 0.2, 0.0), 1.0)
    return (x, y + 0.098 + 0.014 * t, z + 0.598)


tail = slab("tail", 0.07, 0.2, 0.013, 11, tail_deform, P["gold"])
stripes(tail, 0.598, 0.2 / 12, P["gold"], P["lapis"])
parts.append(tail)

# ----------------------------------------------------------------------------------------------------------------------- barbe postiche
BEARD_TOP = HZ + 0.014
BY = -0.082
beard_outline = [(-0.028, 0.0), (0.028, 0.0), (0.0255, -0.02), (0.022, -0.05), (0.017, -0.082), (0.009, -0.103), (0.0, -0.11), (-0.009, -0.103), (-0.017, -0.082), (-0.022, -0.05), (-0.0255, -0.02)]
beard = lpm.sweep("beard", beard_outline, 0.034, at=(0, BY, BEARD_TOP), color=P["gold"], axis="y")
lpm.rotate(beard, -27, "X", about=(0, BY, BEARD_TOP))
parts.append(beard)
for k, dz in enumerate((-0.022, -0.04, -0.058, -0.076, -0.094)):
    w = 0.05 - k * 0.0085
    band_k = lpm.box(f"beard_band{k}", (w, 0.039, 0.0075), at=(0, BY, BEARD_TOP + dz), color=P["lapis"] if k % 2 == 0 else P["gold_light"])
    lpm.rotate(band_k, -27, "X", about=(0, BY, BEARD_TOP))
    parts.append(band_k)

# ----------------------------------------------------------------------------------------------------------------------- finition
_cnt = sorted(((lpm.tri_count(q), q.name) for q in parts), reverse=True)[:8]
print("plus gros postes :", _cnt)
ob = lpm.finish("Canope", parts, P, budget=19500)
me = ob.data
bm = bmesh.new(); bm.from_mesh(me)
for f in bm.faces:
    f.smooth = True
for e in bm.edges:
    if len(e.link_faces) == 2 and e.calc_face_angle(0.0) > math.radians(56):
        e.smooth = False
bm.to_mesh(me); bm.free()
me.update()
print("tris", lpm.tri_count(ob), "dims", tuple(round(v, 3) for v in ob.dimensions))
