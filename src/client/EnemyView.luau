--!strict

-- Dessin des ennemis des Fouilles. Le serveur envoie un instantané à 10 Hz ({ id, type, x, y, z, yaw, hp, windup }) ; ce module crée une forme LOCALE par ennemi, l'interpole entre deux
-- instantanés, la fait rougir pendant l'annonce d'un coup, et la fait s'estomper quand l'ennemi disparaît (pas de sang). Le client ne décide de rien : aucune de ces formes ne peut blesser
-- ni être blessée.
-- 2026-11-10 : les ennemis ont leur MODÈLE 3D (Config/EnemyModels : corps + bras séparés, Blender). La forme simple d'origine (Combat.Enemies) reste le support invisible (position,
-- zone du boss). Elle ne se montre que si le modèle échoue ou tarde trop (FALLBACK_TIME) : un ennemi ne reste jamais invisible. Animation 100 % locale.
-- 2026-12-27 : gestes refaits. Il sort du sol, se dandine (le buste sautille), recule en levant les bras pendant l'annonce, frappe en se jetant en avant,
-- bascule quand il est touché, et tombe en arrière quand il est vaincu.

local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local AztecRig = require(script.Parent.AztecRig)
local DigKit = require(script.Parent.DigKit)
local Combat = require(ReplicatedStorage.Shared.Config.Combat)
local EnemyModels = require(ReplicatedStorage.Shared.Config.EnemyModels)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local SMOOTHING = 14 -- vitesse de rattrapage de la position (plus grand = plus collé au serveur)
local WINDUP_COLOR = Color3.fromRGB(220, 60, 50)
local WINDUP_TINT = Color3.fromRGB(255, 140, 130) -- teinte des modèles pendant l'annonce d'un coup (multiplie leur texture)
local WHITE = Color3.new(1, 1, 1)
local UP = Vector3.new(0, 1, 0)
local HIT_PUSH = 1.3 -- studs : recul affiché d'un ennemi touché
local BOSS_PUSH = 0.35 -- un gardien bouge à peine
local PUSH_RETURN = 7 -- vitesse du retour en place
local KNOCK_TILT = 0.34 -- radians : bascule d'un ennemi touché
local KNOCK_TIME = 0.6 -- s
local DEATH_PUSH = 2.4 -- studs : un ennemi vaincu part en arrière
local DEATH_TIME, BOSS_DEATH_TIME = 0.75, 1.4 -- s
local SPAWN_TIME = 0.5 -- s
local FALLBACK_TIME = 1.5 -- s : modèle toujours pas chargé, on montre la forme simple
local STRIKE_TIME = 0.6 -- s : le coup, puis le retour
local STRIKE_CONTACT = 0.28 -- part de STRIKE_TIME
local BOSS_WINDUP = 1.1 -- s : annonce d'un gardien (Combat.Bosses, 1 à 1,5 s)

local function smooth(value: number): number
	local k = math.clamp(value, 0, 1)
	return k * k * (3 - 2 * k)
end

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
	windupAt: number,
	windupTime: number,
	strikeAt: number,
	strikeFrom: number, -- `swing` au départ du coup
	swing: number, -- 1 = bras levés et recul, 0 = repos, -1 = coup porté
	tint: number, -- 0..1 : teinte rouge de l'annonce
	walk: number, -- 0..1 : arrêt -> marche
	spawnAt: number,
	knockAt: number,
	deadAt: number?,
	hops: boolean, -- sans jambes ni pattes : avance en sautillant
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
-- État du geste de chaque ennemi, rangé par pièce de corps : les monstres articulés (AztecRig, posés par StyleCView) le lisent à chaque image.
EnemyView.poses = setmetatable({} :: { [MeshPart]: AztecRig.State }, { __mode = "k" }) :: { [MeshPart]: AztecRig.State }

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
		mesh:SetAttribute("Enemy", string.sub(view.part.Name, 7)) -- « Enemy_<type> » : StyleCView pose son modèle dessus
		mesh:SetAttribute("Side", side)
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
		view.part.Transparency = 1 -- la forme simple reste cachée derrière le modèle (elle est le support)
		view.spawnAt = os.clock() -- la sortie du sol part quand on peut la voir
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
		windupAt = 0,
		windupTime = if def.windup > 0 then def.windup else BOSS_WINDUP,
		strikeAt = -math.huge,
		strikeFrom = 0,
		swing = 0,
		tint = 0,
		walk = 0,
		spawnAt = os.clock(),
		knockAt = -math.huge,
		deadAt = nil,
		hops = entry.type == "bust",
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
		part.Transparency = 1
		buildModel(view, view.model)
		task.delay(FALLBACK_TIME, function()
			if view.body == nil and view.deadAt == nil then
				part.Transparency = 0
			end
		end)
	end
	if not view.boss then
		addHealthBar(view)
	end
	return view
end

local dying: { View } = {}

-- L'ennemi est vaincu : il tombe en arrière et s'estompe (animate), puis ses pièces sont détruites (aucun effet violent).
local function dissipate(view: View)
	local pending = view.impactAt - os.clock()
	if pending > 0 then
		task.delay(pending, dissipate, view) -- le coup est encore en l'air : il tombe au contact, pas avant
		if table.find(dying, view) == nil then
			table.insert(dying, view) -- et continue de bouger en attendant
		end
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
	view.windup = false
	view.deadAt = os.clock()
	if table.find(dying, view) == nil then
		table.insert(dying, view)
	end
end

local function remove(view: View)
	view.part:Destroy()
	if view.body ~= nil then
		view.body.part:Destroy()
	end
	for _, arm in view.arms do
		arm.part:Destroy()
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
				local windup = entry.windup == true
				if windup and not view.windup then
					view.windupAt = os.clock()
				elseif view.windup and not windup then
					view.strikeAt = os.clock() -- l'annonce est finie : le coup part
					view.strikeFrom = view.swing
				end
				view.windup = windup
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

-- Geste d'attaque : monte vers 1 pendant l'annonce, tombe à -1 au contact, revient à 0.
local function swingOf(view: View, now: number): number
	if view.windup then
		return smooth((now - view.windupAt) / (view.windupTime * 0.85))
	end
	local k = (now - view.strikeAt) / STRIKE_TIME
	if k >= 1 then
		return 0
	elseif k < STRIKE_CONTACT then
		local fall = k / STRIKE_CONTACT
		return view.strikeFrom + (-1 - view.strikeFrom) * fall * fall
	end
	return smooth((k - STRIKE_CONTACT) / (1 - STRIKE_CONTACT)) - 1
end

-- Animation locale d'un ennemi (appelée à chaque image, après le lissage de sa position).
local function animate(view: View, dt: number)
	local now = os.clock()
	local model = view.model
	local body = view.body
	local dead = 0
	if view.deadAt ~= nil then
		dead = math.clamp((now - view.deadAt) / (if view.boss then BOSS_DEATH_TIME else DEATH_TIME), 0, 1)
	end
	local fade = smooth((dead - 0.5) / 0.5)
	if model == nil or body == nil then
		if dead > 0 then
			view.part.Transparency = math.max(view.part.Transparency, fade)
		end
		return
	end
	local position = view.part.Position
	view.push *= math.exp(-PUSH_RETURN * dt)
	local speed = (position - view.lastPosition).Magnitude / math.max(dt, 1e-3)
	view.lastPosition = position
	view.walk += ((if speed > 1 then 1 else 0) - view.walk) * (1 - math.exp(-9 * dt))
	view.phase += dt * (2 + math.min(speed, 24) * 0.42)
	view.swing = swingOf(view, now)
	view.tint += ((if view.windup then 1 else 0) - view.tint) * (1 - math.exp(-14 * dt))

	local scale = model.scale
	local size = math.clamp(view.height / 5.5, 0.35, 1.6)
	local step = math.sin(view.phase)
	local swing = view.swing
	-- Annonce : recul, penché en arrière. Coup : jeté en avant.
	local lean = if swing > 0 then 0.17 * swing else 0.36 * swing
	local lunge = if swing > 0 then 0.4 * swing else 1.2 * swing
	local lift = math.sin(now * 2 + view.seed) * 0.012 * scale * (1 - view.walk)
	local roll, twist = 0, 0
	if view.hops then
		lift += math.abs(step) * 0.75 * size * view.walk
		lean -= math.cos(view.phase * 2) * 0.09 * view.walk
	else
		lift += math.abs(step) * 0.05 * scale * view.walk
		roll = step * 0.075 * view.walk
		twist = math.cos(view.phase) * 0.07 * view.walk
	end
	-- Sortie du sol, avec un petit dépassement.
	local born = math.clamp((now - view.spawnAt) / SPAWN_TIME, 0, 1) - 1
	local rise = born * born * (2.4 * born + 1.4) -- 0 à la fin, négatif au début
	-- Pivot aux pieds : bascule quand il est touché, chute quand il est vaincu (toujours à l'opposé du coup).
	local feet = CFrame.new(position + view.push + Vector3.new(0, -view.height / 2 + rise * view.height, 0))
	local knock = now - view.knockAt
	local tilt = if knock < KNOCK_TIME
		then KNOCK_TILT * math.cos(knock * 11) * (1 - knock / KNOCK_TIME) ^ 2 * math.min(1, knock / 0.05)
		else 0
	if view.boss then
		tilt *= 0.3
	end
	tilt += 1.45 * dead * dead
	feet += view.pushDir * DEATH_PUSH * size * (1 - (1 - dead) * (1 - dead))
	local away = if view.pushDir.Magnitude > 0.1 then view.pushDir else -view.part.CFrame.LookVector
	feet *= CFrame.fromAxisAngle(UP:Cross(away).Unit, tilt)
	local facing = view.part.CFrame.Rotation
	EnemyView.poses[body.part] = {
		feet = feet * facing,
		ground = CFrame.new(position + view.push - Vector3.new(0, view.height / 2, 0)) * facing,
		speed = speed,
		walk = view.walk,
		swing = swing,
		dead = dead,
		rise = rise * view.height,
	}
	local bodyCFrame = feet
		* facing
		* CFrame.new(0, 0, lunge * size)
		* CFrame.Angles(lean, twist, roll)
		* CFrame.new(0, body.part.Size.Y / 2 + lift, 0)
	local tint = WHITE:Lerp(WINDUP_TINT, view.tint)
	body.part.CFrame = bodyCFrame
	body.part.Color = tint
	body.part.Transparency = fade

	local stride = step * model.stride * (0.18 + 0.82 * view.walk)
	local raise = if swing > 0 then swing * model.raise else swing * 0.35
	for _, arm in view.arms do
		local rel = arm.rel :: Vector3
		local pivot = arm.pivot :: Vector3
		local late = if swing > 0 then arm.side * 0.08 * math.sin(now * 9) * swing else 0 -- les bras tremblent un peu avant de frapper
		arm.part.CFrame = bodyCFrame
			* CFrame.new(rel)
			* CFrame.new(pivot)
			* CFrame.Angles(arm.side * stride + raise + late, 0, 0)
			* CFrame.new(-pivot)
		arm.part.Color = tint
		arm.part.Transparency = fade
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
		view.knockAt = os.clock()
		local flash = Instance.new("Highlight")
		flash.Adornee = if view.body ~= nil then view.body.part else view.part
		flash.FillColor = WHITE
		flash.FillTransparency = 0.15
		flash.OutlineTransparency = 1
		flash.DepthMode = Enum.HighlightDepthMode.Occluded
		flash.Parent = folder
		TweenService:Create(flash, TweenInfo.new(0.26), { FillTransparency = 1 }):Play()
		task.delay(0.28, flash.Destroy, flash)
		onImpact(view.part.Position, view.height)
	end)
end

function EnemyView.start()
	folder = Instance.new("Folder")
	folder.Name = "EnemyVisuals" -- local à ce client, jamais répliqué
	folder.Parent = workspace
	-- Maillages chargés d'avance : le premier ennemi de chaque type apparaît tout de suite.
	for _, model in EnemyModels do
		withTemplate(model.body.mesh, function() end)
		for _, arm in model.arms do
			withTemplate(arm.mesh, function() end)
		end
	end
	Remotes.get(Remotes.Names.EnemySnapshot).OnClientEvent:Connect(onSnapshot)
	RunService.RenderStepped:Connect(function(dt)
		local alpha = 1 - math.exp(-SMOOTHING * dt)
		for _, view in views do
			view.part.CFrame = view.part.CFrame:Lerp(view.target, alpha)
			animate(view, dt)
		end
		for i = #dying, 1, -1 do
			local view = dying[i]
			local deadAt = view.deadAt
			if deadAt ~= nil and os.clock() - deadAt >= (if view.boss then BOSS_DEATH_TIME else DEATH_TIME) then
				remove(view)
				table.remove(dying, i)
			else
				animate(view, dt)
			end
		end
	end)
end

return EnemyView
