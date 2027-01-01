--!strict

-- Règles PURES du Gouffre (refonte 2026-12-19). Partagées serveur (qui décide) et client (qui dessine la grille et prévoit les animations).
-- Aucun accès au jeu ni à la sauvegarde : tout arrive par argument, donc tout se teste hors Studio (tools/lune).
--
-- Repère : x et z = colonne (entiers, 0 au centre), y = profondeur (1 = surface, augmente en descendant).
-- La FORME (couche, bloc spécial) vient de la graine publique (SeededRandom) ; le BUTIN est tiré par le serveur avec un vrai hasard (rollLoot).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Pit = require(ReplicatedStorage.Shared.Config.Pit)
local Relics = require(ReplicatedStorage.Shared.Config.Relics)
local SeededRandom = require(ReplicatedStorage.Shared.SeededRandom)
local PitDecorKit = require(ReplicatedStorage.Shared.PitDecorKit)
local Wings = require(ReplicatedStorage.Shared.Config.Wings)

export type Block = {
	layerIndex: number,
	layer: Pit.Layer,
	special: Pit.Special?,
	health: number, -- PV réels (échelle du Site et facteur du bloc spécial compris)
}

export type Loot = {
	coins: number,
	fragments: number,
	gangue: { rarity: string, size: string }?,
}

local PitRules = {}

local SPECIAL_SALT = 7

local sitesById: { [string]: Pit.Site } = {}
for _, site in Pit.Sites do
	sitesById[site.id] = site
end

local rarityOrder: { [string]: number } = {}
local raritiesByOrder: { Relics.Rarity } = {}
for _, rarity in Relics.Rarities do
	rarityOrder[rarity.id] = rarity.order
	raritiesByOrder[rarity.order] = rarity
end

-- Profondeur totale et couche de chaque rangée, calculées une fois.
local layerOfRow: { number } = {}
for index, layer in Pit.Layers do
	for _ = 1, layer.rows do
		table.insert(layerOfRow, index)
	end
end
PitRules.depth = #layerOfRow

function PitRules.getSite(siteId: any): Pit.Site?
	if type(siteId) ~= "string" then
		return nil
	end
	local site = sitesById[siteId]
	-- Studio : un Site coupé se regarde avant sa sortie (DevHooks « pitSite »).
	if site == nil or not (site.enabled or RunService:IsStudio()) then
		return nil
	end
	return site
end

-- Site du Gouffre pour une Aile (le Site du serveur, lui, vient de PitRules.siteForPlayers).
function PitRules.siteForWing(wing: string): Pit.Site?
	for _, site in Pit.Sites do
		if site.wing == wing and site.enabled then
			return site
		end
	end
	return nil
end

-- Site du Gouffre pour les joueurs présents (décision du propriétaire, 2026-12-20) : la MOYENNE des Ailes de chacun (rang dans Config/Wings),
-- arrondie au plus proche, et vers le bas en cas d'égalité (on protège les débutants : un Site trop dur, c'est des blocs 45 fois plus solides).
-- Le matchmaking regroupe déjà par palier ; la moyenne règle les serveurs mélangés (un ami d'un autre palier, un Rebirth en pleine partie).
-- `wingIds` : la meilleure Aile de chaque joueur. Renvoie le Site actif dont l'Aile a le rang le plus haut sans dépasser la moyenne.
-- Exception (01/01/2027) : un Site pas plus dur que le Classique (healthScale 1) s'affiche dès qu'UN joueur a atteint son Aile.
function PitRules.siteForPlayers(wingIds: { string }): Pit.Site
	local orderOf: { [string]: number } = {}
	local rank = 0
	for _, wing in Wings.List do
		if wing.enabled then -- une Aile coupée ne décale pas la moyenne
			rank += 1
			orderOf[wing.id] = rank
		end
	end
	local total, count, highest = 0, 0, 1
	for _, id in wingIds do
		local order = orderOf[id]
		if order ~= nil then
			total += order
			count += 1
			highest = math.max(highest, order)
		end
	end
	local target = if count > 0 then math.ceil(total / count - 0.5) else 1
	local best: Pit.Site? = nil
	local bestOrder = -math.huge
	for _, candidate in Pit.Sites do
		local order = orderOf[candidate.wing]
		local limit = if candidate.healthScale <= 1 then highest else target
		if candidate.enabled and order ~= nil and order <= limit and order > bestOrder then
			best, bestOrder = candidate, order
		end
	end
	return best or (PitRules.getSite("Classic") :: Pit.Site)
end

local function isInteger(value: any): boolean
	return type(value) == "number" and value == value and math.floor(value) == value
end

-- La case (x, y, z) fait-elle partie du Gouffre ? Rejette tout ce qui n'est pas un entier (le client n'est jamais cru).
function PitRules.inBounds(x: any, y: any, z: any): boolean
	if not (isInteger(x) and isInteger(y) and isInteger(z)) then
		return false
	end
	local r = Pit.Grid.radius
	return y >= 1 and y <= PitRules.depth and x * x + z * z <= r * r
end

-- Nombre de colonnes du Gouffre (sert à la jauge commune).
function PitRules.columnCount(): number
	local r = Pit.Grid.radius
	local count = 0
	for x = -r, r do
		for z = -r, r do
			if x * x + z * z <= r * r then
				count += 1
			end
		end
	end
	return count
end

function PitRules.layerIndexAt(y: number): number
	return layerOfRow[math.clamp(y, 1, PitRules.depth)]
end

-- Bloc à la case (x, y, z) pour cette graine. Même résultat partout (serveur, clients, tests).
-- `plain` : bloc d'éboulis (Pit.Rubble), toujours ordinaire, sans bloc spécial (sinon les dynamites et blocs dorés renaîtraient).
function PitRules.blockAt(site: Pit.Site, seed: number, x: number, y: number, z: number, plain: boolean?): Block
	local layerIndex = PitRules.layerIndexAt(y)
	local layer = Pit.Layers[layerIndex]
	local roll = SeededRandom.at(seed, x, y, z, SPECIAL_SALT) * 100
	local special: Pit.Special? = nil
	local cumulative = 0
	for _, candidate in Pit.Specials do
		if not plain and not layer.core and layerIndex >= candidate.fromLayer then
			cumulative += candidate.chance
			if roll < cumulative then
				special = candidate
				break
			end
		end
	end
	local health = layer.health * site.healthScale
	if special ~= nil then
		health = if special.healthFactor <= 0 then 1 else health * special.healthFactor
	end
	return { layerIndex = layerIndex, layer = layer, special = special, health = math.max(1, math.floor(health)) }
end

-- Clé texte d'une case (tables de blocs cassés et de dégâts côté serveur).
function PitRules.key(x: number, y: number, z: number): string
	return x .. "," .. y .. "," .. z
end

local NEIGHBOURS = {
	{ 1, 0, 0 },
	{ -1, 0, 0 },
	{ 0, 0, 1 },
	{ 0, 0, -1 },
	{ 0, -1, 0 }, -- au-dessus (y diminue en remontant)
	{ 0, 1, 0 },
}

-- Un bloc se frappe seulement s'il est à l'air libre : à la surface, ou à côté d'une case déjà cassée, ou au bord du Gouffre (paroi).
-- Empêche de creuser à travers la roche pleine (un tricheur qui viserait directement le fond).
function PitRules.isExposed(broken: { [string]: boolean }, x: number, y: number, z: number): boolean
	if y == 1 then
		return true
	end
	for _, offset in NEIGHBOURS do
		local nx, ny, nz = x + offset[1], y + offset[2], z + offset[3]
		if ny >= 1 and broken[PitRules.key(nx, ny, nz)] then
			return true
		end
	end
	return false
end

-- La pioche de ce niveau peut-elle abîmer ce bloc ? (permis de profondeur)
function PitRules.canMine(pickaxeLevel: number, block: Block): boolean
	return pickaxeLevel >= block.layer.minPickaxe
end

-- Le bloc casse-t-il ? `damage` = dégâts cumulés, `hitters` = nombre de joueurs différents qui l'ont frappé.
function PitRules.isBroken(block: Block, damage: number, hitters: number): boolean
	local needed = if block.special ~= nil then block.special.minHitters else 1
	return damage >= block.health and hitters >= needed
end

-- Rareté d'une Gangue d'après les poids de la couche. `luck` (>= 1) multiplie le poids des raretés Rares et au-delà ; `boost` monte d'autant
-- de raretés (bloc géant). `random` rend un nombre dans [0, 1) : Random.new():NextNumber côté serveur, un flux fixe dans les tests.
function PitRules.rollRarity(layer: Pit.Layer, luck: number, boost: number, random: () -> number): string
	local entries: { { id: string, weight: number } } = {}
	local total = 0
	for _, rarity in Relics.Rarities do
		local weight = layer.rarityWeights[rarity.id]
		if weight ~= nil and weight > 0 then
			if rarity.order >= 3 then
				weight *= math.max(1, luck)
			end
			total += weight
			table.insert(entries, { id = rarity.id, weight = weight })
		end
	end
	local pick = entries[#entries].id
	local roll = random() * total
	for _, entry in entries do
		roll -= entry.weight
		if roll < 0 then
			pick = entry.id
			break
		end
	end
	if boost > 0 then
		local order = math.min(#raritiesByOrder, rarityOrder[pick] + boost)
		pick = raritiesByOrder[order].id
	end
	return pick
end

function PitRules.sizeOf(rarityId: string): string
	return Pit.GangueSizeByRarity[rarityId] or "small"
end

-- Butin d'un bloc cassé, tiré par le SERVEUR. `luck` : boosts de chance (potion, événement, ami proche), `coinBonus` : multiplicateur de pièces
-- (Renommée, VIP...). Les monnaies ne sont écrites que par leurs services (EconomyService, FragmentService) : ici on ne fait que calculer.
-- `gangueFactor` (optionnel) multiplie la chance de Gangue (Ferveur du Noyau, Pit.Fervor).
function PitRules.rollLoot(
	site: Pit.Site,
	block: Block,
	luck: number,
	coinBonus: number,
	random: () -> number,
	gangueFactor: number?
): Loot
	local special = block.special
	local coinFactor = if special ~= nil then special.coinFactor else 1
	-- Avec un bonus, arrondi vers le HAUT : sinon un bloc de surface (2 pièces) x1,15 redonnait 2 et le bonus disparaissait.
	local rawCoins = block.layer.coins * site.coinScale * coinFactor * math.max(1, coinBonus)
	local coins = if coinBonus > 1 then math.ceil(rawCoins - 1e-9) else math.floor(rawCoins)
	local fragments = if special ~= nil then special.fragments else 0
	if random() * 100 < block.layer.fragmentChance then
		fragments += 1
	end
	local gangueChance = (block.layer.gangueChance + (if special ~= nil then special.gangueBonus else 0))
		* math.max(1, gangueFactor or 1)
	local gangue = nil
	if random() * 100 < gangueChance then
		local rarity = PitRules.rollRarity(block.layer, luck, if special ~= nil then special.rarityBoost else 0, random)
		gangue = { rarity = rarity, size = PitRules.sizeOf(rarity) }
	end
	return { coins = coins, fragments = fragments, gangue = gangue }
end

-- Cases qui sautent avec une dynamite en (x, y, z) : le cube de rayon `blast`, dans le Gouffre, sauf la dynamite elle-même.
function PitRules.blastArea(x: number, y: number, z: number, blast: number): { { number } }
	local out: { { number } } = {}
	for dx = -blast, blast do
		for dy = -blast, blast do
			for dz = -blast, blast do
				if
					not (dx == 0 and dy == 0 and dz == 0)
					and PitRules.inBounds(x + dx, y + dy, z + dz)
					and not PitRules.isCoreRow(y + dy) -- la dynamite n'entame pas le Noyau
				then
					table.insert(out, { x + dx, y + dy, z + dz })
				end
			end
		end
	end
	return out
end

-- Blocs qu'une dynamite ACHETÉE peut casser autour du centre (x, y, z), centre compris : encore là, hors Noyau, et permis par la pioche du joueur
-- (la dynamite n'est pas un raccourci vers la profondeur).
function PitRules.dynamiteCells(
	broken: { [string]: boolean },
	pickaxe: number,
	x: number,
	y: number,
	z: number
): { { number } }
	local cells = PitRules.blastArea(x, y, z, Pit.Dynamite.radius)
	if PitRules.inBounds(x, y, z) and not PitRules.isCoreRow(y) then
		table.insert(cells, { x, y, z })
	end
	local out: { { number } } = {}
	for _, cell in cells do
		local layer = Pit.Layers[PitRules.layerIndexAt(cell[2])]
		if
			not broken[PitRules.key(cell[1], cell[2], cell[3])]
			and math.max(pickaxe, Pit.Dynamite.minPickaxe) >= layer.minPickaxe
		then
			table.insert(out, cell)
		end
	end
	return out
end

-- Meilleur endroit pour la dynamite près de la case (x, y, z) du joueur : le cube qui a le plus de blocs, le plus proche en cas d'égalité.
-- Rend nil s'il n'y a pas assez de blocs (Pit.Dynamite.minBlocks).
function PitRules.dynamiteSpot(
	broken: { [string]: boolean },
	pickaxe: number,
	x: number,
	y: number,
	z: number
): { { number } }?
	local best: { { number } }? = nil
	local bestCount, bestDistance = Pit.Dynamite.minBlocks - 1, math.huge
	for dx = -2, 2 do
		for dy = -2, 3 do
			for dz = -2, 2 do
				local cells = PitRules.dynamiteCells(broken, pickaxe, x + dx, y + dy, z + dz)
				local distance = dx * dx + dy * dy + dz * dz
				if #cells > bestCount or (#cells == bestCount and distance < bestDistance) then
					best, bestCount, bestDistance = cells, #cells, distance
				end
			end
		end
	end
	return if bestCount >= Pit.Dynamite.minBlocks then best else nil
end

-- Chances affichées avant l'achat, pour une couche : Gangue par bloc (en %), puis rareté d'une Gangue (somme 100 %), sans boost de chance.
function PitRules.gangueOdds(layerIndex: number): (number, { { id: string, percent: number } })
	local layer = Pit.Layers[layerIndex]
	local total = 0
	for _, weight in layer.rarityWeights do
		total += weight
	end
	local list = {}
	for _, rarity in Relics.Rarities do
		local weight = layer.rarityWeights[rarity.id]
		if weight ~= nil and weight > 0 then
			table.insert(list, { id = rarity.id, percent = weight / total * 100 })
		end
	end
	return layer.gangueChance, list
end

-- Case du Gouffre qui contient ce décalage par rapport à l'origine (inverse de worldOffset).
function PitRules.cellAt(ox: number, oy: number, oz: number): (number, number, number)
	local size = Pit.Grid.blockSize
	return math.round(ox / size), math.round(-oy / size + 0.5), math.round(oz / size)
end

-- Rangée du Noyau (couche « core », la dernière) : ses blocs cassés ouvrent le Tombeau (décision du propriétaire, 2026-12-21).
function PitRules.isCoreRow(y: number): boolean
	return y >= 1 and y <= PitRules.depth and Pit.Layers[PitRules.layerIndexAt(y)].core == true
end

-- Nombre de blocs du Noyau dans tout le Gouffre.
function PitRules.coreBlockCount(): number
	local rows = 0
	for _, layer in Pit.Layers do
		if layer.core then
			rows += layer.rows
		end
	end
	return rows * PitRules.columnCount()
end

-- Blocs du Noyau à casser pour ouvrir le Tombeau : `blocksPerPlayer` par joueur présent (0 compte comme 1), jamais plus que
-- `maxCoreShare` du Noyau. Proportionnel : le rythme ne dépend presque pas du nombre de joueurs (tools/lune/sim_tomb).
function PitRules.tombNeeded(playerCount: number?): number
	local tomb = Pit.Tomb
	local players = math.max(1, math.floor(playerCount or 1))
	local cap = math.floor(PitRules.coreBlockCount() * tomb.maxCoreShare)
	return math.max(1, math.min(tomb.blocksPerPlayer * players, cap))
end

-- Paliers de la Ferveur du Noyau atteints (0 à #Pit.Fervor.steps) : part du seuil du Tombeau déjà cassée.
function PitRules.fervorStep(coreBroken: number, needed: number): number
	local reached = 0
	for index, share in Pit.Fervor.steps do
		if coreBroken >= math.ceil(needed * share) then
			reached = index
		end
	end
	return reached
end

-- La Ferveur est-elle active à l'instant `now` (heure serveur partagée) ? `untilTime` est publié par le serveur.
function PitRules.fervorActive(untilTime: any, now: number): boolean
	return type(untilTime) == "number" and now < untilTime
end

-- `coreBroken` = blocs du Noyau cassés depuis la graine (compté par le serveur).
function PitRules.isTombOpen(coreBroken: number, playerCount: number?): boolean
	return coreBroken >= PitRules.tombNeeded(playerCount)
end

-- Le Noyau est bien entamé : on prévient le serveur une fois (à `soonFactor` du seuil).
function PitRules.isTombSoon(coreBroken: number, playerCount: number?): boolean
	return coreBroken >= PitRules.tombNeeded(playerCount) * Pit.Tomb.soonFactor
end

-- État de la porte scellée, pour le panneau du client (TombUI) : blocs du Noyau cassés, blocs à casser (selon le nombre de joueurs),
-- secondes avant la fin du délai minimum. `reached` vient du serveur (compte du Noyau, envoyé avec PitState et PitBroken) ;
-- `minOpenAt` = heure serveur partagée (GetServerTimeNow) où le délai minimum se termine.
function PitRules.tombDoorStatus(
	reached: number,
	playerCount: number,
	minOpenAt: number,
	now: number
): { reached: number, needed: number, waitSeconds: number }
	return {
		reached = math.max(0, math.floor(reached)),
		needed = PitRules.tombNeeded(playerCount),
		waitSeconds = math.max(0, math.ceil(minOpenAt - now)),
	}
end

-- Éboulis (Pit.Rubble) : rangées concernées, depuis le haut.
function PitRules.rubbleRows(): number
	local rows = 0
	for index = 1, math.min(Pit.Rubble.layers, #Pit.Layers) do
		rows += Pit.Layers[index].rows
	end
	return rows
end

-- Cases que les éboulis peuvent remplir : vides, dans les rangées d'éboulis, et posées sur du plein (la case du dessous n'est pas
-- cassée). Le remplissage monte donc par le bas et ne bouche jamais l'entrée d'un puits plus profond.
function PitRules.rubbleCandidates(broken: { [string]: boolean }): { { number } }
	local limit = PitRules.rubbleRows()
	local list: { { number } } = {}
	for key in broken do
		local sx, sy, sz = string.match(key, "^(-?%d+),(-?%d+),(-?%d+)$")
		local x, y, z = tonumber(sx), tonumber(sy), tonumber(sz)
		if x ~= nil and y ~= nil and z ~= nil and y <= limit and not broken[PitRules.key(x, y + 1, z)] then
			table.insert(list, { x, y, z })
		end
	end
	return list
end

-- Part des cases des rangées d'éboulis qui sont vides (0 à 1).
function PitRules.rubbleEmptyShare(broken: { [string]: boolean }): number
	local limit = PitRules.rubbleRows()
	local empty = 0
	for key in broken do
		local _, sy = string.match(key, "^(-?%d+),(-?%d+),(-?%d+)$")
		local y = tonumber(sy)
		if y ~= nil and y <= limit then
			empty += 1
		end
	end
	return empty / (PitRules.columnCount() * limit)
end

-- Nombre de cases remplies à chaque passage des éboulis : 0 sans joueur, ou tant que les couches du haut restent assez pleines.
function PitRules.rubbleCount(playerCount: number, emptyShare: number): number
	if playerCount <= 0 or emptyShare < Pit.Rubble.minEmptyShare then
		return 0
	end
	return math.ceil(playerCount / math.max(1, Pit.Rubble.playersPerCell))
end

-- Délai minimum (décision du 2026-12-21) : pas d'ouverture par le fond avant `minWaitSeconds` après la graine, même fond atteint.
function PitRules.tombAllowed(seededAt: number, now: number): boolean
	return now - seededAt >= Pit.Tomb.minWaitSeconds
end

-- Ouverture forcée : après `maxWaitSeconds` sans Tombeau depuis la dernière graine (décision du propriétaire : 1 h, un événement régulier).
function PitRules.tombForced(seededAt: number, now: number): boolean
	return now - seededAt >= Pit.Tomb.maxWaitSeconds
end

-- Colonnes où la porte du Tombeau peut se trouver : tout le puits (shaftRadius autour) doit tenir dans le Gouffre. Triées (déterministe).
function PitRules.doorCandidates(): { { number } }
	local r, shaft = Pit.Grid.radius, Pit.Tomb.shaftRadius
	local list = {}
	for x = -r, r do
		for z = -r, r do
			local fits = true
			for dx = -shaft, shaft do
				for dz = -shaft, shaft do
					if not PitRules.inBounds(x + dx, 1, z + dz) then
						fits = false
					end
				end
			end
			if fits then
				table.insert(list, { x, z })
			end
		end
	end
	return list
end

-- Colonne de la porte du Tombeau pour cette graine (décision du 2026-12-21 : plus toujours au centre). Rend x, z.
function PitRules.doorColumn(seed: number): (number, number)
	local candidates = PitRules.doorCandidates()
	local index = 1 + math.floor(SeededRandom.at(seed, 0, 0, 0, 77) * #candidates)
	local column = candidates[math.clamp(index, 1, #candidates)]
	return column[1], column[2]
end

-- Colonnes du puits qui s'effondre à l'ouverture, jusqu'à la porte du Tombeau (au fond, sous la colonne de la porte).
function PitRules.shaftColumns(seed: number): { { number } }
	local r = Pit.Tomb.shaftRadius
	local doorX, doorZ = PitRules.doorColumn(seed)
	local columns = {}
	for x = doorX - r, doorX + r do
		for z = doorZ - r, doorZ + r do
			if PitRules.inBounds(x, 1, z) then
				table.insert(columns, { x, z })
			end
		end
	end
	return columns
end

-- Côté de la porte du Tombeau, en studs : toute la largeur du puits (3 x 3 blocs, demande du propriétaire du 2026-12-22).
-- Rend le côté du cadre, puis celui du sceau (le cadre dépasse de 1,5 stud de chaque côté pour porter la moulure).
function PitRules.doorSize(): (number, number)
	local side = (2 * Pit.Tomb.shaftRadius + 1) * Pit.Grid.blockSize
	return side, side - 3
end

-- Position monde (centre du bloc) à partir de l'origine du Gouffre (haut de la surface, au centre).
function PitRules.worldOffset(x: number, y: number, z: number): (number, number, number)
	local size = Pit.Grid.blockSize
	return x * size, -(y - 0.5) * size, z * size
end

-- Aucun décor entre la caméra et un joueur posé au bord à cet angle (degrés) ?
function PitRules.startClear(degrees: number): boolean
	for _, decor in Pit.Start.decor do
		if math.abs((degrees - decor + 180) % 360 - 180) < Pit.Start.decorGap then
			return false
		end
	end
	return true
end

-- Angle (radians, depuis le centre) où poser un nouveau joueur sur le bord : du côté de son musée, là où il reste des blocs à creuser tout près.
function PitRules.startAngle(broken: { [string]: boolean }, homeAngle: number): number
	local r = Pit.Grid.radius
	local best, bestCount = homeAngle, -1
	for step = 0, 12 do
		-- 0, +15°, -15°, +30°... : on s'éloigne de la direction du musée seulement si le bord y est déjà creusé ou caché par le décor.
		local offset = math.ceil(step / 2) * math.rad(15) * (if step % 2 == 1 then 1 else -1)
		local angle = homeAngle + offset
		if not PitRules.startClear(math.deg(angle)) then
			continue
		end
		local px, pz = math.cos(angle) * Pit.Start.radius, math.sin(angle) * Pit.Start.radius
		local count = 0
		for x = -r, r do
			for z = -r, r do
				if PitRules.inBounds(x, 1, z) and not broken[PitRules.key(x, 1, z)] then
					local dx, dz = x * Pit.Grid.blockSize - px, z * Pit.Grid.blockSize - pz
					if dx * dx + dz * dz <= Pit.Start.view * Pit.Start.view then
						count += 1
					end
				end
			end
		end
		if count >= Pit.Start.minBlocks then
			return angle
		end
		if count > bestCount then
			best, bestCount = angle, count
		end
	end
	return best
end

-- Contrôle d'une config : poids positifs, raretés connues, couches croissantes. Rend (ok, raison).
function PitRules.validate(): (boolean, string?)
	for index, layer in Pit.Layers do
		local total = 0
		for rarityId, weight in layer.rarityWeights do
			if rarityOrder[rarityId] == nil then
				return false, "rareté inconnue " .. rarityId .. " (couche " .. index .. ")"
			end
			total += weight
		end
		if total <= 0 then
			return false, "couche sans rareté " .. index
		end
		local previous = Pit.Layers[index - 1]
		if (layer.minHits or 0) < 1 then
			return false, "couche " .. index .. " : minHits doit valoir au moins 1"
		end
		if layer.core and index ~= #Pit.Layers then
			return false, "couche " .. index .. " : le Noyau (core) doit être la dernière couche"
		end
		-- Le Noyau est dur par ses coups (PV = minHits, 1 dégât utile par coup), pas par ses PV : on compare alors les coups.
		if
			previous ~= nil
			and (
				(not layer.core and layer.health <= previous.health)
				or (layer.core and layer.minHits <= previous.minHits)
				or layer.minPickaxe < previous.minPickaxe
				or layer.minHits < previous.minHits
			)
		then
			return false, "couche " .. index .. " pas plus dure que la précédente"
		end
	end
	for _, site in Pit.Sites do
		if #site.colors ~= #Pit.Layers or #site.nameKeys ~= #Pit.Layers then
			return false, "Site " .. site.id .. " : une couleur et un nom par couche"
		end
		if #site.look.materials ~= #Pit.Layers then
			return false, "Site " .. site.id .. " : une matière par couche (look.materials)"
		end
		if #site.look.surfaces ~= #Pit.Layers then
			return false, "Site " .. site.id .. " : un son de surface par couche (look.surfaces)"
		end
		for _, surface in site.look.surfaces do
			if surface ~= "soft" and surface ~= "hard" then
				return false, "Site " .. site.id .. " : look.surfaces n'accepte que soft ou hard"
			end
		end
		for _, placement in site.look.decor do
			local resolved = PitDecorKit.resolve(placement.kit, placement.piece)
			if resolved == nil then
				return false,
					"Site " .. site.id .. " : pièce de décor inconnue " .. placement.kit .. "/" .. placement.piece
			end
			-- Le passage entre le bord du Gouffre et le rail du tapis roulant : une pièce au sol doit y tenir entière.
			local half = math.max(resolved.size.X, resolved.size.Z) * placement.scale / 2
			if
				placement.wall ~= true
				and (placement.radius - half < Pit.Decor.walkInner or placement.radius + half > Pit.Decor.walkOuter)
			then
				return false, "Site " .. site.id .. " : " .. placement.piece .. " déborde du passage autour du Gouffre"
			end
		end
		local art = site.look.door.art
		if art ~= nil and PitDecorKit.resolve(art.kit, art.piece) == nil then
			return false, "Site " .. site.id .. " : pièce de porte inconnue " .. art.kit .. "/" .. art.piece
		end
		for _, material in site.look.materials do
			if material == Enum.Material.Slate then
				return false, "Site " .. site.id .. " : Slate est réservé au bloc fissuré"
			end
		end
	end
	local ambience = Pit.Ambience
	if
		ambience.nearRadius <= (Pit.Grid.radius + 1) * Pit.Grid.blockSize
		or ambience.nearTintShare < 0
		or ambience.nearTintShare > 1
		or ambience.hazeRate < 0
	then
		return false, "Pit.Ambience : les abords doivent dépasser le bord du Gouffre"
	end
	-- Éboulis : jamais dans la couche du fond (on reboucherait la porte du Tombeau et le compte deviendrait trompeur).
	local rubble = Pit.Rubble
	if
		rubble.layers < 0
		or rubble.layers >= #Pit.Layers
		or rubble.intervalSeconds <= 0
		or rubble.playersPerCell < 1
		or rubble.minEmptyShare < 0
		or rubble.minEmptyShare >= 1
	then
		return false, "Pit.Rubble : réglages hors limites"
	end
	return true, nil
end

-- Phase du Tombeau à l'instant `now` (temps serveur partagé), pour le bandeau client (TombUI) : "open" puis "collapse", avec le temps restant.
-- `state` vient du remote PitState (tombOpen, collapsing, tombEndsAt, refillAt) : rien n'y est cru pour le jeu, seulement affiché.
function PitRules.tombPhase(state: any, now: number): (string?, number)
	if type(state) ~= "table" or type(state.tombEndsAt) ~= "number" or state.tombEndsAt <= 0 then
		return nil, 0
	end
	if state.tombOpen == true and now < state.tombEndsAt then
		return "open", state.tombEndsAt - now
	end
	if state.collapsing == true and type(state.refillAt) == "number" and now < state.refillAt then
		return "collapse", state.refillAt - now
	end
	return nil, 0
end

return PitRules
