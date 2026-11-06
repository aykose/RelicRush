"""Lot 2 de reliques (Blender, Python) : objets égyptiens restants et statues de l'Aile Classique, avec les primitives de relic_kit et les aides du lot 1.

Lancement depuis le serveur MCP de Blender :
    exec(open(r"D:\\dev\\RelicRush\\tools\\blender\\relics_batch2.py", encoding="utf-8").read())
    print(run())            # tout construire et exporter (FBX + GLB dans assets/3d/relics/)
"""
exec(open(r"D:\dev\RelicRush\tools\blender\relics_batch1.py", encoding="utf-8").read())  # bar, ring, base, K, PI...


def torso(width=0.4, height=0.5, depth=0.24, z=0.4):
    return K.box((width, depth, height), (0, 0, z))


def head(z, r=0.12):
    return K.sphere(r, (0, 0, z), (0.9, 0.95, 1.1), 10, 6)


def egypt_tyet():
    p = [base(0.3, 0.05), bar((0, 0, 0.05), (0, 0, 0.5), 0.1)]
    p.append(K.box((0.5, 0.1, 0.1), (0, 0, 0.42)))
    p += ring((0, 0, 0.7), 0.17, 0.08, 8)
    p.append(bar((-0.15, 0, 0.5), (-0.28, 0, 0.12), 0.08))
    p.append(bar((0.15, 0, 0.5), (0.28, 0, 0.12), 0.08))
    return p


def egypt_sistrum():
    p = [base(0.25, 0.05), bar((0, 0, 0.05), (0, 0, 0.45), 0.09)]
    p += ring((0, 0, 0.7), 0.24, 0.07, 12)
    for z in (0.62, 0.74):
        p.append(K.box((0.42, 0.04, 0.04), (0, 0, z)))
    p.append(K.sphere(0.1, (0, 0, 0.98), (1, 0.6, 0.8), 8, 5))
    return p


def egypt_book_dead():
    return [
        K.box((0.75, 0.1, 0.55), (0, 0, 0.28)),
        K.box((0.7, 0.12, 0.5), (0, 0, 0.34)),
        K.box((0.1, 0.14, 0.52), (-0.36, 0, 0.34)),
        K.box((0.42, 0.04, 0.3), (0.0, -0.075, 0.36)),
        K.box((0.14, 0.04, 0.14), (0, -0.095, 0.36)),
    ]


def egypt_rosetta():
    return [
        K.box((0.62, 0.3, 0.1), (0, 0, 0.05)),
        K.box((0.5, 0.16, 0.7), (0, 0, 0.45), (0, 0.04, 0.0)),
        K.box((0.34, 0.16, 0.1), (0.04, 0.0, 0.84), (0, 0.05, 0.12)),
        K.box((0.4, 0.02, 0.05), (0, -0.09, 0.62)),
        K.box((0.4, 0.02, 0.05), (0, -0.09, 0.5)),
        K.box((0.4, 0.02, 0.05), (0, -0.09, 0.38)),
    ]


def egypt_anubis_statue():
    p = [K.box((0.5, 0.3, 0.12), (0, 0, 0.06))]
    p.append(K.box((0.3, 0.22, 0.4), (0, 0.04, 0.32)))  # corps accroupi
    p.append(K.box((0.14, 0.34, 0.12), (0, -0.2, 0.18)))  # pattes
    p.append(K.box((0.2, 0.2, 0.22), (0, -0.05, 0.62)))
    p.append(K.box((0.1, 0.22, 0.09), (0, -0.2, 0.6)))  # museau
    for s in (-1, 1):
        p.append(K.box((0.06, 0.06, 0.3), (0.07 * s, 0.0, 0.88), (0, 0.18 * s, 0)))  # oreilles
    return p


def egypt_cartouche():
    p = [K.box((0.4, 0.3, 0.06), (0, 0, 0.03))]
    p.append(K.box((0.34, 0.1, 0.84), (0, 0, 0.5)))
    p.append(K.cylinder(0.17, 0.1, (0, 0, 0.93), (PI / 2, 0, 0), segments=10))
    p.append(K.cylinder(0.17, 0.1, (0, 0, 0.1), (PI / 2, 0, 0), segments=10))
    p.append(K.box((0.5, 0.1, 0.07), (0, 0, 0.2)))
    return p


def egypt_was():
    p = [base(0.28, 0.05), bar((0, 0, 0.05), (0, 0, 0.9), 0.07)]
    p.append(K.box((0.2, 0.1, 0.14), (0.05, 0, 0.98), (0, -0.3, 0)))
    p.append(bar((0, 0, 0.1), (-0.1, 0, 0.0), 0.06))
    p.append(bar((0, 0, 0.1), (0.1, 0, 0.0), 0.06))
    return p


def egypt_crook_flail():
    p = [base(0.35, 0.05)]
    p.append(bar((-0.1, 0, 0.05), (-0.1, 0, 0.8), 0.06))
    p += ring((-0.04, 0, 0.88), 0.1, 0.055, 6)
    p.append(bar((0.12, 0, 0.05), (0.12, 0, 0.7), 0.06))
    for i, x in enumerate((0.08, 0.16, 0.24)):
        p.append(bar((0.12, 0, 0.7), (x + 0.04, 0, 0.5), 0.03))
        p.append(K.sphere(0.035, (x + 0.04, 0, 0.47), segments=6, rings=4))
    return p


def egypt_pectoral():
    p = [K.box((0.9, 0.12, 0.08), (0, 0, 0.04)), K.box((0.06, 0.1, 0.5), (0, 0, 0.34))]
    p.append(K.sphere(0.2, (0, -0.02, 0.62), (1, 0.4, 0.8), 10, 6))  # scarabée central
    for s in (-1, 1):
        p.append(K.box((0.34, 0.06, 0.1), (0.3 * s, 0, 0.62), (0, 0, 0.3 * s)))
        p.append(K.box((0.34, 0.06, 0.08), (0.3 * s, 0, 0.46), (0, 0, 0.3 * s)))
        p.append(K.sphere(0.05, (0.46 * s, -0.03, 0.3), segments=6, rings=4))
    return p


def egypt_mask_tut():
    p = [base(0.32, 0.05), K.box((0.14, 0.12, 0.2), (0, 0, 0.15))]
    p.append(K.box((0.52, 0.34, 0.62), (0, 0, 0.62), (0, 0, 0)))
    p.append(K.box((0.78, 0.1, 0.5), (0, 0.05, 0.45)))  # nemes (côtés)
    p.append(K.sphere(0.2, (0, -0.16, 0.66), (0.85, 0.5, 1.1), 10, 6))  # visage
    p.append(K.box((0.07, 0.08, 0.14), (0, -0.22, 0.6)))
    p.append(K.box((0.1, 0.18, 0.3), (0, -0.1, 0.34)))  # barbe
    p.append(K.box((0.52, 0.34, 0.07), (0, 0, 0.95)))
    return p


def egypt_sarcophagus():
    p = [K.box((0.5, 0.95, 0.1), (0, 0, 0.05))]
    p.append(K.box((0.44, 0.88, 0.22), (0, 0, 0.2)))
    p.append(K.sphere(0.2, (0, -0.32, 0.4), (1, 1, 0.9), 10, 6))  # tête
    p.append(K.box((0.34, 0.5, 0.12), (0, 0.08, 0.36)))
    p.append(K.box((0.3, 0.08, 0.08), (0, 0.0, 0.43)))  # bras croisés
    return p


def egypt_nefertiti():
    prof = [(0.3, 0), (0.3, 0.1), (0.24, 0.3), (0.1, 0.38), (0.09, 0.48)]
    p = [K.lathe(prof, 12)]
    p.append(K.sphere(0.16, (0, 0, 0.62), (0.85, 0.95, 1.12), 10, 6))
    p.append(K.box((0.14, 0.14, 0.34), (0, 0.0, 0.92), (0, 0, 0)))  # couronne haute
    p.append(K.box((0.24, 0.2, 0.1), (0, 0, 0.78)))
    p.append(K.box((0.05, 0.07, 0.1), (0, -0.16, 0.6)))
    return p


def egypt_pschent():
    p = [base(0.34, 0.05)]
    p.append(K.lathe([(0.2, 0.05), (0.26, 0.2), (0.2, 0.45), (0.17, 0.5)], 10))  # couronne blanche (haut)
    p.append(K.sphere(0.17, (0, 0, 0.62), (1, 1, 1.5), 8, 6))
    p.append(K.box((0.34, 0.34, 0.26), (0, 0, 0.19)))
    p.append(K.box((0.07, 0.07, 0.3), (0, -0.18, 0.55), (0.25, 0, 0)))  # uraeus
    p.append(bar((0, 0.17, 0.45), (0, 0.2, 0.82), 0.04))
    return p


def egypt_barque():
    p = [K.box((0.9, 0.34, 0.1), (0, 0, 0.06))]
    p.append(K.box((0.14, 0.3, 0.3), (-0.5, 0, 0.26), (0, 0.5, 0)))
    p.append(K.box((0.14, 0.3, 0.3), (0.5, 0, 0.26), (0, -0.5, 0)))
    p.append(K.box((0.3, 0.2, 0.28), (0, 0, 0.26)))  # naos
    p.append(K.cylinder(0.1, 0.05, (0, 0, 0.6), segments=10))
    p.append(K.sphere(0.12, (0, 0, 0.7), segments=8, rings=5))
    p.append(bar((-0.35, 0.2, 0.14), (-0.45, 0.4, 0.05), 0.04))
    p.append(bar((0.35, 0.2, 0.14), (0.45, 0.4, 0.05), 0.04))
    return p


def egypt_eye_ra():
    p = [K.cylinder(0.4, 0.08, (0, 0, 0.04), segments=16)]
    p.append(K.cylinder(0.34, 0.1, (0, 0, 0.55), (PI / 2, 0, 0), segments=18))
    p.append(K.sphere(0.24, (0, -0.06, 0.55), (1, 0.5, 1), 10, 6))
    p.append(K.sphere(0.1, (0, -0.1, 0.55), (1, 0.5, 1), 8, 5))
    for i in range(12):
        a = 2 * PI * i / 12
        p.append(bar((0.36 * math.cos(a), 0, 0.55 + 0.36 * math.sin(a)), (0.5 * math.cos(a), 0, 0.55 + 0.5 * math.sin(a)), 0.05))
    p.append(K.box((0.1, 0.08, 0.16), (0, 0, 0.12)))
    return p


def egypt_feather_maat():
    p = [base(0.28, 0.05), bar((0, 0, 0.05), (0, 0, 0.9), 0.04)]
    for i in range(7):
        z = 0.3 + i * 0.1
        w = 0.28 - abs(i - 3) * 0.03
        p.append(K.box((w, 0.03, 0.1), (w / 2 + 0.02, 0, z), (0, 0.15, 0)))
        p.append(K.box((w, 0.03, 0.1), (-w / 2 - 0.02, 0, z), (0, -0.15, 0)))
    return p


def egypt_book_thoth():
    p = [K.box((0.7, 0.14, 0.52), (0, 0, 0.27))]
    p.append(K.box((0.64, 0.16, 0.46), (0, 0, 0.32)))
    p.append(K.sphere(0.12, (0, -0.09, 0.34), (1, 0.4, 1.2), 8, 5))  # ibis stylisé
    p.append(K.box((0.07, 0.07, 0.2), (0, -0.1, 0.26), (0.3, 0, 0)))
    for z in (0.12, 0.52):
        p.append(K.box((0.72, 0.18, 0.04), (0, 0, z)))
    for s in (-1, 1):
        p.append(K.sphere(0.04, (0.3 * s, -0.09, 0.5), segments=6, rings=4))
    return p


def statue_base(w=0.5, d=0.5, h=0.16):
    return K.box((w, d, h), (0, 0, h / 2))


def art_thinker():
    p = [statue_base(0.6, 0.5, 0.14)]
    p.append(K.box((0.4, 0.34, 0.3), (0, 0.04, 0.29)))  # rocher
    p.append(K.box((0.34, 0.26, 0.3), (0, 0.04, 0.55), (0.3, 0, 0)))  # torse penché
    p.append(head(0.74, 0.12))
    p.append(bar((-0.15, 0, 0.5), (-0.22, -0.22, 0.38), 0.09))  # cuisse
    p.append(bar((0.15, 0, 0.5), (0.22, -0.22, 0.38), 0.09))
    p.append(bar((-0.22, -0.22, 0.38), (-0.2, -0.24, 0.16), 0.08))
    p.append(bar((0.22, -0.22, 0.38), (0.2, -0.24, 0.16), 0.08))
    p.append(bar((0.2, -0.05, 0.62), (0.2, -0.2, 0.5), 0.07))  # bras sur le genou
    p.append(bar((0.2, -0.2, 0.5), (0.04, -0.12, 0.68), 0.07))  # avant-bras au menton
    return p


def art_venus_milo():
    p = [statue_base(0.5, 0.5, 0.14)]
    p.append(K.lathe([(0.2, 0.14), (0.26, 0.3), (0.2, 0.56)], 12))  # drapé
    p.append(K.box((0.3, 0.2, 0.28), (0, 0, 0.7)))
    p.append(head(0.95, 0.11))
    p.append(bar((0.17, 0, 0.8), (0.24, -0.04, 0.62), 0.06))  # bras droit (moignon)
    p.append(bar((-0.17, 0, 0.8), (-0.22, -0.02, 0.7), 0.06))
    return p


def art_samothrace():
    p = [K.box((0.8, 0.34, 0.2), (0, 0.0, 0.1)), K.box((0.3, 0.4, 0.2), (0.25, 0, 0.1))]
    p.append(K.lathe([(0.17, 0.2), (0.22, 0.42), (0.15, 0.66)], 10))
    p.append(K.box((0.3, 0.2, 0.26), (0, 0, 0.76), (0.25, 0, 0)))
    for s in (-1, 1):
        for i, (dx, dz, w) in enumerate(((0.28, 0.1, 0.22), (0.4, 0.28, 0.2), (0.5, 0.46, 0.16))):
            p.append(K.box((w, 0.04, 0.3), (dx * s, 0.1, 0.82 + dz * 0.4), (0, 0.4 * s, 0.35 * s)))
    return p


def art_discobolus():
    p = [statue_base(0.7, 0.4, 0.12)]
    p.append(bar((-0.12, 0, 0.12), (-0.18, -0.1, 0.38), 0.1))  # jambe avant fléchie
    p.append(bar((0.16, 0.06, 0.12), (0.2, 0.2, 0.4), 0.09))  # jambe arrière
    p.append(K.box((0.26, 0.2, 0.34), (-0.04, 0.0, 0.58), (0.5, 0.3, 0.3)))  # torse penché
    p.append(K.sphere(0.1, (-0.2, -0.12, 0.72), segments=8, rings=5))
    p.append(bar((0.04, 0.0, 0.7), (0.3, 0.12, 0.95), 0.07))  # bras arrière
    p.append(K.cylinder(0.14, 0.04, (0.32, 0.12, 1.0), (PI / 2, 0, 0.3), segments=10))  # disque
    p.append(bar((-0.08, -0.02, 0.66), (-0.3, -0.1, 0.5), 0.07))  # bras avant
    return p


def art_david():
    p = [statue_base(0.5, 0.5, 0.14)]
    p.append(bar((-0.08, 0, 0.14), (-0.08, 0, 0.55), 0.1))
    p.append(bar((0.1, 0, 0.14), (0.12, 0.04, 0.5), 0.1))
    p.append(K.box((0.3, 0.17, 0.4), (0, 0, 0.72)))
    p.append(head(0.98, 0.11))
    p.append(bar((0.17, 0, 0.84), (0.2, 0.02, 0.62), 0.06))
    p.append(bar((-0.17, 0, 0.84), (-0.12, -0.1, 0.96), 0.06))  # bras plié, fronde
    p.append(bar((-0.12, -0.1, 0.96), (-0.05, -0.04, 0.9), 0.05))
    return p


def art_pieta():
    p = [statue_base(0.8, 0.6, 0.12)]
    p.append(K.lathe([(0.22, 0.12), (0.34, 0.3), (0.28, 0.6)], 12))  # manteau de la Vierge
    p.append(K.box((0.3, 0.22, 0.3), (0, 0.04, 0.6)))
    p.append(head(0.84, 0.11))
    p.append(K.box((0.62, 0.16, 0.12), (0.0, -0.24, 0.42), (0, 0, 0.15)))  # corps allongé
    p.append(K.sphere(0.09, (-0.38, -0.28, 0.5), segments=8, rings=5))
    p.append(bar((-0.28, -0.22, 0.46), (-0.08, -0.12, 0.62), 0.06))
    return p


BATCH = {
    "egypt_tyet": egypt_tyet,
    "egypt_sistrum": egypt_sistrum,
    "egypt_book_dead": egypt_book_dead,
    "egypt_rosetta": egypt_rosetta,
    "egypt_anubis_statue": egypt_anubis_statue,
    "egypt_cartouche": egypt_cartouche,
    "egypt_was": egypt_was,
    "egypt_crook_flail": egypt_crook_flail,
    "egypt_pectoral": egypt_pectoral,
    "egypt_mask_tut": egypt_mask_tut,
    "egypt_sarcophagus": egypt_sarcophagus,
    "egypt_nefertiti": egypt_nefertiti,
    "egypt_pschent": egypt_pschent,
    "egypt_barque": egypt_barque,
    "egypt_eye_ra": egypt_eye_ra,
    "egypt_feather_maat": egypt_feather_maat,
    "egypt_book_thoth": egypt_book_thoth,
    "art_thinker": art_thinker,
    "art_venus_milo": art_venus_milo,
    "art_samothrace": art_samothrace,
    "art_discobolus": art_discobolus,
    "art_david": art_david,
    "art_pieta": art_pieta,
}
