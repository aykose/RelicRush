--!strict

-- Rebirth : le client envoie seulement l'intention (RequestRebirth, sans argument). Le serveur vérifie le seuil de pièces avec
-- SES données, refuse tant que le joueur est impliqué dans un vol ou qu'une relique est verrouillée, sauvegarde, revérifie, puis
-- applique le reset en une seule section SANS yield (pièces, reliques perdues, niveau, vitrines, cosmétique) : un plantage ou un
-- double clic ne peut produire ni reset à moitié fait ni double Rebirth. Les reliques gardées (selon le niveau : Settings.Rebirth.keepByLevel) et les reliques EXIGÉES par ce Rebirth ne sont jamais
-- touchées. Une seconde sauvegarde suit immédiatement.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local RebirthRules = require(ReplicatedStorage.Shared.RebirthRules)
local AnalyticsHub = require(script.Parent.AnalyticsHub)
local FunnelService = require(script.Parent.FunnelService)
local NewYearPoints = require(script.Parent.NewYearPoints)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local MuseumService = require(script.Parent.MuseumService)
local StealService = require(script.Parent.StealService)
local SeasonService = require(script.Parent.SeasonService)
local CrateService = require(script.Parent.CrateService)
local RelicFactory = require(script.Parent.RelicFactory)
local PitService = require(script.Parent.PitService)
local CodexRules = require(ReplicatedStorage.Shared.CodexRules)
local RebirthConfig = require(ReplicatedStorage.Shared.Config.Rebirth)
local BoostService = require(script.Parent.BoostService)
local FragmentService = require(script.Parent.FragmentService)

local RebirthService = {}

local lastRequest: { [Player]: number } = {}
local inProgress: { [Player]: boolean } = {} -- drapeau anti double Rebirth (posé pendant les sauvegardes)
local notifyRemote: RemoteEvent

local function notify(player: Player, key: string)
	if player.Parent == Players then
		notifyRemote:FireClient(player, key)
	end
end

-- Cadeau du niveau atteint (Config/Rebirth.Gifts). Chaque élément est versé à part : un plafond atteint (500 caisses) ne bloque pas les autres.
-- Aucun yield : versé dans la même section que le reset, donc une seule fois par Rebirth.
local function grantGift(player: Player, level: number)
	local gift = RebirthRules.giftAt(level)
	if gift == nil then
		return
	end
	if gift.fragments ~= nil then
		FragmentService.addCapped(player, gift.fragments)
	end
	if gift.crate ~= nil and not CrateService.addCrates(player, gift.crate.id, gift.crate.count) then
		warn(`[RebirthService] caisses du Rebirth {level} non versées à {player.Name} (stock plein)`)
	end
	if gift.dynamite ~= nil then
		PitService.addDynamite(player, gift.dynamite)
	end
	if gift.gangues ~= nil then
		local granted = PitService.grantGiftGangues(player, gift.gangues.size, gift.gangues.count)
		if granted < gift.gangues.count then
			warn(`[RebirthService] {granted} Gangue(s) sur {gift.gangues.count} versée(s) à {player.Name}`)
		end
	end
	if gift.luckMinutes ~= nil then
		BoostService.activate(gift.luckMinutes, RebirthConfig.giftLuckMultiplier, RebirthConfig.giftLuckMaxMinutes)
		for _, other in Players:GetPlayers() do
			notify(other, "ok.luckPotion") -- tout le serveur en profite : tout le serveur le sait
		end
	end
end

-- Clé de refus, ou nil si le Rebirth est permis MAINTENANT. Aucune écriture.
local function refusal(player: Player): string?
	local data = DataService.get(player)
	if data == nil or not MuseumService.hasMuseum(player) then
		return "err.tryAgain"
	end
	if data.rebirths >= Settings.Rebirth.maxLevel then
		return "err.rebirth.max"
	end
	local evaluation = RebirthRules.evaluate(
		RebirthRules.withReserve(data.relics, data.loot.reserve),
		data.rebirths,
		MuseumService.isLocked
	)
	if not evaluation.available then
		return "err.rebirth.soon" -- ce niveau de Rebirth n'a pas encore d'exigence (arrive avec la prochaine Aile)
	end
	if not RebirthRules.canRebirth(data.coins, data.rebirths) then
		return "err.rebirth.notEnough"
	end
	if not evaluation.ok then
		return "err.rebirth.relics" -- relique(s) exigée(s) manquante(s)
	end
	if StealService.isBusy(player) then
		return "err.rebirth.busy"
	end
	for relicId in data.relics do
		if MuseumService.isLocked(relicId) then
			return "err.rebirth.busy" -- une relique est visée ou portée par un voleur
		end
	end
	return nil
end

local function handleRequest(player: Player)
	local clock = os.clock()
	if inProgress[player] or clock - (lastRequest[player] or -math.huge) < Settings.Rebirth.cooldown then
		return
	end
	lastRequest[player] = clock

	local key = refusal(player)
	if key ~= nil then
		notify(player, key)
		return
	end

	inProgress[player] = true
	-- Sauvegarde AVANT : l'état d'avant le reset est sur disque quoi qu'il arrive ensuite. Cette attente laisse le monde bouger,
	-- donc tout est revérifié juste après.
	if not DataService.saveNow(player) then
		inProgress[player] = nil
		notify(player, "err.tryAgain") -- sans sauvegarde de l'état d'avant, on ne touche à rien
		return
	end
	local ok, err = pcall(function()
		local recheck = refusal(player)
		if recheck ~= nil then
			notify(player, recheck)
			return
		end
		local data = DataService.get(player)
		if data == nil then
			return
		end

		-- Section atomique : aucun yield jusqu'à la fin du reset. TOUT ce qui peut échouer (évaluation, tirage de la mutation de la relique bonus) est calculé AVANT la première écriture ;
		-- les mutations de DONNÉES se font ensuite d'une traite ; l'affichage (attributs, socles, notification) est séparé dans son propre pcall : une erreur d'affichage ne laisse
		-- jamais un reset à moitié fait dans la sauvegarde (audit 2026-11-05).
		local evaluation = RebirthRules.evaluate(
			RebirthRules.withReserve(data.relics, data.loot.reserve),
			data.rebirths,
			MuseumService.isLocked
		)
		local newLevel = data.rebirths + 1
		local lost = RebirthRules.plan(data.relics, evaluation.protect, newLevel) -- les reliques exigées sont gardées
		local keptReserve = RebirthRules.planReserve(data.loot.reserve, newLevel, evaluation.protect)
		local reward = RebirthRules.rewardFor(newLevel)
		local bonus = RebirthRules.bonusRelicAt(newLevel)
		local bonusMutation: string? = nil
		local grantBonus = bonus ~= nil and data.codex[bonus.item] ~= true
		if grantBonus and bonus ~= nil then
			bonusMutation = RelicFactory.rollMutationOnly(bonus.mutationWing, bonus.mutationLuck)
		end
		if not MuseumService.removeManyData(data, lost) then
			notify(player, "err.rebirth.busy")
			return
		end
		EconomyService.resetCoins(player)
		data.loot.reserve = keptReserve
		data.rebirths = newLevel
		data.slots = math.max(data.slots, RebirthRules.slotsFor(newLevel))
		if reward ~= nil then
			data.cosmetics[reward.id] = true
		end
		if grantBonus and bonus ~= nil then
			-- Relique spéciale du niveau : jamais perdue (vitrine libre, sinon réserve), une seule fois (le Catalogue la retient).
			CodexRules.discover(data.codex, bonus.item)
			CrateService.grantRelic(player, data, bonus.item, bonusMutation)
		end
		local giftOk, giftErr = pcall(grantGift, player, newLevel)
		if not giftOk then
			warn(`[RebirthService] cadeau du Rebirth {newLevel} échoué pour {player.Name} : {giftErr}`)
		end
		local displayOk, displayErr = pcall(function()
			player:SetAttribute("Rebirths", data.rebirths)
			MuseumService.ensurePedestals(player)
			MuseumService.refreshDisplay(player)
			EconomyService.refreshIncome(player)
			CrateService.publish(player) -- la Réserve a changé
			SeasonService.onRebirth(player)
			PitService.onRenown(player) -- refonte : pioche et sac reviennent au niveau 1 (sans effet si le Gouffre est désactivé)
		end)
		if not displayOk then
			warn(
				`[RebirthService] affichage après Rebirth échoué pour {player.Name} (les données sont bonnes) : {displayErr}`
			)
		end
		notify(player, "ok.rebirth")
		AnalyticsHub.event(player, "Rebirth", newLevel)
		FunnelService.rebirthDone(player, newLevel)
		NewYearPoints.add(player, "rebirth")
		Remotes.get(Remotes.Names.RebirthDone):FireClient(player, {
			level = newLevel,
			slots = data.slots,
			incomeBonus = RebirthRules.incomeMultiplier(newLevel),
			titleId = if reward ~= nil then reward.id else nil,
		})
	end)
	if not ok then
		warn(`[RebirthService] Rebirth échoué pour {player.Name} : {err}`)
		notify(player, "err.tryAgain")
	end
	if not DataService.saveNow(player) then -- sauvegarde APRÈS, puis seulement on rouvre la porte
		warn(`[RebirthService] sauvegarde après Rebirth échouée pour {player.Name} (l'autosave réessaiera)`)
	end
	inProgress[player] = nil
end

-- À appeler après Remotes.create().
function RebirthService.init()
	notifyRemote = Remotes.get(Remotes.Names.Notify)
	Remotes.get(Remotes.Names.RequestRebirth).OnServerEvent:Connect(handleRequest)
	DataService.onLoaded(function(player, data)
		player:SetAttribute("Rebirths", data.rebirths)
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastRequest[player] = nil
		inProgress[player] = nil
	end)
end

return RebirthService
