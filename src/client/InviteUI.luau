--!strict

-- Bouton « Amis » (refonte 2026-12-19, section 8). Avec les Clubs (2027-01-01) il s'appelle « Club » et ouvre leur fenêtre, où l'on invite aussi
-- ses amis. L'invitation ouvre l'invitation Roblox officielle avec les données de lancement
-- « ref:<UserId> ». Le serveur (ReferralService) vérifie tout le reste (ami Roblox, nouveau joueur, 5 minutes de jeu, plafond du jour).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")

local BaseUI = require(script.Parent.BaseUI)
local ClubUI = require(script.Parent.ClubUI)
local Guide = require(script.Parent.Guide)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local ReferralRules = require(ReplicatedStorage.Shared.ReferralRules)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)

local new = BaseUI.new

local InviteUI = {}

local player = Players.LocalPlayer

function InviteUI.start()
	if not Settings.Features.referral then
		return
	end
	local gui = new("ScreenGui", {
		Name = "InviteGui",
		ResetOnSpawn = false,
		DisplayOrder = 5,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	}, player:WaitForChild("PlayerGui"))
	BaseUI.hideInExpedition(gui)

	local holder = BaseUI.stackLeft(gui, "InviteHolder", 2)
	local clubs = Settings.Features.clubs
	local round = BaseUI.roundButton(holder, {
		name = "Invite",
		kind = "bleu",
		icon = "friends",
		label = Locale.get(player.LocaleId, if clubs then "hud.club" else "hud.friends"),
	})
	ClubUI.claimableChanged:Connect(function(count: number)
		round.setBadge(if count > 0 then tostring(count) else nil)
	end)

	local function updateGuided()
		holder.Visible = Guide.shown("friends") -- pas pour un débutant
	end
	Guide.changed:Connect(updateGuided)
	updateGuided()

	local function inviteFriends()
		local options = Instance.new("ExperienceInviteOptions")
		options.LaunchData = ReferralRules.encode(player.UserId)
		options.PromptMessage = Locale.get(player.LocaleId, "invite.prompt")
		local ok, canInvite = pcall(function()
			return SocialService:CanSendGameInviteAsync(player)
		end)
		if ok and canInvite then
			pcall(function()
				SocialService:PromptGameInvite(player, options)
			end)
		end
	end
	round.button.Activated:Connect(function()
		if clubs then
			ClubUI.openInvite(inviteFriends)
		else
			inviteFriends()
		end
	end)
end

return InviteUI
