--!strict

-- (Placé dans les scripts du client : il démarre dès l'arrivée du joueur. Le déplacer dans ReplicatedFirst, avec un dossier ajouté au projet Rojo, le ferait démarrer un peu plus tôt encore.)
-- Écran de chargement, à CHAQUE lancement : il couvre l'écran dès l'arrivée du joueur (avant le premier affichage du jeu) et laisse le temps au jeu de charger les textures, les modèles
-- et les sons (ContentProvider:PreloadAsync) pour que rien n'apparaisse « en retard » ensuite. Il reste au moins MIN_SECONDS (un nom de jeu qu'on lit), au plus MAX_SECONDS (un chargement qui
-- traîne ne bloque jamais le joueur), puis s'efface en fondu. Les textes sont courts et en deux langues choisies d'après la langue du joueur (le module de traductions du jeu n'est pas encore
-- forcément arrivé ici, donc ce script est volontairement autonome). Affichage seulement : il n'envoie rien et ne décide de rien.

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

ReplicatedFirst:RemoveDefaultLoadingScreen()

local MIN_SECONDS = 2.5
local MAX_SECONDS = 25
local FADE_SECONDS = 0.5

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local french = string.sub(string.lower(player.LocaleId), 1, 2) == "fr"

local TEXTS = {
	loading = if french then "Chargement du musée..." else "Loading the museum...",
	tips = if french
		then {
			"Les reliques rares rapportent beaucoup plus de pièces.",
			"Pense à l'alarme : elle protège tes vitrines pendant une minute.",
			"Fais un Rebirth pour un bonus de revenu permanent.",
			"Complète un set du Catalogue pour gagner du revenu en plus.",
		}
		else {
			"Rare relics earn far more coins.",
			"Use the alarm: it protects your display cases for a minute.",
			"Rebirth for a permanent income bonus.",
			"Complete a Catalogue set for extra income.",
		},
}

local NAVY = Color3.fromRGB(11, 26, 46)
local GOLD = Color3.fromRGB(236, 206, 132)
local CREAM = Color3.fromRGB(243, 234, 214)
local TRACK = Color3.fromRGB(6, 15, 28)
local TEAL = Color3.fromRGB(31, 160, 144)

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

local title = Instance.new("TextLabel")
title.AnchorPoint = Vector2.new(0.5, 0.5)
title.Position = UDim2.fromScale(0.5, 0.36)
title.Size = UDim2.fromOffset(520, 70)
title.BackgroundTransparency = 1
title.Font = Enum.Font.GothamBlack
title.TextSize = 56
title.TextColor3 = GOLD
title.Text = "RELIC RUSH"
title.TextStrokeTransparency = 0.5
title.Parent = background

local status = Instance.new("TextLabel")
status.AnchorPoint = Vector2.new(0.5, 0.5)
status.Position = UDim2.fromScale(0.5, 0.52)
status.Size = UDim2.fromOffset(420, 26)
status.BackgroundTransparency = 1
status.Font = Enum.Font.GothamBold
status.TextSize = 20
status.TextColor3 = CREAM
status.Text = TEXTS.loading
status.Parent = background

local track = Instance.new("Frame")
track.AnchorPoint = Vector2.new(0.5, 0.5)
track.Position = UDim2.fromScale(0.5, 0.6)
track.Size = UDim2.fromOffset(380, 16)
track.BackgroundColor3 = TRACK
track.BorderSizePixel = 0
track.Parent = background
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
tip.Position = UDim2.fromScale(0.5, 0.72)
tip.Size = UDim2.fromOffset(560, 40)
tip.BackgroundTransparency = 1
tip.Font = Enum.Font.GothamMedium
tip.TextSize = 16
tip.TextWrapped = true
tip.TextColor3 = Color3.fromRGB(184, 200, 222)
tip.Text = TEXTS.tips[math.random(1, #TEXTS.tips)]
tip.Parent = background

-- Ce qu'il faut précharger : les images, maillages, textures et sons présents dans le monde, les interfaces et ReplicatedStorage, plus tous les identifiants d'actifs des configurations
-- (icônes, sons, modèles de reliques et d'ennemis) qui ne sont que du texte tant qu'aucun objet ne les affiche.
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

local function buildList(): { any }
	local list: { any } = {}
	for _, root in { workspace :: Instance, ReplicatedStorage, game:GetService("StarterGui") } do
		for _, descendant in root:GetDescendants() do
			if ASSET_CLASSES[descendant.ClassName] then
				table.insert(list, descendant)
			end
		end
	end
	local shared = ReplicatedStorage:FindFirstChild("Shared")
	local configs = shared and shared:FindFirstChild("Config")
	if configs ~= nil then
		local seen: { [string]: boolean } = {}
		for _, name in { "Icons", "Sounds", "RelicModels", "EnemyModels" } do
			local module = configs:FindFirstChild(name)
			if module ~= nil and module:IsA("ModuleScript") then
				local ok, result = pcall(require, module)
				if ok then
					collectAssets(result, if name == "Sounds" then "sound" else "image", name, list, seen, 0)
				end
			end
		end
	end
	return list
end

-- Tout le chargement est protégé : une erreur ne laisse JAMAIS l'écran affiché, et une minuterie de sécurité le détruit de toute façon (le joueur n'est jamais bloqué).
task.delay(MAX_SECONDS + 10, function()
	if gui.Parent ~= nil then
		gui:Destroy()
	end
end)

local function run()
	-- Attend que le jeu ait au moins fini son chargement de base (le monde peut arriver par morceaux).
	local waited = 0
	while not game:IsLoaded() and waited < 10 do
		waited += task.wait(0.1)
	end

	local list = buildList()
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
	for _, label in { title, status, tip } do
		TweenService:Create(label, fade, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	end
	TweenService:Create(track, fade, { BackgroundTransparency = 1 }):Play()
	TweenService:Create(trackStroke, fade, { Transparency = 1 }):Play()
	TweenService:Create(fill, fade, { BackgroundTransparency = 1 }):Play()
	task.wait(FADE_SECONDS + 0.1)
	gui:Destroy()
end

local ok = pcall(run)
if not ok and gui.Parent ~= nil then
	gui:Destroy()
end
