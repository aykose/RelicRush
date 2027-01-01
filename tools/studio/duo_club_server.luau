-- TEST DES CLUBS À DEUX JOUEURS (2027-01-01). Copier en src/server/TmpClub.server.luau, copier duo_club_client.luau en
-- src/client/TmpClub.client.luau, mettre Features.clubs à true le temps du test, puis en mode Edit (execute_luau) :
-- game:GetService("StudioTestService"):ExecuteMultiplayerTestAsync(2, "club"). Supprimer les deux copies ensuite.
local STS = game:GetService("StudioTestService")
local okA, args = pcall(function()
	return STS:GetTestArgs()
end)
if not okA or args ~= "club" then
	return
end
local Players = game:GetService("Players")
local ev = Instance.new("RemoteEvent")
ev.Name = "TmpClub"
ev.Parent = game.ReplicatedStorage
local seen = {}
local function st(p)
	seen[p] = seen[p] or { notes = {} }
	return seen[p]
end
ev.OnServerEvent:Connect(function(p, k, ...)
	if k == "Notify" then
		table.insert(st(p).notes, (...))
	else
		st(p)[k] = { ... }
	end
end)
local out = {}
local function check(name, cond, extra)
	table.insert(out, (if cond then "OK   " else "FAIL ") .. name .. "  [" .. tostring(extra) .. "]")
end
local ok, err = pcall(function()
	local A, B
	for _ = 1, 120 do
		local list = Players:GetPlayers()
		A, B = list[1], list[2]
		if A and B and st(A).ready and st(B).ready then
			break
		end
		task.wait(0.5)
	end
	local H = game.ServerStorage:WaitForChild("DevHooks", 20)
	while not (H:Invoke("snapshot", A) and H:Invoke("snapshot", B)) do
		task.wait(0.5)
	end
	task.wait(2)
	local function act(p, ...)
		ev:FireClient(p, ...)
		task.wait(1.2)
		return st(p).notes[#st(p).notes]
	end
	local function club(p)
		return st(p).ClubState and st(p).ClubState[1]
	end
	local function coins(p)
		return H:Invoke("snapshot", p).coins
	end
	check("sans argent : refusé", act(A, "create", "Les Fouineurs", "rlc", false) == "err.notEnoughCoins", st(A).notes[#st(A).notes])
	H:Invoke("addCoins", A, 10000)
	local before = coins(A)
	check("nom refusé", act(A, "create", "X<3", "rlc", false) == "err.club.name")
	check("créé", act(A, "create", "Les Fouineurs", "rlc", false) == "ok.club.created", st(A).notes[#st(A).notes])
	check("payé 2 500", before - coins(A) > 2300 and before - coins(A) <= 2500, before - coins(A))
	check("tag au-dessus de la tête", A:GetAttribute("ClubTag") == "RLC", A:GetAttribute("ClubTag"))
	check("un seul Club", act(A, "create", "Autre Club", "abc", true) == "err.club.already")
	local id = club(A).id
	local listedAt = os.clock()
	act(B, "list")
	check("fermé : pas dans la liste", #st(B).ClubList[1] == 0, #st(B).ClubList[1])
	check("fermé : entrée refusée", act(B, "join", id) == "err.club.closed")
	act(A, "invite", B.UserId)
	check("invitation reçue", st(B).ClubInvite and st(B).ClubInvite[1] == id, st(B).ClubInvite and st(B).ClubInvite[2])
	check("entre avec l'invitation", act(B, "join", id) == "ok.club.joined", st(B).notes[#st(B).notes])
	check("deux membres, vus par les deux", #club(A).members == 2 and #club(B).members == 2)
	check("B n'est pas chef", act(B, "setOpen", true) == "err.club.notOwner")
	H:Invoke("clubBlocks", A, 290)
	H:Invoke("clubBlocks", B, 15)
	task.wait(1)
	check("305 blocs ensemble", club(B).blocks == 305, club(B).blocks)
	check("A a droit à 1 coffre, B à 0", #club(A).claimable == 1 and #club(B).claimable == 0, #club(A).claimable .. "/" .. #club(B).claimable)
	local f = H:Invoke("workshop", A).fragments
	check("coffre pris", act(A, "claim") == "ok.club.chest")
	check("+25 Fragments", H:Invoke("workshop", A).fragments == f + 25, H:Invoke("workshop", A).fragments - f)
	act(A, "claim")
	check("jamais deux fois", H:Invoke("workshop", A).fragments == f + 25)
	act(A, "kick", B.UserId)
	check("B exclu", club(B) == nil and B:GetAttribute("ClubTag") == nil, st(B).notes[#st(B).notes])
	check("exclu : ne revient pas seul", act(B, "join", id) == "err.club.closed")
	act(A, "setOpen", true)
	task.wait(math.max(1, 30.5 - (os.clock() - listedAt))) -- la liste est relue toutes les 30 s
	act(B, "list")
	check("ouvert : dans la liste", #st(B).ClubList[1] == 1 and st(B).ClubList[1][1].name == "Les Fouineurs", #st(B).ClubList[1])
	check("ouvert : B entre", act(B, "join", id) == "ok.club.joined")
	check("le chef part", act(A, "leave") == "ok.club.left" and A:GetAttribute("ClubTag") == nil)
	check("B devient chef", club(B).owner == B.UserId and #club(B).members == 1)
	act(B, "leave")
	check("vide : effacé", act(A, "join", id) == "err.club.gone", st(A).notes[#st(A).notes])
end)
if not ok then
	table.insert(out, "ERREUR " .. tostring(err))
end
STS:EndTest(table.concat(out, "\n"))
