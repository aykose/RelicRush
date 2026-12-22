-- TEST À DEUX JOUEURS (Marché et Échange), 2026-12-22. Temporaire dans src : copier en src/server/TmpDuo.server.luau, copier duo_client.luau en
-- src/client/TmpDuo.client.luau, activer Features.market et Features.trade, puis en mode Edit (execute_luau) :
-- game:GetService("StudioTestService"):ExecuteMultiplayerTestAsync(2, "duo"). Supprimer les deux copies ensuite.
local STS = game:GetService("StudioTestService")
local okA, args = pcall(function()
	return STS:GetTestArgs()
end)
if not okA or args ~= "duo" then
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

	-- trop peu de temps de jeu
	H:Invoke("grantRelic", A, "egypt_oudjat")
	H:Invoke("grantRelic", A, "secret_owl")
	H:Invoke("grantRelic", A, "art_amphora")
	H:Invoke("playTime", A, 0)
	H:Invoke("playTime", B, 0)
	reset()
	local RI = require(game.ReplicatedStorage.Shared.RelicInfo)
	local price = RI.getPrice("egypt_oudjat")
	fire(A, "MarketList", (slotOf(A, "egypt_oudjat")), price)
	check("nouveau joueur refuse", last(A) == "err.trade.tooNew", last(A))
	H:Invoke("playTime", A, 9999)
	H:Invoke("playTime", B, 9999)
	reset()
	fire(A, "MarketList", (slotOf(A, "secret_owl")), 100)
	check("unique refusee au marche", last(A) == "err.trade.unique", last(A))
	reset()
	fire(A, "MarketList", (slotOf(A, "egypt_oudjat")), price * 10)
	check("prix hors fourchette refuse", last(A) == "err.market.priceBand", last(A))
	reset()
	fire(A, "MarketList", (slotOf(A, "egypt_oudjat")), 0 / 0)
	check("prix NaN refuse", last(A) == "err.market.price", last(A))
	reset()
	fire(A, "MarketList", (slotOf(A, "egypt_oudjat")), price)
	check("mise en vente", last(A) == "ok.market.listed", last(A))
	local l = listingOf("egypt_oudjat")
	check("annonce vue par l'autre joueur", l ~= nil)
	-- B sans argent
	local bc = snap(B).coins
	if bc < price then
		reset()
		fire(B, "MarketBuy", l.id)
		check("achat sans argent refuse", last(B) == "err.trade.noCoins", last(B))
	end
	H:Invoke("addCoins", B, 100000)
	H:Invoke("addCoins", A, 1000)
	reset()
	fire(A, "MarketBuy", l.id)
	check("acheter sa propre annonce : rien", select(1, count(snap(A), "egypt_oudjat")) == 1)
	reset()
	fire(B, "MarketCancel", l.id)
	check("annuler l'annonce d'un autre : rien", listingOf("egypt_oudjat") ~= nil)
	local tot, ca, cb = total(), snap(A).coins, snap(B).coins
	reset()
	-- double toucher dans la meme image
	ev:FireClient(B, "MarketBuy", l.id)
	ev:FireClient(B, "MarketBuy", l.id)
	task.wait(2)
	local sa, sb = snap(A), snap(B)
	check(
		"acheteur a la relique (1 seule)",
		select(1, count(sb, "egypt_oudjat")) + select(2, count(sb, "egypt_oudjat")) == 1
	)
	check("vendeur ne l'a plus", select(1, count(sa, "egypt_oudjat")) == 0)
	check("aucune relique creee ni perdue", total() == tot, total() .. "/" .. tot)
	check(
		"acheteur debite une fois (revenu compris)",
		cb - sb.coins <= price and cb - sb.coins > price - 2000,
		cb - sb.coins
	)
	check(
		"vendeur paye ~90 %",
		sa.coins - ca >= price * 0.9 and sa.coins - ca < price * 0.9 + 2000,
		sa.coins - ca .. " pour " .. price
	)
	check("annonce retiree", listingOf("egypt_oudjat") == nil)
	-- rachat d'une annonce disparue
	reset()
	fire(B, "MarketBuy", l.id)
	check("annonce deja vendue", last(B) == "err.market.gone", last(B))
	-- musee plein -> Reserve
	H:Invoke("fillMuseum", B, "art_palette")
	local ap = RI.getPrice("art_amphora")
	reset()
	fire(A, "MarketList", (slotOf(A, "art_amphora")), ap)
	local l2 = listingOf("art_amphora")
	check("2e annonce", l2 ~= nil, last(A))
	if l2 then
		reset()
		fire(B, "MarketBuy", l2.id)
		local m, r = count(snap(B), "art_amphora")
		check("musee plein : va en Reserve", m == 0 and r == 1, last(B))
	end
	-- vente depuis la Reserve de B vers A
	local entry
	for _, x in snap(B).reserve do
		if x.item == "art_amphora" then
			entry = x.id
		end
	end
	if entry then
		reset()
		fire(B, "MarketList", entry, ap)
		check("vente depuis la Reserve", last(B) == "ok.market.listed", last(B))
		local l3
		for _, x in (st(A).market or {}) do
			if x.itemId == "art_amphora" then
				l3 = x
			end
		end
		H:Invoke("addCoins", A, 100000)
		if l3 then
			reset()
			fire(A, "MarketBuy", l3.id)
			local m = count(snap(A), "art_amphora")
			local mb, rb = count(snap(B), "art_amphora")
			check("A la recoit, B ne l'a plus", m == 1 and mb + rb == 0, last(A))
		end
	end
	-- vendeur au plafond de pieces
	reset()
	fire(A, "MarketList", (slotOf(A, "art_amphora")), ap)
	local l4 = listingOf("art_amphora")
	if l4 then
		H:Invoke("addCoins", A, 2 ^ 53 - 1 - snap(A).coins - 10)
		task.wait(0.1)
		local before = snap(B).coins
		reset()
		fire(B, "MarketBuy", l4.id)
		check(
			"vendeur au plafond : vente refusee, relique gardee",
			select(1, count(snap(A), "art_amphora")) == 1 and snap(B).coins >= before,
			last(B)
		)
		fire(A, "MarketCancel", l4.id)
	end
	-- ECHANGE
	tot = total()
	reset()
	fire(A, "TradeRequest", B.UserId)
	fire(B, "TradeRespond", true)
	check("echange ouvert", type(st(A).trade) == "table" and type(st(B).trade) == "table", last(A))
	local seenOwl = false
	for _, x in (type(st(A).trade) == "table" and st(A).trade.myRelics or {}) do
		if x.itemId == "secret_owl" then
			seenOwl = true
		end
	end
	check("unique absente de la liste d'echange", not seenOwl)
	local _, owl = slotOf(A, "secret_owl")
	reset()
	fire(A, "TradeOffer", { owl }, 0)
	check("echange d'une unique refuse", last(A) == "err.trade.unique", last(A))
	local _, amp = slotOf(A, "art_amphora")
	local _, oud = slotOf(B, "egypt_oudjat")
	reset()
	fire(B, "TradeOffer", { amp }, 0)
	check("offrir la relique d'un autre refuse", last(B) == "err.trade.notOwned", last(B))
	fire(A, "TradeOffer", { amp }, 0)
	fire(B, "TradeOffer", { oud }, 0)
	fire(A, "TradeConfirm")
	check("confirmer trop tot : rien", type(st(A).trade) == "table" and st(A).trade.confirmed.me ~= true)
	task.wait(5)
	fire(A, "TradeConfirm")
	fire(B, "TradeOffer", {}, 0)
	check("changer l'offre annule la confirmation", type(st(A).trade) == "table" and st(A).trade.confirmed.me ~= true)
	fire(B, "TradeOffer", { oud }, 0)
	task.wait(5.2)
	reset()
	fire(A, "TradeConfirm")
	fire(B, "TradeConfirm")
	task.wait(1)
	sa, sb = snap(A), snap(B)
	check("echange fait", last(A) == "ok.trade.done" or table.find(st(A).notes, "ok.trade.done") ~= nil, last(A))
	check(
		"A a l'Oudjat, B l'amphore",
		count(sa, "egypt_oudjat") == 1
			and count(sb, "art_amphora") == 1
			and count(sa, "art_amphora") == 0
			and count(sb, "egypt_oudjat") == 0
	)
	check("total inchange apres tout", total() == tot, total() .. "/" .. tot)
end)
if not okRun then
	fails += 1
	table.insert(out, "ERREUR " .. tostring(err))
end
table.insert(out, "=> " .. fails .. " echec(s)")
STS:EndTest(table.concat(out, "\n"))
