--!strict

-- Modèles 3D des ennemis des Fouilles d'Égypte (2026-11-10, style « chunky et assumé »). DONNÉES seulement. Source : tools/blender/monsters_egy.py, un seul FBX (Model Roblox 86853286808647) lu avec LoadAsset.
-- Un monstre = un corps + (humanoïdes) deux bras SÉPARÉS que le client fait pivoter. Toutes les tailles et décalages ci-dessous sont en unités du modèle (le corps mesure environ 1 de haut) ;
-- `scale` les convertit en studs (hauteur voulue = EnemyType.size.Y). Axes Roblox : l'avant du monstre est -Z, comme le CFrame.Angles(0, yaw, 0) que le serveur envoie.
--   rel   : centre de la pièce par rapport au centre du corps (modèle importé, ne pas retoucher à la main).
--   pivot : point de rotation du bras, par rapport au centre du bras (l'épaule).
-- Le serveur ne sait rien de ces modèles : les dégâts, la portée et la détection restent portés par la forme simple de Combat.Enemies (invisible quand le modèle est prêt).

local RelicModels = require(script.Parent.RelicModels)

export type ArmDef = {
	mesh: string,
	size: Vector3,
	rel: Vector3,
	pivot: Vector3,
	side: number, -- -1 / +1 : sens de l'opposition de phase à la marche (un bras avance quand l'autre recule)
}

export type EnemyModel = {
	scale: number, -- studs par unité de modèle
	body: { mesh: string, size: Vector3 },
	arms: { ArmDef },
	texture: string,
	raise: number, -- angle (radians) des bras pendant l'annonce d'un coup
	stride: number, -- amplitude (radians) du balancement des bras à la marche
}

local EnemyModels: { [string]: EnemyModel } = {
	scarab = {
		scale = 1.8,
		body = { mesh = "rbxassetid://77085459164583", size = Vector3.new(1.070, 0.490, 1.155) },
		arms = {},
		texture = RelicModels.Textures.EGY,
		raise = 0,
		stride = 0,
	},
	mummy = {
		scale = 5.7,
		body = { mesh = "rbxassetid://133746708753659", size = Vector3.new(0.342, 0.960, 0.326) },
		arms = {
			{
				mesh = "rbxassetid://86044909401598",
				size = Vector3.new(0.110, 0.190, 0.550),
				rel = Vector3.new(0.220, 0.175, -0.288),
				pivot = Vector3.new(0, 0, 0.27),
				side = 1,
			},
			{
				mesh = "rbxassetid://84909964172893",
				size = Vector3.new(0.110, 0.190, 0.550),
				rel = Vector3.new(-0.220, 0.175, -0.288),
				pivot = Vector3.new(0, 0, 0.27),
				side = -1,
			},
		},
		texture = RelicModels.Textures.EGY,
		raise = 1.25,
		stride = 0.35,
	},
	heavyMummy = {
		scale = 7.3,
		body = { mesh = "rbxassetid://89917874008579", size = Vector3.new(0.740, 0.960, 0.435) },
		arms = {
			{
				mesh = "rbxassetid://72287624993870",
				size = Vector3.new(0.130, 0.190, 0.630),
				rel = Vector3.new(0.300, 0.175, -0.267),
				pivot = Vector3.new(0, 0, 0.31),
				side = 1,
			},
			{
				mesh = "rbxassetid://91791875018944",
				size = Vector3.new(0.130, 0.190, 0.630),
				rel = Vector3.new(-0.300, 0.175, -0.267),
				pivot = Vector3.new(0, 0, 0.31),
				side = -1,
			},
		},
		texture = RelicModels.Textures.EGY,
		raise = 1.1,
		stride = 0.25,
	},
	anubis = {
		scale = 9.1,
		body = { mesh = "rbxassetid://93349568650405", size = Vector3.new(0.780, 1.320, 0.850) },
		arms = {
			{
				mesh = "rbxassetid://118463574971880",
				size = Vector3.new(0.140, 0.660, 0.185),
				rel = Vector3.new(0.320, -0.130, -0.008),
				pivot = Vector3.new(0, 0.31, 0),
				side = 1,
			},
			{
				mesh = "rbxassetid://111359427389341",
				size = Vector3.new(0.150, 1.430, 0.390),
				rel = Vector3.new(-0.325, 0.075, -0.110),
				pivot = Vector3.new(0, 0.07, 0),
				side = -1,
			},
		},
		texture = RelicModels.Textures.EGY,
		raise = 2.6,
		stride = 0.22,
	},

	-- Fouille CLASSIQUE (2026-11-15, style « chunky et assumé »). Source : tools/blender/monsters_cla.py, un seul FBX (Model Roblox 99864100042861) lu avec LoadAsset.
	-- Les bras pendent le long du corps : un angle positif les lève vers l'avant (-Z), comme l'annonce d'un coup.
	bust = {
		scale = 2.15,
		body = { mesh = "rbxassetid://96957593522998", size = Vector3.new(0.700, 1.210, 0.580) },
		arms = {},
		texture = RelicModels.Textures.CLA_DIG,
		raise = 0,
		stride = 0,
	},
	armor = {
		scale = 4.34,
		body = { mesh = "rbxassetid://138669428355342", size = Vector3.new(0.800, 1.290, 0.430) },
		arms = {
			{
				mesh = "rbxassetid://81746136138836",
				size = Vector3.new(0.150, 0.670, 0.370),
				rel = Vector3.new(0.310, -0.190, -0.170),
				pivot = Vector3.new(0, 0.325, 0.135),
				side = 1,
			},
			{
				mesh = "rbxassetid://89554475013954",
				size = Vector3.new(0.220, 1.160, 0.185),
				rel = Vector3.new(-0.310, -0.435, -0.077),
				pivot = Vector3.new(0, 0.570, 0.042),
				side = -1,
			},
		},
		texture = RelicModels.Textures.CLA_DIG,
		raise = 1.4,
		stride = 0.35,
	},
	statue = {
		scale = 5.62,
		body = { mesh = "rbxassetid://106975972432098", size = Vector3.new(1.040, 1.245, 0.450) },
		arms = {
			{
				mesh = "rbxassetid://71890883222262",
				size = Vector3.new(0.170, 0.650, 0.225),
				rel = Vector3.new(0.440, -0.098, -0.052),
				pivot = Vector3.new(0, 0.315, 0.047),
				side = 1,
			},
			{
				mesh = "rbxassetid://117429277183324",
				size = Vector3.new(0.170, 0.650, 0.225),
				rel = Vector3.new(-0.440, -0.098, -0.052),
				pivot = Vector3.new(0, 0.315, 0.047),
				side = -1,
			},
		},
		texture = RelicModels.Textures.CLA_DIG,
		raise = 1.3,
		stride = 0.25,
	},
	curator = {
		scale = 7.0,
		body = { mesh = "rbxassetid://125240613761606", size = Vector3.new(0.680, 1.570, 0.540) },
		arms = {
			{
				mesh = "rbxassetid://137922739335584",
				size = Vector3.new(0.120, 0.850, 0.540),
				rel = Vector3.new(0.420, -0.230, -0.180),
				pivot = Vector3.new(0, 0.415, 0.140),
				side = 1,
			},
			{
				mesh = "rbxassetid://92588490926547",
				size = Vector3.new(0.140, 1.290, 0.250),
				rel = Vector3.new(-0.380, -0.090, -0.105),
				pivot = Vector3.new(0, 0.275, 0.065),
				side = -1,
			},
		},
		texture = RelicModels.Textures.CLA_DIG,
		raise = 1.2,
		stride = 0.22,
	},
}

-- Fouille AZTÈQUE : mêmes supports que la Classique (ils portent l'animation, invisibles) ; StyleCView pose dessus les guerriers jaguars et le serpent.
local armor, statue, bust, curator = EnemyModels.armor, EnemyModels.statue, EnemyModels.bust, EnemyModels.curator
EnemyModels.jaguarScout = { scale = 2.3, body = bust.body, arms = {}, texture = bust.texture, raise = 0, stride = 0 }
EnemyModels.jaguarWarrior =
	{ scale = 4.5, body = armor.body, arms = armor.arms, texture = armor.texture, raise = 1.5, stride = 0.35 }
EnemyModels.jaguarGuard =
	{ scale = 6.1, body = statue.body, arms = statue.arms, texture = statue.texture, raise = 1.4, stride = 0.25 }
-- Le serpent n'a qu'un « bras » : son cou, qui se dresse à l'annonce et s'abat.
EnemyModels.serpent = {
	scale = 7.6,
	body = curator.body,
	arms = {
		{
			mesh = curator.arms[1].mesh,
			size = curator.arms[1].size,
			rel = Vector3.new(0, 0.2, 0),
			pivot = Vector3.zero,
			side = 1,
		},
	},
	texture = curator.texture,
	raise = 0.5,
	stride = 0.07,
}

return EnemyModels
