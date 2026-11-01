--!strict

-- Tutoriel, côté serveur : seul juge de la progression. Le profil garde l'étape en cours, les astuces déjà vues, et les marques
-- « relique offerte » et « récompense du vol » (une seule fois par compte : rejouer ne redonne rien). Une étape se termine
-- uniquement sur un événement validé ici (TutorialService.complete), jamais sur la demande du client. Le client ne peut que
-- passer le tutoriel (TutorialSkip) ; l'étape courante est recopiée dans l'attribut du joueur TutorialStep pour l'affichage.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Tutorial = require(ReplicatedStorage.Shared.Config.Tutorial)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local MuseumService = require(script.Parent.MuseumService)

local TutorialService = {}

local STEP_DONE = #Tutorial.Steps + 1 -- valeur de data.tutorial.step quand tout est fini ou passé

local function publish(player: Player, data: DataService.PlayerData)
	player:SetAttribute("TutorialStep", data.tutorial.step)
end

-- Rend l'identifiant de l'étape en cours, nil si le tutoriel est fini.
function TutorialService.currentStep(player: Player): string?
	local data = DataService.get(player)
	local step = data and Tutorial.Steps[data.tutorial.step]
	return if step then step.id else nil
end

-- Valide l'étape en cours si l'événement correspond. Rend true si elle vient d'être terminée.
function TutorialService.complete(player: Player, event: string): boolean
	local data = DataService.get(player)
	if data == nil then
		return false
	end
	local step = Tutorial.Steps[data.tutorial.step]
	if step == nil or step.completedBy ~= event then
		return false
	end
	data.tutorial.step += 1
	publish(player, data)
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

-- Passer le tutoriel : toutes les étapes sont considérées faites. N'enlève rien, ne donne rien.
local function handleSkip(player: Player)
	local data = DataService.get(player)
	if data == nil or data.tutorial.step >= STEP_DONE then
		return
	end
	data.tutorial.step = STEP_DONE
	publish(player, data)
end

-- À appeler après Remotes.create() et après MuseumService.init().
function TutorialService.init()
	Remotes.get(Remotes.Names.TutorialSkip).OnServerEvent:Connect(handleSkip)
	DataService.onLoaded(function(player, data)
		giveGift(player, data)
		if data.tutorial.step == 1 and data.tutorial.giftGiven then
			TutorialService.complete(player, "gift") -- la première étape est faite dès que la relique est là
		end
		publish(player, data)
	end)
end

return TutorialService
