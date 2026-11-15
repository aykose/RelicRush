--!strict

-- Plaque « RÉSERVE » : la liste des reliques gagnées qui attendent une vitrine libre (jamais perdues : le serveur les pose tout seul dès qu'une vitrine se libère). C'est de l'AFFICHAGE :
-- tout vient de l'attribut ReserveItems écrit par le serveur (« relique|mutation » séparés par « ; ») ; le client n'envoie rien. Un petit bouton rond avec le nombre de reliques en attente
-- apparaît à droite de l'écran tant que la réserve n'est pas vide (comme le bouton cadeau) ; il ouvre la fenêtre.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BaseUI = require(script.Parent.BaseUI)
local ConveyorView = require(script.Parent.ConveyorView)
local Format = require(ReplicatedStorage.Shared.Format)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)

local C = BaseUI.Colors
local new = BaseUI.new

local ROW_HEIGHT = 54

local ReserveUI = {}

local player = Players.LocalPlayer

local function text(key: string, ...: any): string
	return Locale.get(player.LocaleId, key, ...)
end

type Entry = { itemId: string, mutationId: string?, name: string, color: Color3, income: number }

-- Lit l'attribut ReserveItems : « item|mutation;item|mutation ». Une entrée illisible ou inconnue est ignorée (jamais d'erreur d'affichage).
local function collect(): { Entry }
	local list: { Entry } = {}
	local raw = player:GetAttribute("ReserveItems")
	if type(raw) ~= "string" or raw == "" then
		return list
	end
	for chunk in string.gmatch(raw, "[^;]+") do
		local itemId, mutation = string.match(chunk, "^([^|]*)|(.*)$")
		if itemId ~= nil and itemId ~= "" then
			local mutationId = if mutation ~= nil and mutation ~= "" then mutation else nil
			local description = ConveyorView.describe({ itemId = itemId, mutationId = mutationId })
			if description ~= nil then
				table.insert(list, {
					itemId = itemId,
					mutationId = mutationId,
					name = description.name,
					color = description.color,
					income = description.income,
				})
			end
		end
	end
	return list
end

function ReserveUI.start()
	local gui = new("ScreenGui", {
		Name = "ReserveGui",
		ResetOnSpawn = false,
		DisplayOrder = 17,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	}, player:WaitForChild("PlayerGui"))
	BaseUI.hideInExpedition(gui)

	-- Petit bouton rond (un sac) avec le nombre de reliques en attente. Visible seulement quand la réserve n'est pas vide et que la fenêtre est fermée.
	local button = new("TextButton", {
		Name = "ReserveButton",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -84, 0, 288),
		Size = UDim2.fromOffset(56, 56),
		Text = "",
		Visible = false,
	}, gui)
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, button) -- avant skinButton : il garde ce coin rond
	BaseUI.skinButton(button, "bronze")
	BaseUI.icon(button, "bag", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.7, 0.7),
	})
	local badge = new("TextLabel", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 4, 0, -4),
		Size = UDim2.fromOffset(24, 24),
		BackgroundColor3 = C.BORDEAUX_LIGHT,
		Font = Enum.Font.GothamBold,
		TextSize = 14,
		TextColor3 = C.TEXT,
		Text = "0",
	}, button)
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, badge)
	BaseUI.brass(badge, 1)

	local dim = new("TextButton", {
		Name = "Dim",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = C.BACKDROP,
		BackgroundTransparency = 0.12,
		AutoButtonColor = false,
		Text = "",
		Visible = false,
	}, gui)
	local _, content, closeButton = BaseUI.window(dim, {
		width = 560,
		height = 340,
		title = text("ui.reserve"),
		icon = "bag",
		color = C.FOREST,
	})
	new("TextLabel", {
		Position = UDim2.fromOffset(20, 6),
		Size = UDim2.new(1, -40, 0, 36),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 14,
		TextWrapped = true,
		TextColor3 = C.SEPIA,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		Text = text("ui.reserve.hint"),
	}, content)
	local list = new("ScrollingFrame", {
		Position = UDim2.fromOffset(16, 46),
		Size = UDim2.new(1, -32, 1, -58),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 5,
		ScrollBarImageColor3 = C.OUTLINE,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
	}, content)
	new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, list)
	local empty = new("TextLabel", {
		Position = UDim2.fromOffset(20, 100),
		Size = UDim2.new(1, -40, 0, 40),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 18,
		TextColor3 = C.MUTED,
		Text = text("ui.reserve.empty"),
		Visible = false,
	}, content)

	local function render()
		local entries = collect()
		for _, child in list:GetChildren() do
			if child:IsA("Frame") then
				child:Destroy()
			end
		end
		empty.Visible = #entries == 0
		for index, entry in entries do
			local row = new("Frame", {
				LayoutOrder = index,
				Size = UDim2.new(1, -8, 0, ROW_HEIGHT),
				BackgroundColor3 = C.PARCH_LIGHT,
			}, list)
			new("UICorner", { CornerRadius = UDim.new(0, 10) }, row)
			new("UIStroke", { Color = entry.color, Thickness = 2 }, row)
			new("TextLabel", {
				Position = UDim2.fromOffset(10, 4),
				Size = UDim2.new(1, -20, 0, 24),
				BackgroundTransparency = 1,
				Font = Enum.Font.GothamBold,
				TextSize = 17,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextTruncate = Enum.TextTruncate.AtEnd,
				TextColor3 = entry.color,
				Text = entry.name,
			}, row)
			new("TextLabel", {
				Position = UDim2.fromOffset(10, 29),
				Size = UDim2.new(1, -20, 0, 20),
				BackgroundTransparency = 1,
				Font = Enum.Font.GothamMedium,
				TextSize = 14,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextColor3 = C.INK_SOFT,
				Text = text("ui.perSecond", Format.number(entry.income)) .. "  ·  " .. text("ui.reserve.waiting"),
			}, row)
		end
	end

	local function refreshButton()
		local count = tonumber(player:GetAttribute("ReserveCount")) or 0
		badge.Text = tostring(count)
		button.Visible = count > 0 and not dim.Visible
	end

	local function refresh()
		render()
		refreshButton()
	end

	closeButton.Activated:Connect(function()
		dim.Visible = false
	end)
	local function open()
		dim.Visible = true
		refresh()
	end
	button.Activated:Connect(open)
	-- Enregistrement auprès de BaseUI (la fenêtre se ferme avec les autres panneaux) ; bouton FANTÔME : le vrai bouton se cache tout seul quand la réserve est vide.
	local hudProxy =
		new("TextButton", { Name = "ReserveHudProxy", Visible = false, Size = UDim2.fromOffset(0, 0) }, gui)
	BaseUI.bindPanel("reserve", dim, hudProxy, open)
	dim:GetPropertyChangedSignal("Visible"):Connect(refreshButton)
	for _, name in { "ReserveCount", "ReserveItems" } do
		player:GetAttributeChangedSignal(name):Connect(refresh)
	end
	refresh()
end

return ReserveUI
