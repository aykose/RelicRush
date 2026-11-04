-- À coller dans la barre de commande de Studio (mode édition) pour reconstruire Workspace.Conveyor.
-- Le décor vit dans la place, pas dans git (Rojo ne gère que les scripts) : ce fichier le rend reproductible.
-- Le tapis fait 80 studs le long de l'axe Z ; ConveyorStart / ConveyorEnd sont lus par le serveur et le client.
-- NB (2026-11-05) : le tapis déjà posé dans la place a été agrandi de x1,3 avec Model:ScaleTo (attribut Scaled = true) ; ce script construit la taille de base : après l'avoir rejoué, refaire workspace.Conveyor:ScaleTo(1.3).

if workspace:FindFirstChild("Conveyor") then
	return "Workspace.Conveyor existe déjà, rien modifié"
end

local model = Instance.new("Model")
model.Name = "Conveyor"

local function part(name, size, position, props)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Position = position
	p.Anchored = true
	for k, v in props or {} do
		p[k] = v
	end
	p.Parent = model
	return p
end

-- Bande : 10 de large, 80 de long (axe Z), dessus à y = 1.
part("Belt", Vector3.new(10, 1, 80), Vector3.new(0, 0.5, 0), {
	Color = Color3.fromRGB(45, 45, 52),
	Material = Enum.Material.Metal,
})
for _, side in { -1, 1 } do
	part("Rail" .. (if side < 0 then "Left" else "Right"), Vector3.new(1, 2, 80), Vector3.new(side * 5.5, 1, 0), {
		Color = Color3.fromRGB(200, 160, 60),
		Material = Enum.Material.Metal,
	})
end

-- Repères invisibles : positions de départ et d'arrivée du centre des reliques.
local marker = { Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false }
part("ConveyorStart", Vector3.new(4, 0.2, 1), Vector3.new(0, 3, -40), marker)
part("ConveyorEnd", Vector3.new(4, 0.2, 1), Vector3.new(0, 3, 40), marker)

-- Balises lumineuses aux deux bouts, visibles depuis tous les musées pour trouver le tapis.
for _, z in { -40, 40 } do
	part("Beacon" .. (if z < 0 then "Start" else "End"), Vector3.new(3, 90, 3), Vector3.new(0, 45, z), {
		Color = Color3.fromRGB(255, 215, 90),
		Material = Enum.Material.Neon,
		Transparency = 0.6,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})
end

model.PrimaryPart = model:FindFirstChild("Belt") :: BasePart
model.Parent = workspace
return "Workspace.Conveyor créé : " .. #model:GetChildren() .. " parts"
