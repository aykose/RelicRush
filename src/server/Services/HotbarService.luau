--!strict

-- Barre d'inventaire de Roblox (2026-12-29, choix du propriétaire : la vraie, que les joueurs connaissent). Case 1 : la pioche ; case 2 : la dynamite
-- quand on en possède. Ce sont des Tool SANS manche ni script : la pioche en main est dessinée par PickaxeView, creuser reste validé par PitService.
-- Les outils sont recréés à chaque apparition (Roblox vide le sac) et mis à jour sur place quand le niveau ou le stock change.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Icons = require(ReplicatedStorage.Shared.Config.Icons)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local ToolRules = require(ReplicatedStorage.Shared.ToolRules)
local Tutorial = require(ReplicatedStorage.Shared.Config.Tutorial)

local DataService = require(script.Parent.DataService)

local HotbarService = {}

local function find(player: Player, kind: string): Tool?
	local function search(place: Instance?): Tool?
		if place ~= nil then
			for _, child in place:GetChildren() do
				if child:IsA("Tool") and child:GetAttribute("ToolKind") == kind then
					return child
				end
			end
		end
		return nil
	end
	return search(player.Character) or search(player:FindFirstChildOfClass("Backpack"))
end

local function ensure(player: Player, backpack: Instance, kind: string): Tool
	local existing = find(player, kind)
	if existing ~= nil then
		return existing
	end
	local tool = Instance.new("Tool")
	tool.RequiresHandle = false
	tool.CanBeDropped = false
	tool.ManualActivationOnly = true -- le clic reste à PitView
	tool:SetAttribute("ToolKind", kind)
	tool.Parent = backpack
	return tool
end

-- Remet la barre d'accord avec la sauvegarde. Aucun yield : deux appels ne peuvent pas créer deux pioches.
function HotbarService.refresh(player: Player)
	local data = DataService.get(player)
	local backpack = player:FindFirstChildOfClass("Backpack")
	if data == nil or backpack == nil or not Settings.Features.pit then
		return
	end
	local pickaxe = ensure(player, backpack, "pickaxe")
	local name = Locale.get(player.LocaleId, ToolRules.pickaxe(data.pit.pickaxe).nameKey)
	pickaxe.Name = name
	pickaxe.ToolTip = name
	pickaxe.TextureId = Icons.get("pick")
	pickaxe:SetAttribute("Level", data.pit.pickaxe)
	if data.pit.dynamite > 0 then
		-- Pas d'image : la barre de Roblox montre alors le nom, donc le nombre restant.
		local dynamite = ensure(player, backpack, "dynamite")
		dynamite.Name = `{Locale.get(player.LocaleId, "hud.dynamite")} x{data.pit.dynamite}`
		dynamite.ToolTip = Locale.get(player.LocaleId, "hud.dynamite")
	else
		local dynamite = find(player, "dynamite")
		if dynamite ~= nil then
			dynamite:Destroy()
		end
	end
end

-- L'outil de ce genre est-il EN MAIN ? (PitService : on ne creuse qu'avec sa pioche)
function HotbarService.holding(player: Player, kind: string): boolean
	local tool = find(player, kind)
	return tool ~= nil and tool.Parent == player.Character
end

-- Pendant le tutoriel, la pioche est déjà en main à l'apparition (2026-12-30) : un débutant qui touche un bloc le creuse tout de suite.
-- Seulement à l'apparition : s'il la range ensuite, on respecte son choix (le message « Prends ta pioche en main » l'aide).
local function equipForTutorial(player: Player)
	local data = DataService.get(player)
	if data == nil or Tutorial.Steps[data.tutorial.step] == nil then
		return
	end
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local pickaxe = find(player, "pickaxe")
	if humanoid ~= nil and pickaxe ~= nil and pickaxe.Parent ~= player.Character then
		humanoid:EquipTool(pickaxe)
	end
end

function HotbarService.init()
	local function watch(player: Player)
		local function spawned()
			if player:WaitForChild("Backpack", 10) ~= nil then
				HotbarService.refresh(player)
				equipForTutorial(player)
			end
		end
		player.CharacterAdded:Connect(spawned)
		if player.Character ~= nil then
			task.spawn(spawned)
		end
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	DataService.onLoaded(function(player)
		HotbarService.refresh(player)
		equipForTutorial(player)
	end)
end

return HotbarService
