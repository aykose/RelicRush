--!strict

-- Atelier de restauration VISIBLE dans les musées (2026-12-19). Le serveur (PitService) écrit sur chaque musée l'attribut « Workshop »
-- (JSON : tables achetées, Gangues en attente, travaux en cours avec taille, début et durée) et « WorkshopReveal » (reliques sorties).
-- Ce module dessine, pour les musées proches seulement (performance mobile), les tables au fond du musée : la Gangue posée se fissure
-- de lumière à mesure que le temps passe, une brosse la nettoie, une barre montre le temps restant. À la fin, la croûte éclate et la
-- relique apparaît au-dessus de la table, pour le propriétaire ET les visiteurs. Rien ici ne décide de quoi que ce soit : affichage seul.

local HttpService = game:GetService("HttpService")
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local RelicInfo = require(ReplicatedStorage.Shared.RelicInfo)
local Restore = require(ReplicatedStorage.Shared.Config.Restore)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local Sounds = require(ReplicatedStorage.Shared.Config.Sounds)

local BaseUI = require(script.Parent.BaseUI)
local ConveyorView = require(script.Parent.ConveyorView)
local ModelView = require(script.Parent.ModelView)

local WorkshopView = {}

local player = Players.LocalPlayer

-- Disposition dans le repère du sol du musée (x à droite, z vers le fond) : deux tables de chaque côté du passage vers la salle des
-- coffres (ouverture du mur du fond entre x = -7 et 7), entre les vitrines (z < 11) et le mur du fond.
local STATION_X = { -24.5, -14, 14, 24.5 }
local FROM_BACK = 9 -- studs entre le centre des tables et le bord arrière du sol
local TOP_HEIGHT = 3.4 -- dessus de la table au-dessus du sol
local BUILD_RANGE = 120 -- on construit l'Atelier d'un musée quand on s'en approche...
local DROP_RANGE = 160 -- ... et on le détruit quand on s'en éloigne
local ANIMATE_RANGE = 70 -- brosse et rotation animées seulement de près
local LEAVE_GRACE = 1.2 -- s : une Gangue partie sans relique annoncée (musée plein) s'efface après ce délai

local GANGUE_STUDS: { [string]: number } = { small = 1.5, medium = 2.1, large = 2.8, huge = 3.6 }

local WOOD = Color3.fromRGB(122, 78, 46)
local WOOD_DARK = Color3.fromRGB(84, 52, 30)
local BRASS = Color3.fromRGB(214, 168, 72)
local FELT = Color3.fromRGB(28, 74, 52)
local CLOTH = Color3.fromRGB(110, 28, 36) -- velours bordeaux des murs du musée
local CRUST = { Color3.fromRGB(112, 94, 76), Color3.fromRGB(96, 80, 64), Color3.fromRGB(132, 110, 86) }
local GLOW = Color3.fromRGB(255, 214, 120)

type Job = { id: string, k: number, s: string, a: number, d: number }
type State = { t: number, w: number, jobs: { Job } }
type Reveal = { id: string, i: string, m: string? }

type Gangue = {
	id: string,
	job: Job,
	model: Model,
	core: BasePart,
	crust: { BasePart },
	cracks: { BasePart },
	coreSize: Vector3,
	light: PointLight,
	sparkle: ParticleEmitter,
	brush: Model,
	leavingSince: number?,
	busy: boolean, -- animation de fin en cours
}

type Station = {
	index: number,
	top: CFrame, -- centre du dessus de la table, face vers l'avant du musée
	model: Model,
	cover: Model?,
	job: Job?,
	gangue: Gangue?,
	details: Model,
	gui: BillboardGui,
	fill: Frame,
	label: TextLabel,
}

type Museum = {
	model: Model,
	folder: Model,
	stations: { Station },
	waiting: { TextLabel },
	reveals: { [string]: Reveal },
	lastSerial: number,
	connections: { RBXScriptConnection },
}

local root: Folder
local museums: { [Model]: Museum } = {}

local function text(key: string, ...: any): string
	return Locale.get(player.LocaleId, key, ...)
end

local function part(props: { [string]: any }, parent: Instance): BasePart
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for key, value in props do
		(p :: any)[key] = value
	end
	p.Parent = parent
	return p
end

local function hash(id: string): number
	local h = 7
	for i = 1, #id do
		h = (h * 31 + string.byte(id, i)) % 2147483647
	end
	return h
end

local function formatTime(seconds: number): string
	local s = math.max(0, math.ceil(seconds))
	if s >= 3600 then
		return string.format("%d:%02d:%02d", s // 3600, (s % 3600) // 60, s % 60)
	end
	return string.format("%d:%02d", s // 60, s % 60)
end

local function floorOf(model: Model): BasePart?
	local floor = model:FindFirstChild("Floor")
	return if floor ~= nil and floor:IsA("BasePart") then floor else nil
end

local function decode(raw: any): any
	if type(raw) ~= "string" then
		return nil
	end
	local ok, value = pcall(HttpService.JSONDecode, HttpService, raw)
	return if ok then value else nil
end

-- Établi : plateau, pieds, tapis de feutre, liseré de laiton, lampe-loupe allumée et quelques outils. Environ 15 pièces.
local function buildBench(top: CFrame, parent: Instance): Model
	local bench = Instance.new("Model")
	bench.Name = "Bench"
	local board = part({
		Name = "Top",
		Size = Vector3.new(7, 0.6, 4),
		CFrame = top * CFrame.new(0, -0.3, 0),
		Material = Enum.Material.WoodPlanks,
		Color = WOOD,
		CanCollide = true,
	}, bench)
	bench.PrimaryPart = board
	for _, corner in { Vector2.new(-3.1, -1.6), Vector2.new(3.1, -1.6), Vector2.new(-3.1, 1.6), Vector2.new(3.1, 1.6) } do
		part({
			Size = Vector3.new(0.5, TOP_HEIGHT - 0.6, 0.5),
			CFrame = top * CFrame.new(corner.X, -0.6 - (TOP_HEIGHT - 0.6) / 2, corner.Y),
			Material = Enum.Material.Wood,
			Color = WOOD_DARK,
			CanCollide = true,
		}, bench)
	end
	part({
		Size = Vector3.new(6.4, 0.3, 3.4),
		CFrame = top * CFrame.new(0, -TOP_HEIGHT + 0.9, 0),
		Material = Enum.Material.WoodPlanks,
		Color = WOOD_DARK,
	}, bench)
	part({
		Size = Vector3.new(7.1, 0.25, 0.2),
		CFrame = top * CFrame.new(0, -0.15, -2.05),
		Material = Enum.Material.Metal,
		Color = BRASS,
	}, bench)
	-- Détails du dessus (tapis, lampe, outils) : retirés quand la table est bâchée (verrouillée).
	local details = Instance.new("Model")
	details.Name = "Details"
	details.Parent = bench
	part({
		Size = Vector3.new(4.6, 0.06, 3),
		CFrame = top * CFrame.new(0, 0.03, 0),
		Material = Enum.Material.Fabric,
		Color = FELT,
	}, details)
	-- Lampe-loupe : mât au coin arrière droit, bras au-dessus du tapis, tête qui éclaire la Gangue.
	part({
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(4.2, 0.22, 0.22),
		CFrame = top * CFrame.new(2.9, 2.1, 1.5) * CFrame.Angles(0, 0, math.pi / 2),
		Material = Enum.Material.Metal,
		Color = BRASS,
	}, details)
	part({
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(2.6, 0.18, 0.18),
		CFrame = top * CFrame.new(1.7, 4.1, 1) * CFrame.Angles(0, math.rad(25), 0),
		Material = Enum.Material.Metal,
		Color = BRASS,
	}, details)
	local head = part({
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.5, 1.4, 1.4),
		CFrame = top * CFrame.new(0.4, 3.9, 0.5) * CFrame.Angles(0, 0, math.pi / 2),
		Material = Enum.Material.Metal,
		Color = BRASS,
	}, details)
	local bulb = part({
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.1, 1.1, 1.1),
		CFrame = head.CFrame * CFrame.new(-0.26, 0, 0),
		Material = Enum.Material.Neon,
		Color = Color3.fromRGB(255, 236, 190),
	}, details)
	local spot = Instance.new("SpotLight")
	spot.Face = Enum.NormalId.Left -- l'axe du cylindre est X : la face gauche regarde vers le bas
	spot.Angle = 70
	spot.Range = 16
	spot.Brightness = 4
	spot.Color = Color3.fromRGB(255, 226, 170)
	spot.Shadows = false
	spot.Parent = bulb
	-- Lumière douce devant l'établi (2026-12-23) : sous la mezzanine, le joueur et sa trouvaille étaient dans le noir.
	local front = part(
		{ Size = Vector3.one, CFrame = top * CFrame.new(0, 6.5, -8), Transparency = 1, CastShadow = false },
		details
	)
	local fill = Instance.new("PointLight")
	fill.Range = 24
	fill.Brightness = 1
	fill.Color = Color3.fromRGB(255, 205, 150)
	fill.Shadows = false
	fill.Parent = front
	-- Outils posés : un petit marteau de restaurateur et une boîte de pinceaux.
	part({
		Size = Vector3.new(1.3, 0.14, 0.14),
		CFrame = top * CFrame.new(-2.6, 0.1, -1.1) * CFrame.Angles(0, math.rad(20), 0),
		Material = Enum.Material.Wood,
		Color = WOOD_DARK,
	}, details)
	part({
		Size = Vector3.new(0.35, 0.3, 0.3),
		CFrame = top * CFrame.new(-2.05, 0.15, -1.3) * CFrame.Angles(0, math.rad(20), 0),
		Material = Enum.Material.Metal,
		Color = Color3.fromRGB(90, 92, 98),
	}, details)
	part({
		Size = Vector3.new(0.9, 0.7, 0.9),
		CFrame = top * CFrame.new(-2.7, 0.35, 1.2),
		Material = Enum.Material.Wood,
		Color = WOOD,
	}, details)
	for i = 1, 3 do
		part({
			Size = Vector3.new(0.12, 1, 0.12),
			CFrame = top * CFrame.new(-2.9 + i * 0.15, 0.9, 1.2) * CFrame.Angles(0, 0, math.rad(-10 + i * 7)),
			Material = Enum.Material.Wood,
			Color = Color3.fromRGB(196, 150, 96),
		}, details)
	end
	bench.Parent = parent
	return bench
end

-- Table pas encore achetée : bâche de velours bordeaux (la couleur des murs du musée) tombant sur trois côtés, galon de laiton,
-- cadenas et mention « Table verrouillée » sur le pan avant.
local function buildCover(top: CFrame, parent: Instance): Model
	local cover = Instance.new("Model")
	cover.Name = "Cover"
	part({
		Size = Vector3.new(7.3, 0.5, 4.3),
		CFrame = top * CFrame.new(0, -0.05, 0),
		Material = Enum.Material.Fabric,
		Color = CLOTH,
	}, cover)
	local front = part({
		Size = Vector3.new(7.3, 2, 0.12),
		CFrame = top * CFrame.new(0, -1.2, -2.2),
		Material = Enum.Material.Fabric,
		Color = CLOTH,
	}, cover)
	for _, side in { -1, 1 } do
		part({
			Size = Vector3.new(0.12, 2, 4.3),
			CFrame = top * CFrame.new(side * 3.65, -1.2, 0),
			Material = Enum.Material.Fabric,
			Color = CLOTH,
		}, cover)
	end
	part({
		Size = Vector3.new(7.34, 0.18, 0.16),
		CFrame = top * CFrame.new(0, -2.1, -2.22),
		Material = Enum.Material.Metal,
		Color = BRASS,
	}, cover)
	part({
		Size = Vector3.new(0.6, 0.55, 0.2),
		CFrame = top * CFrame.new(0, 0.45, -1.2),
		Material = Enum.Material.Metal,
		Color = BRASS,
	}, cover)
	part({
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.12, 0.5, 0.5),
		CFrame = top * CFrame.new(0, 0.8, -1.2) * CFrame.Angles(0, math.pi / 2, 0),
		Material = Enum.Material.Metal,
		Color = Color3.fromRGB(150, 150, 156),
	}, cover)
	local surface = Instance.new("SurfaceGui")
	surface.Face = Enum.NormalId.Front
	surface.LightInfluence = 0.6
	surface.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	surface.PixelsPerStud = 40
	local label = Instance.new("TextLabel")
	label.Position = UDim2.fromScale(0.1, 0.25)
	label.Size = UDim2.fromScale(0.8, 0.4)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = BaseUI.Colors.GOLD_LIGHT
	label.Text = text("workshop.locked")
	label.Parent = surface
	surface.Parent = front
	cover.Parent = parent
	return cover
end

-- Barre de progression au-dessus de la table (taille en studs : lisible de loin comme de près).
local function buildGui(top: CFrame, parent: Instance): (BillboardGui, Frame, TextLabel)
	local anchor = part({
		Name = "GuiAnchor",
		Size = Vector3.new(0.2, 0.2, 0.2),
		CFrame = top * CFrame.new(0, 5.6, 0),
		Transparency = 1,
	}, parent)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(4.6, 1)
	gui.LightInfluence = 0
	gui.MaxDistance = 60
	gui.Enabled = false
	gui.Adornee = anchor
	local back = Instance.new("Frame")
	back.Size = UDim2.fromScale(1, 1)
	back.BackgroundColor3 = BaseUI.Colors.NIGHT
	back.BackgroundTransparency = 0.15
	back.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = back
	local stroke = Instance.new("UIStroke")
	stroke.Color = BaseUI.Colors.GOLD
	stroke.Thickness = 2
	stroke.Parent = back
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = BaseUI.Colors.GOLD
	fill.Parent = back
	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(0.5, 0)
	fillCorner.Parent = fill
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.3
	label.ZIndex = 2
	label.Parent = back
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0.12, 0)
	padding.PaddingBottom = UDim.new(0.12, 0)
	padding.Parent = label
	gui.Parent = anchor
	return gui, fill, label
end

-- Panneau de laiton au-dessus d'une paire de tables : nom de l'Atelier et Gangues en attente.
local function buildSign(cf: CFrame, parent: Instance): TextLabel
	local board = part({
		Size = Vector3.new(13, 2.6, 0.3),
		CFrame = cf,
		Material = Enum.Material.Wood,
		Color = WOOD_DARK,
	}, parent)
	part({
		Size = Vector3.new(13.4, 3, 0.2),
		CFrame = cf * CFrame.new(0, 0, 0.1),
		Material = Enum.Material.Metal,
		Color = BRASS,
	}, parent)
	local surface = Instance.new("SurfaceGui")
	surface.Face = Enum.NormalId.Front
	surface.LightInfluence = 0.4
	surface.PixelsPerStud = 40
	surface.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	local title = Instance.new("TextLabel")
	title.Size = UDim2.fromScale(1, 0.6)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.FredokaOne
	title.TextScaled = true
	title.TextColor3 = BaseUI.Colors.GOLD_LIGHT
	title.Text = text("workshop.sign")
	title.Parent = surface
	local titlePad = Instance.new("UIPadding")
	titlePad.PaddingTop = UDim.new(0.12, 0)
	titlePad.PaddingLeft = UDim.new(0.04, 0)
	titlePad.PaddingRight = UDim.new(0.04, 0)
	titlePad.Parent = title
	local waiting = Instance.new("TextLabel")
	waiting.Position = UDim2.fromScale(0, 0.6)
	waiting.Size = UDim2.fromScale(1, 0.34)
	waiting.BackgroundTransparency = 1
	waiting.Font = Enum.Font.FredokaOne
	waiting.TextScaled = true
	waiting.TextColor3 = Color3.fromRGB(240, 228, 200)
	waiting.Text = ""
	waiting.Parent = surface
	surface.Parent = board
	return waiting
end

-- Gangue : un noyau de roche, trois bosses de croûte, des fissures de lumière (cachées au début), une lumière intérieure,
-- des étincelles et une brosse. La forme dépend de l'identifiant (deux Gangues ne se ressemblent pas), jamais de la rareté.
local function buildGangue(station: Station, job: Job): Gangue
	local studs = GANGUE_STUDS[job.s] or GANGUE_STUDS.small
	local rng = Random.new(hash(job.id))
	local center = station.top * CFrame.new(0, studs * 0.4 + 0.05, 0)
	local model = Instance.new("Model")
	model.Name = "Gangue"
	local coreSize = Vector3.one * studs * 0.9 -- une boule reste ronde (Roblox impose les trois côtés égaux)
	local core = part({
		Name = "Core",
		Shape = Enum.PartType.Ball,
		Size = coreSize,
		CFrame = center * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0),
		Material = Enum.Material.Slate,
		Color = CRUST[1],
	}, model)
	model.PrimaryPart = core
	local crust: { BasePart } = { core }
	for i = 1, 3 do
		local angle = (i / 3) * math.pi * 2 + rng:NextNumber(-0.4, 0.4)
		local offset = Vector3.new(math.cos(angle), rng:NextNumber(-0.1, 0.35), math.sin(angle)) * studs * 0.3
		table.insert(
			crust,
			part({
				Size = Vector3.one * studs * rng:NextNumber(0.42, 0.58),
				CFrame = center
					* CFrame.new(offset)
					* CFrame.Angles(rng:NextNumber(0, 6.28), rng:NextNumber(0, 6.28), rng:NextNumber(0, 6.28)),
				Material = Enum.Material.Rock,
				Color = CRUST[1 + i % 3],
			}, model)
		)
	end
	local cracks: { BasePart } = {}
	for _ = 1, 7 do
		local dir = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-0.2, 1), rng:NextNumber(-1, 1)).Unit
		local at = center.Position + dir * studs * 0.43
		table.insert(
			cracks,
			part({
				Size = Vector3.new(0.12, studs * rng:NextNumber(0.35, 0.6), 0.12),
				CFrame = CFrame.lookAt(at, at + dir) * CFrame.Angles(0, 0, rng:NextNumber(0, 6.28)),
				Material = Enum.Material.Neon,
				Color = GLOW,
				Transparency = 1,
			}, model)
		)
	end
	local light = Instance.new("PointLight")
	light.Color = GLOW
	light.Range = 4
	light.Brightness = 0
	light.Shadows = false
	light.Parent = core
	local sparkle = Instance.new("ParticleEmitter")
	sparkle.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparkle.Color = ColorSequence.new(GLOW)
	sparkle.LightEmission = 0.8
	sparkle.Size = NumberSequence.new(0.35, 0)
	sparkle.Lifetime = NumberRange.new(0.6, 1.1)
	sparkle.Speed = NumberRange.new(1.5, 3)
	sparkle.SpreadAngle = Vector2.new(60, 60)
	sparkle.Rate = 1
	sparkle.Parent = core
	local dust = Instance.new("ParticleEmitter")
	dust.Texture = "rbxasset://textures/particles/smoke_main.dds"
	dust.Color = ColorSequence.new(Color3.fromRGB(196, 176, 150))
	dust.Transparency = NumberSequence.new(0.4, 1)
	dust.Size = NumberSequence.new(0.3, 0.9)
	dust.Lifetime = NumberRange.new(0.7, 1.2)
	dust.Speed = NumberRange.new(0.8, 1.6)
	dust.SpreadAngle = Vector2.new(50, 50)
	dust.Rate = 2.5
	dust.Parent = core
	-- Brosse de restaurateur : manche de bois, virole de laiton, poils clairs. Animée par la boucle (va-et-vient sur la croûte).
	local brush = Instance.new("Model")
	brush.Name = "Brush"
	local handle = part({
		Size = Vector3.new(0.22, 1.5, 0.22),
		CFrame = CFrame.new(0, 0.95, 0),
		Material = Enum.Material.Wood,
		Color = Color3.fromRGB(150, 60, 44),
	}, brush)
	brush.PrimaryPart = handle
	part({
		Size = Vector3.new(0.5, 0.22, 0.3),
		CFrame = CFrame.new(0, 0.18, 0),
		Material = Enum.Material.Metal,
		Color = BRASS,
	}, brush)
	part({
		Size = Vector3.new(0.48, 0.3, 0.26),
		CFrame = CFrame.new(0, -0.05, 0),
		Material = Enum.Material.Fabric,
		Color = Color3.fromRGB(236, 222, 190),
	}, brush)
	brush.Parent = model
	model.Parent = station.model
	return {
		id = job.id,
		job = job,
		model = model,
		core = core,
		crust = crust,
		cracks = cracks,
		coreSize = coreSize,
		light = light,
		sparkle = sparkle,
		brush = brush,
		leavingSince = nil,
		busy = false,
	}
end

local function progressOf(job: Job, now: number): number
	if job.d <= 0 then
		return 1
	end
	return math.clamp((now - job.a) / job.d, 0, 1)
end

-- Aspect de la Gangue selon l'avancement : fissures qui s'allument une à une, lumière et étincelles qui montent, croûte qui s'amincit.
local function paint(gangue: Gangue, p: number)
	for i, crack in gangue.cracks do
		local threshold = i / (#gangue.cracks + 1)
		crack.Transparency = if p < threshold then 1 else math.clamp(1 - (p - threshold) / 0.06, 0.05, 1)
	end
	gangue.light.Brightness = p * 2.4
	gangue.light.Range = 4 + p * 6
	gangue.sparkle.Rate = 1 + p * 8
	gangue.core.Size = gangue.coreSize * (1 - 0.12 * p)
end

local function playSound(at: BasePart, name: string)
	local id = (Sounds.Ids :: { [string]: string })[name]
	if id == nil then
		return
	end
	local sound = Instance.new("Sound")
	sound.SoundId = id
	sound.Volume = ((Sounds.Volume :: { [string]: number })[name] or 0.5) * 0.9
	sound.RollOffMaxDistance = 70
	sound.Parent = at
	sound:Play()
	task.delay(4, function()
		sound:Destroy()
	end)
end

-- Fin de restauration : éclair dans les fissures, la croûte vole en éclats, la relique monte au-dessus de la table puis s'efface.
local function playReveal(station: Station, gangue: Gangue, reveal: Reveal)
	gangue.busy = true
	local center = gangue.core.Position
	local studs = gangue.coreSize.X
	local quick = TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	for _, crack in gangue.cracks do
		TweenService:Create(crack, quick, { Transparency = 0 }):Play()
	end
	TweenService:Create(gangue.light, quick, { Brightness = 6, Range = 14 }):Play()
	gangue.brush:Destroy()
	task.wait(0.35)
	if gangue.model.Parent == nil then
		return
	end
	local rarity = RelicInfo.getItemRarity(reveal.i)
	local big = rarity ~= nil and rarity.order >= 5 -- Légendaire et au-delà : son plus marqué
	playSound(gangue.core, if big then "epic" else "rare")
	gangue.sparkle:Emit(if big then 60 else 30)
	local shatter = TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	for _, piece in gangue.crust do
		local away = piece.Position - center
		local dir = if away.Magnitude > 0.05
			then away.Unit
			else Vector3.new(math.random() - 0.5, 0.5, math.random() - 0.5).Unit
		local goal = piece.CFrame + dir * studs * 1.6 + Vector3.new(0, studs * 0.6, 0)
		TweenService:Create(piece, shatter, {
			CFrame = goal * CFrame.Angles(math.random() * 3, math.random() * 3, math.random() * 3),
			Transparency = 1,
			Size = piece.Size * 0.6,
		}):Play()
	end
	for _, crack in gangue.cracks do
		TweenService:Create(crack, shatter, { Transparency = 1 }):Play()
	end
	-- La relique : même habillage que dans les vitrines (ModelView), plus petite, qui tourne au-dessus de la table.
	local description = ConveyorView.describe({ itemId = reveal.i, mutationId = reveal.m })
	local relic = part({
		Name = "Relic",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(1.6, 1.6, 1.6),
		CFrame = CFrame.new(center),
		Material = Enum.Material.Neon,
		Color = if description ~= nil then description.color else GLOW,
	}, station.model)
	relic:SetAttribute("ItemId", reveal.i)
	ModelView.apply(relic, reveal.i, relic.Color, 0, 0.55, reveal.m)
	if description ~= nil then
		local gui = Instance.new("BillboardGui")
		gui.Size = UDim2.fromScale(7, 1.3)
		gui.StudsOffsetWorldSpace = Vector3.new(0, 2.6, 0)
		gui.LightInfluence = 0
		gui.MaxDistance = 70
		local name = Instance.new("TextLabel")
		name.Size = UDim2.fromScale(1, 1)
		name.BackgroundTransparency = 1
		name.Font = Enum.Font.FredokaOne
		name.TextScaled = true
		name.TextColor3 = BaseUI.readable(description.color)
		name.TextStrokeTransparency = 0.2
		name.Text = description.name
		name.Parent = gui
		gui.Parent = relic
	end
	station.label.Text = text("workshop.done")
	station.fill.Size = UDim2.fromScale(1, 1)
	local rise = station.top * CFrame.new(0, 3.4, 0)
	TweenService:Create(relic, TweenInfo.new(0.6, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		CFrame = CFrame.new(rise.Position),
	}):Play()
	task.wait(0.6)
	local started = os.clock()
	while os.clock() - started < 2.6 and relic.Parent ~= nil do
		relic.CFrame = CFrame.new(rise.Position + Vector3.new(0, math.sin((os.clock() - started) * 2.4) * 0.2, 0))
			* CFrame.Angles(0, (os.clock() - started) * 1.6, 0)
		RunService.RenderStepped:Wait()
	end
	relic:Destroy()
	gangue.model:Destroy()
	if station.gangue == gangue then
		station.gangue = nil
	end
end

local function fadeOut(station: Station, gangue: Gangue)
	gangue.busy = true
	local info = TweenInfo.new(0.4)
	for _, descendant in gangue.model:GetDescendants() do
		if descendant:IsA("BasePart") then
			TweenService:Create(descendant, info, { Transparency = 1 }):Play()
		end
	end
	task.delay(0.45, function()
		gangue.model:Destroy()
		if station.gangue == gangue then
			station.gangue = nil
		end
	end)
end

local function buildMuseum(model: Model): Museum?
	local floor = floorOf(model)
	if floor == nil then
		return nil
	end
	local folder = Instance.new("Model")
	folder.Name = "Workshop_" .. model.Name
	local backZ = floor.Size.Z / 2
	local topY = floor.Size.Y / 2 + TOP_HEIGHT
	local stations: { Station } = {}
	for index, x in STATION_X do
		local top = floor.CFrame * CFrame.new(x, topY, backZ - FROM_BACK) -- -Z = vers l'avant du musée (côté joueurs)
		local stationModel = Instance.new("Model")
		stationModel.Name = "Station" .. index
		local bench = buildBench(top, stationModel)
		local gui, fill, label = buildGui(top, stationModel)
		stationModel.Parent = folder
		table.insert(stations, {
			index = index,
			top = top,
			model = stationModel,
			cover = nil,
			details = bench:FindFirstChild("Details") :: Model,
			job = nil,
			gangue = nil,
			gui = gui,
			fill = fill,
			label = label,
		})
	end
	local waiting: { TextLabel } = {}
	for _, x in { -19.25, 19.25 } do
		local cf = floor.CFrame * CFrame.new(x, floor.Size.Y / 2 + 10.5, backZ - 0.6)
		table.insert(waiting, buildSign(cf, folder))
	end
	folder.Parent = root
	return {
		model = model,
		folder = folder,
		stations = stations,
		waiting = waiting,
		reveals = {},
		lastSerial = 0,
		connections = {},
	}
end

local function applyState(museum: Museum)
	local state = decode(museum.model:GetAttribute("Workshop")) :: State?
	local owned = if state ~= nil and type(state.t) == "number" then state.t else 0
	local byTable: { [number]: Job } = {}
	if state ~= nil and type(state.jobs) == "table" then
		for _, job in state.jobs do
			if type(job.k) == "number" and type(job.id) == "string" then
				byTable[job.k] = job
			end
		end
	end
	for _, station in museum.stations do
		station.job = byTable[station.index]
		local locked = station.index > owned
		if locked and station.cover == nil then
			station.cover = buildCover(station.top, station.model)
			station.details.Parent = nil
		elseif not locked and station.cover ~= nil then
			(station.cover :: Model):Destroy()
			station.cover = nil
			station.details.Parent = station.model:FindFirstChild("Bench")
		end
	end
	local waitingCount = if state ~= nil and type(state.w) == "number" then state.w else 0
	for _, label in museum.waiting do
		label.Text = if waitingCount > 0 then text("workshop.waiting", waitingCount) else ""
	end
end

local function applyReveals(museum: Museum)
	local data = decode(museum.model:GetAttribute("WorkshopReveal"))
	if
		type(data) ~= "table"
		or type(data.n) ~= "number"
		or data.n == museum.lastSerial
		or type(data.list) ~= "table"
	then
		return
	end
	museum.lastSerial = data.n
	museum.reveals = {} -- les anciennes annonces non jouées (Gangue jamais affichée) ne s'accumulent pas
	for _, entry in data.list do
		if type(entry) == "table" and type(entry.id) == "string" and type(entry.i) == "string" then
			museum.reveals[entry.id] = entry :: Reveal
		end
	end
end

local function dropMuseum(museum: Museum)
	for _, connection in museum.connections do
		connection:Disconnect()
	end
	museum.folder:Destroy()
	museums[museum.model] = nil
end

local function ensureMuseum(model: Model)
	if museums[model] ~= nil then
		return
	end
	local museum = buildMuseum(model)
	if museum == nil then
		return
	end
	museums[model] = museum
	-- Les reliques déjà sorties avant notre arrivée ne rejouent pas leur animation.
	local existing = decode(model:GetAttribute("WorkshopReveal"))
	if type(existing) == "table" and type(existing.n) == "number" then
		museum.lastSerial = existing.n
	end
	table.insert(
		museum.connections,
		model:GetAttributeChangedSignal("WorkshopReveal"):Connect(function()
			applyReveals(museum)
		end)
	)
	table.insert(
		museum.connections,
		model:GetAttributeChangedSignal("Workshop"):Connect(function()
			applyReveals(museum) -- au cas où l'ordre d'arrivée des deux attributs serait inversé
			applyState(museum)
		end)
	)
	applyState(museum)
end

-- Une fois par seconde : construit les Ateliers des musées habités proches, détruit les lointains ou libérés.
local function scan()
	local character = player.Character
	local rootPart = character and character:FindFirstChild("HumanoidRootPart")
	local museumsFolder = Workspace:FindFirstChild("Museums")
	if museumsFolder == nil or rootPart == nil or not rootPart:IsA("BasePart") then
		return
	end
	for _, child in museumsFolder:GetChildren() do
		if child:IsA("Model") and child:GetAttribute("Services") ~= true then
			local floor = floorOf(child)
			local owner = child:GetAttribute("OwnerUserId")
			local inhabited = type(owner) == "number" and owner ~= 0 and child:GetAttribute("Workshop") ~= nil
			local distance = if floor ~= nil then (floor.Position - rootPart.Position).Magnitude else math.huge
			local museum = museums[child]
			if museum == nil and inhabited and distance < BUILD_RANGE then
				ensureMuseum(child)
			elseif museum ~= nil and (not inhabited or distance > DROP_RANGE) then
				dropMuseum(museum)
			end
		end
	end
end

local function step()
	local now = Workspace:GetServerTimeNow()
	local clock = os.clock()
	local camera = Workspace.CurrentCamera
	local eye = if camera ~= nil then camera.CFrame.Position else Vector3.zero
	for _, museum in museums do
		for _, station in museum.stations do
			local gangue = station.gangue
			local job = station.job
			-- La Gangue affichée n'est plus le travail en cours : relique sortie (animation) ou Gangue mise en attente (effacée).
			if gangue ~= nil and not gangue.busy and (job == nil or job.id ~= gangue.id) then
				local reveal = museum.reveals[gangue.id]
				if reveal ~= nil then
					museum.reveals[gangue.id] = nil
					task.spawn(playReveal, station, gangue, reveal)
				else
					gangue.leavingSince = gangue.leavingSince or clock
					if clock - (gangue.leavingSince :: number) > LEAVE_GRACE then
						fadeOut(station, gangue)
					end
				end
			end
			if station.gangue == nil and job ~= nil then
				station.gangue = buildGangue(station, job)
			end
			gangue = station.gangue
			if gangue ~= nil and not gangue.busy and job ~= nil and job.id == gangue.id then
				local p = progressOf(job, now)
				paint(gangue, p)
				station.gui.Enabled = true
				station.fill.Size = UDim2.fromScale(math.max(p, 0.08), 1)
				station.label.Text = if p >= 1 then text("workshop.done") else formatTime(job.a + job.d - now)
				-- Brosse : va-et-vient sur le dessus de la croûte, seulement si on regarde de près.
				if (gangue.core.Position - eye).Magnitude < ANIMATE_RANGE and p < 1 then
					local studs = gangue.coreSize.Y
					local sweep = math.sin(clock * 7 + station.index) * 0.5
					gangue.brush:PivotTo(
						station.top
							* CFrame.new(math.sin(clock * 0.9 + station.index) * 0.3, studs * 0.85 + 0.3, 0)
							* CFrame.Angles(0, clock * 0.5, sweep)
							* CFrame.new(0, 0.2, 0)
					)
				end
			elseif gangue == nil then
				station.gui.Enabled = false
			end
		end
	end
end

function WorkshopView.start()
	if not Settings.Features.pit then
		return
	end
	root = Instance.new("Folder")
	root.Name = "WorkshopVisuals" -- local à ce client, jamais répliqué
	root.Parent = Workspace
	task.spawn(function()
		while true do
			local ok, err = pcall(scan)
			if not ok then
				warn("[WorkshopView] " .. tostring(err))
			end
			task.wait(1)
		end
	end)
	RunService.RenderStepped:Connect(function()
		local ok, err = pcall(step)
		if not ok then
			warn("[WorkshopView] " .. tostring(err))
		end
	end)
end

local FIND_LIFT = 3.5 -- studs au-dessus du bloc cassé : au fond du trou, le personnage cachait tout

-- Première relique d'un joueur (2026-12-31) : la roche se fissure et éclate LÀ où il a creusé, la relique monte. Attend jusqu'au moment de montrer la carte.
function WorkshopView.burstAt(position: Vector3, itemId: string, mutationId: string?)
	if root == nil then
		return
	end
	local model = Instance.new("Model")
	model.Name = "FirstFind"
	model.Parent = root
	local station = {
		index = 0,
		top = CFrame.new(position + Vector3.new(0, FIND_LIFT, 0)),
		model = model,
		label = Instance.new("TextLabel"), -- pas de barre ici : playReveal écrit dans le vide
		fill = Instance.new("Frame"),
	} :: any
	local gangue = buildGangue(station, { id = itemId, k = 0, s = "medium", a = 0, d = 1 })
	gangue.brush:Destroy()
	-- Un nouveau joueur n'a encore aucun modèle en mémoire : on charge celui-ci, caché sous le bloc, pendant que la roche se fissure (1,5 s au plus).
	local early =
		part({ Name = "Early", Size = Vector3.one, CFrame = CFrame.new(position - Vector3.new(0, 8, 0)) }, model)
	early:SetAttribute("ItemId", itemId)
	ModelView.apply(early, itemId, GLOW, 0, 0.55, mutationId)
	task.spawn(function()
		local skin = early:WaitForChild("Skin", 1.5)
		if skin ~= nil then
			ContentProvider:PreloadAsync({ skin })
		end
		early:SetAttribute("Loaded", true)
	end)
	local started = os.clock()
	while os.clock() - started < 0.5 or (os.clock() - started < 1.5 and early:GetAttribute("Loaded") ~= true) do
		paint(gangue, math.min((os.clock() - started) / 0.5, 1))
		RunService.RenderStepped:Wait()
	end
	task.spawn(function()
		playReveal(station, gangue, { id = itemId, i = itemId, m = mutationId })
		model:Destroy()
	end)
	task.wait(1.5)
end

-- Délai avant la carte de révélation (PitUI) : si le joueur est devant SON Atelier, il voit d'abord la croûte éclater et la relique
-- monter au-dessus de la table (vu en Play le 2026-12-19 : la carte, immédiate, cachait toute l'animation). Sinon, pas d'attente.
function WorkshopView.revealDelay(): number
	local character = player.Character
	local rootPart = character and character:FindFirstChild("HumanoidRootPart")
	if rootPart == nil or not rootPart:IsA("BasePart") then
		return 0
	end
	for model, museum in museums do
		if model:GetAttribute("OwnerUserId") == player.UserId then
			for _, station in museum.stations do
				if (station.top.Position - rootPart.Position).Magnitude < 40 then
					return 2.6
				end
			end
		end
	end
	return 0
end

-- Pour les tests Studio : nombre d'Ateliers construits et de Gangues affichées.
function WorkshopView.debugCounts(): (number, number)
	local built, gangues = 0, 0
	for _, museum in museums do
		built += 1
		for _, station in museum.stations do
			if station.gangue ~= nil then
				gangues += 1
			end
		end
	end
	return built, gangues
end

-- Nombre maximal de tables (Config/Restore) : la disposition doit en prévoir autant.
assert(#STATION_X >= Restore.Tables.maxCount, "WorkshopView : moins d'emplacements que de tables possibles")

return WorkshopView
