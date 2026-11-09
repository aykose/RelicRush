"""Relic Rush - Vase canope (Imsety) v4. Recette Blender (skills blender-lpm-skill + blender-asset-studio), ombrage LISSE avec arêtes vives, palette unique de 10 couleurs.
Usage : dans Blender (live, via MCP) : exec(open(r"D:/dev/RelicRush/tools/blender/relic_canope_v4.py", encoding="utf-8").read()).
Travaille dans la scène « RelicTest » (jamais lpm.reset() : il efface la session). Avant = -Y, Z haut, 1 unité = 1 m, base au sol. Budget 6 000 triangles."""
import bpy, bmesh, math, sys, importlib

sys.path.insert(0, r"D:/dev/RelicRush/.claude/skills/blender-lpm-skill/scripts")
import lpm, lpm_kit
importlib.reload(lpm); importlib.reload(lpm_kit)

sc = bpy.data.scenes.get("RelicTest") or bpy.data.scenes.new("RelicTest")
bpy.context.window.scene = sc
for old in [o for o in bpy.data.objects if o.name.startswith("Canope")]:
    bpy.data.objects.remove(old, do_unlink=True)

PAL = [("alabaster", "#efe3c8", 0.0, 0.8), ("gold", "#eab43e", 0.35, 0.4), ("gold_dark", "#a8741f", 0.3, 0.5), ("lapis", "#1d3f9e", 0.0, 0.45),
       ("turq", "#2bb3a3", 0.0, 0.5), ("carnelian", "#b83a2e", 0.0, 0.6), ("black", "#17120f", 0.0, 0.5), ("white", "#fbf7ee", 0.0, 0.6),
       ("sand", "#cdb27a", 0.0, 0.9), ("lapis_dark", "#14296b", 0.0, 0.5)]
P = lpm.Palette(PAL)
SEG = 20


def torus(name, R, rho, z, color, seg=SEG, rseg=4, squash=1.0, at=(0, 0)):
    """Anneau (perle / tore) : section circulaire de rayon rho, rayon moyen R, centre à la hauteur z."""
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


# ---------------------------------------------------------------------------------------------------------- jar body
BODY = catmull([(0.074, 0.0), (0.090, 0.012), (0.118, 0.07), (0.148, 0.16), (0.157, 0.21), (0.147, 0.29), (0.118, 0.355), (0.099, 0.392), (0.095, 0.41)], sub=3)
profile = [(0.0, 0.0)] + BODY + [(0.0, 0.41)]
body = lpm.lathe("body", profile, segments=SEG, color=P["alabaster"])


def r_at(z):
    for (r0, z0), (r1, z1) in zip(BODY, BODY[1:]):
        if z0 <= z <= z1 and z1 > z0:
            return r0 + (r1 - r0) * (z - z0) / (z1 - z0)
    return BODY[-1][0]


def z_for_r_on_shoulder(r):
    pts = [p for p in BODY if p[1] > 0.21]
    for (r0, z0), (r1, z1) in zip(pts, pts[1:]):
        if r1 <= r <= r0:
            return z0 + (z1 - z0) * (r0 - r) / (r0 - r1)
    return pts[-1][1]


parts = [body]
# pied : socle d'or sombre + tore d'or
parts.append(lpm.prism("foot", SEG, 0.108, 0.02, at=(0, 0, 0), color=P["gold_dark"], radius_top=0.1))
parts.append(torus("foot_ring", 0.093, 0.0075, 0.026, P["gold"]))


def band(name, z0, z1, color, grow=0.006):
    return lpm.prism(name, SEG, r_at(z0) + grow, z1 - z0, at=(0, 0, z0), color=color, radius_top=r_at(z1) + grow)


# bandes du ventre (basses, pour laisser l'épaule au panneau et au collier) : or / lapis / or / turquoise / or / frise de triangles / or
parts += [torus("t1", r_at(0.078) + 0.003, 0.006, 0.078, P["gold"], rseg=4),
          band("b_lapis", 0.085, 0.124, P["lapis"]),
          torus("t2", r_at(0.128) + 0.003, 0.006, 0.128, P["gold"], rseg=4),
          band("b_turq", 0.134, 0.156, P["turq"], grow=0.005),
          torus("t3", r_at(0.16) + 0.003, 0.006, 0.16, P["gold"], rseg=4)]
for i in range(SEG):
    a = 2 * math.pi * (i + 0.5) / SEG
    z0 = 0.166
    r = r_at(z0 + 0.012) + 0.0015
    w, h = 0.0215, 0.024
    outline = [(-w, 0), (w, 0), (0, h)] if i % 2 == 0 else [(-w, h), (w, h), (0, 0)]
    tri = lpm.sweep(f"zig{i}", outline, 0.008, at=(0, 0, 0), color=P["turq"] if i % 2 == 0 else P["carnelian"], axis="y")
    lpm.rotate(tri, math.degrees(a) + 90, "Z")
    lpm.move(tri, r * math.cos(a), r * math.sin(a), z0)
    parts.append(tri)
parts.append(torus("t4", r_at(0.194) + 0.003, 0.006, 0.194, P["gold"], rseg=4))

# panneau d'inscription sur le devant (-Y) : cartouche d'or sombre, cadre albâtre, œil d'Horus + lignes de signes en relief
panel_z = 0.205
py = -(r_at(panel_z + 0.05) - 0.007)
parts.append(lpm.plate("panel", 0.104, 0.112, 0.014, corner=0.016, at=(0, py, panel_z), color=P["gold_dark"], corner_cuts=3))
parts.append(lpm.plate("panel_in", 0.09, 0.098, 0.006, corner=0.012, at=(0, py - 0.0075, panel_z + 0.007), color=P["gold"], corner_cuts=3))
fy = py - 0.0135
parts.append(lpm_kit.blob("glyph_eye", (0.066, 0.008, 0.034), at=(0, fy, panel_z + 0.05), color=P["white"], segments=14, rings=6))
parts.append(lpm_kit.blob("glyph_iris", (0.022, 0.01, 0.022), at=(0, fy - 0.001, panel_z + 0.056), color=P["lapis_dark"], segments=10, rings=5))
parts.append(lpm.box("glyph_brow", (0.06, 0.007, 0.007), at=(0, fy, panel_z + 0.088), color=P["lapis_dark"]))
parts.append(lpm.box("glyph_tail", (0.02, 0.007, 0.007), at=(0.034, fy, panel_z + 0.047), color=P["lapis_dark"]))
parts.append(lpm.box("glyph_drop", (0.007, 0.007, 0.026), at=(-0.012, fy, panel_z + 0.02), color=P["lapis_dark"]))
parts.append(lpm.box("glyph_line1", (0.066, 0.007, 0.007), at=(0, fy, panel_z + 0.01), color=P["carnelian"]))
parts.append(lpm.box("glyph_line2", (0.066, 0.007, 0.006), at=(0, fy, panel_z + 0.098), color=P["carnelian"]))

# large collier (ousekh) sur l'épaule : rangs d'or / lapis / turquoise / or, perles pendantes
for nm, r, rho, col in (("c1", 0.124, 0.0115, P["gold"]), ("c2", 0.112, 0.0115, P["lapis"]), ("c3", 0.1, 0.0115, P["turq"])):
    parts.append(torus(nm, r, rho, z_for_r_on_shoulder(r) + 0.004, col, squash=0.9))

# ---------------------------------------------------------------------------------------------------------- tête
HZ = 0.395                      # base de la tête
head = lpm_kit.blob("head", (0.2, 0.22, 0.25), at=(0, 0, HZ), color=P["gold"], segments=SEG, rings=12)
parts.append(head)
parts.append(lpm.prism("neck", 16, 0.088, 0.03, at=(0, 0, HZ - 0.012), color=P["gold"], radius_top=0.082))
# oreilles
for sx in (-1, 1):
    ear = lpm_kit.blob(f"ear{sx}", (0.016, 0.03, 0.054), at=(sx * 0.093, 0.0, HZ + 0.1), color=P["gold"], segments=8, rings=5)
    parts.append(ear)
# nez : pont + pointe + narines
nose = lpm.box("nose", (0.03, 0.052, 0.062), at=(0, -0.1, HZ + 0.062), color=P["gold"], taper=(0.42, 0.7))
lpm.rotate(nose, -14, "X", about=(0, -0.1, HZ + 0.062))
parts.append(nose)
parts.append(lpm_kit.blob("nose_tip", (0.028, 0.026, 0.02), at=(0, -0.122, HZ + 0.058), color=P["gold"], segments=10, rings=5))
for sx in (-1, 1):
    parts.append(lpm_kit.blob(f"nostril{sx}", (0.011, 0.012, 0.01), at=(sx * 0.011, -0.128, HZ + 0.056), color=P["gold_dark"], segments=6, rings=3))
# yeux : blanc + iris + trait de khôl allongé ; sourcils
for sx in (-1, 1):
    ex = sx * 0.04
    parts.append(lpm_kit.blob(f"eye{sx}", (0.05, 0.014, 0.019), at=(ex, -0.0955, HZ + 0.1225), color=P["white"], segments=12, rings=6))
    parts.append(lpm_kit.blob(f"iris{sx}", (0.015, 0.012, 0.015), at=(ex + sx * 0.001, -0.1045, HZ + 0.1245), color=P["black"], segments=10, rings=5))
    kohl = lpm.box(f"kohl{sx}", (0.036, 0.016, 0.01), at=(sx * 0.074, -0.08, HZ + 0.131), color=P["black"])
    lpm.rotate(kohl, sx * -14, "Y", about=(sx * 0.074, -0.08, HZ + 0.131))
    parts.append(kohl)
    brow = lpm.box(f"brow{sx}", (0.058, 0.016, 0.012), at=(ex, -0.09, HZ + 0.158), color=P["black"])
    lpm.rotate(brow, sx * 9, "Y", about=(ex, -0.09, HZ + 0.158))
    parts.append(brow)
# bouche : lèvre haute / basse
parts.append(lpm_kit.blob("lip_up", (0.046, 0.02, 0.011), at=(0, -0.075, HZ + 0.032), color=P["carnelian"], segments=12, rings=4))
parts.append(lpm_kit.blob("lip_low", (0.038, 0.02, 0.012), at=(0, -0.073, HZ + 0.02), color=P["carnelian"], segments=12, rings=4))
# nemes : calotte lapis, bandeau d'or, rayures d'or, cobra sur le front
DOME = catmull([(0.108, 0.565), (0.117, 0.59), (0.113, 0.628), (0.092, 0.658), (0.05, 0.678), (0.0, 0.684)], sub=2)
dome = lpm.lathe("nemes", [(0.0 + 0.108, 0.565)] + DOME[1:], segments=SEG, color=P["lapis"])
parts.append(dome)
parts.append(torus("headband", 0.111, 0.0085, 0.568, P["gold"]))


def dome_r(z):
    for (r0, z0), (r1, z1) in zip(DOME, DOME[1:]):
        if z0 <= z <= z1:
            return r0 + (r1 - r0) * (z - z0) / max(z1 - z0, 1e-9)
    return 0.05


for nm, z in (("n1", 0.595), ("n3", 0.64)):
    parts.append(torus(nm, dome_r(z) + 0.0015, 0.0042, z, P["gold"], rseg=5))
cobra_hood = lpm_kit.blob("uraeus_hood", (0.026, 0.012, 0.034), at=(0, -0.112, 0.572), color=P["gold"], segments=10, rings=5)
parts.append(cobra_hood)
parts.append(lpm_kit.blob("uraeus_head", (0.014, 0.012, 0.014), at=(0, -0.118, 0.6), color=P["gold"], segments=8, rings=4))
parts.append(lpm_kit.blob("uraeus_eye", (0.005, 0.004, 0.005), at=(0, -0.1232, 0.604), color=P["black"], segments=6, rings=3))


# pans du nemes (lappets) rayés or / lapis, de chaque côté, et chignon derrière
def striped_panel(name, cx, cy, width, depth, z_top, n, hh, flare=0.0):
    out = []
    for k in range(n):
        z = z_top - (k + 1) * hh
        out.append(lpm.box(f"{name}{k}", (width + flare * k, depth, hh), at=(cx, cy, z), color=P["gold"] if k % 2 == 0 else P["lapis"], taper=(1.0, 1.0)))
    return out


for sx in (-1, 1):
    lap = striped_panel(f"lap{sx}_", sx * 0.112, -0.03, 0.056, 0.085, 0.588, 10, 0.0195)
    for piece in lap:
        lpm.rotate(piece, -9 * sx, "Y", about=(sx * 0.108, -0.03, 0.588))
    parts += lap
parts += striped_panel("tail_", 0, 0.098, 0.072, 0.045, 0.588, 10, 0.0195)
# barbe postiche : une pièce effilée à bout arrondi, inclinée vers l'avant, 3 bandes de tresse lapis
BEARD_TOP = HZ + 0.012
beard_outline = [(-0.026, 0.0), (0.026, 0.0), (0.021, -0.045), (0.016, -0.085), (0.0, -0.104), (-0.016, -0.085), (-0.021, -0.045)]
beard = lpm.sweep("beard", beard_outline, 0.03, at=(0, -0.082, BEARD_TOP), color=P["gold"], axis="y")
lpm.rotate(beard, -27, "X", about=(0, -0.082, BEARD_TOP))
parts.append(beard)
for k, dz in enumerate((-0.03, -0.055, -0.078)):
    w = 0.046 - k * 0.008
    band_k = lpm.box(f"beard_band{k}", (w, 0.034, 0.008), at=(0, -0.082, BEARD_TOP + dz), color=P["lapis"])
    lpm.rotate(band_k, -27, "X", about=(0, -0.082, BEARD_TOP))
    parts.append(band_k)

# ---------------------------------------------------------------------------------------------------------- finition
_cnt = sorted(((lpm.tri_count(q), q.name) for q in parts), reverse=True)[:10]
print("plus gros postes :", _cnt)
ob = lpm.finish("Canope", parts, P, budget=6000)
# ombrage lisse + arêtes vives au-delà de 42° (les facettes plates des bandes restent nettes, le corps et la tête sont arrondis)
me = ob.data
bm = bmesh.new(); bm.from_mesh(me)
for f in bm.faces:
    f.smooth = True
for e in bm.edges:
    if len(e.link_faces) == 2 and e.calc_face_angle(0.0) > math.radians(42):
        e.smooth = False
bm.to_mesh(me); bm.free()
me.update()
print("tris", lpm.tri_count(ob), "dims", tuple(round(v, 3) for v in ob.dimensions))
