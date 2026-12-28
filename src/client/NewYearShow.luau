--!strict

-- Spectacle de minuit DANS le Grand Hall (event du Nouvel An) : le compte à rebours géant en 3D flotte au-dessus du Gouffre et regarde chaque joueur, une
-- colonne de lumière monte du Gouffre, puis tout explose à minuit. Purement local. NewYearUI donne le texte, NewYearView donne l'explosion.
-- Le mode « réduire les mouvements » de Roblox enlève l'éclair et la secousse.

local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local BaseUI = require(script.Parent.BaseUI)
local NewYearGlyphs = require(ReplicatedStorage.Shared.NewYearGlyphs)
local RelicModels = require(ReplicatedStorage.Shared.Config.RelicModels)

local NewYearShow = {}

local new = BaseUI.new
local player = Players.LocalPlayer

local CENTER = Vector3.new(0, 66, 0) -- au-dessus du Gouffre
local HALL_RADIUS = 135 -- au-delà (musées), le panneau est caché par les murs : NewYearUI affiche alors le texte à l'écran
local PIT_Y = -4 -- plus bas, le joueur est dans le Gouffre : les blocs cachent le panneau
local GOLD = Color3.fromRGB(255, 200, 80)
local SWAY = math.rad(14) -- le texte se balance doucement : on voit son épaisseur

-- Deux couches : les lettres dorées, et un bord sombre un peu plus large, juste derrière (unités : hauteur de lettre).
local STROKE = NewYearGlyphs.STROKE
local LAYERS = {
	{ color = Color3.fromRGB(255, 190, 50), stroke = STROKE, depth = 0.3, z = 0 },
	{ color = BaseUI.Colors.OUTLINE, stroke = STROKE + 0.09, depth = 0.24, z = 0.08 },
}

-- Lampes placées entre le texte et le joueur : sans elles, l'or est presque noir la nuit.
local LAMPS = { -55, 0, 55 }

type Block = { part: Part, offset: CFrame, size: Vector3 }
type Sign = {
	model: Folder,
	board: Part,
	lamps: Part,
	halo: ImageLabel,
	column: Beam,
	link: RBXScriptConnection,
	bars: { Part },
	rounds: { Part },
	blocks: { Block },
	parts: { BasePart },
	frames: { CFrame },
	height: number,
	drawn: number, -- hauteur affichée en ce moment
	popAt: number,
}
local sign: Sign? = nil
local shown = ""

local function hiddenPart(name: string, position: Vector3, size: Vector3, parent: Instance): Part
	return new("Part", {
		Name = name,
		Anchored = true,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		Transparency = 1,
		Size = size,
		Position = position,
	}, parent)
end

-- Le texte regarde le joueur en se balançant ; à chaque nouveau chiffre il surgit en tournant.
local function render(current: Sign)
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	local age = math.min(1, (os.clock() - current.popAt) / 0.45)
	local ease = TweenService:GetValue(age, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	local height = current.height * (0.35 + 0.65 * ease)
	local spin = (1 - ease) * math.rad(100) + math.sin(os.clock() * 1.3) * SWAY
	local facing = CFrame.lookAt(CENTER, camera.CFrame.Position)
	current.board.CFrame = facing * CFrame.new(0, 0, 10)
	current.lamps.CFrame = facing * CFrame.new(0, 0, -30)
	local root = facing * CFrame.Angles(0, spin, 0)
	local resized = math.abs(height - current.drawn) > 0.001
	current.drawn = height
	for index, block in current.blocks do
		if resized then
			block.part.Size = block.size * height
		end
		current.frames[index] = root * (block.offset.Rotation + block.offset.Position * height)
	end
	Workspace:BulkMoveTo(current.parts, current.frames, Enum.BulkMoveMode.FireCFrameChanged)
end

local function take(pool: { Part }, index: number, shape: Enum.PartType, parent: Instance): Part
	local part = pool[index]
	if part == nil then
		part = hiddenPart(shape.Name, CENTER, Vector3.one, parent)
		part.Shape = shape
		part.Material = Enum.Material.SmoothPlastic
		part.Transparency = 0
		pool[index] = part
	end
	part.Parent = parent
	return part
end

-- Fabrique le texte en réutilisant les pièces du texte précédent.
local function write(current: Sign, value: string)
	current.blocks, current.parts, current.frames = {}, {}, {}
	local bars, rounds = 0, 0
	for _, layer in LAYERS do
		for _, piece in NewYearGlyphs.layout(value, #value == 1) do
			local part: Part
			local offset = CFrame.new(-piece.x, piece.y, layer.z) -- la face avant regarde -Z : x est inversé
			local size: Vector3
			if piece.length > 0 then
				bars += 1
				part = take(current.bars, bars, Enum.PartType.Block, current.model)
				offset *= CFrame.Angles(0, 0, -piece.angle)
				size = Vector3.new(piece.length, layer.stroke, layer.depth)
			else
				rounds += 1
				part = take(current.rounds, rounds, Enum.PartType.Cylinder, current.model)
				offset *= CFrame.Angles(0, math.pi / 2, 0)
				size = Vector3.new(layer.depth, layer.stroke, layer.stroke)
			end
			part.Color = layer.color
			table.insert(current.blocks, { part = part, offset = offset, size = size })
			table.insert(current.parts, part)
		end
	end
	for index = bars + 1, #current.bars do
		current.bars[index].Parent = nil
	end
	for index = rounds + 1, #current.rounds do
		current.rounds[index].Parent = nil
	end
	current.drawn = 0
end

local function build(): Sign
	local model = new("Folder", { Name = "NewYearShow" }, Workspace) -- local à ce client
	local board = hiddenPart("Halo", CENTER, Vector3.new(200, 110, 0.2), model)
	local gui = new("SurfaceGui", {
		Face = Enum.NormalId.Front,
		SizingMode = Enum.SurfaceGuiSizingMode.FixedSize,
		CanvasSize = Vector2.new(400, 220),
		LightInfluence = 0,
		MaxDistance = 600,
	}, board)
	local halo = new("ImageLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Image = RelicModels.auraImage,
		ImageColor3 = GOLD,
		ImageTransparency = 0.6,
	}, gui)

	local lamps = hiddenPart("Lamps", CENTER, Vector3.one, model)
	for _, x in LAMPS do
		local holder = new("Attachment", { Position = Vector3.new(x, 8, 0) }, lamps)
		new(
			"PointLight",
			{ Range = 60, Brightness = 1, Color = Color3.fromRGB(255, 225, 170), Shadows = false },
			holder
		)
	end

	-- Colonne de lumière, du fond du Gouffre jusqu'au ciel.
	local base = hiddenPart("Column", Vector3.new(0, 0, 0), Vector3.one, model)
	local bottom = new("Attachment", { Position = Vector3.new(0, -130, 0) }, base)
	local top = new("Attachment", { Position = Vector3.new(0, 330, 0) }, base)
	local column = new("Beam", {
		Attachment0 = bottom,
		Attachment1 = top,
		FaceCamera = true,
		Segments = 1,
		Width0 = 0,
		Width1 = 0,
		LightEmission = 1,
		LightInfluence = 0,
		Texture = RelicModels.auraImage,
		TextureMode = Enum.TextureMode.Stretch,
		TextureLength = 1,
		TextureSpeed = 0,
		Color = ColorSequence.new(GOLD, Color3.fromRGB(255, 240, 200)),
		Transparency = NumberSequence.new(0.35),
	}, base)

	local created: Sign = {
		model = model,
		board = board,
		lamps = lamps,
		halo = halo,
		column = column,
		link = nil :: any,
		bars = {},
		rounds = {},
		blocks = {},
		parts = {},
		frames = {},
		height = 1,
		drawn = 0,
		popAt = 0,
	}
	created.link = RunService.PreRender:Connect(function()
		render(created)
	end)
	return created
end

function NewYearShow.inHall(): boolean
	local character = player.Character
	if character == nil or player:GetAttribute("ExpeditionState") == "inExpedition" then
		return false
	end
	local position = character:GetPivot().Position
	return position.Y > PIT_Y and Vector3.new(position.X, 0, position.Z).Magnitude < HALL_RADIUS
end

-- Texte du panneau ("" = rien). `height` : hauteur des lettres, en studs. `strong` : chaque nouveau texte surgit et la colonne de lumière s'élargit.
function NewYearShow.setSign(value: string, height: number, strong: boolean)
	if player:GetAttribute("ExpeditionState") == "inExpedition" then
		value = ""
	end
	if value == shown then
		return
	end
	shown = value
	local current = sign
	if value == "" then
		if current ~= nil then
			current.link:Disconnect()
			current.model:Destroy()
			for _, pool in { current.bars, current.rounds } do
				for _, part in pool do
					part:Destroy()
				end
			end
			sign = nil
		end
		return
	end
	local ready = current or build()
	sign = ready
	write(ready, value)
	ready.height = height
	if strong then
		ready.popAt = os.clock()
		ready.halo.ImageTransparency = 0.1
		TweenService:Create(ready.halo, TweenInfo.new(0.8), { ImageTransparency = 0.6 }):Play()
		TweenService:Create(ready.column, TweenInfo.new(0.5), {
			Width0 = math.min(ready.column.Width0 + 4, 44),
			Width1 = math.min(ready.column.Width1 + 4, 44),
		}):Play()
	end
end

local function shake()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid == nil or not NewYearShow.inHall() then
		return
	end
	local start = os.clock()
	while os.clock() - start < 1.1 and humanoid.Parent ~= nil do
		local force = 0.9 * (1 - (os.clock() - start) / 1.1)
		humanoid.CameraOffset = Vector3.new((math.random() - 0.5) * 2 * force, (math.random() - 0.5) * 2 * force, 0)
		RunService.PreRender:Wait()
	end
	humanoid.CameraOffset = Vector3.zero
end

-- Minuit : la colonne éclate, un éclair doré, une onde de lumière et la secousse. Une seule fois par spectacle.
function NewYearShow.explode()
	if player:GetAttribute("ExpeditionState") == "inExpedition" then
		return
	end
	BaseUI.play("boom")
	local current = sign or build()
	sign = current
	local out = TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(current.column, out, { Width0 = 120, Width1 = 190 }):Play()
	task.delay(0.6, function()
		if current.model.Parent ~= nil then
			TweenService:Create(current.column, TweenInfo.new(3), { Width0 = 0, Width1 = 0 }):Play()
		end
	end)

	local core = hiddenPart("Core", CENTER, Vector3.one, current.model)
	for index, color in { GOLD, Color3.fromRGB(255, 95, 110), Color3.fromRGB(110, 200, 255) } do
		local wave = new("ParticleEmitter", {
			Enabled = false,
			Texture = "rbxasset://textures/particles/sparkles_main.dds",
			Color = ColorSequence.new(color),
			LightEmission = 0.4,
			LightInfluence = 0,
			Lifetime = NumberRange.new(1.6, 2.8),
			Speed = NumberRange.new(50 + index * 22, 62 + index * 22),
			SpreadAngle = Vector2.new(180, 180),
			Drag = 1.3,
			Acceleration = Vector3.new(0, -12, 0),
			Size = NumberSequence.new(9, 0),
		}, core)
		wave:Emit(80)
	end
	task.delay(4, function()
		core:Destroy()
	end)

	if GuiService.ReducedMotionEnabled then
		return
	end
	local flash = new("ColorCorrectionEffect", {
		Name = "NewYearFlash",
		Brightness = 0.4,
		TintColor = Color3.fromRGB(255, 240, 205),
	}, Lighting)
	local fade = TweenService:Create(flash, TweenInfo.new(1.4), { Brightness = 0, TintColor = Color3.new(1, 1, 1) })
	fade.Completed:Once(function()
		flash:Destroy()
	end)
	fade:Play()
	task.spawn(shake)
end

return NewYearShow
