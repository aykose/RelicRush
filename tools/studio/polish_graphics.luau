-- Rendu de la PLACE (2026-12-23) : matières, reflets et lumières du hub et des Fouilles, d'après Config/Look. À lancer dans Studio en mode Edit
-- (barre de commande), puis sauvegarder la place. Réexécutable : il remet tout aux valeurs de Config/Look, sans rien empiler.
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Look = require(game:GetService("ReplicatedStorage").Shared.Config.Look:Clone())
local place = Look.place

-- 1. Éclairage général (le client l'applique aussi ; ici pour que l'éditeur montre la même chose)
Lighting.LightingStyle = Look.style
Lighting.PrioritizeLightingQuality = true
for property, value in Look.hub do Lighting[property] = value end
for property, image in Look.sky do Lighting.Sky[property] = image end
Lighting.Bloom.Intensity = Look.hubBloom
Lighting.Bloom.Threshold = Look.bloomThreshold
Lighting.WarmBloom.Enabled = false
for property, value in Look.hubGrade do Lighting.WarmTone[property] = value end

-- 2. Or et parquet du hub
local gold = 0
for _, root in { workspace.Rotunda, workspace.Museums, workspace.Conveyor, workspace.MenuHub, workspace.PitDecor } do
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") and d.Material == Enum.Material.Metal and d.Color.R > 0.55 and d.Color.B < 0.4 then
			d.Reflectance = place.goldReflectance
			gold += 1
		end
	end
	task.wait()
end
for _, d in workspace.Rotunda.Floor:GetDescendants() do
	if d:IsA("BasePart") and d.Material == Enum.Material.WoodPlanks then d.Reflectance = place.hubFloorReflectance end
end

-- 3. Projecteurs et rayons des fenêtres
local old = workspace.Rotunda:FindFirstChild("GoldenLight")
if old then old:Destroy() end
local folder = Instance.new("Model")
folder.Name = "GoldenLight"
local function anchor(name, cf)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Transparency = 1
	p.Size = Vector3.one
	p.CFrame = cf
	p.Parent = folder
	return p
end
local spots = place.hubSpots
for i = 0, spots.count - 1 do
	local a = math.rad(i * 360 / spots.count + 20)
	local dir = Vector3.new(math.cos(a), 0, math.sin(a))
	local p = anchor("Spot", CFrame.lookAt(dir * spots.radius + Vector3.yAxis * spots.height, dir * spots.aim))
	local s = Instance.new("SpotLight")
	s.Face = Enum.NormalId.Front
	s.Angle, s.Range, s.Brightness, s.Color, s.Shadows = spots.angle, spots.range, spots.brightness, spots.color, false
	s.Parent = p
end
local rays, windows = place.rays, 0
for _, w in workspace.Rotunda.Shell:GetDescendants() do
	if w:IsA("BasePart") and w.Material == Enum.Material.Neon and math.abs(w.Size.Y - 62) < 1 then
		windows += 1
		local p = anchor("Ray", CFrame.new(w.Position))
		local inward = (Vector3.new(0, w.Position.Y, 0) - w.Position).Unit
		-- Trois nappes emboîtées : le bord du rayon s'estompe au lieu d'être net.
		for i, width in { 7, 11, 15 } do
			local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
			a0.Position = inward * 2 + Vector3.yAxis * 12
			a1.Position = inward * rays.length + Vector3.yAxis * (12 - rays.drop)
			a0.Parent, a1.Parent = p, p
			local b = Instance.new("Beam")
			b.Attachment0, b.Attachment1 = a0, a1
			b.Width0, b.Width1 = width, width * 2.2
			b.FaceCamera = true
			b.LightEmission, b.LightInfluence = 1, 0
			b.Color = ColorSequence.new(rays.color)
			b.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, rays.transparency + 0.02), NumberSequenceKeypoint.new(0.4, rays.transparency + 0.04), NumberSequenceKeypoint.new(1, 1),
			})
			b.Parent = p
		end
	end
end
folder.Parent = workspace.Rotunda

-- 4. Salles de Fouille
local rooms, lights, braziers = Look.rooms, 0, 0
local function paint(part, style)
	if style == nil then return end
	if style.material then part.Material = style.material end
	if style.color then part.Color = style.color end
	if style.reflectance then part.Reflectance = style.reflectance end
end
local BRASS = Color3.fromRGB(196, 148, 66)
local function piece(parent, name, size, cf, color, material, shape)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	if shape then p.Shape = shape end
	p.Size, p.CFrame, p.Color, p.Material = size, cf, color, material
	p.Parent = parent
	return p
end
local function glow(part, class, set)
	local l = Instance.new(class)
	l.Color, l.Brightness, l.Range, l.Shadows = set.color, set.brightness, set.range, false
	if class == "SpotLight" then l.Angle, l.Face = set.angle, Enum.NormalId.Front end
	l.Parent = part
	return l
end
-- Coins de lumière d'une salle Classique : appliques des pilastres, lanternes des caisses, projecteurs des statues et des socles.
local function moodRoom(room, ceiling)
	local style = place.classic
	local mood = Instance.new("Model")
	mood.Name = "Mood"
	for _, d in room.Furniture:GetChildren() do
		if d.Name ~= "rug" and d.Name ~= "pilaster" and d.Name ~= "empty_frame" then d.CastShadow = true end
		if d.Name == "rug" then d.Material = Enum.Material.Fabric
		elseif d.Name == "shelf" or d.Name:find("crate") or d.Name == "easel" then d.Material = Enum.Material.Wood
		elseif d.Name == "dust_sheet" then d.Material = Enum.Material.Fabric
		elseif d.Name == "pedestal" or d.Name == "pilaster" then d.Material = Enum.Material.Marble end
		if d.Name == "pilaster" then
			local at = d.CFrame * CFrame.new(0, style.sconce.height - d.Position.Y, -d.Size.Z / 2)
			piece(mood, "SconceArm", Vector3.new(0.4, 0.4, 1), at * CFrame.new(0, 0, -0.5), BRASS, Enum.Material.Metal)
			piece(mood, "SconceCup", Vector3.new(1.1, 0.35, 1.1), at * CFrame.new(0, 0.1, -1.1), BRASS, Enum.Material.Metal)
			local bulb = piece(mood, "SconceBulb", Vector3.one * 0.85, at * CFrame.new(0, 0.65, -1.1), style.sconce.bulb, Enum.Material.Neon, Enum.PartType.Ball)
			glow(bulb, "PointLight", style.sconce)
		elseif d.Name == "crate" then
			local top = d.CFrame * CFrame.new(0, d.Size.Y / 2, 0)
			piece(mood, "LanternBase", Vector3.new(1.2, 0.25, 1.2), top * CFrame.new(0, 0.12, 0), BRASS, Enum.Material.Metal)
			local bulb = piece(mood, "LanternGlow", Vector3.new(0.7, 1, 0.7), top * CFrame.new(0, 0.75, 0), style.lantern.bulb, Enum.Material.Neon)
			piece(mood, "LanternTop", Vector3.new(1.1, 0.25, 1.1), top * CFrame.new(0, 1.35, 0), BRASS, Enum.Material.Metal)
			glow(bulb, "PointLight", style.lantern)
		elseif d.Name == "dust_sheet" or d.Name == "pedestal" then
			local from = Vector3.new(d.Position.X, ceiling.Position.Y - 0.9, d.Position.Z) + d.CFrame.LookVector * 5
			local p = piece(mood, "StatueSpot", Vector3.new(0.5, 0.5, 1), CFrame.lookAt(from, d.Position), BRASS, Enum.Material.Metal)
			CollectionService:AddTag(glow(p, "SpotLight", style.spot), rooms.lightTag) -- celui-ci peut avoir une ombre (budget de RoomLights)
		end
	end
	mood.Parent = room
end
for _, maze in workspace.Labyrinths:GetChildren() do
	local style = if maze.Name:find("Classic") then place.classic else place.egypt
	for _, d in maze:GetDescendants() do
		if d.Name == "Bounce" or d.Name == "Mood" then d:Destroy() end
	end
	for _, d in maze:GetDescendants() do
		if d:IsA("Light") then
			local set = if d.Parent.Name:find("^Lamp") then style.lamp else style.torch
			if set then d.Color, d.Brightness = set.color, set.brightness end
			if set and set.bulb then d.Parent.Color = set.bulb end
			d.Shadows = false -- client/RoomLights donne des ombres aux plus proches du joueur
			CollectionService:AddTag(d, rooms.lightTag)
			lights += 1
		elseif d:IsA("BasePart") then
			if d.Name == "Floor" then paint(d, style.floor)
			elseif d.Name:find("^Wall") then paint(d, style.wall)
			elseif d.Name == "Pillar" then paint(d, style.pillar)
			elseif d.Name == "brazier" then CollectionService:AddTag(d, rooms.brazierTag); braziers += 1 end
		end
	end
	if style == place.classic then -- lumière renvoyée vers le plafond (l'Égypte a ses torches et ses lampes suspendues)
		local soft = Look.bounce.classic
		for _, room in maze:GetChildren() do
			local ceiling = room:FindFirstChild("Ceiling")
			if room.Name:find("^Room_") and ceiling then
				local p = Instance.new("Part")
				p.Name = "Bounce"
				p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
				p.Transparency, p.Size = 1, Vector3.one
				p.Position = ceiling.Position - Vector3.yAxis * soft.below
				local l = Instance.new("PointLight")
				l.Range, l.Brightness, l.Color, l.Shadows = soft.range, soft.brightness, soft.color, false
				l.Parent = p
				p.Parent = room
				moodRoom(room, ceiling)
			end
		end
		local frame = maze:FindFirstChild("FrameTop", true)
		if frame then -- Grand Cadre : deux réglettes de laiton, côté des salles ouvertes (ouest)
			local mood = Instance.new("Model")
			mood.Name = "Mood"
			for _, dz in { -7, 7 } do
				local at = frame.Position + Vector3.new(-6, 1.5, dz)
				piece(mood, "PictureLight", Vector3.new(0.6, 0.4, 4), CFrame.new(at), BRASS, Enum.Material.Metal)
				local p = piece(mood, "PictureSpot", Vector3.one, CFrame.lookAt(at, frame.Position + Vector3.new(-1, -7, dz)), BRASS, Enum.Material.Metal)
				p.Transparency = 1
				glow(p, "SpotLight", style.picture)
			end
			mood.Parent = maze
		end
	end
	task.wait()
end
return ("%d pièces dorées, %d fenêtres, %d lumières de salle, %d braseros"):format(gold, windows, lights, braziers)
