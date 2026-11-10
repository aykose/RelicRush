--!strict

-- Tirage d'une relique : rareté d'abord (chance de Relics.Rarities), puis une relique au hasard dans cette
-- rareté pour l'Aile demandée, puis une mutation indépendante (au plus une). RNG serveur uniquement.
-- Les boosts de chance viennent de Config/Boosts : multiplicateur >= 1, plafonné, additionné en amont.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Boosts = require(ReplicatedStorage.Shared.Config.Boosts)
local Crates = require(ReplicatedStorage.Shared.Config.Crates)
local Mutations = require(ReplicatedStorage.Shared.Config.Mutations)
local Relics = require(ReplicatedStorage.Shared.Config.Relics)

export type Options = {
	wing: string?, -- Aile active, "Classic" (Aile de base) par défaut
	rarityLuck: number?, -- multiplicateur total de chance de rareté (>= 1)
	mutationLuck: number?, -- multiplicateur total de chance de mutation (>= 1)
	activeEvents: { [string]: boolean }?, -- événements en cours, pour les mutations d'événement
	unlockedWings: { string }?, -- rollFixedRarity, caisse universelle : Ailes débloquées du joueur (obligatoire pour la caisse universelle, sinon aucun tirage)
}

export type Roll = {
	itemId: string,
	rarityId: string,
	mutationId: string?,
}

local DEFAULT_WING = "Classic"

local rng = Random.new()

local RelicFactory = {}

local function clampLuck(luck: number?): number
	return math.clamp(luck or 1, 1, Boosts.Rules.maxMultiplier)
end

-- Index des reliques par Aile puis par rareté, construit une fois.
local itemsByWingAndRarity: { [string]: { [string]: { Relics.Item } } } = {}
local function index(wingKey: string, item: Relics.Item)
	local byRarity = itemsByWingAndRarity[wingKey]
	if byRarity == nil then
		byRarity = {}
		itemsByWingAndRarity[wingKey] = byRarity
	end
	local list = byRarity[item.rarity]
	if list == nil then
		list = {}
		byRarity[item.rarity] = list
	end
	table.insert(list, item)
end
for _, item in Relics.Items do
	if item.obtainable == false then
		continue -- récompense spéciale : hors tapis et hors caisses
	end
	index(item.wing, item)
	index(Crates.AnyWing, item) -- la caisse universelle tire dans TOUTES les ailes
end

-- Tire dans une liste de {poids, valeur} ; nil si le poids total est nul.
local function pickWeighted<T>(entries: { { weight: number, value: T } }): T?
	local total = 0
	for _, entry in entries do
		total += entry.weight
	end
	if total <= 0 then
		return nil
	end
	local target = rng:NextNumber() * total
	local cumulative = 0
	for _, entry in entries do
		cumulative += entry.weight
		if target < cumulative then
			return entry.value
		end
	end
	return entries[#entries].value
end

function RelicFactory.roll(options: Options?): Roll
	local opts: Options = options or {}
	local wing = opts.wing or DEFAULT_WING
	local rarityLuck = clampLuck(opts.rarityLuck)
	local mutationLuck = clampLuck(opts.mutationLuck)
	local byRarity = itemsByWingAndRarity[wing] or {}

	-- Rareté : seules celles qui ont au moins une relique dans cette Aile peuvent tomber.
	local rarityEntries = {}
	for _, rarity in Relics.Rarities do
		if byRarity[rarity.id] ~= nil then
			local weight = rarity.chance
			if rarity.order >= Boosts.Rules.rarityMinOrder then
				weight *= rarityLuck
			end
			table.insert(rarityEntries, { weight = weight, value = rarity })
		end
	end
	local rarity = pickWeighted(rarityEntries)
	assert(rarity ~= nil, `RelicFactory: aucune relique pour l'Aile {wing}`)

	local candidates = byRarity[rarity.id]
	local item = candidates[rng:NextInteger(1, #candidates)]

	-- Mutation : un seul jet ; le reste jusqu'à 100 % = aucune mutation.
	local mutationId: string? = nil
	local roll = rng:NextNumber() * 100
	local cumulative = 0
	for _, mutation in Mutations.List do
		-- Une mutation appartient à une Aile (ou à toutes) : seules celles de l'Aile de la relique tirée peuvent tomber.
		local isAvailable = (mutation.wing == nil or mutation.wing == item.wing)
			and (mutation.event == nil or (opts.activeEvents ~= nil and opts.activeEvents[mutation.event] == true))
		if isAvailable then
			cumulative += mutation.chance * mutationLuck
			if roll < cumulative then
				mutationId = mutation.id
				break
			end
		end
	end

	return { itemId = item.id, rarityId = rarity.id, mutationId = mutationId }
end

-- Tirage d'une relique d'une rareté IMPOSÉE (caisse : la rareté vient de CrateRules) dans une Aile : relique au hasard parmi celles de cette rareté, puis
-- mutation de l'Aile. Rend nil si l'Aile n'a aucune relique de cette rareté.
function RelicFactory.rollFixedRarity(wing: string, rarityId: string, options: Options?): Roll?
	local opts: Options = options or {}
	local candidates = (itemsByWingAndRarity[wing] or {})[rarityId]
	if wing == Crates.AnyWing then
		-- Caisse universelle : seulement les Ailes que le joueur a débloquées (sinon une caisse contournerait le verrou de Rebirth d'une Aile). Sans liste : refus (jamais « toutes les Ailes » par oubli).
		if opts.unlockedWings == nil then
			return nil
		end
		candidates = {}
		for _, unlockedWing in opts.unlockedWings do
			for _, item in (itemsByWingAndRarity[unlockedWing] or {})[rarityId] or {} do
				table.insert(candidates, item)
			end
		end
	end
	if candidates == nil or #candidates == 0 then
		return nil
	end
	local item = candidates[rng:NextInteger(1, #candidates)]
	local mutationLuck = clampLuck(opts.mutationLuck)
	local mutationId: string? = nil
	local roll = rng:NextNumber() * 100
	local cumulative = 0
	for _, mutation in Mutations.List do
		local isAvailable = (mutation.wing == nil or mutation.wing == item.wing)
			and (mutation.event == nil or (opts.activeEvents ~= nil and opts.activeEvents[mutation.event] == true))
		if isAvailable then
			cumulative += mutation.chance * mutationLuck
			if roll < cumulative then
				mutationId = mutation.id
				break
			end
		end
	end
	return { itemId = item.id, rarityId = rarityId, mutationId = mutationId }
end

-- Tire UNIQUEMENT une mutation de l'Aile `wing` avec une chance multipliée par `luck` (plafonnée à 20 pour éviter l'aberration). Sert aux récompenses spéciales (Rebirth 30).
function RelicFactory.rollMutationOnly(wing: string, luck: number): string?
	local factor = math.clamp(luck, 1, 20)
	local roll = rng:NextNumber() * 100
	local cumulative = 0
	for _, mutation in Mutations.List do
		if mutation.event == nil and mutation.wing == wing then
			cumulative += mutation.chance * factor
			if roll < cumulative then
				return mutation.id
			end
		end
	end
	return nil
end

return RelicFactory
