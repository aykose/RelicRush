--!strict

-- Aile Secrète côté SERVEUR (Config/SecretWing, SecretRules). Deux chemins ici, chacun une fois par compte (data.secret.taken) :
--   * une Aile découverte à 100 % : la relique unique arrive toute seule (vérifié à chaque passage : aussi pour les anciens joueurs) ;
--   * une cachette de la carte : objet construit ici, invite « ??? », distance revérifiée.
-- Les VARIANTES ne passent pas ici : elles sortent au tirage (SecretRules.rollVariant dans PitService, CrateService et ConveyorService).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local RelicInfo = require(ReplicatedStorage.Shared.RelicInfo)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local SecretRules = require(ReplicatedStorage.Shared.SecretRules)
local SecretWing = require(ReplicatedStorage.Shared.Config.SecretWing)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local AnalyticsHub = require(script.Parent.AnalyticsHub)
local CrateService = require(script.Parent.CrateService)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)

local TICK = 3 -- secondes entre deux passages
local REACH_TOLERANCE = 6 -- studs en plus de la portée de l'invite (latence)
local COOLDOWN = 1

local SecretService = {}

local lastTry: { [Player]: number } = {}

-- Verse une relique unique (vitrine libre, sinon Réserve : jamais perdue). Aucun yield entre la marque et le versement.
local function grant(player: Player, data: DataService.PlayerData, itemId: string): boolean
	local item = RelicInfo.getItem(itemId)
	if item == nil or data.secret.taken[itemId] == true then
		return false
	end
	data.secret.taken[itemId] = true -- AVANT : si le versement plantait, il ne recommencerait pas toutes les 3 secondes
	CrateService.grantRelic(player, data, itemId, nil)
	EconomyService.refreshIncome(player)
	CrateService.publish(player)
	Remotes.get(Remotes.Names.RestoreReveal)
		:FireClient(player, { itemId = itemId, rarityId = item.rarity, titleKey = "secret.reveal" })
	AnalyticsHub.event(player, "SecretRelic_" .. itemId, 1)
	return true
end

local function onFound(player: Player, find: SecretWing.Find)
	local clock = os.clock()
	if clock - (lastTry[player] or -math.huge) < COOLDOWN then
		return
	end
	lastTry[player] = clock
	local data = DataService.get(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if data == nil or root == nil or not root:IsA("BasePart") then
		return
	end
	-- Écrit en positif : une distance NaN est refusée.
	if not ((root.Position - find.position).Magnitude <= find.reach + REACH_TOLERANCE) then
		return
	end
	if not grant(player, data, find.item) then
		Remotes.get(Remotes.Names.Notify):FireClient(player, "err.secret.already")
	end
end

local function build(find: SecretWing.Find, parent: Instance)
	local model = Instance.new("Model")
	model.Name = "Secret" -- pas l'identifiant : le nom d'un objet se lit chez le client
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local origin = CFrame.new(find.position) * CFrame.Angles(0, math.rad(find.yaw), 0)
	for _, piece in find.pieces do
		local part = Instance.new("Part")
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.Size = piece.size
		part.CFrame = origin * CFrame.new(piece.offset)
		part.Color = piece.color
		part.Material = if piece.neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		if piece.ball then
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = part
		end
		part.Parent = model
	end
	local base = model:FindFirstChildWhichIsA("BasePart")
	assert(base ~= nil, "SecretService : cachette sans pièce")
	model.PrimaryPart = base
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "???"
	prompt.ObjectText = ""
	prompt.HoldDuration = 0.6
	prompt.MaxActivationDistance = find.reach
	prompt.RequiresLineOfSight = find.lineOfSight
	prompt.Parent = base
	prompt.Triggered:Connect(function(player)
		onFound(player, find)
	end)
	if find.sparkle then
		local emitter = Instance.new("ParticleEmitter")
		emitter.Rate = 4
		emitter.Lifetime = NumberRange.new(1.5, 2.5)
		emitter.Speed = NumberRange.new(2, 3)
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Size = NumberSequence.new(0.35, 0)
		emitter.LightEmission = 0.6
		emitter.Color = ColorSequence.new(Color3.fromRGB(255, 220, 120))
		emitter.Parent = base
	end
	model.Parent = parent
end

local function tick()
	for _, player in Players:GetPlayers() do
		local data = DataService.get(player)
		if data ~= nil then
			for _, itemId in SecretRules.pendingRewards(data.codex, data.secret) do
				grant(player, data, itemId)
			end
		end
	end
end

function SecretService.start()
	if not Settings.Features.secretWing then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "Secrets"
	for _, find in SecretWing.Finds do
		build(find, folder)
	end
	folder.Parent = Workspace
	Players.PlayerRemoving:Connect(function(player)
		lastTry[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(TICK)
			local ok, err = pcall(tick)
			if not ok then
				warn("[SecretService] " .. tostring(err))
			end
		end
	end)
end

return SecretService
