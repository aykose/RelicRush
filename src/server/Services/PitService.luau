--!strict

-- Le Gouffre (refonte 2026-12-19, docs/REFONTE_2026-12-19.md, sections 4 et 5) : fouille partagée au centre de la plaza.
-- Le serveur tient la graine, les blocs cassés et les dégâts ; il valide chaque coup (case, exposition, portée, cadence, niveau de pioche),
-- tire le butin avec un vrai hasard, crédite par les services propriétaires (EconomyService, FragmentService) et gère l'Atelier de restauration.
-- Interrupteur : Settings.Features.pit (false tant que le décor et l'interface ne sont pas construits et testés en Studio).
--
-- ÉCRIT SANS STUDIO (session du 2026-12-19) : à relire et tester en Play avant d'activer l'interrupteur.

local AssetService = game:GetService("AssetService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local ClubRules = require(ReplicatedStorage.Shared.ClubRules)
local EventClock = require(ReplicatedStorage.Shared.EventClock)
local NewYearRules = require(ReplicatedStorage.Shared.NewYearRules)
local Pit = require(ReplicatedStorage.Shared.Config.Pit)
local PitData = require(ReplicatedStorage.Shared.PitData)
local PitDecorKit = require(ReplicatedStorage.Shared.PitDecorKit)
local PitRules = require(ReplicatedStorage.Shared.PitRules)
local Quests = require(ReplicatedStorage.Shared.Config.Quests)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local RestoreRules = require(ReplicatedStorage.Shared.RestoreRules)
local SecretRules = require(ReplicatedStorage.Shared.SecretRules)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local Social2 = require(ReplicatedStorage.Shared.Config.Social2)
local ToolRules = require(ReplicatedStorage.Shared.ToolRules)
local Tools = require(ReplicatedStorage.Shared.Config.Tools)
local WingRules = require(ReplicatedStorage.Shared.WingRules)

local BoostService = require(script.Parent.BoostService)
local ClubService = require(script.Parent.ClubService)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local HotbarService = require(script.Parent.HotbarService)
local FragmentService = require(script.Parent.FragmentService)
local FriendService = require(script.Parent.FriendService)
local MuseumService = require(script.Parent.MuseumService)
local CrateService = require(script.Parent.CrateService)
local AnalyticsHub = require(script.Parent.AnalyticsHub)
local FunnelService = require(script.Parent.FunnelService)
local RebirthRules = require(ReplicatedStorage.Shared.RebirthRules)
local RelicInfo = require(ReplicatedStorage.Shared.RelicInfo)
local QuestService = require(script.Parent.QuestService)
local TutorialService = require(script.Parent.TutorialService)
local MovementGuard = require(script.Parent.MovementGuard)
local RelicFactory = require(script.Parent.RelicFactory)

local PitService = {}

type BlockDamage = { damage: number, hitters: { [number]: boolean }, count: number }

local site: Pit.Site = PitRules.getSite("Classic") :: Pit.Site
local seed = 0
local broken: { [string]: boolean } = {}
local damageByKey: { [string]: BlockDamage } = {}
local deepestByColumn: { [string]: number } = {}
-- Blocs du Noyau cassés depuis la graine : ils ouvrent le Tombeau (PitRules.tombNeeded). Les éboulis n'y vont jamais.
local coreBroken = 0
-- Cases remplies par les éboulis (Pit.Rubble) et pas encore recassées : leur bloc est ordinaire (PitRules.blockAt, plain).
local rubble: { [string]: boolean } = {}
local tombOpen = false
-- Heures (temps serveur partagé, Workspace:GetServerTimeNow) de fin du Tombeau puis de l'Effondrement : le client affiche le compte à rebours.
local tombEndsAt = 0
local refillAt = 0
-- Joueurs déjà partis dans le Tombeau pendant CETTE ouverture (par UserId : quitter et revenir ne donne pas un 2e essai).
local tombEntered: { [number]: boolean } = {}
local collapsing = false
-- Les 12 s d'Effondrement seulement (fin du Tombeau -> nouvelle graine) : les coups sont refusés. Pendant les 4 min du Tombeau, on creuse
-- (décision du 2026-12-21 : avant, tout le Gouffre était gelé sans message, et le client montrait de fausses fissures).
local refilling = false
-- Ouverture du Tombeau (docs/PLAN_TOMBEAUX.md) : heure (os.clock) de la graine, pour l'ouverture forcée après 1 h ; annonce « bientôt » déjà faite.
local seededAt = 0
local minOpenAt = 0 -- heure serveur partagée (GetServerTimeNow) de la fin du délai minimum : affichée sur la porte (TombUI)
local soonAnnounced = false
local sealedAnnounced = false -- « fond atteint, le Tombeau s'ouvrira dans X min » déjà annoncé pour cette graine
-- Ferveur du Noyau (Pit.Fervor) : dernier palier atteint pour cette graine, et fin du bonus (heure serveur partagée). Publiés en attributs de
-- Workspace (PitFervorStep, PitFervorUntil) pour le bandeau ; le serveur ne lit que ses variables.
local fervorStep = 0
local fervorUntil = 0
-- Porte du Tombeau : une dalle scellée au fond du Gouffre, au centre. Son invite (serveur) n'est active que pendant l'ouverture.
local doorModel: Model? = nil
local doorSeal: BasePart? = nil
local doorPrompt: ProximityPrompt? = nil
local doorDressedFor: string? = nil -- Site dont la porte porte l'habillage (étape 5d)
local doorDress = 0 -- numéro d'habillage : un habillage dépassé (Site changé pendant le chargement du maillage) ne se pose pas
local DOOR_ART_SEAL = 7 -- côté du sceau pour lequel les échelles des reliefs (Config/Pit look.door.art.scale) ont été réglées
local doorListeners: { (Player) -> () } = {}

local lastHit: { [Player]: number } = {}
local lastShown: { [Player]: number } = {}
local SHOW_EVERY = 0.5 -- s : signal « ce joueur creuse » pour l'animation des autres (PickaxeView), pas un par coup
local lastAction: { [Player]: number } = {}
local warnedFull: { [Player]: boolean } = {}

local rng = Random.new()

local notifyRemote: RemoteEvent
local stateRemote: RemoteEvent
local brokenRemote: RemoteEvent
local refillRemote: RemoteEvent
local lootRemote: RemoteEvent
local mineRemote: RemoteEvent
local revealRemote: RemoteEvent

local CARRY_AFTER = 2.5 -- s : la relique apparaît au-dessus de la tête APRÈS avoir éclaté hors de la roche
local ACTION_COOLDOWN = 0.5 -- secondes entre deux achats ou dépôts d'un même joueur
local RARITY_FALLBACK = { "Secret", "Divine", "Mythic", "Legendary", "Epic", "Rare", "Uncommon", "Common" }

local function enabled(): boolean
	return Settings.Features.pit == true
end

local function notify(player: Player, key: string, ...: any)
	notifyRemote:FireClient(player, key, ...)
end

-- Refus d'un coup (pioche trop faible, bloc trop loin) : un message au plus toutes les 2 s par joueur, pas un par coup.
local lastRefusal: { [Player]: number } = {}
local function notifyRefusal(player: Player, key: string, ...: any)
	local now = os.clock()
	if now - (lastRefusal[player] or -math.huge) < 2 then
		return
	end
	lastRefusal[player] = now
	notify(player, key, ...)
end

-- Origine du Gouffre : une pièce « PitOrigin » posée dans la place (centre de la surface). Repli : centre de la carte.
local function origin(): Vector3
	local marker = Workspace:FindFirstChild("PitOrigin")
	if marker ~= nil and marker:IsA("BasePart") then
		return marker.Position
	end
	return Vector3.zero
end

-- Aile la plus avancée débloquée par ce joueur (ordre de Config/Wings).
local function bestWing(rebirths: number): string
	return WingRules.best(rebirths)
end

-- Site du joueur : celui de SA meilleure Aile, quel que soit le Site du Gouffre (décision du 2026-12-20). Il décide de ses reliques, de ses pièces
-- et de ses prix. Le Site du Gouffre ne change que l'aspect (couleurs, noms des couches) : la difficulté est la même partout, car la solidité
-- des blocs ET les dégâts de la pioche sont multipliés par la même échelle (ToolRules.damage). Avant, un joueur avancé dans un Gouffre plus
-- bas recevait les reliques et les pièces de ce Gouffre (plafond) : il était bloqué dans un serveur mélangé.
local function playerSite(rebirths: number): Pit.Site
	return PitRules.siteForWing(bestWing(rebirths)) or site
end

-- Atelier VISIBLE dans le musée (client WorkshopView) : état PUBLIC écrit sur le modèle du musée, lu par tous les clients (les visiteurs
-- voient aussi restaurer). Aucune rareté ni relique avant la fin : la taille (indice déjà public), l'heure de début et la durée.
local function publishWorkshop(player: Player, data: DataService.PlayerData)
	local floor = MuseumService.getFloor(player)
	local museum = floor and floor.Parent
	if museum == nil then
		return
	end
	local jobs = {}
	local waiting = 0
	for id, g in data.pit.gangues do
		if g.state == "restoring" and g.table ~= nil and g.startedAt ~= nil and g.duration ~= nil then
			table.insert(jobs, { id = id, k = g.table, s = g.size, a = g.startedAt, d = g.duration })
		elseif g.state == "queued" or g.state == "ready" then
			waiting += 1
		end
	end
	museum:SetAttribute("Workshop", HttpService:JSONEncode({ t = data.pit.tables, w = waiting, jobs = jobs }))
end

-- Restaurations finies : écrites AVANT le nouvel état de l'Atelier, pour que le client sache quelle relique sort de quelle Gangue.
local revealSerial = 0
local function publishReveals(player: Player, list: { { id: string, i: string, m: string? } })
	local floor = MuseumService.getFloor(player)
	local museum = floor and floor.Parent
	if museum == nil or #list == 0 then
		return
	end
	revealSerial += 1
	museum:SetAttribute("WorkshopReveal", HttpService:JSONEncode({ n = revealSerial, list = list }))
end

local function publishMine(player: Player)
	local data = DataService.get(player)
	if data == nil then
		return
	end
	publishWorkshop(player, data)
	HotbarService.refresh(player)
	mineRemote:FireClient(player, {
		site = playerSite(data.rebirths).id, -- les prix affichés suivent SON Site (le serveur facture avec le même)
		pickaxe = data.pit.pickaxe,
		backpack = data.pit.backpack,
		tables = data.pit.tables,
		speed = data.pit.speed,
		dynamite = data.pit.dynamite,
		capacity = ToolRules.capacity(data.pit.backpack, data.passes.bigBackpack == true),
		gangues = PitData.publicView(data.pit),
		lootWing = WingRules.lootWing(data.pit.wing, data.rebirths), -- sélecteur d'Aile (2026-12-22)
		wingReadyAt = WingRules.nextChangeAt(data.pit.wingChangedAt, Pit.WingChoice.cooldown),
	})
end

-- Sélecteur d'Aile : (wingId). Une Aile débloquée, un changement par heure (WingRules.canChoose). Le temps vient du serveur.
local lastWingRequest: { [Player]: number } = {}
local function handleWing(player: Player, wingId: any)
	if not enabled() or type(wingId) ~= "string" or #wingId > 32 then
		return
	end
	local clock = os.clock()
	if clock - (lastWingRequest[player] or -math.huge) < 1 then
		return
	end
	lastWingRequest[player] = clock
	local data = DataService.get(player)
	if data == nil then
		return
	end
	local now = os.time()
	local ok, err =
		WingRules.canChoose(wingId, data.pit.wing, data.rebirths, data.pit.wingChangedAt, now, Pit.WingChoice.cooldown)
	if not ok then
		if err ~= nil then
			notify(player, err)
		end
		return
	end
	data.pit.wing = wingId
	data.pit.wingChangedAt = now
	notify(player, "ok.pit.wingChosen")
	publishMine(player)
end

local function brokenList(): { string }
	local list: { string } = {}
	for key in broken do
		table.insert(list, key)
	end
	return list
end

local function rubbleList(): { string }
	local list: { string } = {}
	for key in rubble do
		table.insert(list, key)
	end
	return list
end

-- Essai du Tombeau déjà pris pendant cette ouverture : recopié sur le joueur pour l'AFFICHAGE seulement (TombUI).
local function publishTombDone(player: Player)
	player:SetAttribute("TombDone", if tombEntered[player.UserId] then true else nil)
end

local function resetTombEntries()
	tombEntered = {}
	for _, player in Players:GetPlayers() do
		publishTombDone(player)
	end
end

local function sendState(target: Player?)
	local payload = {
		site = site.id,
		seed = seed,
		broken = brokenList(),
		rubble = rubbleList(),
		reached = coreBroken,
		tombOpen = tombOpen,
		collapsing = collapsing,
		refilling = refilling,
		tombEndsAt = tombEndsAt,
		refillAt = refillAt,
		minOpenAt = minOpenAt,
		origin = origin(),
	}
	if target ~= nil then
		publishTombDone(target) -- parti puis revenu pendant la même ouverture
		stateRemote:FireClient(target, payload)
	else
		stateRemote:FireAllClients(payload)
	end
end

-- Studio SEULEMENT (DevHooks « pitSite ») : Site imposé, pour tester le Tombeau d'une Aile sans avoir ses Renommées.
local debugSiteOverride: Pit.Site? = nil

-- Site pour les joueurs présents : la moyenne de leurs Ailes (PitRules.siteForPlayers). Personne de chargé : on garde le Site actuel.
local function siteForServer(): Pit.Site
	if debugSiteOverride ~= nil and RunService:IsStudio() then
		return debugSiteOverride
	end
	local wings: { string } = {}
	for _, player in Players:GetPlayers() do
		local data = DataService.get(player)
		if data ~= nil then
			table.insert(wings, bestWing(data.rebirths))
		end
	end
	return if #wings > 0 then PitRules.siteForPlayers(wings) else site
end

-- Porte du Tombeau : dalle de pierre au fond du Gouffre, scellée ; le sceau brille à la couleur du Site pendant l'ouverture.
-- Construite par le code (pas dans la place) : elle suit l'origine du Gouffre et la profondeur des couches.
local function buildDoor()
	if doorModel ~= nil then
		return
	end
	local base = origin()
	local floorY = base.Y - PitRules.depth * Pit.Grid.blockSize
	local model = Instance.new("Model")
	model.Name = "TombDoor"
	local function part(name: string, size: Vector3, y: number): Part
		local piece = Instance.new("Part")
		piece.Name = name
		piece.Anchored = true
		piece.Size = size
		piece.CFrame = CFrame.new(base.X, floorY + y, base.Z)
		piece.TopSurface = Enum.SurfaceType.Smooth
		piece.BottomSurface = Enum.SurfaceType.Smooth
		piece.Parent = model
		return piece
	end
	local frameSide, sealSide = PitRules.doorSize()
	local frame = part("Frame", Vector3.new(frameSide, 1, frameSide), 0.5)
	frame.Material = Enum.Material.Slate
	frame.Color = Color3.fromRGB(70, 62, 56)
	local seal = part("Seal", Vector3.new(sealSide, 0.4, sealSide), 1.2)
	seal.Material = Enum.Material.Slate
	local anchor = Instance.new("Attachment")
	anchor.Name = "PromptAnchor"
	anchor.Position = Vector3.new(0, 3, 0)
	anchor.Parent = seal
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "TombPrompt"
	prompt.ActionText = "" -- dessinée par le client (DigPromptUI)
	prompt.HoldDuration = 0.6
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Enabled = false
	prompt.Parent = anchor
	prompt.Triggered:Connect(function(player: Player)
		if not tombOpen then
			return
		end
		for _, listener in doorListeners do
			task.spawn(listener, player)
		end
	end)
	model.PrimaryPart = frame
	model.Parent = Workspace
	doorModel, doorSeal, doorPrompt = model, seal, prompt
end

-- Aspect et invite de la porte selon l'état du Tombeau (fermé : pierre ; ouvert : sceau lumineux à la couleur du Site).
local function updateDoor()
	local seal, prompt = doorSeal, doorPrompt
	if seal == nil or prompt == nil then
		return
	end
	local colors = site.colors
	local look = site.look.door
	seal.Material = if tombOpen then Enum.Material.Neon else look.sealMaterial
	seal.Color = if tombOpen then colors[#colors] else look.sealColor
	prompt.Enabled = tombOpen
	-- Le relief posé sur le sceau s'efface quand le Tombeau s'ouvre : on voit le sceau briller.
	local model = doorModel
	local art = model and model:FindFirstChild("DoorArt")
	if art ~= nil and art:IsA("BasePart") then
		art.Transparency = if tombOpen then 1 else 0
	end
end

-- Habillage de la porte selon le Site (étape 5d, Config/Pit look.door) : matière du cadre, moulure tout autour du sceau, et une pièce 3D
-- des kits des Fouilles posée à plat sur le sceau. Le maillage se charge en asynchrone : la porte marche avant qu'il arrive.
local function dressDoor()
	local model = doorModel
	local frame = model and model.PrimaryPart
	local seal = doorSeal
	if model == nil or frame == nil or seal == nil or doorDressedFor == site.id then
		return
	end
	doorDressedFor = site.id
	model:SetAttribute("Site", site.id) -- couvercle en style C (StyleCView)
	doorDress += 1
	local ticket = doorDress
	local look = site.look.door
	frame.Material = look.frameMaterial
	frame.Color = look.frameColor
	for _, old in model:GetChildren() do
		if old:GetAttribute("DoorDress") == true then
			old:Destroy()
		end
	end
	local function trim(name: string, size: Vector3, offset: Vector3)
		local piece = Instance.new("Part")
		piece.Name = name
		piece.Anchored = true
		piece.CanCollide = false
		piece.CanQuery = false
		piece.Material = Enum.Material.Metal
		piece.Color = look.trimColor
		piece.Size = size
		piece.CFrame = frame.CFrame + offset
		piece.TopSurface = Enum.SurfaceType.Smooth
		piece.BottomSurface = Enum.SurfaceType.Smooth
		piece:SetAttribute("DoorDress", true)
		piece.Parent = model
	end
	local edge = seal.Size.X / 2 + 0.35
	local length = seal.Size.X + 1.4
	local y = frame.Size.Y / 2 + 0.25
	trim("TrimN", Vector3.new(length, 0.5, 0.7), Vector3.new(0, y, -edge))
	trim("TrimS", Vector3.new(length, 0.5, 0.7), Vector3.new(0, y, edge))
	trim("TrimE", Vector3.new(0.7, 0.5, length), Vector3.new(edge, y, 0))
	trim("TrimW", Vector3.new(0.7, 0.5, length), Vector3.new(-edge, y, 0))
	local art = look.art
	local resolved = if art ~= nil then PitDecorKit.resolve(art.kit, art.piece) else nil
	if art == nil or resolved == nil then
		return
	end
	task.spawn(function()
		local ok, mesh = pcall(function()
			return AssetService:CreateMeshPartAsync(Content.fromUri(resolved.mesh))
		end)
		if not ok or mesh == nil or ticket ~= doorDress or doorModel ~= model then
			return
		end
		local piece = mesh :: MeshPart
		piece.Name = "DoorArt"
		piece.Anchored = true
		piece.CanCollide = false
		piece.CanQuery = false
		piece.CanTouch = false
		piece.TextureID = resolved.texture
		piece.Size = resolved.size * art.scale * (seal.Size.X / DOOR_ART_SEAL)
		-- À plat sur le sceau : la face avant (-Z) regarde vers le haut, l'épaisseur (Z) devient la hauteur.
		local top = seal.Position.Y + seal.Size.Y / 2 + piece.Size.Z / 2
		piece.CFrame = CFrame.new(seal.Position.X, top, seal.Position.Z) * CFrame.Angles(math.rad(90), 0, 0)
		piece.Transparency = if tombOpen then 1 else 0
		piece:SetAttribute("DoorDress", true)
		piece.Parent = model
	end)
end

-- La porte va sous la colonne tirée par la graine (PitRules.doorColumn) : elle change de place à chaque Gouffre. Le centre de la grille
-- est l'origine ; la porte garde sa hauteur (au fond, sous la dernière couche).
local function placeDoor()
	local model = doorModel
	if model == nil or model.PrimaryPart == nil then
		return
	end
	local base = origin()
	local doorX, doorZ = PitRules.doorColumn(seed)
	local size = Pit.Grid.blockSize
	local current = model:GetPivot()
	model:PivotTo(CFrame.new(base.X + doorX * size, current.Position.Y, base.Z + doorZ * size))
	dressDoor()
end

-- Nouvelle graine : le Gouffre est rebouché (Effondrement). Le Site suit la moyenne des Ailes des joueurs présents.
local function reseed()
	site = siteForServer()
	seed = rng:NextInteger(1, 2 ^ 31 - 1)
	broken, damageByKey, deepestByColumn, rubble = {}, {}, {}, {}
	coreBroken = 0
	tombOpen, collapsing, refilling = false, false, false
	tombEndsAt, refillAt = 0, 0
	resetTombEntries()
	seededAt = os.clock()
	minOpenAt = Workspace:GetServerTimeNow() + Pit.Tomb.minWaitSeconds
	soonAnnounced = false
	sealedAnnounced = false
	fervorStep, fervorUntil = 0, 0
	Workspace:SetAttribute("PitFervorStep", 0)
	Workspace:SetAttribute("PitFervorUntil", 0)
	placeDoor()
	updateDoor()
	sendState(nil)
end

-- Un ami Roblox à moins de friendNearbyRadius studs ?
local function friendNearby(player: Player): boolean
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root ~= nil and root:IsA("BasePart") then
		for _, other in Players:GetPlayers() do
			local otherRoot = other.Character and other.Character:FindFirstChild("HumanoidRootPart")
			if
				other ~= player
				and otherRoot ~= nil
				and otherRoot:IsA("BasePart")
				and (otherRoot.Position - root.Position).Magnitude <= Social2.Clubs.friendNearbyRadius
				and FriendService.areFriends(player, other)
			then
				return true
			end
		end
	end
	return false
end

-- Chance de Gangue due à la compagnie : un membre de son Club creuse aussi, un ami est tout près.
local function companyLuck(player: Player): number
	return ClubRules.companyLuck(ClubService.clubmateDigging(player), friendNearby(player))
end

-- Tire la relique d'une Gangue dont la rareté est déjà tirée (PitRules.rollLoot) : une relique de cette rareté dans l'Aile du joueur.
-- S'il n'en existe pas (une Aile sans Secrète, par exemple), on descend d'une rareté : jamais de Gangue vide.
local function rollGangue(player: Player, rarityId: string, luck: number): PitData.Gangue?
	local data = DataService.get(player)
	if data == nil then
		return nil
	end
	-- Aile CHOISIE par le joueur (sélecteur, 2026-12-22) ; les pièces et les prix restent ceux de sa meilleure Aile (playerSite).
	local wing = WingRules.lootWing(data.pit.wing, data.rebirths)
	local start = table.find(RARITY_FALLBACK, rarityId) or #RARITY_FALLBACK
	for index = start, #RARITY_FALLBACK do
		local roll = RelicFactory.rollFixedRarity(wing, RARITY_FALLBACK[index], { wing = wing, rarityLuck = luck })
		if roll ~= nil then
			return {
				item = SecretRules.rollFor(data :: any, roll.itemId, rng:NextNumber()),
				mutation = roll.mutationId,
				rarity = roll.rarityId,
				size = PitRules.sizeOf(roll.rarityId),
				state = "bag",
				foundAt = os.time(),
				order = 0,
				table = nil,
				startedAt = nil,
				duration = nil,
			}
		end
	end
	return nil
end

-- Relique tirée pour un cadeau (Gangue de nuit) : mêmes règles qu'une Gangue, rien n'est ajouté au sac.
function PitService.rollRelic(player: Player, rarityId: string): PitData.Gangue?
	return rollGangue(player, rarityId, 1)
end

-- Première relique, déjà ouverte, que le joueur rapporte au musée : dessinée au-dessus de sa tête (CarryView). Affichage seulement.
local function publishCarried(player: Player)
	local data = DataService.get(player)
	local carried = data and PitData.carried(data.pit)
	player:SetAttribute("FoundMutationId", if carried then carried.mutation else nil)
	player:SetAttribute("FoundItemId", if carried then carried.item else nil)
end

-- La toute première Gangue du compte s'ouvre SUR PLACE (Pit.Start) : le joueur voit sa relique tout de suite, puis va l'exposer.
local function openOnTheSpot(player: Player, gangue: PitData.Gangue, at: Vector3?)
	gangue.opened = true
	revealRemote:FireClient(player, {
		itemId = gangue.item,
		mutationId = gangue.mutation,
		rarityId = gangue.rarity,
		known = false,
		titleKey = "pit.firstFound",
		at = at, -- là où la roche éclate, avant la carte
	})
	task.delay(CARRY_AFTER, publishCarried, player)
end

local function columnKey(x: number, z: number): string
	return x .. "," .. z
end

-- Dynamite achetée : butin additionné et annoncé une seule fois ; sac plein -> Atelier (jamais perdu) ; `force` : Gangue garantie sur ce bloc.
type Blast = { earned: number, fragments: number, gangues: number, force: boolean }

-- Butin d'un bloc cassé pour ce joueur. Pièces et Fragments passent par leurs services : rien n'est écrit ici. `at` : centre du bloc.
local function reward(player: Player, block: PitRules.Block, blast: Blast?, at: Vector3?)
	local data = DataService.get(player)
	if data == nil then
		return
	end
	local mine = playerSite(data.rebirths)
	local luck = BoostService.rarityLuck() * companyLuck(player)
	-- Un seul tirage : pièces, Fragments, et la rareté de la Gangue éventuelle (la relique précise est tirée ensuite, si le sac a de la place).
	-- Ferveur du Noyau : petit bonus de pièces et de Gangues pour tout le serveur pendant Pit.Fervor.seconds.
	local fervor = PitRules.fervorActive(fervorUntil, Workspace:GetServerTimeNow())
	local loot = PitRules.rollLoot(mine, block, luck, if fervor then 1 + Pit.Fervor.coinBonus else 1, function()
		return rng:NextNumber()
	end, if blast ~= nil and blast.force then math.huge elseif fervor then 1 + Pit.Fervor.gangueBonus else 1)
	if loot.coins > 0 then
		EconomyService.add(player, loot.coins)
	end
	if loot.fragments > 0 then
		FragmentService.addCapped(player, loot.fragments)
	end
	data.pit.blocks += 1
	QuestService.onPitBlock(player)
	FunnelService.blockBroken(player)
	ClubService.blockBroken(player)
	if block.layerIndex >= Quests.deepLayerMin then
		QuestService.onPitDeepBlock(player)
	end
	-- La toute première Gangue d'un compte est garantie au premier bloc cassé, avec une belle relique (Pit.Start, 2026-12-31).
	local first = blast == nil and data.pit.restored == 0 and PitData.total(data.pit) == 0
	if first then
		local found = if loot.gangue ~= nil then table.find(RARITY_FALLBACK, loot.gangue.rarity) else nil
		if found == nil or found > (table.find(RARITY_FALLBACK, Pit.Start.firstRarity) :: number) then
			loot.gangue = { rarity = Pit.Start.firstRarity, size = PitRules.sizeOf(Pit.Start.firstRarity) }
		end
	end
	local capacity = ToolRules.capacity(data.pit.backpack, data.passes.bigBackpack == true)
	local size: string? = nil
	local bagFull = false
	if blast ~= nil then
		blast.earned += loot.coins
		blast.fragments += loot.fragments
		local gangue = if loot.gangue ~= nil then rollGangue(player, loot.gangue.rarity, luck) else nil
		if gangue ~= nil then
			gangue.paid = true
			local id = HttpService:GenerateGUID(false)
			if PitData.addGift(data.pit, id, gangue) then
				blast.gangues += 1
				FunnelService.gangueFound(player)
			end
		end
		return
	end
	if loot.gangue ~= nil then
		if PitData.count(data.pit, "bag") >= capacity then
			bagFull = true -- la Gangue reste dans la roche : le joueur est prévenu, il doit d'abord vider son sac
		else
			local gangue = rollGangue(player, loot.gangue.rarity, luck)
			if gangue ~= nil and PitData.addToBag(data.pit, HttpService:GenerateGUID(false), gangue, capacity) then
				if first then
					openOnTheSpot(player, gangue, at) -- pas de message « une Gangue ! » en plus : la roche éclate sous ses yeux
				else
					size = gangue.size
				end
				publishMine(player)
				TutorialService.complete(player, "pit_gangue")
				FunnelService.gangueFound(player)
				AnalyticsHub.event(player, "PitGangueFound", PitData.total(data.pit)) -- valeur : Gangues possédées (sac + Atelier)
			end
		end
	end
	lootRemote:FireClient(player, { coins = loot.coins, fragments = loot.fragments, size = size, bagFull = bagFull })
end

local function breakAt(x: number, y: number, z: number): boolean
	local key = PitRules.key(x, y, z)
	if broken[key] then
		return false
	end
	broken[key] = true
	damageByKey[key] = nil
	rubble[key] = nil
	local column = columnKey(x, z)
	deepestByColumn[column] = math.max(deepestByColumn[column] or 0, y)
	if PitRules.isCoreRow(y) and not tombOpen and not collapsing then
		coreBroken += 1 -- le puits qui s'effondre à l'ouverture ne compte pas
	end
	return true
end

-- À l'ouverture, le puits central s'effondre jusqu'à la porte (pas de butin : c'est la terre qui cède). Les clients retirent ces blocs.
local function collapseShaft()
	local keys: { string } = {}
	for _, column in PitRules.shaftColumns(seed) do
		for y = 1, PitRules.depth do
			if breakAt(column[1], y, column[2]) then
				table.insert(keys, PitRules.key(column[1], y, column[2]))
			end
		end
	end
	if #keys > 0 then
		brokenRemote:FireAllClients(keys, nil, coreBroken)
	end
end

-- Fermeture : fin des 4 minutes, ou 10 min avant un minuit du Nouvel An. Plus de départ gratuit pendant l'Effondrement (avant, le Tombeau
-- restait ouvert 12 s de trop).
local function closeTomb()
	if not collapsing or not tombOpen then
		return
	end
	tombOpen = false
	refilling = true
	local now = Workspace:GetServerTimeNow()
	tombEndsAt = math.min(tombEndsAt, now)
	refillAt = tombEndsAt + Pit.Tomb.refillSeconds
	updateDoor()
	sendState(nil)
	task.wait(Pit.Tomb.refillSeconds)
	reseed()
end

-- Nouvel An : Tombeaux scellés avant minuit, pour que personne ne rate le film (NewYearRules).
local function sealedForMidnight(): boolean
	return NewYearRules.tombsSealed(EventClock.now())
end

-- Ouverture du Tombeau (Noyau assez creusé ou attente de 1 h dépassée).
local function openTomb(forced: boolean)
	tombOpen = true
	resetTombEntries()
	FunnelService.tombOpened(PitService.tombWing())
	if forced then
		for _, player in Players:GetPlayers() do
			notify(player, "pit.tombForced") -- dit pourquoi ; sinon le bandeau du Tombeau (TombUI) suffit
		end
	end
	collapseShaft()
	updateDoor()
	-- Le Tombeau : pendant openSeconds, on entre par sa porte au fond du Gouffre (ExpeditionLobbyService : départ sans rien consommer,
	-- 1 essai par joueur et par ouverture), et une victoire rapporte une Gangue Légendaire ou mieux (grantTombGangue). Ensuite le Gouffre se rebouche.
	collapsing = true
	local now = Workspace:GetServerTimeNow()
	tombEndsAt = now + Pit.Tomb.openSeconds
	refillAt = tombEndsAt + Pit.Tomb.refillSeconds
	sendState(nil)
	local mine = tombEndsAt
	task.delay(Pit.Tomb.openSeconds, function()
		if tombEndsAt == mine then -- pas si minuit l'a déjà fermé
			closeTomb()
		end
	end)
end

-- Éboulis (Pit.Rubble) : quelques cases vides des couches du haut se remplissent, loin des joueurs. Rien pendant le Tombeau
-- (le puits de la porte doit rester ouvert) ni sur un serveur vide.
local function playerNear(position: Vector3): boolean
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root ~= nil and root:IsA("BasePart") and (root.Position - position).Magnitude < Pit.Rubble.clearance then
			return true
		end
	end
	return false
end

local function tickRubble()
	if tombOpen or collapsing then
		return
	end
	local count = PitRules.rubbleCount(#Players:GetPlayers(), PitRules.rubbleEmptyShare(broken))
	if count <= 0 then
		return
	end
	local candidates = PitRules.rubbleCandidates(broken)
	local base = origin()
	local keys: { string } = {}
	while #keys < count and #candidates > 0 do
		local index = rng:NextInteger(1, #candidates)
		local cell = candidates[index]
		candidates[index] = candidates[#candidates]
		candidates[#candidates] = nil
		local ox, oy, oz = PitRules.worldOffset(cell[1], cell[2], cell[3])
		if not playerNear(base + Vector3.new(ox, oy, oz)) then
			local key = PitRules.key(cell[1], cell[2], cell[3])
			broken[key] = nil
			damageByKey[key] = nil
			rubble[key] = true
			table.insert(keys, key)
		end
	end
	if #keys > 0 then
		refillRemote:FireAllClients(keys)
	end
end

-- Après chaque bloc cassé : ouverture si assez de blocs du Noyau sont cassés (seuil selon le nombre de joueurs), annonce « bientôt »
-- une fois avant.
local function checkTomb()
	if tombOpen or collapsing then
		return
	end
	local count = #Players:GetPlayers()
	-- Ferveur : chaque nouveau palier du Noyau (25, 50, 75 %) relance le bonus pour tout le serveur (jamais deux fois le même palier).
	local step = PitRules.fervorStep(coreBroken, PitRules.tombNeeded(count))
	if step > fervorStep then
		fervorStep = step
		fervorUntil = Workspace:GetServerTimeNow() + Pit.Fervor.seconds
		Workspace:SetAttribute("PitFervorStep", fervorStep)
		Workspace:SetAttribute("PitFervorUntil", fervorUntil)
		local percent = math.floor(Pit.Fervor.coinBonus * 100 + 0.5)
		local minutes = math.floor(Pit.Fervor.seconds / 60 + 0.5)
		for _, player in Players:GetPlayers() do
			notify(player, "pit.fervor", fervorStep, percent, minutes)
		end
	end
	if PitRules.isTombOpen(coreBroken, count) then
		if sealedForMidnight() then
			return -- il s'ouvrira juste après le film
		elseif PitRules.tombAllowed(seededAt, os.clock()) then
			openTomb(false)
		elseif not sealedAnnounced then
			-- Noyau creusé trop tôt (délai minimum de sécurité) : on le dit une fois, la boucle de 5 s l'ouvrira à l'heure.
			sealedAnnounced = true
			local minutes = math.max(1, math.ceil((Pit.Tomb.minWaitSeconds - (os.clock() - seededAt)) / 60))
			for _, player in Players:GetPlayers() do
				notify(player, "pit.tombSealed", minutes)
			end
		end
	elseif not soonAnnounced and PitRules.isTombSoon(coreBroken, count) then
		soonAnnounced = true
		for _, player in Players:GetPlayers() do
			notify(player, "pit.tombSoon")
		end
	end
end

local function handleHit(player: Player, x: any, y: any, z: any)
	if not enabled() or refilling then
		return
	end
	if not PitRules.inBounds(x, y, z) then
		return -- le client n'est jamais cru : rien de ce qui n'est pas une case entière du Gouffre
	end
	local data = DataService.get(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if data == nil or root == nil or not root:IsA("BasePart") or humanoid == nil or humanoid.Health <= 0 then
		return
	end
	local now = os.clock()
	if not ToolRules.hitAllowed(data.pit.pickaxe, lastHit[player], now) then
		return
	end
	local key = PitRules.key(x, y, z)
	if broken[key] or not PitRules.isExposed(broken, x, y, z) then
		return
	end
	if not HotbarService.holding(player, "pickaxe") then
		notifyRefusal(player, "pit.noPickaxe")
		return
	end
	local block = PitRules.blockAt(site, seed, x, y, z, rubble[key])
	if not PitRules.canMine(data.pit.pickaxe, block) then
		notifyRefusal(player, "pit.tooHard", block.layer.minPickaxe)
		return
	end
	local ox, oy, oz = PitRules.worldOffset(x, y, z)
	local center = origin() + Vector3.new(ox, oy, oz)
	-- Écrit en positif : une distance NaN fait échouer la comparaison, donc le refus est le comportement par défaut.
	if not ((root.Position - center).Magnitude <= Pit.Grid.reach + Pit.Grid.reachTolerance) then
		notifyRefusal(player, "pit.tooFar")
		return
	end
	lastHit[player] = now
	if now - (lastShown[player] or -math.huge) >= SHOW_EVERY then
		lastShown[player] = now
		player:SetAttribute("DigLevel", data.pit.pickaxe)
		player:SetAttribute("DigTick", ((player:GetAttribute("DigTick") :: number?) or 0) % 1000 + 1)
	end

	local entry = damageByKey[key]
	if entry == nil then
		entry = { damage = 0, hitters = {}, count = 0 }
		damageByKey[key] = entry
	end
	local current = entry :: BlockDamage
	current.damage += ToolRules.hitDamage(data.pit.pickaxe, site, data.rebirths, block.health, block.layer.minHits)
	if not current.hitters[player.UserId] then
		current.hitters[player.UserId] = true
		current.count += 1
	end
	if not PitRules.isBroken(block, current.damage, current.count) then
		return
	end

	-- Bloc cassé. Bloc géant : TOUS ceux qui l'ont frappé gagnent le butin (le coop paie). Sinon : celui qui l'a cassé.
	local hitters = current.hitters
	local keys: { string } = { key }
	breakAt(x, y, z)
	if block.special ~= nil and block.special.minHitters > 1 then
		for userId in hitters do
			local helper = Players:GetPlayerByUserId(userId)
			if helper ~= nil then
				reward(helper, block, nil, center)
			end
		end
	else
		reward(player, block, nil, center)
	end
	-- Dynamite : les voisins sautent, leur butin va à celui qui l'a fait sauter.
	if block.special ~= nil and block.special.blast > 0 then
		for _, cell in PitRules.blastArea(x, y, z, block.special.blast) do
			local cellKey = PitRules.key(cell[1], cell[2], cell[3])
			local plain = rubble[cellKey] -- lu AVANT breakAt, qui l'efface
			if breakAt(cell[1], cell[2], cell[3]) then
				table.insert(keys, cellKey)
				reward(player, PitRules.blockAt(site, seed, cell[1], cell[2], cell[3], plain), nil, center)
			end
		end
	end
	brokenRemote:FireAllClients(keys, player.UserId, coreBroken)
	checkTomb()
end

local function actionAllowed(player: Player): boolean
	local now = os.clock()
	if now - (lastAction[player] or -math.huge) < ACTION_COOLDOWN then
		return false
	end
	lastAction[player] = now
	return true
end

local function durationFor(data: DataService.PlayerData): (PitData.Gangue, boolean) -> number
	return function(gangue: PitData.Gangue, first: boolean): number
		return RestoreRules.duration(gangue.size, data.pit.speed, data.passes.restoreSpeed == true, first)
	end
end

-- Dynamite achetée : le serveur choisit le cube de blocs le plus plein autour du joueur. Rien n'est consommé en cas de refus. Aucun yield.
local function handleDynamite(player: Player)
	if not enabled() or not actionAllowed(player) then
		return
	end
	local data = DataService.get(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if data == nil or root == nil or not root:IsA("BasePart") or humanoid == nil or humanoid.Health <= 0 then
		return
	end
	if data.pit.dynamite < 1 then
		notify(player, "err.dynamite.none")
		return
	end
	if refilling or collapsing then
		notify(player, "err.dynamite.place")
		return
	end
	local offset = root.Position - origin()
	if not (offset.Magnitude <= 1000) then
		return -- position NaN ou absurde
	end
	local px, py, pz = PitRules.cellAt(offset.X, offset.Y, offset.Z)
	local cells = PitRules.dynamiteSpot(broken, data.pit.pickaxe, px, py, pz)
	if cells == nil then
		notify(player, "err.dynamite.place")
		return
	end
	if not PitData.hasRoom(data.pit, #cells) then
		notify(player, "err.dynamite.full")
		return
	end
	data.pit.dynamite -= 1
	local blast: Blast = { earned = 0, fragments = 0, gangues = 0, force = false }
	local keys: { string } = {}
	for index, cell in cells do
		local key = PitRules.key(cell[1], cell[2], cell[3])
		local plain = rubble[key] -- lu AVANT breakAt, qui l'efface
		if breakAt(cell[1], cell[2], cell[3]) then
			table.insert(keys, key)
			-- Les derniers blocs donnent une Gangue à coup sûr si le minimum garanti n'est pas encore atteint.
			blast.force = Pit.Dynamite.minGangues - blast.gangues > #cells - index
			reward(player, PitRules.blockAt(site, seed, cell[1], cell[2], cell[3], plain), blast)
		end
	end
	PitData.startJobs(data.pit, os.time(), durationFor(data))
	publishMine(player)
	TutorialService.complete(player, "pit_gangue")
	brokenRemote:FireAllClients(keys, player.UserId, coreBroken)
	lootRemote:FireClient(player, { coins = blast.earned, fragments = blast.fragments, blast = blast.gangues })
	AnalyticsHub.event(player, "PitDynamiteUsed", blast.gangues)
end

-- Vide le sac dans la file de l'Atelier. Rend true si au moins une Gangue a été déposée.
local function deposit(player: Player, data: DataService.PlayerData): boolean
	if PitData.deposit(data.pit) > 0 then
		PitData.startJobs(data.pit, os.time(), durationFor(data))
		TutorialService.complete(player, "pit_deposit")
		FunnelService.deposited(player)
		warnedFull[player] = nil
		publishCarried(player)
		publishMine(player)
		return true
	end
	return false
end

local function handleDeposit(player: Player)
	if not enabled() or not actionAllowed(player) then
		return
	end
	local data = DataService.get(player)
	if data == nil then
		return
	end
	-- Hors du musée : on le dit (vu en Play le 2026-12-19 : le bouton ne faisait rien, sans message).
	if not MuseumService.isInsideOwnMuseum(player) then
		if PitData.count(data.pit, "bag") > 0 then
			notify(player, "err.pit.goHome")
		end
		return
	end
	deposit(player, data)
end

local function handleBuy(player: Player, kind: any)
	if not enabled() or type(kind) ~= "string" or not actionAllowed(player) then
		return
	end
	local data = DataService.get(player)
	if data == nil then
		return
	end
	local mine = playerSite(data.rebirths)
	local price: number? = nil
	if kind == "pickaxe" then
		price = ToolRules.nextPickaxePrice(data.pit.pickaxe, mine, data.rebirths)
	elseif kind == "backpack" then
		price = ToolRules.nextBackpackPrice(data.pit.backpack, mine, data.rebirths)
	elseif kind == "table" then
		price = RestoreRules.nextTablePrice(data.pit.tables, mine.coinScale)
	elseif kind == "speed" then
		price = RestoreRules.nextSpeedPrice(data.pit.speed, mine.coinScale)
	else
		return
	end
	if price == nil then
		return -- déjà au maximum
	end
	if not EconomyService.spend(player, price) then
		notify(player, "err.notEnoughCoins")
		return
	end
	if kind == "pickaxe" then
		data.pit.pickaxe += 1
	elseif kind == "backpack" then
		data.pit.backpack += 1
	elseif kind == "table" then
		data.pit.tables += 1
		PitData.startJobs(data.pit, os.time(), durationFor(data))
	else
		data.pit.speed += 1
	end
	-- Une mesure par amélioration (valeur : nouveau niveau) : où les joueurs dépensent leurs premières pièces.
	local level = if kind == "pickaxe"
		then data.pit.pickaxe
		elseif kind == "backpack" then data.pit.backpack
		elseif kind == "table" then data.pit.tables
		else data.pit.speed
	AnalyticsHub.event(player, "PitUpgrade_" .. kind, level)
	publishMine(player)
end

-- Chaque seconde : restaurations finies -> révélation et vitrine ; tables libres -> Gangue suivante.
local function tickRestores()
	local now = os.time()
	for _, player in Players:GetPlayers() do
		local data = DataService.get(player)
		-- Bonus d'ami affiché (attribut lu par PitUI) : sans pastille, personne ne découvre qu'on creuse mieux à deux.
		player:SetAttribute("PitFriendBonus", friendNearby(player))
		if data ~= nil then
			-- Dépôt automatique SEULEMENT pendant l'étape « rapporte-la » du tutoriel (plus simple pour un débutant). Ensuite les Gangues
			-- restent dans le sac jusqu'au bouton « Tout raffiner » (retour du propriétaire, 2026-12-22 : « enlève vider son sac »).
			if
				PitData.count(data.pit, "bag") > 0
				and (TutorialService.currentStep(player) == "deposit" or PitData.carried(data.pit) ~= nil)
				and MuseumService.isInsideOwnMuseum(player)
			then
				deposit(player, data)
			end
			local changed = #PitData.finishJobs(data.pit, now) > 0
			local reveals: { { id: string, i: string, m: string? } } = {}
			for id, gangue in data.pit.gangues do
				if gangue.state == "ready" then
					local known = data.codex[gangue.item] == true -- lu AVANT la pose, qui l'inscrit au Catalogue
					-- Musée plein : la relique va dans la Réserve (2026-12-22), la file de l'Atelier ne bloque plus jamais.
					local relicId, err = MuseumService.addRelic(player, gangue.item, gangue.mutation, gangue.paid)
					if relicId == nil and err == "err.museumFull" then
						CrateService.grantRelic(player, data, gangue.item, gangue.mutation, gangue.paid)
						relicId, err = "reserve", nil
						if not warnedFull[player] then
							warnedFull[player] = true
							notify(player, "ok.reserve.refined")
						end
					end
					if relicId ~= nil then
						PitData.consume(data.pit, id)
						table.insert(reveals, { id = id, i = gangue.item, m = gangue.mutation })
						QuestService.onGangueRestored(player)
						TutorialService.complete(player, "pit_reveal")
						FunnelService.revealed(player)
						local rarity = RelicInfo.getRarity(gangue.rarity)
						AnalyticsHub.event(player, "PitRevealed", if rarity ~= nil then rarity.order else 0)
						if not gangue.opened then -- déjà vue au Gouffre : pas deux fois la même carte
							revealRemote:FireClient(player, {
								itemId = gangue.item,
								mutationId = gangue.mutation,
								rarityId = gangue.rarity,
								known = known,
							})
						end
						changed = true
					end
				end
			end
			if #PitData.startJobs(data.pit, now, durationFor(data)) > 0 then
				changed = true
			end
			publishReveals(player, reveals)
			if changed then
				EconomyService.refreshIncome(player)
				publishMine(player)
			else
				-- Musée attribué après le premier envoi : l'Atelier visible ne doit jamais rester vide.
				local floor = MuseumService.getFloor(player)
				if floor ~= nil and floor.Parent ~= nil and floor.Parent:GetAttribute("Workshop") == nil then
					publishWorkshop(player, data)
				end
			end
		end
	end
end

-- Renommée (Rebirth) : pioche et sac reviennent au niveau 1 (refonte, section 10). Les Gangues et l'Atelier sont gardés.
function PitService.onRenown(player: Player)
	local data = DataService.get(player)
	if data == nil or not enabled() then
		return
	end
	data.pit.pickaxe = 1
	data.pit.backpack = 1
	publishMine(player)
end

-- La porte du Tombeau a été activée par ce joueur (l'invite du serveur ; la distance est vérifiée par Roblox). ExpeditionLobbyService s'y abonne
-- (pas de require dans l'autre sens : le lobby dépend déjà de PitService).
function PitService.onTombDoor(listener: (Player) -> ())
	table.insert(doorListeners, listener)
end

-- Aile du Tombeau ouvert : celle du Site du Gouffre (la moyenne des Ailes du serveur). Le lobby en déduit la Fouille.
function PitService.tombWing(): string
	return site.wing
end

function PitService.isTombOpen(): boolean
	return enabled() and tombOpen and not sealedForMidnight()
end

-- Un seul Tombeau par joueur et par ouverture (décision de l'utilisateur, 2026-12-20).
function PitService.canEnterTomb(player: Player): boolean
	return PitService.isTombOpen() and not tombEntered[player.UserId]
end

-- Appelé au DÉPART du groupe (pas à la fin) : c'est le départ qui compte comme l'essai du joueur.
function PitService.markTombEntry(player: Player)
	tombEntered[player.UserId] = true
	publishTombDone(player)
end

-- Partie annulée sans faute du joueur (arène en panne) : il retrouve son essai.
function PitService.unmarkTombEntry(player: Player)
	tombEntered[player.UserId] = nil
	publishTombDone(player)
end

-- Victoire dans le Tombeau : une Gangue Légendaire ou mieux, directement dans l'Atelier (jamais perdue, même sac plein).
function PitService.grantTombGangue(player: Player): boolean
	local data = DataService.get(player)
	if data == nil or not enabled() then
		return false
	end
	local weights = Pit.Tomb.rewardWeights
	local total = 0
	for _, weight in weights do
		total += weight
	end
	local roll = rng:NextNumber() * total
	local rarity = "Legendary"
	for _, id in { "Legendary", "Mythic", "Divine", "Secret" } do
		roll -= weights[id] or 0
		if roll < 0 then
			rarity = id
			break
		end
	end
	local gangue = rollGangue(player, rarity, BoostService.rarityLuck())
	if gangue == nil or not PitData.addGift(data.pit, HttpService:GenerateGUID(false), gangue) then
		return false
	end
	publishMine(player)
	local rarityDef = RelicInfo.getRarity(gangue.rarity)
	AnalyticsHub.event(player, "TombRewarded", if rarityDef ~= nil then rarityDef.order else 0)
	return true
end

-- Cadeau d'un Rebirth : `count` Gangues de cette taille dans le sac (jamais perdues, même sac plein). Rend le nombre versé. Aucun yield.
function PitService.grantGiftGangues(player: Player, size: string, count: number): number
	local data = DataService.get(player)
	if data == nil or not enabled() then
		return 0
	end
	local granted = 0
	for _ = 1, count do
		local rarity = RebirthRules.rollGangueRarity(size, rng:NextNumber())
		local gangue = rollGangue(player, rarity, 1)
		if gangue ~= nil and PitData.addGift(data.pit, HttpService:GenerateGUID(false), gangue) then
			granted += 1
		end
	end
	if granted > 0 then
		publishMine(player)
	end
	return granted
end

-- Produit « Dynamite » : ajoutée au stock du joueur (utilisée plus tard, dans le Gouffre).
function PitService.canAddDynamite(player: Player, count: number): boolean
	local data = DataService.get(player)
	return data ~= nil and enabled() and data.pit.dynamite + count <= Pit.Dynamite.maxOwned
end

function PitService.addDynamite(player: Player, count: number): boolean
	local data = DataService.get(player)
	if data == nil or count < 1 then
		return false
	end
	data.pit.dynamite += count -- déjà payée : versée même au-dessus du plafond (il ne bloque que l'achat)
	publishMine(player)
	return true
end

function PitService.hasRestoring(player: Player): boolean
	local data = DataService.get(player)
	return data ~= nil and PitData.count(data.pit, "restoring") > 0
end

-- Produit « Restauration instantanée » : termine la restauration en cours la plus longue. Rend false si rien à terminer (le reçu n'est pas consommé).
function PitService.finishLongestRestore(player: Player): boolean
	local data = DataService.get(player)
	if data == nil then
		return false
	end
	local now = os.time()
	local bestId, bestRemaining = nil, 0
	for id, gangue in data.pit.gangues do
		if gangue.state == "restoring" and gangue.startedAt ~= nil and gangue.duration ~= nil then
			local remaining =
				RestoreRules.remaining({ gangueId = id, startedAt = gangue.startedAt, duration = gangue.duration }, now)
			if remaining > bestRemaining then
				bestId, bestRemaining = id, remaining
			end
		end
	end
	if bestId == nil then
		return false
	end
	PitData.finishNow(data.pit, bestId)
	tickRestores()
	return true
end

function PitService.init()
	notifyRemote = Remotes.get(Remotes.Names.Notify)
	stateRemote = Remotes.get(Remotes.Names.PitState)
	brokenRemote = Remotes.get(Remotes.Names.PitBroken)
	refillRemote = Remotes.get(Remotes.Names.PitRefill)
	lootRemote = Remotes.get(Remotes.Names.PitLoot)
	mineRemote = Remotes.get(Remotes.Names.PitMine)
	revealRemote = Remotes.get(Remotes.Names.RestoreReveal)

	Remotes.get(Remotes.Names.PitHit).OnServerEvent:Connect(handleHit)
	Remotes.get(Remotes.Names.PitDeposit).OnServerEvent:Connect(handleDeposit)
	Remotes.get(Remotes.Names.PitBuy).OnServerEvent:Connect(handleBuy)
	Remotes.get(Remotes.Names.PitDynamite).OnServerEvent:Connect(handleDynamite)
	Remotes.get(Remotes.Names.PitWing).OnServerEvent:Connect(handleWing)
	local lastRequest: { [Player]: number } = {}
	Remotes.get(Remotes.Names.PitRequest).OnServerEvent:Connect(function(player: Player)
		local now = os.clock()
		if now - (lastRequest[player] or -math.huge) < 1 then
			return
		end
		lastRequest[player] = now
		if enabled() then
			sendState(player)
			publishMine(player)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastHit[player] = nil
		lastShown[player] = nil
		lastRefusal[player] = nil
		lastAction[player] = nil
		warnedFull[player] = nil
		lastWingRequest[player] = nil
		lastRequest[player] = nil
	end)
end

-- Un joueur qui n'a encore rien trouvé commence au bord du Gouffre, tourné vers lui, au lieu de traverser le hall (2026-12-31).
local function startAtPit(player: Player, data: DataService.PlayerData)
	if TutorialService.currentStep(player) == nil or data.pit.restored > 0 or PitData.total(data.pit) > 0 then
		return
	end
	local character = player.Character or player.CharacterAdded:Wait()
	local root = character:WaitForChild("HumanoidRootPart", 10)
	task.wait(0.2) -- Roblox finit d'abord de poser le personnage dans son musée
	if root == nil or not root:IsA("BasePart") or player.Character ~= character or DataService.get(player) ~= data then
		return
	end
	local floor = MuseumService.getFloor(player)
	local center = origin()
	local toHome = if floor ~= nil then floor.Position - center else Vector3.xAxis
	local angle = PitRules.startAngle(broken, math.atan2(toHome.Z, toHome.X))
	local edge = center + Vector3.new(math.cos(angle), 0, math.sin(angle)) * Pit.Start.radius
	local destination = CFrame.lookAt(edge, Vector3.new(center.X, edge.Y, center.Z)) + Vector3.new(0, 5, 0)
	character:PivotTo(destination)
	MovementGuard.noteTeleport(player, destination)
	player:SetAttribute("StartLook", center) -- le client tourne sa caméra vers le Gouffre
end

function PitService.start()
	if not enabled() then
		return
	end
	buildDoor()
	reseed()
	-- Ouverture forcée (décision du propriétaire) : 1 h après la graine sans Tombeau, la terre s'ouvre. Serveur vide : l'attente repart de zéro.
	task.spawn(function()
		local sealed = false
		while true do
			task.wait(5)
			local nowSealed = sealedForMidnight()
			if nowSealed ~= sealed then
				sealed = nowSealed
				if sealed then
					for _, player in Players:GetPlayers() do
						notify(player, "pit.tombMidnight")
					end
					task.spawn(closeTomb)
				end
			end
			if #Players:GetPlayers() == 0 then
				seededAt = os.clock()
				minOpenAt = Workspace:GetServerTimeNow() + Pit.Tomb.minWaitSeconds
			elseif not sealed and not tombOpen and not collapsing and PitRules.tombForced(seededAt, os.clock()) then
				openTomb(true)
			elseif not tombOpen and not collapsing then
				checkTomb() -- fond atteint pendant le délai minimum : ouverture dès qu'il est écoulé
			end
		end
	end)
	-- Tant que personne n'a creusé, le Site suit les arrivées et les départs (sinon un serveur Égypte garderait le Gouffre Classique
	-- de son démarrage, vide, jusqu'au premier Tombeau). Dès le premier bloc cassé, il ne change plus avant l'Effondrement.
	local function refreshFreshSite()
		if next(broken) == nil and not tombOpen and not collapsing and siteForServer() ~= site then
			reseed()
		end
	end
	DataService.onLoaded(function(player, data)
		-- Outil de test, JAMAIS en production : dans Studio, pioche au niveau Settings.Dev.studioPickaxe (borné aux pioches existantes).
		if RunService:IsStudio() then
			local level = math.clamp(Settings.Dev.studioPickaxe or 1, 1, #Tools.Pickaxes)
			if data.pit.pickaxe < level then
				data.pit.pickaxe = level
				publishMine(player)
			end
		end
		refreshFreshSite()
		publishCarried(player)
		startAtPit(player, data)
	end)
	Players.PlayerRemoving:Connect(function()
		task.defer(refreshFreshSite)
	end)
	task.spawn(function()
		while true do
			task.wait(Pit.Rubble.intervalSeconds)
			local ok, err = pcall(tickRubble)
			if not ok then
				warn("[PitService] éboulis : " .. tostring(err))
			end
		end
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			local ok, err = pcall(tickRestores)
			if not ok then
				warn("[PitService] restauration : " .. tostring(err))
			end
		end
	end)
end

-- Vide le sac sans être au musée (tests Studio, DevHooks).
function PitService.debugDeposit(player: Player): boolean
	local data = DataService.get(player)
	return data ~= nil and deposit(player, data)
end

-- Studio SEULEMENT (DevHooks) : compte le Noyau comme creusé, pour tester le Tombeau sans vider le Gouffre.
function PitService.debugOpenTomb(): boolean
	if not RunService:IsStudio() then
		return false
	end
	if not tombOpen and not collapsing then
		coreBroken = PitRules.coreBlockCount()
		openTomb(false)
	end
	return tombOpen
end

-- Studio SEULEMENT (DevHooks) : ajoute des blocs du Noyau au compte (paliers de la Ferveur, ouverture du Tombeau) sans creuser.
function PitService.debugAddCore(count: number): number?
	if not RunService:IsStudio() or tombOpen or collapsing then
		return nil
	end
	coreBroken += math.max(0, math.floor(count))
	sendState(nil) -- la barre de la porte (TombUI) suit aussi
	checkTomb()
	return coreBroken
end

-- Studio SEULEMENT (DevHooks) : impose le Site du Gouffre (« Egypt » pour tester le Tombeau des Pharaons) et rebouche le Gouffre.
function PitService.debugSetSite(siteId: string): string?
	if not RunService:IsStudio() then
		return nil
	end
	local wanted = PitRules.getSite(siteId)
	if wanted == nil then
		return nil
	end
	debugSiteOverride = wanted
	reseed()
	return site.id
end

-- Studio SEULEMENT (DevHooks) : comme si le joueur avait activé la porte du Tombeau (l'invite ne s'affiche pas quand la fenêtre de jeu est cachée).
function PitService.debugTriggerDoor(player: Player): boolean
	if not RunService:IsStudio() or not tombOpen then
		return false
	end
	for _, listener in doorListeners do
		listener(player)
	end
	return true
end

-- Pour les tests en Play (tools/studio/run_tests.luau) : lecture seule de l'état.
function PitService.debugState(): {
	site: string,
	seed: number,
	broken: number,
	coreBroken: number,
	needed: number,
	tombOpen: boolean,
	tombEndsAt: number,
}
	local count = 0
	for _ in broken do
		count += 1
	end
	return {
		site = site.id,
		seed = seed,
		broken = count,
		coreBroken = coreBroken,
		needed = PitRules.tombNeeded(#Players:GetPlayers()),
		tombOpen = tombOpen,
		tombEndsAt = tombEndsAt,
	}
end

return PitService
