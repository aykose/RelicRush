--!strict

-- Événements de serveur (Heure Dorée, pluie de météorites…) : un tous les Events.intervalSeconds, tiré au hasard parmi les événements activés (poids de Config/Events, jamais deux fois le même
-- d'affilée s'il y a le choix). L'état vit en MÉMOIRE du serveur (rien n'est sauvegardé : un événement ne sert à personne après un redémarrage) et est publié en attributs de Workspace
-- (ServerEvent = id, ServerEventUntil = os.time() de fin) : le client n'affiche qu'une bannière, il n'envoie rien. Le serveur applique les effets : le revenu x2 est lu par EconomyService
-- (incomeMultiplier), la chance par BoostService (setEventLuck, additive avec les potions). Aucun RemoteEvent : rien à falsifier.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local EventClock = require(ReplicatedStorage.Shared.EventClock)
local Events = require(ReplicatedStorage.Shared.Config.Events)
local NewYear = require(ReplicatedStorage.Shared.Config.NewYear)
local NewYearRules = require(ReplicatedStorage.Shared.NewYearRules)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local BoostService = require(script.Parent.BoostService)

local EventService = {}

local current: Events.EventDef? = nil
local endsAt = 0
local token = 0 -- identifie l'événement en cours : une fin programmée d'un ancien événement ne doit pas arrêter le nouveau
local lastId: string? = nil
local started = false
local rng = Random.new()

local function publish()
	workspace:SetAttribute("ServerEvent", if current ~= nil then current.id else nil)
	workspace:SetAttribute("ServerEventUntil", if current ~= nil then endsAt else nil)
end

-- Multiplicateur de revenu de l'événement en cours (1 sinon). Lu à chaque tick de revenu.
function EventService.incomeMultiplier(): number
	local event = current
	if event ~= nil and os.time() < endsAt and event.incomeMultiplier ~= nil then
		return math.max(event.incomeMultiplier, 1)
	end
	return 1
end

-- Événement en cours (nil si aucun), pour les tests et les écrans serveur.
function EventService.getCurrent(): Events.EventDef?
	if current ~= nil and os.time() < endsAt then
		return current
	end
	return nil
end

function EventService.stop()
	token += 1
	current = nil
	endsAt = 0
	BoostService.setEventLuck(1, 0)
	publish()
end

-- Démarre l'événement `id` (activé dans la config). `durationOverride` : durée en secondes (tests). Rend true s'il a démarré. Remplace un événement en cours.
function EventService.start(id: string, durationOverride: number?): boolean
	local definition: Events.EventDef? = nil
	for _, candidate in Events.List do
		if candidate.id == id and candidate.enabled then
			definition = candidate
		end
	end
	if definition == nil then
		return false
	end
	local duration = if durationOverride ~= nil then durationOverride else definition.durationSeconds
	if duration ~= duration or duration <= 0 then
		return false
	end
	token += 1
	local mine = token
	current = definition
	lastId = definition.id
	endsAt = os.time() + math.floor(duration)
	BoostService.setEventLuck(definition.luckMultiplier or 1, if definition.luckMultiplier ~= nil then endsAt else 0)
	publish()
	task.delay(duration, function()
		if token == mine then
			EventService.stop()
		end
	end)
	return true
end

-- Tire un événement activé au hasard (poids), en évitant le précédent s'il y a le choix.
local function pickId(): string?
	local pool: { Events.EventDef } = {}
	local total = 0
	for _, candidate in Events.List do
		if candidate.enabled and candidate.weight > 0 then
			table.insert(pool, candidate)
			total += candidate.weight
		end
	end
	if #pool > 1 and lastId ~= nil then
		local filtered: { Events.EventDef } = {}
		total = 0
		for _, candidate in pool do
			if candidate.id ~= lastId then
				table.insert(filtered, candidate)
				total += candidate.weight
			end
		end
		pool = filtered
	end
	if #pool == 0 then
		return nil
	end
	local pick = rng:NextNumber() * total
	for _, candidate in pool do
		pick -= candidate.weight
		if pick < 0 then
			return candidate.id
		end
	end
	return pool[#pool].id
end

-- Lance la boucle des événements (une seule fois).
function EventService.run()
	if started then
		return
	end
	started = true
	-- TEST (Studio seulement, jamais dans le vrai jeu) : Settings.Dev.startEvent lance cet événement tout de suite, pour le voir sans attendre 10 minutes.
	if RunService:IsStudio() and Settings.Dev.startEvent ~= "" then
		task.delay(
			Settings.Dev.startEventDelay,
			EventService.start,
			Settings.Dev.startEvent,
			Settings.Dev.startEventSeconds
		)
	end
	task.spawn(function()
		local bootAt = os.clock()
		local lastAt: number? = nil
		while true do
			task.wait(1)
			local now = EventClock.now()
			local show = NewYearRules.showAt(now)
			local running = EventService.getCurrent()
			if show ~= nil then
				-- Minuit remplace tout ; un serveur ouvert pendant le spectacle prend la fin.
				local bonusEnd = NewYearRules.bonusEndsAt(now)
				if bonusEnd ~= nil and (running == nil or running.id ~= "midnight") then
					EventService.start("midnight", bonusEnd - now)
					lastAt = os.clock()
				end
			elseif running == nil and NewYearRules.nextShow(now, NewYear.countdownSeconds + 300) == nil then
				-- Rien de nouveau juste avant un minuit : l'événement en cours doit finir avant le compte à rebours.
				local due = if lastAt ~= nil
					then lastAt + NewYearRules.eventInterval(now, Events.intervalSeconds)
					else bootAt + Events.firstDelaySeconds
				if os.clock() >= due then
					lastAt = os.clock()
					local id = pickId()
					if id ~= nil then
						EventService.start(id)
					end
				end
			end
		end
	end)
end

return EventService
