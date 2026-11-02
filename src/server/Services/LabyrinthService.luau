--!strict

-- Gère le DÉCOR préconstruit des labyrinthes (Workspace.Labyrinths.Labyrinth_N, outil tools/studio/build_labyrinth.luau) : réserve un labyrinthe pour une
-- expédition, applique le plan tiré par la graine (portes du plan fermées, toutes les autres SCELLÉES, type de chaque salle utilisée), ouvre les portes
-- quand une salle est vaincue et remet tout à zéro à la libération. Rien n'est créé ni détruit pendant une expédition. Aucune règle de jeu ici :
-- ExpeditionService décide quand ouvrir quoi. Seul le serveur touche aux portes (le client voit les changements de collision et d'attributs).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Combat = require(ReplicatedStorage.Shared.Config.Combat)
local LabyrinthRules = require(ReplicatedStorage.Shared.LabyrinthRules)

local OPEN_TRANSPARENCY = 0.85

local LabyrinthService = {}

local used: { [number]: boolean } = {}

local function folder(): Instance?
	return workspace:FindFirstChild("Labyrinths")
end

local function setDoorState(door: BasePart, open: boolean)
	door.CanCollide = not open
	door.Transparency = if open then OPEN_TRANSPARENCY else 0
	door:SetAttribute("Closed", not open)
end

-- Réserve un labyrinthe libre. Rend (modèle, index), ou (nil, 0) s'il n'y en a plus ou si le décor est absent.
function LabyrinthService.claim(): (Model?, number)
	local root = folder()
	if root == nil then
		return nil, 0
	end
	for index = 1, Combat.Expedition.arenas do
		local model = root:FindFirstChild("Labyrinth_" .. index)
		if model ~= nil and model:IsA("Model") and not used[index] then
			used[index] = true
			return model, index
		end
	end
	return nil, 0
end

-- Remet le labyrinthe dans son état de repos (toutes les portes fermées, plus de sceau, plus de type de salle) et le libère.
function LabyrinthService.release(model: Model, index: number)
	used[index] = nil -- libéré d'abord : prepare() remet de toute façon toutes les portes à zéro, une erreur ci-dessous ne bloque donc jamais le pool
	for _, descendant in model:GetDescendants() do
		if descendant.Name == "Door" and descendant:IsA("BasePart") then
			setDoorState(descendant, false)
			descendant:SetAttribute("Sealed", nil)
		elseif descendant:IsA("Model") and string.sub(descendant.Name, 1, 5) == "Room_" then
			descendant:SetAttribute("Kind", nil)
		elseif descendant.Name == "Pillar" and descendant:IsA("BasePart") then
			descendant.CanCollide = true
			descendant.Transparency = 0
		end
	end
end

-- Centre de la cellule (colonne 0, rangée 0) (argument `origin` de LabyrinthRules) : sa hauteur est celle du dessus du sol.
function LabyrinthService.origin(model: Model): Vector3?
	local part = model:FindFirstChild("Origin")
	return if part ~= nil and part:IsA("BasePart") then part.Position else nil
end

-- Applique le plan : les portes du plan restent fermées (ExpeditionService les ouvre selon la progression), toutes les autres sont scellées (jamais ouvertes), chaque
-- cellule reçoit son type, et les piliers ne restent visibles et solides que dans les salles de combat et du boss.
-- Rend false si le décor ne correspond pas au plan (porte ou salle introuvable) : l'appelant annule l'expédition sans coût.
function LabyrinthService.prepare(model: Model, layout: LabyrinthRules.Layout): boolean
	local planned: { [string]: boolean } = {}
	for _, door in layout.doors do
		planned[LabyrinthRules.corridorName(layout, door[1], door[2])] = true
	end
	for name in planned do
		local corridor = model:FindFirstChild(name)
		if corridor == nil or corridor:FindFirstChild("Door") == nil then
			return false
		end
	end
	for _, child in model:GetChildren() do
		if string.sub(child.Name, 1, 9) == "Corridor_" then
			local door = child:FindFirstChild("Door")
			if door ~= nil and door:IsA("BasePart") then
				setDoorState(door, false)
				door:SetAttribute("Sealed", if planned[child.Name] then nil else true)
			end
		end
	end
	for _, room in layout.rooms do
		local roomModel = model:FindFirstChild("Room_" .. LabyrinthRules.cellId(room))
		if roomModel == nil then
			return false
		end
		roomModel:SetAttribute("Kind", room.kind)
		local pillars = room.kind == "combat" or room.kind == "boss"
		for _, child in roomModel:GetChildren() do
			if child.Name == "Pillar" and child:IsA("BasePart") then
				child.CanCollide = pillars
				child.Transparency = if pillars then 0 else 1
			end
		end
	end
	return true
end

-- Ouvre (ou referme) la porte du plan entre deux salles. Une porte scellée n'est jamais ouverte.
function LabyrinthService.setDoor(model: Model, layout: LabyrinthRules.Layout, idA: string, idB: string, open: boolean)
	local corridor = model:FindFirstChild(LabyrinthRules.corridorName(layout, idA, idB))
	local door = if corridor ~= nil then corridor:FindFirstChild("Door") else nil
	if door ~= nil and door:IsA("BasePart") and door:GetAttribute("Sealed") ~= true then
		setDoorState(door, open)
	end
end

return LabyrinthService
