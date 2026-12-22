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

	-- Bouton du kit (ménage du HUD, 2026-12-20) : relief, contour, icône. Le kit met déjà un UIScale sur le bouton (effet d'appui) :
	-- l'échelle « petit écran » (comme HeistUI) va sur un cadre porteur.
	local holder = new("Frame", {
		Name = "InviteHolder",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 12, 1, BaseUI.leftStackBottom()),
		Size = UDim2.fromOffset(150, 44),
		BackgroundTransparency = 1,
	}, gui)
	local scale = new("UIScale", {}, holder)
	local button = new("TextButton", {
		Name = "Invite",
		Size = UDim2.fromScale(1, 1),
		TextSize = 16,
		TextWrapped = true,
		Text = Locale.get(player.LocaleId, "invite.button"),
	}, holder)
	BaseUI.skinButton(button, "vert")
	BaseUI.buttonIcon(button, "friends", 26, -75 + 22)
	BaseUI.insetText(button, 36)
	local function fit()
		scale.Scale = math.clamp(gui.AbsoluteSize.X / 1100, 0.68, 1)
		-- juste au-dessus de « Maison » (44 + 8 d'écart, à l'échelle)
		holder.Position = UDim2.new(0, 12, 1, BaseUI.leftStackBottom() - 52 * scale.Scale)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	BaseUI.onPreferredInputChanged(fit)
	fit()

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
