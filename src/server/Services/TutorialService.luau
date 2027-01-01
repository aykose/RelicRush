--!strict

-- Tutoriel, côté serveur : seul juge de la progression. Le profil garde l'étape en cours, les astuces déjà vues, et les marques
-- « relique offerte » et « récompense du vol » (une seule fois par compte : rejouer ne redonne rien). Une étape se termine
-- uniquement sur un événement validé ici (TutorialService.complete), jamais sur la demande du client. Le client ne peut que
-- sauter l'étape courante (TutorialSkip) ; l'étape courante est recopiée dans l'attribut du joueur TutorialStep pour l'affichage.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Guide = require(ReplicatedStorage.Shared.Config.Guide)
local NewYear = require(ReplicatedStorage.Shared.Config.NewYear)
local Tutorial = require(ReplicatedStorage.Shared.Config.Tutorial)
local DataService = require(script.Parent.DataService)
local AnalyticsHub = require(script.Parent.AnalyticsHub)
local EconomyService = require(script.Parent.EconomyService)
local MuseumService = require(script.Parent.MuseumService)

local TutorialService = {}

local STEP_DONE = #Tutorial.Steps + 1 -- valeur de data.tutorial.step quand tout est fini ou passé

local function publish(player: Player, data: DataService.PlayerData)
	player:SetAttribute("TutorialStep", data.tutorial.step)
	-- Astuces déjà vues, en une chaîne « a,b,c » (affichage seulement).
	local ids = {}
	for id in data.tutorial.seen do
		table.insert(ids, id)
	end
	table.sort(ids)
	player:SetAttribute("TutorialSeen", table.concat(ids, ","))
end

-- Rend l'identifiant de l'étape en cours, nil si le tutoriel est fini.
function TutorialService.currentStep(player: Player): string?
	local data = DataService.get(player)
	local step = data and Tutorial.Steps[data.tutorial.step]
	return if step then step.id else nil
end

-- Événements arrivés AVANT leur étape (ex. un achat pendant l'étape « relique offerte ») : gardés en mémoire pour que le joueur
-- rapide ne reste pas bloqué sur une étape qu'il a déjà accomplie. Perdu à la déconnexion (sans conséquence : l'étape se refait).
local early: { [Player]: { [string]: boolean } } = {}

-- Quand l'étape « relique offerte » devient la courante, le joueur a le temps de voir sa relique et son revenu avant l'étape suivante (délai mesuré par le serveur). Même si le don a
-- échoué (musée pas prêt), l'étape se termine : un joueur ne reste jamais bloqué sur une étape qu'il ne peut pas voir.
function TutorialService.armGift(player: Player, data: DataService.PlayerData)
	local step = Tutorial.Steps[data.tutorial.step]
	if step == nil or step.completedBy ~= "gift" then
		return
	end
	task.delay(Tutorial.GiftSeconds, function()
		if player.Parent == Players and DataService.get(player) == data then
			TutorialService.complete(player, "gift")
		end
	end)
end

-- Valide l'étape en cours si l'événement correspond (puis enchaîne sur les étapes déjà accomplies). Rend true si une étape
-- vient d'être terminée.
-- Écouteurs appelés quand un joueur termine la DERNIÈRE étape du tutoriel.
local finishedListeners: { (Player) -> () } = {}
function TutorialService.onFinished(listener: (Player) -> ())
	table.insert(finishedListeners, listener)
end

function TutorialService.complete(player: Player, event: string): boolean
	local data = DataService.get(player)
	if data == nil then
		return false
	end
	local step = Tutorial.Steps[data.tutorial.step]
	if step == nil then
		return false
	end
	if step.completedBy ~= event then
		-- Événement d'une étape à venir : on s'en souvient.
		for index = data.tutorial.step + 1, #Tutorial.Steps do
			if Tutorial.Steps[index].completedBy == event then
				local memo = early[player] or {}
				memo[event] = true
				early[player] = memo
			end
		end
		return false
	end
	local first = data.tutorial.step
	data.tutorial.step += 1
	local memo = early[player]
	while memo ~= nil do
		local nextStep = Tutorial.Steps[data.tutorial.step]
		if nextStep == nil or not memo[nextStep.completedBy] then
			break
		end
		memo[nextStep.completedBy] = nil
		data.tutorial.step += 1
	end
	publish(player, data)
	-- Entonnoir d'accueil : chaque étape qui VIENT d'être terminée. Le numéro 1 est l'arrivée (FunnelService).
	for index = first, data.tutorial.step - 1 do
		AnalyticsHub.funnel(player, index + 1, Tutorial.Steps[index].id)
	end
	TutorialService.armGift(player, data)
	if Tutorial.Steps[data.tutorial.step] == nil then
		for _, listener in finishedListeners do
			task.spawn(listener, player)
		end
	end
	return true
end

-- La relique offerte : posée en vitrine par le serveur, une seule fois par compte. Un compte qui possède déjà des reliques
-- (profil de test, ancien joueur) ne la reçoit pas mais sa marque est posée quand même.
local function giveGift(player: Player, data: DataService.PlayerData)
	if data.tutorial.giftGiven then
		return
	end
	if next(data.relics) ~= nil then
		data.tutorial.giftGiven = true
		return
	end
	-- Le musée est assigné par MuseumService au chargement du profil ; on attend un court instant s'il n'est pas encore prêt.
	local waited = 0
	while not MuseumService.hasMuseum(player) and waited < 5 and player.Parent == Players do
		waited += task.wait(0.1)
	end
	if player.Parent ~= Players or DataService.get(player) ~= data then
		return
	end
	local relicId = MuseumService.addRelic(player, Tutorial.GiftItem, nil)
	if relicId ~= nil then
		data.tutorial.giftGiven = true -- même section sans yield que la pose : jamais deux cadeaux
		EconomyService.refreshIncome(player) -- le HUD affiche le revenu de la relique offerte tout de suite
	end
end

-- « Passer » : saute UNE seule étape (la courante), jamais tout le tutoriel. Rien n'est donné (pas de relique, pas de récompense) : l'étape est simplement considérée faite, puis la
-- suivante s'affiche (le cadeau, lui, est déjà posé à l'arrivée). Sur la dernière étape, cela termine le tutoriel.
local lastSkip: { [Player]: number } = {}
local function handleSkip(player: Player)
	local data = DataService.get(player)
	if data == nil or data.tutorial.step >= STEP_DONE then
		return
	end
	local now = os.clock()
	if now - (lastSkip[player] or -math.huge) < 0.5 then
		return -- un double tap ne saute pas deux étapes
	end
	lastSkip[player] = now
	local step = Tutorial.Steps[data.tutorial.step]
	if step ~= nil then
		AnalyticsHub.event(player, "TutorialSkipped", 1, { `Step - {step.id}` })
		TutorialService.complete(player, step.completedBy)
	end
end

-- Action d'interface annoncée par le client (écran ouvert, « Compris ») : seule une action de la liste blanche est retenue, et elle ne valide que l'étape correspondante.
local lastAction: { [Player]: number } = {}
local function handleAction(player: Player, action: any)
	if type(action) ~= "string" or Tutorial.ClientActions[action] ~= true then
		return
	end
	local now = os.clock()
	if now - (lastAction[player] or -math.huge) < 0.25 then
		return
	end
	lastAction[player] = now
	TutorialService.complete(player, action)
end

-- Une astuce a été affichée : seul un identifiant de la config est retenu (le client ne peut rien inventer ni grossir le profil).
local function handleHintSeen(player: Player, hintId: any, answer: any)
	local data = DataService.get(player)
	if data == nil or type(hintId) ~= "string" or data.tutorial.seen[hintId] then
		return
	end
	if hintId == NewYear.id or hintId == Tutorial.tradeNewsId then -- lancement de l'event (NewYearUI), actu de l'échange (NewsUI)
		data.tutorial.seen[hintId] = true
		publish(player, data)
		return
	end
	if hintId == Tutorial.favoriteId then -- favoris proposés (FavoritePrompt)
		data.tutorial.seen[hintId] = true
		publish(player, data)
		local reply = if answer == "Success" then "added" else "refused"
		AnalyticsHub.event(player, "FavoriteAsked", 1, { `Answer - {reply}` })
		return
	end
	for _, hint in Tutorial.Hints do
		if hint.id == hintId then
			data.tutorial.seen[hintId] = true
			publish(player, data)
			return
		end
	end
	-- Bouton présenté (Config/Guide) : touché, « Plus tard » ou sans réponse.
	for index, entry in Guide.List do
		if entry.id == hintId then
			data.tutorial.seen[hintId] = true
			publish(player, data)
			local reply = if answer == "touched" or answer == "later" then answer else "timeout"
			AnalyticsHub.event(player, "GuideShown", index, { `Button - {hintId}`, `Answer - {reply}` })
			return
		end
	end
end

-- Un ancien joueur connaît déjà ses boutons : aucune présentation (GoalService).
function TutorialService.skipGuide(player: Player)
	local data = DataService.get(player)
	if data == nil then
		return
	end
	for _, entry in Guide.List do
		data.tutorial.seen[entry.id] = true
	end
	publish(player, data)
end

-- À appeler après Remotes.create() et après MuseumService.init().
function TutorialService.init()
	Remotes.get(Remotes.Names.TutorialSkip).OnServerEvent:Connect(handleSkip)
	Remotes.get(Remotes.Names.TutorialHintSeen).OnServerEvent:Connect(handleHintSeen)
	Remotes.get(Remotes.Names.TutorialAction).OnServerEvent:Connect(handleAction)
	Players.PlayerRemoving:Connect(function(player)
		early[player] = nil
		lastAction[player] = nil
		lastSkip[player] = nil
	end)
	DataService.onLoaded(function(player, data)
		giveGift(player, data)
		publish(player, data)
		TutorialService.armGift(player, data)
	end)
end

return TutorialService
