--!strict

-- Écran « Bon retour » : quand le joueur revient et que ses reliques ont rapporté un gros gain hors ligne, une fenêtre le met en scène (montant en grand, un seul bouton).
-- Les pièces sont DÉJÀ créditées par le serveur (EconomyService, attribut OfflineEarned) : cet écran est de l'affichage pur, il n'envoie rien. Un petit gain reste un simple message
-- (BuyUI) : seuil dans Settings.UI.welcomeBackMinCoins. L'attribut peut arriver avant ou après le démarrage de ce script : on le lit tout de suite ET on écoute son changement.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BaseUI = require(script.Parent.BaseUI)
local ScreenFlow = require(script.Parent.ScreenFlow)
local Format = require(ReplicatedStorage.Shared.Format)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)

local C = BaseUI.Colors
local new = BaseUI.new

local WelcomeBackUI = {}

local player = Players.LocalPlayer

local WIDTH = 420
local HEIGHT = 300

local function text(key: string, ...: any): string
	return Locale.get(player.LocaleId, key, ...)
end

function WelcomeBackUI.start()
	local gui = new("ScreenGui", {
		Name = "WelcomeBackGui",
		ResetOnSpawn = false,
		DisplayOrder = 19, -- au-dessus de la récompense de connexion (17) : on la voit juste après
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	}, player:WaitForChild("PlayerGui"))
	BaseUI.hideInExpedition(gui)

	local dim = new("TextButton", {
		Name = "Dim",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = C.BACKDROP,
		BackgroundTransparency = 0.25,
		AutoButtonColor = false,
		Text = "",
		Visible = false,
	}, gui)
	local _, content, closeButton = BaseUI.window(dim, {
		width = WIDTH,
		height = HEIGHT,
		title = text("welcomeBack.title"),
		icon = "gift",
		color = C.BLUE,
	})

	BaseUI.fit(new("TextLabel", {
		Position = UDim2.fromOffset(20, 8),
		Size = UDim2.new(1, -40, 0, 44),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 18,
		TextColor3 = C.INK_SOFT,
		TextWrapped = true,
		Text = text("welcomeBack.body"),
	}, content))

	BaseUI.icon(content, "coin", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0.5, -118, 0, 100),
		Size = UDim2.fromOffset(72, 72),
	})
	local amountLabel = BaseUI.fit(new("TextLabel", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0.5, -38, 0, 100),
		Size = UDim2.fromOffset(170, 64),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBlack,
		TextSize = 46,
		TextColor3 = C.BRASS_LIGHT,
		TextStrokeColor3 = C.OUTLINE,
		TextStrokeTransparency = 0.2,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, content))

	local okButton = new("TextButton", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -16),
		Size = UDim2.fromOffset(240, 58),
		Font = Enum.Font.GothamBlack,
		TextSize = 26,
		TextColor3 = C.TEXT,
		Text = text("welcomeBack.ok"),
	}, content)
	BaseUI.skinButton(okButton, "vert")

	local function close()
		dim.Visible = false
	end
	okButton.Activated:Connect(close)
	closeButton.Activated:Connect(close)

	local shown = false -- une seule fois par session
	local function check()
		local earned = player:GetAttribute("OfflineEarned")
		if shown or type(earned) ~= "number" or earned < Settings.UI.welcomeBackMinCoins then
			return
		end
		shown = true
		amountLabel.Text = "+" .. Format.number(earned)
		-- Un moment à la fois (ScreenFlow) : la fenêtre attend son tour, puis la suite attend qu'elle soit fermée.
		ScreenFlow.show("welcomeBack", function(done)
			dim.Visible = true
			ScreenFlow.untilHidden(dim, done)
		end, { priority = ScreenFlow.Priority.welcome, cover = true })
	end
	player:GetAttributeChangedSignal("OfflineEarned"):Connect(check)
	check()
end

return WelcomeBackUI
