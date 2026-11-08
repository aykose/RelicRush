--!strict

-- Modèles 3D des reliques : DONNÉES seulement. Générés depuis Blender (tools/blender/relics_batch1.py et relics_batch2.py, un seul FBX « relics_all » téléversé comme Model Roblox
-- 101721166603000). `mesh` = MeshId de chaque pièce, `size` = sa taille d'origine (la plus grande dimension vaut 1). Le client fabrique la pièce avec AssetService:CreateMeshPartAsync
-- (voir ModelView) puis la met à l'échelle : une relique sans modèle (ou si le chargement échoue) garde sa gemme, rien ne casse. Ajouter un modèle = ajouter une ligne ici.
-- `Aliases` : plusieurs reliques peuvent partager un modèle (les 18 tableaux de l'Aile Classique utilisent le tableau commun ; l'image se posera plus tard en texture).

export type Model = {
	mesh: string,
	size: Vector3,
	texture: string?, -- atlas de palette du monde (STYLE_GUIDE) : si présent, le modèle n'est PAS teinté (les couleurs du monde sont dans la texture)
}

local RelicModels = {}

-- Atlas de palette de chaque monde (assets/<MONDE>/palette_<MONDE>.png), à poser en TextureID des modèles v2.
RelicModels.Textures = {
	EGY = "rbxassetid://111786410239352",
	CLA = "rbxassetid://109002814199274",
}
-- Halo doux (dégradé radial blanc) posé derrière chaque relique, teinté par la rareté : l'aura très légère qui remplace la teinte du modèle.
RelicModels.auraImage = "rbxassetid://106228008021591"
RelicModels.auraTransparency = 0.72
RelicModels.auraScale = 1.5 -- taille de l'aura par rapport à la taille d'affichage du modèle

RelicModels.Meshes = {
	art_amphora = { mesh = "rbxassetid://90727064662938", size = Vector3.new(0.8584, 1.0, 0.7878) },
	art_charcoal = { mesh = "rbxassetid://129076871429442", size = Vector3.new(0.6395, 1.0, 0.6395) },
	art_david = { mesh = "rbxassetid://139610045506116", size = Vector3.new(0.4541, 1.0, 0.4541) },
	art_discobolus = { mesh = "rbxassetid://79832389011947", size = Vector3.new(0.7045, 1.0, 0.4007) },
	art_easel = { mesh = "rbxassetid://78000274765276", size = Vector3.new(0.6376, 1.0, 0.4765) },
	art_gold_brush = { mesh = "rbxassetid://88074904211545", size = Vector3.new(0.4202, 1.0, 0.4202) },
	art_greek_mask = { mesh = "rbxassetid://134426441886763", size = Vector3.new(0.7143, 1.0, 0.6071) },
	art_painting_generic = { mesh = "rbxassetid://126737149150006", size = Vector3.new(0.7902, 1.0, 0.3554) },
	art_palette = { mesh = "rbxassetid://90747547940343", size = Vector3.new(0.8793, 1.0, 0.2679) },
	art_pieta = { mesh = "rbxassetid://77669963295979", size = Vector3.new(0.9007, 1.0, 0.7342) },
	art_plaster_bust = { mesh = "rbxassetid://117678059211989", size = Vector3.new(0.8169, 1.0, 0.8169) },
	art_samothrace = { mesh = "rbxassetid://77154331704732", size = Vector3.new(1.0, 0.9298, 0.3316) },
	art_sketchbook = { mesh = "rbxassetid://106855047850050", size = Vector3.new(1.0, 0.8434, 0.8997) },
	art_thinker = { mesh = "rbxassetid://129063058106807", size = Vector3.new(0.6881, 1.0, 0.6078) },
	art_venus_milo = { mesh = "rbxassetid://131352844331819", size = Vector3.new(0.5023, 1.0, 0.4855) },
	egypt_ankh = { mesh = "rbxassetid://78799761212713", size = Vector3.new(0.5599, 1.0, 0.5743) },
	egypt_anubis_statue = { mesh = "rbxassetid://101571678165898", size = Vector3.new(0.4841, 1.0, 0.5034) },
	egypt_barque = { mesh = "rbxassetid://72029221393682", size = Vector3.new(1.0, 0.6395, 0.4602) },
	egypt_book_dead = { mesh = "rbxassetid://92571952486210", size = Vector3.new(1.0, 0.758, 0.2357) },
	egypt_book_thoth = { mesh = "rbxassetid://81933028993055", size = Vector3.new(1.0, 0.75, 0.3514) },
	egypt_canopic = { mesh = "rbxassetid://101743637004345", size = Vector3.new(0.6, 1.0, 0.6) },
	egypt_cartouche = { mesh = "rbxassetid://109736613663251", size = Vector3.new(0.4274, 1.0, 0.2564) },
	egypt_crook_flail = { mesh = "rbxassetid://140572928553683", size = Vector3.new(0.6865, 1.0, 0.7042) },
	egypt_djed = { mesh = "rbxassetid://103174672215791", size = Vector3.new(0.56, 1.0, 0.3) },
	egypt_eye_ra = { mesh = "rbxassetid://79899357221606", size = Vector3.new(0.9524, 1.0, 0.7619) },
	egypt_feather_maat = { mesh = "rbxassetid://113247682972215", size = Vector3.new(0.6349, 1.0, 0.5811) },
	egypt_mask_tut = { mesh = "rbxassetid://76197251737036", size = Vector3.new(0.7919, 1.0, 0.6497) },
	egypt_nefertiti = { mesh = "rbxassetid://92250417616503", size = Vector3.new(0.5505, 1.0, 0.5505) },
	egypt_oudjat = { mesh = "rbxassetid://121185657387640", size = Vector3.new(0.9947, 1.0, 0.2492) },
	egypt_pectoral = { mesh = "rbxassetid://81514771642766", size = Vector3.new(1.0, 0.7749, 0.1777) },
	egypt_pschent = { mesh = "rbxassetid://127640893696769", size = Vector3.new(0.7577, 1.0, 0.7771) },
	egypt_rosetta = { mesh = "rbxassetid://138635769837392", size = Vector3.new(0.6901, 1.0, 0.3339) },
	egypt_sarcophagus = { mesh = "rbxassetid://127614279605790", size = Vector3.new(0.5025, 0.5829, 1.0) },
	egypt_scarab = { mesh = "rbxassetid://127672258382518", size = Vector3.new(0.9749, 0.4, 1.0) },
	egypt_sistrum = { mesh = "rbxassetid://113726582018258", size = Vector3.new(0.5166, 1.0, 0.4717) },
	egypt_tyet = { mesh = "rbxassetid://121001816456863", size = Vector3.new(0.7009, 1.0, 0.6616) },
	egypt_ushabti = { mesh = "rbxassetid://96616713643863", size = Vector3.new(0.4293, 1.0, 0.439) },
	egypt_was = { mesh = "rbxassetid://97154546641459", size = Vector3.new(0.4974, 1.0, 0.5102) },
} :: { [string]: Model }

RelicModels.Aliases = {
	art_milkmaid = "art_painting_generic",
	art_sunflowers = "art_painting_generic",
	art_scream = "art_painting_generic",
	art_gleaners = "art_painting_generic",
	art_olympia = "art_painting_generic",
	art_great_wave = "art_painting_generic",
	art_birth_venus = "art_painting_generic",
	art_liberty = "art_painting_generic",
	art_water_lilies = "art_painting_generic",
	art_medusa_raft = "art_painting_generic",
	art_pearl_girl = "art_painting_generic",
	art_kiss = "art_painting_generic",
	art_starry_night = "art_painting_generic",
	art_impression = "art_painting_generic",
	art_creation_adam = "art_painting_generic",
	art_last_supper = "art_painting_generic",
	art_vitruvian = "art_painting_generic",
	art_mona_lisa = "art_painting_generic",
} :: { [string]: string }

-- Hauteur d'affichage d'une relique en studs (la hauteur normalisée vaut 1 : on multiplie).
RelicModels.displayStuds = 4

-- Modèle d'une relique (nil = pas de modèle : on garde la gemme).
function RelicModels.get(itemId: string): Model?
	local key = RelicModels.Aliases[itemId] or itemId
	return RelicModels.Meshes[key]
end

return RelicModels
