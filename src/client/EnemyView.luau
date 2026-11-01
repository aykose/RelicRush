--!strict

-- Dessin des ennemis des Fouilles. Le serveur envoie un instantané à 10 Hz ({ id, type, x, y, z, yaw, hp, windup }) ; ce module crée une forme
-- LOCALE par ennemi (formes simples avant les modèles Blender), l'interpole entre deux instantanés, la fait rougir pendant l'annonce d'un coup,
-- et la fait s'estomper quand l'ennemi disparaît (pas de sang). Le client ne décide de rien : aucune de ces formes ne peut blesser ni être blessée.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Combat = require(ReplicatedStorage.Shared.Config.Combat)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local SMOOTHING = 14 -- vitesse de rattrapage de la position (plus grand = plus collé au serveur)
local WINDUP_COLOR = Color3.fromRGB(220, 60, 50)

type View = {
	part: Part,
	target: CFrame,
	baseColor: Color3,
	zone: Part?, -- disque rouge au sol annonçant une attaque du boss
}

local EnemyView = {}

local defs: { [string]: Combat.EnemyType } = {}
for _, def in Combat.Enemies do
	defs[def.id] = def
end

local views: { [number]: View } = {}
local folder: Folder

local function createView(entry: any): View?
	local def = defs[entry.type]
	if def == nil then
		return nil
	end
	local part = Instance.new("Part")
	part.Name = "Enemy_" .. entry.type
	part.Size = def.size
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Color = def.color
	part.Material = Enum.Material.Fabric
	part.CFrame = CFrame.new(entry.x, entry.y, entry.z) * CFrame.Angles(0, entry.yaw, 0)
	part.Parent = folder
	return { part = part, target = part.CFrame, baseColor = def.color, zone = nil }
end

-- L'ennemi disparaît : il s'estompe en 0,4 s puis la forme est détruite (aucun effet violent).
local function dissipate(view: View)
	if view.zone ~= nil then
		view.zone:Destroy()
		view.zone = nil
	end
	local tween = TweenService:Create(view.part, TweenInfo.new(0.4), { Transparency = 1 })
	tween:Play()
	tween.Completed:Connect(function()
		view.part:Destroy()
	end)
end

local function onSnapshot(list: any)
	if type(list) ~= "table" then
		return
	end
	local seen: { [number]: boolean } = {}
	for _, entry in list do
		if type(entry) == "table" and type(entry.id) == "number" then
			local view = views[entry.id]
			if view == nil then
				view = createView(entry)
				if view ~= nil then
					views[entry.id] = view
				end
			end
			if view ~= nil then
				seen[entry.id] = true
				view.target = CFrame.new(entry.x, entry.y, entry.z) * CFrame.Angles(0, entry.yaw, 0)
				view.part.Color = if entry.windup then WINDUP_COLOR else view.baseColor
				-- Zone annoncée (boss) : un disque rouge posé au sol, qui disparaît à l'impact. Le serveur décide de qui est touché.
				if type(entry.zx) == "number" and type(entry.zz) == "number" and type(entry.zr) == "number" then
					if view.zone == nil then
						local disc = Instance.new("Part")
						disc.Name = "BossZone"
						disc.Shape = Enum.PartType.Cylinder
						disc.Anchored = true
						disc.CanCollide = false
						disc.CanQuery = false
						disc.CanTouch = false
						disc.CastShadow = false
						disc.Material = Enum.Material.Neon
						disc.Color = WINDUP_COLOR
						disc.Transparency = 0.55
						disc.Parent = folder
						view.zone = disc
					end
					local zone = view.zone :: Part
					local floorY = view.part.Position.Y - view.part.Size.Y / 2 + 0.15
					zone.Size = Vector3.new(0.2, entry.zr * 2, entry.zr * 2)
					zone.CFrame = CFrame.new(entry.zx, floorY, entry.zz) * CFrame.Angles(0, 0, math.rad(90))
				elseif view.zone ~= nil then
					view.zone:Destroy()
					view.zone = nil
				end
			end
		end
	end
	for id, view in views do
		if not seen[id] then
			views[id] = nil
			dissipate(view)
		end
	end
end

function EnemyView.start()
	folder = Instance.new("Folder")
	folder.Name = "EnemyVisuals" -- local à ce client, jamais répliqué
	folder.Parent = workspace
	Remotes.get(Remotes.Names.EnemySnapshot).OnClientEvent:Connect(onSnapshot)
	RunService.RenderStepped:Connect(function(dt)
		local alpha = 1 - math.exp(-SMOOTHING * dt)
		for _, view in views do
			view.part.CFrame = view.part.CFrame:Lerp(view.target, alpha)
		end
	end)
end

return EnemyView
