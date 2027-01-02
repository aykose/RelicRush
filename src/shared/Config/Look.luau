--!strict

-- RENDU du jeu (2026-12-23, demande du propriétaire : se rapprocher de ses miniatures retouchées). Tout se règle ici.
--   * `hub` et `dig` : éclairage général, appliqué par client/LightingMood (le client passe de l'un à l'autre en fondu) ;
--   * `sky` : décor REFLÉTÉ par l'or, le marbre et le parquet. On ne le voit jamais (la rotonde et les Fouilles sont fermées). Le ciel bleu
--     par défaut rendait l'or verdâtre. Images livrées avec Roblox : rien à téléverser ;
--   * `rooms` : feux et ombres des salles de Fouille (client/RoomLights) ;
--   * `place` : matières et lumières posées dans la place par tools/studio/polish_graphics.luau (à relancer après une modification).

local INDOOR = "rbxasset://textures/sky/indoor512_%s.tex"
local WHITE = "rbxasset://textures/sky/white.png"

local Look = {
	style = Enum.LightingStyle.Realistic, -- réglé dans la PLACE (polish_graphics) : un script en jeu n'a pas le droit de l'écrire

	hub = {
		ClockTime = 16.4, -- fin d'après-midi : soleil bas et doré
		GeographicLatitude = 35,
		Brightness = 2,
		Ambient = Color3.fromRGB(66, 52, 42),
		OutdoorAmbient = Color3.fromRGB(134, 100, 72),
		ColorShift_Top = Color3.fromRGB(255, 205, 140),
		EnvironmentDiffuseScale = 0.3,
		EnvironmentSpecularScale = 0.6,
		ExposureCompensation = 0.1,
		ShadowSoftness = 0.25,
	} :: { [string]: any },
	hubGrade = { Contrast = 0.06, Saturation = 0.05 },
	hubBloom = 0.35,

	-- Fouilles (Égypte et Classique) : le feu et les lampes éclairent ; l'ambiante garde les
	-- coins sombres LISIBLES (à 34, 28, 26 un monstre à l'ombre d'un pilier était invisible).
	dig = {
		Brightness = 0,
		Ambient = Color3.fromRGB(92, 74, 64),
		OutdoorAmbient = Color3.fromRGB(92, 74, 64),
		EnvironmentDiffuseScale = 0.08,
		EnvironmentSpecularScale = 0.35,
		ExposureCompensation = 0.1,
	} :: { [string]: any },
	-- Temple du Serpent : plein jour dans la jungle, pierre gris-vert (maquettes validées par le propriétaire, 2027-01-01)
	temple = {
		ClockTime = 9.6,
		GeographicLatitude = 24,
		Brightness = 2.1,
		Ambient = Color3.fromRGB(120, 108, 82),
		OutdoorAmbient = Color3.fromRGB(150, 138, 104),
		ColorShift_Top = Color3.fromRGB(40, 34, 12),
		EnvironmentDiffuseScale = 0.1,
		EnvironmentSpecularScale = 0.2,
		ExposureCompensation = 0.05,
		ShadowSoftness = 0.35,
	} :: { [string]: any },
	templeGrade = { Contrast = 0.08, Saturation = 0.12 },
	templeSky = "rbxasset://textures/sky/sky512_%s.tex", -- le ciel bleu livré avec Roblox
	templeAir = {
		Density = 0.3,
		Offset = 0.1,
		Haze = 2,
		Glare = 0,
		Color = Color3.fromRGB(190, 212, 180),
		Decay = Color3.fromRGB(120, 150, 110),
	} :: { [string]: any },
	digGrade = { Contrast = 0.14, Saturation = -0.04 },
	digBloom = 0.3,

	bloomThreshold = 2.6,
	sky = {
		SkyboxBk = INDOOR:format("bk"),
		SkyboxDn = INDOOR:format("dn"),
		SkyboxFt = INDOOR:format("ft"),
		SkyboxUp = INDOOR:format("up"),
		SkyboxLf = WHITE, -- deux côtés clairs : comme des fenêtres, c'est ce qui fait briller l'or
		SkyboxRt = WHITE,
	} :: { [string]: string },

	rooms = {
		lightTag = "RoomLight",
		brazierTag = "Brazier",
		shadowBudget = 2, -- lumières à ombres en même temps, les plus proches du joueur (mobile)
		shadowRange = 60,
		fireRange = 90, -- au-delà : ni feu ni lumière de brasero
		refresh = 0.4,
		fireColor = Color3.fromRGB(255, 176, 104),
		fireBrightness = 1.8,
		fireLightRange = 20,
		flicker = 0.18, -- part de la lumière qui vacille
		dustRate = 14, -- grains de poussière par seconde autour du joueur
		dustColor = Color3.fromRGB(255, 220, 170),
		-- Lueur douce qui suit le joueur, du côté de la caméra : sans elle, lui et les ennemis au contact sont noirs à contre-jour.
		player = { color = Color3.fromRGB(255, 222, 184), brightness = 0.9, range = 18, toCamera = 6, height = 3 },
	},

	-- Lumière RENVOYÉE par le sol vers le plafond (sans elle, un plafond aux lampes encastrées est tout noir). Faible, sans ombre, portée courte
	-- pour ne pas éclairer l'étage voisin.
	bounce = {
		museum = { range = 26, brightness = 0.55, color = Color3.fromRGB(255, 226, 186), below = 9 },
		classic = { range = 48, brightness = 0.7, color = Color3.fromRGB(255, 208, 150), below = 11 },
	},

	place = {
		egypt = {
			lamp = { color = Color3.fromRGB(255, 205, 150), brightness = 0.7, bulb = Color3.fromRGB(236, 184, 128) },
			torch = { color = Color3.fromRGB(255, 168, 96), brightness = 1.4 },
			floor = { material = Enum.Material.Cobblestone, color = Color3.fromRGB(104, 84, 64), reflectance = 0.1 },
			wall = { material = Enum.Material.Limestone, color = Color3.fromRGB(128, 102, 76) },
			pillar = { material = Enum.Material.Limestone, color = Color3.fromRGB(150, 122, 90) },
		},
		classic = {
			lamp = { color = Color3.fromRGB(255, 222, 184), brightness = 0.6, bulb = Color3.fromRGB(226, 204, 180) },
			floor = { reflectance = 0.08 }, -- parquet ciré
			sconce = {
				color = Color3.fromRGB(255, 196, 128),
				brightness = 1.3,
				range = 17,
				height = 9.5,
				bulb = Color3.fromRGB(236, 184, 128),
			}, -- applique de laiton sur chaque pilastre
			lantern = {
				color = Color3.fromRGB(255, 180, 104),
				brightness = 1.5,
				range = 16,
				bulb = Color3.fromRGB(236, 184, 128),
			}, -- lanterne posée sur les caisses
			spot = { color = Color3.fromRGB(255, 232, 200), brightness = 3, range = 24, angle = 48 }, -- statues bâchées et socles
			picture = { color = Color3.fromRGB(255, 226, 180), brightness = 2.6, range = 26, angle = 95 }, -- Grand Cadre
		},
		goldReflectance = 0.12,
		hubFloorReflectance = 0.1,
		-- Huit projecteurs dorés, sans ombre (le soleil en fait déjà) : ce sont eux qui font les flaques de lumière sur le parquet.
		hubSpots = {
			count = 8,
			radius = 95,
			height = 58,
			aim = 25,
			angle = 75,
			range = 110,
			brightness = 1.6,
			color = Color3.fromRGB(255, 196, 120),
		},
		rays = { length = 95, drop = 62, transparency = 0.84, color = Color3.fromRGB(255, 206, 140) },
	},
}

return Look
