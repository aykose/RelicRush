-- À coller dans la barre de commande de Studio (mode édition) : construit le tapis roulant en ANNEAU au centre de la plaza (remplace l'ancien tapis droit s'il existe).
-- Les valeurs (centre, rayon, angle de départ, arc, hauteur) viennent de Settings.Conveyor.ring : la formule de position des reliques (ConveyorPath) lit les mêmes. L'anneau est fait de
-- petits segments droits (un tous les 5 degrés) avec deux rails dorés ; ConveyorStart / ConveyorEnd marquent le départ et l'arrivée (repères invisibles), deux balises lumineuses se voient
-- de loin. Le décor vit dans la place (Ctrl+S après l'exécution), pas dans git : ce fichier le rend reproductible.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ring = require(ReplicatedStorage.Shared.Config.Settings:Clone()).Conveyor.ring

local BELT_WIDTH = 16 -- largeur du tapis en studs (11 au début ; 16 le 2026-11-13, « grossis le tapis ») ; le tapis est reconstruit si cette largeur change
local old = workspace:FindFirstChild("Conveyor")
if old ~= nil then
	if old:GetAttribute("Ring") == true and old:GetAttribute("BeltWidth") == BELT_WIDTH then
		return "Workspace.Conveyor (anneau, largeur " .. BELT_WIDTH .. ") existe déjà, rien modifié"
	end
	old:Destroy()
end

local model = Instance.new("Model")
model.Name = "Conveyor"
model:SetAttribute("Ring", true)
model:SetAttribute("BeltWidth", BELT_WIDTH)

local function part(name, size, cframe, props)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cframe
	p.Anchored = true
	for k, v in props or {} do
		p[k] = v
	end
	p.Parent = model
	return p
end

local center = Vector3.new(ring.centerX, 0, ring.centerZ)
local function pointAt(angleDeg, radius)
	local a = math.rad(angleDeg)
	return center + Vector3.new(radius * math.cos(a), 0, radius * math.sin(a))
end

local STEP = 5 -- degrés par segment
local segments = math.ceil(ring.arcDegrees / STEP)
local beltProps = { Color = Color3.fromRGB(45, 45, 52), Material = Enum.Material.Metal }
local railProps = { Color = Color3.fromRGB(200, 160, 60), Material = Enum.Material.Metal }
for i = 0, segments - 1 do
	local a0 = ring.startAngleDeg + i * STEP
	local a1 = math.min(ring.startAngleDeg + (i + 1) * STEP, ring.startAngleDeg + ring.arcDegrees)
	local mid = (a0 + a1) / 2
	local p0, p1 = pointAt(a0, ring.radius), pointAt(a1, ring.radius)
	local chord = (p1 - p0).Magnitude + 0.4 -- léger recouvrement : pas de fente entre deux segments
	local position = pointAt(mid, ring.radius)
	local tangent = (p1 - p0).Unit
	local facing = CFrame.lookAt(position, position + tangent)
	part("Belt", Vector3.new(BELT_WIDTH, 1, chord), facing * CFrame.new(0, 0.5, 0), beltProps)
	for _, side in { -1, 1 } do
		-- Rail intérieur (side = -1) ou extérieur (side = 1) : décalé sur la normale du cercle.
		local normal = (pointAt(mid, ring.radius + side * (BELT_WIDTH / 2 + 0.5)) - position)
		part("Rail", Vector3.new(1, 2, chord), CFrame.lookAt(position + normal, position + normal + tangent) * CFrame.new(0, 1, 0), railProps)
	end
end

-- Repères invisibles : départ et arrivée du centre des reliques (hauteur Settings.Conveyor.ring.height).
local marker = { Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false }
local startPoint = pointAt(ring.startAngleDeg, ring.radius)
local endPoint = pointAt(ring.startAngleDeg + ring.arcDegrees, ring.radius)
part("ConveyorStart", Vector3.new(4, 0.2, 1), CFrame.new(startPoint + Vector3.new(0, ring.height, 0)), marker)
part("ConveyorEnd", Vector3.new(4, 0.2, 1), CFrame.new(endPoint + Vector3.new(0, ring.height, 0)), marker)

-- Balises lumineuses au départ et à l'arrivée, visibles depuis tous les musées pour trouver le tapis.
for _, info in { { "BeaconStart", startPoint }, { "BeaconEnd", endPoint } } do
	part(info[1], Vector3.new(3, 90, 3), CFrame.new(info[2] + Vector3.new(0, 45, 0)), {
		Color = Color3.fromRGB(255, 215, 90),
		Material = Enum.Material.Neon,
		Transparency = 0.6,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})
end

model.PrimaryPart = model:FindFirstChild("ConveyorStart") :: BasePart
model.Parent = workspace
return "Workspace.Conveyor (anneau) créé : " .. #model:GetChildren() .. " parts"
