--!strict

-- Sauvegarde : une table par joueur, verrou de session via ProfileStore, autosave 60 s et à la sortie.
-- Règle d'or : un joueur dont le profil ne se charge pas est expulsé, jamais lancé avec un profil vide.
-- Les autres services lisent/modifient les données via DataService.get ; ProfileStore sauvegarde la table.
-- DataService.get rend la table par référence : chaque service qui écrit doit valider ses valeurs.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ProfileStore = require(script.Parent.Parent.Libs.ProfileStore)
local DefenseRules = require(ReplicatedStorage.Shared.DefenseRules)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local CodexRules = require(ReplicatedStorage.Shared.CodexRules)
local ProductRules = require(ReplicatedStorage.Shared.ProductRules)
local Season = require(ReplicatedStorage.Shared.Config.Season)
local SeasonRules = require(ReplicatedStorage.Shared.SeasonRules)
local DailyRules = require(ReplicatedStorage.Shared.DailyRules)
local NewYearRules = require(ReplicatedStorage.Shared.NewYearRules)
local PlayGiftRules = require(ReplicatedStorage.Shared.PlayGiftRules)
local GoalRules = require(ReplicatedStorage.Shared.GoalRules)
local NightRules = require(ReplicatedStorage.Shared.NightRules)
local ClubRules = require(ReplicatedStorage.Shared.ClubRules)
local CodeRules = require(ReplicatedStorage.Shared.CodeRules)
local SecretRules = require(ReplicatedStorage.Shared.SecretRules)
local PitData = require(ReplicatedStorage.Shared.PitData)
local DailyReward = require(ReplicatedStorage.Shared.Config.DailyReward)
local QuestRules = require(ReplicatedStorage.Shared.QuestRules)
local Quests = require(ReplicatedStorage.Shared.Config.Quests)
local Products = require(ReplicatedStorage.Shared.Config.Products)
local RelicInfo = require(ReplicatedStorage.Shared.RelicInfo)

export type RelicRecord = {
	item: string, -- identifiant dans Relics.Items ; la rareté et le revenu sont recalculés depuis la config
	mutation: string?, -- identifiant dans Mutations.List
	slot: number?, -- numéro de vitrine, nil = pas posée
	paid: boolean?, -- sortie d'une caisse PAYÉE en Robux : PolicyService peut en interdire l'échange (TradeService)
}

export type AntiGriefData = {
	stealTimes: { number }, -- os.time() des derniers vols RÉUSSIS du joueur (quota : 3 par 10 min)
	protectedUntil: number, -- os.time() de fin de la protection après avoir été volé
}

export type TutorialData = {
	step: number, -- indice dans Tutorial.Steps, au-delà du dernier = fini ou passé
	giftGiven: boolean, -- la relique offerte a déjà été posée (une seule fois par compte)
	rewardGiven: boolean, -- la récompense du vol d'entraînement a déjà été versée (une seule fois par compte)
	seen: { [string]: boolean }, -- astuces déjà affichées
}

export type LootData = {
	fragments: number, -- monnaie des Fouilles (FragmentService est le seul à la modifier)
	crates: { [string]: number }, -- caisses non ouvertes par identifiant de caisse
	pity: { [string]: { number } }, -- compteurs de pitié par caisse
	-- RÉSERVE (2026-12-22, ReserveRules) : reliques hors vitrine, illimitée (plafond technique), sans revenu, jamais volée. `kept` = rangée par
	-- le joueur (n'en sort que sur demande) ; sinon en attente d'une vitrine libre (posée toute seule). `id` : donné par CrateService.publish.
	reserve: { { id: string?, item: string, mutation: string?, paid: boolean?, kept: boolean? } },
	paidCrates: { [string]: number }, -- parmi les caisses non ouvertes, combien ont été PAYÉES (ouvertes en premier ; leurs reliques sont marquées paid)
	log: { string }, -- identifiants des dernières expéditions payées (idempotence)
	history: { { item: string, mutation: string?, at: number } }, -- dernières ouvertures
	day: number, -- jour UTC du compteur de caisses garanties
	dayCount: number, -- caisses garanties reçues ce jour-là
	-- Jour UTC de la dernière relique de Fouille reçue, PAR Fouille (« Classic » = Le Tableau, « Egypt » = Le Sarcophage d'or) : 1 par jour,
	-- par joueur et par Fouille. Remplace `paintingDay` (2026-12-21), repris dans digRelicDays.Classic au chargement.
	digRelicDays: { [string]: number },
}

export type DigsData = {
	freeDay: number, -- jour UTC de la dernière expédition gratuite
	cooldownUntil: number, -- os.time() avant lequel la prochaine expédition par la Faille est refusée
	tickets: number, -- ANCIEN : tickets supprimés le 2026-12-21, convertis en Fragments au chargement (ExpeditionLobbyService), toujours 0 ensuite
	reserved: boolean, -- une expédition est en cours avec réservation (jamais conservé d'une session à l'autre)
}

export type PlayerData = {
	version: number,
	coins: number,
	slots: number,
	tutorial: TutorialData,
	digs: DigsData,
	loot: LootData,
	rebirths: number, -- niveau de Rebirth
	cosmetics: { [string]: boolean }, -- cosmétiques possédés (id -> true), jamais perdus au Rebirth
	season: SeasonRules.State, -- progression du Pass de Saison (XP, paliers réclamés, plafonds du jour) ; remise à zéro quand une nouvelle saison commence
	playGifts: PlayGiftRules.State, -- cadeaux de jeu : temps joué aujourd'hui (jour UTC) et cadeaux pris (PlayGiftService est le seul à l'écrire)
	secret: SecretRules.State, -- Aile Secrète : reliques uniques déjà versées (SecretService est le seul à l'écrire)
	newYear: NewYearRules.State, -- event du Nouvel An 2027 (NewYearPoints et NewYearService) ; gardé ensuite pour le bonus de l'Horloge
	goals: GoalRules.State, -- objectifs des 10 premières minutes (GoalService est le seul à l'écrire)
	night: NightRules.State, -- Gangue de nuit (NightService est le seul à l'écrire)
	club: ClubRules.PlayerState, -- son Club et les coffres de la semaine déjà pris (ClubService est le seul à l'écrire)
	codes: { [string]: boolean }, -- codes cadeaux déjà utilisés (CodeService est le seul à l'écrire), jamais retirés
	daily: DailyRules.State, -- récompense de connexion : jour du cycle à réclamer et dernier jour UTC réclamé (DailyService est le seul à l'écrire)
	quests: QuestRules.State, -- quêtes quotidiennes : jour du tirage, 3 quêtes (progression, objectif figé, réclamée) et bonus du jour (QuestService est le seul à l'écrire)
	passes: { [string]: boolean }, -- passes Robux possédés (id interne -> true), recopiés depuis Roblox par MonetizationService ; jamais retirés par le jeu
	starterBought: boolean, -- le pack de départ (offre unique, Robux) a déjà été acheté ; jamais remis à faux
	receipts: { string }, -- derniers reçus de produits Robux déjà versés (idempotence : jamais deux fois le même achat)
	codex: { [string]: boolean }, -- Catalogue : items de relique déjà possédés une fois (id -> true), jamais retirés (ni vente, ni vol, ni Rebirth)
	mutations: CodexRules.MutationCodex, -- Catalogue : reliques déjà possédées avec chaque mutation, jamais retirées (MuseumService.publishCodex)
	extraVaults: number, -- coffres achetés en plus de ceux de départ (pass Coffres +3)
	relics: { [string]: RelicRecord }, -- clé = GUID unique
	playTime: number, -- secondes jouées cumulées
	lastSeen: number, -- os.time() de la dernière sauvegarde
	defense: { net: number, alarm: number }, -- niveaux de sécurité (0 à Defense.maxLevel) : filet renforcé, alarme à recharge rapide
	alarmFreeAt: number, -- os.time() à partir duquel l'alarme gratuite est de nouveau disponible (0 = tout de suite)
	alarmReadyAt: number, -- os.time() à partir duquel on peut réactiver l'alarme (délai après un bouclier) : persisté pour qu'un changement de serveur ne le contourne pas
	antiGrief: AntiGriefData, -- limites anti-grief qui doivent survivre à un changement de serveur
	funnelStep: number, -- mesure : dernière étape de l'entonnoir Progression déjà envoyée (FunnelService)
	pit: PitData.PitState, -- Gouffre (refonte 2026-12-19) : outils, Gangues, parrainage ; nettoyé par PitData.sanitize
}

type PlayerCallback = (player: Player, data: PlayerData) -> ()

local DataService = {}

local TEMPLATE: PlayerData = {
	version = Settings.Data.schemaVersion,
	coins = Settings.Economy.startingCoins,
	slots = Settings.Museum.startingSlots,
	extraVaults = 0,
	rebirths = 0,
	cosmetics = {},
	codex = {},
	mutations = {},
	passes = {},
	receipts = {},
	starterBought = false,
	season = SeasonRules.newState(Season.Current.id),
	daily = DailyRules.newState(),
	playGifts = PlayGiftRules.newState(),
	secret = SecretRules.newState(),
	newYear = NewYearRules.newState(),
	goals = GoalRules.newState(),
	night = NightRules.newState(),
	club = ClubRules.newState(),
	codes = {},
	quests = QuestRules.newState(),
	tutorial = { step = 1, giftGiven = false, rewardGiven = false, seen = {} },
	digs = { freeDay = 0, cooldownUntil = 0, tickets = 0, reserved = false },
	loot = {
		fragments = 0,
		crates = {},
		pity = {},
		reserve = {},
		paidCrates = {},
		log = {},
		history = {},
		day = 0,
		dayCount = 0,
		digRelicDays = {},
	},
	relics = {},
	playTime = 0,
	lastSeen = 0,
	defense = { net = 0, alarm = 0 },
	alarmFreeAt = 0,
	alarmReadyAt = 0,
	antiGrief = { stealTimes = {}, protectedUntil = 0 },
	funnelStep = 0,
	pit = PitData.newState(),
}

-- En Studio on écrit dans un autre DataStore pour ne pas polluer les vraies sauvegardes.
-- Settings.Dev.freshStudioProfile : un nom de store différent à chaque Play = profil vierge à chaque test (uniquement dans Studio ; la production ne passe jamais par là).
local storeName = Settings.Data.storeName
	.. (
		if RunService:IsStudio()
			then "_Studio" .. (if Settings.Dev.freshStudioProfile then "_" .. tostring(os.time()) else "")
			else ""
	)
ProfileStore.SetConstant("AUTO_SAVE_PERIOD", Settings.Data.autosaveInterval)
local store = ProfileStore.New(storeName, TEMPLATE)

local profiles: { [Player]: any } = {}
local sessionStart: { [Player]: number } = {}
local loadedCallbacks: { PlayerCallback } = {}
local removingCallbacks: { PlayerCallback } = {}

local function kick(player: Player, key: string)
	if player.Parent == Players then
		player:Kick(Locale.get(player.LocaleId, key))
	end
end

-- Appelé dès que le profil est prêt ; une erreur dans un callback n'affecte ni les autres ni la sauvegarde.
local function fireLoaded(player: Player, data: PlayerData)
	for _, callback in loadedCallbacks do
		task.spawn(callback, player, data)
	end
end

-- Appelé avant la fin de session. Exécuté de façon synchrone et protégé : si un callback yield, on attend
-- sa fin avant EndSession, pour que ses modifications soient dans la sauvegarde finale.
local function fireRemoving(player: Player, data: PlayerData)
	for _, callback in removingCallbacks do
		local ok, err = pcall(callback, player, data)
		if not ok then
			warn(`[DataService] onRemoving a échoué pour {player.Name} : {err}`)
		end
	end
end

-- Horodatage et temps de jeu à jour. Appelé juste avant chaque sauvegarde (OnSave) et avant la sauvegarde
-- finale. Doit rester trivial : une erreur ici interromprait la sauvegarde.
local function stamp(player: Player, data: PlayerData)
	local now = os.time()
	data.playTime += now - (sessionStart[player] or now)
	sessionStart[player] = now
	data.lastSeen = now
end

-- Normalise les valeurs numériques d'une sauvegarde chargée : une valeur corrompue (NaN, négative, fractionnaire,
-- texte) ne doit jamais entrer dans l'économie. On ne supprime aucune relique : seule une vitrine invalide est retirée.
local function cleanNumber(value: any, fallback: number, max: number): number
	if type(value) ~= "number" or value ~= value or value < 0 then
		return fallback
	end
	return math.min(math.floor(value), max)
end

-- Migration de schéma : appelée au chargement, AVANT le nettoyage. Aucune migration pour l'instant (schéma 1) ; une future version ajoute ici une étape « si version < N ».
local function migrate(data: PlayerData)
	local version: any = data.version
	if type(version) ~= "number" then
		version = 1
	end
	data.version = math.max(version, Settings.Data.schemaVersion)
end

-- Relique corrompue (pas une table, item absent ou mal typé) : retirée AVANT tout calcul. Un item inconnu de la config est GARDÉ (jamais de perte par erreur) ; seules les entrées
-- inutilisables sont écartées (et signalées), pour qu'une sauvegarde abîmée ne bloque jamais le chargement du joueur.
local function cleanRelics(data: PlayerData)
	if type(data.relics) ~= "table" then
		data.relics = {}
		return
	end
	for id, record: any in data.relics do
		local valid = type(id) == "string" and type(record) == "table" and type(record.item) == "string"
		if valid and record.mutation ~= nil and type(record.mutation) ~= "string" then
			record.mutation = nil
		end
		if valid and record.paid ~= nil and record.paid ~= true then
			record.paid = nil
		end
		if not valid then
			warn(`[DataService] relique corrompue écartée : {tostring(id)}`)
			data.relics[id] = nil
		end
	end
end

local function sanitize(data: PlayerData)
	local maxInt = 2 ^ 53 - 1
	migrate(data)
	cleanRelics(data)
	data.pit = PitData.sanitize((data :: any).pit)
	data.funnelStep = cleanNumber((data :: any).funnelStep, 0, 100)
	data.coins = cleanNumber(data.coins, 0, maxInt)
	data.slots = math.max(
		cleanNumber(data.slots, Settings.Museum.startingSlots, Settings.Museum.maxSlots),
		Settings.Museum.startingSlots
	)
	local tutorial: any = if type(data.tutorial) == "table" then data.tutorial else {}
	local seen: { [string]: boolean } = {}
	if type(tutorial.seen) == "table" then
		for id, value in tutorial.seen do
			if type(id) == "string" and value == true then
				seen[id] = true
			end
		end
	end
	data.tutorial = {
		step = math.max(1, cleanNumber(tutorial.step, 1, 100)),
		giftGiven = tutorial.giftGiven == true,
		rewardGiven = tutorial.rewardGiven == true,
		seen = seen,
	}
	local loot: any = if type(data.loot) == "table" then data.loot else {}
	local crates: { [string]: number } = {}
	if type(loot.crates) == "table" then
		for id, count in loot.crates do
			if type(id) == "string" then
				crates[id] = cleanNumber(count, 0, 5000)
			end
		end
	end
	-- Migration : la caisse d'Égypte (retirée) devient la caisse basique, une pour une (jamais de caisse perdue).
	if crates.egypt ~= nil then
		crates.basic = math.min(5000, (crates.basic or 0) + crates.egypt)
		crates.egypt = nil
	end
	local pity: { [string]: { number } } = {}
	if type(loot.pity) == "table" then
		for id, counters in loot.pity do
			if type(id) == "string" and type(counters) == "table" then
				local clean = {}
				for index = 1, 8 do
					clean[index] = cleanNumber(counters[index], 0, 100000)
				end
				pity[id] = clean
			end
		end
	end
	local reserve: { { id: string?, item: string, mutation: string?, paid: boolean?, kept: boolean? } } = {}
	if type(loot.reserve) == "table" then
		for _, entry in loot.reserve do
			if type(entry) == "table" and type(entry.item) == "string" then -- jamais tronquée : une relique en attente ne se perd pas
				table.insert(reserve, {
					id = if type(entry.id) == "string" and #entry.id <= 64 then entry.id else nil,
					item = entry.item,
					mutation = if type(entry.mutation) == "string" then entry.mutation else nil,
					paid = if entry.paid == true then true else nil,
					kept = if entry.kept == true then true else nil,
				})
			end
		end
	end
	-- Caisses payées : jamais plus que le stock de cette caisse.
	local paidCrates: { [string]: number } = {}
	if type(loot.paidCrates) == "table" then
		for id, count in loot.paidCrates do
			if type(id) == "string" and crates[id] ~= nil then
				local clean = math.min(cleanNumber(count, 0, 5000), crates[id])
				if clean > 0 then
					paidCrates[id] = clean
				end
			end
		end
	end
	local log: { string } = {}
	if type(loot.log) == "table" then
		for _, id in loot.log do
			if type(id) == "string" and #id <= 64 and #log < 30 then
				table.insert(log, id)
			end
		end
	end
	local history: { { item: string, mutation: string?, at: number } } = {}
	if type(loot.history) == "table" then
		for _, entry in loot.history do
			if type(entry) == "table" and type(entry.item) == "string" and #history < 20 then
				table.insert(history, {
					item = entry.item,
					mutation = if type(entry.mutation) == "string" then entry.mutation else nil,
					at = cleanNumber(entry.at, 0, maxInt),
				})
			end
		end
	end
	local digRelicDays: { [string]: number } = {}
	if type(loot.digRelicDays) == "table" then
		for digId, day in loot.digRelicDays do
			if type(digId) == "string" and #digId <= 32 then
				digRelicDays[digId] = cleanNumber(day, 0, maxInt)
			end
		end
	end
	-- Ancienne sauvegarde : le jour du dernier Tableau devient celui de la Fouille Classique.
	local legacyPainting = cleanNumber(loot.paintingDay, 0, maxInt)
	if legacyPainting > (digRelicDays.Classic or 0) then
		digRelicDays.Classic = legacyPainting
	end
	data.loot = {
		fragments = cleanNumber(loot.fragments, 0, 1e9),
		crates = crates,
		pity = pity,
		reserve = reserve,
		paidCrates = paidCrates,
		log = log,
		history = history,
		day = cleanNumber(loot.day, 0, maxInt),
		dayCount = cleanNumber(loot.dayCount, 0, 1000),
		digRelicDays = digRelicDays,
	}
	local digs: any = if type(data.digs) == "table" then data.digs else {}
	data.digs = {
		freeDay = cleanNumber(digs.freeDay, 0, maxInt),
		cooldownUntil = cleanNumber(digs.cooldownUntil, 0, maxInt),
		tickets = cleanNumber(digs.tickets, 0, 9999),
		reserved = false, -- une expédition ne survit pas à la session : rien n'est jamais consommé tant qu'elle n'est pas terminée
	}
	data.rebirths = cleanNumber(data.rebirths, 0, Settings.Rebirth.maxLevel)
	local cosmetics: { [string]: boolean } = {}
	if type(data.cosmetics) == "table" then
		for id, owned in data.cosmetics do
			if type(id) == "string" and owned == true then
				cosmetics[id] = true
			end
		end
	end
	data.cosmetics = cosmetics
	-- Catalogue : on ne garde que les items connus de la config, puis on y ajoute tout ce que le joueur possède déjà (migration : une relique possédée est une relique découverte).
	local codex: { [string]: boolean } = {}
	if type(data.codex) == "table" then
		for id, found in data.codex do
			if type(id) == "string" and found == true and RelicInfo.getItem(id) ~= nil then
				codex[id] = true
			end
		end
	end
	for _, record in data.relics do
		if type(record) == "table" and type(record.item) == "string" then
			CodexRules.discover(codex, record.item)
		end
	end
	for _, entry in data.loot.reserve do
		CodexRules.discover(codex, entry.item)
	end
	data.codex = codex
	data.mutations = CodexRules.cleanMutations(data.mutations)
	local passes: { [string]: boolean } = {}
	if type(data.passes) == "table" then
		for id, owned in data.passes do
			if type(id) == "string" and owned == true and ProductRules.getPass(id) ~= nil then
				passes[id] = true
			end
		end
	end
	data.passes = passes
	local receipts: { string } = {}
	if type(data.receipts) == "table" then
		for _, id in data.receipts do
			if type(id) == "string" and #id <= 64 and #receipts < Products.ReceiptLogSize then
				table.insert(receipts, id)
			end
		end
	end
	data.receipts = receipts
	data.starterBought = data.starterBought == true
	-- Pass de Saison : état validé champ par champ ; une saison différente de la saison active repart de zéro (nouvelle saison).
	local rawSeason: any = if type(data.season) == "table" then data.season else {}
	if rawSeason.id ~= Season.Current.id then
		data.season = SeasonRules.newState(Season.Current.id)
	else
		local function cleanTiers(source: any): { [number]: boolean }
			local tiers: { [number]: boolean } = {}
			if type(source) == "table" then
				for tier, claimed in source do
					if
						type(tier) == "number"
						and tier >= 1
						and tier <= Season.tierCount
						and tier == math.floor(tier)
						and claimed == true
					then
						tiers[tier] = true
					end
				end
			end
			return tiers
		end
		data.season = {
			id = Season.Current.id,
			xp = cleanNumber(rawSeason.xp, 0, Season.tierCount * Season.xpPerTier),
			premium = rawSeason.premium == true,
			claimedFree = cleanTiers(rawSeason.claimedFree),
			claimedPremium = cleanTiers(rawSeason.claimedPremium),
			day = cleanNumber(rawSeason.day, 0, maxInt),
			dayXp = cleanNumber(rawSeason.dayXp, 0, Season.tierCount * Season.xpPerTier),
			dayRelicXp = cleanNumber(rawSeason.dayRelicXp, 0, Season.tierCount * Season.xpPerTier),
			dayExpeditions = cleanNumber(rawSeason.dayExpeditions, 0, 100),
			loginDay = cleanNumber(rawSeason.loginDay, 0, maxInt),
			rebirthDone = rawSeason.rebirthDone == true,
		}
	end
	-- Récompense de connexion : le jour du cycle reste entier dans [1, cycleLength] ; un dernier jour réclamé absurde est ramené à 0 (jamais bloqué pour toujours dans le futur).
	data.playGifts = PlayGiftRules.sanitize(data.playGifts, os.time()) -- cadeaux de jeu : jour jamais dans le futur, nombres bornés
	data.codes = CodeRules.sanitizeUsed(data.codes)
	data.secret = SecretRules.sanitize(data.secret)
	data.newYear = NewYearRules.sanitize(data.newYear)
	data.goals = GoalRules.sanitize(data.goals)
	data.night = NightRules.sanitize(data.night, os.time())
	data.club = ClubRules.sanitize(data.club, ClubRules.weekNumber(os.time()))
	local rawDaily: any = if type(data.daily) == "table" then data.daily else {}
	data.daily = {
		next = math.max(1, cleanNumber(rawDaily.next, 1, DailyReward.cycleLength)),
		last = math.min(cleanNumber(rawDaily.last, 0, maxInt), DailyRules.dayNumber(os.time())),
		boost = cleanNumber(rawDaily.boost, 0, DailyReward.Comeback.claims),
		boostDay = math.min(cleanNumber(rawDaily.boostDay, 0, maxInt), DailyRules.dayNumber(os.time())),
	}
	-- Quêtes quotidiennes : on ne garde que des quêtes connues, au plus perDay, sans doublon ; objectif >= 1, progression jamais au-dessus de l'objectif ; un jour de tirage dans le futur est ramené
	-- à aujourd'hui (jamais bloqué jusque-là). Un profil neuf (ou sans entrée valide) sera tiré au chargement par QuestService.
	local rawQuests: any = if type(data.quests) == "table" then data.quests else {}
	local questEntries: { QuestRules.Entry } = {}
	local seenQuests: { [string]: boolean } = {}
	if type(rawQuests.entries) == "table" then
		for _, raw in rawQuests.entries do
			if
				type(raw) == "table"
				and type(raw.id) == "string"
				and QuestRules.getQuest(raw.id) ~= nil
				and not seenQuests[raw.id]
				and #questEntries < Quests.perDay
			then
				seenQuests[raw.id] = true
				local target = math.max(1, cleanNumber(raw.target, 1, maxInt))
				table.insert(questEntries, {
					id = raw.id,
					progress = math.min(target, cleanNumber(raw.progress, 0, maxInt)),
					target = target,
					claimed = raw.claimed == true,
				})
			end
		end
	end
	data.quests = {
		day = math.min(cleanNumber(rawQuests.day, 0, maxInt), DailyRules.dayNumber(os.time())),
		entries = questEntries,
		bonusClaimed = rawQuests.bonusClaimed == true,
	}
	data.extraVaults = cleanNumber(data.extraVaults, 0, Settings.Vault.maxVaults)
	data.playTime = cleanNumber(data.playTime, 0, maxInt)
	data.lastSeen = cleanNumber(data.lastSeen, 0, maxInt)
	local defense: any = if type(data.defense) == "table" then data.defense else {}
	data.defense = { net = DefenseRules.clampLevel(defense.net), alarm = DefenseRules.clampLevel(defense.alarm) }
	data.alarmFreeAt = cleanNumber(data.alarmFreeAt, 0, maxInt)
	data.alarmReadyAt = cleanNumber(data.alarmReadyAt, 0, maxInt)
	local antiGrief: any = if type(data.antiGrief) == "table" then data.antiGrief else {}
	local times: { number } = {}
	if type(antiGrief.stealTimes) == "table" then
		for _, value in antiGrief.stealTimes do
			if type(value) == "number" and value == value and value > 0 and #times < 10 then
				table.insert(times, math.floor(value))
			end
		end
	end
	data.antiGrief = { stealTimes = times, protectedUntil = cleanNumber(antiGrief.protectedUntil, 0, maxInt) }
	-- Une vitrine invalide ou déjà occupée par une autre relique est retirée (la relique, elle, est conservée) :
	-- sinon deux reliques sur le même socle rapporteraient du revenu mais une seule serait visible.
	local usedSlots: { [number]: boolean } = {}
	for _, record in data.relics do
		local slot: any = record.slot
		if slot ~= nil then
			if type(slot) ~= "number" or slot < 1 or slot ~= math.floor(slot) or usedSlots[slot] then
				record.slot = nil
			else
				usedSlots[slot] = true
			end
		end
	end
end

-- Fin de session d'un joueur, quelle qu'en soit la cause. Sans effet si déjà faite.
-- endSession = false quand ProfileStore a déjà terminé la session (session volée, arrêt du serveur).
local function releasePlayer(player: Player, endSession: boolean)
	local profile = profiles[player]
	if profile == nil then
		return
	end
	fireRemoving(player, profile.Data :: PlayerData)
	if endSession then
		stamp(player, profile.Data :: PlayerData)
	end
	profiles[player] = nil
	sessionStart[player] = nil
	if endSession then
		profile:EndSession()
	end
end

local function loadPlayer(player: Player)
	local startOk, profile = pcall(function()
		return store:StartSessionAsync(tostring(player.UserId), {
			Cancel = function()
				return player.Parent ~= Players
			end,
		})
	end)
	if not startOk then
		warn(`[DataService] chargement impossible pour {player.Name} : {profile}`)
		profile = nil
	end

	if profile == nil then
		kick(player, "err.dataLoad")
		return
	end

	local setupOk, setupErr = pcall(function()
		profile:AddUserId(player.UserId)
		profile:Reconcile()
		sanitize(profile.Data :: PlayerData)
	end)
	if not setupOk then
		warn(`[DataService] initialisation du profil échouée pour {player.Name} : {setupErr}`)
		profile:EndSession()
		kick(player, "err.dataLoad")
		return
	end

	if player.Parent ~= Players then
		profile:EndSession()
		return
	end

	local data = profile.Data :: PlayerData
	sessionStart[player] = os.time()

	-- Session terminée par ProfileStore (session volée, arrêt du serveur) : on nettoie et on expulse.
	profile.OnSessionEnd:Connect(function()
		if profiles[player] == profile then
			releasePlayer(player, false)
			kick(player, "err.sessionEnded")
		end
	end)

	profile.OnSave:Connect(function()
		stamp(player, data)
	end)

	profiles[player] = profile
	fireLoaded(player, data)
end

-- Temps de jeu cumulé du joueur en secondes, nil si son profil n'est pas actif. data.playTime contient déjà tout ce qui a
-- été compté jusqu'à la dernière sauvegarde (stamp remet sessionStart à jour) : on n'ajoute que le temps depuis.
function DataService.getPlayTime(player: Player): number?
	local data = DataService.get(player)
	if data == nil then
		return nil
	end
	return data.playTime + math.max(0, os.time() - (sessionStart[player] or os.time()))
end

-- Sauvegarde immédiate d'un profil, en attendant la fin de l'écriture (10 s au plus). Rend true si elle a abouti.
-- Sert aux transferts entre deux joueurs : on écrit le destinataire d'abord, puis l'expéditeur, pour qu'un plantage entre
-- les deux produise au pire un doublon rare plutôt qu'une relique perdue.
function DataService.saveNow(player: Player): boolean
	local profile = profiles[player]
	if profile == nil or not profile:IsActive() then
		return false
	end
	local done = false
	local connection = profile.OnAfterSave:Connect(function()
		done = true
	end)
	profile:Save()
	local waited = 0
	while not done and waited < 10 and profile:IsActive() do
		waited += task.wait(0.1)
	end
	connection:Disconnect()
	return done
end

-- Données du joueur si son profil est chargé et actif, sinon nil.
function DataService.get(player: Player): PlayerData?
	local profile = profiles[player]
	if profile ~= nil and profile:IsActive() then
		return profile.Data :: PlayerData
	end
	return nil
end

-- À enregistrer avant start(). Appelé une fois que le profil du joueur est chargé.
function DataService.onLoaded(callback: PlayerCallback)
	table.insert(loadedCallbacks, callback)
end

-- Appelé juste avant la fin de session du joueur, de façon synchrone : les modifications faites
-- dans le callback (même après un yield) sont incluses dans la sauvegarde finale. Si la session a
-- déjà été terminée par ProfileStore, les données ne sont plus sauvegardées : ne pas y compter.
function DataService.onRemoving(callback: PlayerCallback)
	table.insert(removingCallbacks, callback)
end

function DataService.start()
	Players.PlayerAdded:Connect(loadPlayer)
	Players.PlayerRemoving:Connect(function(player)
		releasePlayer(player, true)
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(loadPlayer, player)
	end
end

return DataService
