--!strict

-- Mannequin du tutoriel (étape forcée « vole le mannequin »). Le serveur est seul juge, mais n'a PAS besoin d'un objet partagé : la
-- position du mannequin est calculée depuis le sol du musée du joueur et publiée en attribut (affichage seulement) ; chaque client
-- dessine SON mannequin en local, donc personne d'autre ne le voit. Cette logique est volontairement SÉPARÉE de StealService : aucun
-- quota anti-grief, aucun vrai joueur, aucune vraie relique n'est touchée. Le serveur vérifie quand même tout (étape en cours,
-- distance, durée du maintien, port, retour dans SON musée), puis verse la récompense une seule fois par compte.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local Tutorial = require(ReplicatedStorage.Shared.Config.Tutorial)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local MovementGuard = require(script.Parent.MovementGuard)
local MovementService = require(script.Parent.MovementService)
local MuseumService = require(script.Parent.MuseumService)
local TutorialService = require(script.Parent.TutorialService)

local TutorialDummyService = {}

type State = {
	phase: string, -- "hold" (maintien en cours) ou "carry" (relique portée)
	startedAt: number,
	expiresAt: number,
	character: Model?,
}

-- Repère du sol du musée : devant la porte (côté -Z), dans la plaza. Le mannequin est à 12 studs devant le bord AVANT du sol, quelle que soit sa profondeur (musée agrandi ou allongé).
local DUMMY_DISTANCE_FROM_DOOR = 12
local THROTTLE = 0.3 -- secondes entre deux demandes d'un même joueur

local states: { [Player]: State } = {}
local lastRequest: { [Player]: number } = {}
local notifyRemote: RemoteEvent

local function notify(player: Player, key: string)
	if player.Parent == Players then
		notifyRemote:FireClient(player, key)
	end
end

local function getRoot(player: Player): BasePart?
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return if root ~= nil and root:IsA("BasePart") then root else nil
end

local function isAlive(player: Player): boolean
	local humanoid = if player.Character then player.Character:FindFirstChildOfClass("Humanoid") else nil
	return humanoid ~= nil and humanoid.Health > 0 and getRoot(player) ~= nil
end

-- Position du mannequin de CE joueur (nil si son musée n'est pas prêt).
local function dummyPosition(player: Player): Vector3?
	local floor = MuseumService.getFloor(player)
	return if floor ~= nil
		then floor.CFrame:PointToWorldSpace(Vector3.new(0, 3, -(floor.Size.Z / 2 + DUMMY_DISTANCE_FROM_DOOR)))
		else nil
end

local function onStealStep(player: Player): boolean
	return TutorialService.currentStep(player) == "steal"
end

-- Publie (ou retire) la position du mannequin selon l'étape en cours. Affichage seulement.
local function refreshAttribute(player: Player)
	player:SetAttribute("TutorialDummy", if onStealStep(player) then dummyPosition(player) else nil)
end

local function clearCarry(player: Player)
	states[player] = nil
	MovementService.clearMultiplier(player, "tutorialCarry")
	-- Les attributs d'affichage du port sont partagés avec le vrai vol : on ne les efface que s'ils sont ceux du mannequin.
	if player:GetAttribute("TutorialCarry") == true then
		player:SetAttribute("CarriedItemId", nil)
		player:SetAttribute("CarryUntil", nil)
		player:SetAttribute("TutorialCarry", nil)
	end
end

local function distanceToDummy(player: Player): number
	local root, position = getRoot(player), dummyPosition(player)
	return if root ~= nil and position ~= nil then (root.Position - position).Magnitude else 0 / 0
end

local function handleBegin(player: Player)
	if
		states[player] ~= nil
		or not onStealStep(player)
		or not isAlive(player)
		or not MovementGuard.checkNow(player)
	then
		return
	end
	if player:GetAttribute("CarriedItemId") ~= nil then
		return -- porte déjà une vraie relique volée : pas de mannequin en même temps
	end
	-- Écrit en positif : une distance NaN refuse.
	if not (distanceToDummy(player) <= Settings.Steal.range) then
		notify(player, "err.tooFar")
		return
	end
	states[player] = { phase = "hold", startedAt = os.clock(), expiresAt = 0, character = player.Character }
end

local function handleCommit(player: Player)
	local state = states[player]
	if state == nil or state.phase ~= "hold" then
		return
	end
	local elapsed = os.clock() - state.startedAt
	if
		elapsed < Settings.Steal.holdSeconds - Settings.Steal.holdTolerance
		or elapsed > Settings.Steal.attemptMaxAge
	then
		states[player] = nil
		notify(player, "err.steal.early")
		return
	end
	if
		not onStealStep(player)
		or not isAlive(player)
		or not MovementGuard.checkNow(player)
		or not (distanceToDummy(player) <= Settings.Steal.range + 2)
	then
		states[player] = nil
		return
	end
	local now = os.clock()
	state.phase, state.startedAt, state.expiresAt = "carry", now, now + Settings.Steal.carrySeconds
	MovementService.setMultiplier(player, "tutorialCarry", Settings.Steal.carrySpeedFactor)
	-- Mêmes attributs d'affichage que le vrai port : l'interface montre la relique portée et le compte à rebours.
	player:SetAttribute("CarriedItemId", Tutorial.PedestalItem) -- la relique du socle, la même que celle qui arrivera dans le musée
	player:SetAttribute("CarryUntil", workspace:GetServerTimeNow() + Settings.Steal.carrySeconds)
	player:SetAttribute("TutorialCarry", true)
	notify(player, "ok.stealGrabbed")
end

local function handleCancel(player: Player)
	local state = states[player]
	if state ~= nil and state.phase == "hold" then
		states[player] = nil
	end
end

local function handleRequest(player: Player, action: any)
	local clock = os.clock()
	if clock - (lastRequest[player] or -math.huge) < THROTTLE and action ~= "cancel" then
		return
	end
	lastRequest[player] = clock
	if action == "begin" then
		handleBegin(player)
	elseif action == "commit" then
		handleCommit(player)
	elseif action == "cancel" then
		handleCancel(player)
	end
end

-- Livraison : la dernière position VALIDÉE par le garde de mouvement est dans SON musée (un téléport juste avant ne passe pas).
local function canDeliver(player: Player): boolean
	if not MovementGuard.checkNow(player) then
		return false
	end
	local verified = MovementGuard.getVerifiedPosition(player)
	return verified ~= nil
		and MuseumService.isPointInsideOwnMuseum(player, verified)
		and MuseumService.isInsideOwnMuseum(player)
end

local function finish(player: Player)
	clearCarry(player)
	local data = DataService.get(player)
	if data ~= nil and not data.tutorial.rewardGiven then
		-- La marque et le versement dans la même section sans yield : jamais deux récompenses.
		if EconomyService.add(player, Tutorial.StealReward) then
			data.tutorial.rewardGiven = true
			-- La relique volée arrive vraiment dans le musée (une seule fois, avec la marque ci-dessus). Musée plein : pas de relique, les pièces suffisent.
			if MuseumService.addRelic(player, Tutorial.PedestalItem, nil) ~= nil then
				EconomyService.refreshIncome(player)
			end
		end
	end
	TutorialService.complete(player, "steal")
	refreshAttribute(player)
	notify(player, "ok.tutorialDone")
end

local function sweep()
	local clock = os.clock()
	for player, state in states do
		local ok = pcall(function()
			-- Joueur parti, nouveau personnage, mort, ou tutoriel passé pendant le maintien ou le port : tout s'arrête.
			if
				player.Parent ~= Players
				or player.Character ~= state.character
				or not isAlive(player)
				or not onStealStep(player)
			then
				clearCarry(player)
			elseif state.phase == "hold" then
				if
					clock - state.startedAt > Settings.Steal.attemptMaxAge
					or not (distanceToDummy(player) <= Settings.Steal.range + 2)
				then
					states[player] = nil
				end
			elseif clock >= state.expiresAt then
				clearCarry(player)
				notify(player, "err.tutorial.expired")
			elseif clock - state.startedAt >= Settings.Steal.minCarrySeconds and canDeliver(player) then
				finish(player)
			end
		end)
		if not ok then
			clearCarry(player)
		end
	end
end

-- À appeler après Remotes.create(), MuseumService.init() et TutorialService.init().
function TutorialDummyService.init()
	notifyRemote = Remotes.get(Remotes.Names.Notify)
	Remotes.get(Remotes.Names.TutorialDummy).OnServerEvent:Connect(handleRequest)
	-- « Maison » est refusé pendant le port : sinon on se téléporterait directement dans son musée.
	MuseumService.addHomeBlocker(function(player)
		local state = states[player]
		return state ~= nil and state.phase == "carry"
	end)
	DataService.onLoaded(function(player)
		refreshAttribute(player)
		player:GetAttributeChangedSignal("TutorialStep"):Connect(function()
			if states[player] ~= nil and not onStealStep(player) then
				clearCarry(player) -- étape du vol quittée (ou sautée) pendant le port : plus de relique d'entraînement à porter
			end
			refreshAttribute(player)
		end)
	end)
	Players.PlayerRemoving:Connect(function(player)
		states[player] = nil
		lastRequest[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(Settings.Steal.sweepInterval)
			if next(states) ~= nil then
				sweep()
			end
		end
	end)
end

return TutorialDummyService
