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
	-- v4 (2026-12-20) : un maillage par relique, d'après les brouillons en Parts (tools/blender/relics4_from_parts.py).
	art_amphora = {
		mesh = "rbxassetid://104795707764514",
		size = Vector3.new(0.6117, 1.0000, 0.6024),
		texture = RelicModels.Textures.V4,
	},
	art_birth_venus = {
		mesh = "rbxassetid://97732367768307",
		size = Vector3.new(0.7746, 1.0000, 0.2723),
		texture = RelicModels.Textures.V4,
	},
	art_charcoal = {
		mesh = "rbxassetid://110354085275416",
		size = Vector3.new(0.8361, 1.0000, 0.6527),
		texture = RelicModels.Textures.V4,
	},
	art_creation_adam = {
		mesh = "rbxassetid://113071468148066",
		size = Vector3.new(0.9613, 1.0000, 0.2878),
		texture = RelicModels.Textures.V4,
	},
	art_david = {
		mesh = "rbxassetid://124119206876276",
		size = Vector3.new(0.5723, 1.0000, 0.3707),
		texture = RelicModels.Textures.V4,
	},
	art_discobolus = {
		mesh = "rbxassetid://134103552468632",
		size = Vector3.new(0.6290, 1.0000, 0.5595),
		texture = RelicModels.Textures.V4,
	},
	art_easel = {
		mesh = "rbxassetid://133766963564578",
		size = Vector3.new(0.4873, 1.0000, 0.3714),
		texture = RelicModels.Textures.V4,
	},
	art_gleaners = {
		mesh = "rbxassetid://74187639616534",
		size = Vector3.new(1.0000, 0.9272, 0.3003),
		texture = RelicModels.Textures.V4,
	},
	art_gold_brush = {
		mesh = "rbxassetid://138586962718408",
		size = Vector3.new(0.3109, 1.0000, 0.2705),
		texture = RelicModels.Textures.V4,
	},
	art_great_wave = {
		mesh = "rbxassetid://131011892062605",
		size = Vector3.new(1.0000, 0.8894, 0.2825),
		texture = RelicModels.Textures.V4,
	},
	art_greek_mask = {
		mesh = "rbxassetid://91129524727174",
		size = Vector3.new(0.5262, 1.0000, 0.2068),
		texture = RelicModels.Textures.V4,
	},
	art_impression = {
		mesh = "rbxassetid://78891484327618",
		size = Vector3.new(0.9329, 1.0000, 0.2811),
		texture = RelicModels.Textures.V4,
	},
	art_kiss = {
		mesh = "rbxassetid://111147974575771",
		size = Vector3.new(0.7360, 1.0000, 0.2452),
		texture = RelicModels.Textures.V4,
	},
	art_last_supper = {
		mesh = "rbxassetid://137180510982248",
		size = Vector3.new(1.0000, 0.8042, 0.2425),
		texture = RelicModels.Textures.V4,
	},
	art_liberty = {
		mesh = "rbxassetid://121046583967453",
		size = Vector3.new(1.0000, 0.9627, 0.3025),
		texture = RelicModels.Textures.V4,
	},
	art_medusa_raft = {
		mesh = "rbxassetid://107662612637315",
		size = Vector3.new(0.7276, 1.0000, 0.2526),
		texture = RelicModels.Textures.V4,
	},
	art_milkmaid = {
		mesh = "rbxassetid://114472898593975",
		size = Vector3.new(0.8310, 1.0000, 0.2723),
		texture = RelicModels.Textures.V4,
	},
	art_mona_lisa = {
		mesh = "rbxassetid://124336894304265",
		size = Vector3.new(0.6146, 1.0000, 0.2452),
		texture = RelicModels.Textures.V4,
	},
	art_olympia = {
		mesh = "rbxassetid://97648844887311",
		size = Vector3.new(1.0000, 0.9580, 0.3022),
		texture = RelicModels.Textures.V4,
	},
	art_palette = {
		mesh = "rbxassetid://135928186979168",
		size = Vector3.new(1.0000, 0.6790, 0.4646),
		texture = RelicModels.Textures.V4,
	},
	art_pearl_girl = {
		mesh = "rbxassetid://81754993753645",
		size = Vector3.new(0.7185, 1.0000, 0.2452),
		texture = RelicModels.Textures.V4,
	},
	art_pieta = {
		mesh = "rbxassetid://111607385998907",
		size = Vector3.new(0.4816, 1.0000, 0.3592),
		texture = RelicModels.Textures.V4,
	},
	art_plaster_bust = {
		mesh = "rbxassetid://124790736265774",
		size = Vector3.new(0.5946, 1.0000, 0.3546),
		texture = RelicModels.Textures.V4,
	},
	art_samothrace = {
		mesh = "rbxassetid://134021564830751",
		size = Vector3.new(0.4961, 1.0000, 0.3721),
		texture = RelicModels.Textures.V4,
	},
	art_scream = {
		mesh = "rbxassetid://104183063069448",
		size = Vector3.new(0.7777, 1.0000, 0.2723),
		texture = RelicModels.Textures.V4,
	},
	art_sketchbook = {
		mesh = "rbxassetid://134560102222514",
		size = Vector3.new(1.0000, 0.6125, 0.5941),
		texture = RelicModels.Textures.V4,
	},
	art_starry_night = {
		mesh = "rbxassetid://130790404426008",
		size = Vector3.new(0.9173, 1.0000, 0.2775),
		texture = RelicModels.Textures.V4,
	},
	art_sunflowers = {
		mesh = "rbxassetid://101395591142570",
		size = Vector3.new(0.7643, 1.0000, 0.2723),
		texture = RelicModels.Textures.V4,
	},
	art_thinker = {
		mesh = "rbxassetid://108203226919829",
		size = Vector3.new(0.5665, 1.0000, 0.6727),
		texture = RelicModels.Textures.V4,
	},
	art_venus_milo = {
		mesh = "rbxassetid://130259730799744",
		size = Vector3.new(0.3484, 1.0000, 0.3484),
		texture = RelicModels.Textures.V4,
	},
	art_vitruvian = {
		mesh = "rbxassetid://77130864209814",
		size = Vector3.new(0.6609, 1.0000, 0.2452),
		texture = RelicModels.Textures.V4,
	},
	art_water_lilies = {
		mesh = "rbxassetid://128427679965958",
		size = Vector3.new(1.0000, 0.6427, 0.2390),
		texture = RelicModels.Textures.V4,
	},
	egypt_ankh = {
		mesh = "rbxassetid://106129425033919",
		size = Vector3.new(0.4487, 1.0000, 0.3365),
		texture = RelicModels.Textures.V4,
	},
	egypt_anubis_statue = {
		mesh = "rbxassetid://130038681749543",
		size = Vector3.new(0.5839, 1.0000, 0.6047),
		texture = RelicModels.Textures.V4,
	},
	egypt_barque = {
		mesh = "rbxassetid://71255135625253",
		size = Vector3.new(1.0000, 0.7612, 0.3621),
		texture = RelicModels.Textures.V4,
	},
	egypt_book_dead = {
		mesh = "rbxassetid://135677760042894",
		size = Vector3.new(1.0000, 0.9626, 0.4421),
		texture = RelicModels.Textures.V4,
	},
	egypt_book_thoth = {
		mesh = "rbxassetid://115431507605982",
		size = Vector3.new(0.8058, 1.0000, 0.5065),
		texture = RelicModels.Textures.V4,
	},
	egypt_canopic = {
		mesh = "rbxassetid://122833262851828",
		size = Vector3.new(0.4830, 1.0000, 0.3945),
		texture = RelicModels.Textures.V4,
	},
	egypt_cartouche = {
		mesh = "rbxassetid://109520917761150",
		size = Vector3.new(0.4914, 1.0000, 0.3822),
		texture = RelicModels.Textures.V4,
	},
	egypt_crook_flail = {
		mesh = "rbxassetid://95243786006721",
		size = Vector3.new(0.4315, 1.0000, 0.3356),
		texture = RelicModels.Textures.V4,
	},
	egypt_djed = {
		mesh = "rbxassetid://82215754459764",
		size = Vector3.new(0.4160, 1.0000, 0.3236),
		texture = RelicModels.Textures.V4,
	},
	egypt_eye_ra = {
		mesh = "rbxassetid://83104194309770",
		size = Vector3.new(0.8664, 1.0000, 0.3791),
		texture = RelicModels.Textures.V4,
	},
	egypt_feather_maat = {
		mesh = "rbxassetid://102312581202918",
		size = Vector3.new(0.4026, 1.0000, 0.3131),
		texture = RelicModels.Textures.V4,
	},
	egypt_mask_tut = {
		mesh = "rbxassetid://125159835044335",
		size = Vector3.new(0.6450, 1.0000, 0.3326),
		texture = RelicModels.Textures.V4,
	},
	egypt_nefertiti = {
		mesh = "rbxassetid://76205192125311",
		size = Vector3.new(0.4986, 1.0000, 0.3660),
		texture = RelicModels.Textures.V4,
	},
	egypt_oudjat = {
		mesh = "rbxassetid://135689823845939",
		size = Vector3.new(0.8548, 1.0000, 0.3860),
		texture = RelicModels.Textures.V4,
	},
	egypt_palette = {
		mesh = "rbxassetid://83142821138667",
		size = Vector3.new(0.5860, 1.0000, 0.3970),
		texture = RelicModels.Textures.V4,
	},
	egypt_pectoral = {
		mesh = "rbxassetid://122725874465950",
		size = Vector3.new(0.6479, 1.0000, 0.3779),
		texture = RelicModels.Textures.V4,
	},
	egypt_pschent = {
		mesh = "rbxassetid://139392705811825",
		size = Vector3.new(0.5202, 1.0000, 0.5404),
		texture = RelicModels.Textures.V4,
	},
	egypt_rosetta = {
		mesh = "rbxassetid://109020008122373",
		size = Vector3.new(0.5847, 1.0000, 0.3837),
		texture = RelicModels.Textures.V4,
	},
	egypt_sarcophagus = {
		mesh = "rbxassetid://120110278045922",
		size = Vector3.new(0.4496, 1.0000, 0.3083),
		texture = RelicModels.Textures.V4,
	},
	-- « Le Sarcophage d'or » (relique de la Fouille d'Égypte, 2026-12-21) : même maillage, en or massif, pour le distinguer d'un coup d'œil.
	special_sarcophagus = {
		mesh = "rbxassetid://120110278045922",
		size = Vector3.new(0.4496, 1.0000, 0.3083),
		color = Color3.fromRGB(242, 190, 58),
	},
	egypt_scarab = {
		mesh = "rbxassetid://121640083073659",
		size = Vector3.new(0.7612, 1.0000, 0.6358),
		texture = RelicModels.Textures.V4,
	},
	egypt_sistrum = {
		mesh = "rbxassetid://131949744207134",
		size = Vector3.new(0.4337, 1.0000, 0.3373),
		texture = RelicModels.Textures.V4,
	},
	egypt_tyet = {
		mesh = "rbxassetid://74871041080802",
		size = Vector3.new(0.4624, 1.0000, 0.3411),
		texture = RelicModels.Textures.V4,
	},
	egypt_ushabti = {
		mesh = "rbxassetid://105055485695289",
		size = Vector3.new(0.4874, 1.0000, 0.3791),
		texture = RelicModels.Textures.V4,
	},
	egypt_was = {
		mesh = "rbxassetid://104253137196911",
		size = Vector3.new(0.3976, 1.0000, 0.3093),
		texture = RelicModels.Textures.V4,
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
		mesh = "rbxassetid://71182274210578",
		size = Vector3.new(0.9429, 1.0000, 0.9314),
		texture = RelicModels.Textures.V4,
	},
	secret_key = {
		mesh = "rbxassetid://132296461678953",
		size = Vector3.new(0.5202, 1.0000, 0.1330),
		texture = RelicModels.Textures.V4,
	},
	secret_mouse = {
		mesh = "rbxassetid://100548162288239",
		size = Vector3.new(0.4424, 0.5061, 1.0000),
		texture = RelicModels.Textures.V4,
	},
	secret_owl = {
		mesh = "rbxassetid://75467745934974",
		size = Vector3.new(0.5791, 1.0000, 0.5435),
		texture = RelicModels.Textures.V4,
	},
	secret_seed = {
		mesh = "rbxassetid://92157650493259",
		size = Vector3.new(0.5805, 1.0000, 0.5697),
		texture = RelicModels.Textures.V4,
	},
	secret_sphinx = {
		mesh = "rbxassetid://116211084320715",
		size = Vector3.new(0.5652, 0.8587, 1.0000),
		texture = RelicModels.Textures.V4,
	},
	-- Variantes secrètes (2026-12-22, tools/blender/relics6_variants.py) : palette v4, asset Model 97487906936476
	variant_brush = {
		mesh = "rbxassetid://135966417620561",
		size = Vector3.new(0.4005, 1.0000, 0.3279),
		texture = RelicModels.Textures.V4,
	},
	variant_amphora = {
		mesh = "rbxassetid://136855213134458",
		size = Vector3.new(0.4090, 1.0000, 0.4027),
		texture = RelicModels.Textures.V4,
	},
	variant_wave = {
		mesh = "rbxassetid://77699265104308",
		size = Vector3.new(1.0000, 0.8802, 0.5592),
		texture = RelicModels.Textures.V4,
	},
	variant_night = {
		mesh = "rbxassetid://72919048977311",
		size = Vector3.new(0.9173, 1.0000, 0.5496),
		texture = RelicModels.Textures.V4,
	},
	variant_thinker = {
		mesh = "rbxassetid://131401143082370",
		size = Vector3.new(0.5986, 1.0000, 0.7199),
		texture = RelicModels.Textures.V4,
	},
	variant_david = {
		mesh = "rbxassetid://89618356594064",
		size = Vector3.new(0.5944, 1.0000, 0.5145),
		texture = RelicModels.Textures.V4,
	},
	variant_lady = {
		mesh = "rbxassetid://115321341150823",
		size = Vector3.new(0.6609, 1.0000, 0.4724),
		texture = RelicModels.Textures.V4,
	},
	variant_mona = {
		mesh = "rbxassetid://106436720043309",
		size = Vector3.new(0.6257, 1.0000, 0.2935),
		texture = RelicModels.Textures.V4,
	},
	variant_scarab = {
		mesh = "rbxassetid://80132898530052",
		size = Vector3.new(0.7612, 1.0000, 0.6551),
		texture = RelicModels.Textures.V4,
	},
	variant_canopic = {
		mesh = "rbxassetid://78022327060061",
		size = Vector3.new(0.4138, 1.0000, 0.3379),
		texture = RelicModels.Textures.V4,
	},
	variant_anubis = {
		mesh = "rbxassetid://121014744468392",
		size = Vector3.new(0.5870, 1.0000, 0.6892),
		texture = RelicModels.Textures.V4,
	},
	variant_crook = {
		mesh = "rbxassetid://73220387085938",
		size = Vector3.new(0.4315, 1.0000, 0.3356),
		texture = RelicModels.Textures.V4,
	},
	variant_mask = {
		mesh = "rbxassetid://117626561424522",
		size = Vector3.new(0.7609, 1.0000, 0.3549),
		texture = RelicModels.Textures.V4,
	},
	variant_pschent = {
		mesh = "rbxassetid://104969562012624",
		size = Vector3.new(0.4563, 1.0000, 0.4808),
		texture = RelicModels.Textures.V4,
	},
	variant_eye = {
		mesh = "rbxassetid://111911853249722",
		size = Vector3.new(0.7977, 1.0000, 0.3490),
		texture = RelicModels.Textures.V4,
	},
	variant_book = {
		mesh = "rbxassetid://129348296147957",
		size = Vector3.new(0.8188, 1.0000, 0.5308),
		texture = RelicModels.Textures.V4,
	},
} :: { [string]: Model }

RelicModels.Canvases = {
	-- v4 : une toile par tableau (quad unité, UV 0-1) avec la peinture en TextureID.
	art_birth_venus = {
		mesh = "rbxassetid://120652899206152",
		size = Vector3.new(0.5480, 0.6779, 0.0010),
		offset = Vector3.new(0.0000, 0.0478, -0.0503),
		image = "rbxassetid://120185906663384",
	},
	art_creation_adam = {
		mesh = "rbxassetid://120652899206152",
		size = Vector3.new(0.7099, 0.5231, 0.0010),
		offset = Vector3.new(0.0000, -0.0098, -0.0486),
		image = "rbxassetid://100911200933086",
	},
	art_gleaners = {
		mesh = "rbxassetid://120652899206152",
		size = Vector3.new(0.7385, 0.5585, 0.0010),
		offset = Vector3.new(0.0000, 0.0537, -0.0510),
		image = "rbxassetid://96025334319125",
	},
	art_great_wave = {
		mesh = "rbxassetid://120652899206152",
		size = Vector3.new(0.7814, 0.5291, 0.0010),
		offset = Vector3.new(0.0000, 0.0708, -0.0678),
		image = "rbxassetid://115434164377117",
	},
	art_impression = {
		mesh = "rbxassetid://120652899206152",
		size = Vector3.new(0.6889, 0.5368, 0.0010),
		offset = Vector3.new(0.0000, -0.0093, -0.0481),
		image = "rbxassetid://107335686763607",
	},
	art_kiss = {
		mesh = "rbxassetid://120652899206152",
		size = Vector3.new(0.5319, 0.6105, 0.0010),
		offset = Vector3.new(0.0000, -0.0067, -0.0453),
		image = "rbxassetid://108402718230487",
	},
	art_last_supper = {
		mesh = "rbxassetid://120652899206152",
		size = Vector3.new(0.7856, 0.3982, 0.0010),
		offset = Vector3.new(0.0000, -0.0087, -0.0400),
		image = "rbxassetid://94777820615043",
	},
	art_liberty = {
		mesh = "rbxassetid://120652899206152",
		size = Vector3.new(0.7385, 0.5934, 0.0010),
		offset = Vector3.new(0.0000, 0.0539, -0.0521),
		image = "rbxassetid://71425208824452",
	},
	art_medusa_raft = {
		mesh = "rbxassetid://120652899206152",
		size = Vector3.new(0.5442, 0.6944, 0.0010),
		offset = Vector3.new(0.0000, 0.0611, -0.0647),
		image = "rbxassetid://102926311175103",
	},
	art_milkmaid = {
		mesh = "rbxassetid://120652899206152",
		size = Vector3.new(0.6046, 0.6779, 0.0010),
		offset = Vector3.new(0.0000, 0.0478, -0.0503),
		image = "rbxassetid://96196866646284",
	},
	art_mona_lisa = {
		mesh = "rbxassetid://120652899206152",
		size = Vector3.new(0.4107, 0.6105, 0.0010),
		offset = Vector3.new(0.0000, -0.0067, -0.0453),
		image = "rbxassetid://120369807573591",
	},
	art_olympia = {
		mesh = "rbxassetid://120652899206152",
		size = Vector3.new(0.7385, 0.5888, 0.0010),
		offset = Vector3.new(0.0000, 0.0539, -0.0520),
		image = "rbxassetid://78219437480485",
	},
	art_pearl_girl = {
		mesh = "rbxassetid://120652899206152",
		size = Vector3.new(0.5144, 0.6105, 0.0010),
		offset = Vector3.new(0.0000, -0.0067, -0.0453),
		image = "rbxassetid://106430645278638",
	},
	art_scream = {
		mesh = "rbxassetid://120652899206152",
		size = Vector3.new(0.5513, 0.6779, 0.0010),
		offset = Vector3.new(0.0000, 0.0478, -0.0503),
		image = "rbxassetid://91786232723717",
	},
	art_starry_night = {
		mesh = "rbxassetid://120652899206152",
		size = Vector3.new(0.6774, 0.5443, 0.0010),
		offset = Vector3.new(0.0000, -0.0090, -0.0478),
		image = "rbxassetid://125654740246342",
	},
	art_sunflowers = {
		mesh = "rbxassetid://120652899206152",
		size = Vector3.new(0.5379, 0.6779, 0.0010),
		offset = Vector3.new(0.0000, 0.0478, -0.0503),
		image = "rbxassetid://74365259040298",
	},
	art_vitruvian = {
		mesh = "rbxassetid://120652899206152",
		size = Vector3.new(0.4568, 0.6105, 0.0010),
		offset = Vector3.new(0.0000, -0.0067, -0.0453),
		image = "rbxassetid://134747823219246",
	},
	art_water_lilies = {
		mesh = "rbxassetid://120652899206152",
		size = Vector3.new(0.7856, 0.3420, 0.0010),
		offset = Vector3.new(0.0000, 0.0432, -0.0382),
		image = "rbxassetid://102369470095684",
	},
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
	variant_wave = {
		mesh = "rbxassetid://120652899206152",
		size = Vector3.new(0.7733, 0.5236, 0.0010),
		offset = Vector3.new(0.0052, 0.0700, 0.0728),
		image = "rbxassetid://115434164377117",
	},
	variant_night = {
		mesh = "rbxassetid://120652899206152",
		size = Vector3.new(0.6774, 0.5443, 0.0010),
		offset = Vector3.new(0.0000, -0.0090, 0.0883),
		image = "rbxassetid://125654740246342",
	},
	variant_lady = {
		mesh = "rbxassetid://120652899206152",
		size = Vector3.new(0.4568, 0.6105, 0.0010),
		offset = Vector3.new(0.0000, -0.0067, 0.0683),
		image = "rbxassetid://134747823219246",
	},
	variant_mona = {
		mesh = "rbxassetid://120652899206152",
		size = Vector3.new(0.4006, 0.5955, 0.0010),
		offset = Vector3.new(-0.0131, -0.0188, -0.0170),
		image = "rbxassetid://120369807573591",
	},
} :: { [string]: Canvas }

RelicModels.Aliases = {
	special_painting = "cadre_orne", -- « Le Tableau » : le grand cadre orné de la Fouille Classique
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
