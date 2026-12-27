--!strict

-- Dessin des ennemis des Fouilles. Le serveur envoie un instantané à 10 Hz ({ id, type, x, y, z, yaw, hp, windup }) ; ce module crée une forme LOCALE par ennemi, l'interpole entre deux
-- instantanés, la fait rougir pendant l'annonce d'un coup, et la fait s'estomper quand l'ennemi disparaît (pas de sang). Le client ne décide de rien : aucune de ces formes ne peut blesser
-- ni être blessée.
-- 2026-11-10 : les ennemis ont leur MODÈLE 3D (Config/EnemyModels : corps + bras séparés, Blender). La forme simple d'origine (Combat.Enemies) reste le support invisible (position,
-- zone du boss) et sert de repli tant que les maillages se chargent ou si leur chargement échoue : rien ne casse, rien ne bloque. Animation 100 % locale : balancement des bras et petit
-- rebond à la marche, respiration à l'arrêt, bras levés pendant l'annonce d'un coup.

local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local DigKit = require(script.Parent.DigKit)
local Combat = require(ReplicatedStorage.Shared.Config.Combat)
local EnemyModels = require(ReplicatedStorage.Shared.Config.EnemyModels)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local SMOOTHING = 14 -- vitesse de rattrapage de la position (plus grand = plus collé au serveur)
local WINDUP_COLOR = Color3.fromRGB(220, 60, 50)
local WINDUP_TINT = Color3.fromRGB(255, 140, 130) -- teinte des modèles pendant l'annonce d'un coup (multiplie leur texture)
local WHITE = Color3.new(1, 1, 1)
local HIT_PUSH = 1.3 -- studs : recul affiché d'un ennemi touché
local BOSS_PUSH = 0.35 -- un gardien bouge à peine
local PUSH_RETURN = 11 -- vitesse du retour en place
local DEATH_PUSH = 2.2 -- studs : un ennemi vaincu part en arrière en s'effaçant

type Visual = {
	part: MeshPart,
	rel: Vector3?, -- bras : décalage par rapport au centre du corps (studs)
	pivot: Vector3?, -- bras : point de rotation (studs, par rapport au centre du bras)
	side: number,
}

type View = {
	part: Part,
	target: CFrame,
	baseColor: Color3,
	zone: Part?, -- disque rouge au sol annonçant une attaque du boss
	model: EnemyModels.EnemyModel?,
	height: number, -- hauteur de la forme simple (studs) : les pieds du modèle sont à position.Y - height / 2
	body: Visual?,
	arms: { Visual },
	windup: boolean,
	raise: number, -- 0..1 : lissage de la levée des bras
	phase: number,
	lastPosition: Vector3,
	seed: number,
	push: Vector3, -- recul affiché après un coup (studs) ; la vraie position reste celle du serveur
	pushDir: Vector3,
	impactAt: number, -- moment du prochain contact : un ennemi vaincu ne s'efface pas avant
	boss: boolean,
	board: BillboardGui?, -- petite barre de vie au-dessus de la tête (jamais pour un boss : la sienne est en haut de l'écran)
	setHealth: ((number) -> ())?,
}

local EnemyView = {}

local defs: { [string]: Combat.EnemyType } = {}
for _, def in Combat.Enemies do
	defs[def.id] = def
end

local views: { [number]: View } = {}
local folder: Folder

-- Gabarits de maillages (un par modèle, chargés une fois ; AssetService:CreateMeshPartAsync est asynchrone).
local templates: { [string]: MeshPart } = {}
local loading: { [string]: { (MeshPart?) -> () } } = {}

local function withTemplate(meshId: string, onReady: (MeshPart?) -> ())
	local ready = templates[meshId]
	if ready ~= nil then
		onReady(ready)
		return
	end
	local waiting = loading[meshId]
	if waiting ~= nil then
		table.insert(waiting, onReady)
		return
	end
	loading[meshId] = { onReady }
	task.spawn(function()
		local ok, result = pcall(function()
			return AssetService:CreateMeshPartAsync(Content.fromUri(meshId))
		end)
		local template = if ok then result :: MeshPart else nil
		if template ~= nil then
			templates[meshId] = template
		else
			warn(`[EnemyView] chargement du modèle {meshId} impossible : {tostring(result)}`)
		end
		local callbacks = loading[meshId]
		loading[meshId] = nil
		for _, callback in callbacks do
			callback(template)
		end
	end)
end

local function makeVisual(
	view: View,
	meshId: string,
	size: Vector3,
	texture: string,
	rel: Vector3?,
	pivot: Vector3?,
	side: number,
	onBuilt: (Visual) -> ()
)
	withTemplate(meshId, function(template)
		if template == nil or view.part.Parent == nil then
			return
		end
		local mesh = template:Clone()
		mesh.Name = "EnemyMesh"
		mesh.Size = size
		mesh.TextureID = texture
		mesh.Color = WHITE
		mesh.Material = Enum.Material.SmoothPlastic
		mesh.Anchored = true
		mesh.CanCollide = false
		mesh.CanQuery = false
		mesh.CanTouch = false
		mesh.CastShadow = false
		mesh.CFrame = view.part.CFrame
		mesh.Parent = folder
		onBuilt({ part = mesh, rel = rel, pivot = pivot, side = side })
	end)
end

local function buildModel(view: View, model: EnemyModels.EnemyModel)
	local scale = model.scale
	makeVisual(view, model.body.mesh, model.body.size * scale, model.texture, nil, nil, 0, function(visual)
		view.body = visual
		view.part.Transparency = 1 -- la forme simple s'efface derrière le modèle (elle reste le support)
	end)
	for _, arm in model.arms do
		makeVisual(
			view,
			arm.mesh,
			arm.size * scale,
			model.texture,
			arm.rel * scale,
			arm.pivot * scale,
			arm.side,
			function(visual)
				table.insert(view.arms, visual)
			end
		)
	end
end

local BAR_SIZE = UDim2.fromOffset(58, 15) -- pixels : même taille de près et de loin
local BAR_DISTANCE = 110
local BAR_GAP = 0.9 -- studs entre la tête et la barre

local function addHealthBar(view: View)
	local model = view.model
	local top = if model ~= nil then math.max(view.height, model.body.size.Y * model.scale) else view.height
	local board = Instance.new("BillboardGui")
	board.Name = "Health"
	board.Size = BAR_SIZE
	board.StudsOffsetWorldSpace = Vector3.new(0, top - view.height / 2 + BAR_GAP, 0)
	board.MaxDistance = BAR_DISTANCE
	board.LightInfluence = 0
	board.ResetOnSpawn = false
	local bar = DigKit.bar(board, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -6, 1, -6),
	}, DigKit.RED)
	bar.stroke.Thickness = 2.5
	board.Parent = view.part
	view.board = board
	view.setHealth = bar.set
end

local function createView(entry: any): View?
	local def = defs[entry.type]
	if def == nil then
		return nil
	end
	local part = Instance.new("Part")
	part.Name = "Enemy_" .. entry.type
	part.Size = def.size
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Color = def.color
	part.Material = Enum.Material.Fabric
	part.CFrame = CFrame.new(entry.x, entry.y, entry.z) * CFrame.Angles(0, entry.yaw, 0)
	part.Parent = folder
	local view: View = {
		part = part,
		target = part.CFrame,
		baseColor = def.color,
		zone = nil,
		model = EnemyModels[entry.type],
		height = def.size.Y,
		body = nil,
		arms = {},
		windup = false,
		raise = 0,
		phase = (entry.id % 7) * 0.9,
		lastPosition = part.Position,
		seed = (entry.id % 13) * 0.5,
		push = Vector3.zero,
		pushDir = Vector3.zero,
		impactAt = 0,
		boss = def.boss == true,
		board = nil,
		setHealth = nil,
	}
	if view.model ~= nil then
		buildModel(view, view.model)
	end
	if not view.boss then
		addHealthBar(view)
	end
	return view
end

-- L'ennemi disparaît : il s'estompe en 0,4 s puis la forme est détruite (aucun effet violent).
local function dissipate(view: View)
	local pending = view.impactAt - os.clock()
	if pending > 0 then
		task.delay(pending, dissipate, view) -- le coup est encore en l'air : il disparaît au contact, pas avant
		return
	end
	if view.board ~= nil then
		view.board:Destroy()
		view.board = nil
	end
	if view.zone ~= nil then
		view.zone:Destroy()
		view.zone = nil
	end
	local visuals: { BasePart } = { view.part }
	if view.body ~= nil then
		table.insert(visuals, view.body.part)
	end
	for _, arm in view.arms do
		table.insert(visuals, arm.part)
	end
	for _, visual in visuals do
		local tween = TweenService:Create(
			visual,
			TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Transparency = 1, CFrame = visual.CFrame + view.pushDir * DEATH_PUSH }
		)
		tween:Play()
		tween.Completed:Connect(function()
			visual:Destroy()
		end)
	end
end

local function onSnapshot(list: any)
	if type(list) ~= "table" then
		return
	end
	local seen: { [number]: boolean } = {}
	for _, entry in list do
		if type(entry) == "table" and type(entry.id) == "number" then
			local view = views[entry.id]
			if view == nil then
				view = createView(entry)
				if view ~= nil then
					views[entry.id] = view
				end
			end
			if view ~= nil then
				seen[entry.id] = true
				view.target = CFrame.new(entry.x, entry.y, entry.z) * CFrame.Angles(0, entry.yaw, 0)
				view.windup = entry.windup == true
				if view.setHealth ~= nil and type(entry.hp) == "number" then
					view.setHealth(entry.hp)
				end
				view.part.Color = if view.windup then WINDUP_COLOR else view.baseColor
				-- Zone annoncée (boss) : un disque rouge posé au sol, qui disparaît à l'impact. Le serveur décide de qui est touché.
				if type(entry.zx) == "number" and type(entry.zz) == "number" and type(entry.zr) == "number" then
					if view.zone == nil then
						local disc = Instance.new("Part")
						disc.Name = "BossZone"
						disc.Shape = Enum.PartType.Cylinder
						disc.Anchored = true
						disc.CanCollide = false
						disc.CanQuery = false
						disc.CanTouch = false
						disc.CastShadow = false
						disc.Material = Enum.Material.Neon
						disc.Color = WINDUP_COLOR
						disc.Transparency = 0.55
						disc.Parent = folder
						view.zone = disc
					end
					local zone = view.zone :: Part
					local floorY = view.part.Position.Y - view.part.Size.Y / 2 + 0.15
					zone.Size = Vector3.new(0.2, entry.zr * 2, entry.zr * 2)
					zone.CFrame = CFrame.new(entry.zx, floorY, entry.zz) * CFrame.Angles(0, 0, math.rad(90))
				elseif view.zone ~= nil then
					view.zone:Destroy()
					view.zone = nil
				end
			end
		end
	end
	for id, view in views do
		if not seen[id] then
			views[id] = nil
			dissipate(view)
		end
	end
end

-- Animation locale d'un ennemi (appelée à chaque image, après le lissage de sa position).
local function animate(view: View, dt: number)
	local model = view.model
	local body = view.body
	if model == nil or body == nil then
		return
	end
	local position = view.part.Position
	view.push *= math.exp(-PUSH_RETURN * dt)
	local rootCFrame = view.part.CFrame + view.push
	local speed = (position - view.lastPosition).Magnitude / math.max(dt, 1e-3)
	view.lastPosition = position
	local moving = speed > 1
	view.phase += dt * (3 + math.min(speed, 24) * 0.45)
	view.raise += ((if view.windup then 1 else 0) - view.raise) * (1 - math.exp(-12 * dt))

	local scale = model.scale
	local bob = if moving
		then math.abs(math.sin(view.phase)) * 0.045 * scale
		else math.sin(os.clock() * 2 + view.seed) * 0.012 * scale
	local lean = -0.12 * view.raise -- le monstre se penche en avant pendant l'annonce
	local footY = -view.height / 2
	local bodyCFrame = rootCFrame * CFrame.new(0, footY + body.part.Size.Y / 2 + bob, 0) * CFrame.Angles(lean, 0, 0)
	body.part.CFrame = bodyCFrame
	local tint = if view.windup then WINDUP_TINT else WHITE
	body.part.Color = tint

	local swing = math.sin(view.phase) * model.stride * (if moving then 1 else 0.18)
	for _, arm in view.arms do
		local rel = arm.rel :: Vector3
		local pivot = arm.pivot :: Vector3
		local angle = arm.side * swing + view.raise * model.raise
		arm.part.CFrame = bodyCFrame
			* CFrame.new(rel)
			* CFrame.new(pivot)
			* CFrame.Angles(angle, 0, 0)
			* CFrame.new(-pivot)
		arm.part.Color = tint
	end
end

-- Un coup va toucher cet ennemi dans `delay` secondes : flash blanc et recul au contact. `onImpact(position, hauteur)` sert aux autres effets.
function EnemyView.hurt(id: number, from: Vector3, delay: number, onImpact: (Vector3, number) -> ())
	local view = views[id]
	if view == nil then
		return
	end
	view.impactAt = os.clock() + delay
	local away = (view.part.Position - from) * Vector3.new(1, 0, 1)
	view.pushDir = if away.Magnitude > 0.1 then away.Unit else Vector3.zero
	task.delay(delay, function()
		if view.part.Parent == nil then
			return
		end
		view.push = view.pushDir * (if view.boss then BOSS_PUSH else HIT_PUSH)
		local flash = Instance.new("Highlight")
		flash.Adornee = if view.body ~= nil then view.body.part else view.part
		flash.FillColor = WHITE
		flash.FillTransparency = 0.15
		flash.OutlineTransparency = 1
		flash.DepthMode = Enum.HighlightDepthMode.Occluded
		flash.Parent = folder
		TweenService:Create(flash, TweenInfo.new(0.16), { FillTransparency = 1 }):Play()
		task.delay(0.18, flash.Destroy, flash)
		onImpact(view.part.Position, view.height)
	end)
end

function EnemyView.start()
	folder = Instance.new("Folder")
	folder.Name = "EnemyVisuals" -- local à ce client, jamais répliqué
	folder.Parent = workspace
	Remotes.get(Remotes.Names.EnemySnapshot).OnClientEvent:Connect(onSnapshot)
	RunService.RenderStepped:Connect(function(dt)
		local alpha = 1 - math.exp(-SMOOTHING * dt)
		for _, view in views do
			view.part.CFrame = view.part.CFrame:Lerp(view.target, alpha)
			animate(view, dt)
		end
	end)
end

return EnemyView
