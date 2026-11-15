--!strict

-- Décor 3D de la Fouille CLASSIQUE, « Les Réserves du musée » (2026-11-15, style « chunky et assumé »). DONNÉES seulement. Source : tools/blender/decor_cla.py, un seul FBX (Model Roblox
-- 133469810739084), 1 unité = 1 stud (aucune mise à l'échelle). Chaque pièce se pose avec sa face avant tournée vers -Z (CFrame.lookAt la tourne vers l'intérieur de la salle) ; la base
-- de la pièce est en bas (`size.Y` = hauteur). La texture est la palette Classique. Le décor est posé par tools/studio/decorate_classic_arena.luau dans les arènes PRÉCONSTRUITES
-- (dossier « Furniture » de chaque salle, jamais créé pendant une expédition) ; aucune pièce ne collisionne : le décor ne gêne ni les joueurs ni les ennemis.

local RelicModels = require(script.Parent.RelicModels)

export type Piece = { mesh: string, size: Vector3 }

local ClassicDecor = {}

ClassicDecor.texture = RelicModels.Textures.CLA_DIG

ClassicDecor.Pieces = {
	shelf = { mesh = "rbxassetid://121350790932341", size = Vector3.new(8.2, 9.68, 2.6) },
	crate = { mesh = "rbxassetid://140146248953361", size = Vector3.new(3.2, 3.25, 3.23) },
	crate_stack = { mesh = "rbxassetid://94282968283323", size = Vector3.new(3.2, 6.075, 3.23) },
	dust_sheet = { mesh = "rbxassetid://133598327838066", size = Vector3.new(4.1, 7.45, 3.807) },
	easel = { mesh = "rbxassetid://86041276291740", size = Vector3.new(2.2, 5.0, 1.9) },
	empty_frame = { mesh = "rbxassetid://105795937876313", size = Vector3.new(6.0, 8.0, 0.65) },
	pedestal = { mesh = "rbxassetid://115336464435350", size = Vector3.new(3.85, 4.5, 3.3) },
	pilaster = { mesh = "rbxassetid://118053172997960", size = Vector3.new(2.6, 15.65, 1.3) },
	rug = { mesh = "rbxassetid://73024620265572", size = Vector3.new(10.0, 0.28, 6.0) },
	painting_piece = { mesh = "rbxassetid://120886797550465", size = Vector3.new(3.0, 2.5, 0.5) },
} :: { [string]: Piece }

return ClassicDecor
