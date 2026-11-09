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
	EGY = "rbxassetid://111786410239352",
	CLA = "rbxassetid://109002814199274",
}
-- Halo doux (dégradé radial blanc) posé derrière chaque relique, teinté par la rareté : l'aura très légère qui remplace la teinte du modèle.
RelicModels.auraImage = "rbxassetid://106228008021591"
RelicModels.auraTransparency = 0.72
RelicModels.auraScale = 1.5 -- taille de l'aura par rapport à la taille d'affichage du modèle
RelicModels.canvasColor = Color3.fromRGB(242, 230, 208) -- toile sans peinture : ivoire (palette Classique)

RelicModels.Meshes = {
	egypt_scarab = {
		mesh = "rbxassetid://91728296593168",
		size = Vector3.new(1.0000, 0.4491, 0.9857),
		texture = RelicModels.Textures.EGY,
	},
	egypt_ankh = {
		mesh = "rbxassetid://139291167862077",
		size = Vector3.new(0.6393, 1.0000, 0.1872),
		texture = RelicModels.Textures.EGY,
	},
	egypt_ushabti = {
		mesh = "rbxassetid://118543111725406",
		size = Vector3.new(0.4039, 1.0000, 0.5544),
		texture = RelicModels.Textures.EGY,
	},
	egypt_djed = {
		mesh = "rbxassetid://125410150587226",
		size = Vector3.new(0.6606, 1.0000, 0.3578),
		texture = RelicModels.Textures.EGY,
	},
	egypt_palette = {
		mesh = "rbxassetid://86854097382242",
		size = Vector3.new(1.0000, 0.2191, 0.4515),
		texture = RelicModels.Textures.EGY,
	},
	egypt_oudjat = {
		mesh = "rbxassetid://122352962983396",
		size = Vector3.new(0.9447, 1.0000, 0.2335),
		texture = RelicModels.Textures.EGY,
	},
	-- v6 (2026-11-09) : CHUNKY ET ASSUMÉ (874 triangles, ombrage plat, 7 couleurs franches), tools/blender/relic_canope_v6.py. Les versions détaillées (v4 6 k, v5 18 k triangles) rendaient
	-- « moche » avec l'éclairage de la rotonde (Brightness 2 + deux Bloom) et des aplats sans nuance : la lisibilité de la silhouette prime. Model 105315799549589.
	egypt_canopic = {
		mesh = "rbxassetid://123979314666014",
		size = Vector3.new(0.5289, 1.0000, 0.5289),
		texture = "rbxassetid://130484893112331",
	},
	egypt_tyet = {
		mesh = "rbxassetid://133500840174228",
		size = Vector3.new(0.9741, 1.0000, 0.1865),
		texture = RelicModels.Textures.EGY,
	},
	egypt_sistrum = {
		mesh = "rbxassetid://112086784182580",
		size = Vector3.new(0.5313, 1.0000, 0.2104),
		texture = RelicModels.Textures.EGY,
	},
	egypt_book_dead = {
		mesh = "rbxassetid://97011126736888",
		size = Vector3.new(1.0000, 0.3711, 0.3772),
		texture = RelicModels.Textures.EGY,
	},
	egypt_rosetta = {
		mesh = "rbxassetid://103779349983787",
		size = Vector3.new(0.6226, 1.0000, 0.3208),
		texture = RelicModels.Textures.EGY,
	},
	egypt_anubis_statue = {
		mesh = "rbxassetid://131914710147267",
		size = Vector3.new(0.3914, 1.0000, 0.7468),
		texture = RelicModels.Textures.EGY,
	},
	egypt_cartouche = {
		mesh = "rbxassetid://98339691972810",
		size = Vector3.new(0.7804, 1.0000, 0.2682),
		texture = RelicModels.Textures.EGY,
	},
	egypt_was = {
		mesh = "rbxassetid://132234183397975",
		size = Vector3.new(0.3627, 1.0000, 0.2014),
		texture = RelicModels.Textures.EGY,
	},
	egypt_crook_flail = {
		mesh = "rbxassetid://83050826161712",
		size = Vector3.new(0.5045, 1.0000, 0.1366),
		texture = RelicModels.Textures.EGY,
	},
	egypt_pectoral = {
		mesh = "rbxassetid://131552532800603",
		size = Vector3.new(1.0000, 0.8340, 0.2365),
		texture = RelicModels.Textures.EGY,
	},
	egypt_mask_tut = {
		mesh = "rbxassetid://131892600889307",
		size = Vector3.new(1.0000, 0.9050, 0.5759),
		texture = RelicModels.Textures.EGY,
	},
	egypt_sarcophagus = {
		mesh = "rbxassetid://103755038361611",
		size = Vector3.new(0.7137, 0.6805, 1.0000),
		texture = RelicModels.Textures.EGY,
	},
	egypt_nefertiti = {
		mesh = "rbxassetid://112545567350069",
		size = Vector3.new(0.5574, 1.0000, 0.5533),
		texture = RelicModels.Textures.EGY,
	},
	egypt_pschent = {
		mesh = "rbxassetid://72351771525638",
		size = Vector3.new(0.5913, 1.0000, 0.6599),
		texture = RelicModels.Textures.EGY,
	},
	egypt_barque = {
		mesh = "rbxassetid://104206557367370",
		size = Vector3.new(1.0000, 0.5915, 0.4972),
		texture = RelicModels.Textures.EGY,
	},
	egypt_eye_ra = {
		mesh = "rbxassetid://100996264973961",
		size = Vector3.new(1.0000, 1.0000, 0.2083),
		texture = RelicModels.Textures.EGY,
	},
	egypt_feather_maat = {
		mesh = "rbxassetid://138355603255278",
		size = Vector3.new(0.5161, 1.0000, 0.2655),
		texture = RelicModels.Textures.EGY,
	},
	egypt_book_thoth = {
		mesh = "rbxassetid://117085059362606",
		size = Vector3.new(0.9130, 1.0000, 0.4565),
		texture = RelicModels.Textures.EGY,
	},
	art_palette = {
		mesh = "rbxassetid://132264272084687",
		size = Vector3.new(1.0000, 0.6234, 0.5014),
		texture = RelicModels.Textures.CLA,
	},
	art_easel = {
		mesh = "rbxassetid://140632667863453",
		size = Vector3.new(0.6396, 1.0000, 0.5375),
		texture = RelicModels.Textures.CLA,
	},
	art_plaster_bust = {
		mesh = "rbxassetid://84605593618367",
		size = Vector3.new(0.6561, 1.0000, 0.5249),
		texture = RelicModels.Textures.CLA,
	},
	art_greek_mask = {
		mesh = "rbxassetid://112051111108227",
		size = Vector3.new(0.7276, 1.0000, 0.4156),
		texture = RelicModels.Textures.CLA,
	},
	art_gold_brush = {
		mesh = "rbxassetid://132478656344503",
		size = Vector3.new(0.7398, 1.0000, 0.2439),
		texture = RelicModels.Textures.CLA,
	},
	art_charcoal = {
		mesh = "rbxassetid://107966646056395",
		size = Vector3.new(0.7219, 1.0000, 0.5385),
		texture = RelicModels.Textures.CLA,
	},
	art_sketchbook = {
		mesh = "rbxassetid://98673021280221",
		size = Vector3.new(0.7889, 1.0000, 0.2389),
		texture = RelicModels.Textures.CLA,
	},
	art_amphora = {
		mesh = "rbxassetid://126969751361269",
		size = Vector3.new(0.8483, 1.0000, 0.7458),
		texture = RelicModels.Textures.CLA,
	},
	art_thinker = {
		mesh = "rbxassetid://122805794003764",
		size = Vector3.new(0.7312, 1.0000, 0.6551),
		texture = RelicModels.Textures.CLA,
	},
	art_venus_milo = {
		mesh = "rbxassetid://106569387042195",
		size = Vector3.new(0.3837, 1.0000, 0.4101),
		texture = RelicModels.Textures.CLA,
	},
	art_samothrace = {
		mesh = "rbxassetid://121022706313350",
		size = Vector3.new(0.9525, 1.0000, 0.3652),
		texture = RelicModels.Textures.CLA,
	},
	art_discobolus = {
		mesh = "rbxassetid://90587298695594",
		size = Vector3.new(0.7297, 1.0000, 0.3817),
		texture = RelicModels.Textures.CLA,
	},
	art_david = {
		mesh = "rbxassetid://138748104709818",
		size = Vector3.new(0.4091, 1.0000, 0.4493),
		texture = RelicModels.Textures.CLA,
	},
	art_pieta = {
		mesh = "rbxassetid://107550830825498",
		size = Vector3.new(0.9022, 1.0000, 0.6973),
		texture = RelicModels.Textures.CLA,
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
} :: { [string]: string }

-- Hauteur d'affichage d'une relique en studs (la plus grande dimension normalisée vaut 1 : on multiplie).
RelicModels.displayStuds = 4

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
