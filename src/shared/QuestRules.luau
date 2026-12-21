--!strict

-- Règles PURES des quêtes quotidiennes, partagées serveur / client. Aucune écriture hors de la table `state` passée en argument (data.quests). Le serveur est la seule autorité : le client ne
-- fait qu'afficher. Le jour est le numéro de jour UTC calculé par le serveur (os.time()). Le tirage est STOCKÉ avec l'objectif de chaque quête : changer la config en cours de journée ne casse
-- jamais une progression sauvegardée. Le reset est PARESSEUX : `needsRoll` est vérifié à la connexion et à l'accès, jamais par un timer global.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DailyRules = require(ReplicatedStorage.Shared.DailyRules)
local Quests = require(ReplicatedStorage.Shared.Config.Quests)
local RebirthRules = require(ReplicatedStorage.Shared.RebirthRules)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)

local QuestRules = {}

export type Entry = {
	id: string, -- id de la quête dans Config/Quests.Pool
	progress: number, -- jamais au-dessus de target
	target: number, -- objectif figé au tirage
	claimed: boolean,
}

export type State = {
	day: number, -- numéro de jour UTC du tirage (0 = jamais tiré)
	entries: { Entry },
	bonusClaimed: boolean, -- bonus « les 3 réclamées » (les Fragments du jour)
}

local QUESTS_BY_ID: { [string]: Quests.Quest } = {}
for _, quest in Quests.Pool do
	QUESTS_BY_ID[quest.id] = quest
end

function QuestRules.newState(): State
	return { day = 0, entries = {}, bonusClaimed = false }
end

function QuestRules.getQuest(id: string): Quests.Quest?
	return QUESTS_BY_ID[id]
end

-- Faut-il tirer de nouvelles quêtes ? Oui si le jour UTC est plus récent que le dernier tirage. Une horloge qui reculerait (day dans le futur) ne retire PAS : pas de reroll à volonté.
-- Un tirage incomplet (pool modifié, entrée corrompue) est aussi retiré : jamais le bonus du jour avec moins de perDay quêtes.
function QuestRules.needsRoll(state: State, now: number): boolean
	return state.day < DailyRules.dayNumber(now) or #state.entries < Quests.perDay
end

-- Palier de Rebirth actif : le plus haut dont minRebirths est atteint.
function QuestRules.bandFor(rebirths: number): Quests.Band
	local best = Quests.Bands[1]
	for _, band in Quests.Bands do
		if rebirths >= band.minRebirths then
			best = band
		end
	end
	return best
end

-- Arrondi à 2 chiffres significatifs (20 000, 1 800 000...) : des objectifs lisibles.
local function roundNice(value: number): number
	if value < 100 then
		return math.max(1, math.floor(value + 0.5))
	end
	local step = 10 ^ (math.floor(math.log10(value)) - 1)
	return math.floor(value / step + 0.5) * step
end

-- Objectif d'une quête pour un niveau de Rebirth (toujours un entier >= 1).
function QuestRules.targetFor(quest: Quests.Quest, rebirths: number): number
	if quest.thresholdShare ~= nil then
		return roundNice(RebirthRules.threshold(rebirths) * quest.thresholdShare)
	end
	return math.max(1, math.floor(quest.base * QuestRules.bandFor(rebirths).targetMult + 0.5))
end

-- Tire `Quests.perDay` quêtes DIFFÉRENTES, pondérées, filtrées par niveau de Rebirth, et remplace l'état (progression à zéro, bonus non réclamé). `rng` est fourni par l'appelant (testable).
function QuestRules.roll(state: State, rebirths: number, now: number, rng: Random)
	local candidates: { Quests.Quest } = {}
	for _, quest in Quests.Pool do
		local featureOn = quest.feature == nil or (Settings.Features :: any)[quest.feature] == true
		if featureOn and rebirths >= (quest.minRebirths or 0) and quest.weight > 0 then
			table.insert(candidates, quest)
		end
	end
	local entries: { Entry } = {}
	-- Tirage pondéré d'un indice parmi `candidates`, restreint aux quêtes acceptées par `allowed` (nil = toutes). Rend nil s'il n'y en a aucune.
	local function pickIndex(allowed: { [string]: boolean }?): number?
		local total = 0
		for _, quest in candidates do
			if allowed == nil or allowed[quest.id] then
				total += quest.weight
			end
		end
		if total <= 0 then
			return nil
		end
		local pick = rng:NextNumber() * total
		local last: number? = nil
		for i, quest in candidates do
			if allowed == nil or allowed[quest.id] then
				last = i
				pick -= quest.weight
				if pick < 0 then
					return i
				end
			end
		end
		return last
	end
	local guaranteed: { [string]: boolean } = {}
	for _, id in Quests.guaranteedAnyOf do
		guaranteed[id] = true
	end
	while #entries < Quests.perDay and #candidates > 0 do
		-- La première quête est TOUJOURS une quête garantie (revenu ou temps), s'il y en a d'éligibles ; les suivantes sont tirées dans tout le pool restant.
		local index = pickIndex(if #entries == 0 then guaranteed else nil) or pickIndex(nil)
		if index == nil then
			break
		end
		local chosen = table.remove(candidates, index) :: Quests.Quest
		table.insert(entries, {
			id = chosen.id,
			progress = 0,
			target = QuestRules.targetFor(chosen, rebirths),
			claimed = false,
		})
	end
	local today = DailyRules.dayNumber(now)
	-- Un nouveau tirage le MÊME jour (réparation d'une sauvegarde incomplète) garde le bonus déjà réclamé : jamais deux bonus le même jour.
	state.bonusClaimed = state.day >= today and state.bonusClaimed
	state.day = today
	state.entries = entries
end

-- Ajoute de la progression à toutes les quêtes de cet événement (jamais au-dessus de l'objectif, jamais sur une quête déjà réclamée). Rend true si quelque chose a changé.
function QuestRules.addProgress(state: State, event: string, amount: number): boolean
	if amount ~= amount or amount <= 0 then
		return false
	end
	local changed = false
	for _, entry in state.entries do
		local quest = QUESTS_BY_ID[entry.id]
		if quest ~= nil and quest.event == event and not entry.claimed and entry.progress < entry.target then
			entry.progress = math.min(entry.target, entry.progress + amount)
			changed = true
		end
	end
	return changed
end

function QuestRules.isComplete(entry: Entry): boolean
	return entry.progress >= entry.target
end

-- Une quête peut être réclamée si elle est terminée et pas déjà réclamée.
function QuestRules.canClaim(state: State, index: number): boolean
	local entry = state.entries[index]
	return entry ~= nil and QuestRules.isComplete(entry) and not entry.claimed
end

-- Note la réclamation (à appeler APRÈS le versement, dans la même section sans yield).
function QuestRules.markClaimed(state: State, index: number)
	local entry = state.entries[index]
	if entry ~= nil then
		entry.claimed = true
	end
end

function QuestRules.allClaimed(state: State): boolean
	if #state.entries == 0 then
		return false
	end
	for _, entry in state.entries do
		if not entry.claimed then
			return false
		end
	end
	return true
end

-- Le bonus du jour (Fragments) : toutes les quêtes réclamées, et une seule fois.
function QuestRules.canClaimBonus(state: State): boolean
	return not state.bonusClaimed and QuestRules.allClaimed(state)
end

function QuestRules.markBonusClaimed(state: State)
	state.bonusClaimed = true
end

-- Pièces d'une quête : `coinMinutes` du palier en minutes de revenu actuel, minimum pour les débutants, plafonné à une part du seuil du Rebirth en cours. Jamais NaN ni négatif.
function QuestRules.coinsFor(rebirths: number, incomePerSecond: number): number
	local income = if incomePerSecond == incomePerSecond and incomePerSecond > 0 then incomePerSecond else 0
	local amount = math.max(Quests.coinsFloor, math.floor(income * 60 * QuestRules.bandFor(rebirths).coinMinutes))
	local cap = math.floor(RebirthRules.threshold(rebirths) * Quests.maxShareOfThreshold)
	if cap >= Quests.coinsFloor then
		amount = math.min(amount, cap)
	end
	return amount
end

-- Fragments d'une quête selon le palier.
function QuestRules.fragmentsFor(rebirths: number): number
	return QuestRules.bandFor(rebirths).fragments
end

return QuestRules
