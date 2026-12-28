"""Les 2 reliques de l'event du Nouvel An 2027 (Config/NewYear) : l'Horloge de Minuit et la Fusée 2027. Même style et même atlas v4 que
relics5_secret.py : chaque couleur DOIT déjà exister dans la palette. Sortie : assets/relics7/relics7_all.fbx, relics7_report.json, apercu.png.
Lancer : blender -b --factory-startup -P tools/blender/relics7_newyear.py"""
import bpy, importlib.util, json, math, os
from mathutils import Vector

ROOT = r"C:/Users/alexi/Perso/Projets/RelicRush"
OUT = os.path.join(ROOT, "assets/relics7")
spec = importlib.util.spec_from_file_location("relics5", os.path.join(ROOT, "tools/blender/relics5_secret.py"))
src = open(spec.origin, encoding="utf-8").read().replace("\nprint(run())", "")  # seulement les outils et les couleurs
R5 = importlib.util.module_from_spec(spec)
exec(compile(src, spec.origin, "exec"), R5.__dict__)
R4, part, disc, rz, ry, UP = R5.R4, R5.part, R5.disc, R5.rz, R5.ry, R5.UP
GOLD, BRONZE, BLACK, WHITE, RED, BLUE, TEAL, GLOW, CHEESE = R5.GOLD, R5.BRONZE, R5.BLACK, R5.WHITE, R5.RED, R5.BLUE, R5.TEAL, R5.GLOW, R5.CHEESE


def clock():
    """Pendule de cheminée bleu nuit : gros cadran, aiguilles sur minuit, une étoile au sommet."""
    p = [part("block", (3.5, 0.45, 1.9), (0, 0.22, 0), GOLD), part("block", (3.1, 0.35, 1.65), (0, 0.6, 0), BLUE),
         part("block", (2.7, 1.7, 1.4), (0, 1.55, 0), BLUE), part("ball", (0.42,) * 3, (0, 1.25, -0.75), GOLD)]
    face = ry(90)  # axe du cylindre vers l'avant
    p += [part("cyl", (1.45, 3.2, 3.2), (0, 3.1, 0), BLUE, face), part("cyl", (1.6, 2.95, 2.95), (0, 3.1, 0), GOLD, face),
          part("cyl", (1.72, 2.5, 2.5), (0, 3.1, 0), WHITE, face)]
    for i in range(12):
        a = math.radians(i * 30)
        big = i % 3 == 0
        p.append(part("block", (0.2 if big else 0.12, 0.34 if big else 0.2, 0.12), (math.sin(a) * 1.02, 3.1 + math.cos(a) * 1.02, -0.88), BRONZE, rz(-i * 30)))
    p += [part("block", (0.2, 0.95, 0.12), (0, 3.52, -0.96), BLACK), part("block", (0.3, 0.6, 0.12), (0, 3.36, -0.92), RED),
          part("ball", (0.34,) * 3, (0, 3.1, -0.94), GOLD)]
    for s in (-1, 1):
        p += [part("cyl", (1.7, 0.36, 0.36), (s * 1.4, 1.6, -0.45), GOLD, UP), part("ball", (0.55,) * 3, (s * 1.4, 2.6, -0.45), GOLD),
              part("ell", (0.75, 0.5, 0.7), (s * 1.35, 0.25, -0.85), BRONZE)]
    p.append(part("ball", (0.5,) * 3, (0, 4.85, 0), BRONZE))
    # Vraie étoile à 5 branches : deux coins dos à dos par branche, et un cœur.
    p.append(part("ell", (1.0, 1.0, 0.42), (0, 5.75, 0), CHEESE))
    for i in range(5):
        r = rz(-i * 72)
        for s in (-1, 1):
            p.append(part("wedge", (0.4, 0.8, 0.34), Vector((0, 5.75, 0)) + r @ Vector((s * 0.17, 0.72, 0)), CHEESE, r @ ry(-s * 90)))
    return p


def rocket():
    """Fusée de feu d'artifice rouge et blanche, ailerons dorés, posée sur un nuage de fumée."""
    p = [disc(2.6, 1.7, 2.6, RED), disc(0.35, 1.82, 1.5, GOLD), disc(0.35, 1.82, 3.75, GOLD), disc(0.5, 1.76, 2.6, WHITE),
         part("ell", (1.7, 2.5, 1.7), (0, 3.95, 0), WHITE), part("ball", (0.5,) * 3, (0, 5.2, 0), GOLD),
         part("ell", (0.85, 0.85, 0.35), (0, 3.15, -0.78), GOLD), part("ell", (0.6, 0.6, 0.35), (0, 3.15, -0.86), TEAL),
         part("ell", (0.95, 1.5, 0.95), (0, 0.95, 0), GLOW), disc(0.3, 1.2, 1.25, BRONZE)]
    for i in range(3):
        r = ry(i * 120 + 60)
        p += [part("block", (0.28, 1.3, 0.9), r @ Vector((0, 1.65, -1.1)), BLUE, r), part("ball", (0.42,) * 3, r @ Vector((0, 0.95, -1.4)), GOLD)]
    for i in range(6):
        a = math.radians(i * 60)
        s = 1.25 if i % 2 else 1.0
        p.append(part("ball", (s,) * 3, (math.sin(a) * 1.0, 0.45, math.cos(a) * 1.0), WHITE))
    return p


R5.RELICS = {"event_clock": clock(), "event_rocket": rocket()}
R5.OUT = OUT
report = None
os.makedirs(OUT, exist_ok=True)
R5.run.__globals__.update(RELICS=R5.RELICS, OUT=OUT)
report = R5.run()
os.replace(os.path.join(OUT, "relics5_report.json"), os.path.join(OUT, "relics7_report.json"))
os.replace(os.path.join(OUT, "relics5_all.fbx"), os.path.join(OUT, "relics7_all.fbx"))
print("RAPPORT", json.dumps(report))

# Aperçu
sc = bpy.data.scenes["Relics5"]
bpy.context.window.scene = sc if bpy.context.window else None
cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam")); sc.collection.objects.link(cam); sc.camera = cam
objs = [o for o in sc.collection.objects if o.type == "MESH"]
print("OBJETS", [(o.name, tuple(round(v, 2) for v in o.location), tuple(round(v, 2) for v in o.dimensions)) for o in objs])
center = sum((o.location for o in objs), Vector()) / len(objs)
for index, sign in enumerate((-1, 1)):
    cam.location = center + Vector((0.9, sign * 4.2, 1.1))
    cam.rotation_euler = (center - cam.location).to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = 60
    for o in [o for o in sc.collection.objects if o.type == "LIGHT"]:
        bpy.data.objects.remove(o)
    for dx, power in ((-2, 160), (2.5, 70)):
        light = bpy.data.objects.new("L", bpy.data.lights.new("L", "AREA")); light.data.energy = power; light.data.size = 2
        light.location = center + Vector((dx, sign * 3, 3)); light.rotation_euler = (center - light.location).to_track_quat("-Z", "Y").to_euler()
        sc.collection.objects.link(light)
    sc.world = sc.world or bpy.data.worlds.new("W"); sc.world.use_nodes = True
    sc.world.node_tree.nodes["Background"].inputs[0].default_value = (0.35, 0.33, 0.4, 1)
    sc.render.resolution_x, sc.render.resolution_y = 900, 560
    sc.view_settings.view_transform = "Standard"
    sc.render.filepath = os.path.join(OUT, f"apercu_{index}.png")
    bpy.ops.render.render(write_still=True, scene=sc.name)
