--!strict

-- Musées : données (quelle relique est dans quelle vitrine) et affichage. Les 12 musées sont préconstruits dans
-- Workspace.Museums ; le serveur assigne le premier libre à chaque joueur et écrit sur chaque socle les attributs
-- OwnerUserId, ItemId, MutationId, Locked. Les attributs sont la seule vérité pour l'AFFICHAGE : les clients créent
-- eux-mêmes le modèle de relique à partir d'eux (MuseumView). Le serveur ne les relit JAMAIS pour décider (vol,
-- revenu, achat) : il lit data.relics. Aucune information de paiement dans ces attributs (ils sont publics).
-- Les fonctions *Data travaillent sur la table de sauvegarde (pures, testables) ; les autres prennent un Player.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local RelicInfo = require(ReplicatedStorage.Shared.RelicInfo)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local DataService = require(script.Parent.DataService)

local SPAWN_LIFT = Vector3.new(0, 4, 0) -- le personnage apparaît un peu au-dessus du point d'apparition

local MuseumService = {}

local museumsFolder: Folder? = nil
local assigned: { [Player]: Model } = {}
local started = false
-- Nombre de socles réellement présents dans les musées : on ne place jamais une relique sans socle (invisible, involable).
local displaySlots: number = math.huge
-- Joueurs en train de partir : empêche d'assigner un musée à quelqu'un qui est déjà parti (clés faibles).
local leaving: { [Player]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local lastHome: { [Player]: number } = {}

local function usableSlots(data: DataService.PlayerData): number
	return math.min(data.slots, displaySlots)
end

-- Première vitrine libre parmi celles débloquées et affichables, nil si le musée est plein.
function MuseumService.findFreeSlot(data: DataService.PlayerData): number?
	local used: { [number]: boolean } = {}
	for _, record in data.relics do
		if record.slot ~= nil then
			used[record.slot] = true
		end
	end
	for slot = 1, usableSlots(data) do
		if not used[slot] then
			return slot
		end
	end
	return nil
end

-- Revenu par seconde de toutes les reliques posées en vitrine utilisable. Les reliques sans vitrine ne rapportent rien.
function MuseumService.getIncomeData(data: DataService.PlayerData): number
	local total = 0
	local limit = usableSlots(data)
	for _, record in data.relics do
		if record.slot ~= nil and record.slot >= 1 and record.slot <= limit then
			total += RelicInfo.getIncome(record.item, record.mutation) or 0
		end
	end
	return total
end

-- Revenu par seconde du joueur, 0 si son profil n'est pas chargé.
function MuseumService.getIncome(player: Player): number
	local data = DataService.get(player)
	return if data then MuseumService.getIncomeData(data) else 0
end

-- Le joueur a un musée assigné (condition pour acheter : sinon la relique serait invisible et involable).
function MuseumService.hasMuseum(player: Player): boolean
	return assigned[player] ~= nil
end

local function getPedestals(model: Model): { Instance }
	local folder = model:FindFirstChild("Pedestals")
	return if folder then folder:GetChildren() else {}
end

local function setSignText(model: Model, text: string)
	local sign = model:FindFirstChild("Sign")
	local label = sign and sign:FindFirstChild("Owner", true)
	if label ~= nil and label:IsA("TextLabel") then
		label.Text = text
	end
end

-- Assigne le premier musée libre au joueur (une seule fois) et l'y fait apparaître.
function MuseumService.assign(player: Player)
	if assigned[player] ~= nil or museumsFolder == nil or leaving[player] then
		return
	end
	local free: { Model } = {}
	for _, child in museumsFolder:GetChildren() do
		local owner = child:GetAttribute("OwnerUserId")
		if child:IsA("Model") and (owner == nil or owner == 0) then
			table.insert(free, child)
		end
	end
	table.sort(free, function(a, b)
		return a.Name < b.Name
	end)
	local model = free[1]
	if model == nil then
		warn(`[MuseumService] aucun musée libre pour {player.Name}`)
		return
	end

	model:SetAttribute("OwnerUserId", player.UserId)
	for _, pedestal in getPedestals(model) do
		pedestal:SetAttribute("OwnerUserId", player.UserId)
	end
	setSignText(model, player.DisplayName)
	assigned[player] = model

	local spawn = model:FindFirstChild("Spawn")
	if spawn ~= nil and spawn:IsA("SpawnLocation") then
		player.RespawnLocation = spawn
		-- Personnage déjà présent (joueur arrivé avant le démarrage du service) : on l'y amène.
		if player.Character ~= nil then
			player.Character:PivotTo(spawn.CFrame + SPAWN_LIFT)
		end
	end
end

-- Libère le musée du joueur : plus de propriétaire, socles vidés. La sauvegarde n'est pas touchée.
-- Idempotent ; protégé pour qu'une erreur sur un socle ne laisse pas le reste en l'état.
local function release(player: Player)
	local model = assigned[player]
	lastHome[player] = nil
	if model == nil then
		return
	end
	assigned[player] = nil
	local ok, err = pcall(function()
		for _, pedestal in getPedestals(model) do
			pedestal:SetAttribute("OwnerUserId", 0)
			pedestal:SetAttribute("ItemId", nil)
			pedestal:SetAttribute("MutationId", nil)
			pedestal:SetAttribute("Locked", nil)
		end
		setSignText(model, "")
	end)
	if not ok then
		warn(`[MuseumService] libération partielle du musée de {player.Name} : {err}`)
	end
	model:SetAttribute("OwnerUserId", 0) -- en dernier, hors pcall : le musée redevient assignable quoi qu'il arrive
end

-- Réécrit les attributs de tous les socles du joueur depuis sa sauvegarde.
function MuseumService.refreshDisplay(player: Player)
	local model = assigned[player]
	local data = DataService.get(player)
	if model == nil or data == nil then
		return
	end
	local bySlot: { [number]: DataService.RelicRecord } = {}
	for _, record in data.relics do
		if record.slot ~= nil then
			bySlot[record.slot] = record
		end
	end
	for _, pedestal in getPedestals(model) do
		local slot = pedestal:GetAttribute("Slot")
		-- On n'écrit que sur les socles qui appartiennent bien à ce joueur (garde contre un préfabriqué mal construit).
		if type(slot) == "number" and pedestal:GetAttribute("OwnerUserId") == player.UserId then
			local record = bySlot[slot]
			pedestal:SetAttribute("ItemId", if record then record.item else nil)
			pedestal:SetAttribute("MutationId", if record then record.mutation else nil)
			pedestal:SetAttribute("Locked", slot > data.slots)
		end
	end
end

-- La vitrine est débloquée ET dispose d'un socle affichable.
function MuseumService.canUseSlot(data: DataService.PlayerData, slot: number): boolean
	return slot >= 1 and slot <= usableSlots(data)
end

-- Seule fonction qui retire une relique de la sauvegarde (vente aujourd'hui, vol et échange demain), pour que les
-- invariants (affichage mis à jour, une seule voie) ne soient pas dispersés. Rend true si la relique existait.
function MuseumService.removeRelic(player: Player, relicId: string): boolean
	local data = DataService.get(player)
	if data == nil or data.relics[relicId] == nil then
		return false
	end
	data.relics[relicId] = nil
	MuseumService.refreshDisplay(player)
	return true
end

-- Pose une nouvelle relique dans la première vitrine libre. Rend son identifiant, ou nil et une clé d'erreur.
function MuseumService.addRelic(player: Player, itemId: string, mutationId: string?): (string?, string?)
	local data = DataService.get(player)
	if data == nil or RelicInfo.getItem(itemId) == nil then
		return nil, "err.tryAgain"
	end
	if mutationId ~= nil and RelicInfo.getMutation(mutationId) == nil then
		return nil, "err.tryAgain"
	end
	local slot = MuseumService.findFreeSlot(data)
	if slot == nil then
		return nil, "err.museumFull"
	end
	local relicId = HttpService:GenerateGUID(false)
	data.relics[relicId] = { item = itemId, mutation = mutationId, slot = slot }
	MuseumService.refreshDisplay(player)
	return relicId, nil
end

-- Bouton « Maison » : ramène le personnage vivant au point d'apparition de son musée (cadence limitée).
local function goHome(player: Player)
	local clock = os.clock()
	if clock - (lastHome[player] or -math.huge) < Settings.Museum.homeCooldown then
		return
	end
	lastHome[player] = clock
	local model = assigned[player]
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local spawn = model and model:FindFirstChild("Spawn")
	if character == nil or humanoid == nil or humanoid.Health <= 0 or spawn == nil or not spawn:IsA("BasePart") then
		return
	end
	character:PivotTo(spawn.CFrame + SPAWN_LIFT)
end

-- À appeler avant DataService.start() : affiche le musée dès que le profil est chargé, le libère à la fin de session
-- (y compris session volée ou arrêt du serveur, où PlayerRemoving vient plus tard), et branche le bouton « Maison ».
function MuseumService.init()
	DataService.onLoaded(function(player)
		MuseumService.assign(player)
		MuseumService.refreshDisplay(player)
	end)
	DataService.onRemoving(release)
	Remotes.get(Remotes.Names.GoHome).OnServerEvent:Connect(goHome)
end

-- À appeler avant DataService.start() : l'assignation doit précéder l'apparition du personnage.
function MuseumService.start()
	if started then
		return
	end
	started = true
	local folder = workspace:WaitForChild("Museums", 10)
	assert(folder, "MuseumService: Workspace.Museums introuvable")
	museumsFolder = folder :: Folder

	-- Contrôle de la carte : assez de musées, et nombre de socles utilisables (jamais de relique sans socle).
	local museumCount = 0
	for _, child in folder:GetChildren() do
		if child:IsA("Model") then
			museumCount += 1
			local pedestals = #getPedestals(child)
			displaySlots = math.min(displaySlots, pedestals)
		end
	end
	if museumCount < Settings.Museum.count then
		warn(`[MuseumService] {museumCount} musées préconstruits, {Settings.Museum.count} attendus`)
	end

	Players.PlayerAdded:Connect(MuseumService.assign)
	Players.PlayerRemoving:Connect(function(player)
		leaving[player] = true
		release(player)
	end)
	for _, player in Players:GetPlayers() do
		MuseumService.assign(player)
	end
end

return MuseumService
