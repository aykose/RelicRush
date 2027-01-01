--!strict

-- Modèles 3D des reliques, VERSION 4 (2026-12-20, refonte « plus Roblox ») : un maillage par relique, reconstruit dans Blender d'après les brouillons en Parts
-- (tools/studio/build_relics_parts.luau -> tools/blender/relics4_from_parts.py -> relics4_to_luau.py). FBX groupé téléversé comme Model Roblox 119376710737876. DONNÉES seulement.
-- `mesh` = MeshId de la pièce, `size` = taille d'origine (la plus grande dimension vaut 1), `texture` = atlas de couleurs (aucune teinte). Le client fabrique la pièce avec
-- AssetService:CreateMeshPartAsync (voir ModelView) : sans modèle ou si le chargement échoue, la gemme reste. Ajouter un modèle = ajouter une ligne ici.
-- `Canvases` : la toile plane de chaque tableau (quad unité, peinture en `image`), décalée du centre du cadre. `Aliases` : seul « Le Tableau » emprunte encore un cadre v2.

export type Model = {
	mesh: string,
	size: Vector3,
	texture: string?, -- atlas de palette du monde : si présent, le modèle n'est PAS teinté
	color: Color3?, -- couleur unie en métal (sans texture) : « Le Sarcophage d'or » réutilise le maillage du sarcophage, tout en or
}

export type Canvas = {
	mesh: string,
	size: Vector3,
	offset: Vector3, -- décalage du centre de la toile par rapport au centre du cadre (unités du modèle, axes Roblox)
	image: string?, -- peinture posée en TextureID de la toile (v4) ; sinon toile ivoire unie
}

local RelicModels = {}

-- Atlas de palette de chaque monde (assets/<MONDE>/palette_<MONDE>.png), à poser en TextureID des modèles.
RelicModels.Textures = {
	V4 = "rbxassetid://86219871716936", -- palette v4 (2026-12-20, assets/relics4/palette_v4.png) : couleurs unies de toutes les reliques v4
	CLA3 = "rbxassetid://109147401021863", -- palette v3 (2026-11-09) des 14 objets classiques « chunky » (tools/blender/relics3_cla.py) ; CLA (ci-dessous) reste l'atlas des cadres de tableaux
	EGY = "rbxassetid://99541292392943",
	CLA = "rbxassetid://109002814199274",
	CLA_DIG = "rbxassetid://120495450099021", -- palette Classique importée avec les modèles de la Fouille Classique (tools/blender/monsters_cla.py et decor_cla.py)
}
-- Halo doux (dégradé radial blanc) posé derrière chaque relique, teinté par la rareté : l'aura très légère qui remplace la teinte du modèle.
RelicModels.auraImage = "rbxassetid://106228008021591"
RelicModels.auraTransparency = 0.72
RelicModels.mutationAuraTransparency = 0.5 -- aura des reliques MUTÉES (2026-12-22 : seules les mutées en ont une, à la couleur de la mutation)
RelicModels.auraScale = 1.5 -- taille de l'aura par rapport à la taille d'affichage du modèle
RelicModels.canvasColor = Color3.fromRGB(242, 230, 208) -- toile sans peinture : ivoire (palette Classique)

RelicModels.Meshes = {
	aztec_ball_ring = {
		mesh = "rbxassetid://126333868899467",
		size = Vector3.new(0.8066, 1.0000, 0.5378),
		texture = "rbxassetid://123156212321991",
	},
	aztec_butterfly = {
		mesh = "rbxassetid://99500432687222",
		size = Vector3.new(0.9890, 1.0000, 0.3907),
		texture = "rbxassetid://95832167477908",
	},
	aztec_cacao = {
		mesh = "rbxassetid://77014769900628",
		size = Vector3.new(1.0000, 0.7751, 0.7119),
		texture = "rbxassetid://99987991359310",
	},
	aztec_censer = {
		mesh = "rbxassetid://94865222858828",
		size = Vector3.new(0.5766, 1.0000, 0.5833),
		texture = "rbxassetid://117696355097105",
	},
	aztec_codex = {
		mesh = "rbxassetid://102308596953298",
		size = Vector3.new(1.0000, 0.7525, 0.4549),
		texture = "rbxassetid://111651523998284",
	},
	aztec_drum = {
		mesh = "rbxassetid://122249384587340",
		size = Vector3.new(0.6915, 1.0000, 0.6991),
		texture = "rbxassetid://79582760660261",
	},
	aztec_eagle_helmet = {
		mesh = "rbxassetid://103334171164672",
		size = Vector3.new(0.8593, 1.0000, 0.7285),
		texture = "rbxassetid://82980445668353",
	},
	aztec_fifth_sun = {
		mesh = "rbxassetid://134482534450082",
		size = Vector3.new(0.7397, 1.0000, 0.4552),
		texture = "rbxassetid://103335591333037",
	},
	aztec_frog = {
		mesh = "rbxassetid://105504867126682",
		size = Vector3.new(0.9900, 0.7750, 1.0000),
		texture = "rbxassetid://94224420660417",
	},
	aztec_headdress = {
		mesh = "rbxassetid://131754485629462",
		size = Vector3.new(1.0000, 0.8940, 0.3324),
		texture = "rbxassetid://81933855422957",
	},
	aztec_jade_mask = {
		mesh = "rbxassetid://85579066271500",
		size = Vector3.new(0.9495, 1.0000, 0.4959),
		texture = "rbxassetid://101138704890733",
	},
	aztec_jaguar_throne = {
		mesh = "rbxassetid://78226101778935",
		size = Vector3.new(0.6656, 1.0000, 0.8716),
		texture = "rbxassetid://87541598426858",
	},
	aztec_jaguar = {
		mesh = "rbxassetid://122297144207432",
		size = Vector3.new(0.6477, 1.0000, 0.8744),
		texture = "rbxassetid://133420064824455",
	},
	aztec_macuahuitl = {
		mesh = "rbxassetid://131783347394157",
		size = Vector3.new(0.5827, 1.0000, 0.4143),
		texture = "rbxassetid://96968797108413",
	},
	aztec_maize = {
		mesh = "rbxassetid://122212616767425",
		size = Vector3.new(0.8857, 1.0000, 0.8923),
		texture = "rbxassetid://138446845963130",
	},
	aztec_mirror = {
		mesh = "rbxassetid://122059064757091",
		size = Vector3.new(0.6645, 1.0000, 0.3942),
		texture = "rbxassetid://75778281803129",
	},
	aztec_ocarina = {
		mesh = "rbxassetid://71418917442213",
		size = Vector3.new(0.7553, 0.9338, 1.0000),
		texture = "rbxassetid://117747603528835",
	},
	aztec_quetzalcoatl = {
		mesh = "rbxassetid://98867998474949",
		size = Vector3.new(0.7965, 1.0000, 0.7559),
		texture = "rbxassetid://118968302232192",
	},
	aztec_shield = {
		mesh = "rbxassetid://72904747568305",
		size = Vector3.new(0.7539, 1.0000, 0.3593),
		texture = "rbxassetid://80048178468713",
	},
	aztec_sun_stone = {
		mesh = "rbxassetid://82777503061503",
		size = Vector3.new(0.8629, 1.0000, 0.3928),
		texture = "rbxassetid://80638937223076",
	},
	aztec_templo_mayor = {
		mesh = "rbxassetid://94183574266418",
		size = Vector3.new(0.8288, 0.8005, 1.0000),
		texture = "rbxassetid://88695430446663",
	},
	aztec_tlaloc = {
		mesh = "rbxassetid://71228502189761",
		size = Vector3.new(0.7880, 1.0000, 0.4949),
		texture = "rbxassetid://117938521685185",
	},
	aztec_turquoise_mask = {
		mesh = "rbxassetid://84362011822812",
		size = Vector3.new(0.6611, 1.0000, 0.7180),
		texture = "rbxassetid://103941594783049",
	},
	aztec_twin_serpent = {
		mesh = "rbxassetid://107628006026519",
		size = Vector3.new(1.0000, 0.6510, 0.2683),
		texture = "rbxassetid://129800482117577",
	},
	-- v4 (2026-12-20) : un maillage par relique, d'après les brouillons en Parts (tools/blender/relics4_from_parts.py).
	art_amphora = {
		mesh = "rbxassetid://106114856165458",
		size = Vector3.new(0.4897, 1.0000, 0.4897),
		texture = "rbxassetid://127703703754739",
	},
	art_birth_venus = {
		mesh = "rbxassetid://119544855471517",
		size = Vector3.new(0.7134, 1.0000, 0.3963),
		texture = "rbxassetid://90541593117143",
	},
	art_charcoal = {
		mesh = "rbxassetid://88916298009630",
		size = Vector3.new(0.7929, 1.0000, 0.6634),
		texture = "rbxassetid://96952621209185",
	},
	art_creation_adam = {
		mesh = "rbxassetid://115280940900829",
		size = Vector3.new(0.8620, 1.0000, 0.3596),
		texture = "rbxassetid://73935952715344",
	},
	art_david = {
		mesh = "rbxassetid://139829254185406",
		size = Vector3.new(0.3865, 1.0000, 0.3313),
		texture = "rbxassetid://97688095691284",
	},
	art_discobolus = {
		mesh = "rbxassetid://98441223409919",
		size = Vector3.new(0.6734, 1.0000, 0.4048),
		texture = "rbxassetid://131600630207271",
	},
	art_easel = {
		mesh = "rbxassetid://74324704974261",
		size = Vector3.new(0.6452, 1.0000, 0.5319),
		texture = "rbxassetid://139643166270763",
	},
	art_gleaners = {
		mesh = "rbxassetid://136546878658256",
		size = Vector3.new(1.0000, 0.9674, 0.4955),
		texture = "rbxassetid://107122320324187",
	},
	art_gold_brush = {
		mesh = "rbxassetid://80369123847349",
		size = Vector3.new(0.5091, 1.0000, 0.4639),
		texture = "rbxassetid://79386660811269",
	},
	art_great_wave = {
		mesh = "rbxassetid://92240211857664",
		size = Vector3.new(1.0000, 0.7623, 0.4162),
		texture = "rbxassetid://84506149024322",
	},
	art_greek_mask = {
		mesh = "rbxassetid://97036995574178",
		size = Vector3.new(0.5867, 1.0000, 0.4521),
		texture = "rbxassetid://76606445151257",
	},
	art_impression = {
		mesh = "rbxassetid://132781736660744",
		size = Vector3.new(0.9551, 1.0000, 0.4036),
		texture = "rbxassetid://88595254310603",
	},
	art_kiss = {
		mesh = "rbxassetid://137507158132024",
		size = Vector3.new(0.7712, 1.0000, 0.3555),
		texture = "rbxassetid://73328173138174",
	},
	art_last_supper = {
		mesh = "rbxassetid://77298892938722",
		size = Vector3.new(1.0000, 0.9476, 0.3631),
		texture = "rbxassetid://112209737104056",
	},
	art_liberty = {
		mesh = "rbxassetid://135777365203873",
		size = Vector3.new(0.9376, 1.0000, 0.4488),
		texture = "rbxassetid://96671519476284",
	},
	art_medusa_raft = {
		mesh = "rbxassetid://128748440274883",
		size = Vector3.new(0.6986, 1.0000, 0.3962),
		texture = "rbxassetid://118659468970719",
	},
	art_milkmaid = {
		mesh = "rbxassetid://134422754065634",
		size = Vector3.new(0.8171, 1.0000, 0.4314),
		texture = "rbxassetid://75857201175567",
	},
	art_mona_lisa = {
		mesh = "rbxassetid://97386984266543",
		size = Vector3.new(0.5976, 1.0000, 0.3161),
		texture = "rbxassetid://123826374273484",
	},
	art_olympia = {
		mesh = "rbxassetid://133729572947028",
		size = Vector3.new(1.0000, 0.9980, 0.4955),
		texture = "rbxassetid://111031424032024",
	},
	art_palette = {
		mesh = "rbxassetid://75339713262962",
		size = Vector3.new(0.9230, 1.0000, 0.5490),
		texture = "rbxassetid://74403688191939",
	},
	art_pearl_girl = {
		mesh = "rbxassetid://82664792793471",
		size = Vector3.new(0.7557, 1.0000, 0.3581),
		texture = "rbxassetid://93971224588066",
	},
	art_pieta = {
		mesh = "rbxassetid://134770218086651",
		size = Vector3.new(0.4557, 1.0000, 0.3920),
		texture = "rbxassetid://94820487539084",
	},
	art_plaster_bust = {
		mesh = "rbxassetid://71840847466813",
		size = Vector3.new(0.5127, 1.0000, 0.4267),
		texture = "rbxassetid://87287032323265",
	},
	art_samothrace = {
		mesh = "rbxassetid://118200264981748",
		size = Vector3.new(0.6675, 1.0000, 0.6675),
		texture = "rbxassetid://71718380359423",
	},
	art_scream = {
		mesh = "rbxassetid://111422988526229",
		size = Vector3.new(0.7661, 1.0000, 0.4314),
		texture = "rbxassetid://100925842571677",
	},
	art_sketchbook = {
		mesh = "rbxassetid://104534578897695",
		size = Vector3.new(1.0000, 0.9596, 0.9848),
		texture = "rbxassetid://118951769704683",
	},
	art_starry_night = {
		mesh = "rbxassetid://139019722943884",
		size = Vector3.new(0.9411, 1.0000, 0.3977),
		texture = "rbxassetid://97327611258602",
	},
	art_sunflowers = {
		mesh = "rbxassetid://123297800525617",
		size = Vector3.new(0.7532, 1.0000, 0.4314),
		texture = "rbxassetid://131828296421497",
	},
	art_thinker = {
		mesh = "rbxassetid://106004748066374",
		size = Vector3.new(0.6156, 1.0000, 0.6491),
		texture = "rbxassetid://76267089879549",
	},
	art_venus_milo = {
		mesh = "rbxassetid://106283524005170",
		size = Vector3.new(0.3887, 1.0000, 0.3887),
		texture = "rbxassetid://103933344995599",
	},
	art_vitruvian = {
		mesh = "rbxassetid://95283331694497",
		size = Vector3.new(0.6339, 1.0000, 0.3149),
		texture = "rbxassetid://75750463870433",
	},
	art_water_lilies = {
		mesh = "rbxassetid://125972402221622",
		size = Vector3.new(1.0000, 0.7484, 0.4095),
		texture = "rbxassetid://79036355265843",
	},
	egypt_ankh = {
		mesh = "rbxassetid://90472496497039",
		size = Vector3.new(0.5817, 1.0000, 0.3829),
		texture = "rbxassetid://81170796516283",
	},
	egypt_anubis_statue = {
		mesh = "rbxassetid://106186332004684",
		size = Vector3.new(0.3170, 1.0000, 0.8291),
		texture = "rbxassetid://70954242891811",
	},
	egypt_barque = {
		mesh = "rbxassetid://113635683612849",
		size = Vector3.new(1.0000, 0.8853, 0.5728),
		texture = "rbxassetid://96814592211592",
	},
	egypt_book_dead = {
		mesh = "rbxassetid://92973303707252",
		size = Vector3.new(0.9801, 1.0000, 0.4630),
		texture = "rbxassetid://77075669804587",
	},
	egypt_book_thoth = {
		mesh = "rbxassetid://84861745672573",
		size = Vector3.new(0.7173, 1.0000, 0.5619),
		texture = "rbxassetid://128612789577005",
	},
	egypt_canopic = {
		mesh = "rbxassetid://72209781527014",
		size = Vector3.new(0.5731, 1.0000, 0.5767),
		texture = "rbxassetid://131660442413520",
	},
	egypt_cartouche = {
		mesh = "rbxassetid://103619906338056",
		size = Vector3.new(0.5443, 1.0000, 0.3548),
		texture = "rbxassetid://81124719810425",
	},
	egypt_crook_flail = {
		mesh = "rbxassetid://110257283329084",
		size = Vector3.new(0.7574, 1.0000, 0.4037),
		texture = "rbxassetid://122019209472133",
	},
	egypt_djed = {
		mesh = "rbxassetid://98052463203309",
		size = Vector3.new(0.3886, 1.0000, 0.3886),
		texture = "rbxassetid://96005044775592",
	},
	egypt_eye_ra = {
		mesh = "rbxassetid://98450046692403",
		size = Vector3.new(0.8252, 1.0000, 0.3970),
		texture = "rbxassetid://132327162934941",
	},
	egypt_feather_maat = {
		mesh = "rbxassetid://92320264893175",
		size = Vector3.new(0.5466, 1.0000, 0.3364),
		texture = "rbxassetid://82947149637201",
	},
	egypt_mask_tut = {
		mesh = "rbxassetid://96504580078519",
		size = Vector3.new(0.8832, 1.0000, 0.6772),
		texture = "rbxassetid://117905794569545",
	},
	egypt_nefertiti = {
		mesh = "rbxassetid://77920785667281",
		size = Vector3.new(0.5939, 1.0000, 0.6300),
		texture = "rbxassetid://103026843310559",
	},
	egypt_oudjat = {
		mesh = "rbxassetid://121439265109222",
		size = Vector3.new(0.8749, 1.0000, 0.4039),
		texture = "rbxassetid://75126888472550",
	},
	egypt_palette = {
		mesh = "rbxassetid://140567705207458",
		size = Vector3.new(0.7544, 1.0000, 0.5030),
		texture = "rbxassetid://91704240080790",
	},
	egypt_pectoral = {
		mesh = "rbxassetid://116517547356222",
		size = Vector3.new(0.8172, 1.0000, 0.3675),
		texture = "rbxassetid://110679324739140",
	},
	egypt_pschent = {
		mesh = "rbxassetid://136306243201841",
		size = Vector3.new(0.6483, 1.0000, 0.7984),
		texture = "rbxassetid://99400471923429",
	},
	egypt_rosetta = {
		mesh = "rbxassetid://82572634007599",
		size = Vector3.new(0.7857, 1.0000, 0.4710),
		texture = "rbxassetid://75366102534383",
	},
	egypt_sarcophagus = {
		mesh = "rbxassetid://97848793333407",
		size = Vector3.new(0.4434, 1.0000, 0.3990),
		texture = "rbxassetid://77683774236155",
	},
	-- « Le Sarcophage d'or » (relique de la Fouille d'Égypte, 2026-12-21) : même maillage, en or massif, pour le distinguer d'un coup d'œil.
	special_sarcophagus = {
		mesh = "rbxassetid://97848793333407",
		size = Vector3.new(0.4434, 1.0000, 0.3990),
		color = Color3.fromRGB(242, 190, 58),
	},
	special_calendar = {
		mesh = "rbxassetid://92996985994010",
		size = Vector3.new(0.7965, 1.0000, 0.3786),
		texture = "rbxassetid://117871219602005",
	},
	-- « La Relique du Conservateur » (Rebirth 20, 2026-12-28) : statue en or du boss de la Fouille Classique.
	special_curator = {
		mesh = "rbxassetid://140653798318307",
		size = Vector3.new(0.4279, 1.0000, 0.3335),
		color = Color3.fromRGB(242, 190, 58),
	},
	-- Event du Nouvel An (2026-12-28, assets/relics7, Model Roblox 128403647415363).
	event_clock = {
		mesh = "rbxassetid://78259126913668",
		size = Vector3.new(0.5091, 1.0000, 0.3127),
		texture = RelicModels.Textures.V4,
	},
	event_rocket = {
		mesh = "rbxassetid://117308706704177",
		size = Vector3.new(0.5301, 1.0000, 0.5751),
		texture = RelicModels.Textures.V4,
	},
	egypt_scarab = {
		mesh = "rbxassetid://75716258496665",
		size = Vector3.new(1.0000, 0.7287, 0.9194),
		texture = "rbxassetid://89838191883313",
	},
	egypt_sistrum = {
		mesh = "rbxassetid://118256282310782",
		size = Vector3.new(0.3881, 1.0000, 0.2993),
		texture = "rbxassetid://77593708885585",
	},
	egypt_tyet = {
		mesh = "rbxassetid://98175936501139",
		size = Vector3.new(0.5489, 1.0000, 0.3780),
		texture = "rbxassetid://110126572193878",
	},
	egypt_ushabti = {
		mesh = "rbxassetid://107829548298033",
		size = Vector3.new(0.3991, 1.0000, 0.3769),
		texture = "rbxassetid://110744707644251",
	},
	egypt_was = {
		mesh = "rbxassetid://100690207053575",
		size = Vector3.new(0.3784, 1.0000, 0.2901),
		texture = "rbxassetid://104234883579097",
	},
	-- cadres v2 : seulement pour « Le Tableau » (special_painting)
	cadre_rect = {
		mesh = "rbxassetid://90937482664016",
		size = Vector3.new(0.7931, 1.0000, 0.3147),
		texture = RelicModels.Textures.CLA,
	},
	cadre_ovale = {
		mesh = "rbxassetid://76599795753559",
		size = Vector3.new(0.7811, 1.0000, 0.2913),
		texture = RelicModels.Textures.CLA,
	},
	cadre_orne = {
		mesh = "rbxassetid://88819224192554",
		size = Vector3.new(0.6765, 1.0000, 0.2774),
		texture = RelicModels.Textures.CLA,
	},
	-- Aile Secrète (2026-12-22, tools/blender/relics5_secret.py) : palette v4, asset Model 130785425655464
	secret_crown = {
		mesh = "rbxassetid://117613682318291",
		size = Vector3.new(0.8252, 1.0000, 0.7971),
		texture = "rbxassetid://109192580591278",
	},
	secret_key = {
		mesh = "rbxassetid://85051081651065",
		size = Vector3.new(0.5756, 1.0000, 0.4631),
		texture = "rbxassetid://105050650835195",
	},
	secret_mouse = {
		mesh = "rbxassetid://136944011215882",
		size = Vector3.new(0.7179, 0.6189, 1.0000),
		texture = "rbxassetid://98714337428992",
	},
	secret_owl = {
		mesh = "rbxassetid://88158877345788",
		size = Vector3.new(0.6321, 1.0000, 0.5284),
		texture = "rbxassetid://79917093869365",
	},
	secret_seed = {
		mesh = "rbxassetid://96847856059531",
		size = Vector3.new(0.5472, 1.0000, 0.5260),
		texture = "rbxassetid://75236065562129",
	},
	secret_sphinx = {
		mesh = "rbxassetid://106079206398835",
		size = Vector3.new(0.4791, 0.7149, 1.0000),
		texture = "rbxassetid://129958368483972",
	},
	-- Variantes secrètes (2026-12-22, tools/blender/relics6_variants.py) : palette v4, asset Model 97487906936476
	variant_brush = {
		mesh = "rbxassetid://106217694248281",
		size = Vector3.new(0.4546, 1.0000, 0.4143),
		texture = "rbxassetid://112111789637424",
	},
	variant_amphora = {
		mesh = "rbxassetid://108342509126939",
		size = Vector3.new(0.3725, 1.0000, 0.3725),
		texture = "rbxassetid://112431252205333",
	},
	variant_wave = {
		mesh = "rbxassetid://131957887919658",
		size = Vector3.new(1.0000, 0.7626, 0.4974),
		texture = "rbxassetid://94108938456842",
	},
	variant_night = {
		mesh = "rbxassetid://97954286378322",
		size = Vector3.new(0.9411, 1.0000, 0.5189),
		texture = "rbxassetid://136084562122528",
	},
	variant_thinker = {
		mesh = "rbxassetid://130739275858591",
		size = Vector3.new(0.8201, 1.0000, 0.8204),
		texture = "rbxassetid://80478155140788",
	},
	variant_david = {
		mesh = "rbxassetid://90968046602528",
		size = Vector3.new(0.4033, 1.0000, 0.4353),
		texture = "rbxassetid://115887892514116",
	},
	variant_lady = {
		mesh = "rbxassetid://137373003142520",
		size = Vector3.new(0.6842, 1.0000, 0.4521),
		texture = "rbxassetid://87474790677303",
	},
	variant_mona = {
		mesh = "rbxassetid://121498528425427",
		size = Vector3.new(0.6997, 1.0000, 0.3412),
		texture = "rbxassetid://92512917209049",
	},
	variant_scarab = {
		mesh = "rbxassetid://111085725360476",
		size = Vector3.new(1.0000, 0.7398, 0.9569),
		texture = "rbxassetid://71278640285157",
	},
	variant_canopic = {
		mesh = "rbxassetid://117629353112239",
		size = Vector3.new(0.4741, 1.0000, 0.4550),
		texture = "rbxassetid://130356792676945",
	},
	variant_anubis = {
		mesh = "rbxassetid://111604010197721",
		size = Vector3.new(0.5769, 0.7229, 1.0000),
		texture = "rbxassetid://113302170022517",
	},
	variant_crook = {
		mesh = "rbxassetid://90981164866384",
		size = Vector3.new(0.7572, 1.0000, 0.4036),
		texture = "rbxassetid://104600371175465",
	},
	variant_mask = {
		mesh = "rbxassetid://135306683016055",
		size = Vector3.new(0.7660, 1.0000, 0.6977),
		texture = "rbxassetid://98922842769305",
	},
	variant_pschent = {
		mesh = "rbxassetid://95855960809243",
		size = Vector3.new(0.7085, 1.0000, 0.7085),
		texture = "rbxassetid://119692228174660",
	},
	variant_eye = {
		mesh = "rbxassetid://91723267300449",
		size = Vector3.new(0.8064, 1.0000, 0.3883),
		texture = "rbxassetid://102116863231750",
	},
	variant_book = {
		mesh = "rbxassetid://76389448412782",
		size = Vector3.new(0.8209, 1.0000, 0.5769),
		texture = "rbxassetid://82399220736057",
	},
} :: { [string]: Model }

RelicModels.Canvases = {
	-- v4 : une toile par tableau (quad unité, UV 0-1) avec la peinture en TextureID.
	cadre_rect = {
		mesh = "rbxassetid://106186948154898",
		size = Vector3.new(0.5172, 0.6897, 0.0010),
		offset = Vector3.new(0.0, 0.0603, 0.0841),
	},
	cadre_ovale = {
		mesh = "rbxassetid://124335554794186",
		size = Vector3.new(0.5827, 0.7244, 0.0010),
		offset = Vector3.new(0.0, -0.0118, 0.0748),
	},
	cadre_orne = {
		mesh = "rbxassetid://102802022796148",
		size = Vector3.new(0.3613, 0.4903, 0.0010),
		offset = Vector3.new(0.0, -0.0419, 0.0677),
	},
	-- Tableaux des variantes : la peinture de leur relique de base.
	variant_mona = {
		mesh = "rbxassetid://120652899206152",
		size = Vector3.new(0.4006, 0.5955, 0.0010),
		offset = Vector3.new(-0.0131, -0.0188, -0.0170),
		image = "rbxassetid://120369807573591",
	},
} :: { [string]: Canvas }

RelicModels.Aliases = {
	special_painting = "art_starry_night", -- « Le Tableau » : celui que la Fouille Classique montre (icône et morceaux)
} :: { [string]: string }

-- Hauteur d'affichage d'une relique en studs (la plus grande dimension normalisée vaut 1 : on multiplie).
RelicModels.displayStuds = 6 -- 2026-11-10 : reliques grossies de 50 % (4 -> 6) à la demande de l utilisateur ; MuseumView.DISPLAY_HEIGHT relevé en conséquence

-- Les reliques du TAPIS sont plus grandes que celles des vitrines (2026-11-13, « grossis le tapis et les reliques ») : multiplicateur de displayStuds appliqué par ConveyorView seulement. Les vitrines gardent
-- leur taille (socles espacés de 8 studs : plus gros, les cadres se toucheraient). Settings.Conveyor.ring.height (hauteur du centre) et l'étiquette de nom suivent ce facteur.
RelicModels.beltScale = 1.35

-- Modèle d'une relique (nil = pas de modèle : on garde la gemme).
function RelicModels.get(itemId: string): Model?
	local key = RelicModels.Aliases[itemId] or itemId
	return RelicModels.Meshes[key]
end

-- Toile d'un tableau (nil si la relique n'est pas un tableau).
function RelicModels.canvasOf(itemId: string): Canvas?
	local own = RelicModels.Canvases[itemId]
	if own ~= nil then
		return own
	end
	local frame = RelicModels.Aliases[itemId]
	return if frame ~= nil then RelicModels.Canvases[frame] else nil
end

return RelicModels
