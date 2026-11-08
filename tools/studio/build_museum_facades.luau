-- Les musées sont en marbre ivoire et vert, pour se distinguer de la galerie (bois et bordeaux). Sol, murs et enseigne recolorés à part (voir docs/IDEES.md).
-- FAÇADES des musées : murs relevés (bois en bas, bordeaux au-dessus, corniche de laiton), portail monumental (2 colonnes, architrave, fronton en gradins), enseigne agrandie sur l'architrave.
-- À exécuter en mode ÉDITION, idempotent. Repère local d'un musée : pivot au centre du sol, avant (porte vers le centre) = direction LookVector (z local négatif), largeur 46 (x), profondeur 38 (z).
local WALNUT = Color3.fromRGB(24, 62, 48) -- vert profond (pierre verte)
local OAK = Color3.fromRGB(232, 224, 204) -- marbre ivoire
local BRASS = Color3.fromRGB(214, 168, 78)
local BURG = Color3.fromRGB(34, 84, 64) -- vert forêt (la galerie est bordeaux et bois)
local GREEN = Color3.fromRGB(34, 62, 46)

local WALL_TOP = 32 -- hauteur finale des murs (avant : 15)
local FRONT = -19.6
local count = 0

for _, m in workspace.Museums:GetChildren() do
	local old = m:FindFirstChild("Facade")
	if old ~= nil then old:Destroy() end
	local f = Instance.new("Folder")
	f.Name = "Facade"
	local pivot = m:GetPivot()
	local baseY = pivot.Position.Y -- 0.5 : le sol est à y local 0..0.5

	local function part(size, cf, color, material, shape)
		local p = Instance.new("Part")
		p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
		if shape ~= nil then p.Shape = shape end
		p.Size = size; p.CFrame = cf; p.Color = color
		p.Material = material or Enum.Material.SmoothPlastic
		p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = f
		count += 1
		return p
	end
	local function L(x, y, z, rot) -- repère local -> monde, y mesuré depuis le sol
		return pivot * CFrame.new(x, y - baseY, z) * (rot or CFrame.new())
	end

	-- 1. murs relevés : on prolonge chaque mur au-dessus des lambris, sans toucher aux pièces d'origine
	local walls = { "BackWall", "BackWallRight", "WallLeft", "WallRight" }
	local vault = m:FindFirstChild("VaultRoom")
	local list = {}
	for _, n in walls do if m:FindFirstChild(n) then list[#list + 1] = m[n] end end
	if vault ~= nil then
		for _, n in { "VaultWall", "VaultWallLeft", "VaultWallRight" } do if vault:FindFirstChild(n) then list[#list + 1] = vault[n] end end
	end
	for _, w in list do
		local top = w.Position.Y + w.Size.Y / 2
		local h = WALL_TOP - top
		local ext = part(Vector3.new(w.Size.X, h, w.Size.Z), w.CFrame * CFrame.new(0, w.Size.Y / 2 + h / 2, 0), BURG, Enum.Material.Fabric)
		ext.Name = "WallUpper"
		part(Vector3.new(w.Size.X + 0.6, 1.2, w.Size.Z + 0.6), w.CFrame * CFrame.new(0, w.Size.Y / 2 + 0.6, 0), BRASS, Enum.Material.Metal)
		part(Vector3.new(w.Size.X + 1, 1.6, w.Size.Z + 1), w.CFrame * CFrame.new(0, w.Size.Y / 2 + h + 0.8, 0), WALNUT, Enum.Material.Marble)
		part(Vector3.new(w.Size.X + 1.6, 0.8, w.Size.Z + 1.6), w.CFrame * CFrame.new(0, w.Size.Y / 2 + h + 2, 0), BRASS, Enum.Material.Metal)
	end

	-- 2. portail monumental : deux colonnes de chêne à chapiteaux de laiton
	local colH = 31
	for _, s in { -1, 1 } do
		local x = s * 21.5
		part(Vector3.new(7.6, 2, 7.6), L(x, 1, FRONT), BRASS, Enum.Material.Metal)
		part(Vector3.new(6.4, 2.4, 6.4), L(x, 3.2, FRONT), WALNUT, Enum.Material.Marble)
		part(Vector3.new(colH, 5, 5), L(x, 4.4 + colH / 2, FRONT) * CFrame.Angles(0, 0, math.pi / 2), OAK, Enum.Material.Marble, Enum.PartType.Cylinder)
		for _, y in { 12, 22 } do
			part(Vector3.new(1.4, 5.8, 5.8), L(x, y, FRONT) * CFrame.Angles(0, 0, math.pi / 2), BRASS, Enum.Material.Metal, Enum.PartType.Cylinder)
		end
		part(Vector3.new(6.8, 1.8, 6.8), L(x, 35.2, FRONT), BRASS, Enum.Material.Metal)
		part(Vector3.new(8.4, 1.8, 8.4), L(x, 37, FRONT), OAK, Enum.Material.Marble)
		part(Vector3.new(9.6, 1.6, 9.6), L(x, 38.7, FRONT), BRASS, Enum.Material.Metal)
	end

	-- 3. architrave : poutre de noyer, frise verte et laiton, enseigne
	part(Vector3.new(54, 5, 5.6), L(0, 42, FRONT), WALNUT, Enum.Material.Marble)
	part(Vector3.new(55, 1, 6.2), L(0, 39.9, FRONT), BRASS, Enum.Material.Metal)
	part(Vector3.new(55, 1, 6.2), L(0, 44.6, FRONT), BRASS, Enum.Material.Metal)

	-- 4. fronton en gradins (déco) : larges marches de bois, liserés de laiton
	local widths = { 50, 42, 34, 26, 18, 10 }
	for i, w in ipairs(widths) do
		local y = 46 + (i - 1) * 2.6
		part(Vector3.new(w, 2.6, 5), L(0, y, FRONT), i % 2 == 1 and OAK or WALNUT, Enum.Material.Marble)
		part(Vector3.new(w + 0.8, 0.5, 5.6), L(0, y + 1.3, FRONT), BRASS, Enum.Material.Metal)
	end
	-- soleil déco au centre du fronton
	for r = 0, 6 do
		local a = (r - 3) * 0.32
		part(Vector3.new(0.9, 5, 0.5), L(math.sin(a) * 4, 48.5 + math.cos(a) * 2.2, FRONT - 2.8) * CFrame.Angles(0, 0, -a), BRASS, Enum.Material.Metal)
	end

	-- 5. enseigne : agrandie et posée au centre de l'architrave, face vers l'extérieur du musée
	local sign = m:FindFirstChild("Sign")
	if sign ~= nil then
		if m:GetAttribute("SignBaseSize") == nil then m:SetAttribute("SignBaseSize", sign.Size) end
		local base = m:GetAttribute("SignBaseSize")
		sign.Size = Vector3.new(base.X * 1.4, base.Y * 1.4, base.Z)
		-- l'enseigne regarde le centre de la rotonde (même sens que le pivot du musée)
		sign.CFrame = L(0, 42, FRONT - 3.2)
		for _, c in workspace.Rotunda.Decor.SignFrames:GetChildren() do
			local d = (c.Position - pivot.Position)
			if d.Magnitude < 30 then c:Destroy() end
		end
		local sx, sy = sign.Size.X, sign.Size.Y
		for _, spec in { { Vector3.new(sx + 1, 0.8, 1), Vector3.new(0, sy / 2 + 0.4, 0) }, { Vector3.new(sx + 1, 0.8, 1), Vector3.new(0, -sy / 2 - 0.4, 0) }, { Vector3.new(0.8, sy + 1.6, 1), Vector3.new(sx / 2 + 0.4, 0, 0) }, { Vector3.new(0.8, sy + 1.6, 1), Vector3.new(-sx / 2 - 0.4, 0, 0) } } do
			part(spec[1], sign.CFrame * CFrame.new(spec[2]), BRASS, Enum.Material.Metal).Parent = workspace.Rotunda.Decor.SignFrames
		end
	end

	-- intérieur : lambris et sol en pierre, enseigne verte
	for _, name in { "WallLeft", "WallRight", "BackWall", "BackWallRight" } do
		local w = m:FindFirstChild(name)
		if w ~= nil then w.Color = Color3.fromRGB(214, 204, 182); w.Material = Enum.Material.Marble end
	end
	if vault ~= nil then for _, w in vault:GetChildren() do w.Color = Color3.fromRGB(214, 204, 182); w.Material = Enum.Material.Marble end end
	local floor = m:FindFirstChild("Floor")
	if floor ~= nil then floor.Color = Color3.fromRGB(44, 92, 72); floor.Material = Enum.Material.Marble end
	local vf = vault ~= nil and vault:FindFirstChild("VaultFloor")
	if vf then vf.Color = Color3.fromRGB(32, 70, 56) end
	if sign ~= nil then sign.Color = Color3.fromRGB(20, 46, 36); sign.Material = Enum.Material.SmoothPlastic end
	f.Parent = m
end
return "façades : " .. count .. " pièces"
