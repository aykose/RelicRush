--!strict

-- Heure UTC (secondes) des events à date fixe, la même sur le serveur et chez les joueurs. Dans Studio SEULEMENT, l'attribut de Workspace
-- « EventClockOffset » (secondes, DevHooks « eventClock ») avance l'heure pour tester un event avant sa date. Le vrai jeu ne le lit jamais.

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local EventClock = {}

local studio = RunService:IsStudio()

function EventClock.now(): number
	local now = if RunService:IsServer() then os.time() else Workspace:GetServerTimeNow()
	if studio then
		local offset = Workspace:GetAttribute("EventClockOffset")
		if type(offset) == "number" then
			now += offset
		end
	end
	return now
end

return EventClock
