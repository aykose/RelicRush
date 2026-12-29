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
local Look = require(ReplicatedStorage.Shared.Config.Look)
local FacadeRules = require(ReplicatedStorage.Shared.FacadeRules)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local VaultRules = require(ReplicatedStorage.Shared.VaultRules)
local MuseumLayout = require(ReplicatedStorage.Shared.MuseumLayout)
local DataService = require(script.Parent.DataService)
local MovementGuard = require(script.Parent.MovementGuard)
local MuseumFacade = require(script.Parent.MuseumFacade)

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

local buildFloors: (model: Model, floorRoot: BasePart, count: number) -> ()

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
		-- Atelier visible (PitService) : le musée suivant repart sans tables occupées.
		model:SetAttribute("Workshop", nil)
		model:SetAttribute("WorkshopReveal", nil)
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
		-- Étages construits à la demande (6 socles chacun), leurs escaliers et lampadaires : détruits, le musée suivant repart de son rez-de-chaussée.
		for _, name in { "UpperFloors", "Lights", "Roof" } do
			local built = model:FindFirstChild(name)
			if built ~= nil then
				built:Destroy()
			end
		end
		model:SetAttribute("FloorCount", nil)
		local floor = model:FindFirstChild("Floor")
		if floor ~= nil and floor:IsA("BasePart") then
			buildFloors(model, floor, 1) -- rez-de-chaussée, lampes et toit
		end
	end)
	if not ok then
		warn(`[MuseumService] libération partielle du musée de {player.Name} : {err}`)
	end
	model:SetAttribute("OwnerUserId", 0) -- en dernier, hors pcall : le musée redevient assignable quoi qu'il arrive
end

-- ÉTAGES : un étage = 6 socles (MuseumLayout). Quand des socles au-delà du 6e sont débloqués, le serveur construit l'étage suivant au-dessus du sol d'origine : dalle (avec une trouée pour l'escalier),
-- murs TRANSPARENTS (tout le monde voit les reliques de chacun, sans pouvoir passer), un ESCALIER depuis l'étage d'en dessous, et des lampadaires. Tout est fait ici, côté serveur, à partir du sol et des
-- murs du musée. Les étages, escaliers et lampadaires vivent dans les dossiers « UpperFloors » et « Lights » du musée, détruits à la libération. L'attribut FloorCount du musée dit combien d'étages existent.
-- Escalier : une volée de Settings.Museum.stairs.steps marches le long du mur gauche, qui monte d'un étage ; les volées alternent le sens (avant -> fond, puis fond -> avant) avec un palier de
-- Settings.Museum.stairs.landing studs à chaque bout, pour qu'on ne se heurte jamais à la volée suivante. Les marches sont des blocs pleins, franchissables à pied (pas d'ascenseur ni de téléportation :
-- le jeu n'a rien à valider ici, le mouvement reste celui du joueur et du garde de mouvement).
local function stairLayout(floorRoot: BasePart, flight: number)
	local stairs = Settings.Museum.stairs
	-- Deux volées exigent 2 x palier + 20 marches + palier : 50 studs de profondeur avec les valeurs actuelles.
	local needed = stairs.steps * stairs.tread + 2 * stairs.landing
	if floorRoot.Size.Z < needed then
		warn(`[MuseumService] sol trop court pour l'escalier : {floorRoot.Size.Z} studs, {needed} nécessaires`)
	end
	local halfW, halfD = floorRoot.Size.X / 2, floorRoot.Size.Z / 2
	local run = stairs.steps * stairs.tread
	local startOdd = -halfD + stairs.landing
	local endOdd = startOdd + run
	local startEven = endOdd + stairs.landing
	local endEven = startEven - run
	local forward = flight % 2 == 1 -- volées impaires : de l'avant vers le fond (+Z) ; paires : du fond vers l'avant (-Z)
	-- Les volées impaires longent le mur GAUCHE, les paires le mur DROIT : une volée paire revient en arrière sur toute la longueur de la précédente, dans la même largeur elle se superposerait à la sortie
	-- de celle d'en dessous (ses marches hautes barraient le passage). Deux couloirs distincts, reliés par le palier, ne se gênent jamais.
	local left = forward
	local xMin, xMax
	if left then
		xMin, xMax = -halfW, -halfW + stairs.width + 0.6
	else
		xMin, xMax = halfW - stairs.width - 0.6, halfW
	end
	-- Trouée dans la dalle du dessus : là où la tête toucherait la dalle (à partir de la marche `holeFromStep`) jusqu'au bout de la volée.
	local z0, z1
	if forward then
		z0, z1 = startOdd + (stairs.holeFromStep - 1) * stairs.tread, endOdd
	else
		z0, z1 = endEven, startEven - (stairs.holeFromStep - 1) * stairs.tread
	end
	return {
		forward = forward,
		startZ = if forward then startOdd else startEven,
		left = left,
		xCenter = if left then -halfW + stairs.width / 2 + 0.3 else halfW - stairs.width / 2 - 0.3,
		xMin = xMin,
		xMax = xMax,
		holeZ0 = z0,
		holeZ1 = z1,
	}
end

local function buildStairs(group: Model, floorRoot: BasePart, flight: number)
	local stairs = Settings.Museum.stairs
	local layout = stairLayout(floorRoot, flight)
	local baseY = MuseumLayout.floorOffset(flight) + floorRoot.Size.Y / 2
	local rise = Settings.Museum.floorHeight / stairs.steps
	for index = 1, stairs.steps do
		local step = Instance.new("Part")
		step.Name = "Step_" .. flight .. "_" .. index
		step.Anchored = true
		step.Size = Vector3.new(stairs.width, index * rise, stairs.tread)
		local z = if layout.forward
			then layout.startZ + (index - 0.5) * stairs.tread
			else layout.startZ - (index - 0.5) * stairs.tread
		step.CFrame = floorRoot.CFrame * CFrame.new(layout.xCenter, baseY + index * rise / 2, z)
		step.Material = Enum.Material.Marble
		step.Color = Color3.fromRGB(228, 216, 192)
		step.TopSurface = Enum.SurfaceType.Smooth
		step.Parent = group
	end
end

-- Dalle de l'étage `floorIndex` : le sol d'origine cloné en trois morceaux autour de la trouée de l'escalier qui monte vers elle (volée floorIndex - 1).
local function buildSlab(group: Model, floorRoot: BasePart, floorIndex: number)
	local layout = stairLayout(floorRoot, floorIndex - 1)
	local halfW, halfD = floorRoot.Size.X / 2, floorRoot.Size.Z / 2
	local offset = MuseumLayout.floorOffset(floorIndex)
	local function piece(x0: number, x1: number, z0: number, z1: number)
		if x1 - x0 < 0.05 or z1 - z0 < 0.05 then
			return
		end
		local slab = floorRoot:Clone()
		slab.Name = "Slab"
		slab.Size = Vector3.new(x1 - x0, floorRoot.Size.Y, z1 - z0)
		slab.CFrame = floorRoot.CFrame * CFrame.new((x0 + x1) / 2, offset, (z0 + z1) / 2)
		slab.Parent = group
	end
	piece(-halfW, halfW, -halfD, layout.holeZ0) -- avant de la trouée, toute la largeur
	piece(-halfW, halfW, layout.holeZ1, halfD) -- après la trouée, toute la largeur
	if layout.left then
		piece(layout.xMax, halfW, layout.holeZ0, layout.holeZ1) -- à côté de la trouée (côté opposé au mur de l'escalier)
	else
		piece(-halfW, layout.xMin, layout.holeZ0, layout.holeZ1)
	end
end

-- ÉCLAIRAGE des étages (le monde a une lumière ambiante nulle : tout ce que la dalle du dessus couvre est NOIR sans lampes). Un étage COUVERT (il y a un étage au-dessus) reçoit des dalles
-- lumineuses collées sous le plafond (cinq : quatre au-dessus des socles, une au-dessus de l'escalier) ; l'étage du HAUT (à ciel ouvert) reçoit deux lampadaires. Les lumières n'ont pas d'ombres
-- (peu coûteuses sur téléphone) et leurs positions suivent la taille réelle du sol. Quand un étage est construit au-dessus, l'ancien étage du haut passe de lampadaires à dalles.
-- `downOnly` (dalles, 2026-12-22) : la lumière part vers le bas seulement. En PointLight elle traversait la dalle : aux étages, les lampes du
-- dessous et du dessus s'additionnaient et les reliques dorées ou blanches étaient brûlées.
local function lightPart(
	group: Model,
	name: string,
	size: Vector3,
	cf: CFrame,
	shape: Enum.PartType?,
	downOnly: boolean?
): BasePart
	local bulb = Instance.new("Part")
	bulb.Name = name
	if shape ~= nil then
		bulb.Shape = shape
	end
	bulb.Anchored = true
	bulb.CanCollide = false
	bulb.CanQuery = false
	bulb.CanTouch = false
	bulb.CastShadow = false
	bulb.Size = size
	bulb.Material = Enum.Material.Neon
	bulb.Color = Color3.fromRGB(255, 232, 190)
	bulb.CFrame = cf
	bulb.Parent = group
	local light: Light
	if downOnly then
		local panel = Instance.new("SurfaceLight")
		panel.Face = Enum.NormalId.Bottom
		panel.Angle = 160
		panel.Range = 30
		panel.Brightness = 1.1
		light = panel
	else
		local lamp = Instance.new("PointLight")
		lamp.Range = 34
		lamp.Brightness = 1.6
		light = lamp
	end
	light.Color = Color3.fromRGB(255, 232, 190)
	light.Shadows = false
	light.Parent = bulb
	return bulb
end

local function buildLighting(model: Model, floorRoot: BasePart, floorIndex: number, covered: boolean)
	local folder = model:FindFirstChild("Lights")
	if folder == nil then
		folder = Instance.new("Folder")
		folder.Name = "Lights"
		folder.Parent = model
	end
	local kind = if covered then "panels" else "lamps"
	local existing = (folder :: Instance):FindFirstChild("Floor_" .. floorIndex)
	if existing ~= nil then
		if existing:GetAttribute("Kind") == kind then
			return
		end
		existing:Destroy() -- l'étage vient d'être couvert : les lampadaires font place aux dalles lumineuses
	end
	local group = Instance.new("Model")
	group.Name = "Floor_" .. floorIndex
	group:SetAttribute("Kind", kind)
	local halfW, halfD = floorRoot.Size.X / 2, floorRoot.Size.Z / 2
	local offset = MuseumLayout.floorOffset(floorIndex)
	local baseY = offset + floorRoot.Size.Y / 2
	if covered then
		-- Dalles au plafond : le dessous de la dalle du dessus est à (floorHeight - épaisseur / 2) du sol de cet étage.
		local ceilingY = offset + Settings.Museum.floorHeight - floorRoot.Size.Y / 2 - 0.15
		local forward = (floorIndex % 2 == 1) -- volée impaire : elle monte vers +Z, la trouée est au fond ; paire : l'inverse
		local stairZ = if forward then -halfD * 0.55 else halfD * 0.55
		local spots = {
			Vector2.new(-halfW * 0.3, -halfD * 0.5),
			Vector2.new(halfW * 0.4, -halfD * 0.5),
			Vector2.new(-halfW * 0.3, halfD * 0.5),
			Vector2.new(halfW * 0.4, halfD * 0.5),
			Vector2.new(
				if forward
					then -halfW + Settings.Museum.stairs.width / 2 + 0.3
					else halfW - Settings.Museum.stairs.width / 2 - 0.3,
				stairZ
			),
		}
		for index, spot in spots do
			lightPart(
				group,
				"Panel" .. index,
				Vector3.new(6, 0.3, 6),
				floorRoot.CFrame * CFrame.new(spot.X, ceilingY, spot.Y),
				nil,
				true
			)
		end
		local soft = Look.bounce.museum
		local bounce = Instance.new("Part")
		bounce.Name = "Bounce"
		bounce.Anchored = true
		bounce.CanCollide = false
		bounce.CanQuery = false
		bounce.CanTouch = false
		bounce.CastShadow = false
		bounce.Transparency = 1
		bounce.Size = Vector3.one
		bounce.CFrame = floorRoot.CFrame * CFrame.new(0, ceilingY - soft.below, 0)
		local glow = Instance.new("PointLight")
		glow.Range = soft.range
		glow.Brightness = soft.brightness
		glow.Color = soft.color
		glow.Shadows = false
		glow.Parent = bounce
		bounce.Parent = group
	else
		local spots = { Vector2.new(halfW - 5, -(halfD - 8)), Vector2.new(halfW - 5, halfD - 8) }
		for index, spot in spots do
			local pole = Instance.new("Part")
			pole.Name = "LampPole" .. index
			pole.Anchored = true
			pole.Size = Vector3.new(0.7, 6, 0.7)
			pole.Material = Enum.Material.Metal
			pole.Color = Color3.fromRGB(168, 119, 20)
			pole.CFrame = floorRoot.CFrame * CFrame.new(spot.X, baseY + 3, spot.Y)
			pole.Parent = group
			lightPart(
				group,
				"LampBulb" .. index,
				Vector3.new(2, 2, 2),
				floorRoot.CFrame * CFrame.new(spot.X, baseY + 6.8, spot.Y),
				Enum.PartType.Ball
			)
		end
	end
	group.Parent = folder
end

-- Construit l'étage `floorIndex` (2, 3...) : dalle trouée, quatre murs en vitre, escalier depuis l'étage d'en dessous. Les socles et lampadaires sont ajoutés à part.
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
	buildSlab(group, floorRoot, floorIndex)
	buildStairs(group, floorRoot, floorIndex - 1)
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
	-- Murs avant et arrière PLEINS (les étages n'ont ni porte sur la plaza ni salle de coffres) : pris dans l'orientation du sol, avec l'aspect (vitre) du mur du fond du rez-de-chaussée.
	local look = model:FindFirstChild("BackWall")
	for _, side in { -1, 1 } do
		local wall: BasePart
		if look ~= nil and look:IsA("BasePart") then
			wall = look:Clone()
		else
			wall = Instance.new("Part")
			wall.Anchored = true
			wall.Material = Enum.Material.SmoothPlastic
			wall.Transparency = 0.92
			wall.Reflectance = 0
		end
		wall.Size = Vector3.new(floorRoot.Size.X, wallHeight, 1.4)
		wall.CFrame = floorRoot.CFrame
			* CFrame.new(0, offset + floorRoot.Size.Y / 2 + wallHeight / 2, side * (floorRoot.Size.Z / 2 + 0.7))
		wall.Parent = group
	end
	group.Parent = folder
end

-- TOIT (2026-12-28, « il n'y a pas de toit sur la base ») : un plafond posé sur les murs du dernier étage et deux pentes au-dessus, derrière le
-- fronton. Refait à chaque changement d'étage. La salle des coffres a son propre toit plat, à la hauteur de ses murs.
local function buildRoof(model: Model, floorRoot: BasePart, floors: number)
	local old = model:FindFirstChild("Roof")
	if old ~= nil then
		old:Destroy()
	end
	local look = Settings.Museum.roof
	local group = Instance.new("Model")
	group.Name = "Roof"
	local function dress(part: BasePart, name: string, color: Color3): BasePart
		part.Name = name
		part.Anchored = true
		part.CanTouch = false
		part.CastShadow = false -- le dôme éclaire l'extérieur ; des ombres de toit noirciraient les musées voisins
		part.Material = Enum.Material.SmoothPlastic
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.Color = color
		part.Parent = group
		return part
	end
	local width, depth = floorRoot.Size.X, floorRoot.Size.Z
	local thickness = floorRoot.Size.Y
	-- Même hauteur que la dalle d'un étage de plus : les dalles lumineuses se posent dessous comme aux autres étages.
	local ceilingY = MuseumLayout.floorOffset(floors) + Settings.Museum.floorHeight
	local ceiling = dress(Instance.new("Part"), "Ceiling", look.ceiling)
	ceiling.Size = Vector3.new(width, thickness, depth)
	ceiling.CFrame = floorRoot.CFrame * CFrame.new(0, ceilingY, 0)
	local base = ceilingY + thickness / 2
	for _, side in { -1, 1 } do
		-- Le haut d'un WedgePart est du côté +Z : on tourne ce côté vers le faîte.
		local slope = dress(Instance.new("WedgePart"), "Slope", look.color)
		slope.Size = Vector3.new(depth, look.rise, width / 2)
		slope.CFrame = floorRoot.CFrame
			* CFrame.new(side * width / 4, base + look.rise / 2, 0)
			* CFrame.Angles(0, -side * math.pi / 2, 0)
	end
	local ridge = dress(Instance.new("Part"), "Ridge", look.trim)
	ridge.Size = Vector3.new(1.2, 1.2, depth)
	ridge.CFrame = floorRoot.CFrame * CFrame.new(0, base + look.rise, 0)

	local vault = model:FindFirstChild("VaultRoom")
	local vaultFloor = vault and vault:FindFirstChild("VaultFloor")
	if vaultFloor ~= nil and vaultFloor:IsA("BasePart") then
		-- La salle des coffres n'a que deux hauteurs possibles (FacadeRules.plan : elle ne monte jamais au-dessus du dessin d'origine).
		local facade = Settings.Museum.facade
		local top = if floors >= facade.designFloors then facade.designTop else FacadeRules.wallTop(1)
		local lid = dress(Instance.new("Part"), "VaultCeiling", look.color)
		lid.Size = Vector3.new(vaultFloor.Size.X, thickness, vaultFloor.Size.Z)
		lid.CFrame = vaultFloor.CFrame * CFrame.new(0, top + thickness / 2, 0)
		lightPart(
			group,
			"VaultLamp",
			Vector3.new(6, 0.3, 4),
			vaultFloor.CFrame * CFrame.new(0, facade.groundTop - 1, 0)
		)
	end
	group.Parent = model
end

function buildFloors(model: Model, floorRoot: BasePart, count: number)
	local built = model:GetAttribute("FloorCount")
	local current = if type(built) == "number" then built else 1
	for floorIndex = current + 1, count do
		buildFloor(model, floorRoot, floorIndex)
	end
	model:SetAttribute("FloorCount", math.max(count, current))
	local total = math.max(count, current)
	MuseumFacade.apply(model, total)
	for floorIndex = 1, total do
		buildLighting(model, floorRoot, floorIndex, true) -- tous couverts : le dernier étage a un toit
	end
	if total ~= current or model:FindFirstChild("Roof") == nil then
		buildRoof(model, floorRoot, total)
	end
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

-- Catalogue publié pour l'affichage (liste des items découverts et bonus de revenu) ; le serveur ne le relit jamais.
-- À appeler aussi quand une relique entre dans la Réserve (musée plein) : aucun socle ne change, mais le Catalogue si.
function MuseumService.publishCodex(player: Player)
	local data = DataService.get(player)
	if data == nil then
		return
	end
	player:SetAttribute("Codex", CodexRules.encode(data.codex))
	-- Toute relique gagnée passe par ici (musée ou Réserve) : un seul endroit pour découvrir les mutations.
	CodexRules.discoverMutations(data.mutations, data.relics)
	CodexRules.discoverMutations(data.mutations, data.loot.reserve)
	player:SetAttribute("CodexMutations", CodexRules.encodeMutations(data.mutations))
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

-- Réécrit les attributs de tous les socles du joueur depuis sa sauvegarde.
function MuseumService.refreshDisplay(player: Player)
	local model = assigned[player]
	local data = DataService.get(player)
	MuseumService.publishCodex(player)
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
	toData.relics[relicId] = { item = record.item, mutation = record.mutation, slot = slot, paid = record.paid }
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
-- `paid` : la relique sort d'une caisse PAYÉE (marquée pour PolicyService, voir TradeService).
function MuseumService.addRelic(player: Player, itemId: string, mutationId: string?, paid: boolean?): (string?, string?)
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
	data.relics[relicId] =
		{ item = itemId, mutation = mutationId, slot = slot, paid = if paid == true then true else nil }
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
			-- La façade de la place est dessinée pour 2 niveaux : tous les musées démarrent à 1 étage.
			MuseumFacade.capture(child)
			local floor = child:FindFirstChild("Floor")
			if floor ~= nil and floor:IsA("BasePart") then
				buildFloors(child, floor, 1)
			end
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
		release(player)
	end)
	for _, player in Players:GetPlayers() do
		MuseumService.assign(player)
	end
end

return MuseumService
