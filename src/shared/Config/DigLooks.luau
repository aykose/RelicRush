--!strict

-- Habillage de l'interface des FOUILLES (2026-12-27, maquette validée par le propriétaire) : une ligne par Fouille (même id que Config/Digs), données seulement.
-- Ajouter la Fouille d'une nouvelle Aile = ajouter une ligne ici ; les écrans (CombatUI, MazeMapUI, TombUI, EndScreenUI) n'ont rien à changer.

export type DigLook = {
	-- Images (noms de Config/Icons)
	power: string,
	dodge: string,
	boss: string,
	relic: string,
	middle: string?, -- 2e image de l'écran d'accueil ; absente : un point d'interrogation
	-- Boutons de combat : « sceau » rond (1) ou pierre carrée aux coins ronds (0.3)
	buttonRadius: number,
	buttonTop: Color3,
	buttonBottom: Color3,
	buttonRim: Color3,
	-- Contour des textes et des barres
	outline: Color3,
	-- Dos des cartes de gains : deux couleurs de rayures
	cardBack: Color3,
	cardStripe: Color3,
	-- Mini-carte
	mapRadius: number, -- part du côté d'une salle
	mapLine: Color3, -- contour des salles et bord des couloirs
	mapHall: Color3, -- couloirs et salles de passage
}

local DigLooks = {}

DigLooks.List = {
	Classic = {
		power = "dig_sword",
		dodge = "dig_boot",
		boss = "dig_ghost",
		relic = "dig_painting",
		buttonRadius = 0.5,
		buttonTop = Color3.fromRGB(216, 73, 93),
		buttonBottom = Color3.fromRGB(122, 20, 39),
		buttonRim = Color3.fromRGB(92, 14, 29),
		outline = Color3.fromRGB(42, 10, 16),
		cardBack = Color3.fromRGB(141, 36, 56),
		cardStripe = Color3.fromRGB(74, 15, 28),
		mapRadius = 0.2,
		mapLine = Color3.fromRGB(75, 36, 19),
		mapHall = Color3.fromRGB(185, 140, 91),
	},
	-- Pierre à pans coupés, rouge et jade
	Aztec = {
		power = "dig_macuahuitl",
		dodge = "dig_sandal",
		middle = "dig_sandal", -- « cours ! »
		boss = "dig_serpent",
		relic = "dig_calendar",
		buttonRadius = 0.18,
		buttonTop = Color3.fromRGB(70, 190, 140),
		buttonBottom = Color3.fromRGB(26, 104, 74),
		buttonRim = Color3.fromRGB(14, 62, 46),
		outline = Color3.fromRGB(10, 36, 28),
		cardBack = Color3.fromRGB(194, 58, 53),
		cardStripe = Color3.fromRGB(112, 24, 28),
		mapRadius = 0.12,
		mapLine = Color3.fromRGB(30, 58, 46),
		mapHall = Color3.fromRGB(154, 156, 126),
	},
	Egypt = {
		power = "dig_khopesh",
		dodge = "dig_sandal",
		boss = "dig_anubis",
		relic = "dig_sarco",
		buttonRadius = 0.3,
		buttonTop = Color3.fromRGB(233, 189, 107),
		buttonBottom = Color3.fromRGB(165, 110, 46),
		buttonRim = Color3.fromRGB(111, 67, 23),
		outline = Color3.fromRGB(45, 21, 7),
		cardBack = Color3.fromRGB(36, 89, 174),
		cardStripe = Color3.fromRGB(16, 42, 96),
		mapRadius = 0.05,
		mapLine = Color3.fromRGB(90, 47, 16),
		mapHall = Color3.fromRGB(181, 127, 67),
	},
} :: { [string]: DigLook }

-- Couleur d'une salle sur la carte selon son type (les salles de passage prennent mapHall).
DigLooks.MapKinds = {
	start = Color3.fromRGB(255, 248, 230),
	combat = Color3.fromRGB(207, 58, 46),
	boss = Color3.fromRGB(106, 61, 176),
	puzzle = Color3.fromRGB(34, 165, 168),
	search = Color3.fromRGB(240, 180, 41),
	treasure = Color3.fromRGB(240, 180, 41),
	trap = Color3.fromRGB(217, 70, 127),
	unknown = Color3.fromRGB(201, 173, 119),
	shut = Color3.fromRGB(88, 72, 62), -- porte encore fermée
	cleared = Color3.fromRGB(74, 160, 92),
} :: { [string]: Color3 }

-- Carte de gain : couleurs de la face, du haut vers le bas.
DigLooks.CardFronts = {
	relic = { Color3.fromRGB(255, 211, 92), Color3.fromRGB(201, 122, 29) },
	gangue = { Color3.fromRGB(201, 138, 85), Color3.fromRGB(110, 63, 32) },
	crate = { Color3.fromRGB(239, 106, 92), Color3.fromRGB(143, 33, 48) },
	fragments = { Color3.fromRGB(199, 154, 242), Color3.fromRGB(106, 58, 166) },
} :: { [string]: { Color3 } }

-- Fouille inconnue : l'habillage Classique plutôt qu'une erreur.
function DigLooks.get(digId: any): DigLook
	return if type(digId) == "string" and DigLooks.List[digId] ~= nil
		then DigLooks.List[digId]
		else DigLooks.List.Classic
end

return DigLooks
