--!strict

-- Aile SECRÈTE (décision du propriétaire, 2026-12-22) : pas de Gouffre, pas de tapis, pas de caisse. Des reliques UNIQUES obtenues d'une façon peu
-- commune (Ailes finies à 100 %, cachettes de la carte, grandes récompenses) et les VARIANTES ultra rares de reliques de base (`base` dans Relics).
-- DONNÉES seulement (règles : SecretRules ; serveur : SecretService ; affichage : CatalogueUI). Elle n'est PAS dans Config/Wings : cette liste
-- sert au Gouffre, aux caisses et aux serveurs. Ajouter une cachette = une relique dans Config/Relics + une ligne dans Finds + un indice.

export type Piece = { size: Vector3, offset: Vector3, color: Color3, ball: boolean?, neon: boolean? }

export type Find = {
	item: string,
	position: Vector3, -- point du sol (ou du support) où l'objet est posé
	yaw: number, -- degrés
	reach: number, -- distance de l'invite, en studs
	lineOfSight: boolean, -- true : il faut VOIR l'objet (sinon l'invite traverserait le décor devant lui)
	sparkle: boolean?, -- quelques étincelles, seul signe de l'objet
	pieces: { Piece },
}

local SecretWing = {}

SecretWing.id = "Special" -- champ `wing` de ces reliques dans Config/Relics (« Secret » est déjà une rareté)
SecretWing.nameKey = "wing.secret"
SecretWing.variantOdds = 2000 -- 1 chance sur 2000 que la relique de base tirée soit sa variante, si la base est déjà au Catalogue (aucun boost)

-- Aile découverte à 100 % (toutes ses reliques tirables) -> relique unique, une fois par compte.
SecretWing.Rewards = {
	{ wing = "Classic", item = "secret_crown" },
	{ wing = "Egypt", item = "secret_sphinx" },
}

-- Indice montré dans le Catalogue quand on touche une case « ??? ».
SecretWing.Hints = {
	secret_crown = "secret.hint.crown",
	secret_sphinx = "secret.hint.sphinx",
	secret_key = "secret.hint.key",
	secret_mouse = "secret.hint.mouse",
	secret_owl = "secret.hint.owl",
	secret_seed = "secret.hint.seed",
	special_painting = "secret.hint.painting",
	special_sarcophagus = "secret.hint.sarcophagus",
	special_calendar = "secret.hint.calendar",
	special_curator = "secret.hint.curator",
} :: { [string]: string }

local GOLD = Color3.fromRGB(240, 186, 60)
local DARK = Color3.fromRGB(26, 24, 30)
local MARBLE = Color3.fromRGB(222, 218, 206)
local LEAF = Color3.fromRGB(110, 200, 110)

SecretWing.Finds = {
	{
		item = "secret_key", -- derrière le mur des guichets
		position = Vector3.new(144.6, 1, -83.6),
		yaw = 60,
		reach = 7,
		lineOfSight = true,
		pieces = {
			{ size = Vector3.new(1, 1, 0.3), offset = Vector3.new(0, 1.7, 0), color = GOLD, ball = true },
			{ size = Vector3.new(0.3, 1.5, 0.3), offset = Vector3.new(0, 0.75, 0), color = GOLD },
			{ size = Vector3.new(0.6, 0.25, 0.3), offset = Vector3.new(0.35, 0.2, 0), color = GOLD },
			{ size = Vector3.new(0.45, 0.25, 0.3), offset = Vector3.new(0.3, 0.6, 0), color = GOLD },
		},
	},
	{
		item = "secret_mouse", -- sous un banc
		position = Vector3.new(-114, 0, -30.5),
		yaw = 15,
		reach = 6,
		lineOfSight = false,
		pieces = {
			{ size = Vector3.new(0.7, 0.6, 1.1), offset = Vector3.new(0, 0.3, 0), color = GOLD, ball = true },
			{ size = Vector3.new(0.35, 0.35, 0.1), offset = Vector3.new(-0.2, 0.65, -0.3), color = GOLD, ball = true },
			{ size = Vector3.new(0.35, 0.35, 0.1), offset = Vector3.new(0.2, 0.65, -0.3), color = GOLD, ball = true },
			{ size = Vector3.new(0.12, 0.12, 0.12), offset = Vector3.new(0, 0.3, -0.56), color = DARK, ball = true },
			{ size = Vector3.new(0.08, 0.08, 0.8), offset = Vector3.new(0, 0.12, 0.85), color = GOLD },
		},
	},
	{
		item = "secret_owl", -- contre le mur du fond, à côté d'un gros pilier
		position = Vector3.new(-197.5, 0, -61.9),
		yaw = 287,
		reach = 8,
		lineOfSight = false,
		pieces = {
			{ size = Vector3.new(1.3, 1.8, 1.2), offset = Vector3.new(0, 0.9, 0), color = MARBLE, ball = true },
			{ size = Vector3.new(1.2, 1, 1.1), offset = Vector3.new(0, 1.9, 0), color = MARBLE, ball = true },
			{ size = Vector3.new(0.4, 0.4, 0.2), offset = Vector3.new(-0.25, 2, -0.5), color = GOLD, ball = true },
			{ size = Vector3.new(0.4, 0.4, 0.2), offset = Vector3.new(0.25, 2, -0.5), color = GOLD, ball = true },
			{ size = Vector3.new(0.15, 0.25, 0.2), offset = Vector3.new(0, 1.75, -0.6), color = DARK },
		},
	},
	{
		item = "secret_seed", -- au cœur du feuillage d'une plante du hall : seules les étincelles la trahissent
		position = Vector3.new(-35, 6.2, -98.3),
		yaw = 0,
		reach = 8,
		lineOfSight = false,
		sparkle = true,
		pieces = {
			{
				size = Vector3.new(0.8, 1.1, 0.8),
				offset = Vector3.new(0, 0, 0),
				color = GOLD,
				ball = true,
				neon = true,
			},
			{ size = Vector3.new(0.2, 0.5, 0.2), offset = Vector3.new(0, 0.7, 0), color = LEAF },
		},
	},
} :: { Find }

return SecretWing
