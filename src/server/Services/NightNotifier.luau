--!strict

-- Notification Roblox « ta Gangue de nuit est prête » : programmée chez Roblox dès la pose, elle part à l'heure même si le serveur est fermé.
-- Roblox ne la livre qu'aux joueurs de 13 ans et plus qui l'ont acceptée, une par jour au maximum. Paquet officiel : ServerScriptService.OpenCloud
-- (dans la place, pas dans le dépôt).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local Night = require(ReplicatedStorage.Shared.Config.Night)

local NightNotifier = {}

local scheduled: { [Player]: number } = {} -- heure déjà programmée : jamais deux fois la même

function NightNotifier.schedule(player: Player, readyAt: number)
	local messageId = Night.notifications[Locale.lang(player.LocaleId)]
	local package = ServerScriptService:FindFirstChild("OpenCloud")
	if messageId == nil or package == nil or readyAt <= os.time() or scheduled[player] == readyAt then
		return
	end
	scheduled[player] = readyAt
	task.spawn(function()
		local ok, result = pcall(function()
			return (require :: any)(package.V2.UserNotification).createUserNotification(player.UserId, {
				payload = {
					type = "MOMENT",
					messageId = messageId,
					scheduleTime = DateTime.fromUnixTimestamp(readyAt):ToIsoDate(),
					analyticsData = { category = "NightReady" },
				},
			})
		end)
		if not ok or result.statusCode ~= 200 then
			-- Refus normal si le joueur n'a pas encore accepté : on réessaie quand la demande se ferme.
			if scheduled[player] == readyAt then
				scheduled[player] = nil
			end
		end
	end)
end

function NightNotifier.forget(player: Player)
	scheduled[player] = nil
end

return NightNotifier
