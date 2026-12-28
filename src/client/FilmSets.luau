--!strict

-- Décors du film de minuit (NewYearFilm) : la Galerie, l'Égypte à l'aube, l'Échange, la Porte, le Tourbillon. Le leak est dans FilmEye.
-- Chaque décor rend un FilmKit.FilmSet : `view` anime le décor et donne la caméra, à partir du temps seulement (aucun état).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FilmKit = require(script.Parent.FilmKit)
local FilmRules = require(ReplicatedStorage.Shared.FilmRules)

local FilmSets = {}

local ramp = FilmRules.ramp
local GOLD, BRASS = FilmKit.GOLD, FilmKit.BRASS
local STONE = Color3.fromRGB(30, 24, 30)
local WARM = Color3.fromRGB(255, 214, 150)
local COLD = Color3.fromRGB(150, 176, 235)

local STUDIO: FilmKit.Look = {
	-- La lumière générale arrive de derrière la caméra, à droite et en hauteur : elle traverse le studio noir et modèle les formes.
	ClockTime = 9,
	GeographicLatitude = 70,
	Brightness = 0.9,
	Ambient = Color3.fromRGB(30, 26, 38),
	OutdoorAmbient = Color3.fromRGB(30, 26, 38),
	EnvironmentDiffuseScale = 0,
	EnvironmentSpecularScale = 0.2,
	ExposureCompensation = 0,
}

FilmSets.Relics = {
	"art_david",
	"art_thinker",
	"art_venus_milo",
	"art_discobolus",
	"art_samothrace",
	"art_starry_night",
	"art_mona_lisa",
	"art_liberty",
	"art_great_wave",
	"art_pieta",
	"egypt_anubis_statue",
	"egypt_mask_tut",
	"egypt_sarcophagus",
	"egypt_eye_ra",
	"egypt_scarab",
	"egypt_nefertiti",
	"egypt_pschent",
}

-- LA GALERIE ----------------------------------------------------------------------------------------------------------------------
-- Allée noire et or ; le sol poli reflète tout (chaque relique a son double à l'envers sous un sol à demi transparent).
function FilmSets.gallery(lite: boolean): FilmKit.FilmSet
	local folder = FilmKit.folder("FilmGallery")
	local o = Vector3.new(0, 3000, 0)
	FilmKit.blackBox(folder, CFrame.new(o), 260)
	FilmKit.part(folder, {
		Name = "Floor",
		Size = Vector3.new(110, 0.4, 300),
		Position = o + Vector3.new(0, -0.2, -70),
		Color = Color3.fromRGB(9, 6, 10),
		Transparency = 0.22,
	})
	FilmKit.part(folder, {
		Name = "Carpet",
		Size = Vector3.new(11, 0.1, 300),
		Position = o + Vector3.new(0, 0.05, -70),
		Color = Color3.fromRGB(120, 14, 28),
		Material = Enum.Material.Fabric,
	})
	for _, x in { -5.7, 5.7 } do
		FilmKit.part(folder, {
			Size = Vector3.new(0.4, 0.16, 300),
			Position = o + Vector3.new(x, 0.08, -70),
			Color = GOLD,
			Material = Enum.Material.Metal,
		})
	end
	local ids = {
		{ "art_david", "art_starry_night" },
		{ "art_mona_lisa", "art_venus_milo" },
		{ "art_thinker", "art_great_wave" },
		{ "art_liberty", "art_discobolus" },
		{ "art_samothrace", "art_pieta" },
	}
	local lights: { { at: number, light: SpotLight, beam: Beam, glow: PointLight } } = {}
	for row, pair in ids do
		for side, id in pair do
			local x = if side == 1 then -17 else 17
			local base = o + Vector3.new(x, 0, -(row - 1) * 27)
			local facing = CFrame.lookAt(base, base + Vector3.new(-x, 0, 16))
			for step, tier in { { 11, 1.2, 0.6 }, { 9.4, 3.6, 3 }, { 10.4, 0.8, 5.2 } } do
				for _, mirror in { 1, -1 } do
					FilmKit.part(folder, {
						Size = Vector3.new(tier[1], tier[2], tier[1]),
						CFrame = facing * CFrame.new(0, tier[3] * mirror, 0),
						Color = if step == 2 then STONE else BRASS,
						Material = if step == 2 then Enum.Material.Marble else Enum.Material.Metal,
					})
				end
			end
			FilmKit.relic(folder, id, facing * CFrame.new(0, 5.6, 0), 15, not lite)
			-- Le reflet : la même relique, tournée tête en bas.
			FilmKit.relic(folder, id, facing * CFrame.new(0, -5.6, 0) * CFrame.Angles(0, 0, math.pi), 15)
			local light = FilmKit.spot(
				folder,
				base + Vector3.new(-x * 0.55, 42, 14),
				base + Vector3.new(0, 11, 0),
				34,
				0,
				WARM,
				not lite
			)
			local beam =
				FilmKit.ray(folder, base + Vector3.new(-x * 0.4, 48, 9), base + Vector3.new(0, 4, 0), 5, 26, WARM, 1)
			local glow = FilmKit.lamp(folder, base + Vector3.new(x * 0.55, 16, -12), 34, 0, COLD)
			table.insert(
				lights,
				{ at = 9.08 + (row - 1) * 1.0 + (side - 1) * 0.3, light = light, beam = beam, glow = glow }
			)
		end
	end
	for row = 0, 6 do
		for _, x in { -34, 34 } do
			local at = CFrame.new(o + Vector3.new(x, 0, 14 - row * 27))
			FilmKit.column(folder, at * CFrame.new(0, 32, 0), 64, 6, { Color = STONE, Material = Enum.Material.Marble })
			for _, y in { 1.4, 3.4, 50 } do
				FilmKit.column(folder, at * CFrame.new(0, y, 0), 1, 8.4 - y * 0.02, {
					Color = BRASS,
					Material = Enum.Material.Metal,
				})
			end
		end
	end
	-- Au bout : un grand soleil d'or à contre-jour.
	local sun = o + Vector3.new(0, 26, -168)
	FilmKit.halo(folder, sun + Vector3.new(0, 0, -2), 150, Color3.fromRGB(255, 150, 60), 0.55)
	FilmKit.halo(folder, sun, 70, WARM, 0.2)
	for index = 1, 24 do
		local angle = index / 24 * math.pi * 2
		FilmKit.part(folder, {
			Size = Vector3.new(1.1, if index % 2 == 0 then 20 else 12, 1),
			CFrame = CFrame.new(sun) * CFrame.Angles(0, 0, angle) * CFrame.new(0, 26, 0),
			Color = Color3.fromRGB(255, 150, 60),
			Material = Enum.Material.Neon,
		})
	end
	FilmKit.dust(
		folder,
		CFrame.new(o + Vector3.new(0, 14, -50)),
		Vector3.new(60, 28, 140),
		if lite then 25 else 70,
		GOLD,
		1
	)

	return {
		folder = folder,
		look = STUDIO,
		view = function(id, u, t)
			for _, item in lights do
				local on = ramp(t, item.at, item.at + 0.18)
				local kick = 1 + 1.6 * math.exp(-math.max(0, t - item.at) * 5) -- le projecteur claque puis se pose
				item.light.Brightness = 2.3 * on * kick
				item.glow.Brightness = 0.9 * on
				item.beam.Transparency = NumberSequence.new(1 - 0.14 * on * math.min(kick, 1.8))
			end
			if id == "alley" then
				return {
					frame = FilmKit.travel(
						u,
						o + Vector3.new(-2, 2.6, 46),
						o + Vector3.new(1.5, 6, -4),
						o + Vector3.new(0, 11, -40),
						o + Vector3.new(0, 14, -100)
					),
					fov = 58 - 6 * u,
					sun = 0.35 * ramp(t, 9.4, 14),
				}
			elseif id == "statue" then
				local center = o + Vector3.new(-17, 14.5, -54)
				local angle = math.rad(-8 + 42 * u)
				local eye = center + Vector3.new(math.sin(angle) * 15, -5 + 3 * u, math.cos(angle) * 15)
				return {
					frame = CFrame.lookAt(eye, center + Vector3.new(0, -0.5, 0)),
					fov = 56,
					focus = 14,
					blur = 0.45,
					sun = 0.35,
				}
			elseif id == "painting" then
				return {
					frame = FilmKit.travel(
						u,
						o + Vector3.new(3, 9, 15),
						o + Vector3.new(9.5, 13, 7),
						o + Vector3.new(17, 13, 0),
						o + Vector3.new(17, 13.4, 0)
					),
					fov = 60 - 5 * u,
					focus = 15,
					blur = 0.45,
					sun = 0.35,
				}
			end
			return {
				frame = FilmKit.travel(
					u,
					o + Vector3.new(0, 3, -96),
					o + Vector3.new(0, 44, 62),
					o + Vector3.new(0, 14, -160),
					o + Vector3.new(0, 4, -70)
				),
				fov = 62,
				sun = 0.45,
			}
		end,
	}
end

-- L'ÉGYPTE À L'AUBE ---------------------------------------------------------------------------------------------------------------
-- La caméra regarde vers l'est : le soleil se lève derrière la pyramide et le masque.
function FilmSets.egypt(lite: boolean): FilmKit.FilmSet
	local folder = FilmKit.folder("FilmEgypt")
	-- L'axe du plateau (-Z) vise le soleil levant, à quelques degrés près : il déborde du masque.
	local o = CFrame.lookAt(Vector3.new(3000, 3000, 0), Vector3.new(3000, 3000, 0) + Vector3.new(0.906, 0, -0.32))
	local SAND = Color3.fromRGB(216, 160, 92)
	FilmKit.part(folder, {
		Size = Vector3.new(2000, 4, 2000),
		CFrame = o * CFrame.new(0, -2, -500),
		Color = SAND,
		Material = Enum.Material.Sand,
	})
	local random = Random.new(27)
	for _ = 1, if lite then 14 else 30 do
		local width = random:NextNumber(60, 170)
		local dune = FilmKit.part(folder, {
			Size = Vector3.new(width, random:NextNumber(8, 22), width * 0.55),
			CFrame = o * CFrame.new(
				(if random:NextNumber() < 0.5 then -1 else 1) * random:NextNumber(85, 330),
				0,
				random:NextNumber(-520, 40)
			) * CFrame.Angles(0, random:NextNumber(-0.6, 0.6), 0),
			Color = SAND,
			Material = Enum.Material.Sand,
		})
		local round = Instance.new("SpecialMesh")
		round.MeshType = Enum.MeshType.Sphere
		round.Parent = dune
	end
	local function pyramid(at: CFrame, half: number, height: number)
		for index = 0, 3 do
			local corner = Instance.new("CornerWedgePart")
			corner.Anchored = true
			corner.CanCollide = false
			corner.CanQuery = false
			corner.CanTouch = false
			corner.Color = Color3.fromRGB(196, 142, 84)
			corner.Material = Enum.Material.Sandstone
			corner.Size = Vector3.new(half, height, half)
			corner.CFrame = at * CFrame.Angles(0, index * math.pi / 2, 0) * CFrame.new(-half / 2, height / 2, half / 2)
			corner.Parent = folder
		end
		FilmKit.halo(folder, (at * CFrame.new(0, height, 0)).Position, half * 0.9, WARM, 0.35)
	end
	pyramid(o * CFrame.new(0, -2, -640), 230, 270)
	pyramid(o * CFrame.new(-430, -2, -720), 150, 170)
	pyramid(o * CFrame.new(400, -2, -660), 120, 140)

	for row = 0, 5 do
		for _, side in { -1, 1 } do
			local at = o * CFrame.new(side * 27, 0, -row * 40)
			FilmKit.relic(
				folder,
				"egypt_anubis_statue",
				at * CFrame.Angles(0, side * math.rad(-62) + math.pi, 0),
				30,
				true
			)
			-- Vasques de feu.
			local fire = o * CFrame.new(side * 15, 0, -row * 40 - 20)
			FilmKit.column(
				folder,
				fire * CFrame.new(0, 2.5, 0),
				5,
				1.6,
				{ Color = BRASS, Material = Enum.Material.Metal }
			)
			FilmKit.column(
				folder,
				fire * CFrame.new(0, 5.3, 0),
				1,
				4.4,
				{ Color = BRASS, Material = Enum.Material.Metal }
			)
			local flame =
				FilmKit.part(folder, { Size = Vector3.one, CFrame = fire * CFrame.new(0, 6, 0), Transparency = 1 })
			local burn = Instance.new("ParticleEmitter")
			burn.Texture = FilmKit.GLOW
			burn.Rate = 22
			burn.Lifetime = NumberRange.new(0.5, 0.9)
			burn.Speed = NumberRange.new(5, 8)
			burn.Size = NumberSequence.new(3.4, 0.3)
			burn.Color = ColorSequence.new(Color3.fromRGB(255, 190, 80), Color3.fromRGB(255, 70, 20))
			burn.LightEmission = 1
			burn.LightInfluence = 0
			burn.Transparency = NumberSequence.new(0.6, 1)
			burn.Parent = flame
			if not lite or row < 3 then
				local light = Instance.new("PointLight")
				light.Range = 30
				light.Brightness = 1.4
				light.Color = Color3.fromRGB(255, 150, 60)
				light.Parent = flame
			end
		end
	end
	local statue = o * CFrame.new(0, 0, -262)
	FilmKit.relic(folder, "egypt_eye_ra", o * CFrame.new(150, 3, -60) * CFrame.Angles(0, math.pi, 0), 30, true)
	FilmKit.relic(folder, "egypt_mask_tut", statue * CFrame.new(0, -9, 0) * CFrame.Angles(0, math.pi, 0), 104, true)
	local faceLights = {}
	for _, x in { -34, 34 } do
		table.insert(
			faceLights,
			FilmKit.lamp(folder, (statue * CFrame.new(x, 26, 62)).Position, 60, 0, Color3.fromRGB(255, 176, 90))
		)
		table.insert(faceLights, FilmKit.lamp(folder, (statue * CFrame.new(x * 0.6, 62, 62)).Position, 60, 0, WARM))
	end
	local crown = FilmKit.halo(folder, (statue * CFrame.new(0, 60, -40)).Position, 260, Color3.fromRGB(255, 170, 70), 1)
	FilmKit.dust(folder, o * CFrame.new(0, 12, -90), Vector3.new(90, 24, 260), if lite then 25 else 80, WARM, 1.4)

	return {
		folder = folder,
		look = {
			ClockTime = 6.6,
			GeographicLatitude = 0,
			Brightness = 2.4,
			Ambient = Color3.fromRGB(92, 66, 80),
			OutdoorAmbient = Color3.fromRGB(126, 92, 98),
			EnvironmentDiffuseScale = 0.5,
			EnvironmentSpecularScale = 0.6,
			ExposureCompensation = -0.25,
		},
		air = {
			Density = 0.33,
			Offset = 0.1,
			Haze = 2.2,
			Glare = 1.6,
			Color = Color3.fromRGB(255, 190, 130),
			Decay = Color3.fromRGB(186, 78, 56),
		},
		view = function(id, u, t)
			local rise = ramp(t, 34.3, 34.5)
			for _, light in faceLights do
				light.Brightness = 0.6 + 1.5 * rise
			end
			crown.ImageTransparency = 1 - 0.4 * rise
			local function at(x: number, y: number, z: number): Vector3
				return (o * CFrame.new(x, y, z)).Position
			end
			if id == "alley" then
				return {
					frame = FilmKit.travel(u, at(-5, 2.2, 44), at(3, 7, -30), at(0, 20, -120), at(0, 44, -262)),
					fov = 60,
				}
			elseif id == "statue" then
				local angle = math.rad(-24 + 34 * u)
				local center = at(150, 18, -60)
				local offset = o:VectorToWorldSpace(Vector3.new(math.sin(angle) * 32, -8 + 6 * u, math.cos(angle) * 32))
				return { frame = CFrame.lookAt(center + offset, center), fov = 50, focus = 32, blur = 0.4 }
			end
			return {
				frame = FilmKit.travel(u, at(-26, 5, -146), at(16, 62, -122), at(0, 40, -262), at(0, 58, -262)),
				fov = 60 - 2 * u,
			}
		end,
	}
end

-- L'ÉCHANGE -----------------------------------------------------------------------------------------------------------------------
-- Deux reliques se croisent et changent de camp.
function FilmSets.trade(lite: boolean): FilmKit.FilmSet
	local folder = FilmKit.folder("FilmTrade")
	local o = Vector3.new(-3000, 3000, 0)
	FilmKit.blackBox(folder, CFrame.new(o), 200)
	local function flyer(id: string, height: number, color: Color3): MeshPart?
		local relic = FilmKit.relic(folder, id, CFrame.new(o), height)
		if relic ~= nil then
			local light = Instance.new("PointLight")
			light.Range = 24
			light.Brightness = 0.7
			light.Color = color
			light.Parent = relic
			for _, y in { -0.3, 0, 0.3 } do
				local top, bottom = Instance.new("Attachment"), Instance.new("Attachment")
				top.Position = Vector3.new(0, height * y + 0.5, 0)
				bottom.Position = Vector3.new(0, height * y - 0.5, 0)
				top.Parent = relic
				bottom.Parent = relic
				local trail = Instance.new("Trail")
				trail.Attachment0 = top
				trail.Attachment1 = bottom
				trail.Lifetime = 0.8
				trail.FaceCamera = true
				trail.LightEmission = 1
				trail.LightInfluence = 0
				trail.Color = ColorSequence.new(color)
				trail.Transparency = NumberSequence.new(0.35, 1)
				trail.WidthScale = NumberSequence.new(1, 0)
				trail.Parent = relic
			end
		end
		return relic
	end
	local first = flyer("egypt_nefertiti", 17, COLD)
	local second = flyer("art_mona_lisa", 17, GOLD)
	FilmKit.halo(folder, o + Vector3.new(-26, 4, -30), 80, COLD, 0.72)
	FilmKit.halo(folder, o + Vector3.new(26, 4, -30), 80, Color3.fromRGB(255, 150, 60), 0.72)
	for _, x in { -20, 20 } do
		FilmKit.spot(folder, o + Vector3.new(x * 0.6, 30, 34), o + Vector3.new(x, 0, 0), 50, 5, WARM, not lite)
		FilmKit.lamp(
			folder,
			o + Vector3.new(x * 1.5, 6, -16),
			40,
			1.5,
			if x < 0 then COLD else Color3.fromRGB(255, 140, 50)
		)
	end
	FilmKit.dust(folder, CFrame.new(o), Vector3.new(90, 50, 50), if lite then 30 else 90, GOLD, 1)
	return {
		folder = folder,
		look = STUDIO,
		view = function(_, u, t)
			local swap = ramp(t, 38.7, 40.1) -- le croisement tombe sur le temps fort de 39,4 s
			local angle = swap * math.pi
			for index, relic in { first, second } :: { any } do
				if relic ~= nil then
					local side = if index == 1 then -1 else 1
					local x, z = math.cos(angle) * 39 * side, math.sin(angle) * 17 * side
					local spin = math.pi + side * 0.35 + swap * math.pi * 2 + math.sin(t * 0.8 + index) * 0.12
					relic.CFrame = CFrame.new(o + Vector3.new(x, math.sin(t * 1.1 + index) * 0.8, z))
						* CFrame.Angles(0, spin, 0)
				end
			end
			return {
				frame = FilmKit.travel(u, o + Vector3.new(-6, -3, 64), o + Vector3.new(6, 3, 58), o, o),
				fov = 54,
				sun = 1.5,
			}
		end,
	}
end

-- LA PORTE ------------------------------------------------------------------------------------------------------------------------
-- Une porte colossale : trois anneaux d'or se débloquent sur les temps forts, puis elle s'ouvre sur la lumière.
function FilmSets.door(lite: boolean): FilmKit.FilmSet
	local folder = FilmKit.folder("FilmDoor")
	local o = Vector3.new(0, 3000, 3000)
	FilmKit.blackBox(folder, CFrame.new(o), 300)
	FilmKit.part(folder, {
		Size = Vector3.new(240, 2, 260),
		Position = o + Vector3.new(0, -1, 80),
		Color = Color3.fromRGB(26, 22, 26),
		Material = Enum.Material.Slate,
	})
	local light = FilmKit.part(folder, {
		Size = Vector3.new(90, 118, 1),
		Position = o + Vector3.new(0, 58, -14),
		Color = Color3.fromRGB(255, 196, 110),
		Material = Enum.Material.Neon,
	})
	-- L'équipe qui attend derrière la porte : des silhouettes, et leur drapeau (annonce des Clubs).
	-- Néon noir : aucune lumière ne les éclaire, elles restent en ombres chinoises.
	local BLACK, STAND = Color3.new(0, 0, 0), 35
	local function shadow(size: Vector3, frame: CFrame, color: Color3?): Part
		return FilmKit.part(folder, {
			Size = size,
			CFrame = CFrame.new(o + Vector3.new(0, 0, -11)) * frame,
			Color = color or BLACK,
			Material = Enum.Material.Neon,
		})
	end
	local function body(x: number, scale: number, raised: boolean)
		local function limb(width: number, height: number, dx: number, dy: number, tilt: number)
			shadow(
				Vector3.new(width, height, 0.5) * scale,
				CFrame.new(x + dx * scale, STAND + dy * scale, 0) * CFrame.Angles(0, 0, tilt)
			)
		end
		limb(0.8, 2.1, -0.55, 1, -0.09)
		limb(0.8, 2.1, 0.55, 1, 0.09)
		limb(1.8, 2, 0, 3, 0)
		limb(0.65, 2, -1.42, 3, -0.2)
		limb(0.65, 2, 1.42, if raised then 4.5 else 3, if raised then -0.25 else 0.2)
		limb(0.5, 0.5, 0, 4.1, 0)
		limb(1.15, 1.15, 0, 4.8, 0)
	end
	body(0, 4, true)
	for _, side in { -1, 1 } do
		body(side * 16, 3.5, false)
		body(side * 30, 3.2, false)
	end
	shadow(Vector3.new(96, STAND, 1), CFrame.new(0, STAND / 2, 0))
	shadow(Vector3.new(0.7, 38, 0.7), CFrame.new(6.6, STAND + 28, 0))
	local flag = shadow(Vector3.new(13, 8, 0.4), CFrame.identity, Color3.fromRGB(110, 8, 14))
	local leaves: { { part: BasePart, base: CFrame, side: number } } = {}
	local random = Random.new(16)
	for _, side in { -1, 1 } do
		local function leaf(props: { [string]: any })
			local part = FilmKit.part(folder, props)
			part.CastShadow = true
			table.insert(leaves, { part = part, base = part.CFrame, side = side })
		end
		-- Grands blocs de pierre jointifs.
		for row = 0, 7 do
			for column = 0, 2 do
				leaf({
					Size = Vector3.new(15.7, 14.7, 8 + random:NextNumber(0, 1.4)),
					Position = o + Vector3.new(side * (8 + column * 16), 7.4 + row * 15, 0),
					Color = Color3.fromRGB(58, 50, 54):Lerp(Color3.fromRGB(34, 30, 38), random:NextNumber()),
					Material = Enum.Material.Slate,
				})
			end
		end
		-- Fond plein : aucune lumière ne passe entre les blocs.
		leaf({
			Size = Vector3.new(47.4, 121, 1),
			Position = o + Vector3.new(side * 24, 60, -5.5),
			Color = Color3.fromRGB(12, 10, 12),
		})
		leaf({
			Size = Vector3.new(1.2, 120, 10),
			Position = o + Vector3.new(side * 0.9, 60, 0),
			Color = BRASS,
			Material = Enum.Material.Metal,
		})
		-- Montants.
		for index, width in { 16, 10 } do
			FilmKit.part(folder, {
				Size = Vector3.new(width, 150, 16 + index * 6),
				Position = o + Vector3.new(side * (57 + (index - 1) * 15), 74, 0),
				Color = Color3.fromRGB(30, 26, 32),
				Material = Enum.Material.Basalt,
				CastShadow = true,
			})
		end
	end
	FilmKit.part(folder, {
		Size = Vector3.new(170, 34, 26),
		Position = o + Vector3.new(0, 137, 0),
		Color = Color3.fromRGB(30, 26, 32),
		Material = Enum.Material.Basalt,
	})
	-- Anneaux du sceau.
	type Ring = { part: Part, ring: number, angle: number, radius: number }
	local rings: { Ring } = {}
	for ring, def in { { 30, 40, 4.6 }, { 21, 30, 4 }, { 12, 20, 3.4 } } do
		local radius, count, height = def[1], def[2], def[3]
		for index = 1, count do
			local tooth = index % 5 == 0
			table.insert(rings, {
				part = FilmKit.part(folder, {
					Size = Vector3.new(
						2 * math.pi * radius / count * 1.03,
						if tooth then height * 1.5 else height,
						if tooth then 4 else 2.6
					),
					Color = if tooth then GOLD else BRASS,
					Material = Enum.Material.Metal,
				}),
				ring = ring,
				angle = index / count * math.pi * 2,
				radius = radius,
			})
		end
	end
	local heart = FilmKit.part(folder, {
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(3, 13, 13),
		CFrame = CFrame.new(o + Vector3.new(0, 60, 6.5)) * CFrame.Angles(0, math.pi / 2, 0),
		Color = GOLD,
		Material = Enum.Material.Neon,
	})
	local halo = FilmKit.halo(folder, o + Vector3.new(0, 60, 9), 90, GOLD, 1)
	FilmKit.spot(folder, o + Vector3.new(-30, 84, 56), o + Vector3.new(0, 60, 0), 75, 1.5, WARM, not lite)
	FilmKit.spot(folder, o + Vector3.new(34, 30, 54), o + Vector3.new(0, 56, 0), 80, 0.8, COLD)
	FilmKit.lamp(folder, o + Vector3.new(0, 14, 34), 60, 0.4, COLD)
	local burst = FilmKit.lamp(folder, o + Vector3.new(0, 50, 22), 60, 0, WARM)
	local shafts = {}
	for index = -3, 3 do
		table.insert(
			shafts,
			FilmKit.ray(
				folder,
				o + Vector3.new(index * 1.5, 56, -10),
				o + Vector3.new(index * 26, 40 - math.abs(index) * 7, 150),
				14,
				60,
				WARM,
				1
			)
		)
	end
	local dust = FilmKit.dust(
		folder,
		CFrame.new(o + Vector3.new(0, 30, 50)),
		Vector3.new(110, 60, 60),
		if lite then 30 else 80,
		GOLD,
		1.2
	)
	dust.Speed = NumberRange.new(1, 4)

	return {
		folder = folder,
		look = STUDIO,
		view = function(_, u, t)
			flag.CFrame = CFrame.new(o + Vector3.new(6.9, STAND + 42.5, -11))
				* CFrame.Angles(0, 0.16 * math.sin(t * 3.4), 0.05 * math.sin(t * 2.6))
				* CFrame.new(6.5, 0, 0)
			local open = math.max(0, t - 47.2) ^ 2 * 4.5 -- les battants s'écartent de plus en plus vite
			for _, item in leaves do
				item.part.CFrame = item.base + Vector3.new(item.side * open, 0, 0)
			end
			local unlock = { ramp(t, 41.9, 44.2), ramp(t, 44.4, 46.8), ramp(t, 46.95, 47.4) }
			local split = open
			for _, item in rings do
				local turn = (1 - unlock[item.ring]) * math.rad(150) * (if item.ring % 2 == 0 then -1 else 1)
				local angle = item.angle + turn
				local side = if math.sin(angle) > 0 then -1 else 1
				item.part.CFrame = CFrame.new(o + Vector3.new(side * split, 60, 6))
					* CFrame.Angles(0, 0, angle)
					* CFrame.new(0, item.radius, 0)
				item.part.Color = BRASS:Lerp(Color3.fromRGB(255, 214, 110), unlock[item.ring])
			end
			local glow = (unlock[1] + unlock[2] + unlock[3]) / 3
			heart.Color = Color3.fromRGB(60, 34, 12):Lerp(Color3.fromRGB(255, 112, 30), glow)
			heart.Transparency = ramp(t, 47.2, 47.7)
			halo.ImageTransparency = 1 - 0.28 * glow
			light.Color = Color3.fromRGB(30, 18, 6):Lerp(Color3.fromRGB(255, 196, 110), ramp(t, 46.9, 47.6))
			burst.Brightness = 5 * ramp(t, 47.4, 49.8)
			local shine = ramp(t, 47.4, 49.6)
			for _, shaft in shafts do
				shaft.Transparency = NumberSequence.new(1 - 0.35 * shine)
			end
			return {
				frame = FilmKit.travel(
					u,
					o + Vector3.new(-22, 5, 128),
					o + Vector3.new(0, 34, 84),
					o + Vector3.new(0, 52, 0),
					o + Vector3.new(0, 58, 0)
				),
				fov = 62 - 8 * u,
				sun = 0.35 + 0.9 * ramp(t, 41.9, 44.4),
			}
		end,
	}
end

-- LE TOURBILLON -------------------------------------------------------------------------------------------------------------------
-- Toutes les reliques tournent autour de la lumière, derrière le titre.
function FilmSets.vortex(lite: boolean): FilmKit.FilmSet
	local folder = FilmKit.folder("FilmVortex")
	local o = Vector3.new(0, 3000, -3000)
	FilmKit.blackBox(folder, CFrame.new(o), 260)
	local flyers: { { relic: MeshPart, angle: number, radius: number, height: number } } = {}
	local count = if lite then 16 else 27
	for index = 1, count do
		local id = FilmSets.Relics[(index - 1) % #FilmSets.Relics + 1]
		local relic = FilmKit.relic(folder, id, CFrame.new(o), 11)
		if relic ~= nil then
			local ring = index % 3
			table.insert(flyers, {
				relic = relic,
				angle = index / count * math.pi * 2,
				radius = 50 + ring * 11,
				height = (ring - 1) * 21,
			})
		end
	end
	FilmKit.halo(folder, o, 210, Color3.fromRGB(255, 130, 45), 0.62)
	FilmKit.halo(folder, o, 90, WARM, 0.5)
	for _, position in { Vector3.zero, Vector3.new(0, 20, 0), Vector3.new(0, -20, 0) } do
		FilmKit.lamp(folder, o + position, 60, 1.6, WARM)
	end
	for index = 0, 5 do
		local angle = index / 6 * math.pi * 2
		FilmKit.lamp(
			folder,
			o + Vector3.new(math.cos(angle) * 78, 12, math.sin(angle) * 78),
			60,
			0.9,
			if index % 2 == 0 then COLD else WARM
		)
	end
	FilmKit.dust(folder, CFrame.new(o), Vector3.new(130, 70, 130), if lite then 60 else 200, GOLD, 1.6)
	return {
		folder = folder,
		look = STUDIO,
		view = function(_, u, t)
			local age = t - 50.13
			for index, item in flyers do
				local spread = 0.25 + 0.75 * (1 - math.exp(-age * 2.4)) -- elles jaillissent du centre
				local angle = item.angle + age * 0.42
				item.relic.CFrame = CFrame.new(
					o
						+ Vector3.new(
							math.cos(angle) * item.radius * spread,
							item.height * spread + math.sin(age + index) * 1.5,
							math.sin(angle) * item.radius * spread
						)
				) * CFrame.Angles(0, math.pi - 0.55 * math.cos(angle), 0.06 * math.sin(age + index))
			end
			return {
				frame = FilmKit.travel(u, o + Vector3.new(0, 6, 104), o + Vector3.new(0, 14, 128), o, o),
				fov = 60,
				sun = 1.7,
			}
		end,
	}
end

return FilmSets
