--!strict

-- Musées : données (quelle relique est dans quelle vitrine) et affichage. Les 11 musées de joueurs (+ 1 musée de Services, attribut Services = true) sont préconstruits dans
-- Workspace.Museums ; le serveur assigne le premier libre à chaque joueur et écrit sur chaque socle les attributs
-- OwnerUserId, ItemId, MutationId, Locked. Les attributs sont la seule vérité pour l'AFFICHAGE : les clients créent
-- eux-mêmes le modèle de relique à partir d'eux (MuseumView). Le serveur ne les relit JAMAIS pour décider (vol,
-- revenu, achat) : il lit data.relics. Aucune information de paiement dans ces attributs (ils sont publics).
-- Les fonctions *Data travaillent sur la table de sauvegarde (pures, testables) ; les autres prennent un Player.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CodexRules = require(ReplicatedStorage.Shared.CodexRules)
local Wings = require(ReplicatedStorage.Shared.Config.Wings)
local ProductRules = require(ReplicatedStorage.Shared.ProductRules)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local RelicInfo = require(ReplicatedStorage.Shared.RelicInfo)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local VaultRules = require(ReplicatedStorage.Shared.VaultRules)
local MuseumLayout = require(ReplicatedStorage.Shared.MuseumLayout)
local DataService = require(script.Parent.DataService)
local MovementGuard = require(script.Parent.MovementGuard)
local MovementService = require(script.Parent.MovementService)

local SPAWN_LIFT = Vector3.new(0, 4, 0) -- le personnage apparaît un peu au-dessus du point d'apparition

local MuseumService = {}

local museumsFolder: Folder? = nil
local assigned: { [Player]: Model } = {}
local started = false
-- Nombre de socles réellement présents dans les musées : on ne place jamais une relique sans socle (invisible, involable).
local displaySlots: number = MuseumLayout.capacity
-- Idem pour les socles de coffre (0 tant que la salle n'est pas construite : aucun déplacement vers un coffre inexistant).
local displayVaults: number = math.huge
-- Joueurs en train de partir : empêche d'assigner un musée à quelqu'un qui est déjà parti (clés faibles).
local leaving: { [Player]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local lastHome: { [Player]: number } = {}
local lockedRelics: { [string]: boolean } = {}
-- Raisons de refuser « Maison » (ex. un voleur qui porte une relique ne peut pas se téléporter dans son musée pour la livrer).
local homeBlockers: { (Player) -> boolean | string } = {}
local notifyRemote: RemoteEvent

-- Vitrines débloquées : celles de départ et du Rebirth (data.slots) plus celles d'un passe, dans la limite du maximum du jeu.
local function unlockedSlots(data: DataService.PlayerData): number
	return math.min(data.slots + ProductRules.extraSlots(data.passes), Settings.Museum.maxSlots)
end

local function usableSlots(data: DataService.PlayerData): number
	return math.min(unlockedSlots(data), displaySlots)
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

-- Coffre utilisable : possédé (départ + achetés) ET doté d'un socle construit.
local function usableVault(data: DataService.PlayerData, slot: number): boolean
	return VaultRules.isUsable(slot, data.extraVaults + ProductRules.extraVaults(data.passes))
		and slot - Settings.Vault.vaultBase <= displayVaults
end

-- Premier coffre libre parmi ceux utilisables, nil si tous sont pris.
function MuseumService.findFreeVault(data: DataService.PlayerData): number?
	local used: { [number]: boolean } = {}
	for _, record in data.relics do
		if record.slot ~= nil then
			used[record.slot] = true
		end
	end
	for index = 1, Settings.Vault.maxVaults do
		local slot = VaultRules.toSlot(index)
		if usableVault(data, slot) and not used[slot] then
			return slot
		end
	end
	return nil
end

-- Nombre de vitrines libres (débloquées et affichables) : sert à savoir combien de reliques gagnées peuvent être posées tout de suite.
function MuseumService.freeSlotCount(data: DataService.PlayerData): number
	local used = 0
	local limit = usableSlots(data)
	for _, record in data.relics do
		if record.slot ~= nil and record.slot >= 1 and record.slot <= limit then
			used += 1
		end
	end
	return math.max(0, limit - used)
end

-- Revenu par seconde de toutes les reliques posées en vitrine utilisable (100 %) ou en coffre utilisable (part réduite).
-- Les reliques sans emplacement ne rapportent rien.
function MuseumService.getIncomeData(data: DataService.PlayerData): number
	local total = 0
	local limit = usableSlots(data)
	local wingBonus = CodexRules.bonuses(data.codex) -- le bonus de set d'une Aile ne vaut que pour SES reliques
	local function income(record: DataService.RelicRecord): number
		local base = RelicInfo.getIncome(record.item, record.mutation) or 0
		local item = RelicInfo.getItem(record.item)
		return base * (1 + (if item then wingBonus[item.wing] or 0 else 0))
	end
	for _, record in data.relics do
		local slot = record.slot
		if slot ~= nil then
			if slot >= 1 and slot <= limit then
				total += income(record)
			elseif usableVault(data, slot) then
				total += income(record) * VaultRules.incomeFactor(slot)
			end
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
		if child:IsA("Model") and child:GetAttribute("Services") ~= true and (owner == nil or owner == 0) then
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
			local destination = spawn.CFrame + SPAWN_LIFT
			player.Character:PivotTo(destination)
			MovementGuard.noteTeleport(player, destination) -- la référence du garde est la destination SERVEUR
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
			pedestal:SetAttribute("Stolen", nil)
			-- Socles construits à la demande (Rebirth) : détruits, le musée suivant repart de ses 6 vitrines.
			local slot = pedestal:GetAttribute("Slot")
			if type(slot) == "number" and slot > Settings.Museum.startingSlots and not VaultRules.isVaultSlot(slot) then
				pedestal:Destroy()
			end
		end
		setSignText(model, "")
		-- Étages construits à la demande (6 socles chacun) et leurs ascenseurs : détruits, le musée suivant repart de son rez-de-chaussée.
		for _, name in { "UpperFloors", "Elevators" } do
			local built = model:FindFirstChild(name)
			if built ~= nil then
				built:Destroy()
			end
		end
		model:SetAttribute("FloorCount", nil)
	end)
	if not ok then
		warn(`[MuseumService] libération partielle du musée de {player.Name} : {err}`)
	end
	model:SetAttribute("OwnerUserId", 0) -- en dernier, hors pcall : le musée redevient assignable quoi qu'il arrive
end

-- ÉTAGES : un étage = 6 socles (MuseumLayout). Quand des socles au-delà du 6e sont débloqués, le serveur construit l'étage suivant au-dessus du sol d'origine (dalle, murs, ascenseur) ; tout est
-- fait ici, côté serveur, à partir du sol et des murs du musée (même matière et mêmes couleurs). Les étages et ascenseurs vivent dans les dossiers « UpperFloors » et « Elevators » du musée,
-- détruits à la libération. L'attribut FloorCount du musée dit combien d'étages existent (affichage et ascenseur).
local ELEVATOR_COOLDOWN = 1 -- secondes entre deux trajets d'un même joueur
local ELEVATOR_CARRY_COOLDOWN = 4 -- … et d'un voleur qui PORTE une relique (il doit pouvoir redescendre, mais pas changer d'étage chaque seconde pour semer le filet)
local ELEVATOR_RANGE = 14 -- distance max joueur - plaque pour l'utiliser (revérifiée par le serveur)
local lastElevator: { [Player]: number } = {}

local function useElevator(player: Player, pad: BasePart, direction: number)
	local clock = os.clock()
	local carrying = player:GetAttribute("CarriedItemId") ~= nil
	if
		clock - (lastElevator[player] or -math.huge)
		< (if carrying then ELEVATOR_CARRY_COOLDOWN else ELEVATOR_COOLDOWN)
	then
		return
	end
	if MovementService.isStunned(player) then
		return -- un voleur étourdi par le filet ne s'échappe pas par l'ascenseur
	end
	lastElevator[player] = clock
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if character == nil or humanoid == nil or humanoid.Health <= 0 or root == nil or not root:IsA("BasePart") then
		return
	end
	-- Écrit en positif : une distance NaN refuse.
	if not ((root.Position - pad.Position).Magnitude <= ELEVATOR_RANGE) then
		return
	end
	local folder = pad.Parent
	local model = folder and folder.Parent
	local count = model and model:GetAttribute("FloorCount")
	local from = pad:GetAttribute("Floor")
	if type(count) ~= "number" or type(from) ~= "number" or folder == nil then
		return
	end
	local target = from + direction
	if target < 1 or target > count then
		return
	end
	local targetPad = folder:FindFirstChild("Pad_" .. target)
	if targetPad == nil or not targetPad:IsA("BasePart") then
		return
	end
	local destination = CFrame.new(targetPad.Position + Vector3.new(0, 4, 0)) * character:GetPivot().Rotation
	character:PivotTo(destination)
	MovementGuard.noteTeleport(player, destination) -- téléportation voulue par le serveur : référence = destination SERVEUR
end

-- Plaque d'ascenseur d'un étage : un disque lumineux avec le numéro de l'étage et deux invites (Monter / Descendre, textes mis dans la langue du joueur par le client).
local function buildPad(model: Model, floorRoot: BasePart, floorIndex: number)
	local folder = model:FindFirstChild("Elevators")
	if folder == nil then
		folder = Instance.new("Folder")
		folder.Name = "Elevators"
		folder.Parent = model
	end
	if (folder :: Instance):FindFirstChild("Pad_" .. floorIndex) ~= nil then
		return
	end
	local offset = MuseumLayout.floorOffset(floorIndex)
	local pad = Instance.new("Part")
	pad.Name = "Pad_" .. floorIndex
	pad.Shape = Enum.PartType.Cylinder
	pad.Size = Vector3.new(0.6, 7, 7)
	pad.Anchored = true
	pad.CanCollide = true
	pad.Material = Enum.Material.Neon
	pad.Color = Color3.fromRGB(60, 200, 180)
	pad.Transparency = 0.15
	pad.CFrame = floorRoot.CFrame
		* CFrame.new(-(floorRoot.Size.X / 2) + 7, offset + floorRoot.Size.Y / 2 + 0.3, -(floorRoot.Size.Z / 2) + 7)
		* CFrame.Angles(0, 0, math.pi / 2)
	pad:SetAttribute("Floor", floorIndex)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(70, 40)
	gui.StudsOffset = Vector3.new(0, 4.5, 0)
	gui.MaxDistance = 60
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBlack
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.2
	label.Text = "▲ " .. floorIndex .. " ▼"
	label.Parent = gui
	gui.Parent = pad
	for _, spec in
		{
			{ name = "ElevatorUp", key = Enum.KeyCode.E, direction = 1, y = 0 },
			{ name = "ElevatorDown", key = Enum.KeyCode.Q, direction = -1, y = 50 },
		}
	do
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = spec.name
		prompt.ActionText = if spec.direction == 1 then "Up" else "Down"
		prompt.ObjectText = ""
		prompt.KeyboardKeyCode = spec.key
		prompt.HoldDuration = 0.25
		prompt.MaxActivationDistance = 10
		prompt.RequiresLineOfSight = false
		prompt.UIOffset = Vector2.new(0, spec.y)
		prompt.Enabled = false -- activée par refreshElevators selon les étages existants
		prompt.Parent = pad
		prompt.Triggered:Connect(function(who: Player)
			useElevator(who, pad, spec.direction)
		end)
	end
	pad.Parent = folder
end

-- Monter n'existe que s'il y a un étage au-dessus, Descendre que si on n'est pas au rez-de-chaussée.
local function refreshElevators(model: Model)
	local folder = model:FindFirstChild("Elevators")
	local count = model:GetAttribute("FloorCount")
	if folder == nil or type(count) ~= "number" then
		return
	end
	for _, pad in folder:GetChildren() do
		local floorIndex = pad:GetAttribute("Floor")
		local up = pad:FindFirstChild("ElevatorUp")
		local down = pad:FindFirstChild("ElevatorDown")
		if type(floorIndex) == "number" and up ~= nil and down ~= nil then
			(up :: ProximityPrompt).Enabled = floorIndex < count;
			(down :: ProximityPrompt).Enabled = floorIndex > 1
		end
	end
end

-- Construit l'étage `floorIndex` (2, 3...) : dalle, quatre murs, à la hauteur MuseumLayout.floorOffset. Les socles et l'ascenseur sont ajoutés à part.
local function buildFloor(model: Model, floorRoot: BasePart, floorIndex: number)
	local folder = model:FindFirstChild("UpperFloors")
	if folder == nil then
		folder = Instance.new("Folder")
		folder.Name = "UpperFloors"
		folder.Parent = model
	end
	if (folder :: Instance):FindFirstChild("Floor_" .. floorIndex) ~= nil then
		return
	end
	local offset = MuseumLayout.floorOffset(floorIndex)
	local group = Instance.new("Model")
	group.Name = "Floor_" .. floorIndex
	local slab = floorRoot:Clone()
	slab.Name = "Slab"
	slab.CFrame = floorRoot.CFrame * CFrame.new(0, offset, 0)
	slab.Parent = group
	local wallHeight = 18.9
	for _, name in { "WallLeft", "WallRight" } do
		local source = model:FindFirstChild(name)
		if source ~= nil and source:IsA("BasePart") then
			wallHeight = source.Size.Y
			local wall = source:Clone()
			wall.CFrame = source.CFrame + Vector3.new(0, offset, 0)
			wall.Parent = group
		end
	end
	-- Murs avant et arrière PLEINS (les étages n'ont ni porte sur la plaza ni salle de coffres) : pris dans l'orientation du sol, avec l'aspect du mur du fond du rez-de-chaussée.
	local look = model:FindFirstChild("BackWall")
	for _, side in { -1, 1 } do
		local wall: BasePart
		if look ~= nil and look:IsA("BasePart") then
			wall = look:Clone()
		else
			wall = Instance.new("Part")
			wall.Anchored = true
		end
		wall.Size = Vector3.new(floorRoot.Size.X, wallHeight, 1.4)
		wall.CFrame = floorRoot.CFrame
			* CFrame.new(0, offset + floorRoot.Size.Y / 2 + wallHeight / 2, side * (floorRoot.Size.Z / 2 + 0.7))
		wall.Parent = group
	end
	group.Parent = folder
end

local function buildFloors(model: Model, floorRoot: BasePart, count: number)
	local built = model:GetAttribute("FloorCount")
	local current = if type(built) == "number" then built else 1
	for floorIndex = current + 1, count do
		buildFloor(model, floorRoot, floorIndex)
	end
	if count > current then
		model:SetAttribute("FloorCount", count)
	elseif type(built) ~= "number" then
		model:SetAttribute("FloorCount", current)
	end
	local total = model:GetAttribute("FloorCount")
	if type(total) == "number" and total >= 2 then
		for floorIndex = 1, total do
			buildPad(model, floorRoot, floorIndex)
		end
	end
	refreshElevators(model)
end

-- Construit les étages et les socles de vitrine manquants du musée du joueur, jusqu'à data.slots + passes (+2 par Rebirth). Un socle est un clone du premier, posé selon MuseumLayout (étage
-- puis place sur l'étage) ; ses attributs sont écrits AVANT le parentage pour que les clients le voient complet.
function MuseumService.ensurePedestals(player: Player)
	local model = assigned[player]
	local data = DataService.get(player)
	local folder = model and model:FindFirstChild("Pedestals")
	local floor = model and model:FindFirstChild("Floor")
	local template = folder and folder:FindFirstChild("Slot_1")
	if data == nil or folder == nil or floor == nil or template == nil or not floor:IsA("BasePart") then
		return
	end
	local unlocked = math.min(unlockedSlots(data), MuseumLayout.capacity)
	buildFloors(model :: Model, floor, MuseumLayout.floorsFor(unlocked))
	-- MuseumLayout est dans le repère du sol d'origine ; un musée allongé a son sol plus profond et le centre du sol a reculé de la moitié du gain : on le compense (le bord avant ne bouge pas).
	local centerShift = (floor.Size.Z - Settings.Museum.baseFloorDepth * Settings.Museum.scale) / 2
	for slot = Settings.Museum.startingSlots + 1, unlocked do
		local position = MuseumLayout.position(slot)
		local floorIndex = MuseumLayout.floorOf(slot)
		if position ~= nil and floorIndex ~= nil and folder:FindFirstChild("Slot_" .. slot) == nil then
			local pedestal = template:Clone()
			pedestal.Name = "Slot_" .. slot
			pedestal:SetAttribute("Slot", slot)
			pedestal:SetAttribute("OwnerUserId", player.UserId)
			pedestal:SetAttribute("ItemId", nil)
			pedestal:SetAttribute("MutationId", nil)
			pedestal:SetAttribute("Stolen", nil)
			pedestal:SetAttribute("Locked", nil);
			(pedestal :: BasePart).CFrame = floor.CFrame
				* CFrame.new(
					position.X,
					MuseumLayout.floorOffset(floorIndex) + 2 * Settings.Museum.scale,
					position.Y - centerShift
				)
			pedestal.Parent = folder
		end
	end
end

-- Réécrit les attributs de tous les socles du joueur depuis sa sauvegarde.
function MuseumService.refreshDisplay(player: Player)
	local model = assigned[player]
	local data = DataService.get(player)
	if data ~= nil then
		-- Catalogue publié pour l'affichage (liste des items découverts et bonus de revenu) ; le serveur ne le relit jamais.
		player:SetAttribute("Codex", CodexRules.encode(data.codex))
		local bonuses = CodexRules.bonuses(data.codex)
		for _, wing in Wings.List do
			local previous = player:GetAttribute("CodexBonus_" .. wing.id)
			local bonus = bonuses[wing.id] or 0
			player:SetAttribute("CodexBonus_" .. wing.id, bonus)
			-- Un set de plus vient d'être complété : message de félicitation (la première publication, à l'arrivée, ne compte pas).
			if type(previous) == "number" and bonus > previous then
				Remotes.get(Remotes.Names.Milestone):FireClient(player, "codexSet", wing.id, bonus)
			end
		end
	end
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
			pedestal:SetAttribute(
				"Locked",
				if VaultRules.isVaultSlot(slot) then not usableVault(data, slot) else slot > unlockedSlots(data)
			)
		end
	end
end

-- Verrous de relique, en mémoire serveur (volontairement pas dans la sauvegarde : après un plantage, une relique est
-- simplement libre chez son propriétaire). Une relique verrouillée est visée ou volée : ni vente, ni retrait, ni
-- Rebirth ou échange. Le verrou est posé et levé par StealService ; les autres systèmes ne font que le consulter.
function MuseumService.lockRelic(relicId: string)
	lockedRelics[relicId] = true
end

function MuseumService.unlockRelic(relicId: string)
	lockedRelics[relicId] = nil
end

function MuseumService.isLocked(relicId: string): boolean
	return lockedRelics[relicId] == true
end

-- La vitrine est débloquée ET dispose d'un socle affichable (les coffres ne sont PAS des vitrines : voir slotInUse).
function MuseumService.canUseSlot(data: DataService.PlayerData, slot: number): boolean
	return slot >= 1 and slot <= usableSlots(data)
end

-- Vitrine OU coffre utilisable : l'emplacement existe et peut contenir légitimement une relique du joueur.
function MuseumService.slotInUse(data: DataService.PlayerData, slot: number): boolean
	return MuseumService.canUseSlot(data, slot) or usableVault(data, slot)
end

-- Déplace une relique vers un emplacement (fonction pure, une seule écriture : jamais perdue ni dupliquée). Refuse si la
-- relique n'existe pas, si la destination est inutilisable ou déjà occupée.
function MuseumService.moveData(data: DataService.PlayerData, relicId: string, toSlot: number): boolean
	local record = data.relics[relicId]
	if record == nil or record.slot == toSlot or not MuseumService.slotInUse(data, toSlot) then
		return false
	end
	for _, other in data.relics do
		if other.slot == toSlot then
			return false
		end
	end
	record.slot = toSlot
	return true
end

-- Déplacement pour un joueur connecté : met à jour l'affichage de ses socles.
function MuseumService.moveRelic(player: Player, relicId: string, toSlot: number): boolean
	local data = DataService.get(player)
	if data == nil or lockedRelics[relicId] or not MuseumService.moveData(data, relicId, toSlot) then
		return false
	end
	MuseumService.refreshDisplay(player)
	return true
end

-- Seule fonction qui retire une relique de la sauvegarde (vente aujourd'hui, vol et échange demain), pour que les
-- invariants (affichage mis à jour, une seule voie) ne soient pas dispersés. Rend true si la relique existait.
function MuseumService.removeRelic(player: Player, relicId: string): boolean
	local data = DataService.get(player)
	if data == nil or data.relics[relicId] == nil or lockedRelics[relicId] then
		return false -- inexistante, ou verrouillée par un vol en cours : on ne la retire pas
	end
	data.relics[relicId] = nil
	MuseumService.refreshDisplay(player)
	return true
end

-- Retire plusieurs reliques de la sauvegarde d'un coup, sans toucher à l'affichage (le Rebirth rafraîchit une seule fois, après
-- TOUTES ses mutations). Tout ou rien : si l'une est verrouillée ou inconnue, rien n'est retiré.
function MuseumService.removeManyData(data: DataService.PlayerData, relicIds: { string }): boolean
	for _, relicId in relicIds do
		if data.relics[relicId] == nil or lockedRelics[relicId] then
			return false
		end
	end
	for _, relicId in relicIds do
		data.relics[relicId] = nil
	end
	return true
end

-- Transfert d'une relique d'une sauvegarde à l'autre (fonction pure, testable). Retrait et ajout dans une seule section
-- SANS yield : la relique ne peut être ni perdue ni dupliquée. Refuse si le destinataire n'a pas de vitrine libre.
function MuseumService.transferData(
	fromData: DataService.PlayerData,
	toData: DataService.PlayerData,
	relicId: string
): (boolean, string?)
	local record = fromData.relics[relicId]
	if record == nil or toData.relics[relicId] ~= nil or fromData == toData then
		return false, "err.tryAgain"
	end
	local slot = MuseumService.findFreeSlot(toData)
	if slot == nil then
		return false, "err.museumFull"
	end
	fromData.relics[relicId] = nil
	toData.relics[relicId] = { item = record.item, mutation = record.mutation, slot = slot }
	CodexRules.discover(toData.codex, record.item)
	return true, nil
end

-- Livraison d'une relique volée : transfert victime vers voleur, puis affichage des deux musées.
function MuseumService.transferRelic(from: Player, to: Player, relicId: string): (boolean, string?)
	local fromData = DataService.get(from)
	local toData = DataService.get(to)
	if fromData == nil or toData == nil then
		return false, "err.tryAgain"
	end
	local ok, errorKey = MuseumService.transferData(fromData, toData, relicId)
	if ok then
		MuseumService.refreshDisplay(from)
		MuseumService.refreshDisplay(to)
	end
	return ok, errorKey
end

local function findPedestal(model: Model, slot: number): Instance?
	local folder = model:FindFirstChild("Pedestals")
	return folder and folder:FindFirstChild("Slot_" .. slot)
end

-- Sol du musée du joueur (repère pour les décors et le mannequin du tutoriel), nil s'il n'a pas de musée.
function MuseumService.getFloor(player: Player): BasePart?
	local model = assigned[player]
	local floor = model and model:FindFirstChild("Floor")
	return if floor ~= nil and floor:IsA("BasePart") then floor else nil
end

-- Position du socle d'un joueur (pour contrôler la distance du voleur), nil si inconnue.
function MuseumService.getPedestalPosition(player: Player, slot: number): Vector3?
	local model = assigned[player]
	local pedestal = model and findPedestal(model, slot)
	return if pedestal ~= nil and pedestal:IsA("BasePart") then pedestal.Position else nil
end

-- Marque (ou démarque) un socle comme « en cours de vol » pour l'affichage des clients.
function MuseumService.setStolenMark(player: Player, slot: number, stolen: boolean)
	local model = assigned[player]
	local pedestal = model and findPedestal(model, slot)
	if pedestal ~= nil then
		pedestal:SetAttribute("Stolen", if stolen then true else nil)
	end
end

-- Le personnage du joueur est dans SON musée (sol du musée) : c'est la zone de livraison d'une relique volée.
function MuseumService.isInsideOwnMuseum(player: Player): boolean
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root == nil or not root:IsA("BasePart") then
		return false
	end
	return MuseumService.isPointInsideOwnMuseum(player, root.Position)
end

-- Nombre d'étages construits d'un musée (1 si aucun étage n'a encore été ajouté).
local function builtFloors(model: Model): number
	local count = model:GetAttribute("FloorCount")
	return if type(count) == "number" then math.clamp(count, 1, Settings.Museum.maxFloors) else 1
end

-- Un point donné est dans le musée du joueur. Sert aussi à juger la dernière position VALIDÉE par le garde de mouvement,
-- pas seulement celle que le client vient d'annoncer.
function MuseumService.isPointInsideOwnMuseum(player: Player, position: Vector3): boolean
	local model = assigned[player]
	local floor = model and model:FindFirstChild("Floor")
	if floor == nil or not floor:IsA("BasePart") then
		return false
	end
	local localPosition = floor.CFrame:PointToObjectSpace(position)
	local half = floor.Size / 2
	return math.abs(localPosition.X) <= half.X
		and math.abs(localPosition.Z) <= half.Z
		and localPosition.Y >= -14
		and localPosition.Y <= MuseumLayout.floorOffset(builtFloors(model :: Model)) + 14 -- hauteur des étages RÉELLEMENT construits (jamais le dessus des murs extérieurs)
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
	CodexRules.discover(data.codex, itemId)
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
	for _, blocked in homeBlockers do
		local verdict = blocked(player)
		if verdict ~= false then
			-- true : message par défaut ; une chaîne : clé de message propre au bloqueur.
			notifyRemote:FireClient(player, if type(verdict) == "string" then verdict else "err.home.carrying")
			return
		end
	end
	local destination = spawn.CFrame + SPAWN_LIFT
	character:PivotTo(destination)
	MovementGuard.noteTeleport(player, destination) -- téléportation voulue par le serveur : référence = destination SERVEUR
end

-- Ramène un joueur dans son musée sur ordre du SERVEUR (fin d'expédition, élimination) : aucun délai ni bloqueur, la téléportation est déclarée au
-- garde de mouvement. Rend false si le joueur n'a pas de musée ou de personnage.
function MuseumService.teleportHome(player: Player): boolean
	local model = assigned[player]
	local character = player.Character
	local spawn = model and model:FindFirstChild("Spawn")
	if character == nil or spawn == nil or not spawn:IsA("BasePart") then
		return false
	end
	local destination = spawn.CFrame + SPAWN_LIFT
	character:PivotTo(destination)
	MovementGuard.noteTeleport(player, destination)
	return true
end

-- Un autre système peut interdire « Maison » à un joueur (voleur en maintien ou en port).
function MuseumService.addHomeBlocker(callback: (Player) -> boolean | string)
	table.insert(homeBlockers, callback)
end

-- À appeler avant DataService.start() : affiche le musée dès que le profil est chargé, le libère à la fin de session
-- (y compris session volée ou arrêt du serveur, où PlayerRemoving vient plus tard), et branche le bouton « Maison ».
function MuseumService.init()
	DataService.onLoaded(function(player)
		MuseumService.assign(player)
		MuseumService.ensurePedestals(player)
		MuseumService.refreshDisplay(player)
	end)
	DataService.onRemoving(release)
	notifyRemote = Remotes.get(Remotes.Names.Notify)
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
		if child:IsA("Model") and child:GetAttribute("Services") ~= true then -- le musée des Services du musée n'a ni vitrine ni coffre
			museumCount += 1
			local vitrines, vaults = 0, 0
			for _, pedestal in getPedestals(child) do
				local slot = pedestal:GetAttribute("Slot")
				if type(slot) == "number" then
					if VaultRules.isVaultSlot(slot) then
						vaults += 1
					else
						vitrines += 1
					end
				end
			end
			if vitrines < Settings.Museum.startingSlots then
				warn(`[MuseumService] {child.Name} n'a que {vitrines} vitrines sur {Settings.Museum.startingSlots}`)
			end
			displayVaults = math.min(displayVaults, vaults)
		end
	end
	if museumCount < Settings.Museum.count then
		warn(`[MuseumService] {museumCount} musées préconstruits, {Settings.Museum.count} attendus`)
	end

	Players.PlayerAdded:Connect(MuseumService.assign)
	Players.PlayerRemoving:Connect(function(player)
		leaving[player] = true
		lastElevator[player] = nil
		release(player)
	end)
	for _, player in Players:GetPlayers() do
		MuseumService.assign(player)
	end
end

return MuseumService
