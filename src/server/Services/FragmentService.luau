--!strict

-- Fragments : SEUL endroit où data.loot.fragments change (comme EconomyService pour les pièces). Les Fragments se gagnent en expédition (RewardService) et se
-- dépensent en boutique (CrateService). Ils ne se vendent JAMAIS contre des Robux (sinon les caisses redeviendraient des loot boxes payantes). Les montants
-- invalides (négatif, NaN, fractionnaire, géant) sont refusés. La valeur est recopiée en attribut du joueur (Fragments) pour l'affichage seulement.

local DataService = require(script.Parent.DataService)

local MAX_FRAGMENTS = 1e9

local FragmentService = {}

local function validAmount(amount: any): boolean
	return type(amount) == "number"
		and amount == amount
		and amount > 0
		and amount <= MAX_FRAGMENTS
		and amount == math.floor(amount)
end

local function publish(player: Player, value: number)
	player:SetAttribute("Fragments", value)
end

function FragmentService.get(player: Player): number
	local data = DataService.get(player)
	return if data then data.loot.fragments else 0
end

-- Recopie la valeur en attribut (au chargement).
function FragmentService.refresh(player: Player)
	local data = DataService.get(player)
	if data ~= nil then
		publish(player, data.loot.fragments)
	end
end

-- Crédite le joueur. Rend false (rien n'est changé) si le montant est invalide ou si le plafond serait dépassé.
function FragmentService.add(player: Player, amount: number): boolean
	local data = DataService.get(player)
	if data == nil or not validAmount(amount) or data.loot.fragments + amount > MAX_FRAGMENTS then
		return false
	end
	data.loot.fragments += amount
	publish(player, data.loot.fragments)
	return true
end

-- Crédite jusqu'au plafond : une récompense due n'est jamais perdue en bloc. Rend le montant réellement versé (0 si invalide ou déjà au plafond).
function FragmentService.addCapped(player: Player, amount: number): number
	local data = DataService.get(player)
	if data == nil or not validAmount(amount) then
		return 0
	end
	local granted = math.min(amount, MAX_FRAGMENTS - data.loot.fragments)
	if granted <= 0 then
		return 0
	end
	data.loot.fragments += granted
	publish(player, data.loot.fragments)
	return granted
end

-- Débite le joueur. Rend false (rien n'est changé) s'il n'a pas assez ou si le montant est invalide. Aucun yield : vérification et débit sont atomiques.
function FragmentService.spend(player: Player, amount: number): boolean
	local data = DataService.get(player)
	if data == nil or not validAmount(amount) or data.loot.fragments < amount then
		return false
	end
	data.loot.fragments -= amount
	publish(player, data.loot.fragments)
	return true
end

return FragmentService
