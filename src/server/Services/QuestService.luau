--!strict

-- Quêtes quotidiennes côté SERVEUR. Le client n'envoie que des intentions (QuestClaim : indice de la quête ; QuestClaimBonus : sans paramètre). La progression ne vient QUE d'événements validés
-- par le serveur (achat au tapis, vente, fin de Fouille payée, revenu des vitrines, minutes connectées) : jamais d'un argument de Remote. Le tirage et le reset (minuit UTC) sont paresseux :
-- vérifiés à la connexion et par la boucle d'une seconde, sans timer global. Une réclamation verse la récompense puis la note dans la même section SANS yield (jamais l'une sans l'autre,
-- jamais deux fois) ; si le versement échoue (plafond), rien n'est noté et le joueur réessaiera. Les pièces passent par EconomyService, les Fragments par FragmentService.
-- Aucune quête de vol (pas de farm entre amis). Les attributs de progression ne servent qu'à l'affichage (barres) ; le serveur ne les relit jamais.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Quests = require(ReplicatedStorage.Shared.Config.Quests)
local QuestRules = require(ReplicatedStorage.Shared.QuestRules)
local RelicInfo = require(ReplicatedStorage.Shared.RelicInfo)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local FragmentService = require(script.Parent.FragmentService)
local NewYearPoints = require(script.Parent.NewYearPoints)

local CLAIM_COOLDOWN = 0.3 -- secondes entre deux demandes d'un même joueur
local LOOP_INTERVAL = 1 -- publication des barres (au plus une fois par seconde par joueur) et contrôle du jour
local SECONDS_PER_MINUTE = 60

local QuestService = {}

local lastClaim: { [Player]: number } = {}
local dirty: { [Player]: boolean } = {}
local playSeconds: { [Player]: number } = {}
local notifyRemote: RemoteEvent
local rng = Random.new()

local function notify(player: Player, key: string)
	notifyRemote:FireClient(player, key)
end

-- Attributs d'affichage : QuestCount, puis Quest<i>Id / Progress / Target / Claimed, QuestBonusClaimed et QuestDay (jour UTC du tirage, pour le compte à rebours).
local function publish(player: Player, data: DataService.PlayerData)
	local state = data.quests
	player:SetAttribute("QuestCount", #state.entries)
	for i = 1, Quests.perDay do
		local entry = state.entries[i]
		player:SetAttribute(`Quest{i}Id`, if entry then entry.id else nil)
		player:SetAttribute(`Quest{i}Progress`, if entry then entry.progress else nil)
		player:SetAttribute(`Quest{i}Target`, if entry then entry.target else nil)
		player:SetAttribute(`Quest{i}Claimed`, if entry then entry.claimed else nil)
	end
	player:SetAttribute("QuestBonusClaimed", state.bonusClaimed)
	player:SetAttribute("QuestDay", state.day)
end

-- Tire de nouvelles quêtes si le jour UTC a changé. Rend true si un tirage a eu lieu.
local function ensureToday(player: Player, data: DataService.PlayerData): boolean
	local now = os.time()
	if not QuestRules.needsRoll(data.quests, now) then
		return false
	end
	QuestRules.roll(data.quests, data.rebirths, now, rng)
	publish(player, data)
	return true
end

local function progress(player: Player, event: string, amount: number)
	local data = DataService.get(player)
	if data == nil then
		return
	end
	ensureToday(player, data)
	if QuestRules.addProgress(data.quests, event, amount) then
		dirty[player] = true -- publié par la boucle (au plus une fois par seconde)
	end
end

-- Un achat de relique au tapis (appelé APRÈS l'achat réussi).
function QuestService.onRelicBought(player: Player, itemId: string)
	progress(player, "relicBought", 1)
	NewYearPoints.add(player, "belt")
	local rarity = RelicInfo.getItemRarity(itemId)
	if rarity ~= nil and rarity.order >= Quests.rareMinOrder then
		progress(player, "rareBought", 1)
	end
end

-- Une vente de relique (appelée APRÈS la vente réussie).
function QuestService.onRelicSold(player: Player)
	progress(player, "relicSold", 1)
end

-- Refonte (Gouffre) : un bloc cassé, une Gangue restaurée et entrée au musée (appelées par PitService).
function QuestService.onPitBlock(player: Player)
	progress(player, "pitBlocks", 1)
end

function QuestService.onGangueRestored(player: Player)
	progress(player, "gangueRestored", 1)
	NewYearPoints.add(player, "gangue")
end

-- Une expédition PAYÉE (appelée par RewardService, une seule fois par expédition grâce au journal). Plus aucune quête ne compte cet
-- événement depuis le 2026-12-21 (le Tombeau peut ne pas s'ouvrir pendant la session du joueur) ; gardé pour une future quête.
function QuestService.onExpedition(player: Player)
	progress(player, "expedition", 1)
end

-- Un bloc cassé dans une couche PROFONDE du Gouffre (couche Quests.deepLayerMin ou plus bas), appelé par PitService.
function QuestService.onPitDeepBlock(player: Player)
	progress(player, "pitDeepBlocks", 1)
end

-- Verse une récompense de quête. Rend true si elle a été versée en entier (sinon rien n'a changé).
local function giveQuestReward(player: Player, data: DataService.PlayerData): boolean
	local coins = QuestRules.coinsFor(data.rebirths, EconomyService.getEffectiveIncome(player))
	local fragments = QuestRules.fragmentsFor(data.rebirths)
	if not EconomyService.add(player, coins) then
		return false
	end
	if fragments > 0 and not FragmentService.add(player, fragments) then
		EconomyService.spend(player, coins) -- aucun yield : on annule le crédit, rien n'est versé
		return false
	end
	return true
end

local function throttled(player: Player): boolean
	local clock = os.clock()
	if clock - (lastClaim[player] or -math.huge) < CLAIM_COOLDOWN then
		return true
	end
	lastClaim[player] = clock
	return false
end

local function handleClaim(player: Player, index: any)
	if type(index) ~= "number" or index ~= math.floor(index) or index < 1 or index > Quests.perDay then
		return
	end
	if throttled(player) then
		return
	end
	local data = DataService.get(player)
	if data == nil then
		return
	end
	ensureToday(player, data)
	if not QuestRules.canClaim(data.quests, index) then
		notify(player, "err.quest.notDone")
		return
	end
	-- Versement puis note « réclamée » dans la même section, sans yield.
	if not giveQuestReward(player, data) then
		notify(player, "err.quest.full")
		return
	end
	QuestRules.markClaimed(data.quests, index)
	NewYearPoints.add(player, "quest")
	publish(player, data)
	notify(player, "ok.quest.claimed")
end

local function handleClaimBonus(player: Player)
	if throttled(player) then
		return
	end
	local data = DataService.get(player)
	if data == nil then
		return
	end
	ensureToday(player, data)
	if not QuestRules.canClaimBonus(data.quests) then
		notify(player, "err.quest.notDone")
		return
	end
	-- Versement puis note « réclamé » dans la même section, sans yield (FragmentService.add n'attend jamais).
	if not FragmentService.add(player, Quests.allDoneFragments) then
		notify(player, "err.quest.full")
		return
	end
	QuestRules.markBonusClaimed(data.quests)
	publish(player, data)
	notify(player, "ok.quest.bonus")
end

-- Boucle d'une seconde : contrôle du jour (nouveau tirage à minuit UTC), minutes connectées (1 par minute, même immobile : choix assumé, voir Config/Quests) et publication des barres modifiées.
local function loop()
	for _, player in Players:GetPlayers() do
		local data = DataService.get(player)
		if data == nil then
			continue
		end
		if ensureToday(player, data) then
			dirty[player] = nil -- déjà publié par le tirage
		end
		local seconds = (playSeconds[player] or 0) + LOOP_INTERVAL
		if seconds >= SECONDS_PER_MINUTE then
			seconds -= SECONDS_PER_MINUTE
			progress(player, "playMinutes", 1)
			NewYearPoints.add(player, "minute")
		end
		playSeconds[player] = seconds
		if dirty[player] then
			dirty[player] = nil
			publish(player, data)
		end
	end
end

-- À appeler après Remotes.create() et EconomyService.init(), avant DataService.start().
function QuestService.init()
	notifyRemote = Remotes.get(Remotes.Names.Notify)
	Remotes.get(Remotes.Names.QuestClaim).OnServerEvent:Connect(handleClaim)
	Remotes.get(Remotes.Names.QuestClaimBonus).OnServerEvent:Connect(handleClaimBonus)
	EconomyService.onIncome(function(player, earned)
		progress(player, "coinsEarned", earned)
	end)
	DataService.onLoaded(function(player, data)
		ensureToday(player, data)
		publish(player, data)
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastClaim[player] = nil
		dirty[player] = nil
		playSeconds[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(LOOP_INTERVAL)
			local ok, err = pcall(loop)
			if not ok then
				warn(`[QuestService] boucle : {err}`)
			end
		end
	end)
end

return QuestService
