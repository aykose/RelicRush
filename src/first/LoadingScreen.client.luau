--!strict

-- ÉCRAN DE CHARGEMENT, à chaque lancement (refait le 2026-12-23). Placé dans ReplicatedFirst : Roblox l'envoie avant tout le reste, il couvre
-- l'écran dès l'arrivée. Il attend seulement l'ESSENTIEL (icônes, sons, modèles des reliques), 8 s au plus ; le reste (monstres des Fouilles,
-- décor) se charge ensuite, pendant que le joueur joue. Au moins MIN_SECONDS, puis fondu.
-- Il dit aussi que le jeu est en bêta. RÈGLE ROBLOX : aucun lien ni nom de réseau social dans le jeu ; on a seulement le droit d'envoyer vers la
-- page du jeu (create.roblox.com/docs/production/promotion/social-media-links). Le lien du serveur se met dans Creator Hub > Engagement > Social Links.
-- Script autonome (textes et couleurs ici) : les modules du jeu ne sont pas encore arrivés. Affichage seulement.

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

ReplicatedFirst:RemoveDefaultLoadingScreen()

local MIN_SECONDS = 2 -- choix du propriétaire (2026-12-30, avant : 5) : un nouveau joueur entre plus vite dans le jeu
local MAX_SECONDS = 8 -- après l'arrivée du jeu : on entre même si tout n'est pas chargé
local WAIT_LOADED = 20 -- s : attente maximum de l'arrivée du jeu lui-même
local FADE_SECONDS = 0.5

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local forced = if RunService:IsStudio() then ReplicatedStorage:GetAttribute("StudioLocale") else nil -- même essai que Config/Locale
local lang = string.sub(string.lower(if type(forced) == "string" then forced else player.LocaleId), 1, 2)

local ALL_TEXTS = {
	en = {
		loading = "Loading the museum...",
		beta = "BETA",
		betaInfo = "This game is in beta. Found a bug, got an idea? Use the “Bug/Idea” button in the Shop! Our community server is on the game's page.",
		tips = {
			"The deeper you dig in the Pit, the better the Gangues.",
			"A Gangue hides a relic: restore it in your Workshop.",
			"Rare relics earn far more coins.",
			"Rebirth for a permanent income bonus.",
			"Complete a Catalogue set for extra income.",
		},
	},
	fr = {
		loading = "Chargement du musée...",
		beta = "BÊTA",
		betaInfo = "Le jeu est en bêta. Un bug, une idée ? Dis-le-nous avec le bouton « Bug/Idée » de la Boutique ! Notre serveur communautaire est sur la page du jeu.",
		tips = {
			"Plus tu creuses profond dans le Gouffre, plus les Gangues sont intéressantes.",
			"Une Gangue cache une relique : restaure-la dans ton Atelier.",
			"Les reliques rares rapportent beaucoup plus de pièces.",
			"Fais un Rebirth pour un bonus de revenu permanent.",
			"Complète un set du Catalogue pour gagner du revenu en plus.",
		},
	},
	ru = {
		loading = "Загрузка музея...",
		beta = "БЕТА",
		betaInfo = "Игра в бета-версии. Нашёл баг, есть идея? Нажми кнопку «Баг/Идея» в Магазине! Наш сервер сообщества указан на странице игры.",
		tips = {
			"Чем глубже копаешь в Бездне, тем лучше Жеоды.",
			"В Жеоде спрятана реликвия: восстанови её в Мастерской.",
			"Редкие реликвии приносят намного больше монет.",
			"Перерождение даёт постоянный бонус к доходу.",
			"Собери набор в Каталоге и получай больше дохода.",
		},
	},
	pt = {
		loading = "Carregando o museu...",
		beta = "BETA",
		betaInfo = "O jogo está em beta. Achou um bug, teve uma ideia? Use o botão “Bug/Ideia” da Loja! Nosso servidor da comunidade está na página do jogo.",
		tips = {
			"Quanto mais fundo você cava no Abismo, melhores são os Geodos.",
			"Um Geodo esconde uma relíquia: restaure-a na sua Oficina.",
			"Relíquias raras rendem muito mais moedas.",
			"Faça Rebirth para um bônus de renda permanente.",
			"Complete um conjunto do Catálogo para ganhar mais renda.",
		},
	},
}
local TEXTS = (ALL_TEXTS :: any)[lang] or ALL_TEXTS.en

local NAVY = Color3.fromRGB(11, 26, 46)
local GOLD = Color3.fromRGB(236, 206, 132)
local CREAM = Color3.fromRGB(243, 234, 214)
local TRACK = Color3.fromRGB(6, 15, 28)
local TEAL = Color3.fromRGB(31, 160, 144)
local CARD = Color3.fromRGB(18, 42, 72)

local gui = Instance.new("ScreenGui")
gui.Name = "LoadingScreen"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.DisplayOrder = 1000
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = playerGui

local background = Instance.new("Frame")
background.Size = UDim2.fromScale(1, 1)
background.BackgroundColor3 = NAVY
background.BorderSizePixel = 0
background.Active = true -- avale les touches : rien ne se joue derrière
background.Parent = gui

-- Tout le contenu tient dans un cadre de 640 x 350 mis à l'échelle de l'écran (téléphone comme télévision).
local content = Instance.new("Frame")
content.AnchorPoint = Vector2.new(0.5, 0.5)
content.Position = UDim2.fromScale(0.5, 0.5)
content.Size = UDim2.fromOffset(640, 350)
content.BackgroundTransparency = 1
content.Parent = background
local contentScale = Instance.new("UIScale")
contentScale.Parent = content
local function fit()
	local size = gui.AbsoluteSize
	if size.X > 0 and size.Y > 0 then
		contentScale.Scale = math.clamp(math.min(size.X * 0.94 / 640, size.Y * 0.92 / 350), 0.4, 2)
	end
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
fit()

local title = Instance.new("TextLabel")
title.AnchorPoint = Vector2.new(0.5, 0.5)
title.Position = UDim2.fromOffset(320, 60)
title.Size = UDim2.fromOffset(520, 70)
title.BackgroundTransparency = 1
title.Font = Enum.Font.GothamBlack
title.TextSize = 56
title.TextColor3 = GOLD
title.Text = "RELIC RUSH"
title.TextStrokeTransparency = 0.5
title.Parent = content

local status = Instance.new("TextLabel")
status.AnchorPoint = Vector2.new(0.5, 0.5)
status.Position = UDim2.fromOffset(320, 124)
status.Size = UDim2.fromOffset(420, 26)
status.BackgroundTransparency = 1
status.Font = Enum.Font.GothamBold
status.TextSize = 20
status.TextColor3 = CREAM
status.Text = TEXTS.loading
status.Parent = content

local track = Instance.new("Frame")
track.AnchorPoint = Vector2.new(0.5, 0.5)
track.Position = UDim2.fromOffset(320, 156)
track.Size = UDim2.fromOffset(380, 16)
track.BackgroundColor3 = TRACK
track.BorderSizePixel = 0
track.Parent = content
local trackCorner = Instance.new("UICorner")
trackCorner.CornerRadius = UDim.new(0.5, 0)
trackCorner.Parent = track
local trackStroke = Instance.new("UIStroke")
trackStroke.Color = GOLD
trackStroke.Thickness = 2
trackStroke.Parent = track

local fill = Instance.new("Frame")
fill.Size = UDim2.fromScale(0, 1)
fill.BackgroundColor3 = TEAL
fill.BorderSizePixel = 0
fill.Parent = track
local fillCorner = Instance.new("UICorner")
fillCorner.CornerRadius = UDim.new(0.5, 0)
fillCorner.Parent = fill

local tip = Instance.new("TextLabel")
tip.AnchorPoint = Vector2.new(0.5, 0.5)
tip.Position = UDim2.fromOffset(320, 200)
tip.Size = UDim2.fromOffset(560, 40)
tip.BackgroundTransparency = 1
tip.Font = Enum.Font.GothamMedium
tip.TextSize = 16
tip.TextWrapped = true
tip.TextColor3 = Color3.fromRGB(184, 200, 222)
tip.Text = TEXTS.tips[math.random(1, #TEXTS.tips)]
tip.Parent = content

-- Carte « bêta » : étiquette dorée et message.
local card = Instance.new("Frame")
card.AnchorPoint = Vector2.new(0.5, 0)
card.Position = UDim2.fromOffset(320, 246)
card.Size = UDim2.fromOffset(600, 84)
card.BackgroundColor3 = CARD
card.BorderSizePixel = 0
card.Parent = content
local cardCorner = Instance.new("UICorner")
cardCorner.CornerRadius = UDim.new(0, 14)
cardCorner.Parent = card
local cardStroke = Instance.new("UIStroke")
cardStroke.Color = GOLD
cardStroke.Thickness = 2
cardStroke.Parent = card

local badge = Instance.new("TextLabel")
badge.AnchorPoint = Vector2.new(0, 0.5)
badge.Position = UDim2.new(0, 16, 0.5, 0)
badge.Size = UDim2.fromOffset(92, 40)
badge.BackgroundColor3 = GOLD
badge.Font = Enum.Font.GothamBlack
badge.TextSize = 24
badge.TextColor3 = NAVY
badge.Text = TEXTS.beta
badge.Parent = card
local badgeCorner = Instance.new("UICorner")
badgeCorner.CornerRadius = UDim.new(0, 10)
badgeCorner.Parent = badge

local info = Instance.new("TextLabel")
info.AnchorPoint = Vector2.new(0, 0.5)
info.Position = UDim2.new(0, 124, 0.5, 0)
info.Size = UDim2.new(1, -140, 1, -12)
info.BackgroundTransparency = 1
info.Font = Enum.Font.GothamBold
info.TextSize = 18
info.TextWrapped = true
info.TextXAlignment = Enum.TextXAlignment.Left
info.TextColor3 = CREAM
info.Text = TEXTS.betaInfo
info.Parent = card

-- Ce qu'on précharge. Essentiel : les identifiants des configurations Icons, Sounds et RelicModels (du texte tant qu'aucun objet ne les affiche).
-- Plus tard : les monstres (EnemyModels) et tout ce qui est posé dans le monde et ReplicatedStorage.
local ASSET_CLASSES = {
	MeshPart = true,
	SpecialMesh = true,
	Decal = true,
	Texture = true,
	SurfaceAppearance = true,
	Sound = true,
	ImageLabel = true,
	ImageButton = true,
}

-- Un identifiant d'actif en texte n'est pas préchargeable tel quel (Roblox répond « type d'actif incorrect ») : on crée un petit objet du bon type, jamais placé dans le jeu, qui le porte.
-- Sons -> Sound ; clés « mesh » -> SpecialMesh ; tout le reste (icônes, textures, atlas) -> ImageLabel.
local function assetHolder(id: string, kind: string, key: string): Instance
	if kind == "sound" then
		local sound = Instance.new("Sound")
		sound.SoundId = id
		return sound
	elseif string.find(string.lower(key), "mesh", 1, true) ~= nil then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshId = id
		return mesh
	end
	local image = Instance.new("ImageLabel")
	image.Image = id
	return image
end

local function collectAssets(
	value: any,
	kind: string,
	key: string,
	into: { any },
	seen: { [string]: boolean },
	depth: number
)
	if type(value) == "string" then
		local identity = kind .. ":" .. value
		if string.sub(value, 1, 13) == "rbxassetid://" and not seen[identity] then
			seen[identity] = true
			table.insert(into, assetHolder(value, kind, key))
		end
	elseif type(value) == "table" and depth < 6 then
		for childKey, child in value do
			collectAssets(child, kind, tostring(childKey), into, seen, depth + 1)
		end
	end
end

local function fromConfigs(names: { string }): { any }
	local list: { any } = {}
	local shared = ReplicatedStorage:WaitForChild("Shared", 10)
	local configs = shared and shared:WaitForChild("Config", 10)
	if configs == nil then
		return list
	end
	local seen: { [string]: boolean } = {}
	for _, name in names do
		local module = configs:WaitForChild(name, 5)
		if module ~= nil and module:IsA("ModuleScript") then
			local ok, result = pcall(require, module)
			if ok then
				collectAssets(result, if name == "Sounds" then "sound" else "image", name, list, seen, 0)
			end
		end
	end
	return list
end

local function fromWorld(): { any }
	local list: { any } = {}
	for _, root in { workspace :: Instance, ReplicatedStorage } do
		for _, descendant in root:GetDescendants() do
			if ASSET_CLASSES[descendant.ClassName] then
				table.insert(list, descendant)
			end
		end
	end
	return list
end

-- Le reste, sans écran : le joueur est déjà en train de jouer.
local function preloadLater()
	pcall(function()
		ContentProvider:PreloadAsync(fromConfigs({ "EnemyModels" }))
		ContentProvider:PreloadAsync(fromWorld())
	end)
end

-- Tout le chargement est protégé : une erreur ne laisse JAMAIS l'écran affiché, et une minuterie de sécurité le détruit de toute façon (le joueur n'est jamais bloqué).
task.delay(WAIT_LOADED + MAX_SECONDS + 10, function()
	if gui.Parent ~= nil then
		gui:Destroy()
	end
end)

local function run()
	-- Attend que le jeu ait au moins fini son chargement de base (le monde peut arriver par morceaux).
	local waited = 0
	while not game:IsLoaded() and waited < WAIT_LOADED do
		waited += task.wait(0.1)
	end

	local list = fromConfigs({ "Icons", "Sounds", "RelicModels" })
	local total = math.max(1, #list)
	local done = 0
	local finished = false
	task.spawn(function()
		pcall(function()
			ContentProvider:PreloadAsync(list, function()
				done += 1
			end)
		end)
		finished = true
		preloadLater()
	end)

	-- Barre : suit le préchargement réel, sans jamais reculer ni dépasser 95 % tant que ce n'est pas fini.
	local startedAt = os.clock()
	local shown = 0
	while true do
		local elapsed = os.clock() - startedAt
		local real = math.clamp(done / total, 0, 1)
		local target = if finished then 1 else math.min(real, 0.95)
		-- La barre ne se remplit pas plus vite que le temps minimum : elle ne saute pas à 100 % en un instant sur une connexion rapide.
		target = math.min(target, math.clamp(elapsed / MIN_SECONDS, 0, 1))
		shown = math.max(shown, shown + (target - shown) * 0.2)
		fill.Size = UDim2.fromScale(shown, 1)
		if (finished and elapsed >= MIN_SECONDS and shown > 0.98) or elapsed >= MAX_SECONDS then
			break
		end
		RunService.RenderStepped:Wait()
	end
	fill.Size = UDim2.fromScale(1, 1)

	-- Fondu de sortie puis destruction.
	local fade = TweenInfo.new(FADE_SECONDS, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(background, fade, { BackgroundTransparency = 1 }):Play()
	for _, label in { title, status, tip, badge, info } do
		TweenService:Create(label, fade, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	end
	TweenService:Create(track, fade, { BackgroundTransparency = 1 }):Play()
	for _, stroke in { trackStroke, cardStroke } do
		TweenService:Create(stroke, fade, { Transparency = 1 }):Play()
	end
	for _, frame in { card :: GuiObject, badge } do
		TweenService:Create(frame, fade, { BackgroundTransparency = 1 }):Play()
	end
	TweenService:Create(fill, fade, { BackgroundTransparency = 1 }):Play()
	task.wait(FADE_SECONDS + 0.1)
	gui:Destroy()
end

local ok = pcall(run)
if not ok and gui.Parent ~= nil then
	gui:Destroy()
end
