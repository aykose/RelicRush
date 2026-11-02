--!strict

-- Récompenses d'expédition : Fragments pour tous les joueurs qui terminent, plus la caisse garantie d'une VICTOIRE (sous un plafond quotidien). Versées
-- UNIQUEMENT à la fin validée de l'expédition (signal du salon), jamais en cours de route. Chaque versement est protégé par un JOURNAL par expédition
-- (data.loot.log, les 30 derniers identifiants) écrit dans la même section que le versement : rejouer le même signal ne paie jamais deux fois.
-- Un joueur éliminé en cours de route reçoit les Fragments de défaite (il a joué), jamais la caisse.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CrateRules = require(ReplicatedStorage.Shared.CrateRules)
local Crates = require(ReplicatedStorage.Shared.Config.Crates)
local ExpeditionRules = require(ReplicatedStorage.Shared.ExpeditionRules)
local Labyrinth = require(ReplicatedStorage.Shared.Config.Labyrinth)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local CrateService = require(script.Parent.CrateService)
local DataService = require(script.Parent.DataService)
local ExpeditionLobbyService = require(script.Parent.ExpeditionLobbyService)
local FragmentService = require(script.Parent.FragmentService)
local SeasonService = require(script.Parent.SeasonService)

local RewardService = {}

local summaryRemote: RemoteEvent

-- Verse la récompense d'UNE expédition à UN joueur. outcome : "victory" ou autre ("defeat"). Rend true si quelque chose a été versé.
-- bonusFragments : Fragments des coffres trouvés par le groupe (borné par la config : jamais plus que tous les coffres d'un labyrinthe).
function RewardService.grant(player: Player, runId: string, outcome: string, bonusFragments: number?): boolean
	local data = DataService.get(player)
	if data == nil or player.Parent ~= Players then
		return false
	end
	local loot = data.loot
	if table.find(loot.log, runId) ~= nil then
		return false -- déjà payée : idempotent
	end
	-- Le journal est écrit EN PREMIER, dans la même section sans yield : un plantage ne peut pas produire un double paiement.
	table.insert(loot.log, runId)
	while #loot.log > Crates.Rewards.maxRewardLog do
		table.remove(loot.log, 1)
	end

	local maxBonus = 0
	for _, chest in Labyrinth.Chests do
		maxBonus += chest.fragments
	end
	local bonus = if type(bonusFragments) == "number" and bonusFragments == bonusFragments
		then math.clamp(math.floor(bonusFragments), 0, maxBonus)
		else 0
	SeasonService.onExpedition(player, outcome)
	local fragments = CrateRules.fragmentsFor(outcome) + bonus
	local gotFragments = FragmentService.add(player, fragments)

	local gotCrate = false
	local convertedFragments = 0
	if outcome == "victory" then
		local today = ExpeditionRules.dayNumber(os.time())
		if loot.day ~= today then
			loot.day, loot.dayCount = today, 0
		end
		if loot.dayCount < Crates.Rewards.maxGuaranteedPerDay then
			gotCrate = CrateService.addCrates(player, Crates.Rewards.victoryCrate, 1)
			if gotCrate then
				loot.dayCount += 1
			else
				-- Stock de caisses plein : la caisse n'est pas perdue, elle est convertie en Fragments (son prix en boutique).
				local crate = CrateRules.getCrate(Crates.Rewards.victoryCrate)
				if crate ~= nil and FragmentService.add(player, crate.priceFragments) then
					fragments += crate.priceFragments
					convertedFragments = crate.priceFragments
				end
			end
		end
	end
	-- Détail affiché par l'écran de fin : ce qui a VRAIMENT été versé (rien si le versement de Fragments a échoué).
	summaryRemote:FireClient(player, {
		outcome = outcome,
		base = if gotFragments then CrateRules.fragmentsFor(outcome) else 0,
		bonus = if gotFragments then bonus else 0,
		converted = convertedFragments,
		crate = gotCrate,
	})
	return true
end

-- À appeler après Remotes.create(), ExpeditionLobbyService.init() et CrateService.init().
function RewardService.init()
	summaryRemote = Remotes.get(Remotes.Names.RewardSummary)
	ExpeditionLobbyService.onFinished(function(runId, players, outcome, bonusFragments)
		for _, player in players do
			local ok, err = pcall(RewardService.grant, player, runId, outcome, bonusFragments)
			if not ok then
				warn(`[RewardService] versement à {player.Name} échoué : {err}`)
			end
		end
	end)
	ExpeditionLobbyService.onReleased(function(runId, player)
		local ok, err = pcall(RewardService.grant, player, runId, "defeat")
		if not ok then
			warn(`[RewardService] versement à {player.Name} échoué : {err}`)
		end
	end)
end

return RewardService
