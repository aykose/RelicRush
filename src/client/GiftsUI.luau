--!strict

-- Bouton « Cadeaux » de la pile de gauche (2026-12-28, demande du propriétaire : trop de boutons au même endroit). UN bouton pour le cadeau du jour,
-- les cadeaux de jeu et la Route de Minuit : il ouvre une petite fenêtre, une carte par source, et chaque carte ouvre son écran.
-- La pastille compte ce qui est prêt. AFFICHAGE seulement : chaque écran donne son état par `status()`.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BaseUI = require(script.Parent.BaseUI)
local ClassicUI = require(script.Parent.ClassicUI)
local DailyUI = require(script.Parent.DailyUI)
local Guide = require(script.Parent.Guide)
local NewYearUI = require(script.Parent.NewYearUI)
local PlayGiftUI = require(script.Parent.PlayGiftUI)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)

local C = BaseUI.Colors
local new = BaseUI.new
local T = ClassicUI.Theme

local GiftsUI = {}

local player = Players.LocalPlayer

local CARD_W, CARD_H, GAP = 170, 176, 12

-- `status()` : nil = rien à montrer ; `ready` = une récompense attend ; `detail` = ligne sous le titre ; `call` = attire l'œil sans rien à prendre.
export type Status = { ready: boolean, detail: string, call: boolean? }
type Source = { panel: string, icon: string, title: string, special: boolean, status: () -> Status? }

local SOURCES: { Source } = {
	{ panel = "daily", icon = "gift", title = "daily.caption", special = false, status = DailyUI.status },
	{ panel = "playgift", icon = "chest", title = "playgift.caption", special = false, status = PlayGiftUI.status },
	{ panel = "newYear", icon = "clock", title = "newYear.title", special = true, status = NewYearUI.status },
}

local function text(key: string, ...: any): string
	return Locale.get(player.LocaleId, key, ...)
end

function GiftsUI.start()
	local gui = new("ScreenGui", {
		Name = "GiftsGui",
		ResetOnSpawn = false,
		DisplayOrder = 16,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	}, player:WaitForChild("PlayerGui"))
	BaseUI.hideInExpedition(gui)

	local holder = BaseUI.stackLeft(gui, "GiftsHolder", 3)
	holder.Visible = false
	local round = BaseUI.roundButton(holder, {
		name = "GiftsButton",
		kind = "laiton",
		icon = "gift",
		label = text("hud.gift"),
	})

	local dim = new("TextButton", {
		Name = "Dim",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = C.BACKDROP,
		BackgroundTransparency = 0.25,
		AutoButtonColor = false,
		Text = "",
		Visible = false,
	}, gui)
	local _, content, closeButton = ClassicUI.window(dim, {
		width = #SOURCES * CARD_W + (#SOURCES - 1) * GAP + 64,
		height = CARD_H + 86,
		title = text("gifts.title"),
		icon = "gift",
	})

	type Card = { frame: Frame, detail: TextLabel, button: TextButton, ready: boolean? }
	local cards: { Card } = {}
	for index, source in SOURCES do
		local frame =
			ClassicUI.card(content, if source.special then Color3.fromRGB(112, 62, 176) else T.card, source.special)
		frame.Name = "Card_" .. source.panel
		frame.Size = UDim2.fromOffset(CARD_W, CARD_H)
		local function line(y: number, size: number, color: Color3, value: string): TextLabel
			return BaseUI.fit(
				new("TextLabel", {
					Position = UDim2.fromOffset(8, y),
					Size = UDim2.new(1, -16, 0, size + 5),
					BackgroundTransparency = 1,
					Font = Enum.Font.FredokaOne,
					TextSize = size,
					TextColor3 = color,
					Text = value,
					ZIndex = 5,
				}, frame),
				11
			)
		end
		line(8, 18, C.SEPIA, text(source.title))
		BaseUI.icon(frame, source.icon, {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 34),
			Size = UDim2.fromOffset(62, 62),
			ZIndex = 5,
		})
		local detail = line(101, 17, C.TEXT, "")
		local button = new("TextButton", {
			Name = "Open",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -8),
			Size = UDim2.new(1, -20, 0, 38),
			TextSize = 18,
			Text = "",
			ZIndex = 5,
		}, frame)
		button.Activated:Connect(function()
			dim.Visible = false
			BaseUI.openPanel(source.panel)
		end)
		cards[index] = { frame = frame, detail = detail, button = button }
	end

	local function refreshCards()
		local shown = {}
		for index, source in SOURCES do
			local card, status = cards[index], source.status()
			card.frame.Visible = status ~= nil
			if status ~= nil then
				table.insert(shown, card)
				card.detail.Text = status.detail
				if card.ready ~= status.ready then -- pas à chaque seconde : le bouton ne change jamais pendant un clic
					card.ready = status.ready
					card.button.Text = text(if status.ready then "playgift.claim" else "gifts.open")
					BaseUI.skinButton(card.button, if status.ready then "vert" else "laiton")
				end
			end
		end
		local row = #shown * CARD_W + (#shown - 1) * GAP
		for index, card in shown do
			card.frame.Position = UDim2.new(0.5, (index - 1) * (CARD_W + GAP) - row / 2, 0, 20)
		end
	end

	local shownCount = -1
	local function refreshButton()
		local count, call = 0, false
		for _, source in SOURCES do
			local status = source.status()
			if status ~= nil then
				count += if status.ready then 1 else 0
				call = call or status.call == true
			end
		end
		Guide.setGiftReady(count > 0)
		holder.Visible = Guide.shown("g_gifts") and not BaseUI.anyPanelOpen()
		local key = if count > 0 then count elseif call then 0.5 else 0
		if key ~= shownCount then
			shownCount = key
			round.setBadge(if count > 0 then tostring(count) elseif call then "!" else nil)
			round.setQuiet(key == 0) -- rien à prendre : petit et discret
			BaseUI.aura(round.button, count > 0)
		end
	end

	local function open()
		refreshCards()
		dim.Visible = true
	end
	round.button.Activated:Connect(open)
	closeButton.Activated:Connect(function()
		dim.Visible = false
	end)
	-- Bouton fantôme : BaseUI force la visibilité des boutons enregistrés, celui-ci suit son propre état.
	local proxy = new("TextButton", { Name = "GiftsHudProxy", Visible = false, Size = UDim2.fromOffset(0, 0) }, gui)
	BaseUI.bindPanel("gifts", dim, proxy, open)
	BaseUI.panelsChanged:Connect(refreshButton)
	Guide.register("g_gifts", round.button)
	Guide.changed:Connect(refreshButton)
	player:GetAttributeChangedSignal("TutorialStep"):Connect(refreshButton)
	task.spawn(function()
		while gui.Parent ~= nil do
			refreshButton()
			if dim.Visible then
				refreshCards()
			end
			task.wait(1)
		end
	end)
end

return GiftsUI
