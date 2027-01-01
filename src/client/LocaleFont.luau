--!strict

-- Police du russe : Fredoka One n'a pas les lettres cyrilliques (elles sortent fines, dans une autre police). Chez un joueur russe seulement,
-- chaque texte en Fredoka One passe en Nunito, ronde et épaisse elle aussi. Les autres langues ne sont pas touchées.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Locale = require(ReplicatedStorage.Shared.Config.Locale)

local LocaleFont = {}

local FREDOKA = Font.fromEnum(Enum.Font.FredokaOne).Family
local CYRILLIC = Font.new("rbxasset://fonts/families/Nunito.json", Enum.FontWeight.Heavy)

local function apply(item: Instance)
	if (item:IsA("TextLabel") or item:IsA("TextButton") or item:IsA("TextBox")) and item.FontFace.Family == FREDOKA then
		item.FontFace = CYRILLIC
	end
end

local function watch(root: Instance)
	root.DescendantAdded:Connect(function(item)
		if item:IsA("GuiObject") then
			task.defer(apply, item) -- après les réglages faits par le script qui crée le texte
		end
	end)
	for _, item in root:GetDescendants() do
		apply(item)
	end
end

-- Texte de joueur (nom ou tag de Club) : il peut être en russe chez n'importe qui.
function LocaleFont.playerText(label: TextLabel)
	if string.find(label.Text, "[\208\209]") ~= nil then -- premier octet des lettres cyrilliques
		label.FontFace = CYRILLIC
	end
end

-- À appeler avant les autres modules d'interface.
function LocaleFont.start()
	local player = Players.LocalPlayer
	if Locale.lang(player.LocaleId) ~= "ru" then
		return
	end
	watch(player:WaitForChild("PlayerGui"))
	watch(workspace) -- panneaux et étiquettes dans le décor
end

return LocaleFont
