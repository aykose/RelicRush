--!strict

-- Messages pendant une Fouille (nouvel habillage le 2026-12-27) : une image, une ligne dorée et une ligne blanche, à contour sombre, SANS cadre, comme le reste de
-- l'interface des Fouilles. Le serveur envoie seulement une CLÉ de traduction et ses nombres par Notify (préfixe « run. »). Dans les textes, « \n » sépare le titre
-- de la seconde ligne. Plusieurs messages d'affilée passent l'un après l'autre. Placé sous la flèche de guidage, entre la carte et les boutons de combat.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local BaseUI = require(script.Parent.BaseUI)
local DigKit = require(script.Parent.DigKit)
local Icons = require(ReplicatedStorage.Shared.Config.Icons)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local new = BaseUI.new

local PREFIX = "run."
local SHOW_SECONDS = 2.8
local MAX_QUEUE = 4
local TOP = 116 -- repère de la scène (1000 × 490, voir DigKit)
local WIDTH = 540

type Message = { key: string, title: string, detail: string }

local RunBannerUI = {}

local player = Players.LocalPlayer

-- Image du message : celle de la Fouille en cours pour la relique, l'arme et le boss.
local function iconFor(key: string): string
	local look = DigKit.look()
	if string.sub(key, 1, 9) == "run.piece" then
		return look.relic
	elseif key == "run.puzzle.solved" or key == "run.treasure" then
		return "gem"
	elseif key == "run.puzzle.enter" then
		return "question"
	elseif key == "run.roomCleared" then
		return "check"
	elseif key == "run.bossOpen" then
		return look.boss
	end
	return look.power
end

function RunBannerUI.start()
	local gui = new("ScreenGui", {
		Name = "RunBannerGui",
		ResetOnSpawn = false,
		DisplayOrder = 8,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	}, player:WaitForChild("PlayerGui"))
	-- CanvasGroup : tout le message s'efface d'un bloc, contours compris.
	local banner = new("CanvasGroup", {
		Name = "Banner",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, TOP),
		Size = UDim2.fromOffset(WIDTH, 104),
		BackgroundTransparency = 1,
		Visible = false,
	}, DigKit.stage(gui))
	local row = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, banner)
	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 14),
	}, row)
	local icon = BaseUI.icon(row, "gem", { LayoutOrder = 1, Size = UDim2.fromOffset(78, 78) })
	local lines = new("Frame", {
		LayoutOrder = 2,
		Size = UDim2.fromOffset(0, 96),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
	}, row)
	new("UIListLayout", {
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 2),
	}, lines)
	local function line(order: number, size: number, color: Color3, outline: number): (TextLabel, UIStroke)
		local label, stroke = DigKit.text(lines, {
			LayoutOrder = order,
			Size = UDim2.fromOffset(0, size + 6),
			AutomaticSize = Enum.AutomaticSize.XY,
			TextSize = size,
			TextColor3 = color,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = "",
		}, outline)
		new("UISizeConstraint", { MaxSize = Vector2.new(WIDTH - 110, 96) }, label)
		return label, stroke
	end
	local title, titleStroke = line(1, 34, DigKit.GOLD, 4)
	local detail, detailStroke = line(2, 23, Color3.new(1, 1, 1), 3)
	DigKit.onLook(function()
		titleStroke.Color = DigKit.look().outline
		detailStroke.Color = DigKit.look().outline
	end)

	local queue: { Message } = {}
	local playing = false
	local function tween(seconds: number, style: Enum.EasingStyle, goal: { [string]: any })
		TweenService:Create(banner, TweenInfo.new(seconds, style, Enum.EasingDirection.Out), goal):Play()
	end
	local function playNext()
		if playing then
			return
		end
		playing = true
		task.spawn(function()
			while #queue > 0 do
				local message = table.remove(queue, 1) :: Message
				icon.Image = Icons.get(iconFor(message.key))
				title.Text = message.title
				detail.Text = message.detail
				detail.Visible = message.detail ~= ""
				banner.Position = UDim2.new(0.5, 0, 0, TOP - 24)
				banner.GroupTransparency = 1
				banner.Visible = true
				tween(0.3, Enum.EasingStyle.Back, { Position = UDim2.new(0.5, 0, 0, TOP), GroupTransparency = 0 })
				task.wait(SHOW_SECONDS)
				tween(0.3, Enum.EasingStyle.Sine, { GroupTransparency = 1 })
				task.wait(0.35)
			end
			banner.Visible = false
			playing = false
		end)
	end

	Remotes.get(Remotes.Names.Notify).OnClientEvent:Connect(function(key: any, ...: any)
		if type(key) ~= "string" or string.sub(key, 1, #PREFIX) ~= PREFIX then
			return
		end
		if #queue >= MAX_QUEUE then
			table.remove(queue, 1) -- le plus ancien saute : jamais une file qui s'allonge sans fin
		end
		local parts = string.split(Locale.get(player.LocaleId, key, ...), "\n")
		table.insert(queue, { key = key, title = parts[1], detail = parts[2] or "" })
		playNext()
	end)

	-- Fin de la Fouille (les cartes s'affichent) : plus de message en suspens.
	local function clearIfOver()
		if
			player:GetAttribute("ExpeditionState") ~= "inExpedition"
			or player:GetAttribute("ExpeditionEnding") == true
		then
			table.clear(queue)
			banner.Visible = false
		end
	end
	player:GetAttributeChangedSignal("ExpeditionState"):Connect(clearIfOver)
	player:GetAttributeChangedSignal("ExpeditionEnding"):Connect(clearIfOver)
end

return RunBannerUI
