--!strict

-- Le leak du film de minuit : le fond du Gouffre se fissure, les dalles tombent, et un œil de serpent géant s'ouvre dessous (demande du propriétaire,
-- 2026-12-28 : « Il dormait sous vos pieds », une date, et RIEN qui dise de quelle Aile il s'agit).
-- Tout est en pièces simples, animé d'après le temps du film seulement.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local FilmKit = require(script.Parent.FilmKit)
local FilmRules = require(ReplicatedStorage.Shared.FilmRules)

local FilmEye = {}

local ramp = FilmRules.ramp

local CRACK, FALL, OPEN, SHUT = 62.16, 65.4, 68.56, 76.75
local HOLE = 21 -- rayon du trou
local R = 11 -- rayon de l'œil
local DEPTH = 26
local AMBER = Color3.fromRGB(255, 140, 40)

type Mover = { part: BasePart, frame: CFrame }

-- Deux coins forment un triangle plat, d'épaisseur `thick`, face du dessus à y = 0.
local function triangle(
	parent: Instance,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	thick: number,
	color: Color3
): { BasePart }
	local ab, ac, bc = b - a, c - a, c - b
	if ab:Dot(ab) > ac:Dot(ac) and ab:Dot(ab) > bc:Dot(bc) then
		c, a = a, c
	elseif ac:Dot(ac) > bc:Dot(bc) and ac:Dot(ac) > ab:Dot(ab) then
		a, b = b, a
	end
	ab, ac, bc = b - a, c - a, c - b
	local right = ac:Cross(ab).Unit
	local up = bc:Cross(right).Unit
	local back = bc.Unit
	local height = math.abs(ab:Dot(up))
	local drop = Vector3.new(0, -thick / 2, 0)
	local made = {}
	for index, frame in
		{
			CFrame.fromMatrix((a + b) / 2 + drop, right, up, back),
			CFrame.fromMatrix((a + c) / 2 + drop, -right, up, -back),
		}
	do
		local wedge = Instance.new("WedgePart")
		wedge.Anchored = true
		wedge.CanCollide = false
		wedge.CanQuery = false
		wedge.CanTouch = false
		wedge.Material = Enum.Material.Slate
		wedge.Color = color
		wedge.Size = Vector3.new(thick, height, math.abs((if index == 1 then ab else ac):Dot(back)))
		wedge.CFrame = frame
		wedge.Parent = parent
		table.insert(made, wedge)
	end
	return made
end

local function ellipsoid(parent: Instance, size: Vector3, props: { [string]: any }): Part
	local part = FilmKit.part(parent, props)
	part.Size = size
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = part
	return part
end

function FilmEye.build(lite: boolean): FilmKit.FilmSet
	local folder = FilmKit.folder("FilmEye")
	local o = Vector3.new(-3000, 3000, 3000)
	local random = Random.new(2027)
	FilmKit.blackBox(folder, CFrame.new(o), 220)

	-- LE SOL ----------------------------------------------------------------------------------------------------------------------
	type Plate = {
		parts: { Mover }, -- repère : le centre de la dalle
		center: Vector3,
		radius: number,
		wake: number, -- moment où la fissure l'atteint
		fall: number?,
		spin: Vector3,
		tilt: Vector3,
		settled: boolean,
	}
	local plates: { Plate } = {}
	local cells, step = if lite then 12 else 16, if lite then 8 else 6
	local points: { [string]: Vector3 } = {}
	for x = 0, cells do
		for z = 0, cells do
			points[`{x},{z}`] = Vector3.new(
				(x - cells / 2) * step + random:NextNumber(-0.34, 0.34) * step,
				0,
				(z - cells / 2) * step + random:NextNumber(-0.34, 0.34) * step
			)
		end
	end
	for x = 0, cells - 1 do
		for z = 0, cells - 1 do
			local a, b = points[`{x},{z}`], points[`{x + 1},{z}`]
			local c, d = points[`{x + 1},{z + 1}`], points[`{x},{z + 1}`]
			local center = (a + b + c + d) / 4
			local shade = Color3.fromRGB(74, 66, 72):Lerp(Color3.fromRGB(44, 40, 48), random:NextNumber())
			local thick = random:NextNumber(1.5, 2.3)
			local plate: Plate = {
				parts = {},
				center = center,
				radius = center.Magnitude,
				-- La fissure part du centre et avance en zigzag.
				wake = CRACK + (center.Magnitude / 48) * 2.1 + random:NextNumber(0, 0.7),
				fall = if center.Magnitude < HOLE
					then FALL + center.Magnitude / HOLE * 0.7 + random:NextNumber(0, 0.35)
					else nil,
				spin = Vector3.new(
					random:NextNumber(-1.6, 1.6),
					random:NextNumber(-0.6, 0.6),
					random:NextNumber(-1.6, 1.6)
				),
				tilt = Vector3.new(random:NextNumber(-0.07, 0.07), 0, random:NextNumber(-0.07, 0.07)),
				settled = false,
			}
			for _, corners in { { a, b, c }, { a, c, d } } do
				for _, wedge in
					triangle(folder, corners[1] - center, corners[2] - center, corners[3] - center, thick, shade)
				do
					table.insert(plate.parts, { part = wedge, frame = wedge.CFrame })
				end
			end
			table.insert(plates, plate)
		end
	end
	-- Rochers autour, pour fermer la grotte.
	for index = 1, if lite then 26 else 54 do
		local angle = index * 2.4
		local distance = random:NextNumber(46, 74)
		local size = random:NextNumber(12, 30)
		FilmKit.part(folder, {
			Size = Vector3.new(size, size * random:NextNumber(0.8, 1.9), size * 0.8),
			CFrame = CFrame.new(
				o + Vector3.new(math.cos(angle) * distance, random:NextNumber(-3, 9), math.sin(angle) * distance)
			) * CFrame.Angles(random:NextNumber(-0.5, 0.5), random:NextNumber(0, 6), random:NextNumber(-0.5, 0.5)),
			Color = Color3.fromRGB(46, 42, 50),
			Material = Enum.Material.Slate,
			CastShadow = true,
		})
	end
	-- La lueur sous les dalles.
	local magma = FilmKit.part(folder, {
		Size = Vector3.new(cells * step * 0.94, 0.4, cells * step * 0.94),
		Position = o + Vector3.new(0, -2.7, 0),
		Color = Color3.new(0, 0, 0),
		Material = Enum.Material.Neon,
	})
	local under = {}
	for index = 0, 4 do
		local angle = index / 4 * math.pi * 2
		local spread = if index == 4 then 0 else 20
		table.insert(
			under,
			FilmKit.lamp(folder, o + Vector3.new(math.cos(angle) * spread, 7, math.sin(angle) * spread), 38, 0, AMBER)
		)
	end
	-- Une lanterne oubliée par un fouilleur : seule lumière chaude du plan calme, elle vacille, s'éteint, puis tombe avec les dalles.
	local lanternAt = o + Vector3.new(4.5, 0, 9)
	local lantern: { Mover } = {}
	local function piece(size: Vector3, y: number, color: Color3, material: Enum.Material): Part
		local part = FilmKit.part(folder, { Size = size, Color = color, Material = material })
		part.CastShadow = true
		table.insert(lantern, { part = part, frame = CFrame.new(0, y, 0) })
		return part
	end
	local iron = Color3.fromRGB(58, 46, 34)
	piece(Vector3.new(1.7, 0.35, 1.7), 0.18, iron, Enum.Material.Metal)
	piece(Vector3.new(1.7, 0.3, 1.7), 2.25, iron, Enum.Material.Metal)
	piece(Vector3.new(0.9, 0.35, 0.9), 2.55, iron, Enum.Material.Metal)
	for _, corner in { { -1, -1 }, { -1, 1 }, { 1, -1 }, { 1, 1 } } do
		local bar = piece(Vector3.new(0.16, 2, 0.16), 1.2, iron, Enum.Material.Metal)
		bar.CastShadow = false
		lantern[#lantern].frame = CFrame.new(corner[1] * 0.7, 1.2, corner[2] * 0.7)
	end
	local flame = ellipsoid(folder, Vector3.new(0.6, 1.25, 0.6), { Color = AMBER, Material = Enum.Material.Neon })
	table.insert(lantern, { part = flame, frame = CFrame.new(0, 1.02, 0) })
	flame.CastShadow = false
	local flameLight = FilmKit.lamp(folder, lanternAt + Vector3.new(0, 3, 0), 30, 0, Color3.fromRGB(255, 160, 80))
	local moon =
		FilmKit.spot(folder, o + Vector3.new(-18, 36, -22), o, 80, 2.2, Color3.fromRGB(120, 150, 230), not lite)
	local moonRay = FilmKit.ray(
		folder,
		o + Vector3.new(-18, 60, -22),
		o + Vector3.new(0, 0, 0),
		8,
		46,
		Color3.fromRGB(120, 150, 230),
		0.86
	)
	local shafts = {}
	for index = 1, 9 do
		local angle = index * 2.4
		local foot = o + Vector3.new(math.cos(angle), 0, math.sin(angle)) * (4 + index * 1.7)
		table.insert(
			shafts,
			FilmKit.ray(
				folder,
				foot + Vector3.new(0, -4, 0),
				foot + (foot - o) * 0.5 + Vector3.new(0, 44, 0),
				3,
				13,
				AMBER,
				1
			)
		)
	end
	FilmKit.dust(
		folder,
		CFrame.new(o + Vector3.new(0, 10, 0)),
		Vector3.new(70, 20, 70),
		if lite then 20 else 50,
		Color3.fromRGB(150, 170, 220),
		0.7
	)
	local smokeHolder =
		FilmKit.part(folder, { Size = Vector3.new(36, 1, 36), Position = o + Vector3.new(0, -2, 0), Transparency = 1 })
	local smoke = Instance.new("ParticleEmitter")
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Rate = 0
	smoke.Lifetime = NumberRange.new(1.6, 3)
	smoke.Speed = NumberRange.new(6, 16)
	smoke.Size = NumberSequence.new(6, 17)
	smoke.Color = ColorSequence.new(Color3.fromRGB(120, 100, 84))
	smoke.LightInfluence = 1
	smoke.Transparency = NumberSequence.new(0.72, 1)
	smoke.RotSpeed = NumberRange.new(-30, 30)
	smoke.Rotation = NumberRange.new(0, 360)
	smoke.Parent = smokeHolder

	-- L'ŒIL -----------------------------------------------------------------------------------------------------------------------
	-- Repère de l'œil : -Z regarde la caméra (vers le haut), +Y = le front.
	local socket = CFrame.new(o + Vector3.new(0, -DEPTH, 0)) * CFrame.Angles(math.pi / 2, 0, 0)
	local face = Instance.new("Folder")
	face.Name = "Face"
	face.Parent = folder

	local gaze: { Mover } = {} -- tout ce qui suit le regard
	local function look(part: BasePart, frame: CFrame)
		part.CFrame = socket * frame
		table.insert(gaze, { part = part, frame = frame })
	end
	local ball = FilmKit.part(face, {
		Shape = Enum.PartType.Ball,
		Size = Vector3.one * R * 2,
		Color = Color3.fromRGB(74, 26, 6),
		Reflectance = 0.04,
	})
	look(ball, CFrame.identity)
	-- Point de la sphère : `theta` = écart avec l'axe du regard, `phi` = tour du cadran.
	local function onBall(theta: number, phi: number, radius: number): Vector3
		return Vector3.new(math.sin(theta) * math.cos(phi), math.sin(theta) * math.sin(phi), -math.cos(theta)) * radius
	end
	-- Iris : des centaines de fibres, du jaune vif près de la pupille à l'orange brûlé.
	local fibers = if lite then 84 else 170
	for index = 1, fibers do
		local phi = index / fibers * math.pi * 2 + random:NextNumber(-0.02, 0.02)
		local cuts = { 0.08, random:NextNumber(0.24, 0.36), random:NextNumber(0.46, 0.56), 0.74 }
		for layer = 1, 3 do
			local from, to = cuts[layer], cuts[layer + 1]
			local start, finish =
				onBall(from, phi, R + 0.04 * layer), onBall(to, phi + random:NextNumber(-0.03, 0.03), R + 0.04 * layer)
			local middle = (from + to) / 2
			local inner, outer = Color3.fromRGB(255, 196, 60), Color3.fromRGB(178, 44, 6)
			local tint = inner:Lerp(outer, math.clamp((middle - 0.12) / 0.5 + random:NextNumber(-0.16, 0.16), 0, 1))
			local bright = random:NextNumber() < (if layer == 1 then 0.4 else 0.2)
			local fiber = FilmKit.part(face, {
				Size = Vector3.new(
					2 * math.pi * R * math.sin(middle) / fibers * random:NextNumber(0.7, 1.25),
					0.16,
					(finish - start).Magnitude * 1.06
				),
				Color = if bright then tint else tint:Lerp(Color3.fromRGB(90, 24, 4), 0.45),
				Material = if bright then Enum.Material.Neon else Enum.Material.SmoothPlastic,
			})
			look(fiber, CFrame.lookAt((start + finish) / 2, finish, (start + finish) / 2))
		end
	end
	-- Anneau sombre autour de l'iris.
	for index = 1, 60 do
		local phi = index / 60 * math.pi * 2
		local at = onBall(0.77, phi, R + 0.02)
		local ring = FilmKit.part(face, { Size = Vector3.new(0.92, 0.4, 1.5), Color = Color3.fromRGB(24, 6, 2) })
		look(ring, CFrame.lookAt(at, onBall(0.9, phi, R), at))
	end
	local pupil = ellipsoid(face, Vector3.new(4, 14, 3), { Color = Color3.new(0, 0, 0), Material = Enum.Material.Neon })
	local pupilMesh = pupil:FindFirstChildOfClass("SpecialMesh") :: SpecialMesh
	look(pupil, CFrame.new(0, 0, -(R - 0.75)))
	local rim = ellipsoid(
		face,
		Vector3.new(4.5, 14.6, 2.6),
		{ Color = Color3.fromRGB(255, 128, 24), Material = Enum.Material.Neon }
	)
	local rimMesh = rim:FindFirstChildOfClass("SpecialMesh") :: SpecialMesh
	look(rim, CFrame.new(0, 0, -(R - 0.8)))
	-- Cornée humide et reflets (ils ne suivent pas le regard : c'est la lumière qui est fixe).
	FilmKit.part(face, {
		Shape = Enum.PartType.Ball,
		Size = Vector3.one * (R + 0.9) * 2,
		CFrame = socket,
		Color = Color3.fromRGB(255, 220, 170),
		Material = Enum.Material.Glass,
		Transparency = 0.93,
		Reflectance = 0.06,
	})
	for _, spark in { { -3.6, 4.6, 2.3, 1.5 }, { 3.1, -4.2, 0.9, 0.7 } } do
		local flat = Vector3.new(spark[1], spark[2], 0)
		local at = flat + Vector3.new(0, 0, -math.sqrt((R + 1.2) ^ 2 - flat:Dot(flat)))
		local glint = ellipsoid(face, Vector3.new(spark[3], spark[4], 0.3), {
			Color = Color3.fromRGB(255, 250, 235),
			Material = Enum.Material.Neon,
			Transparency = 0.12,
		})
		glint.CFrame = socket * CFrame.lookAt(at, at * 2) * CFrame.Angles(0, 0, 0.5)
	end

	local function scaleColor(dark: number): Color3
		local base = Color3.fromRGB(34, 74, 52):Lerp(Color3.fromRGB(14, 34, 32), random:NextNumber())
		if random:NextNumber() < 0.025 then
			base = Color3.fromRGB(96, 84, 34) -- quelques écailles d'or
		end
		return base:Lerp(Color3.new(0, 0, 0), dark)
	end
	-- Paupières : des écailles posées sur une sphère un peu plus grande, qui tournent autour de l'axe des coins de l'œil.
	local lids: { { part: BasePart, frame: CFrame, side: number } } = {}
	local lidR = R + 1.5
	local across = if lite then 13 else 19
	for _, side in { 1, -1 } do
		for row = 0, 8 do
			local latitude = math.rad(row * 10 + (if row == 0 then 0.5 else 0))
			for column = 0, across - 1 do
				local lambda = math.rad(-86 + 172 * (column + (if row % 2 == 0 then 0 else 0.5)) / (across - 1))
				local flat = Vector3.new(math.sin(lambda), 0, -math.cos(lambda)) * (lidR + row * 0.05)
				local at = CFrame.Angles(side * latitude, 0, 0):VectorToWorldSpace(flat)
				local width = 172 / (across - 1) * math.rad(1) * lidR * 1.45
				local tall = math.max(0.7, math.rad(10) * lidR * math.cos(lambda) * 1.7)
				local scale = ellipsoid(face, Vector3.new(width, tall, if row == 0 then 1.5 else 1.1), {
					Color = if row == 0 then Color3.fromRGB(16, 24, 22) else scaleColor(0),
					Reflectance = 0.03,
				})
				local outward = at.Unit
				local frame = CFrame.lookAt(at, at + outward, outward:Cross(Vector3.xAxis))
				table.insert(lids, { part = scale, frame = frame, side = side })
			end
		end
	end
	-- Le reste de la tête : des anneaux d'écailles de plus en plus grandes, qui s'enfoncent dans le noir.
	local rings = if lite then 8 else 12
	local distance = R + 2.6
	for ring = 1, rings do
		local size = 2.6 + ring * 0.42
		local count = math.floor(2 * math.pi * distance * 1.08 / (size * 0.8))
		for index = 1, count do
			local phi = (index + (ring % 2) * 0.5) / count * math.pi * 2
			local brow = math.max(0, math.sin(phi)) -- arcade plus haute au-dessus de l'œil
			local sink = 1.5 + (distance - R) ^ 1.25 * 0.28 - brow * 2.6 * math.exp(-((ring - 2.5) ^ 2) / 4)
			local at = Vector3.new(math.cos(phi) * distance * 1.14, math.sin(phi) * distance, sink)
			local outward = Vector3.new(math.cos(phi) * 0.35, math.sin(phi) * 0.35, -1).Unit
			local scale =
				ellipsoid(face, Vector3.new(size * 1.12, size * 1.4, size * 0.62) * random:NextNumber(0.92, 1.12), {
					Color = scaleColor(ring * 0.035),
					Reflectance = 0.02,
				})
			scale.CFrame = socket * CFrame.lookAt(at, at + outward, Vector3.new(math.cos(phi), math.sin(phi), 0))
		end
		distance += size * 0.86
	end
	local skull = ellipsoid(face, Vector3.new(130, 120, 34), { Color = Color3.fromRGB(6, 14, 13) })
	skull.CFrame = socket * CFrame.new(0, 0, 24)

	local inFront = function(x: number, y: number, z: number): Vector3
		return (socket * CFrame.new(x, y, -z)).Position
	end
	local key = FilmKit.lamp(face, inFront(-18, 22, 34), 60, 0, Color3.fromRGB(255, 206, 140))
	local cold = FilmKit.lamp(face, inFront(26, -18, 26), 60, 0, Color3.fromRGB(90, 150, 255))
	local inner = FilmKit.lamp(face, inFront(0, 0, 17), 24, 0, AMBER)

	local moved: { BasePart }, frames: { CFrame } = {}, {}
	local function push(part: BasePart, frame: CFrame)
		table.insert(moved, part)
		table.insert(frames, frame)
	end

	return {
		folder = folder,
		look = {
			ClockTime = 7.6, -- lumière rasante : chaque dalle accroche un bord
			GeographicLatitude = -40,
			Brightness = 0.6,
			ColorShift_Top = Color3.fromRGB(0, 10, 60),
			Ambient = Color3.fromRGB(20, 22, 34),
			OutdoorAmbient = Color3.fromRGB(20, 22, 34),
			EnvironmentDiffuseScale = 0,
			EnvironmentSpecularScale = 0.25,
			ExposureCompensation = 0.1,
		},
		view = function(id, u, t)
			table.clear(moved)
			table.clear(frames)
			-- Dalles : elles s'écartent, puis celles du centre tombent.
			local crack = t - CRACK
			for _, plate in plates do
				local live = crack > 0 and t < 72
				if live or not plate.settled then
					plate.settled = not live
					local gap = ramp(t, plate.wake, plate.wake + 0.35) + 0.6 * ramp(t, 64.2, FALL)
					local at = plate.center * (1 + 0.085 * gap) + Vector3.new(0, 0.35 * gap, 0)
					local turn = CFrame.Angles(plate.tilt.X * gap, 0, plate.tilt.Z * gap)
					if plate.fall ~= nil and t > plate.fall then
						local age = t - plate.fall
						at += Vector3.new(0, -30 * age * age, 0)
						turn *= CFrame.Angles(plate.spin.X * age, plate.spin.Y * age, plate.spin.Z * age)
					end
					local root = CFrame.new(o + at) * turn
					for _, item in plate.parts do
						push(item.part, root * item.frame)
					end
				end
			end
			-- Lueur : elle jaillit, puis s'éteint quand le trou s'ouvre. Le noir complet avant l'œil.
			local glow = ramp(t, CRACK, CRACK + 0.25) * (1 - ramp(t, FALL + 0.3, FALL + 1.4))
			local pulse = glow * (0.85 + 0.15 * math.sin(t * 17) * math.sin(t * 7))
			magma.Color = Color3.new(0, 0, 0):Lerp(Color3.fromRGB(255, 104, 16), pulse)
			magma.Transparency = if t > FALL - 0.05 then 1 else 0
			for _, light in under do
				light.Brightness = 0.55 * pulse
			end
			for index, shaft in shafts do
				shaft.Transparency =
					NumberSequence.new(1 - 0.22 * pulse * ramp(t, CRACK + index * 0.16, CRACK + 0.3 + index * 0.16))
			end
			local dim = 1 - ramp(t, FALL + 0.4, FALL + 1.5)
			local flicker = 0.86 + 0.1 * math.sin(t * 11) * math.sin(t * 4.3)
			if t > 60.6 then
				flicker *= if math.sin(t * 31) > -0.2 then 1 else 0.25
			end
			flicker *= 1 - ramp(t, 61.75, 61.95)
			flameLight.Brightness = 1.5 * flicker
			flame.Color = Color3.fromRGB(40, 20, 8):Lerp(Color3.fromRGB(255, 112, 30), flicker)
			local drop = math.max(0, t - FALL - 0.3)
			local lanternRoot = CFrame.new(lanternAt - Vector3.new(0, 30 * drop * drop, 0))
				* CFrame.Angles(drop * 1.4, 0.5, drop)
			for _, item in lantern do
				push(item.part, lanternRoot * item.frame)
			end
			moon.Brightness = (2.2 + 3.4 * (1 - ramp(t, CRACK, CRACK + 0.3))) * dim
			moonRay.Transparency = NumberSequence.new(1 - (0.14 + 0.16 * (1 - ramp(t, CRACK, CRACK + 0.3))) * dim)
			smoke.Rate = if t > CRACK and t < FALL + 1.2 then (if lite then 14 else 34) else 0

			-- L'œil : il s'ouvre d'un coup, la pupille se ferme sur la lumière, il cherche, puis il VOUS regarde.
			local awake = ramp(t, OPEN, OPEN + 0.55)
			local blink = ramp(t, 72.55, 72.67) - ramp(t, 72.72, 72.95)
			local shut = ramp(t, SHUT, SHUT + 0.3)
			local open = math.rad(41) * awake * (1 - math.max(blink, shut)) + math.rad(1.5) * math.sin(t * 1.3) * awake
			local yaw = 0.34 * (ramp(t, 69.7, 69.95) - 2 * ramp(t, 70.7, 70.95) + ramp(t, 71.75, 71.95))
			local pitch = 0.1 * (ramp(t, 69.7, 69.95) - ramp(t, 70.7, 70.95))
			local width = 7.5
				- 5.2 * ramp(t, OPEN + 0.2, OPEN + 0.75)
				- 1.1 * ramp(t, 73.1, 73.5)
				+ 0.22 * math.sin(t * 5)
			if t > FALL then
				local turn = socket * CFrame.Angles(pitch, yaw, 0)
				for _, item in gaze do
					push(item.part, turn * item.frame)
				end
				pupilMesh.Scale = Vector3.new(width / 4, 1, 1)
				rimMesh.Scale = Vector3.new((width + 0.3) / 4.5, 1, 1)
				local upper, lower = socket * CFrame.Angles(open, 0, 0), socket * CFrame.Angles(-open * 0.86, 0, 0)
				for _, lid in lids do
					push(lid.part, (if lid.side == 1 then upper else lower) * lid.frame)
				end
			end
			key.Brightness = 0.3 * ramp(t, 67.4, 68.4) + 1.25 * awake
			cold.Brightness = 0.45 * ramp(t, 67.2, 68.4) + 0.95 * awake
			inner.Brightness = 0.55 * awake * (1 - shut)

			Workspace:BulkMoveTo(moved, frames, Enum.BulkMoveMode.FireCFrameChanged)

			if id == "calm" then
				return {
					frame = FilmKit.travel(
						u,
						o + Vector3.new(14, 2.4, 33),
						o + Vector3.new(6, 5, 25),
						o + Vector3.new(1, 2.6, 0),
						o + Vector3.new(1, 0.6, 0)
					),
					fov = 50,
					sun = 0,
				}
			elseif id == "crack" then
				return {
					frame = FilmKit.travel(
						u,
						o + Vector3.new(4, 9, 31),
						o + Vector3.new(0, 31, 17),
						o + Vector3.new(0, 0, 0),
						o + Vector3.new(0, -8, 0)
					),
					fov = 58,
					sun = 0.75 - 0.7 * ramp(t, FALL, FALL + 1.2),
				}
			end
			-- À la verticale du trou : la caméra descend vers l'œil.
			local down = ramp(t, 66.9, 77.4)
			local eye = o + Vector3.new(0, 26 - 24 * down, 0)
			return {
				frame = CFrame.lookAt(eye, o + Vector3.new(0, -DEPTH, 0), Vector3.zAxis),
				fov = 60 - 14 * down,
				sun = 0.05 + 0.4 * awake,
			}
		end,
	}
end

return FilmEye
