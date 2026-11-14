--!strict

-- Ascenseurs des étages des musées : le serveur construit les plaques et leurs invites (ElevatorUp / ElevatorDown, textes par défaut en anglais) ; ce module ne fait que les mettre dans la langue
-- du joueur. Aucune décision ici : monter ou descendre est jugé par le serveur (distance, étage existant, cadence).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Locale = require(ReplicatedStorage.Shared.Config.Locale)

local ElevatorView = {}

local player = Players.LocalPlayer

local function localize(prompt: Instance)
	if not prompt:IsA("ProximityPrompt") then
		return
	end
	if prompt.Name == "ElevatorUp" then
		prompt.ActionText = Locale.get(player.LocaleId, "ui.elevator.up")
		prompt.ObjectText = Locale.get(player.LocaleId, "ui.elevator")
	elseif prompt.Name == "ElevatorDown" then
		prompt.ActionText = Locale.get(player.LocaleId, "ui.elevator.down")
		prompt.ObjectText = Locale.get(player.LocaleId, "ui.elevator")
	end
end

function ElevatorView.start()
	local museums = workspace:WaitForChild("Museums")
	for _, descendant in museums:GetDescendants() do
		localize(descendant)
	end
	museums.DescendantAdded:Connect(localize)
end

return ElevatorView
