--!strict

-- Outils de tournage du film de minuit (NewYearFilm) : pièces, reliques géantes, projecteurs, rayons, poussière et trajets de caméra.
-- Tout est local à ce joueur et construit loin de la carte.

local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local RelicModels = require(ReplicatedStorage.Shared.Config.RelicModels)

local FilmKit = {}

FilmKit.GLOW = RelicModels.auraImage
FilmKit.GOLD = Color3.fromRGB(255, 196, 84)
FilmKit.BRASS = Color3.fromRGB(196, 140, 52)

-- Un plan : place la caméra et anime le décor. `u` = avancement du plan (0 à 1), `t` = temps du film.
export type Look = { [string]: any }
export type View = { frame: CFrame, fov: number, focus: number?, blur: number?, sun: number? } -- `sun` : force de la lumière générale
export type FilmSet = {
	folder: Folder,
	look: Look, -- éclairage du plateau (propriétés de Lighting)
	air: Look?, -- plateau en extérieur : vrai ciel et brume (propriétés de Atmosphere)
	view: (id: string, u: number, t: number) -> View,
}

function FilmKit.part(parent: Instance, props: { [string]: any }): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	for key, value in props do
		(part :: any)[key] = value
	end
	part.Parent = parent
	return part
end

-- Cylindre debout.
function FilmKit.column(parent: Instance, at: CFrame, height: number, width: number, props: { [string]: any }): Part
	local part = FilmKit.part(parent, props)
	part.Shape = Enum.PartType.Cylinder
	part.Size = Vector3.new(height, width, width)
	part.CFrame = at * CFrame.Angles(0, 0, math.pi / 2)
	return part
end

-- Boîte noire : le studio de tournage (aucun ciel, aucun reflet).
function FilmKit.blackBox(parent: Instance, center: CFrame, half: number)
	for _, face in Enum.NormalId:GetEnumItems() do
		local normal = Vector3.FromNormalId(face)
		local size = Vector3.new(half * 2, half * 2, half * 2) * (Vector3.one - normal:Abs()) + normal:Abs() * 2
		FilmKit.part(parent, {
			Name = "Black",
			Size = size,
			CFrame = center * CFrame.new(normal * half),
			Color = Color3.new(0, 0, 0),
			Material = Enum.Material.Neon,
		})
	end
end

local templates: { [string]: MeshPart } = {}

-- À appeler avant de construire (attend le réseau).
function FilmKit.loadRelics(ids: { string })
	local waiting = 0
	for _, id in ids do
		local def = RelicModels.get(id)
		if def ~= nil and templates[id] == nil then
			waiting += 1
			task.spawn(function()
				local ok, mesh = pcall(function()
					return AssetService:CreateMeshPartAsync(Content.fromUri(def.mesh))
				end)
				if ok then
					mesh.TextureID = def.texture or ""
					mesh.Anchored = true
					mesh.CanCollide = false
					mesh.CanQuery = false
					mesh.CanTouch = false
					mesh.Material = Enum.Material.SmoothPlastic
					templates[id] = mesh
				end
				waiting -= 1
			end)
		end
	end
	local start = os.clock()
	while waiting > 0 and os.clock() - start < 15 do
		task.wait(0.1)
	end
end

-- Relique géante posée sur `at` (point du sol, face vers l'avant de `at`). nil si le modèle n'a pas chargé.
function FilmKit.relic(parent: Instance, id: string, at: CFrame, height: number, shadow: boolean?): MeshPart?
	local template, def = templates[id], RelicModels.get(id)
	if template == nil or def == nil then
		return nil
	end
	local mesh = template:Clone()
	mesh.Name = id
	mesh.Size = def.size * (height / def.size.Y)
	mesh.CFrame = at * CFrame.new(0, height / 2, 0)
	mesh.CastShadow = shadow == true
	mesh.Parent = parent
	return mesh
end

function FilmKit.lamp(parent: Instance, position: Vector3, range: number, brightness: number, color: Color3): PointLight
	local holder = FilmKit.part(parent, { Name = "Lamp", Size = Vector3.one, Position = position, Transparency = 1 })
	local light = Instance.new("PointLight")
	light.Range = range
	light.Brightness = brightness
	light.Color = color
	light.Parent = holder
	return light
end

function FilmKit.spot(
	parent: Instance,
	from: Vector3,
	to: Vector3,
	angle: number,
	brightness: number,
	color: Color3,
	shadows: boolean?
): SpotLight
	local holder = FilmKit.part(parent, {
		Name = "Spot",
		Size = Vector3.one,
		CFrame = CFrame.lookAt(from, to, if math.abs((to - from).Unit.Y) > 0.99 then Vector3.xAxis else Vector3.yAxis),
		Transparency = 1,
	})
	local light = Instance.new("SpotLight")
	light.Face = Enum.NormalId.Front
	light.Range = 60
	light.Angle = angle
	light.Brightness = brightness
	light.Color = color
	light.Shadows = shadows == true
	light.Parent = holder
	return light
end

-- Rayon de lumière visible, doux sur les bords.
function FilmKit.ray(
	parent: Instance,
	from: Vector3,
	to: Vector3,
	width0: number,
	width1: number,
	color: Color3,
	transparency: number
): Beam
	local holder = FilmKit.part(parent, { Name = "Ray", Size = Vector3.one, Position = from, Transparency = 1 })
	local first, second = Instance.new("Attachment"), Instance.new("Attachment")
	second.Position = to - from
	first.Parent = holder
	second.Parent = holder
	local beam = Instance.new("Beam")
	beam.Attachment0 = first
	beam.Attachment1 = second
	beam.Width0 = width0
	beam.Width1 = width1
	beam.Segments = 1
	beam.FaceCamera = true
	beam.LightEmission = 1
	beam.LightInfluence = 0
	beam.Texture = FilmKit.GLOW
	beam.TextureMode = Enum.TextureMode.Stretch
	beam.TextureLength = 1
	beam.TextureSpeed = 0
	beam.Color = ColorSequence.new(color)
	beam.Transparency = NumberSequence.new(transparency)
	beam.Parent = holder
	return beam
end

-- Poussière d'or qui flotte dans la lumière.
function FilmKit.dust(
	parent: Instance,
	center: CFrame,
	size: Vector3,
	rate: number,
	color: Color3,
	scale: number
): ParticleEmitter
	local holder = FilmKit.part(parent, { Name = "Dust", Size = size, CFrame = center, Transparency = 1 })
	local dust = Instance.new("ParticleEmitter")
	dust.Texture = FilmKit.GLOW
	dust.Rate = rate
	dust.Lifetime = NumberRange.new(5, 9)
	dust.Speed = NumberRange.new(0.3, 1.4)
	dust.SpreadAngle = Vector2.new(180, 180)
	dust.Size = NumberSequence.new(0.3 * scale)
	dust.Color = ColorSequence.new(color)
	dust.LightEmission = 1
	dust.LightInfluence = 0
	dust.Shape = Enum.ParticleEmitterShape.Box
	dust.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	dust.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.3, 0.35),
		NumberSequenceKeypoint.new(0.7, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	dust.Parent = holder
	return dust
end

-- Grand halo qui regarde toujours la caméra.
function FilmKit.halo(
	parent: Instance,
	position: Vector3,
	size: number,
	color: Color3,
	transparency: number
): ImageLabel
	local holder = FilmKit.part(parent, { Name = "Halo", Size = Vector3.one, Position = position, Transparency = 1 })
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(size, size)
	gui.LightInfluence = 0
	gui.MaxDistance = 5000
	gui.Parent = holder
	local image = Instance.new("ImageLabel")
	image.Size = UDim2.fromScale(1, 1)
	image.BackgroundTransparency = 1
	image.Image = FilmKit.GLOW
	image.ImageColor3 = color
	image.ImageTransparency = transparency
	image.Parent = gui
	return image
end

-- Travelling d'un point à un autre : départ et arrivée jamais arrêtés net (le plan coupe en mouvement).
function FilmKit.travel(u: number, fromEye: Vector3, toEye: Vector3, fromLook: Vector3, toLook: Vector3): CFrame
	local v = u * 0.65 + 0.35 * u * u * (3 - 2 * u)
	return CFrame.lookAt(fromEye:Lerp(toEye, v), fromLook:Lerp(toLook, v))
end

function FilmKit.folder(name: string): Folder
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = Workspace
	return folder
end

return FilmKit
