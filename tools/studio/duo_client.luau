-- Moitié client du test à deux joueurs : voir duo_server.luau.
local RS = game:GetService("ReplicatedStorage")
local ev = RS:WaitForChild("TmpDuo", 20)
if not ev then
	return
end
local R = require(RS.Shared.Remotes)
R.get("MarketState").OnClientEvent:Connect(function(l)
	ev:FireServer("market", l)
end)
R.get("TradeState").OnClientEvent:Connect(function(s)
	ev:FireServer("trade", s)
end)
R.get("Notify").OnClientEvent:Connect(function(k)
	ev:FireServer("note", k)
end)
ev.OnClientEvent:Connect(function(name, ...)
	if name == "_pivot" then -- triche : le client se téléporte lui-même
		local character = game:GetService("Players").LocalPlayer.Character
		if character then
			character:PivotTo(CFrame.new((...)))
		end
		return
	end
	R.get(name):FireServer(...)
end)
ev:FireServer("ready")
