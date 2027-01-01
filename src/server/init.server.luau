--!strict

-- Démarrage du serveur : crée les RemoteEvents, branche les services, puis les lance dans l'ordre.
-- Les services s'enregistrent (init) AVANT DataService.start(), pour ne manquer aucun joueur.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
Remotes.create()

local Services = script.Services
local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local DataService = require(Services.DataService)
local EconomyService = require(Services.EconomyService)
local ConveyorService = require(Services.ConveyorService)
local MuseumService = require(Services.MuseumService)
local SellService = require(Services.SellService)
local StealService = require(Services.StealService)
local MovementService = require(Services.MovementService)
local AlarmService = require(Services.AlarmService)
local DefenseService = require(Services.DefenseService)
local VaultService = require(Services.VaultService)
local RebirthService = require(Services.RebirthService)
local TutorialService = require(Services.TutorialService)
local TutorialDummyService = require(Services.TutorialDummyService)
local HealthService = require(Services.HealthService)
local EnemyService = require(Services.EnemyService)
local CombatService = require(Services.CombatService)
local ExpeditionLobbyService = require(Services.ExpeditionLobbyService)
local ExpeditionService = require(Services.ExpeditionService)
local CrateService = require(Services.CrateService)
local RewardService = require(Services.RewardService)
local MonetizationService = require(Services.MonetizationService)
local SeasonService = require(Services.SeasonService)
local DailyService = require(Services.DailyService)
local PlayGiftService = require(Services.PlayGiftService)
local SecretService = require(script.Services.SecretService)
local CodeService = require(Services.CodeService)
local ClubService = require(Services.ClubService)
local QuestService = require(Services.QuestService)
local EventService = require(Services.EventService)
local FriendService = require(Services.FriendService)
local PolicyService = require(Services.PolicyService)
local MatchmakingService = require(Services.MatchmakingService)
local PitService = require(Services.PitService)
local HotbarService = require(Services.HotbarService)
local FunnelService = require(Services.FunnelService)
local GoalService = require(Services.GoalService)
local NightService = require(Services.NightService)
local MovementGuard = require(Services.MovementGuard)
local ReferralService = require(Services.ReferralService)
local TradeService = require(Services.TradeService)
local MarketService = require(Services.MarketService)
local ReserveService = require(Services.ReserveService)
local NewYearService = require(Services.NewYearService)

MovementService.init()
EconomyService.init()
MuseumService.init()
ConveyorService.init()
SellService.init()
AlarmService.init()
DefenseService.init()
StealService.init()
VaultService.init()
RebirthService.init()
TutorialService.init()
TutorialDummyService.init()
CombatService.init()
ExpeditionLobbyService.init()
CrateService.init()
ExpeditionService.init()
RewardService.init()
SeasonService.init()
DailyService.init()
PlayGiftService.init() -- cadeaux de jeu (2026-12-21) : après DailyService (même versement)
CodeService.init() -- codes cadeaux (2026-12-22) : après DailyService et CrateService
ClubService.init() -- Clubs (2027-01-01), Settings.Features.clubs : après DailyService (même versement)
QuestService.init()
FriendService.init()
FriendService.onChanged(function(player)
	EconomyService.refreshIncome(player) -- le bonus d'amis change le revenu affiché
end)
MonetizationService.init()
PolicyService.init()
MatchmakingService.init()
ReferralService.init() -- parrainage (refonte 2026-12-19), Settings.Features.referral
TradeService.init() -- échange direct (refonte 2026-12-19), Settings.Features.trade
MarketService.init() -- marché du serveur (refonte 2026-12-19), Settings.Features.market
ReserveService.init() -- Réserve du musée (2026-12-22)
HotbarService.init() -- barre d'inventaire de Roblox : pioche et dynamite
PitService.init() -- Gouffre (refonte 2026-12-19) : remotes branchés, inactif tant que Settings.Features.pit est false

NightService.init() -- Gangue de nuit (Config/Night)
NewYearService.init() -- event du Nouvel An 2027 (Config/NewYear)
FunnelService.init() -- entonnoirs du tableau de bord (docs/FUNNELS.md) : après QuestService (les quêtes du jour sont déjà tirées)

MuseumService.start() -- avant DataService : le musée est assigné avant l'apparition du personnage
DataService.start()
MatchmakingService.start()
EconomyService.start()
ConveyorService.start()
StealService.start()
HealthService.start()
EnemyService.start()
CombatService.start()
ExpeditionLobbyService.start()
ExpeditionService.start()
CrateService.start()
PitService.start()
GoalService.start() -- objectifs des 10 premières minutes (Config/Goals)
PlayGiftService.start()
CodeService.start()
ClubService.start()
SecretService.start() -- Aile Secrète (2026-12-22)
ReferralService.start()
MarketService.start()
TradeService.start() -- attribut TradeReady (rien si Settings.Features.trade est coupé)
NewYearService.start()
EventService.run() -- événements de serveur (Heure Dorée, météorites)

-- Studio SEULEMENT : une porte vers les services qui tournent, pour les tests avec execute_luau (un require depuis l'outil donne une AUTRE copie
-- des modules, sans état). Usage : game.ServerStorage.DevHooks:Invoke("openTomb"). N'existe jamais sur un vrai serveur.
if game:GetService("RunService"):IsStudio() then
	-- Test du Tombeau sans creuser tout le fond : il s'ouvre dès la fin du tutoriel (Settings.Dev.studioTombAfterTutorial).
	if Settings.Dev.studioTombAfterTutorial then
		TutorialService.onFinished(function()
			PitService.debugOpenTomb()
		end)
	end
	local hooks = Instance.new("BindableFunction")
	hooks.Name = "DevHooks"
	local actions: { [string]: (...any) -> any } = {
		-- Aile Secrète (2026-12-22) : découvre toutes les reliques tirables d'une Aile (la récompense suit au passage de SecretService).
		fillCodex = function(player: Player, wingId: string)
			local data = DataService.get(player)
			if data == nil then
				return nil
			end
			for _, item in require(game:GetService("ReplicatedStorage").Shared.Config.Relics).Items do
				if item.wing == wingId and item.obtainable ~= false then
					data.codex[item.id] = true
				end
			end
			return true
		end,
		spawnBelt = function(itemId: string)
			ConveyorService.debugSpawn(itemId)
		end,
		-- Variantes secrètes : change la chance (1 = toujours) le temps du test.
		variantOdds = function(odds: number)
			local config = require(game:GetService("ReplicatedStorage").Shared.Config.SecretWing) :: any
			config.variantOdds = odds
			return odds
		end,
		grantRelic = function(player: Player, itemId: string, mutationId: string?)
			local data = DataService.get(player)
			local placed = data ~= nil and CrateService.grantRelic(player, data, itemId, mutationId)
			EconomyService.refreshIncome(player)
			return placed
		end,
		addCrates = function(player: Player, crateId: string, count: number)
			return CrateService.addCrates(player, crateId, count)
		end,
		addDynamite = function(player: Player, count: number)
			return PitService.addDynamite(player, count)
		end,
		openTomb = function()
			return PitService.debugOpenTomb()
		end,
		-- Ménage du 2026-12-21 : met d'anciens tickets dans le profil de test, pour vérifier leur conversion en Fragments au Play suivant
		-- (avec Settings.Dev.freshStudioProfile = false, sinon le profil repart à zéro).
		legacyTickets = function(player: Player, count: number)
			local data = DataService.get(player)
			if data == nil then
				return nil
			end
			data.digs.tickets = count
			return data.digs.tickets
		end,
		pitState = function()
			return PitService.debugState()
		end,
		-- Cadeaux de jeu (2026-12-21) : fixe le temps joué aujourd'hui (secondes), visible au passage suivant de PlayGiftService (5 s).
		playGiftTime = function(player: Player, seconds: number)
			local data = DataService.get(player)
			if data == nil then
				return nil
			end
			data.playGifts.seconds = seconds
			return data.playGifts.seconds
		end,
		-- Ferveur du Noyau (2026-12-21) : compte `count` blocs du Noyau comme cassés, sans creuser jusqu'au fond.
		coreBreak = function(count: number)
			return PitService.debugAddCore(count)
		end,
		-- Tombeau d'une autre Aile sans ses Renommées (étape 6 : Fouille d'Égypte) : pitSite("Egypt"), puis openTomb.
		pitSite = function(siteId: string)
			return PitService.debugSetSite(siteId)
		end,
		tombDoor = function(player: Player)
			return PitService.debugTriggerDoor(player)
		end,
		-- Pièces de test (objectif du Rebirth, achats) : passe par EconomyService, le seul qui écrit les pièces.
		addCoins = function(player: Player, amount: number)
			return EconomyService.add(player, amount)
		end,
		-- Remplit les vitrines libres avec `itemId` (tests du musée plein, de la Réserve). Rend le nombre de reliques posées.
		playTime = function(player: Player, seconds: number)
			local data = DataService.get(player)
			if data ~= nil then
				data.playTime = seconds
			end
		end,
		-- Copie de ce que possède un joueur (tests à deux : rien de perdu ni dupliqué).
		snapshot = function(player: Player)
			local data = DataService.get(player)
			if data == nil then
				return nil
			end
			return { coins = data.coins, relics = table.clone(data.relics), reserve = table.clone(data.loot.reserve) }
		end,
		fillMuseum = function(player: Player, itemId: string)
			local placed = 0
			while placed < 100 and MuseumService.addRelic(player, itemId, nil) ~= nil do
				placed += 1
			end
			EconomyService.refreshIncome(player)
			return placed
		end,
		-- Téléporte le joueur sans que le garde de mouvement le ramène (tests du Tombeau, au fond du Gouffre).
		teleport = function(player: Player, position: Vector3)
			local character = player.Character
			if character == nil then
				return false
			end
			local destination = CFrame.new(position)
			MovementGuard.noteTeleport(player, destination)
			character:PivotTo(destination)
			return true
		end,
		grantTombGangue = function(player: Player)
			return PitService.grantTombGangue(player)
		end,
		-- Event : avance l'horloge des events à cette heure UTC (nil = vraie heure).
		eventClock = function(at: number?)
			workspace:SetAttribute("EventClockOffset", if at ~= nil then at - os.time() else nil)
			return at
		end,
		newYearPoints = function(player: Player, points: number)
			local data = DataService.get(player)
			if data ~= nil then
				data.newYear.points = points
				player:SetAttribute("NewYearPoints", points)
			end
		end,
		boosts = function(player: Player)
			local boost = require(Services.BoostService)
			return {
				luck = boost.rarityLuck(),
				event = EventService.getCurrent(),
				friend = FriendService.bonus(player),
				income = EconomyService.getEffectiveIncome(player),
			}
		end,
		-- Clubs : compte `count` blocs cassés pour son Club, puis sauvegarde tout de suite.
		clubBlocks = function(player: Player, count: number)
			for _ = 1, count do
				ClubService.blockBroken(player)
			end
			ClubService.debugSync()
		end,
		nightReady = function(player: Player)
			return NightService.debugReady(player)
		end,
		depositBag = function(player: Player)
			return PitService.debugDeposit(player)
		end,
		tombEntry = function(player: Player, action: string?)
			if action == "mark" then
				PitService.markTombEntry(player)
			elseif action == "unmark" then
				PitService.unmarkTombEntry(player)
			end
			return PitService.canEnterTomb(player)
		end,
		finishRestore = function(player: Player)
			return PitService.finishLongestRestore(player)
		end,
		workshop = function(player: Player)
			local data = DataService.get(player)
			if data == nil then
				return nil
			end
			local list = {}
			for _, gangue in data.pit.gangues do
				table.insert(list, gangue.rarity .. "/" .. gangue.state)
			end
			return {
				legacyTickets = data.digs.tickets,
				fragments = data.loot.fragments,
				freeDay = data.digs.freeDay,
				cooldownUntil = data.digs.cooldownUntil,
				gangues = list,
			}
		end,
	}
	hooks.OnInvoke = function(name: string, ...: any): any
		local action = actions[name]
		if action == nil then
			return "inconnu : " .. tostring(name)
		end
		return action(...)
	end
	hooks.Parent = game:GetService("ServerStorage")
end
