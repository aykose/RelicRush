-- À coller dans la barre de commande de Studio (mode édition) : construit le Portail des Fouilles (la « faille ») dans la plaza, à l'ouest du tapis. Deux piliers, un
-- linteau, un disque lumineux (la faille) et une invite (ProximityPrompt « RiftPrompt ») : le client (ExpeditionUI) y branche le panneau de départ en expédition. Décor
-- volontairement simple (formes), à remplacer par le vrai modèle pendant la passe esthétique. Idempotent.
-- (2026-11-05) : posée au centre de l'anneau et agrandie de x1,3 par ce script lui-même (Model:ScaleTo en fin de construction).

if workspace:FindFirstChild("Portal") then
	return "Workspace.Portal existe déjà, rien modifié"
end

local CENTER = Vector3.new(0, 0, 0) -- AU CENTRE de l'anneau du tapis (audit/demande 2026-11-05)
local SCALE = 1.3 -- la Faille est agrandie de x1,3 après construction

local model = Instance.new("Model")
model.Name = "Portal"

local function part(name, size, offset, color, material)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = CFrame.new(CENTER + offset)
	p.Anchored = true
	p.Color = color
	p.Material = material or Enum.Material.Sandstone
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = model
	return p
end

local stone = Color3.fromRGB(110, 92, 66)
local dark = Color3.fromRGB(60, 50, 38)

part("Base", Vector3.new(14, 1, 26), Vector3.new(0, 0.5, 0), dark)
part("PillarNorth", Vector3.new(4, 18, 4), Vector3.new(0, 10, -9), stone)
part("PillarSouth", Vector3.new(4, 18, 4), Vector3.new(0, 10, 9), stone)
part("Lintel", Vector3.new(4, 3, 22), Vector3.new(0, 20.5, 0), stone)

-- La faille : un disque vertical lumineux entre les piliers (cylindre couché, axe selon X).
local rift = part("Rift", Vector3.new(0.6, 14, 14), Vector3.new(0, 10, 0), Color3.fromRGB(150, 70, 230), Enum.Material.Neon)
rift.Shape = Enum.PartType.Cylinder
rift.CanCollide = false
rift.Transparency = 0.35

local light = Instance.new("PointLight")
light.Color = Color3.fromRGB(170, 90, 255)
light.Range = 40
light.Brightness = 2
light.Parent = rift

local prompt = Instance.new("ProximityPrompt")
prompt.Name = "RiftPrompt"
prompt.ActionText = "Faille"
prompt.ObjectText = ""
prompt.HoldDuration = 0.3
prompt.MaxActivationDistance = 14
prompt.RequiresLineOfSight = false
prompt.KeyboardKeyCode = Enum.KeyCode.E
prompt.Parent = rift

model.PrimaryPart = model:FindFirstChild("Base")
model.Parent = workspace
model:ScaleTo(model:GetScale() * SCALE) -- agrandi de x1,3 (attribut Scaled pour savoir qu'il l'est déjà)
model:SetAttribute("Scaled", true)
return "Portail construit en " .. tostring(CENTER)
