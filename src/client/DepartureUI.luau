--!strict

-- Écran de départ d'une Fouille (maquette validée le 2026-12-27) : pendant que l'équipe se forme à la porte du Tombeau, le nom de la Fouille, les 3 étapes en images,
-- les 4 places, le temps avant le départ et « Quitter ». Pas de fenêtre. Le serveur forme l'équipe ; cet écran ne lit que les attributs qu'il publie
-- (ExpeditionState, ExpeditionQueuedAt, ExpeditionQueueCount) et n'envoie que ExpeditionLeave.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local BaseUI = require(script.Parent.BaseUI)
local ScreenFlow = require(script.Parent.ScreenFlow)
local DigKit = require(script.Parent.DigKit)
local DigLooks = require(ReplicatedStorage.Shared.Config.DigLooks)
local DigRules = require(ReplicatedStorage.Shared.DigRules)
local ExpeditionRules = require(ReplicatedStorage.Shared.ExpeditionRules)
local Icons = require(ReplicatedStorage.Shared.Config.Icons)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local PitRules = require(ReplicatedStorage.Shared.PitRules)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local new = BaseUI.new

local SLOTS = 4
local PIECES = 3 -- morceaux de la relique, dans les deux Fouilles (Config/Labyrinth)

local DepartureUI = {}

local player = Players.LocalPlayer

local function text(key: string, ...: any): string
	return Locale.get(player.LocaleId, key, ...)
end

function DepartureUI.start()
	local gui = new("ScreenGui", {
		Name = "DepartureGui",
		ResetOnSpawn = false,
		DisplayOrder = 18,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
		ClipToDeviceSafeArea = false,
	}, player:WaitForChild("PlayerGui"))
	-- Nommé « Dim » : la manette choisit « Quitter » toute seule (Gamepad).
	local dim = new("TextButton", {
		Name = "Dim",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, 400, 1, 400),
		BackgroundColor3 = Color3.fromRGB(15, 4, 4),
		BackgroundTransparency = 0.3,
		AutoButtonColor = false,
		Selectable = false,
		Text = "",
		Visible = false,
	}, gui)
	local cover = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -400, 1, -400),
		BackgroundTransparency = 1,
	}, dim)
	local board = new("Frame", {
		Name = "Board",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(1000, 490),
		BackgroundTransparency = 1,
	}, (DigKit.stage(gui, cover)))

	local strokes: { UIStroke } = {}
	local function label(parent: Instance, props: { [string]: any }, outline: number?): TextLabel
		local made, stroke = DigKit.text(parent, props, outline)
		table.insert(strokes, stroke)
		return made
	end
	local title = label(board, {
		Name = "Title",
		Position = UDim2.fromOffset(0, 24),
		Size = UDim2.new(1, 0, 0, 62),
		TextSize = 52,
		TextColor3 = Color3.fromRGB(255, 216, 96),
	}, 5)

	local goals: { ImageLabel } = {}
	for index, caption in { text("tomb.goal.pieces", PIECES), text("tomb.goal.puzzle"), text("tomb.goal.boss") } do
		local x = 100 + index * 200
		goals[index] = new("ImageLabel", {
			Name = "Goal" .. index,
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromOffset(x, 100),
			Size = UDim2.fromOffset(124, 124),
			BackgroundTransparency = 1,
			ScaleType = Enum.ScaleType.Fit,
		}, board)
		label(board, {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromOffset(x, 228),
			Size = UDim2.fromOffset(190, 30),
			TextSize = 25,
			Text = caption,
		})
	end

	local slots: { { icon: ImageLabel, name: TextLabel } } = {}
	for index = 1, SLOTS do
		local x = 500 + (index - (SLOTS + 1) / 2) * 100
		slots[index] = {
			icon = BaseUI.icon(board, "person", {
				Name = "Slot" .. index,
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.fromOffset(x, 280),
				Size = UDim2.fromOffset(66, 66),
			}),
			name = label(board, {
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.fromOffset(x, 348),
				Size = UDim2.fromOffset(98, 24),
				TextSize = 20,
			}),
		}
	end

	local leaving = label(board, {
		Name = "Leaving",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.fromOffset(528, 430),
		Size = UDim2.fromOffset(300, 44),
		TextSize = 33,
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	local quit = new("TextButton", {
		Name = "Leave",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(640, 430),
		Size = UDim2.fromOffset(170, 60),
		TextSize = 25,
		Text = text("tomb.leave"),
	}, board)
	BaseUI.skinButton(quit, "velours")
	quit.Activated:Connect(function()
		Remotes.get(Remotes.Names.ExpeditionLeave):FireServer()
	end)

	local siteId: any = nil
	Remotes.get(Remotes.Names.PitState).OnClientEvent:Connect(function(payload: any)
		if type(payload) == "table" then
			siteId = payload.site
		end
	end)
	-- La Fouille du Tombeau suit le site du Gouffre en cours.
	local function dress()
		local site = PitRules.getSite(siteId)
		local dig = if site ~= nil then DigRules.tombDigFor(site.wing) else nil
		local look = DigLooks.get(if dig ~= nil then dig.id else nil)
		title.Text = if dig ~= nil then text(dig.tombNameKey) else ""
		for index, name in { look.relic, "question", look.boss } do
			goals[index].Image = Icons.get(name)
		end
		for _, stroke in strokes do
			stroke.Color = look.outline
		end
	end

	local unblock: (() -> ())? = nil
	local function refresh()
		local queuedAt = player:GetAttribute("ExpeditionQueuedAt")
		local queued = player:GetAttribute("ExpeditionState") == "queued" and type(queuedAt) == "number"
		if queued then
			if not dim.Visible then
				dress()
			end
			local value = player:GetAttribute("ExpeditionQueueCount")
			local count = math.clamp(if type(value) == "number" then value else 1, 1, SLOTS)
			for index, slot in slots do
				local taken = index <= count
				slot.icon.ImageColor3 = if taken then Color3.new(1, 1, 1) else Color3.new(0, 0, 0)
				slot.icon.ImageTransparency = if taken then 0 else 0.5
				slot.name.Text =
					text(if index == 1 then "tomb.slot.you" elseif taken then "tomb.slot.player" else "tomb.slot.free")
			end
			leaving.Text =
				text("tomb.leaving", ExpeditionRules.queueLeft(queuedAt :: number, Workspace:GetServerTimeNow()))
		end
		dim.Visible = queued
		if queued and unblock == nil then
			unblock = ScreenFlow.block()
			ProximityPromptService.Enabled = false -- le bouton « Entrer » de la porte restait visible derrière
		elseif not queued and unblock ~= nil then
			unblock()
			unblock = nil
			ProximityPromptService.Enabled = true
		end
	end
	for _, name in { "ExpeditionState", "ExpeditionQueuedAt", "ExpeditionQueueCount" } do
		player:GetAttributeChangedSignal(name):Connect(refresh)
	end
	task.spawn(function()
		while gui.Parent ~= nil do
			if dim.Visible then
				refresh()
			end
			task.wait(0.25)
		end
	end)
	refresh()
end

return DepartureUI
