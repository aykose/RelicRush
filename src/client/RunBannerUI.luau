--!strict

-- Bandeaux d'événements pendant une expédition (module 10) : un cartouche couleur sable avec liseré d'or qui descend en haut de l'écran, reste quelques secondes puis s'efface
-- (« Explore le labyrinthe… », « Salle vaincue ! », « Trésor trouvé ! », « L'antre du boss est ouverte ! »). Le serveur envoie seulement une CLÉ de traduction par Notify
-- (préfixe « run. ») ; le client la traduit et l'affiche. Plusieurs événements d'affilée sont mis en file et passent l'un après l'autre. Placé sous la flèche de guidage (y = 118),
-- entre la carte (à gauche) et les boutons de combat (à droite), sans jamais les recouvrir : largeur = écran moins 472.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local EgyptUI = require(script.Parent.EgyptUI)
local Icons = require(ReplicatedStorage.Shared.Config.Icons)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local C = EgyptUI.Colors
local new = EgyptUI.new

local PREFIX = "run."
local SHOW_SECONDS = 3
local MAX_QUEUE = 4
local TOP = 118

local RunBannerUI = {}

local player = Players.LocalPlayer

function RunBannerUI.start()
	local gui = new("ScreenGui", {
		Name = "RunBannerGui",
		ResetOnSpawn = false,
		DisplayOrder = 8,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	}, player:WaitForChild("PlayerGui"))

	EgyptUI.registerGui(gui)
	local banner = new("Frame", {
		Name = "Banner",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, TOP - 14),
		Size = UDim2.new(1, -472, 0, 54),
		BackgroundColor3 = C.SAND,
		Visible = false,
	}, gui)
	new("UICorner", { CornerRadius = UDim.new(0, 14) }, banner)
	new("UIStroke", { Color = C.GOLD, Thickness = 2.5 }, banner)
	new("UISizeConstraint", { MinSize = Vector2.new(260, 54), MaxSize = Vector2.new(460, 54) }, banner)
	EgyptUI.vertical(banner, C.SAND_LIGHT, C.SAND_DARK)
	-- Scarabée 3D à gauche et frise de hiéroglyphes en bas du cartouche.
	EgyptUI.decor(new("ImageLabel", {
		Name = "Scarab",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 8, 0.5, 0),
		Size = UDim2.fromOffset(34, 34),
		BackgroundTransparency = 1,
		Image = Icons.get("eg_scarab"),
	}, banner))
	EgyptUI.decor(EgyptUI.gem(banner, 24, UDim2.new(0, 12, 0.5, 0)), true) -- thème Classique : la gemme d'origine
	EgyptUI.decor(new("ImageLabel", {
		Name = "Frieze",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 8, 1, -3),
		Size = UDim2.new(1, -70, 0, 7),
		BackgroundTransparency = 1,
		Image = Icons.get("tile_hiero"),
		ImageColor3 = C.GOLD_DARK,
		ImageTransparency = 0.35,
		ScaleType = Enum.ScaleType.Tile,
		TileSize = UDim2.fromOffset(28, 7),
	}, banner))
	local label = new("TextLabel", {
		Position = UDim2.fromOffset(44, 0),
		Size = UDim2.new(1, -56, 1, 0),
		BackgroundTransparency = 1,
		Font = Enum.Font.Antique,
		TextSize = 19,
		TextColor3 = C.INK,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, banner)

	local queue: { string } = {}
	local playing = false
	local function fade(transparency: number, seconds: number)
		TweenService:Create(banner, TweenInfo.new(seconds), { BackgroundTransparency = transparency }):Play()
		TweenService:Create(label, TweenInfo.new(seconds), { TextTransparency = transparency }):Play()
		for _, descendant in banner:GetDescendants() do
			if descendant:IsA("UIStroke") then
				TweenService:Create(descendant, TweenInfo.new(seconds), { Transparency = transparency }):Play()
			elseif descendant:IsA("ImageLabel") then
				TweenService:Create(descendant, TweenInfo.new(seconds), { ImageTransparency = transparency }):Play()
			elseif descendant:IsA("Frame") then
				TweenService:Create(descendant, TweenInfo.new(seconds), { BackgroundTransparency = transparency })
					:Play()
			end
		end
	end
	local function playNext()
		if playing then
			return
		end
		playing = true
		task.spawn(function()
			while #queue > 0 do
				local message = table.remove(queue, 1) :: string
				label.Text = message
				banner.Position = UDim2.new(0.5, 0, 0, TOP - 14)
				banner.Visible = true
				fade(1, 0)
				fade(0, 0.25)
				TweenService:Create(
					banner,
					TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
					{ Position = UDim2.new(0.5, 0, 0, TOP) }
				):Play()
				task.wait(SHOW_SECONDS)
				fade(1, 0.35)
				task.wait(0.4)
			end
			banner.Visible = false
			playing = false
		end)
	end

	Remotes.get(Remotes.Names.Notify).OnClientEvent:Connect(function(key: any)
		if type(key) ~= "string" or string.sub(key, 1, #PREFIX) ~= PREFIX then
			return
		end
		if #queue >= MAX_QUEUE then
			table.remove(queue, 1) -- le plus ancien saute : jamais une file qui s'allonge sans fin
		end
		table.insert(queue, Locale.get(player.LocaleId, key))
		playNext()
	end)

	-- Fin de l'expédition : plus de bandeau en suspens.
	player:GetAttributeChangedSignal("ExpeditionState"):Connect(function()
		if player:GetAttribute("ExpeditionState") ~= "inExpedition" then
			table.clear(queue)
			banner.Visible = false
		end
	end)
end

return RunBannerUI
