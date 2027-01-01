-- Moitié client du test des Clubs à deux joueurs : voir duo_club_server.luau.
local RS = game:GetService("ReplicatedStorage")
local ev = RS:WaitForChild("TmpClub", 20)
if not ev then
	return
end
local R = require(RS.Shared.Remotes)
for _, name in { "ClubState", "ClubList", "ClubInvite", "Notify" } do
	R.get(name).OnClientEvent:Connect(function(...)
		ev:FireServer(name, ...)
	end)
end
ev.OnClientEvent:Connect(function(...)
	R.get("ClubAction"):FireServer(...)
end)
ev:FireServer("ready", true)
