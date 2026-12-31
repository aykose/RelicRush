--!strict

-- Fenêtre de Roblox « ajouter aux favoris », une seule fois par compte : juste après la carte d'une relique Rare ou mieux, le joueur est content.
-- Jamais pendant le tutoriel ni sur la toute première relique (PitUI).

local AvatarEditorService = game:GetService("AvatarEditorService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Tutorial = require(ReplicatedStorage.Shared.Config.Tutorial)
local BaseUI = require(script.Parent.BaseUI)
local ScreenFlow = require(script.Parent.ScreenFlow)

local FavoritePrompt = {}

local player = Players.LocalPlayer
local offered = false

function FavoritePrompt.offer()
	local seen = player:GetAttribute("TutorialSeen")
	if
		offered
		or not BaseUI.tutorialDone()
		or type(seen) ~= "string"
		or table.find(string.split(seen, ","), Tutorial.favoriteId) ~= nil
	then
		return
	end
	offered = true
	ScreenFlow.show("favorite", function(done)
		AvatarEditorService.PromptSetFavoriteCompleted:Once(function(result: Enum.AvatarPromptResult)
			Remotes.get(Remotes.Names.TutorialHintSeen):FireServer(Tutorial.favoriteId, result.Name)
			done()
		end)
		local ok = pcall(function()
			AvatarEditorService:PromptSetFavorite(game.PlaceId, Enum.AvatarItemType.Asset, true)
		end)
		if not ok then
			done()
		end
	end, { priority = ScreenFlow.Priority.feedback, cover = true })
end

return FavoritePrompt
