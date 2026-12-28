--!strict

-- Points de la Route de Minuit (event du Nouvel An). À part de NewYearService, qui dépend de PitService : ce module n'a besoin que du profil,
-- donc n'importe quel service peut l'appeler. Les sources et leurs valeurs sont dans Config/NewYear.Points ; hors de l'event, rien ne se passe.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EventClock = require(ReplicatedStorage.Shared.EventClock)
local NewYearRules = require(ReplicatedStorage.Shared.NewYearRules)
local DataService = require(script.Parent.DataService)

local NewYearPoints = {}

function NewYearPoints.publish(player: Player, data: DataService.PlayerData)
	player:SetAttribute("NewYearPoints", data.newYear.points)
	player:SetAttribute("NewYearClaimed", data.newYear.claimed)
end

function NewYearPoints.add(player: Player, source: string)
	local data = DataService.get(player)
	if data ~= nil and NewYearRules.addPoints(data.newYear, source, EventClock.now()) then
		player:SetAttribute("NewYearPoints", data.newYear.points)
	end
end

return NewYearPoints
