-- TEST À DEUX JOUEURS (Vol), 2026-12-22. Même mode d'emploi que duo_server.luau, avec l'argument "vol" au lieu de "duo"
-- (les interrupteurs Marché et Échange ne comptent pas). La Nuit des Voleurs et les protections sont réglées en mémoire, le temps du test.
local STS = game:GetService("StudioTestService")
local okA, args = pcall(function()
	return STS:GetTestArgs()
end)
if not okA or args ~= "vol" then
	return
end
local Players = game:GetService("Players")
local ev = Instance.new("RemoteEvent")
ev.Name = "TmpDuo"
ev.Parent = game.ReplicatedStorage
local state = {}
local function st(p)
	state[p] = state[p] or { notes = {} }
	return state[p]
end
ev.OnServerEvent:Connect(function(p, k, v)
	local s = st(p)
	if k == "note" then
		table.insert(s.notes, tostring(v))
	else
		s[k] = v == nil and (k == "ready") or v
	end
end)
local out, fails = {}, 0
local function check(name, cond, extra)
	if not cond then
		fails += 1
	end
	table.insert(
		out,
		(if cond then "OK   " else "FAIL ") .. name .. (if extra ~= nil then "  [" .. tostring(extra) .. "]" else "")
	)
end
local okRun, err = pcall(function()
	local t0 = os.clock()
	while os.clock() - t0 < 60 do
		local n = 0
		for _, p in Players:GetPlayers() do
			if st(p).ready then
				n += 1
			end
		end
		if n >= 2 then
			break
		end
		task.wait(0.5)
	end
	local list = Players:GetPlayers()
	assert(#list >= 2, "moins de 2 joueurs prets : " .. #list)
	local A, B = list[1], list[2]
	local H = game.ServerStorage:WaitForChild("DevHooks", 20)
	for i = 1, 60 do
		if H:Invoke("snapshot", A) and H:Invoke("snapshot", B) then
			break
		end
		task.wait(0.5)
	end
	local TutRemote = "TutorialSkip"
	for _ = 1, 30 do
		ev:FireClient(A, TutRemote)
		ev:FireClient(B, TutRemote)
		task.wait(0.1)
	end
	task.wait(1)
	local function snap(p)
		return H:Invoke("snapshot", p)
	end
	local function count(s, item)
		local m, r = 0, 0
		for _, x in s.relics do
			if x.item == item then
				m += 1
			end
		end
		for _, x in s.reserve do
			if x.item == item then
				r += 1
			end
		end
		return m, r
	end
	local function total()
		local n = 0
		for _, p in { A, B } do
			local s = snap(p)
			for _ in s.relics do
				n += 1
			end
			n += #s.reserve
		end
		return n
	end
	local function slotOf(p, item)
		for id, x in snap(p).relics do
			if x.item == item then
				return x.slot, id
			end
		end
		return nil
	end
	local function fire(p, name, ...)
		ev:FireClient(p, name, ...)
		task.wait(1.5)
	end
	local function last(p)
		local n = st(p).notes
		return n[#n]
	end
	local function reset()
		st(A).notes = {}
		st(B).notes = {}
	end
	local function listingOf(item)
		for _, l in (st(B).market or {}) do
			if l.itemId == item then
				return l
			end
		end
		return nil
	end

	local RS = game.ReplicatedStorage
	local Heist = require(RS.Shared.Config.Social2).Heist :: any
	local S = require(RS.Shared.Config.Settings) :: any
	local function pedestal(p, slot)
		for _, x in workspace.Museums:GetDescendants() do
			if x:IsA("BasePart") and x:GetAttribute("Slot") == slot and x:GetAttribute("OwnerUserId") == p.UserId then
				return x.Position
			end
		end
		return nil
	end
	local function go(p, position, dx)
		H:Invoke("teleport", p, position + Vector3.new(dx or 5, 3, 0))
		task.wait(1.5)
	end
	H:Invoke("grantRelic", B, "art_amphora")
	H:Invoke("grantRelic", B, "secret_owl")
	H:Invoke("grantRelic", B, "egypt_oudjat")
	for _, p in { A, B } do
		H:Invoke("playTime", p, 9999)
	end
	task.wait(1)
	local sAmp, sOwl = (slotOf(B, "art_amphora")), (slotOf(B, "secret_owl"))
	local home = pedestal(A, 1)
	local target = pedestal(B, sAmp)
	local function has(p, item)
		local m, r = count(snap(p), item)
		return m + r
	end
	local tot = total()
	go(A, target)
	Heist.durationSeconds = 0
	reset()
	fire(A, "StealBegin", B.UserId, sAmp)
	check("hors de la Nuit : refuse", last(A) == "err.steal.notNight", last(A))
	Heist.durationSeconds = 3600
	reset()
	fire(A, "StealBegin", B.UserId, sAmp)
	check("protection d'arrivee", last(A) ~= nil and B:GetAttribute("StealerUserId") == nil, last(A))
	S.Steal.arrivalProtection = 0
	reset()
	fire(A, "StealBegin", B.UserId, sOwl)
	check("unique jamais volee", last(A) == "err.steal.unique", last(A))
	go(A, home)
	reset()
	fire(A, "StealBegin", B.UserId, sAmp)
	check("de trop loin : refuse", last(A) ~= nil, last(A))
	go(A, target)
	reset()
	fire(A, "StealBegin", B.UserId, sAmp)
	fire(A, "StealCommit")
	check("maintien trop court : refuse", last(A) == "err.steal.early", last(A))
	local function grab()
		reset()
		ev:FireClient(A, "StealBegin", B.UserId, sAmp)
		task.wait(3.2)
		ev:FireClient(A, "StealCommit")
		task.wait(0.7)
		return A:GetAttribute("CarriedItemId") == "art_amphora", last(A)
	end
	-- 1. triche : le client se téléporte chez lui
	local ok, why = grab()
	check("vol 1 : relique en main", ok, why)
	check("victime prevenue", B:GetAttribute("StealerUserId") == A.UserId)
	reset()
	fire(B, "SellRelic", sAmp, "art_amphora")
	check("la victime ne peut pas vendre la relique volee", has(B, "art_amphora") == 1, last(B))
	task.wait(4)
	ev:FireClient(A, "_pivot", home + Vector3.new(5, 3, 0))
	task.wait(2.5)
	check(
		"teleportation trichee : relique rendue",
		has(B, "art_amphora") == 1 and has(A, "art_amphora") == 0 and A:GetAttribute("CarriedItemId") == nil,
		last(A)
	)
	task.wait(4)
	-- 2. filet
	go(A, target)
	ok, why = grab()
	check("vol 2 : relique en main", ok, why)
	fire(B, "UseNet")
	local far = last(B)
	go(B, target, -3)
	reset()
	fire(B, "UseNet")
	check(
		"filet : relique rendue",
		A:GetAttribute("CarriedItemId") == nil and has(B, "art_amphora") == 1,
		tostring(far) .. " puis " .. table.concat(st(B).notes, ",")
	)
	task.wait(5)
	-- 3. livraison
	go(A, target)
	ok, why = grab()
	check("vol 3 : relique en main", ok, why)
	task.wait(5)
	go(A, home)
	task.wait(1.5)
	check("livraison : elle change de musee", has(A, "art_amphora") == 1 and has(B, "art_amphora") == 0, last(A))
	-- 4. quota et protection
	local sOud = (slotOf(B, "egypt_oudjat"))
	go(A, pedestal(B, sOud))
	reset()
	fire(A, "StealBegin", B.UserId, sOud)
	check("4e vol refuse", last(A) ~= nil and A:GetAttribute("CarriedItemId") == nil, last(A))
	check("total inchange apres tout", total() == tot, total() .. "/" .. tot)
end)
if not okRun then
	fails += 1
	table.insert(out, "ERREUR " .. tostring(err))
end
table.insert(out, "=> " .. fails .. " echec(s)")
STS:EndTest(table.concat(out, "\n"))
