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
	if name == "_ui" then -- ce que le joueur voit vraiment (échange)
		local Players = game:GetService("Players")
		local me = Players.LocalPlayer
		local gui = me.PlayerGui
		local trade, invite = gui:FindFirstChild("TradeGui"), gui:FindFirstChild("TradeInviteGui")
		local report = { window = false, invite = false, prompt = false, theirs = 0, count = "" }
		for _, other in Players:GetPlayers() do
			local prompt = other ~= me and other.Character and other.Character:FindFirstChild("TradePrompt", true)
			if prompt then
				report.prompt = prompt.Enabled
			end
		end
		if trade and invite then
			report.window = trade.Dim.Visible
			report.invite = invite.Invite.Visible
			for _, cell in trade:FindFirstChild("Theirs", true).List:GetChildren() do
				if cell:IsA("TextButton") then
					report.theirs += 1
					report.count = cell.Count.Text
				end
			end
		end
		ev:FireServer("ui", report)
		return
	end
	R.get(name):FireServer(...)
end)
ev:FireServer("ready")
