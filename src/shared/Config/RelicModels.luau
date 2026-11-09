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
	EGY = "rbxassetid://114835642001781",
	CLA = "rbxassetid://109002814199274",
}
-- Halo doux (dégradé radial blanc) posé derrière chaque relique, teinté par la rareté : l'aura très légère qui remplace la teinte du modèle.
RelicModels.auraImage = "rbxassetid://106228008021591"
RelicModels.auraTransparency = 0.72
RelicModels.auraScale = 1.5 -- taille de l'aura par rapport à la taille d'affichage du modèle
RelicModels.canvasColor = Color3.fromRGB(242, 230, 208) -- toile sans peinture : ivoire (palette Classique)

RelicModels.Meshes = {
	egypt_scarab = {
		mesh = "rbxassetid://117581704592011",
		size = Vector3.new(0.8168, 0.3555, 1.0000),
		texture = RelicModels.Textures.EGY,
	},
	egypt_ankh = {
		mesh = "rbxassetid://105649804556838",
		size = Vector3.new(0.6549, 1.0000, 0.1949),
		texture = RelicModels.Textures.EGY,
	},
	egypt_ushabti = {
		mesh = "rbxassetid://92006525296405",
		size = Vector3.new(0.4401, 1.0000, 0.4348),
		texture = RelicModels.Textures.EGY,
	},
	egypt_djed = {
		mesh = "rbxassetid://103397320951065",
		size = Vector3.new(0.5231, 1.0000, 0.3692),
		texture = RelicModels.Textures.EGY,
	},
	egypt_palette = {
		mesh = "rbxassetid://97232985320372",
		size = Vector3.new(1.0000, 0.1491, 0.3947),
		texture = RelicModels.Textures.EGY,
	},
	egypt_oudjat = {
		mesh = "rbxassetid://87180758188554",
		size = Vector3.new(0.8621, 1.0000, 0.2638),
		texture = RelicModels.Textures.EGY,
	},
	-- Aile ÉGYPTE v3 (2026-11-09) : les 24 reliques refaites « CHUNKY ET ASSUMÉ » (tools/blender/relics3_egy.py + relic_kit3.py : ombrage plat, 14 couleurs franches, 112 à 874 triangles). Les versions
	-- détaillées (canope v4 6 k, v5 18 k triangles) rendaient « moche » avec l'éclairage de la rotonde (Brightness 2 + deux Bloom) : la lisibilité de la silhouette prime. Model 77720001322864.
	egypt_canopic = {
		mesh = "rbxassetid://73154133789321",
		size = Vector3.new(0.5289, 1.0000, 0.5289),
		texture = RelicModels.Textures.EGY,
	},
	egypt_tyet = {
		mesh = "rbxassetid://102875775308038",
		size = Vector3.new(0.7081, 1.0000, 0.1894),
		texture = RelicModels.Textures.EGY,
	},
	egypt_sistrum = {
		mesh = "rbxassetid://106734550389556",
		size = Vector3.new(0.5107, 1.0000, 0.1577),
		texture = RelicModels.Textures.EGY,
	},
	egypt_book_dead = {
		mesh = "rbxassetid://132948667880397",
		size = Vector3.new(1.0000, 0.8491, 0.3396),
		texture = RelicModels.Textures.EGY,
	},
	egypt_rosetta = {
		mesh = "rbxassetid://97369287386304",
		size = Vector3.new(0.7143, 1.0000, 0.3571),
		texture = RelicModels.Textures.EGY,
	},
	egypt_anubis_statue = {
		mesh = "rbxassetid://128451699102276",
		size = Vector3.new(0.4722, 0.8472, 1.0000),
		texture = RelicModels.Textures.EGY,
	},
	egypt_cartouche = {
		mesh = "rbxassetid://111584892821334",
		size = Vector3.new(0.6792, 1.0000, 0.2264),
		texture = RelicModels.Textures.EGY,
	},
	egypt_was = {
		mesh = "rbxassetid://73945540440912",
		size = Vector3.new(0.1660, 1.0000, 0.3852),
		texture = RelicModels.Textures.EGY,
	},
	egypt_crook_flail = {
		mesh = "rbxassetid://108216977290348",
		size = Vector3.new(0.6024, 1.0000, 0.1930),
		texture = RelicModels.Textures.EGY,
	},
	egypt_pectoral = {
		mesh = "rbxassetid://74504539693739",
		size = Vector3.new(1.0000, 0.7667, 0.2672),
		texture = RelicModels.Textures.EGY,
	},
	egypt_mask_tut = {
		mesh = "rbxassetid://90445494147138",
		size = Vector3.new(0.9683, 1.0000, 0.9683),
		texture = RelicModels.Textures.EGY,
	},
	egypt_sarcophagus = {
		mesh = "rbxassetid://125598784509304",
		size = Vector3.new(0.4561, 1.0000, 0.3854),
		texture = RelicModels.Textures.EGY,
	},
	egypt_nefertiti = {
		mesh = "rbxassetid://140564598742225",
		size = Vector3.new(0.6111, 1.0000, 0.6111),
		texture = RelicModels.Textures.EGY,
	},
	egypt_pschent = {
		mesh = "rbxassetid://93368774698668",
		size = Vector3.new(0.6296, 1.0000, 0.6296),
		texture = RelicModels.Textures.EGY,
	},
	egypt_barque = {
		mesh = "rbxassetid://139216083123185",
		size = Vector3.new(1.0000, 0.5549, 0.5055),
		texture = RelicModels.Textures.EGY,
	},
	egypt_eye_ra = {
		mesh = "rbxassetid://136634057847061",
		size = Vector3.new(0.7436, 1.0000, 0.2154),
		texture = RelicModels.Textures.EGY,
	},
	egypt_feather_maat = {
		mesh = "rbxassetid://114865431966438",
		size = Vector3.new(0.3846, 1.0000, 0.3846),
		texture = RelicModels.Textures.EGY,
	},
	egypt_book_thoth = {
		mesh = "rbxassetid://91092664110308",
		size = Vector3.new(0.7328, 1.0000, 0.4483),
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
