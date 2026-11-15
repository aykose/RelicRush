--!strict

-- Modèles 3D des reliques, VERSION 2 (STYLE_GUIDE.md, modélisés dans Blender : tools/blender/relics_egy.py et relics_cla.py). DONNÉES seulement. Deux fichiers FBX combinés ont été téléversés comme
-- Models Roblox : Égypte 111952237735045, Classique 71392421040074. `mesh` = MeshId de la pièce, `size` = taille d'origine (la plus grande dimension vaut 1), `texture` = atlas de palette du
-- monde (les couleurs sont dans la texture : aucune teinte). Le client fabrique la pièce avec AssetService:CreateMeshPartAsync (voir ModelView) : sans modèle ou si le chargement échoue,
-- la gemme reste. Ajouter un modèle = ajouter une ligne ici.
-- `Aliases` : les 18 tableaux de l'Aile Classique partagent trois cadres ; `Canvases` : la toile plane de chaque cadre (la peinture 2D s'y posera en texture), décalée du centre du cadre.

export type Model = {
	mesh: string,
	size: Vector3,
	texture: string?, -- atlas de palette du monde : si présent, le modèle n'est PAS teinté
}

export type Canvas = {
	mesh: string,
	size: Vector3,
	offset: Vector3, -- décalage du centre de la toile par rapport au centre du cadre (unités du modèle, axes Roblox)
}

local RelicModels = {}

-- Atlas de palette de chaque monde (assets/<MONDE>/palette_<MONDE>.png), à poser en TextureID des modèles.
RelicModels.Textures = {
	CLA3 = "rbxassetid://109147401021863", -- palette v3 (2026-11-09) des 14 objets classiques « chunky » (tools/blender/relics3_cla.py) ; CLA (ci-dessous) reste l'atlas des cadres de tableaux
	EGY = "rbxassetid://99541292392943",
	CLA = "rbxassetid://109002814199274",
	CLA_DIG = "rbxassetid://120495450099021", -- palette Classique importée avec les modèles de la Fouille Classique (tools/blender/monsters_cla.py et decor_cla.py)
}
-- Halo doux (dégradé radial blanc) posé derrière chaque relique, teinté par la rareté : l'aura très légère qui remplace la teinte du modèle.
RelicModels.auraImage = "rbxassetid://106228008021591"
RelicModels.auraTransparency = 0.72
RelicModels.auraScale = 1.5 -- taille de l'aura par rapport à la taille d'affichage du modèle
RelicModels.canvasColor = Color3.fromRGB(242, 230, 208) -- toile sans peinture : ivoire (palette Classique)

RelicModels.Meshes = {
	egypt_scarab = {
		mesh = "rbxassetid://83430063346511",
		size = Vector3.new(0.8168, 0.3555, 1.0000),
		texture = RelicModels.Textures.EGY,
	},
	egypt_ankh = {
		mesh = "rbxassetid://128441191959253",
		size = Vector3.new(0.6549, 1.0000, 0.1949),
		texture = RelicModels.Textures.EGY,
	},
	egypt_ushabti = {
		mesh = "rbxassetid://134956140968460",
		size = Vector3.new(0.4401, 1.0000, 0.4348),
		texture = RelicModels.Textures.EGY,
	},
	egypt_djed = {
		mesh = "rbxassetid://123788048128012",
		size = Vector3.new(0.5231, 1.0000, 0.3692),
		texture = RelicModels.Textures.EGY,
	},
	egypt_palette = {
		mesh = "rbxassetid://111563603389722",
		size = Vector3.new(1.0000, 0.1491, 0.3947),
		texture = RelicModels.Textures.EGY,
	},
	egypt_oudjat = {
		mesh = "rbxassetid://133110075372708",
		size = Vector3.new(0.8621, 1.0000, 0.2638),
		texture = RelicModels.Textures.EGY,
	},
	-- Aile ÉGYPTE v3 (2026-11-09) : les 24 reliques refaites « CHUNKY ET ASSUMÉ » (tools/blender/relics3_egy.py + relic_kit3.py : ombrage plat, 14 couleurs franches, 112 à 874 triangles). Les versions
	-- détaillées (canope v4 6 k, v5 18 k triangles) rendaient « moche » avec l'éclairage de la rotonde (Brightness 2 + deux Bloom) : la lisibilité de la silhouette prime. Model 77720001322864.
	egypt_canopic = {
		mesh = "rbxassetid://118671817601109",
		size = Vector3.new(0.5289, 1.0000, 0.5289),
		texture = RelicModels.Textures.EGY,
	},
	egypt_tyet = {
		mesh = "rbxassetid://76498547538067",
		size = Vector3.new(0.7081, 1.0000, 0.1894),
		texture = RelicModels.Textures.EGY,
	},
	egypt_sistrum = {
		mesh = "rbxassetid://75830952013261",
		size = Vector3.new(0.5107, 1.0000, 0.1577),
		texture = RelicModels.Textures.EGY,
	},
	egypt_book_dead = {
		mesh = "rbxassetid://84386837725462",
		size = Vector3.new(1.0000, 0.8491, 0.3396),
		texture = RelicModels.Textures.EGY,
	},
	egypt_rosetta = {
		mesh = "rbxassetid://94054363093548",
		size = Vector3.new(0.7143, 1.0000, 0.3571),
		texture = RelicModels.Textures.EGY,
	},
	egypt_anubis_statue = {
		mesh = "rbxassetid://89587110805910",
		size = Vector3.new(0.4722, 0.8472, 1.0000),
		texture = RelicModels.Textures.EGY,
	},
	egypt_cartouche = {
		mesh = "rbxassetid://132756100183666",
		size = Vector3.new(0.6792, 1.0000, 0.2264),
		texture = RelicModels.Textures.EGY,
	},
	egypt_was = {
		mesh = "rbxassetid://95975756820926",
		size = Vector3.new(0.1660, 1.0000, 0.3852),
		texture = RelicModels.Textures.EGY,
	},
	egypt_crook_flail = {
		mesh = "rbxassetid://87995395532155",
		size = Vector3.new(0.6024, 1.0000, 0.1930),
		texture = RelicModels.Textures.EGY,
	},
	egypt_pectoral = {
		mesh = "rbxassetid://85353243597450",
		size = Vector3.new(1.0000, 0.7667, 0.2672),
		texture = RelicModels.Textures.EGY,
	},
	egypt_mask_tut = {
		mesh = "rbxassetid://72690728428189",
		size = Vector3.new(0.9683, 1.0000, 0.9683),
		texture = RelicModels.Textures.EGY,
	},
	egypt_sarcophagus = {
		mesh = "rbxassetid://98156052137341",
		size = Vector3.new(0.4561, 1.0000, 0.3854),
		texture = RelicModels.Textures.EGY,
	},
	egypt_nefertiti = {
		mesh = "rbxassetid://100841561845719",
		size = Vector3.new(0.6111, 1.0000, 0.6111),
		texture = RelicModels.Textures.EGY,
	},
	egypt_pschent = {
		mesh = "rbxassetid://133882053091144",
		size = Vector3.new(0.6296, 1.0000, 0.6296),
		texture = RelicModels.Textures.EGY,
	},
	egypt_barque = {
		mesh = "rbxassetid://128655437328623",
		size = Vector3.new(1.0000, 0.5549, 0.5055),
		texture = RelicModels.Textures.EGY,
	},
	egypt_eye_ra = {
		mesh = "rbxassetid://103017220805575",
		size = Vector3.new(0.7436, 1.0000, 0.2154),
		texture = RelicModels.Textures.EGY,
	},
	egypt_feather_maat = {
		mesh = "rbxassetid://134299675846602",
		size = Vector3.new(0.3846, 1.0000, 0.3846),
		texture = RelicModels.Textures.EGY,
	},
	egypt_book_thoth = {
		mesh = "rbxassetid://127363846250632",
		size = Vector3.new(0.7328, 1.0000, 0.4483),
		texture = RelicModels.Textures.EGY,
	},
	art_palette = {
		mesh = "rbxassetid://85896149800183",
		size = Vector3.new(1.0000, 0.4109, 0.3291),
		texture = RelicModels.Textures.CLA3,
	},
	art_easel = {
		mesh = "rbxassetid://110851198279121",
		size = Vector3.new(0.7576, 1.0000, 0.5455),
		texture = RelicModels.Textures.CLA3,
	},
	art_plaster_bust = {
		mesh = "rbxassetid://85066637455044",
		size = Vector3.new(0.6752, 1.0000, 0.6752),
		texture = RelicModels.Textures.CLA3,
	},
	art_greek_mask = {
		mesh = "rbxassetid://108808518267207",
		size = Vector3.new(0.6216, 1.0000, 0.3243),
		texture = RelicModels.Textures.CLA3,
	},
	art_gold_brush = {
		mesh = "rbxassetid://134093952056949",
		size = Vector3.new(0.2857, 1.0000, 0.2857),
		texture = RelicModels.Textures.CLA3,
	},
	art_charcoal = {
		mesh = "rbxassetid://105963438579024",
		size = Vector3.new(0.7455, 1.0000, 0.4815),
		texture = RelicModels.Textures.CLA3,
	},
	art_sketchbook = {
		mesh = "rbxassetid://138380545090669",
		size = Vector3.new(0.6623, 1.0000, 0.3642),
		texture = RelicModels.Textures.CLA3,
	},
	art_amphora = {
		mesh = "rbxassetid://136778592016625",
		size = Vector3.new(0.5731, 1.0000, 0.5030),
		texture = RelicModels.Textures.CLA3,
	},
	art_thinker = {
		mesh = "rbxassetid://132876814962250",
		size = Vector3.new(0.7931, 1.0000, 0.7716),
		texture = RelicModels.Textures.CLA3,
	},
	art_venus_milo = {
		mesh = "rbxassetid://134400397566587",
		size = Vector3.new(0.4124, 1.0000, 0.3505),
		texture = RelicModels.Textures.CLA3,
	},
	art_samothrace = {
		mesh = "rbxassetid://122463562487489",
		size = Vector3.new(0.7843, 1.0000, 0.4902),
		texture = RelicModels.Textures.CLA3,
	},
	art_discobolus = {
		mesh = "rbxassetid://139048936870366",
		size = Vector3.new(0.5757, 1.0000, 0.5195),
		texture = RelicModels.Textures.CLA3,
	},
	art_david = {
		mesh = "rbxassetid://129347157030012",
		size = Vector3.new(0.3914, 1.0000, 0.3523),
		texture = RelicModels.Textures.CLA3,
	},
	art_pieta = {
		mesh = "rbxassetid://130958329435447",
		size = Vector3.new(0.6190, 1.0000, 0.7738),
		texture = RelicModels.Textures.CLA3,
	},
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
} :: { [string]: Model }

RelicModels.Canvases = {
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
} :: { [string]: Canvas }

RelicModels.Aliases = {
	art_milkmaid = "cadre_rect",
	art_sunflowers = "cadre_rect",
	art_scream = "cadre_rect",
	art_gleaners = "cadre_rect",
	art_olympia = "cadre_rect",
	art_great_wave = "cadre_rect",
	art_birth_venus = "cadre_orne",
	art_liberty = "cadre_rect",
	art_water_lilies = "cadre_rect",
	art_medusa_raft = "cadre_rect",
	art_pearl_girl = "cadre_ovale",
	art_kiss = "cadre_rect",
	art_starry_night = "cadre_rect",
	art_impression = "cadre_rect",
	art_creation_adam = "cadre_orne",
	art_last_supper = "cadre_orne",
	art_vitruvian = "cadre_orne",
	art_mona_lisa = "cadre_ovale",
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
	local frame = RelicModels.Aliases[itemId]
	return if frame ~= nil then RelicModels.Canvases[frame] else nil
end

return RelicModels
