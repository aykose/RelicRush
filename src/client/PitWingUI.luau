--!strict
-- SÉLECTEUR D'AILE du Gouffre (retour du propriétaire, 2026-12-22) : choisir l'Aile des reliques cachées dans ses Gangues, parmi les
-- Ailes débloquées, une fois par heure. L'autel au bord du Gouffre (PitAltarView) ouvre cette fenêtre. Le client n'envoie
-- que PitWing(aile) ; le serveur revalide tout (Aile débloquée, délai, WingRules.canChoose). L'état vient de PitMine (lootWing, wingReadyAt).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local WingRules = require(ReplicatedStorage.Shared.WingRules)
local BaseUI = require(script.Parent.BaseUI)
local ClassicUI = require(script.Parent.ClassicUI)

local C = BaseUI.Colors
local player = Players.LocalPlayer

local PitWingUI = {}

local WIDTH, HEIGHT = 520, 280
local TILE_W, TILE_H, GAP = 200, 150, 16

local function text(key: string, ...: any): string
	return Locale.get(player.LocaleId, key, ...)
end

local function new(className: string, props: { [string]: any }, parent: Instance?): any
	local instance = Instance.new(className)
	for key, value in props do
		(instance :: any)[key] = value
	end
	if parent ~= nil then
		instance.Parent = parent
	end
	return instance
end

local function clock(seconds: number): string
	local s = math.max(0, math.ceil(seconds))
	local m = math.floor(s / 60)
	return string.format("%d:%02d", m, s % 60)
end

local current = "Classic"
local changedEvent = Instance.new("BindableEvent")
PitWingUI.changed = changedEvent.Event -- l'Aile actuelle a changé (autel)
local readyAt = 0
local dim: TextButton? = nil
local tiles: Frame? = nil
local footer: TextLabel? = nil

function PitWingUI.wingName(wingId: string): string
	local wing = WingRules.get(wingId)
	return if wing ~= nil then text(wing.nameKey) else wingId
end

-- Les tuiles ne sont reconstruites que si l'état change (Ailes, Aile actuelle, délai en cours ou non) : un bouton détruit entre
-- l'appui et le relâchement perdrait le clic. Le compte à rebours ne touche qu'au texte du bas.
local signature = ""
local function render()
	local holder = tiles
	if holder == nil then
		return
	end
	local rebirths = tonumber(player:GetAttribute("Rebirths")) or 0
	local list = WingRules.unlocked(rebirths)
	local waiting = readyAt - Workspace:GetServerTimeNow()
	local line = footer
	if line ~= nil then
		line.Text = if waiting > 0 then text("pit.wing.wait", clock(waiting)) else text("pit.wing.hint")
	end
	local now = table.concat(list, ",") .. "|" .. current .. "|" .. tostring(waiting > 0)
	if now == signature then
		return
	end
	signature = now
	for _, child in holder:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	local tileWidth = math.min(TILE_W, (WIDTH - 72 - GAP * (#list - 1)) / #list) -- 3 Ailes et plus : tuiles plus étroites
	for index, wingId in list do
		local mine = wingId == current
		local tile = new("Frame", {
			Name = "Wing_" .. wingId,
			LayoutOrder = index,
			Size = UDim2.fromOffset(tileWidth, TILE_H),
			BackgroundColor3 = if mine then C.LAPIS_LIGHT else C.PARCH_LIGHT,
		}, holder)
		new("UICorner", { CornerRadius = UDim.new(0, 12) }, tile)
		new("UIStroke", {
			Color = if mine then C.GOLD else C.OUTLINE,
			Thickness = 3,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		}, tile)
		local name = new("TextLabel", {
			Position = UDim2.fromOffset(10, 14),
			Size = UDim2.new(1, -20, 0, 40),
			BackgroundTransparency = 1,
			Font = Enum.Font.FredokaOne,
			TextScaled = true,
			TextColor3 = C.TEXT,
			Text = PitWingUI.wingName(wingId),
		}, tile)
		new("UITextSizeConstraint", { MaxTextSize = 26 }, name)
		local button = new("TextButton", {
			Name = "Choose",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -14),
			Size = UDim2.new(1, -28, 0, 48),
			Font = Enum.Font.FredokaOne,
			TextSize = 18,
			Text = if mine then text("pit.wing.current") else text("pit.wing.choose"),
			AutoButtonColor = not mine,
		}, tile)
		BaseUI.skinButton(button, if mine then "bronze" else (if waiting > 0 then "bois" else "vert"))
		if not mine then
			button.Activated:Connect(function()
				BaseUI.playClick()
				Remotes.get(Remotes.Names.PitWing):FireServer(wingId)
			end)
		end
	end
end

-- Appelé par PitUI à chaque état personnel reçu.
function PitWingUI.update(lootWing: any, wingReadyAt: any)
	local before = current
	if type(lootWing) == "string" then
		current = lootWing
	end
	readyAt = if type(wingReadyAt) == "number" then wingReadyAt else 0
	if dim ~= nil and dim.Visible then
		render()
	end
	if current ~= before then
		changedEvent:Fire()
	end
end

function PitWingUI.current(): string
	return current
end

function PitWingUI.open()
	if dim ~= nil then
		dim.Visible = true
		render()
	end
end

function PitWingUI.start()
	local gui = new("ScreenGui", {
		Name = "PitWingGui",
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
		DisplayOrder = 16,
	}, player:WaitForChild("PlayerGui"))
	BaseUI.hideInExpedition(gui)
	local backdrop = new("TextButton", {
		Name = "Dim",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = C.BACKDROP,
		BackgroundTransparency = 0.25,
		AutoButtonColor = false,
		Text = "",
		Visible = false,
	}, gui)
	dim = backdrop
	local _, content, closeButton = ClassicUI.window(backdrop, {
		width = WIDTH,
		height = HEIGHT,
		title = text("pit.wing.caption"),
		icon = "eg_pyramid",
	})
	local holder = new("Frame", {
		Name = "Tiles",
		Position = UDim2.fromOffset(0, 20),
		Size = UDim2.new(1, 0, 0, TILE_H),
		BackgroundTransparency = 1,
	}, content)
	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		Padding = UDim.new(0, GAP),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, holder)
	tiles = holder
	local line = new("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -8),
		Size = UDim2.new(1, -32, 0, 40),
		BackgroundTransparency = 1,
		Font = Enum.Font.FredokaOne,
		TextSize = 15,
		TextWrapped = true,
		TextColor3 = C.INK_SOFT,
		Text = "",
	}, content)
	footer = line
	closeButton.Activated:Connect(function()
		backdrop.Visible = false
	end)
	local hudProxy =
		new("TextButton", { Name = "PitWingHudProxy", Visible = false, Size = UDim2.fromOffset(0, 0) }, gui)
	BaseUI.bindPanel("pitWing", backdrop, hudProxy, PitWingUI.open)
	-- Le compte à rebours avance tant que la fenêtre est ouverte.
	task.spawn(function()
		while true do
			task.wait(1)
			if backdrop.Visible and readyAt > Workspace:GetServerTimeNow() - 2 then
				render()
			end
		end
	end)
end

return PitWingUI
