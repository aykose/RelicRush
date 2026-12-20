--!strict

-- Bandeau du Tombeau (refonte, section 6). Affichage pur : le serveur envoie dans PitState les heures de fin (temps serveur partagé)
-- du Tombeau puis de l'Effondrement ; ce module ne fait que compter. Sans lui, le joueur ne savait ni combien de temps il restait
-- pour partir, ni pourquoi il ne pouvait plus creuser (vu le 2026-12-20). Placé sous le bandeau de la Nuit des Voleurs (HeistUI).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local BaseUI = require(script.Parent.BaseUI)
local ScreenFlow = require(script.Parent.ScreenFlow)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local PitRules = require(ReplicatedStorage.Shared.PitRules)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)

local C = BaseUI.Colors
local new = BaseUI.new

local TombUI = {}

local player = Players.LocalPlayer

local TOMB_COLOR = Color3.fromRGB(214, 150, 40) -- or chaud : Légendaire ou mieux à gagner
local COLLAPSE_COLOR = Color3.fromRGB(92, 70, 56) -- terre : le Gouffre se rebouche

local function text(key: string, ...: any): string
	return Locale.get(player.LocaleId, key, ...)
end

local function clock(seconds: number): string
	local total = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", total // 60, total % 60)
end

function TombUI.start()
	if not Settings.Features.pit then
		return
	end
	local gui = new("ScreenGui", {
		Name = "TombGui",
		ResetOnSpawn = false,
		DisplayOrder = 8,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	}, player:WaitForChild("PlayerGui"))
	BaseUI.hideInExpedition(gui) -- dans la partie elle-même, le compte à rebours ne sert à rien

	local banner = new("TextLabel", {
		Name = "Banner",
		AnchorPoint = Vector2.new(0.5, 0),
		-- Sous le bandeau de la Nuit (y 64, 60 px de haut) : les deux peuvent tomber en même temps.
		Position = UDim2.new(0.5, 0, 0, 132),
		Size = UDim2.fromOffset(500, 56),
		BackgroundColor3 = TOMB_COLOR,
		BackgroundTransparency = 0.05,
		Font = Enum.Font.GothamBlack,
		TextColor3 = Color3.new(1, 1, 1),
		TextScaled = true,
		Visible = false,
	}, gui)
	ScreenFlow.stack(banner, 4) -- pile du haut : sous les bandeaux d'ordre plus petit, jamais par-dessus (Tombeau)
	new("UICorner", { CornerRadius = UDim.new(0, 12) }, banner)
	new("UIPadding", {
		PaddingLeft = UDim.new(0, 14),
		PaddingRight = UDim.new(0, 14),
		PaddingTop = UDim.new(0, 6),
		PaddingBottom = UDim.new(0, 6),
	}, banner)
	new("UIStroke", { Color = C.OUTLINE, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, banner)
	new("UIStroke", { Color = Color3.fromRGB(70, 40, 10), Thickness = 2 }, banner) -- contour du texte
	new("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(190, 190, 190)),
	}, banner)
	new("UITextSizeConstraint", { MaxTextSize = 24 }, banner)
	-- Même mise à l'échelle que le bandeau de la Nuit (simulateur iPhone, 750 px de large).
	local scale = new("UIScale", {}, banner)
	local function fit()
		scale.Scale = math.clamp(gui.AbsoluteSize.X / 1100, 0.62, 1)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()

	local state: any = nil
	Remotes.get(Remotes.Names.PitState).OnClientEvent:Connect(function(payload: any)
		if type(payload) == "table" then
			state = payload
		end
	end)

	local shown: string? = nil
	task.spawn(function()
		while gui.Parent ~= nil do
			local phase, left = PitRules.tombPhase(state, Workspace:GetServerTimeNow())
			if phase == "open" then
				banner.BackgroundColor3 = TOMB_COLOR
				banner.Text = text("pit.tombBanner", clock(left))
			elseif phase == "collapse" then
				banner.BackgroundColor3 = COLLAPSE_COLOR
				banner.Text = text("pit.collapseBanner", clock(left))
			end
			banner.Visible = phase ~= nil
			if phase ~= shown then
				shown = phase
				if phase ~= nil then
					-- Apparition « pop » : une seule fois par changement de phase, jamais en boucle (guide de style).
					scale.Scale *= 0.8
					local goal = math.clamp(gui.AbsoluteSize.X / 1100, 0.62, 1)
					TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = goal }):Play()
				end
			end
			task.wait(0.5)
		end
	end)
end

return TombUI
