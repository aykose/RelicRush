--!strict

-- Règles pures du Rebirth, partagées serveur (qui décide) et client (qui affiche l'écran de confirmation). Aucun accès au
-- jeu ni à la sauvegarde : tout arrive par argument, donc tout est testable sans joueur.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Cosmetics = require(ReplicatedStorage.Shared.Config.Cosmetics)
local RebirthConfig = require(ReplicatedStorage.Shared.Config.Rebirth)
local RelicInfo = require(ReplicatedStorage.Shared.RelicInfo)
local Relics = require(ReplicatedStorage.Shared.Config.Relics)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local WingRules = require(ReplicatedStorage.Shared.WingRules)
local Wings = require(ReplicatedStorage.Shared.Config.Wings)

local RebirthRules = {}

-- Pièces nécessaires pour passer du niveau `level` au suivant.
-- Lit la table de Config/Rebirth (seuil = revenu moyen visé x durée visée) ; au-delà de la table (niveau pas encore jouable) : le dernier seuil connu, plafonné (l'écran affiche « bientôt »).
function RebirthRules.threshold(level: number): number
	local row = RebirthConfig.Levels[math.clamp(level + 1, 1, #RebirthConfig.Levels)]
	return row.coins
end

-- Multiplicateur de revenu permanent d'un niveau de Rebirth.
function RebirthRules.incomeMultiplier(level: number): number
	return 1 + Settings.Rebirth.incomeBonus * level
end

-- Nombre de vitrines d'un niveau de Rebirth (plafonné à freeMaxSlots : le passe Vitrines +6 s'ajoute AU-DESSUS, jusqu'à maxSlots).
function RebirthRules.slotsFor(level: number): number
	return math.min(
		Settings.Museum.startingSlots + Settings.Rebirth.slotsPerRebirth * level,
		Settings.Museum.freeMaxSlots
	)
end

function RebirthRules.canRebirth(coins: number, level: number): boolean
	return coins >= RebirthRules.threshold(level)
end

-- Ordre de rareté à partir duquel une relique survit au Rebirth de niveau `level` (celui qu'on FAIT : 1 pour le premier).
-- Sans niveau : Settings.Rebirth.keepFromOrder.
function RebirthRules.keepOrderFor(level: number?): number
	if level == nil then
		return Settings.Rebirth.keepFromOrder
	end
	local order = Settings.Rebirth.keepFromOrder
	local best = -math.huge
	for _, rule in Settings.Rebirth.keepByLevel do
		if level >= rule.fromLevel and rule.fromLevel > best then
			best, order = rule.fromLevel, rule.order
		end
	end
	return order
end

local function rarityKeyOf(order: number): string?
	for _, rarity in Relics.Rarities do
		if rarity.order == order then
			return rarity.nameKey
		end
	end
	return nil
end

-- Clé de texte de la rareté à partir de laquelle on garde ses reliques au Rebirth de niveau `level` (écran d'après Rebirth).
function RebirthRules.keepRarityKey(level: number?): string?
	return rarityKeyOf(RebirthRules.keepOrderFor(level))
end

-- L'inverse : la plus haute rareté PERDUE à ce Rebirth (« Épique et moins » dans la fenêtre).
function RebirthRules.loseRarityKey(level: number?): string?
	return rarityKeyOf(RebirthRules.keepOrderFor(level) - 1)
end

-- Cette relique survit au Rebirth de niveau `level`. Un item inconnu de la config est GARDÉ : on ne perd jamais une relique par erreur.
function RebirthRules.isKept(itemId: string, level: number?): boolean
	local rarity = RelicInfo.getItemRarity(itemId)
	return rarity == nil
		or RelicInfo.isUnique(itemId)
		or RelicInfo.isVariant(itemId)
		or rarity.order >= RebirthRules.keepOrderFor(level)
end

-- Reliques du musée ET de la Réserve pour `evaluate` (2026-12-28 : un joueur restait bloqué au Rebirth 0 avec sa relique exigée en Réserve).
-- Les entrées de la Réserve portent le préfixe RESERVE_KEY : à égalité, la relique du musée est prise d'abord.
local RESERVE_KEY = "reserve:"
function RebirthRules.withReserve(
	relics: { [string]: { item: string, mutation: string? } },
	reserve: { any }
): { [string]: { item: string, mutation: string? } }
	local all = table.clone(relics)
	for _, entry in reserve do
		if type(entry.id) == "string" then
			all[RESERVE_KEY .. entry.id] = { item = entry.item, mutation = entry.mutation }
		end
	end
	return all
end

-- Réserve après le Rebirth de niveau `level` (2026-12-22 : elle est remise à zéro comme le musée, mêmes raretés gardées). `protected` :
-- reliques exigées (Evaluation.protect), gardées aussi. Rend la liste gardée (nouvelle table) et le nombre perdu.
function RebirthRules.planReserve(list: { any }, level: number?, protected: { [string]: boolean }?): ({ any }, number)
	local keptList: { any } = {}
	local lost = 0
	for _, entry in list do
		local required = protected ~= nil and type(entry.id) == "string" and protected[RESERVE_KEY .. entry.id] == true
		if required or RebirthRules.isKept(entry.item, level) then
			table.insert(keptList, entry)
		else
			lost += 1
		end
	end
	return keptList, lost
end

-- Reliques qui seront perdues, et nombre de reliques gardées. relics : table de sauvegarde (id -> { item = ... }). `protected` : identifiants de reliques
-- exigées par le Rebirth, GARDÉES même sous Légendaire (nil = aucune).
function RebirthRules.plan(
	relics: { [string]: { item: string } },
	protected: { [string]: boolean }?,
	level: number?
): ({ string }, number)
	local lost: { string } = {}
	local kept = 0
	for id, record in relics do
		if RebirthRules.isKept(record.item, level) or (protected ~= nil and protected[id] == true) then
			kept += 1
		else
			table.insert(lost, id)
		end
	end
	return lost, kept
end

export type Record = { item: string, mutation: string? }
export type Evaluation = {
	available: boolean, -- false : aucune ligne pour ce niveau (le Rebirth n'est pas encore jouable)
	ok: boolean, -- toutes les exigences sont remplies
	items: { { item: string?, rarity: string?, have: boolean, mutated: boolean } }, -- une entrée par exigence : item précis OU rareté « ou mieux »
	mutatedNeed: number, -- mutations exigées sur les reliques demandées
	mutatedHave: number,
	extraNeed: number, -- reliques supplémentaires (Rare ou mieux) qui doivent être mutées
	extraHave: number,
	setWing: string?,
	setNeed: number,
	setHave: number,
	protect: { [string]: boolean }, -- identifiants de reliques à protéger du reset
}

-- Exigence du Rebirth qui fait passer du niveau `currentLevel` au suivant, nil s'il n'y en a pas encore.
function RebirthRules.requirement(currentLevel: number): RebirthConfig.Level?
	return RebirthConfig.Levels[currentLevel + 1]
end

-- Évalue les exigences de relique. `records` : id -> relique possédée (vitrine ou coffre) ; `isLocked` : relique visée ou portée (ne compte pas).
-- Pure : sert au serveur (qui décide) et au client (qui affiche les cases cochées).
function RebirthRules.evaluate(
	records: { [string]: Record },
	currentLevel: number,
	isLocked: ((string) -> boolean)?
): Evaluation
	local level = RebirthRules.requirement(currentLevel)
	if level == nil then
		return RebirthRules.evaluateLevel(nil, records, isLocked)
	end
	return RebirthRules.evaluateLevel(level, records, isLocked)
end

-- Même évaluation pour une ligne de niveau donnée (nil = niveau sans exigence : non disponible). Séparée pour pouvoir tester les types d'exigence sur des lignes fabriquées.
function RebirthRules.evaluateLevel(
	level: RebirthConfig.Level?,
	records: { [string]: Record },
	isLocked: ((string) -> boolean)?
): Evaluation
	local result: Evaluation = {
		available = false,
		ok = false,
		items = {},
		mutatedNeed = 0,
		mutatedHave = 0,
		extraNeed = 0,
		extraHave = 0,
		setWing = nil,
		setNeed = 0,
		setHave = 0,
		protect = {},
	}
	if level == nil then
		return result
	end
	result.available = true
	result.mutatedNeed = level.mutated or 0
	result.extraNeed = level.extraMutated or 0

	-- Identifiants triés (résultat déterministe) ; les reliques mutées passent en premier (elles servent d'abord l'exigence de mutation).
	local ids: { string } = {}
	for id in records do
		-- Une relique unique ou une variante (Aile Secrète, toujours gardées) ne compte jamais comme « une Rare ou mieux » : elle est toujours là.
		if
			(isLocked == nil or not isLocked(id))
			and not RelicInfo.isUnique(records[id].item)
			and not RelicInfo.isVariant(records[id].item)
		then
			table.insert(ids, id)
		end
	end
	table.sort(ids, function(a, b)
		local ma, mb = records[a].mutation ~= nil, records[b].mutation ~= nil
		if ma ~= mb then
			return ma
		end
		return a < b
	end)
	local firstByItem: { [string]: string } = {}
	for _, id in ids do
		local item = records[id].item
		if firstByItem[item] == nil then
			firstByItem[item] = id
		end
	end

	local allHave = true
	for _, itemId in level.relics or {} do
		local id = firstByItem[itemId]
		local have = id ~= nil
		local mutated = have and records[id].mutation ~= nil
		table.insert(result.items, { item = itemId, have = have, mutated = mutated })
		if have then
			result.protect[id] = true
			if mutated then
				result.mutatedHave += 1
			end
		else
			allHave = false
		end
	end

	-- Exigences « une relique de cette rareté ou mieux » : les plus hautes d'abord ; on prend la plus modeste qui suffit, jamais une relique déjà retenue.
	local wanted: { string } = table.clone(level.rarities or {})
	table.sort(wanted, function(a, b)
		local ra, rb = RelicInfo.getRarity(a), RelicInfo.getRarity(b)
		return (if ra then ra.order else 0) > (if rb then rb.order else 0)
	end)
	for _, rarityId in wanted do
		local need = RelicInfo.getRarity(rarityId)
		local pick: string? = nil
		local pickOrder = math.huge
		for _, id in ids do
			if result.protect[id] ~= true then
				local rarity = RelicInfo.getItemRarity(records[id].item)
				if need ~= nil and rarity ~= nil and rarity.order >= need.order then
					if rarity.order < pickOrder or (rarity.order == pickOrder and pick ~= nil and id < pick) then
						pick = id
						pickOrder = rarity.order
					end
				end
			end
		end
		local mutated = pick ~= nil and records[pick].mutation ~= nil
		table.insert(result.items, { rarity = rarityId, have = pick ~= nil, mutated = mutated })
		if pick ~= nil then
			result.protect[pick] = true
			if mutated then
				result.mutatedHave += 1
			end
		else
			allHave = false
		end
	end

	-- Mutations SUPPLÉMENTAIRES : des reliques mutées de rareté Rare ou mieux, hors celles déjà retenues ; les plus modestes d'abord (on garde les belles libres pour le reste).
	if result.extraNeed > 0 then
		local extras: { string } = {}
		for _, id in ids do
			local rarity = RelicInfo.getItemRarity(records[id].item)
			if result.protect[id] ~= true and records[id].mutation ~= nil and rarity ~= nil and rarity.order >= 3 then
				table.insert(extras, id)
			end
		end
		table.sort(extras, function(a, b)
			local ra = RelicInfo.getItemRarity(records[a].item)
			local rb = RelicInfo.getItemRarity(records[b].item)
			local oa, ob = if ra then ra.order else 0, if rb then rb.order else 0
			if oa ~= ob then
				return oa < ob
			end
			return a < b
		end)
		result.extraHave = math.min(#extras, result.extraNeed)
		for index = 1, result.extraHave do
			result.protect[extras[index]] = true
		end
	end

	local setOk = true
	local wingSet = level.wingSet
	if wingSet ~= nil then
		result.setWing = wingSet.wing
		result.setNeed = wingSet.count
		-- Une relique par item différent de l'Aile ; on protège d'abord celles déjà protégées, puis les plus rares.
		local candidates: { string } = {}
		for item, id in firstByItem do
			local info = RelicInfo.getItem(item)
			if info ~= nil and info.wing == wingSet.wing then
				table.insert(candidates, id)
			end
		end
		table.sort(candidates, function(a, b)
			local pa, pb = result.protect[a] == true, result.protect[b] == true
			if pa ~= pb then
				return pa
			end
			local ra = RelicInfo.getItemRarity(records[a].item)
			local rb = RelicInfo.getItemRarity(records[b].item)
			local oa, ob = if ra then ra.order else 0, if rb then rb.order else 0
			if oa ~= ob then
				return oa > ob
			end
			return a < b
		end)
		result.setHave = math.min(#candidates, wingSet.count)
		for index = 1, result.setHave do
			result.protect[candidates[index]] = true
		end
		setOk = #candidates >= wingSet.count
	end

	result.ok = allHave and result.mutatedHave >= result.mutatedNeed and result.extraHave >= result.extraNeed and setOk
	return result
end

-- Reliques PRÉCISES exigées par le prochain Rebirth que le joueur ne possède pas (ni en vitrine, ni en coffre, ni en réserve). Sert à la pitié ciblée des caisses.
-- `ownedItems` : identifiant d'item -> vrai.
function RebirthRules.missingItems(ownedItems: { [string]: boolean }, currentLevel: number): { string }
	local missing: { string } = {}
	local level = RebirthRules.requirement(currentLevel)
	if level ~= nil then
		for _, itemId in level.relics or {} do
			if ownedItems[itemId] ~= true then
				table.insert(missing, itemId)
			end
		end
	end
	return missing
end

-- Cette relique précise est-elle exigée par le prochain Rebirth ? (message de prévention avant une vente)
function RebirthRules.isRequiredItem(itemId: string, currentLevel: number): boolean
	local level = RebirthRules.requirement(currentLevel)
	if level ~= nil then
		for _, id in level.relics or {} do
			if id == itemId then
				return true
			end
		end
	end
	return false
end

-- Aile à choisir pour trouver ce qui manque au prochain Rebirth, nil si l'Aile actuelle convient (ou si l'autre n'est pas débloquée).
function RebirthRules.wingToChoose(evaluation: Evaluation, currentWing: string, rebirths: number): string?
	local wanted: string? = nil
	for _, entry in evaluation.items do
		local item = if entry.item ~= nil and not entry.have then RelicInfo.getItem(entry.item) else nil
		if item ~= nil then
			if item.wing == currentWing then
				return nil -- il reste quelque chose à trouver ici
			end
			wanted = wanted or item.wing
		end
	end
	if wanted == nil and evaluation.setHave < evaluation.setNeed then
		wanted = evaluation.setWing
	end
	return if wanted ~= nil and wanted ~= currentWing and WingRules.isUnlocked(wanted, rebirths) then wanted else nil
end

-- Aile débloquée en gagnant ce niveau de Rebirth (hors Égypte, dès le départ), nil sinon.
function RebirthRules.wingUnlockedAt(level: number): Wings.Wing?
	for _, wing in Wings.List do
		if wing.requiredRebirth == level and level > 0 then
			return wing
		end
	end
	return nil
end

-- Relique spéciale offerte en gagnant ce niveau, nil sinon.
function RebirthRules.bonusRelicAt(level: number): RebirthConfig.BonusRelic?
	return RebirthConfig.BonusRelics[level]
end

-- Cadeau du Rebirth qui fait arriver à ce niveau (Gangues, caisses, dynamites, potion, Fragments), nil sinon.
function RebirthRules.giftAt(level: number): RebirthConfig.Gift?
	return RebirthConfig.Gifts[level]
end

-- Rareté d'une Gangue offerte de cette taille. `roll` : nombre entre 0 et 1 tiré par le serveur.
function RebirthRules.rollGangueRarity(size: string, roll: number): string
	local weights = RebirthConfig.GangueWeights[size] or RebirthConfig.GangueWeights.small
	local total = 0
	for _, weight in weights do
		total += weight
	end
	local left = roll * total
	local last = "Common"
	for _, rarity in Relics.Rarities do -- ordre fixe : le résultat ne dépend que de `roll`
		local weight = weights[rarity.id]
		if weight ~= nil then
			last = rarity.id
			left -= weight
			if left < 0 then
				break
			end
		end
	end
	return last
end

-- Chapitre d'un niveau de Rebirth (1 = premier Rebirth) : { chapter, index dans le chapitre, nombre de niveaux du chapitre }, nil si aucun chapitre ne le couvre.
function RebirthRules.chapterOf(level: number): (RebirthConfig.Chapter?, number, number)
	for _, chapter in RebirthConfig.Chapters do
		if level >= chapter.first and level <= chapter.last then
			return chapter, level - chapter.first + 1, chapter.last - chapter.first + 1
		end
	end
	return nil, 0, 0
end

-- Ce niveau termine-t-il son chapitre (set de l'Aile, titre final) ?
function RebirthRules.isChapterEnd(level: number): boolean
	for _, chapter in RebirthConfig.Chapters do
		if chapter.last == level then
			return true
		end
	end
	return false
end

-- Nombre de niveaux de Rebirth réellement jouables (lignes de la table).
function RebirthRules.playableLevels(): number
	return #RebirthConfig.Levels
end

-- Cosmétique offert en atteignant ce niveau, nil s'il n'y en a pas.
function RebirthRules.rewardFor(level: number): Cosmetics.Cosmetic?
	for _, reward in Cosmetics.Rewards do
		if reward.rebirth == level then
			return reward
		end
	end
	return nil
end

return RebirthRules
