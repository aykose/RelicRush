--!strict

-- TITRE DORÉ du Conservateur VIP : une petite plaque dorée « Conservateur VIP » flotte au-dessus de la tête de chaque joueur qui possède le passe VIP (il était promis par la description du passe
-- mais n'existait pas encore, décision du 2026-11-15). Purement cosmétique, aucun avantage de jeu. C'est de l'AFFICHAGE : il lit l'attribut « Pass_vip » que le serveur écrit sur chaque joueur
-- (MonetizationService, jamais relu), donc tout le monde voit les VIP. Léger pour les téléphones : une seule BillboardGui par VIP, visible jusqu'à MAX_DISTANCE studs, sans éclairage.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ClubBanner = require(script.Parent.ClubBanner)
local LocaleFont = require(script.Parent.LocaleFont)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)

local VipTagView = {}

local TAG_NAME = "VipTag"
local MAX_DISTANCE = 70 -- studs : la plaque s'efface au-delà
local GOLD = Color3.fromRGB(255, 204, 72)
local GOLD_DARK = Color3.fromRGB(120, 78, 12)

local localPlayer = Players.LocalPlayer

local function tagText(): string
	return Locale.get(localPlayer.LocaleId, "vip.tag") -- sans symbole : la police du jeu n'a pas les glyphes décoratifs (ils s'affichent comme des carrés)
end

-- Titre d'event (attribut « EventTitle », NewYearService), au-dessus de la plaque VIP.
local TITLE_NAME = "EventTitleTag"
local TITLE_COLOR = Color3.fromRGB(196, 160, 255)

local CLUB_NAME = "ClubTag" -- tag de son Club (attributs « ClubTag » et « ClubName », ClubService), le plus haut
local FIRST_HEIGHT, STEP = 2.8, 0.8 -- studs : les plaques se suivent sans trou

local function removeTag(character: Model?, name: string)
	if character == nil then
		return
	end
	local head = character:FindFirstChild("Head")
	local existing = if head ~= nil then head:FindFirstChild(name) else nil
	if existing ~= nil then
		existing:Destroy()
	end
end

local function addTag(character: Model, name: string, text: string, height: number, color: Color3)
	local head = character:FindFirstChild("Head")
	if head == nil or not head:IsA("BasePart") or head:FindFirstChild(name) ~= nil then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = name
	gui.Adornee = head
	gui.Size = UDim2.fromOffset(200, 28)
	gui.StudsOffsetWorldSpace = Vector3.new(0, height, 0)
	gui.AlwaysOnTop = false
	gui.MaxDistance = MAX_DISTANCE
	gui.LightInfluence = 0
	gui.ResetOnSpawn = false
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextSize = 20
	label.TextColor3 = color
	label.TextStrokeColor3 = GOLD_DARK
	label.TextStrokeTransparency = 0.25
	label.Text = text
	LocaleFont.playerText(label)
	label.Parent = gui
	gui.Parent = head
end

-- Met la plaque de ce joueur à jour : présente si et seulement s'il possède le VIP et que son personnage existe.
local function refresh(player: Player)
	local character = player.Character
	if character == nil then
		return
	end
	local height = FIRST_HEIGHT
	local function show(name: string, text: string?, color: Color3)
		removeTag(character, name)
		if text ~= nil then
			addTag(character, name, text, height, color)
			height += STEP
		end
	end
	show(TAG_NAME, if player:GetAttribute("Pass_vip") == true then tagText() else nil, GOLD)
	local title = player:GetAttribute("EventTitle")
	show(
		TITLE_NAME,
		if type(title) == "string" then Locale.get(localPlayer.LocaleId, "cosmetic." .. title) else nil,
		TITLE_COLOR
	)
	local tag, club = player:GetAttribute("ClubTag"), player:GetAttribute("ClubName")
	if type(tag) == "string" and type(club) == "string" then
		show(CLUB_NAME, `[{tag}]`, ClubBanner.textColor(club, tag))
	else
		show(CLUB_NAME, nil, GOLD)
	end
end

local function watch(player: Player)
	for _, name in { "Pass_vip", "EventTitle", "ClubTag" } do
		player:GetAttributeChangedSignal(name):Connect(function()
			refresh(player)
		end)
	end
	player.CharacterAdded:Connect(function(character)
		-- La tête peut arriver après le personnage : on attend un court instant, puis on pose la plaque.
		character:WaitForChild("Head", 5)
		refresh(player)
	end)
	refresh(player)
end

function VipTagView.start()
	for _, player in Players:GetPlayers() do
		task.spawn(watch, player)
	end
	Players.PlayerAdded:Connect(watch)
end

return VipTagView
