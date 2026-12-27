--!strict

-- Blocs du Gouffre (2026-12-27) : le bloc gonfle un peu et tremble à chaque coup, puis éclate en morceaux qui retombent. Affichage pur.
-- Le modèle visible est « Skin » (StyleCView), enfant du bloc ; sans lui, on anime le bloc d'origine. Jamais plus petit que sa case pendant
-- un coup : un bloc rétréci ouvrait des fentes sur le vide non dessiné derrière lui.

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local BlockFx = {}

local PUNCH_TIME = 0.28 -- s
local PUNCH_GROW = 0.07
local PUNCH_TILT = math.rad(3)
local SWELL_TIME = 0.07 -- s : le bloc gonfle juste avant d'éclater
local SWELL_GROW = 0.1
local CHUNKS = 10
local CHUNK_TIME = 0.95 -- s
local CHUNK_GRAVITY = 62 -- studs/s² : plus doux que la gravité du jeu, on voit les morceaux voler
local MANY, TOO_MANY = 50, 110 -- morceaux en l'air : au-delà, on en fait moins (dynamite, téléphones)

type Look = { part: BasePart, size: Vector3, cframe: CFrame, center: CFrame }
type Punch = { look: Look, at: number, tilt: Vector3 }
type Chunk = {
	part: BasePart,
	size: Vector3,
	position: Vector3,
	velocity: Vector3,
	rotation: CFrame,
	axis: Vector3,
	spin: number,
	at: number,
	life: number,
	floor: number,
}

local punches: { [BasePart]: Punch } = {}
local swelling: { [BasePart]: { look: Look, at: number, floor: number } } = {}
local chunks: { Chunk } = {}
local folder: Folder

local function lookOf(block: BasePart): Look
	local skin = block:FindFirstChild("Skin")
	local part = if skin ~= nil and skin:IsA("BasePart") then skin else block
	return { part = part, size = part.Size, cframe = part.CFrame, center = CFrame.new(block.Position) }
end

local function scaled(look: Look, factor: number, rotation: CFrame)
	local offset = look.center:ToObjectSpace(look.cframe)
	look.part.Size = look.size * factor
	look.part.CFrame = look.center * rotation * (offset.Rotation + offset.Position * factor)
end

function BlockFx.punch(block: BasePart)
	local old = punches[block]
	local look = if old ~= nil then old.look else lookOf(block)
	local tilt = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5)
	punches[block] = { look = look, at = os.clock(), tilt = tilt * 2 * PUNCH_TILT }
end

-- `floor` : hauteur du sol sous le bloc (les morceaux y rebondissent), -math.huge si le vide est dessous.
function BlockFx.shatter(block: BasePart, floor: number)
	local old = punches[block]
	punches[block] = nil
	local camera = Workspace.CurrentCamera
	if camera == nil or (camera.CFrame.Position - block.Position).Magnitude > 90 or #chunks > TOO_MANY then
		block:Destroy()
		return
	end
	swelling[block] = { look = if old ~= nil then old.look else lookOf(block), at = os.clock(), floor = floor }
end

local function spill(look: Look, floor: number)
	local count = if #chunks > MANY then 3 else CHUNKS
	for i = 1, count do
		local part = look.part:Clone()
		part:ClearAllChildren()
		part.Name = "Chunk"
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Transparency = 0
		part.LocalTransparencyModifier = 0
		local size = look.size * (0.11 + math.random() * 0.14)
		local corner =
			Vector3.new(if i % 2 == 0 then 1 else -1, if i % 4 < 2 then 1 else -1, if (i - 1) % 8 < 4 then 1 else -1)
		local out = corner + Vector3.new(math.random() - 0.5, 0, math.random() - 0.5)
		local chunk: Chunk = {
			part = part,
			size = size,
			position = look.center.Position + corner * look.size.X * 0.24,
			velocity = Vector3.new(out.X * 6, 13 + corner.Y * 5 + math.random() * 5, out.Z * 6),
			rotation = CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6),
			axis = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() + 0.1).Unit,
			spin = 4 + math.random() * 5,
			at = os.clock(),
			life = CHUNK_TIME * (0.8 + math.random() * 0.35),
			floor = floor + size.Y / 2,
		}
		part.Size = size
		part.CFrame = CFrame.new(chunk.position) * chunk.rotation
		part.Parent = folder
		table.insert(chunks, chunk)
	end
end

local function step(dt: number)
	local now = os.clock()
	for block, punch in punches do
		if block.Parent == nil then
			punches[block] = nil
			continue
		end
		local k = (now - punch.at) / PUNCH_TIME
		if k >= 1 then
			scaled(punch.look, 1, CFrame.identity)
			punches[block] = nil
		else
			local fade = (1 - k) * (1 - k)
			local tilt = punch.tilt * math.sin(k * math.pi * 3) * fade
			scaled(
				punch.look,
				1 + PUNCH_GROW * math.sin(math.min(1, k * 1.6) * math.pi) * (1 - k),
				CFrame.Angles(tilt.X, tilt.Y, tilt.Z)
			)
		end
	end
	for block, swell in swelling do
		if block.Parent == nil then
			swelling[block] = nil
			continue
		end
		local k = (now - swell.at) / SWELL_TIME
		if k < 1 then
			scaled(swell.look, 1 + SWELL_GROW * k, CFrame.identity)
		else
			swelling[block] = nil
			spill(swell.look, swell.floor)
			block:Destroy()
		end
	end
	for i = #chunks, 1, -1 do
		local chunk = chunks[i]
		local k = (now - chunk.at) / chunk.life
		if k >= 1 then
			chunk.part:Destroy()
			chunks[i] = chunks[#chunks]
			chunks[#chunks] = nil
			continue
		end
		chunk.velocity -= Vector3.new(0, CHUNK_GRAVITY * dt, 0)
		chunk.position += chunk.velocity * dt
		if chunk.position.Y < chunk.floor and chunk.velocity.Y < 0 then
			chunk.position = Vector3.new(chunk.position.X, chunk.floor, chunk.position.Z)
			chunk.velocity *= Vector3.new(0.55, -0.35, 0.55)
			chunk.spin *= 0.5
		end
		chunk.rotation = CFrame.fromAxisAngle(chunk.axis, chunk.spin * dt) * chunk.rotation
		local shrink = math.clamp((k - 0.6) / 0.4, 0, 1)
		chunk.part.Size = chunk.size * math.max(0.02, 1 - shrink * shrink)
		chunk.part.CFrame = CFrame.new(chunk.position) * chunk.rotation
	end
end

function BlockFx.start()
	folder = Instance.new("Folder")
	folder.Name = "BlockFx" -- local à ce client
	folder.Parent = Workspace
	RunService.RenderStepped:Connect(step)
end

return BlockFx
