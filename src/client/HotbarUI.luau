--!strict

-- Barre d'inventaire de Roblox, côté joueur (2026-12-29). Les outils viennent du serveur (HotbarService). Ici : quand la barre se montre, et la case
-- « Dynamite » qui ouvre sa fenêtre (payée en Robux : jamais utilisée d'un seul toucher). La pioche ne sort JAMAIS toute seule (choix du propriétaire).
-- La barre est dessinée par Roblox PAR-DESSUS nos écrans : on la cache derrière une vraie fenêtre, jamais pour un petit message du haut.

local Players = game:GetService("Players")
local StarterGui = game:GetService("StarterGui")

local BaseUI = require(script.Parent.BaseUI)
local ScreenFlow = require(script.Parent.ScreenFlow)

local HotbarUI = {}

local player = Players.LocalPlayer
local CHECK_SECONDS = 0.1

local function toolIn(place: Instance?, kind: string): Tool?
	if place ~= nil then
		for _, child in place:GetChildren() do
			if child:IsA("Tool") and child:GetAttribute("ToolKind") == kind then
				return child
			end
		end
	end
	return nil
end

-- La pioche est-elle en main ? (le serveur refait ce contrôle : PitService)
function HotbarUI.holdingPickaxe(): boolean
	return toolIn(player.Character, "pickaxe") ~= nil
end

local function wanted(): boolean
	return player:GetAttribute("ExpeditionState") ~= "inExpedition"
		and player:GetAttribute("BuyCardShown") ~= true
		and player:GetAttribute("WelcomeShown") ~= true
		and not BaseUI.anyPanelOpen()
		and not ScreenFlow.isCovering()
		and not ScreenFlow.isBlocked()
end

function HotbarUI.start()
	local putAwayAt = -math.huge -- dernière fois que la pioche a quitté la main
	local function watch(character: Model)
		character.ChildRemoved:Connect(function(child)
			if child:IsA("Tool") and child:GetAttribute("ToolKind") == "pickaxe" then
				putAwayAt = os.clock()
			end
		end)
		character.ChildAdded:Connect(function(child)
			if child:IsA("Tool") and child:GetAttribute("ToolKind") == "dynamite" then
				local hadPickaxe = os.clock() - putAwayAt < 0.5 -- échangée à l'instant contre la dynamite : on la rend
				BaseUI.openPanel("dynamite")
				task.defer(function()
					local humanoid = character:FindFirstChildOfClass("Humanoid")
					if humanoid ~= nil then
						humanoid:UnequipTools()
						local pickaxe = toolIn(player:FindFirstChildOfClass("Backpack"), "pickaxe")
						if hadPickaxe and pickaxe ~= nil then
							humanoid:EquipTool(pickaxe)
						end
					end
				end)
			end
		end)
	end
	player.CharacterAdded:Connect(watch)
	if player.Character ~= nil then
		watch(player.Character)
	end
	task.spawn(function()
		while true do
			-- Pendant le film de minuit, c'est lui qui cache puis remet toute l'interface de Roblox.
			if player:GetAttribute("Film") == nil then
				local show = wanted()
				if StarterGui:GetCoreGuiEnabled(Enum.CoreGuiType.Backpack) ~= show then
					StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, show)
				end
			end
			task.wait(CHECK_SECONDS)
		end
	end)
end

return HotbarUI
