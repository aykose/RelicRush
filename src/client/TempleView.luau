--!nonstrict

-- Décor du Temple du Serpent (Config/Temple), purement LOCAL : pose les pièces sculptées sur les murs construits par le serveur (TempleBuilder), suit ses
-- portes, et dessine le couloir piégé (flèches, rocher) d'après les heures données par le serveur. Ne décide de rien.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local StyleCView = require(script.Parent.StyleCView)
local Temple = require(ReplicatedStorage.Shared.Config.Temple)

local NEAR, FAR = 420, 620 -- studs : pose le décor, puis l'enlève
local PER_FRAME = 14 -- pièces posées par image (pas d'à-coup sur téléphone)
local ARROW_TIME = 0.22 -- s pour traverser le couloir
-- Décor qu'on ne traverse pas (boîte simple ; les murs et les sols sont ceux du serveur)
local SOLID = {
	t_jaguar = true,
	t_brasier = true,
	t_stele = true,
	t_tete = true,
	t_autel = true,
	t_urne = true,
	t_rochers = true,
}
local SHADOW_RADIUS = 130 -- studs depuis le milieu du temple : au-delà, pas d'ombre (téléphones)
local SOUTH = CFrame.Angles(0, math.pi, 0)
local FIREFLY = Color3.fromRGB(228, 255, 106)

local player = Players.LocalPlayer
local TempleView = {}

local current: Model? = nil
local folder: Folder? = nil
local flames, doors, props, links = {}, {}, {}, {}
local boulder = nil
local crushed = nil -- l'autel du couloir, que le rocher écrase en partant

local function connect(signal, callback)
	table.insert(links, signal:Connect(callback))
end

local function undress()
	for _, link in links do
		link:Disconnect()
	end
	for _, flame in flames do
		StyleCView.dropFlame(flame)
	end
	if folder ~= nil then
		folder:Destroy()
	end
	current, folder, boulder, crushed = nil, nil, nil, nil
	flames, doors, props, links = {}, {}, {}, {}
end

local function fireflies(origin: Vector3)
	for _, spot in
		{ { 0, 6, 10, 150, 90 }, { 0, 26, -64, 110, 26 }, { -46, 26, -125, 14, 84 }, { 0, 62, -140, 60, 60 } }
	do
		local part = Instance.new("Part")
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.Transparency = true, false, false, false, 1
		part.Size = Vector3.new(spot[4], 12, spot[5])
		part.Position = origin + Vector3.new(spot[1], spot[2], spot[3])
		part.Parent = folder
		local glow = Instance.new("ParticleEmitter")
		glow.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		glow.Color = ColorSequence.new(FIREFLY)
		glow.LightEmission = 1
		glow.LightInfluence = 0
		glow.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.3, 0.45),
			NumberSequenceKeypoint.new(0.7, 0.45),
			NumberSequenceKeypoint.new(1, 0),
		})
		glow.Rate = math.clamp(spot[4] * spot[5] / 500, 3, 18)
		glow.Lifetime = NumberRange.new(4, 7)
		glow.Speed = NumberRange.new(0.4, 1.4)
		glow.SpreadAngle = Vector2.new(180, 180)
		glow.Parent = part
	end
end

local function shootArrows(plate: BasePart)
	local origin, at = current:FindFirstChild("Origin").Position, plate:GetAttribute("FireAt")
	local g = Temple.Gauntlet
	local middle = Vector3.new(origin.X + g.x, origin.Y + g.floorY + 3.85, plate.Position.Z)
	local wait = at - Workspace:GetServerTimeNow()
	for _, side in { -1, 1 } do
		task.delay(math.max(0, wait - ARROW_TIME / 2), function()
			if folder == nil then
				return
			end
			local facing = CFrame.Angles(0, side * math.pi / 2, 0) -- part du mur `side`, vole vers l'autre
			local arrow = StyleCView.spawn("t_fleche", CFrame.new(middle) * facing, 1, false, folder)
			local from, started = middle + Vector3.new(side * 6.6, 0, side * 0.7), os.clock()
			local flight
			flight = RunService.RenderStepped:Connect(function()
				local k = (os.clock() - started) / ARROW_TIME
				arrow.place(CFrame.new(from - Vector3.new(side * 13.4 * math.min(k, 1), 0, 0)) * facing)
				if k > 1 then
					flight:Disconnect()
					task.delay(0.5, arrow.destroy) -- plantée un instant dans la gueule d'en face
				end
			end)
		end)
	end
end

-- Accessoires d'une expédition : dalles rouges, rocher, morceau du calendrier.
local function addProp(part: Instance)
	if folder == nil or not part:IsA("BasePart") then
		return
	end
	if part.Name == "ArrowPlate" then
		part.LocalTransparencyModifier = 1
		local skin = StyleCView.spawn("t_piege", CFrame.new(part.Position) * SOUTH, 1, false, folder)
		props[part] = skin
		connect(part:GetAttributeChangedSignal("FireAt"), function()
			shootArrows(part)
			skin.place(CFrame.new(part.Position - Vector3.new(0, 0.22, 0)) * SOUTH) -- la dalle s'enfonce
			task.delay(Temple.Gauntlet.rearm, function()
				skin.place(CFrame.new(part.Position) * SOUTH)
			end)
		end)
	elseif part.Name == "Boulder" then
		part.LocalTransparencyModifier = 1
		local skin = StyleCView.spawn("t_rocher", CFrame.new(part.Position) * SOUTH, 1, true, folder)
		props[part] = skin
		boulder = { part = part, skin = skin }
	elseif part.Name == "PaintingPiece" or part.Name == "Chest" then
		part.LocalTransparencyModifier = 1
		local skin = StyleCView.spawn(
			if part.Name == "Chest" then "x_chest" else "x_piece",
			part.CFrame * CFrame.new(0, -part.Size.Y / 2, 0) * (if part.Name == "Chest" then SOUTH else CFrame.identity),
			1,
			true,
			folder
		)
		props[part] = skin
		local function update(child: Instance)
			if child:IsA("BasePart") then
				child.LocalTransparencyModifier = 1
			end
		end
		for _, child in part:GetChildren() do
			update(child)
		end
		connect(part.ChildAdded, update)
		connect(part.ChildRemoved, function(child)
			if child:IsA("Light") or child.Name == "ChestSkin" then -- ramassé : le serveur retire la lueur
				skin.destroy()
			end
		end)
	end
end

local function removeProp(part: Instance)
	local skin = props[part]
	if skin ~= nil then
		skin.destroy()
		props[part] = nil
	end
	if boulder ~= nil and boulder.part == part then
		boulder = nil
	end
end

local function watchProps(container: Instance)
	for _, part in container:GetChildren() do
		task.spawn(addProp, part)
	end
	connect(container.ChildAdded, addProp)
	connect(container.ChildRemoved, removeProp)
end

-- Rideau noir à l'arrivée, le temps de poser le décor proche : on ne voit jamais les murs bruts.
local CURTAIN_PIECES, CURTAIN_SECONDS = 300, 6
local function curtain(): () -> ()
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.IgnoreGuiInset, gui.DisplayOrder, gui.ResetOnSpawn = "TempleCurtain", true, 1000, false
	local black = Instance.new("Frame")
	black.Size, black.BackgroundColor3, black.BorderSizePixel = UDim2.fromScale(1, 1), Color3.new(0, 0, 0), 0
	black.Parent = gui
	gui.Parent = player:WaitForChild("PlayerGui")
	local open = false
	local function lift()
		if not open then
			open = true
			TweenService:Create(black, TweenInfo.new(0.5), { BackgroundTransparency = 1 }):Play()
			Debris:AddItem(gui, 0.6)
		end
	end
	task.delay(CURTAIN_SECONDS, lift)
	return lift
end

local function warm()
	StyleCView.warm({ "t_", "zj_", "zk_", "zp_", "zb_", "x_chest", "x_piece" }) -- le temple et ses monstres
end

local function dress(model: Model)
	local origin = model:WaitForChild("Origin", 10)
	if origin == nil or current ~= nil then
		return
	end
	current = model
	folder = Instance.new("Folder")
	folder.Name = "TempleDecor"
	folder.Parent = Workspace
	local base, mine = origin.Position, folder
	local lift = curtain()
	warm()
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root ~= nil and root.Position.Z > base.Z then -- à l'arrivée, on découvre le temple
		local focus = root.Position + Vector3.new(0, 2, 0)
		Workspace.CurrentCamera.CFrame = CFrame.lookAt(focus + Vector3.new(0, 1, 14), focus + Vector3.new(0, 2, 0))
	end
	fireflies(base)

	for _, corridor in model:GetChildren() do
		local door = corridor:FindFirstChild("Door")
		if door ~= nil and door:GetAttribute("Archway") ~= true then
			local wide = math.round(door.Size.X / 9.8)
			for i = 1, math.max(1, wide) do
				local rel = CFrame.new((i - (math.max(1, wide) + 1) / 2) * 9.8, -door.Size.Y / 2, 0) * SOUTH
				table.insert(
					doors,
					{ part = door, rel = rel, skin = StyleCView.spawn("t_dalle", door.CFrame * rel, 1, true, mine) }
				)
			end
			door.LocalTransparencyModifier = 1
		end
	end
	local container = model:FindFirstChild("Props")
	if container ~= nil then
		watchProps(container)
	end
	connect(model.ChildAdded, function(child)
		if child.Name == "Props" then
			watchProps(child)
		end
	end)

	-- Du plus près de l'arrivée au plus loin.
	local arrival = Vector3.new(0, 4, 30)
	local list = table.clone(Temple.Decor)
	table.sort(list, function(a, b)
		return (a.p - arrival).Magnitude < (b.p - arrival).Magnitude
	end)
	for index, item in list do
		if folder ~= mine then
			return -- reparti pendant la pose
		end
		local at = CFrame.new(base + item.p)
		if item.light then
			if item.flame then
				table.insert(flames, StyleCView.addFlame(at))
			end
			local holder = Instance.new("Attachment")
			holder.WorldPosition = at.Position + Vector3.new(0, 1.5, 0)
			holder.Parent = Workspace.Terrain
			connect(mine.Destroying, function()
				holder:Destroy()
			end)
			local light = Instance.new("PointLight")
			light.Color = Color3.fromRGB(255, 184, 122)
			light.Range = item.light
			light.Brightness = if item.flame then 0.95 else 0.9
			light.Parent = holder
		else
			local shadow = string.sub(item.n, 1, 5) ~= "t_sol"
				and (Vector3.new(item.p.X, 0, item.p.Z + 62)).Magnitude < SHADOW_RADIUS
			local piece =
				StyleCView.spawn(item.n, at * CFrame.Angles(0, math.rad(item.yaw or 0), 0), item.s, shadow, mine)
			if SOLID[item.n] and not (item.n == "t_tete" and item.p.Y > 0) then -- têtes des paliers : on peut frôler la rampe
				for _, entry in piece.list do
					entry[1].CanCollide = true
				end
			end
			if item.crush then
				crushed = piece
			end
		end
		if index == CURTAIN_PIECES then
			lift()
		end
		if index % PER_FRAME == 0 then
			RunService.Heartbeat:Wait()
		end
	end
	for _, part in model:GetDescendants() do
		if part.Name == "Wall" then
			-- Le mur lui-même, aminci derrière les blocs sculptés : on ne voit pas à travers les joints.
			local size = part.Size
			local thin = math.min(size.X, size.Z) <= 4.1
			local core = part:Clone()
			core.CanCollide, core.CanQuery, core.CanTouch = false, false, false
			core.Color = Color3.fromRGB(112, 116, 98)
			core.Size = Vector3.new(
				if thin and size.X > size.Z then size.X else math.max(0.2, size.X - 3.8),
				size.Y - 1,
				if thin and size.Z >= size.X then size.Z else math.max(0.2, size.Z - 3.8)
			)
			core.Parent = mine
		end
		if part:IsA("BasePart") and (part.Name == "Wall" or part.Name == "Ramp" or part.Name == "Pillar") then
			part.LocalTransparencyModifier = 1
		end
	end
end

local function updateBoulder(now: number)
	if boulder == nil then
		return
	end
	local at = boulder.part:GetAttribute("RollAt")
	if at == nil or boulder.done then
		return
	end
	local g = Temple.Gauntlet
	local t = now - at
	local travelled = Temple.boulderTravel(t)
	local camera = Workspace.CurrentCamera
	local position = boulder.part.Position + Vector3.new(0, 0, travelled)
	local shake = if t < 0 then 0.12 else 0 -- il tremble avant de partir
	local jitter = Vector3.new(math.sin(now * 53) * shake, math.abs(math.sin(now * 41)) * shake, 0)
	if t > 0 then
		jitter = Vector3.new(0, math.abs(math.sin(travelled * 0.5)) * 0.25, 0)
	end
	boulder.skin.place(CFrame.new(position + jitter) * CFrame.Angles(travelled / g.boulderRadius, 0, 0) * SOUTH)
	-- La caméra tremble quand il est proche.
	local distance = (camera.CFrame.Position - position).Magnitude
	if distance < 60 then
		local power = 0.16 * (1 - distance / 60)
		camera.CFrame *= CFrame.new(math.sin(now * 47) * power, math.sin(now * 61) * power, 0)
	end
	if crushed ~= nil and travelled > 8 then
		crushed.destroy()
		crushed = nil
	end
	if travelled >= g.boulderTo - g.boulderFrom then
		boulder.done = true -- il se brise contre la façade
		boulder.skin.destroy()
		local ground = position - Vector3.new(0, g.boulderRadius, 0)
		for i = -1, 1 do
			local pile = StyleCView.spawn(
				"t_debris",
				CFrame.new(ground + Vector3.new(i * 4.6, 0, i * 1.4)) * CFrame.Angles(0, i * 2, 0),
				1.15,
				true,
				folder
			)
			task.delay(6, pile.destroy)
		end
		local dust = Instance.new("Part")
		dust.Anchored, dust.CanCollide, dust.CanQuery, dust.Transparency = true, false, false, 1
		dust.Size, dust.Position, dust.Parent = Vector3.new(12, 8, 6), position, folder
		local smoke = Instance.new("ParticleEmitter")
		smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
		smoke.Color = ColorSequence.new(Color3.fromRGB(190, 194, 176))
		smoke.Size = NumberSequence.new(4, 9)
		smoke.Transparency = NumberSequence.new(0.35, 1)
		smoke.Lifetime = NumberRange.new(1, 1.8)
		smoke.Speed = NumberRange.new(4, 9)
		smoke.SpreadAngle = Vector2.new(180, 180)
		smoke.Rate = 0
		smoke.Parent = dust
		smoke:Emit(26)
		Debris:AddItem(dust, 3)
	end
end

function TempleView.start()
	-- Devant la porte du Tombeau : il reste une vingtaine de secondes avant d'entrer.
	ProximityPromptService.PromptShown:Connect(function(prompt)
		if prompt:GetAttribute("TombDig") == "Aztec" then
			warm()
		end
	end)
	task.spawn(function()
		while true do
			task.wait(0.1)
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			local labs = Workspace:FindFirstChild("Labyrinths")
			if current ~= nil then
				local origin = current:FindFirstChild("Origin")
				if root == nil then
					continue
				end
				if origin == nil or current.Parent == nil or (root.Position - origin.Position).Magnitude > FAR then
					undress()
				end
			elseif root ~= nil and labs ~= nil then
				for _, model in labs:GetChildren() do
					local origin = string.sub(model.Name, 1, 7) == "Temple_" and model:FindFirstChild("Origin")
					if origin and (root.Position - origin.Position).Magnitude < NEAR then
						task.spawn(dress, model)
						break
					end
				end
			end
		end
	end)
	RunService:BindToRenderStep("TempleMoves", Enum.RenderPriority.Camera.Value + 5, function()
		for _, door in doors do
			if door.part.CFrame ~= door.last then
				door.last = door.part.CFrame
				door.skin.place(door.last * door.rel)
			end
		end
		updateBoulder(Workspace:GetServerTimeNow())
	end)
end

return TempleView
