--!strict

-- Mesures anonymes pour la bêta (analyse du 2026-11-14 : « mesurer avant d'ajuster »). Utilise le service d'analyse INTÉGRÉ de Roblox (AnalyticsService) : les données apparaissent dans
-- le tableau de bord du créateur (entonnoir d'accueil, événements personnalisés), aucune donnée personnelle n'est envoyée par le jeu et rien n'est stocké dans la sauvegarde.
-- Chaque appel est protégé : une erreur ou un service indisponible (Studio, anciennes versions) ne gêne jamais le jeu.
--   * entonnoir d'accueil : une étape par étape du tutoriel (où les nouveaux joueurs s'arrêtent) ;
--   * événements : achat de relique (rareté), Rebirth (niveau), récompense du jour (jour), expédition (issue), vente depuis « Mes reliques »...
-- Ajouter une mesure = un appel `AnalyticsHub.event("nom", valeur)` à l'endroit voulu.

local AnalyticsService = game:GetService("AnalyticsService")
local RunService = game:GetService("RunService")

local AnalyticsHub = {}

local function safely(method: string, ...: any)
	local ok, err = pcall(function(...)
		local service = AnalyticsService :: any
		if service[method] ~= nil then
			service[method](service, ...)
		end
	end, ...)
	if not ok then
		warn(`[AnalyticsHub] {method} : {err}`)
	end
end

-- Studio n'envoie rien à Roblox : les derniers appels sont gardés ici pour pouvoir les vérifier en test.
local recent: { string } = {}
local function remember(line: string)
	if RunService:IsStudio() then
		table.insert(recent, line)
		if #recent > 300 then
			table.remove(recent, 1)
		end
	end
end
function AnalyticsHub.debugRecent(): { string }
	return recent
end

-- Champs personnalisés (3 au maximum) : des textes « Nom - valeur », pour filtrer dans le tableau de bord.
local function customFields(fields: { string }?): { [string]: string }?
	if fields == nil then
		return nil
	end
	local result = {}
	for index = 1, math.min(#fields, 3) do
		result["CustomField0" .. index] = fields[index]
	end
	return result
end

-- Étape de l'entonnoir d'accueil atteinte (numéro 1, 2, 3... dans l'ordre, nom libre).
function AnalyticsHub.funnel(player: Player, step: number, name: string)
	remember(`Onboarding {step} {name}`)
	safely("LogOnboardingFunnelStepEvent", player, step, name)
end

-- Étape d'un autre entonnoir (Config/Funnels, par FunnelService). Les filtres du tableau de bord lisent les champs de la PREMIÈRE étape.
function AnalyticsHub.funnelStep(
	player: Player,
	funnel: string,
	sessionId: string,
	step: number,
	name: string,
	fields: { string }?
)
	remember(`{funnel} {step} {name}`)
	safely("LogFunnelStepEvent", player, funnel, sessionId, step, name, customFields(fields))
end

-- Événement personnalisé : un nom court, une valeur numérique (niveau, rareté, jour...) et des champs facultatifs.
function AnalyticsHub.event(player: Player, name: string, value: number?, fields: { string }?)
	remember(`Event {name} {value or 1} {if fields ~= nil then table.concat(fields, ", ") else ""}`)
	safely("LogCustomEvent", player, name, value or 1, customFields(fields))
end

return AnalyticsHub
