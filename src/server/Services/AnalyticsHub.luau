--!strict

-- Mesures anonymes pour la bêta (analyse du 2026-11-14 : « mesurer avant d'ajuster »). Utilise le service d'analyse INTÉGRÉ de Roblox (AnalyticsService) : les données apparaissent dans
-- le tableau de bord du créateur (entonnoir d'accueil, événements personnalisés), aucune donnée personnelle n'est envoyée par le jeu et rien n'est stocké dans la sauvegarde.
-- Chaque appel est protégé : une erreur ou un service indisponible (Studio, anciennes versions) ne gêne jamais le jeu.
--   * entonnoir d'accueil : une étape par étape du tutoriel (où les nouveaux joueurs s'arrêtent) ;
--   * événements : achat de relique (rareté), Rebirth (niveau), récompense du jour (jour), expédition (issue), vente depuis « Mes reliques »...
-- Ajouter une mesure = un appel `AnalyticsHub.event("nom", valeur)` à l'endroit voulu.

local AnalyticsService = game:GetService("AnalyticsService")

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

-- Étape de l'entonnoir d'accueil atteinte (numéro 1, 2, 3... dans l'ordre, nom libre).
function AnalyticsHub.funnel(player: Player, step: number, name: string)
	safely("LogOnboardingFunnelStepEvent", player, step, name)
end

-- Événement personnalisé : un nom court et une valeur numérique (niveau, rareté, jour...).
function AnalyticsHub.event(player: Player, name: string, value: number?)
	safely("LogCustomEvent", player, name, value or 1)
end

return AnalyticsHub
