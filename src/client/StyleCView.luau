--!nonstrict

-- Décor « style C » (2026-12-27) : pose les pièces de Config/StyleC par-dessus la rotonde, les musées, les guichets, le Gouffre et les 2 Fouilles.
-- Purement VISUEL et LOCAL : les pièces d'origine restent là (collisions, jeu), seulement cachées. Si un modèle ne charge pas, l'original reste visible.
-- Pièces temporaires ou mobiles : monstres (suivent EnemyView), flammes, portes, blocs du Gouffre, atelier.

local AssetService = game:GetService("AssetService")
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local AztecRig = require(script.Parent.AztecRig)
local EnemyView = require(script.Parent.EnemyView)
local EnemyModels = require(ReplicatedStorage.Shared.Config.EnemyModels)
local StyleC = require(ReplicatedStorage.Shared.Config.StyleC)
local Wings = require(ReplicatedStorage.Shared.Config.Wings)

local player = Players.LocalPlayer
local StyleCView = {}
StyleCView.domePlaced = false -- MeteorView attend la coupole avant d'ouvrir le ciel

-- Pièces teintées par le jeu : pas de texture, la couleur de la pièce d'origine suffit
local TINTED = { b_panneau = true, b_dalle = true, g_bloc1 = true, g_bloc2 = true, g_bloc3 = true }
-- Feuillages du Temple : matière mate, sinon les feuilles brillent comme du plastique
local LEAFY = {
	t_arbre = true,
	t_fromager = true,
	t_buisson = true,
	t_touffe = true,
	t_fougere = true,
	t_fleurs = true,
	t_liane = true,
}
local protos, building = {}, {}

local function build(name)
	local def = StyleC.Pieces[name]
	local items = {}
	for _, d in def.meshes do
		local part = AssetService:CreateMeshPartAsync(Content.fromUri(d.mesh), {
			CollisionFidelity = Enum.CollisionFidelity.Box,
			RenderFidelity = Enum.RenderFidelity.Automatic,
		})
		part.Size = d.size
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
		part.Color = Color3.new(1, 1, 1)
		part.Material = if name == "c_floor"
			then Enum.Material.Wood
			elseif LEAFY[name] then Enum.Material.Fabric
			else Enum.Material.SmoothPlastic
		if d.mat == 2 then
			part.Material, part.Color, part.CastShadow = Enum.Material.Neon, d.color, false
		else
			if not (TINTED[name] and d.mat == 0) then
				part.TextureID = def.texture
			end
			part.Reflectance = if d.mat == 1 then 0.1 else 0
		end
		table.insert(items, { part, CFrame.new(d.off), d.mat == 2 })
	end
	return items
end

local function proto(name)
	while building[name] do
		task.wait()
	end
	if protos[name] == nil then
		building[name] = true
		local ok, r = pcall(build, name)
		if not ok then
			warn("[STYLE C] " .. name .. " : " .. tostring(r))
		end
		protos[name] = if ok then r else {}
		building[name] = nil
	end
	return protos[name]
end

local root = Instance.new("Folder")
root.Name = "StyleC"
root.Parent = Workspace

-- Une copie posée : { parts, place(cf), fade(t), tint(c), destroy() }
local function spawnPiece(name, cf, scale, shadow, parent)
	scale = scale or 1
	local list = {}
	for _, item in proto(name) do
		local p = item[1]:Clone()
		p.Name = name
		p.Size = item[1].Size * scale
		p.CastShadow = shadow == true and not item[3]
		p.CFrame = cf * CFrame.new(item[2].Position * scale)
		p.Parent = parent or root
		table.insert(list, { p, CFrame.new(item[2].Position * scale), item[3] })
	end
	local self = {}
	self.list = list
	function self.place(c)
		for _, e in list do
			e[1].CFrame = c * e[2]
		end
	end
	function self.fade(t)
		for _, e in list do
			e[1].Transparency = t
		end
	end
	function self.tint(c)
		for _, e in list do
			if not e[3] then
				e[1].Color = c
			end
		end
	end
	function self.destroy()
		for _, e in list do
			e[1]:Destroy()
		end
	end
	return self
end

-- Flammes : le modèle se tord et respire
local flames = {}
local function addFlame(cf, small)
	local f =
		{ a = spawnPiece(if small then "flameC" else "flameA", cf), cf = cf, seed = math.random() * 9, sizes = {} }
	for i, e in f.a.list do
		f.sizes[i] = e[1].Size
	end
	table.insert(flames, f)
	return f
end
local function dropFlame(f)
	local i = table.find(flames, f)
	if i then
		table.remove(flames, i)
	end
	f.a.destroy()
end

local dressed = {}
local function labOf(p)
	local a = p:FindFirstAncestorWhichIsA("Model")
	while a and a.Parent and a.Parent.Name ~= "Labyrinths" do
		a = a.Parent
	end
	return a
end
local function classic(p)
	local a = labOf(p)
	return a ~= nil and string.sub(a.Name, 1, 16) == "LabyrinthClassic"
end
local function aztec(p)
	local a = labOf(p)
	return a ~= nil and a:GetAttribute("Look") == "Aztec"
end
-- Fouille aztèque : les arènes d'Égypte, avec la pièce « x_<nom> » de mêmes mesures
local function themed(name, isAztec)
	return if isAztec and StyleC.Pieces["x_" .. name] then "x_" .. name else name
end
local function hide(p)
	p.LocalTransparencyModifier = 1
end
local function bottom(p)
	return p.CFrame * CFrame.new(0, -p.Size.Y / 2, 0)
end
local SAME = {
	gate_frame = "gate",
	banner = "banner",
	frieze = "frieze",
	urn = "urn",
	rubble = "rubble",
	anubis_statue = "statue",
	brazier = "brazier",
	torch_holder = "torch",
	TorchHolder = "torch",
	dais = "dais",
	obelisk = "obelisk",
	sarcophagus = "sarcoDecor",
	ChestSkin = "chest",
}
local HIDE = { Beam = true, BeamCross = true, pillar_cap = true, pillar_base = true, door_art = true, LampChain = true }
local SHADOW =
	{ statue = true, obelisk = true, dais = true, sarcoDecor = true, brazier = true, gate = true, rubble = true }

local CLA = {
	crate = "c_crate",
	crate_stack = "c_crate_stack",
	dust_sheet = "c_dust_sheet",
	easel = "c_easel",
	empty_frame = "c_empty_frame",
	pedestal = "c_pedestal",
	pilaster = "c_pilaster",
}
local moving = {} -- cadre du Grand Tableau : il descend avec sa porte
local function classicSpecs(p)
	local n, s, pos = p.Name, p.Size, p.Position
	if CLA[n] then
		return { { CLA[n], bottom(p) } }
	elseif n == "shelf" then
		return { { if math.floor(pos.X * 0.1 + pos.Z * 0.1) % 2 == 0 then "c_shelfA" else "c_shelfB", bottom(p) } }
	elseif n == "rug" then
		return { { "c_rug", bottom(p) } }
	elseif string.match(n, "^Lamp%d") then
		return { { "c_lamp", CFrame.new(pos + Vector3.new(0, -1.3, 0)) } }
	elseif n == "FrameTop" then
		return {
			{
				"c_bigframe",
				CFrame.new(pos - Vector3.new(0, 6.5, 0)) * CFrame.Angles(0, if s.X < s.Z then math.pi / 2 else 0, 0),
			},
		}
	elseif n == "Door" and p:GetAttribute("Archway") then
		return {
			{
				"c_arch",
				CFrame.new(pos.X, pos.Y - s.Y / 2, pos.Z) * CFrame.Angles(0, if s.X < s.Z then math.pi / 2 else 0, 0),
			},
		}
	elseif n == "Floor" or n == "Ceiling" then
		local base = if n == "Floor" then pos + Vector3.new(0, s.Y / 2, 0) else pos - Vector3.new(0, s.Y / 2 + 1.5, 0)
		local nx, nz = math.max(1, math.round(s.X / 20)), math.max(1, math.round(s.Z / 17.5))
		-- Les modèles font 19,96 x 17,46 : agrandis d'un cheveu pour se toucher (sinon le vide se voit entre deux dalles)
		local scale = Vector3.new(s.X / nx / 19.95, 1, s.Z / nz / 17.45)
		local out = {}
		for i = 1, nx do
			for k = 1, nz do
				table.insert(out, {
					if n == "Floor" then "c_floor" else "c_ceil",
					CFrame.new(base + Vector3.new((i - 0.5) * s.X / nx - s.X / 2, 0, (k - 0.5) * s.Z / nz - s.Z / 2)),
					scale,
				})
			end
		end
		return out
	elseif string.sub(n, 1, 4) == "Wall" then
		local floor = p.Parent:WaitForChild("Floor", 10)
		if floor == nil then
			return nil
		end
		local d = floor.Position - pos
		local inward = if s.X < s.Z then Vector3.new(math.sign(d.X), 0, 0) else Vector3.new(0, 0, math.sign(d.Z))
		local base = CFrame.lookAlong(Vector3.new(pos.X, pos.Y - s.Y / 2 + 0.5, pos.Z), inward)
		local long = math.max(s.X, s.Z)
		local count = math.max(1, math.round(long / 20))
		local out = {}
		for i = 1, count do
			table.insert(out, {
				if i % 2 == 0 then "c_wallB" else "c_wallA",
				base * CFrame.new((i - 0.5) * long / count - long / 2, 0, 0),
				Vector3.new(long / count / 19.98, 1, 1),
			})
		end
		return out
	end
	return nil
end
local HIDE_CLA = { FrameBottom = true, FrameLeft = true, FrameRight = true }

local function specs(p)
	if classic(p) then
		return classicSpecs(p)
	end
	-- rend la liste { nom, CFrame, échelle } qui remplace cette pièce
	local n, par, s, pos = p.Name, p.Parent, p.Size, p.Position
	if SAME[n] then
		return { { SAME[n], bottom(p) } }
	elseif n == "Pillar" then
		return { { "pillar", CFrame.new(pos.X, pos.Y - s.Y / 2, pos.Z) } }
	elseif n == "Lamp" then
		return { { "lamp", p.CFrame } }
	elseif n == "PieceSkin" and aztec(p) and StyleC.Pieces.x_piece then
		return { { "x_piece", p.CFrame * CFrame.new(0, -0.75, 0), 0.75 } }
	elseif n == "PieceSkin" then
		return { { "sarcoRoyal", CFrame.new(pos - Vector3.new(0, 1.1, 0)) * p.CFrame.Rotation, 0.24 } }
	elseif n == "Door" then
		return {
			{
				"door",
				CFrame.new(pos.X, pos.Y - s.Y / 2, pos.Z) * CFrame.Angles(0, if s.X < s.Z then math.pi / 2 else 0, 0),
			},
		}
	elseif n == "Floor" then
		local top = pos + Vector3.new(0, s.Y / 2, 0)
		if string.sub(par.Name, 1, 4) == "Room" then
			local out = { { "medal", CFrame.new(top + Vector3.new(0, -0.19, 0)) } }
			for _, q in { { -1, -1, 0 }, { 1, -1, 1 }, { 1, 1, 2 }, { -1, 1, 3 } } do
				table.insert(out, {
					"floor",
					CFrame.new(top + Vector3.new(q[1] * 12.5, 0, q[2] * 12.5))
						* CFrame.Angles(0, q[3] * math.pi / 2, 0),
				})
			end
			return out
		end
		return {
			{
				"floorC",
				CFrame.new(top + Vector3.new(0, -0.01, 0)) * CFrame.Angles(0, if s.X > s.Z then math.pi / 2 else 0, 0),
			},
		}
	elseif n == "Ceiling" then
		local base = pos - Vector3.new(0, s.Y / 2 + 1.5, 0)
		if string.sub(par.Name, 1, 4) == "Room" then
			local out = {}
			for _, x in { -12.5, 12.5 } do
				for _, z in { -12.5, 12.5 } do
					table.insert(out, { "ceil", CFrame.new(base + Vector3.new(x, 0, z)) })
				end
			end
			return out
		end
		return { { "ceilC", CFrame.new(base) * CFrame.Angles(0, if s.X > s.Z then math.pi / 2 else 0, 0) } }
	elseif string.sub(n, 1, 4) == "Wall" then
		local floor = par:WaitForChild("Floor", 10)
		if floor == nil then
			return nil
		end
		local thinX = s.X < s.Z
		local d = floor.Position - pos
		local inward = if thinX then Vector3.new(math.sign(d.X), 0, 0) else Vector3.new(0, 0, math.sign(d.Z))
		local long = math.max(s.X, s.Z)
		local base = CFrame.lookAlong(Vector3.new(pos.X, pos.Y - s.Y / 2 + 0.5, pos.Z), inward)
		if n == "Wall" then
			return { { "wall16", base } }
		elseif long > 30 then
			return {
				{ "wallB", base * CFrame.new(-15, 0, 0) },
				{ "wall10", base },
				{ "wallA", base * CFrame.new(15, 0, 0) },
			}
		end
		local pick = (math.floor(math.abs(pos.X) * 3 + math.abs(pos.Z) * 7)) % 3
		return { { ({ "wallA", "wallB", "wallC" })[pick + 1], base } }
	end
	return nil
end

-- Noyau sombre et plein DANS le mur : arrête la caméra (elle ignore les pièces cachées)
local function core(p)
	local s = p.Size
	local q = Instance.new("Part")
	q.Name = "Core"
	q.Anchored, q.CanTouch, q.CastShadow = true, false, false
	q.Material, q.Color = Enum.Material.SmoothPlastic, Color3.fromRGB(28, 21, 22)
	if p.Name == "Ceiling" then
		q.Size, q.CFrame = s - Vector3.new(0, 0.9, 0), p.CFrame * CFrame.new(0, 0.4, 0)
	else
		q.Size, q.CFrame = Vector3.new(math.max(s.X - 1.1, 0.5), s.Y, math.max(s.Z - 1.1, 0.5)), p.CFrame
		local floor = classic(p) and p.Parent:FindFirstChild("Floor")
		if classic(p) then
			q.Color, q.Material = Color3.fromRGB(92, 50, 28), Enum.Material.Wood
		end
		if floor then -- murs fins : le noyau recule derrière le tissu
			local d = p.Position - floor.Position
			q.CFrame += (if s.X < s.Z then Vector3.new(math.sign(d.X), 0, 0) else Vector3.new(0, 0, math.sign(d.Z))) * 0.65
		end
	end
	q.Parent = root
	return {
		destroy = function()
			q:Destroy()
		end,
		fade = function() end,
	}
end

-- Poteau sombre derrière chaque angle d'une salle classique : bouche le jour entre deux murs
local function cornerPost(floor, sx, sz)
	local s = floor.Size
	local q = Instance.new("Part")
	q.Name = "Core"
	q.Anchored, q.CanCollide, q.CanTouch, q.CastShadow = true, false, false, false
	q.Material, q.Color = Enum.Material.Wood, Color3.fromRGB(92, 50, 28)
	q.Size = Vector3.new(1.6, 18, 1.6)
	q.CFrame = floor.CFrame * CFrame.new(sx * (s.X / 2 + 0.75), s.Y / 2 + 9, sz * (s.Z / 2 + 0.75))
	q.Parent = root
	return {
		destroy = function()
			q:Destroy()
		end,
		fade = function() end,
	}
end

local function dress(p)
	if dressed[p] or not p:IsA("BasePart") then
		return
	end
	if HIDE[p.Name] or HIDE_CLA[p.Name] then
		dressed[p] = {}
		hide(p)
		return
	end
	if p.Name == "Torch" or p.Name == "TorchFlame" then
		dressed[p] = {}
		hide(p)
		local fire = p:FindFirstChildOfClass("Fire")
		if fire then
			fire.Enabled = false
		end
		local f = addFlame(CFrame.new(p.Position - Vector3.new(0, 0.2, 0)), true)
		p.Destroying:Once(function()
			dropFlame(f)
		end)
		return
	end
	local list = specs(p)
	if list == nil or dressed[p] then
		return
	end
	local isAztec = aztec(p)
	for _, s in list do
		s.shadow = SHADOW[s[1]] or s[1] == "pillar"
		s[1] = themed(s[1], isAztec)
		if #proto(s[1]) == 0 then
			return -- modèle absent : on garde la pièce d'origine
		end
	end
	if dressed[p] then
		return
	end
	local entry = { parts = nil, flame = nil }
	dressed[p] = entry
	hide(p)
	local isBrazier = p.Name == "brazier"
	local function clear()
		if entry.parts then
			for _, s in entry.parts do
				s.destroy()
			end
			entry.parts = nil
		end
		if entry.flame then
			dropFlame(entry.flame)
			entry.flame = nil
		end
	end
	local function update()
		if dressed[p] ~= entry then
			return -- salle rhabillée pour une autre Fouille
		end
		local t = p.Transparency
		if
			(p.Name == "Ceiling" or string.sub(p.Name, 1, 4) == "Lamp")
			and p.Parent
			and p.Parent:GetAttribute("Kind") == "boss"
		then
			t = 1 -- la salle du gardien a une voûte bien plus haute
		end
		if p:GetAttribute("Archway") and classic(p) then
			t = 0 -- passage ouvert : la pièce d'origine est invisible, les rideaux se voient
		end
		if t >= 0.98 then
			clear()
			return
		end
		if entry.parts == nil then
			entry.parts = {}
			for _, s in list do
				table.insert(entry.parts, spawnPiece(s[1], s[2], s[3], s.shadow))
			end
			if string.sub(p.Name, 1, 4) == "Wall" or p.Name == "Ceiling" then
				table.insert(entry.parts, core(p))
			elseif p.Name == "Floor" and classic(p) and string.sub(p.Parent.Name, 1, 4) == "Room" then
				for _, c in { { -1, -1 }, { -1, 1 }, { 1, -1 }, { 1, 1 } } do
					table.insert(entry.parts, cornerPost(p, c[1], c[2]))
				end
			end
			if isBrazier then
				entry.flame = addFlame(bottom(p) * CFrame.new(0, 4.1, 0), false)
			end
		end
		for _, s in entry.parts do
			s.fade(t)
		end
	end
	entry.update, entry.clear = update, clear
	update()
	if p.Name == "FrameTop" and entry.parts then
		moving[p] = { entry = entry, rel = p.CFrame:ToObjectSpace(list[1][2]) }
	end
	p:GetPropertyChangedSignal("Transparency"):Connect(update)
	p.AncestryChanged:Connect(function()
		if not p:IsDescendantOf(workspace) and dressed[p] == entry then
			clear()
			dressed[p] = nil
		end
	end)
	if isBrazier then
		p.DescendantAdded:Connect(function(d)
			if d:IsA("Fire") then
				task.defer(function()
					d.Enabled = false
				end)
			end
		end)
		for _, d in p:GetDescendants() do
			if d:IsA("Fire") then
				d.Enabled = false
			end
		end
	end
end

-- Salle du gardien : voûte haute, soleil ailé, Sarcophage d'or sur l'estrade
local bossRooms = {}
local function bossRoom(room)
	if bossRooms[room] or room:GetAttribute("Kind") ~= "boss" then
		return
	end
	local floor = room:FindFirstChild("Floor")
	if floor == nil then
		return
	end
	local placed = {} -- pièces et lampes de cette voûte : retirées si l'arène change de Fouille
	bossRooms[room] = placed
	local isAztec = aztec(floor)
	local function put(name, ...)
		table.insert(placed, spawnPiece(themed(name, isAztec), ...))
	end
	for _, piece in room:GetChildren() do
		if
			(piece.Name == "Ceiling" or string.sub(piece.Name, 1, 4) == "Lamp")
			and dressed[piece]
			and dressed[piece].update
		then
			dressed[piece].update()
		end
	end
	local c = floor.Position + Vector3.new(0, 0.5, 0)
	if classic(floor) then
		-- Conservateur : grande bibliothèque à deux étages
		for _, e in
			{
				{ Vector3.xAxis, 41, 72.4 },
				{ -Vector3.xAxis, 41, 72.4 },
				{ Vector3.zAxis, 36, 82.4 },
				{ -Vector3.zAxis, 36, 82.4 },
			}
		do
			local base = CFrame.lookAlong(c + e[1] * e[2] + Vector3.new(0, 17.3, 0), -e[1])
			local k = math.round(e[3] / 20)
			for i = 1, k do
				local x = (i - 0.5) * e[3] / k - e[3] / 2
				spawnPiece(
					if i % 2 == 0 then "c_wallB" else "c_wallA",
					base * CFrame.new(x, 0, 0),
					Vector3.new(e[3] / k / 20, 1, 1)
				)
				spawnPiece(if i % 2 == 0 then "c_shelfA" else "c_shelfB", base * CFrame.new(x, 0.4, -2.3))
			end
		end
		for x = -30, 30, 20 do
			for z = -26.25, 26.25, 17.5 do
				spawnPiece("c_ceil", CFrame.new(c + Vector3.new(x, 34, z)))
			end
		end
		for _, x in { -20, 20 } do
			for _, z in { -17.5, 17.5 } do
				local at = c + Vector3.new(x, 33.5, z)
				spawnPiece("c_lamp", CFrame.new(at), 2.4)
				local h = Instance.new("Part")
				h.Anchored, h.CanCollide, h.CanQuery, h.Transparency, h.Size, h.Position =
					true, false, false, 1, Vector3.one, at - Vector3.new(0, 9, 0)
				local l = Instance.new("PointLight")
				l.Color, l.Brightness, l.Range, l.Parent = Color3.fromRGB(255, 214, 150), 1.1, 42, h
				h.Parent = root
			end
		end
		return
	end
	for _, dir in { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis } do
		local base = CFrame.lookAlong(c + dir * 25 + Vector3.new(0, 15.6, 0), -dir)
		put("vault", base * CFrame.new(-12.5, 0, 0))
		put("vault", base * CFrame.new(12.5, 0, 0))
	end
	for _, x in { -12.5, 12.5 } do
		for _, z in { -12.5, 12.5 } do
			put("ceil", CFrame.new(c + Vector3.new(x, 28.5, z)))
		end
	end
	put("sun", CFrame.lookAlong(c + Vector3.new(0, 16.4, -23.4), Vector3.zAxis))
	put("pedestal", CFrame.new(c + Vector3.new(0, 0, -20.4)), 1, true)
	put("sarcoRoyal", CFrame.lookAlong(c + Vector3.new(0, 2.6, -20.4), Vector3.zAxis), 1, true)
	local function lamp(at, color, bright, range)
		local h = Instance.new("Part")
		h.Anchored, h.CanCollide, h.CanQuery, h.Transparency, h.Size = true, false, false, 1, Vector3.one
		h.Position = c + at
		local l = Instance.new("PointLight")
		l.Color, l.Brightness, l.Range = color, bright, range
		l.Parent = h
		h.Parent = root
		table.insert(placed, {
			destroy = function()
				h:Destroy()
			end,
		})
	end
	local side = if isAztec then Color3.fromRGB(92, 242, 140) else Color3.fromRGB(60, 230, 215)
	lamp(Vector3.new(0, 21, -15), Color3.fromRGB(255, 205, 130), 0.7, 30)
	lamp(Vector3.new(0, 19, 6), Color3.fromRGB(255, 214, 160), 0.45, 40)
	lamp(Vector3.new(0, 9, -15), Color3.fromRGB(255, 220, 150), 0.4, 16)
	lamp(Vector3.new(-18, 20, 14), side, 0.5, 30)
	lamp(Vector3.new(18, 20, 14), side, 0.5, 30)
end

-- Labyrinthe : on habille celui où se trouve le joueur
local current
local looks = {} -- arène -> habillage posé (les arènes d'Égypte servent aussi à la Fouille aztèque)
local function undress(lab)
	for p, entry in dressed do
		if entry.clear and p:IsDescendantOf(lab) then
			entry.clear()
			dressed[p] = nil
		end
	end
	for room, placed in bossRooms do
		if room:IsDescendantOf(lab) then
			for _, piece in placed do
				piece.destroy()
			end
			bossRooms[room] = nil
		end
	end
end
local function dressLab(lab)
	local look = lab:GetAttribute("Look") or ""
	if current == lab and looks[lab] == look then
		return
	end
	if looks[lab] ~= nil and looks[lab] ~= look then
		undress(lab)
	end
	current, looks[lab] = lab, look
	local n, list = 0, lab:GetDescendants()
	local origin = player.Character and player.Character:GetPivot().Position or Vector3.zero
	local far = {}
	for _, d in list do
		if d:IsA("BasePart") then
			table.insert(far, d)
		end
	end
	table.sort(far, function(a, b)
		return (a.Position - origin).Magnitude < (b.Position - origin).Magnitude
	end)
	lab.DescendantAdded:Connect(function(d)
		task.defer(dress, d)
	end)
	for _, d in far do
		dress(d)
		n += 1
		if n % 60 == 0 then
			task.wait()
		end
	end
	for _, room in lab:GetChildren() do
		if string.sub(room.Name, 1, 5) == "Room_" then
			room:GetAttributeChangedSignal("Kind"):Connect(function()
				bossRoom(room)
			end)
		end
	end
end
-- Ennemis : on suit les pièces dessinées par EnemyView (corps et bras) et on pose nos modèles dessus
local LOOK = {
	scarab = { body = "scarab" },
	mummy = { body = "mummy", arms = { [1] = "mummyArm", [-1] = "mummyArm" }, pivot = Vector3.new(1.2, 3.55, -0.2) },
	heavyMummy = {
		body = "heavy",
		arms = { [1] = "heavyArm", [-1] = "heavyArm" },
		pivot = Vector3.new(1.75, 4.5, -0.3),
	},
	bust = { body = "c_bust" },
	armor = { body = "c_armor", arms = { [1] = "c_armorL", [-1] = "c_armorR" }, pivot = Vector3.new(1.3, 3.8, 0) },
	statue = { body = "c_statue", arms = { [1] = "c_statueL", [-1] = "c_statueR" }, pivot = Vector3.new(1.45, 5.45, 0) },
	curator = { body = "c_curator", arms = { [1] = "c_cane", [-1] = "c_framearm" }, pivot = Vector3.new(2.0, 10.3, 0) },
	anubis = { body = "boss", arms = { [1] = "bossBlade", [-1] = "bossFlame" }, pivot = Vector3.new(4.3, 13.2, 0) },
}
-- L'ennemi et le bras que dessine une pièce d'EnemyView (attributs posés par lui : deux ennemis peuvent partager un maillage de support)
local function infoOf(p)
	local id, side = p:GetAttribute("Enemy"), p:GetAttribute("Side")
	local def = EnemyModels[id]
	if LOOK[id] == nil or def == nil then
		return nil
	end
	for _, arm in def.arms do
		if arm.side == side then
			return { id = id, arm = arm, scale = def.scale }
		end
	end
	return { id = id }
end
local bodies, arms = {}, {}
local rigs = {} -- monstres articulés du Temple du Serpent
local function addRig(p, id)
	hide(p)
	local model = Instance.new("Model")
	model.Name = "StyleC_" .. id
	model.Parent = root
	local rig = AztecRig.new(id, math.random() * 6)
	local away, list = CFrame.new(0, -500, 0), {} -- hors de vue jusqu'à la première pose
	for i, name in rig.names do
		list[i] = spawnPiece(name, away, AztecRig.scaleOf(id, i), true, model)
	end
	rigs[p] = { rig = rig, list = list, model = model }
end
local function watch(folder)
	local function add(p)
		if p:IsA("Highlight") then
			local e = bodies[p.Adornee] or rigs[p.Adornee]
			if e then
				p.Adornee = e.model
			end
			return
		end
		if p.Name ~= "EnemyMesh" then
			return
		end
		local id = p:GetAttribute("Enemy")
		if AztecRig.has(id) then
			if p:GetAttribute("Side") == 0 then
				addRig(p, id)
			else
				hide(p)
			end
			return
		end
		local info = infoOf(p)
		if info == nil then
			return
		end
		local look = LOOK[info.id]
		local model = Instance.new("Model")
		model.Name = "StyleC_" .. info.id
		model.Parent = root
		hide(p)
		if info.arm then
			arms[p] = {
				info = info,
				look = look,
				model = model,
				vis = spawnPiece(look.arms[info.arm.side], p.CFrame, 1, true, model),
			}
		else
			bodies[p] =
				{ info = info, look = look, model = model, vis = spawnPiece(look.body, p.CFrame, 1, true, model) }
		end
	end
	folder.ChildAdded:Connect(add)
	for _, p in folder:GetChildren() do
		add(p)
	end
end

-- Musée, rotonde, Gouffre
local hub = Instance.new("Folder")
hub.Name = "Hub"
hub.Parent = root
local function sp(name, cf, scale, shadow)
	return spawnPiece(name, cf, scale, shadow, hub)
end
local Y90 = CFrame.Angles(0, -math.pi / 2, 0)
local TURN = CFrame.Angles(0, math.pi, 0)
local function off(p)
	if p:IsA("BasePart") then
		p.LocalTransparencyModifier = 1
		p.CastShadow = false
	end
	if p:IsA("Decal") then
		p.LocalTransparencyModifier = 1
	end
	for _, d in p:GetDescendants() do
		if d:IsA("Decal") then
			d.LocalTransparencyModifier = 1
		elseif d:IsA("BasePart") then
			d.LocalTransparencyModifier = 1
			d.CastShadow = false
		end
	end
end
local function face(angle, radius, y)
	local d = Vector3.new(math.cos(math.rad(angle)), 0, math.sin(math.rad(angle)))
	return CFrame.lookAlong(d * radius + Vector3.new(0, y, 0), -d)
end

local function rotunda()
	local R = workspace:WaitForChild("Rotunda")
	local keepFloor = {}
	local function hideOne(p)
		if p:IsA("Decal") then
			p.LocalTransparencyModifier = 1
			return
		end
		if not p:IsA("BasePart") or p:FindFirstChildOfClass("SurfaceGui") or p:IsDescendantOf(R.DomeBacking) then
			return
		end
		if p.Parent == R.Floor and p:IsA("UnionOperation") and p.Size.Z > 100 then
			keepFloor[p] = true
			return
		end
		p.LocalTransparencyModifier = 1
		p.CastShadow = false
	end
	for i, p in R:GetDescendants() do
		hideOne(p)
		if i % 800 == 0 then
			task.wait()
		end
	end
	R.DescendantAdded:Connect(function(p)
		task.defer(hideOne, p)
	end)
	for i = 0, 47 do
		local a = i * 7.5
		sp("r_wain", face(a, 213.5, 0))
		sp("r_mur", face(a, 213.5, 0))
		sp("r_corn", face(a, 213.5, 0))
		local turn = CFrame.Angles(0, math.rad(a), 0)
		sp(if i % 2 == 0 then "r_solA" else "r_solA2", turn)
		sp("r_solB", turn * CFrame.new(0, -0.36, 0))
		sp("r_solC", turn * CFrame.new(0, -0.46, 0))
		sp("r_solD", turn * CFrame.new(0, -0.62, 0))
	end
	task.wait()
	for k = 0, 11 do
		local a = 30 * k
		sp("r_dome", CFrame.Angles(0, math.rad(a), 0))
		sp("r_col", face(a + 15, 206, 0), 1, true)
		sp("r_ban", face(a + 15, 200.6, 60))
		if a ~= 270 then
			sp("r_fen", face(a, 212.9, 0))
		end
		sp("r_t" .. (2 * k % 8 + 1), face(a - 9.2, 213.2, 42.5))
		sp("r_t" .. ((2 * k + 1) % 8 + 1), face(a + 9.2, 213.2, 42.5))
		sp("r_apl", face(a + 15 - 2.7, 213.2, 22), 1.2)
		sp("r_apl", face(a + 15 + 2.7, 213.2, 22), 1.2)
		sp("r_socle", face(a + 15, 104, 0.74), 1, true)
		sp("r_s" .. (k + 1), face(a + 15, 104, 7.28), 1, true)
	end
	sp("r_ocul", CFrame.new())
	sp("r_lustre", CFrame.new())
	StyleCView.domePlaced = true
	for _, p in R.Decor.Benches:GetDescendants() do
		if p:IsA("BasePart") and math.abs(p.Size.X - 11.4) < 0.1 and p.Size.Y < 1 then
			sp("r_banc", CFrame.new(p.Position.X, 0.65, p.Position.Z) * p.CFrame.Rotation, 1, true)
		end
	end
	for _, p in R.Decor.Plants:GetDescendants() do
		if p:IsA("BasePart") and math.abs(p.Size.X - 3.4) < 0.1 then
			sp("r_plante", CFrame.new(p.Position.X, 0.7, p.Position.Z), 1, true)
		end
	end
	for _, p in R.Decor.Sign:GetDescendants() do
		if p:IsA("BasePart") and p.Size.X > 100 and p:FindFirstChildOfClass("SurfaceGui") then
			sp("r_enseigne", p.CFrame * CFrame.new(0, 0, 0.6))
			local label = p:FindFirstChildWhichIsA("TextLabel", true)
			if label then -- le texte tient entre les deux pilastres
				label.AnchorPoint = Vector2.new(0.5, 0.5)
				label.Position = UDim2.fromScale(0.5, 0.5)
				label.Size = UDim2.fromScale(0.84, 0.92)
				label.Text = string.gsub(label.Text, "%s*·%s*", "\n")
				p:FindFirstChildOfClass("SurfaceGui").PixelsPerStud = 7
			end
		end
	end
end

-- Pièces suivies une à une (musées, guichets, tapis, Gouffre)
local seen = {}
local function n(x)
	return math.max(1, math.round(x))
end
local function near(a, b)
	return math.abs(a - b) < 0.35
end
local function tiles(p, out)
	local s = p.Size
	local nx, nz = n(s.X / 15.5), n(s.Z / 14.6)
	for i = 1, nx do
		for k = 1, nz do
			table.insert(out, {
				"m_sol",
				p.CFrame * CFrame.new((i - 0.5) * s.X / nx - s.X / 2, s.Y / 2 + 0.02, (k - 0.5) * s.Z / nz - s.Z / 2),
				Vector3.new(s.X / nx / 15.46, 1, s.Z / nz / 14.56), -- un cheveu plus grand : pas de jour entre deux dalles
			})
		end
	end
	return out
end
-- longueur le long de X ou de Z : { nom, longueur du module, hauteur du modèle }
local function along(p, name, module, y, sy, facing)
	local s, out = p.Size, {}
	local long = math.max(s.X, s.Z)
	local k = n(long / module)
	local base = p.CFrame * CFrame.new(0, y, 0) * (if s.X < s.Z then Y90 else CFrame.new())
	if facing then
		base *= facing
	end
	for i = 1, k do
		table.insert(
			out,
			{ name, base * CFrame.new((i - 0.5) * long / k - long / 2, 0, 0), Vector3.new(long / k / module, sy, 1) }
		)
	end
	return out
end
local function museumSpecs(p, m)
	local nm, s = p.Name, p.Size
	if nm == "Floor" or nm == "Slab" or nm == "VaultFloor" then
		return tiles(p, {})
	elseif
		nm == "WallLeft"
		or nm == "WallRight"
		or nm == "BackWall"
		or nm == "BackWallRight"
		or (nm == "WallUpper" and p.Transparency > 0.5)
	then
		return along(p, "m_vitre", 18.2, -s.Y / 2, s.Y / 18.9), "keep"
	elseif string.sub(nm, 1, 9) == "VaultWall" or nm == "WallUpper" then
		local f = m:FindFirstChild("VaultRoom") and m.VaultRoom:FindFirstChild("VaultFloor")
		if f == nil then
			return nil
		end
		local d = p.CFrame:PointToObjectSpace(f.Position)
		local thinX = s.X < s.Z
		local inward = if thinX then Vector3.new(math.sign(d.X), 0, 0) else Vector3.new(0, 0, math.sign(d.Z))
		local base = p.CFrame
			* CFrame.lookAlong(inward * ((if thinX then s.X else s.Z) / 2 + 0.02) - Vector3.new(0, s.Y / 2, 0), inward)
		local long, out = math.max(s.X, s.Z), {}
		local k = n(long / 9)
		for i = 1, k do
			table.insert(out, {
				"m_vmur",
				base * CFrame.new((i - 0.5) * long / k - long / 2, 0, 0),
				Vector3.new(long / k / 9, s.Y / 18.9, 1),
			})
		end
		if nm == "VaultWall" then
			table.insert(out, { "m_vporte", base * CFrame.new(0, 0.6, -0.9) })
		end
		return out, "navy"
	elseif string.match(nm, "^Slot_%d+$") then
		local big = (tonumber(string.sub(nm, 6)) or 0) > 100
		local w = if big then 5.4 else 6.8
		return { { if big then "m_coffre" else "m_socle", bottom(p), Vector3.new(s.X / w, s.Y / 4.1, s.Z / w), true } }
	elseif nm == "Spawn" then
		return { { "m_rosace", p.CFrame * CFrame.new(0, -s.Y / 2 + 0.16, 0) } }
	elseif string.sub(nm, 1, 5) == "Step_" then
		local flight = tonumber(string.match(nm, "^Step_(%d+)")) or 1
		return {
			{
				"m_marche",
				p.CFrame * CFrame.new(0, s.Y / 2 + 0.05, 0) * (if flight % 2 == 1 then CFrame.new() else TURN),
				Vector3.new(s.X / 8.5, 0.9, s.Z / 1.45),
			},
		},
			"wood"
	elseif p.Parent and p.Parent.Name == "Facade" then
		if near(s.Y, 6.75) and s.X > 50 and not near(s.Z, 6.75) then
			return { { "m_fronton", p.CFrame, Vector3.new(s.X / 72.9, 1, 1), true } }
		elseif s.X > 4 and not near(s.X, 6.75) and near(s.Y, 6.75) and near(s.Z, 6.75) then
			return {
				{
					"m_colfut",
					CFrame.new(p.Position - Vector3.new(0, s.X / 2, 0)) * m:GetPivot().Rotation,
					Vector3.new(1, s.X / 10, 1),
					true,
				},
			}
		elseif near(s.Y, 7.8) and near(s.Z, 7.8) then
			return { { "m_colbague", CFrame.new(p.Position) * m:GetPivot().Rotation } }
		elseif near(s.X, 10.3) and near(s.Z, 10.3) then
			return { { "m_colbase", bottom(p) } }
		elseif near(s.X, 9.2) and near(s.Z, 9.2) then
			return { { "m_colchap", bottom(p), 1, true } }
		elseif near(s.Y, 2.16) and math.min(s.X, s.Z) < 3 and math.max(s.X, s.Z) > 15 then
			return along(p, "m_corn", 10, -s.Y / 2, 1)
		elseif near(s.Y, 1.62) and math.max(s.X, s.Z) > 15 then
			return along(p, "m_frise", 10, 0, 1)
		end
		return {}
	end
	return nil
end
local HUBHIDE = {
	CounterTop = 1,
	SignFrame = 1,
	AuraHalo = 1,
	DividerCap = 1,
	DividerPost = 1,
	ColumnRing = 1,
	RailTop = 1,
	StepRunner = 1,
	StepNose = 1,
}
local function boothSpecs(p)
	local nm, s = p.Name, p.Size
	if HUBHIDE[nm] then
		return {}
	elseif nm == "Backdrop" then
		return { { "b_fond", p.CFrame * CFrame.new(0.3, -s.Y / 2, 0) * Y90, Vector3.new(1, s.Y / 16, 1) } }
	elseif nm == "Counter" then
		return { { "b_comptoir", bottom(p) * Y90, 1, true } }
	elseif nm == "CounterFront" then
		return { { "b_panneau", p.CFrame * CFrame.new(0.1, 0.1, 0) * Y90, 1, false, p.Color } }
	elseif string.sub(nm, 1, 5) == "Sign_" then
		local label = p:FindFirstChildWhichIsA("TextLabel", true)
		if label then -- le cadre sculpté déborde sur le panneau : le texte garde une marge
			label.AnchorPoint = Vector2.new(0, 0.5)
			label.Position = UDim2.new(0, 160, 0.5, 0)
			label.Size = UDim2.new(1, -190, 0.68, 0)
		end
		if p.Position.Y > 25 and not p:GetAttribute("StyleC") then -- étage : devant la corniche du fond, qui cachait le haut du texte
			p:SetAttribute("StyleC", true)
			p.CFrame *= CFrame.new(0, 0, -1.2)
		end
		return { { "b_enseigne", p.CFrame * CFrame.new(0, 0, -0.1) } }, "keep"
	elseif string.sub(nm, 1, 6) == "Plate_" then
		return {
			{ "b_dalle", bottom(p) * CFrame.new(0, 0.02, 0) * Y90, 1, false, p.Color },
			{ "b_dalleor", bottom(p) * CFrame.new(0, 0.02, 0) },
		}
	elseif nm == "Divider" then
		return { { "b_cloison", bottom(p) * TURN } }
	elseif nm == "Column" then
		return { { "b_colonne", CFrame.new(p.Position - Vector3.new(0, 8, 0)), 1, true } }
	elseif nm == "RailGlass" then
		local k, out = n(s.Z / 3), {}
		for i = 1, k do
			table.insert(out, {
				"b_balustre",
				p.CFrame * CFrame.new(0, -1.5, (i - 0.5) * s.Z / k - s.Z / 2) * Y90,
				Vector3.new(s.Z / k / 3, 1, 1),
			})
		end
		return out
	elseif nm == "Step" then
		return { { "m_marche", p.CFrame * CFrame.new(0, s.Y / 2 + 0.05, 0), Vector3.new(1, 0.9, 1) } }, "wood"
	elseif nm == "Slab" or nm == "Gallery" or nm == "Ground" then
		return tiles(p, {})
	end
	return nil
end
local function pitSpecs(p)
	local nm, s, pos = p.Name, p.Size, p.Position
	if nm == "Belt" then
		return { { "k_tapis", p.CFrame * CFrame.new(0, s.Y / 2 + 0.03, 0) } }
	elseif nm == "Rail" then
		return { { "k_rail", bottom(p) } }
	elseif nm == "Rim" then
		return { { "g_bord", CFrame.lookAt(Vector3.new(pos.X, 0.05, pos.Z), Vector3.new(0, 0.05, 0)) } }
	elseif nm == "LanternPost" then
		return { { "g_lanterne", CFrame.new(pos.X, 0.3, pos.Z), 1, true } }
	elseif StyleC.Pieces["z_" .. nm] then -- Gouffre aztèque (kit « Aztec » de PitDecorKit)
		local body = StyleC.Pieces["z_" .. nm].meshes[1]
		local k = s.X / body.size.X
		return { { "z_" .. nm, p.CFrame * CFrame.new(-body.off * k), k, true } }
	elseif CLA[nm] or SAME[nm] then
		if nm == "brazier" then
			return {} -- une lanterne est déjà à cette place
		end
		return { { CLA[nm] or SAME[nm], bottom(p), if nm == "obelisk" then 0.75 else 0.85, true } }
	elseif string.sub(nm, 1, 7) == "Lantern" then
		return {}
	elseif string.sub(nm, 1, 5) == "Fill_" then
		local out = {}
		for i = 0, 3 do
			table.insert(out, {
				"g_pilier",
				CFrame.new(pos.X, -36 * i + 0.02, pos.Z)
					* CFrame.Angles(0, (math.floor(pos.X + pos.Z * 3 + i) % 4) * math.pi / 2, 0),
			})
		end
		return out
	end
	return nil
end
local function track(p, list, mode)
	if list == nil or seen[p] then
		return
	end
	local e = { parts = {}, list = list }
	seen[p] = e
	if mode == "navy" then
		p.Color, p.Material = Color3.fromHex("1B2A66"), Enum.Material.SmoothPlastic
	elseif mode == "wood" then
		p.Color, p.Material = Color3.fromHex("6A3A20"), Enum.Material.SmoothPlastic
	elseif mode ~= "keep" then
		p.LocalTransparencyModifier = 1
		p.CastShadow = false
	end
	for _, s in list do
		local v = sp(s[1], s[2], s[3], s[4])
		if s[5] then
			v.tint(s[5])
		end
		table.insert(e.parts, v)
	end
	e.cf, e.size = p.CFrame, p.Size
	p.AncestryChanged:Connect(function()
		if not p:IsDescendantOf(workspace) and seen[p] == e then
			for _, v in e.parts do
				v.destroy()
			end
			seen[p] = nil
		end
	end)
end
local function follow(source, specsOf, live)
	local function add(p)
		if p:IsA("BasePart") and p:IsDescendantOf(workspace) then
			local list, mode = specsOf(p)
			track(p, list, mode)
		end
	end
	local count = 0
	for _, p in source:GetDescendants() do
		add(p)
		count += 1
		if count % 60 == 0 then
			task.wait()
		end
	end
	source.DescendantAdded:Connect(function(p)
		task.defer(add, p)
	end)
	if live then -- façade qui monte avec les étages
		task.spawn(function()
			while true do
				task.wait(1)
				for _, p in source:GetDescendants() do
					local e = seen[p]
					if e and (e.cf ~= p.CFrame or e.size ~= p.Size) then
						for _, v in e.parts do
							v.destroy()
						end
						seen[p] = nil
						add(p)
					end
				end
			end
		end)
	end
end

-- Blocs du Gouffre : la pièce d'origine garde le jeu (collision, fissures), le modèle suit sa couleur
local ROWS = { 2, 5, 10, 17, 26, 34, 99 }
local KIND = { "g_bloc1", "g_bloc1", "g_bloc2", "g_bloc2", "g_bloc2", "g_bloc3", "g_bloc3" }
local function blocks()
	local folder = workspace:WaitForChild("PitBlocks", 60)
	if folder == nil then
		return
	end
	local function add(p)
		if not p:IsA("BasePart") or p.Parent ~= folder then
			return
		end
		local x, y, z = p:GetAttribute("X"), p:GetAttribute("Y"), p:GetAttribute("Z")
		if y == nil then
			return
		end
		local layer = 1
		while y > ROWS[layer] do
			layer += 1
		end
		local item = proto(KIND[layer])[1]
		if item == nil then
			return
		end
		local q = item[1]:Clone()
		q.Name, q.CastShadow = "Skin", false
		q.CFrame = p.CFrame
			* CFrame.Angles(((x * 7 + z * 3 + y) % 4) * math.pi / 2, ((x * 3 + z * 5 + y) % 4) * math.pi / 2, 0)
			* item[2]
		q.Color = p.Color
		q.Parent = p
		p.LocalTransparencyModifier = 1
		p:GetPropertyChangedSignal("Color"):Connect(function()
			q.Color = p.Color
		end)
	end
	for i, p in folder:GetChildren() do
		add(p)
		if i % 50 == 0 then
			task.wait()
		end
	end
	folder.ChildAdded:Connect(add)
end

-- Autel, porte du Tombeau, atelier
local held = {}
local function extras(d)
	if d.Name == "WingAltar" and d:IsA("Model") then
		local b = d:WaitForChild("Body", 5)
		if b and not d:GetAttribute("StyleC") then
			d:SetAttribute("StyleC", true)
			for _, p in d:GetChildren() do
				if p:IsA("BasePart") and p.Name ~= "WingEmblem" then
					p.LocalTransparencyModifier = 1
				end
			end
			sp("g_autel", b.CFrame * CFrame.new(0, -1.85, 0), 1, true)
		end
	elseif d.Name == "TombDoor" then
		local f = d:WaitForChild("Frame", 5)
		if f then
			local lid, v = nil, nil
			task.spawn(function()
				while d.Parent do
					local wanted = if d:GetAttribute("Site") == "Aztec" and StyleC.Pieces.z_tombe
						then "z_tombe"
						else "g_tombe"
					if wanted ~= lid then
						if v then
							v.destroy()
						end
						lid, v = wanted, sp(wanted, bottom(f), f.Size.X / 12)
					end
					v.place(bottom(f))
					for _, p in d:GetChildren() do
						if p:IsA("BasePart") then
							p.LocalTransparencyModifier = 1
						end
					end
					task.wait(1)
				end
				if v then
					v.destroy()
				end
			end)
		end
	end
end
local function workshop(w)
	local function add(d)
		task.wait()
		if d.Name == "Bench" and d:IsA("Model") then
			local t = d:WaitForChild("Top", 5)
			if t == nil then
				return
			end
			local at = t.CFrame * CFrame.new(0, 0.3, 0)
			local list = { sp("a_etabli", at, 1, true) }
			off(d)
			if d:FindFirstChild("Details") then
				table.insert(list, sp("a_lampe", at))
			end
			d.AncestryChanged:Connect(function()
				if not d:IsDescendantOf(workspace) then
					for _, v in list do
						v.destroy()
					end
				end
			end)
		elseif d.Name == "Cover" and d:IsA("Model") then
			local f = d:FindFirstChildWhichIsA("BasePart")
			if f then
				local v = sp("a_bache", f.CFrame * CFrame.new(0, 0.05, 0), 1, true)
				for _, p in d:GetChildren() do
					if p:IsA("BasePart") and not p:FindFirstChildOfClass("SurfaceGui") then
						p.LocalTransparencyModifier = 1
					elseif p:IsA("BasePart") then
						p.CFrame *= CFrame.new(0, 0, -0.45) -- devant les plis de la bâche
					end
				end
				d.AncestryChanged:Connect(function()
					if not d:IsDescendantOf(workspace) then
						v.destroy()
					end
				end)
			end
		elseif d.Name == "Gangue" and d:IsA("Model") then
			local c = d:WaitForChild("Core", 5)
			if c then
				for _, p in d:GetDescendants() do
					if p:IsA("BasePart") and p.Material ~= Enum.Material.Neon then
						p.LocalTransparencyModifier = 1
					end
				end
				held[c] = { sp("a_gangue", c.CFrame, c.Size.X * 1.12, true), CFrame.new() }
				local b = d:FindFirstChild("Brush")
				if b and b.PrimaryPart then
					held[b.PrimaryPart] = { sp("a_brosse", b.PrimaryPart.CFrame), CFrame.new(0, -0.95, 0) }
				end
			end
		end
	end
	for _, d in w:GetDescendants() do
		task.spawn(add, d)
	end
	w.DescendantAdded:Connect(add)
end

-- Pièces de la coupole, cachées pendant la pluie de météorites (MeteorView)
function StyleCView.domeParts()
	local list = {}
	for _, p in hub:GetChildren() do
		if p.Name == "r_dome" or p.Name == "r_ocul" or p.Name == "r_lustre" then
			table.insert(list, p)
		end
	end
	return list
end

-- Télécharge d'avance, toutes en même temps, les pièces dont le nom commence par l'un de ces préfixes (sinon elles arrivent une par une).
function StyleCView.warm(prefixes)
	local textures = {}
	for name, piece in StyleC.Pieces do
		for _, prefix in prefixes do
			if string.sub(name, 1, #prefix) == prefix and protos[name] == nil and not building[name] then
				table.insert(textures, piece.texture)
				task.spawn(proto, name)
			end
		end
	end
	if #textures > 0 then
		task.spawn(ContentProvider.PreloadAsync, ContentProvider, textures)
	end
end

-- Pour les décors posés ailleurs (TempleView) ; addFlame et dropFlame : flammes animées ici.
StyleCView.spawn, StyleCView.addFlame, StyleCView.dropFlame = spawnPiece, addFlame, dropFlame

function StyleCView.start()
	task.spawn(function()
		while true do
			task.wait(0.5)
			local labs = workspace:FindFirstChild("Labyrinths")
			local char = player.Character
			if labs and char then
				local pos = char:GetPivot().Position
				for _, lab in labs:GetChildren() do
					local o = lab:FindFirstChild("Origin")
					if o and string.sub(lab.Name, 1, 9) == "Labyrinth" then
						local r = pos - o.Position
						if r.X > -40 and r.X < 230 and r.Z < 40 and r.Z > -290 then
							task.spawn(dressLab, lab)
							for _, room in lab:GetChildren() do
								if room:GetAttribute("Kind") == "boss" then
									bossRoom(room)
								end
							end
						end
					end
				end
			end
		end
	end)

	task.spawn(function()
		watch(workspace:WaitForChild("EnemyVisuals"))
	end)

	RunService:BindToRenderStep("StyleCMoves", Enum.RenderPriority.Last.Value, function(dt)
		local now = os.clock()
		for p, m in moving do
			if p.Parent == nil or m.entry.parts == nil then
				moving[p] = nil
			else
				m.entry.parts[1].place(p.CFrame * m.rel)
			end
		end
		for _, f in flames do
			local h = 1 + 0.13 * math.sin(now * 9 + f.seed) + 0.07 * math.sin(now * 17 + f.seed * 3)
			local w = 1 - 0.06 * math.sin(now * 9 + f.seed)
			local cf = f.cf
				* CFrame.Angles(
					0.05 * math.sin(now * 5 + f.seed),
					0.35 * math.sin(now * 2.3 + f.seed),
					0.06 * math.sin(now * 6.1 + f.seed)
				)
			for i, e in f.a.list do
				e[1].Size = f.sizes[i] * Vector3.new(w, h, w)
				e[1].CFrame = cf * CFrame.new(e[2].Position * Vector3.new(w, h, w))
			end
		end
		for p, e in rigs do
			local pose = EnemyView.poses[p]
			if p.Parent == nil then
				e.model:Destroy()
				rigs[p] = nil
			elseif pose then
				local fade, tint = p.Transparency, p.Color
				for i, cf in e.rig.step(pose, math.min(dt, 0.1)) do
					local piece = e.list[i]
					piece.place(cf)
					if fade ~= e.fade then
						piece.fade(fade)
					end
					if tint ~= e.tint then
						piece.tint(tint)
					end
				end
				e.fade, e.tint = fade, tint
			end
		end
		for p, e in bodies do
			if p.Parent == nil then
				e.model:Destroy()
				bodies[p] = nil
			else
				e.vis.place(p.CFrame * CFrame.new(0, -p.Size.Y / 2, 0))
				e.vis.fade(p.Transparency)
				e.vis.tint(p.Color)
			end
		end
		for p, e in arms do
			if p.Parent == nil then
				e.model:Destroy()
				arms[p] = nil
			else
				local b = e.body
				if b == nil or b.Parent == nil then
					local best = 1e9
					for src, x in bodies do
						if x.info.id == e.info.id then
							local d = (src.CFrame * (e.info.arm.rel * e.info.scale) - p.Position).Magnitude
							if d < best then
								best, b = d, src
							end
						end
					end
					if best < 3 then
						e.body = b
					end
				end
				if b ~= nil then
					local v = e.look.pivot
					local feet = b.CFrame * CFrame.new(0, -b.Size.Y / 2, 0)
					e.vis.place(
						feet * CFrame.new(v.X * e.info.arm.side, v.Y, v.Z) * b.CFrame:ToObjectSpace(p.CFrame).Rotation
					)
				end
				e.vis.fade(p.Transparency)
				e.vis.tint(p.Color)
			end
		end
	end)

	RunService:BindToRenderStep("StyleCHeld", Enum.RenderPriority.Last.Value, function()
		for p, h in held do
			if not p:IsDescendantOf(workspace) then
				h[1].destroy()
				held[p] = nil
			else
				h[1].place(p.CFrame * h[2])
				h[1].fade(p.Transparency)
			end
		end
	end)

	task.spawn(function()
		-- tout le hub se charge en parallèle, puis se pose d'un coup
		local left, missing = 0, {}
		for name in StyleC.Pieces do
			if string.match(name, "^[rmbkga]_") then
				left += 1
				task.spawn(function()
					if #proto(name) == 0 then
						missing[string.sub(name, 1, 1)] = true
					end
					left -= 1
				end)
			end
		end
		while left > 0 do
			task.wait()
		end
		-- textures d'abord : sans ça tout le hub apparaît blanc quelques secondes (l'ancien décor reste visible en attendant)
		local ready = false
		task.spawn(function()
			local samples = {}
			for name, items in protos do
				if string.match(name, "^[rmbkga]_") then
					for _, item in items do
						table.insert(samples, item[1])
					end
				end
			end
			ContentProvider:PreloadAsync(samples)
			ready = true
		end)
		local limit = os.clock() + 25
		while not ready and os.clock() < limit do
			task.wait()
		end
		local function safe(name, f, ...)
			local args = { ... }
			task.spawn(function()
				local ok, err = xpcall(function()
					f(table.unpack(args))
				end, debug.traceback)
				if not ok then
					warn("[StyleCView] " .. name .. " : " .. tostring(err))
				end
			end)
		end
		if not missing.r then
			safe("rotonde", rotunda)
		else
			StyleCView.domePlaced = true -- l'ancienne coupole reste
		end
		safe("blocs", blocks)
		safe("tapis", follow, workspace:WaitForChild("Conveyor"), pitSpecs)
		safe("bord", follow, workspace:WaitForChild("PitDecor"), pitSpecs)
		safe("parois", follow, workspace:WaitForChild("PitShell"), pitSpecs)
		task.spawn(function()
			local d = workspace:WaitForChild("PitSiteDecor", 60)
			if d then
				safe("décor du bord", follow, d, pitSpecs)
			end
		end)
		safe("guichets", follow, workspace:WaitForChild("MenuHub"), boothSpecs)
		safe("musées", follow, workspace:WaitForChild("Museums"), function(p)
			local m = p
			while m.Parent and m.Parent.Name ~= "Museums" do
				m = m.Parent
			end
			return museumSpecs(p, m)
		end, true)
		for _, d in workspace:GetChildren() do
			task.spawn(extras, d)
			if d.Name == "WorkshopVisuals" then
				safe("atelier", workshop, d)
			end
		end
		workspace.ChildAdded:Connect(function(d)
			extras(d)
			if d.Name == "WorkshopVisuals" then
				workshop(d)
			end
		end)
	end)

	-- Parois du Gouffre (352 pièces) : invisibles de loin, donc retirées du monde quand la caméra est en haut et loin du trou.
	task.spawn(function()
		local walls = Instance.new("Folder")
		walls.Name = "PitWalls"
		local shown = true
		walls.Parent = root
		while true do
			task.wait(0.5)
			for _, p in hub:GetChildren() do
				if p.Name == "g_pilier" then
					p.Parent = walls
				end
			end
			local camera = Workspace.CurrentCamera
			local at = if camera then camera.CFrame.Position else Vector3.zero
			local close = at.Y < 2 or Vector3.new(at.X, 0, at.Z).Magnitude < 95
			if close ~= shown then
				shown = close
				walls.Parent = if close then root else nil
			end
		end
	end)

	-- Pièces des Fouilles : préparées ensuite, pour ne pas s'arrêter en pleine partie
	task.spawn(function()
		local function later(name) -- Aile aztèque fermée : rien à charger
			return not Wings.aztecOpen and string.match(name, "^[xz]") ~= nil
		end
		for name in StyleC.Pieces do
			if not later(name) then
				proto(name)
			end
		end
		-- textures des monstres d'avance : sinon ils sont gris quelques secondes à la première rencontre
		local samples = {}
		local function want(name)
			if later(name) then
				return
			end
			for _, item in proto(name) do
				table.insert(samples, item[1])
			end
		end
		for _, look in LOOK do
			want(look.body)
			for _, arm in look.arms or {} do
				want(arm)
			end
		end
		ContentProvider:PreloadAsync(samples)
	end)
end

return StyleCView
