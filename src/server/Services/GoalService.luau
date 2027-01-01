--!strict

-- Objectifs des 10 premières minutes, côté SERVEUR (Config/Goals). Une fois par seconde : l'objectif en cours est-il fait ? Si oui, le cadeau est versé
-- et l'objectif suivant noté dans la même section SANS yield (jamais deux cadeaux, jamais l'un sans l'autre). Le client ne demande rien : il affiche les
-- attributs GoalStep (0 = rien à montrer) et GoalProgress.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Goals = require(ReplicatedStorage.Shared.Config.Goals)
local GoalRules = require(ReplicatedStorage.Shared.GoalRules)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local Tutorial = require(ReplicatedStorage.Shared.Config.Tutorial)
local AnalyticsHub = require(script.Parent.AnalyticsHub)
local CrateService = require(script.Parent.CrateService)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local FragmentService = require(script.Parent.FragmentService)
local PitService = require(script.Parent.PitService)
local TutorialService = require(script.Parent.TutorialService)

local GoalService = {}

local lastReward: { [Player]: number } = {}

local function factsOf(data: DataService.PlayerData): GoalRules.Facts
	return {
		restored = data.pit.restored,
		pickaxe = data.pit.pickaxe,
		rebirths = data.rebirths,
		crates = #data.loot.history,
		nightPlaced = data.night.startedAt > 0 or data.night.opened > 0,
	}
end

-- Verse le cadeau. Rend false si rien n'a pu être versé (stock plein) : on réessaie au passage suivant. Aucun yield.
local function give(player: Player, reward: Goals.Reward): boolean
	if reward.kind == "coins" then
		return EconomyService.add(player, reward.amount)
	elseif reward.kind == "dynamite" then
		return PitService.addDynamite(player, reward.amount)
	elseif reward.kind == "crate" then
		return CrateService.canAddCrates(player, reward.amount)
			and CrateService.addCrates(player, "basic", reward.amount)
	elseif reward.kind == "fragments" then
		FragmentService.addCapped(player, reward.amount) -- au plafond : l'objectif passe quand même
		return true
	end
	return false
end

local function update(player: Player)
	local data = DataService.get(player)
	if data == nil or Tutorial.Steps[data.tutorial.step] ~= nil then
		return -- pendant le tutoriel, une seule consigne à la fois
	end
	local facts = factsOf(data)
	if data.goals.step == 0 then
		data.goals.step = GoalRules.firstOpen(facts)
		if data.goals.step > 1 then
			TutorialService.skipGuide(player)
		end
	end
	local goal = Goals.List[data.goals.step]
	if goal ~= nil and GoalRules.isSkipped(goal, facts) then
		data.goals.step += 1
		goal = Goals.List[data.goals.step]
	end
	if
		goal ~= nil
		and GoalRules.isDone(goal, facts)
		and os.clock() - (lastReward[player] or -math.huge) >= Goals.PauseSeconds
		and give(player, goal.reward)
	then
		AnalyticsHub.event(player, "GoalDone", data.goals.step, { `Goal - {goal.id}` })
		data.goals.step += 1
		lastReward[player] = os.clock()
		goal = Goals.List[data.goals.step]
	end
	-- L'avancement AVANT le numéro : le client lit les deux quand le numéro change.
	player:SetAttribute("GoalProgress", if goal ~= nil then GoalRules.progress(goal, facts) else 0)
	player:SetAttribute("GoalStep", if goal ~= nil then data.goals.step else GoalRules.finished)
end

function GoalService.start()
	if not Settings.Features.pit then
		return
	end
	Players.PlayerRemoving:Connect(function(player)
		lastReward[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			for _, player in Players:GetPlayers() do
				local ok, err = pcall(update, player)
				if not ok then
					warn(`[GoalService] {err}`)
				end
			end
		end
	end)
end

return GoalService
