--!strict

-- Bouton « Inviter des amis » (refonte 2026-12-19, section 8) : ouvre l'invitation Roblox officielle avec les données de lancement
-- « ref:<UserId> ». Le serveur (ReferralService) vérifie tout le reste (ami Roblox, nouveau joueur, 5 minutes de jeu, plafond du jour).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")

local BaseUI = require(script.Parent.BaseUI)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local ReferralRules = require(ReplicatedStorage.Shared.ReferralRules)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)

local C = BaseUI.Colors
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

	local button = new("TextButton", {
		Name = "Invite",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 12, 1, -150),
		Size = UDim2.fromOffset(170, 48),
		BackgroundColor3 = C.FOREST,
		Font = Enum.Font.GothamBlack,
		TextColor3 = C.INK,
		TextScaled = true,
		Text = Locale.get(player.LocaleId, "invite.button"),
	}, gui)
	new("UICorner", { CornerRadius = UDim.new(0, 14) }, button)
	new("UIStroke", { Color = C.OUTLINE, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, button)
	new("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, button)

	button.Activated:Connect(function()
		BaseUI.playClick()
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
	end)
end

return InviteUI
