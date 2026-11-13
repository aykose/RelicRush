--!strict

-- Règles pures des caisses : tirage de rareté avec pitié, Fragments d'une expédition, revenu moyen. Aucun accès au jeu ni à la sauvegarde ; le hasard est
-- INJECTÉ (rng) pour que tout soit testable. Partagé serveur (qui tire) et client (qui affiche les chances et le compteur de pitié).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Crates = require(ReplicatedStorage.Shared.Config.Crates)
local Relics = require(ReplicatedStorage.Shared.Config.Relics)
local Wings = require(ReplicatedStorage.Shared.Config.Wings)

local CrateRules = {}

local rarityOrder: { [string]: number } = {}
for _, rarity in Relics.Rarities do
	rarityOrder[rarity.id] = rarity.order
end

function CrateRules.getCrate(crateId: string): Crates.Crate?
	for _, crate in Crates.List do
		if crate.id == crateId then
			return crate
		end
	end
	return nil
end

-- Les chances d'une caisse sont valides : raretés connues, positives, somme 100 (à 0,001 près).
function CrateRules.weightsValid(crate: Crates.Crate): boolean
	local total = 0
	for rarityId, weight in crate.weights do
		if rarityOrder[rarityId] == nil or not (weight >= 0) then
			return false
		end
		total += weight
	end
	return math.abs(total - 100) < 0.001
end

-- Chaque rareté qui a une chance de tomber possède au moins une relique dans l'Aile de la caisse, ou dans n'importe quelle Aile pour la caisse universelle (sinon l'ouverture
-- échouerait au tirage). Pour la caisse « Aile au choix » (Crates.ChooseWing) la vérification est faite POUR CHAQUE Aile activée : le joueur peut choisir n'importe laquelle.
local function wingCovers(wing: string?, rarityId: string): boolean
	for _, item in Relics.Items do
		if (wing == nil or item.wing == wing) and item.rarity == rarityId then
			return true
		end
	end
	return false
end

function CrateRules.coverageValid(crate: Crates.Crate): boolean
	for rarityId, weight in crate.weights do
		if weight > 0 then
			if crate.wing == Crates.ChooseWing then
				for _, wing in Wings.List do
					if wing.enabled and not wingCovers(wing.id, rarityId) then
						return false
					end
				end
			elseif not wingCovers(if crate.wing == Crates.AnyWing then nil else crate.wing, rarityId) then
				return false
			end
		end
	end
	return true
end

-- Tire une rareté parmi celles dont l'ordre est >= minOrder (poids = chances de la caisse). roll01 dans [0, 1).
local function pick(crate: Crates.Crate, minOrder: number, roll01: number): string
	local entries: { { id: string, weight: number } } = {}
	local total = 0
	for _, rarity in Relics.Rarities do -- parcours dans l'ordre fixe de la config : résultat déterministe
		local weight = crate.weights[rarity.id]
		if weight ~= nil and weight > 0 and rarity.order >= minOrder then
			table.insert(entries, { id = rarity.id, weight = weight })
			total += weight
		end
	end
	local target = roll01 * total
	local cumulative = 0
	for _, entry in entries do
		cumulative += entry.weight
		if target < cumulative then
			return entry.id
		end
	end
	return entries[#entries].id
end

-- État de pitié neuf : un compteur par règle (caisses ouvertes depuis la dernière de cette qualité).
function CrateRules.newPity(crate: Crates.Crate): { number }
	local counters = {}
	for _ in crate.pity do
		table.insert(counters, 0)
	end
	return counters
end

-- Tire la rareté d'UNE caisse. pity : compteurs actuels (non modifiés). Rend la rareté, les nouveaux compteurs, et si la pitié a forcé le résultat.
function CrateRules.roll(crate: Crates.Crate, pity: { number }, rng: () -> number): (string, { number }, boolean)
	local rarity = pick(crate, 1, rng())
	local forced = false
	-- Règle la plus exigeante dont le seuil est atteint : elle impose une rareté minimale.
	local required = 0
	for index, rule in crate.pity do
		if (pity[index] or 0) + 1 >= rule.everyN and rule.minRarityOrder > required then
			required = rule.minRarityOrder
		end
	end
	if required > 0 and rarityOrder[rarity] < required then
		rarity = pick(crate, required, rng())
		forced = true
	end
	local counters = {}
	for index, rule in crate.pity do
		-- Une règle repart de zéro dès qu'une rareté de sa qualité (ou mieux) tombe ; sinon le compteur avance.
		counters[index] = if rarityOrder[rarity] >= rule.minRarityOrder then 0 else (pity[index] or 0) + 1
	end
	return rarity, counters, forced
end

-- Fragments gagnés pour une fin d'expédition : "victory" ou "defeat" (défaite ou temps écoulé).
function CrateRules.fragmentsFor(outcome: string, rebirths: number?): number
	if outcome == "victory" then
		return Crates.Rewards.victoryFragments + Crates.Rewards.fragmentsPerRebirth * math.max(0, rebirths or 0)
	end
	return Crates.Rewards.defeatFragments
end

-- Revenu par seconde moyen d'UNE relique tirée dans cette caisse (pour comparer au tapis et régler l'équilibrage). Les mutations ne sont pas comptées.
function CrateRules.expectedIncome(weights: { [string]: number }): number
	local total = 0
	for _, rarity in Relics.Rarities do
		total += (weights[rarity.id] or 0) / 100 * rarity.income
	end
	return total
end

return CrateRules
