--!strict

-- Décor 3D des Fouilles d'Égypte (2026-11-10, style « chunky et assumé »). DONNÉES seulement. Source : tools/blender/decor_egy.py, un seul FBX (Model Roblox 78359814430374), 1 unité = 1 stud
-- (aucune mise à l'échelle). Chaque pièce se pose avec sa face avant tournée vers -Z (CFrame.lookAt la tourne vers l'intérieur de la salle). La texture est la palette de l'Aile Égypte.
-- Le décor est posé par tools/studio/decorate_labyrinth.luau dans les labyrinthes PRÉCONSTRUITS (jamais créé pendant une expédition) ; LabyrinthService n'en bascule que la visibilité
-- (piliers, portes, décor propre à chaque type de salle). Aucune pièce ne collisionne : le décor ne gêne ni les joueurs ni les passages.

local RelicModels = require(script.Parent.RelicModels)

export type Piece = { mesh: string, size: Vector3 }

local ExpeditionDecor = {}

ExpeditionDecor.texture = RelicModels.Textures.EGY

ExpeditionDecor.Pieces = {
	pillar_cap = { mesh = "rbxassetid://77538508689320", size = Vector3.new(6.4, 2.9, 6.4) },
	pillar_base = { mesh = "rbxassetid://122486275692651", size = Vector3.new(6.2, 1.75, 6.2) },
	torch_holder = { mesh = "rbxassetid://120285110396156", size = Vector3.new(2.1, 2.6, 2.45) },
	gate_frame = { mesh = "rbxassetid://110506282158974", size = Vector3.new(17.2, 16.2, 4.6) },
	door_art = { mesh = "rbxassetid://101673450396690", size = Vector3.new(7.4, 7.4, 1.3) },
	anubis_statue = { mesh = "rbxassetid://93630165938365", size = Vector3.new(4.42, 7.93, 9.36) },
	sarcophagus = { mesh = "rbxassetid://111945412597942", size = Vector3.new(3.6, 7.893, 3.042) },
	urn = { mesh = "rbxassetid://79322138998864", size = Vector3.new(1.252, 2.368, 1.252) },
	obelisk = { mesh = "rbxassetid://78360960024636", size = Vector3.new(4.0, 13.9, 4.0) },
	brazier = { mesh = "rbxassetid://91635593949065", size = Vector3.new(3.9, 6.25, 3.9) },
	dais = { mesh = "rbxassetid://125761786345766", size = Vector3.new(14.2, 2.95, 10.2) },
	banner = { mesh = "rbxassetid://136730858081598", size = Vector3.new(4.6, 9.85, 0.73) },
	relief_sun = { mesh = "rbxassetid://131974737861658", size = Vector3.new(12.4, 9.8, 1.621) },
	frieze = { mesh = "rbxassetid://97093741466525", size = Vector3.new(16.0, 2.4, 0.7) },
	rubble = { mesh = "rbxassetid://134666530319444", size = Vector3.new(7.358, 3.717, 4.755) },
	chest = { mesh = "rbxassetid://128500987534600", size = Vector3.new(4.4, 2.7, 3.462) },
} :: { [string]: Piece }

-- Types de salle qui ont leur propre dossier de décor (Decor_<type>) : visibles seulement quand le serveur donne ce type à la salle.
ExpeditionDecor.KindFolders = { "start", "hall", "combat", "boss", "treasure", "trap" } :: { string }

return ExpeditionDecor
