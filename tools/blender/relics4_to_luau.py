"""Écrit dans src/shared/Config/RelicModels.luau les tables Meshes, Canvases et Aliases des reliques v4.
Entrées : assets/relics4/meshids.txt (id=MeshId relevés dans Studio après l'envoi du FBX), assets/relics4/relics4_report.json
(tailles et toiles, sortie de relics4_from_parts.py), et les images des tableaux (PAINTINGS de tools/studio/build_relics_parts.luau).
Les trois cadres v2 (cadre_rect, cadre_ovale, cadre_orne) restent : « Le Tableau » de la Fouille Classique s'en sert encore.
Usage : python -I tools/blender/relics4_to_luau.py <racine du dépôt>"""
import json, os, re, sys

root = sys.argv[1]
cfg = os.path.join(root, "src/shared/Config/RelicModels.luau")
ids = dict(l.strip().split("=") for l in open(os.path.join(root, "assets/relics4/meshids.txt")) if "=" in l)
rep = json.load(open(os.path.join(root, "assets/relics4/relics4_report.json"), encoding="utf-8"))
builder = open(os.path.join(root, "tools/studio/build_relics_parts.luau"), encoding="utf-8").read()
images = dict(re.findall(r'^\t(art_\w+) = \{ "(rbxassetid://\d+)"', builder, re.M))

src = open(cfg, encoding="utf-8").read()
lines = src.split("\n")


def block(start_pat):
    s = next(i for i, l in enumerate(lines) if l.startswith(start_pat))
    e = next(i for i in range(s, len(lines)) if lines[i].startswith("} ::"))
    return s, e


def keep_cadres(s, e):
    out, i = [], s + 1
    while i < e:
        if re.match(r"^\tcadre_\w+ = \{", lines[i]):
            j = i
            while not lines[j].startswith("\t},"):
                j += 1
            out += lines[i:j + 1]
            i = j + 1
        else:
            i += 1
    return out


def v3(t):
    return "Vector3.new(%.4f, %.4f, %.4f)" % tuple(t)


ms, me = block("RelicModels.Meshes = {")
cs, ce = block("RelicModels.Canvases = {")
as_, ae = block("RelicModels.Aliases = {")

meshes = ["RelicModels.Meshes = {", "\t-- v4 (2026-12-20) : un maillage par relique, d'après les brouillons en Parts (tools/blender/relics4_from_parts.py)."]
for rid in sorted(rep):
    meshes += ["\t%s = {" % rid, '\t\tmesh = "rbxassetid://%s",' % ids[rid], "\t\tsize = %s," % v3(rep[rid]["size"]),
               "\t\ttexture = RelicModels.Textures.V4,", "\t},"]
meshes += ["\t-- cadres v2 : seulement pour « Le Tableau » (special_painting)"] + keep_cadres(ms, me) + [lines[me]]

canv = ["RelicModels.Canvases = {", "\t-- v4 : une toile par tableau (quad unité, UV 0-1) avec la peinture en TextureID."]
for rid in sorted(rep):
    c = rep[rid].get("canvas")
    if not c:
        continue
    canv += ["\t%s = {" % rid, '\t\tmesh = "rbxassetid://%s",' % ids["canvas"],
             "\t\tsize = %s," % v3([c["size"][0], c["size"][1], 0.001]), "\t\toffset = %s," % v3(c["offset"])]
    if rid in images:
        canv.append('\t\timage = "%s",' % images[rid])
    canv.append("\t},")
canv += keep_cadres(cs, ce) + [lines[ce]]

alias = ["RelicModels.Aliases = {", '\tspecial_painting = "art_starry_night", -- « Le Tableau » : celui que la Fouille Classique montre (icône et morceaux)', lines[ae]]

new = lines[:ms] + meshes + lines[me + 1:cs] + canv + lines[ce + 1:as_] + alias + lines[ae + 1:]
open(cfg, "w", encoding="utf-8", newline="\n").write("\n".join(new))
print("meshes", len(rep), "canvases", sum(1 for r in rep.values() if "canvas" in r), "images", len(images))
