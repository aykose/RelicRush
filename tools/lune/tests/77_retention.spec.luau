--!nocheck
-- Première relique ouverte sur place, objectifs des 10 premières minutes, Gangue de nuit (2026-12-31).
local H = ...
local PitData = H.shared("PitData")
local PitRules = H.shared("PitRules")
local Pit = H.shared("Config/Pit")
local Goals = H.shared("Config/Goals")
local GoalRules = H.shared("GoalRules")
local Night = H.shared("Config/Night")
local NightRules = H.shared("NightRules")
local Icons = H.shared("Config/Icons")

local function gangue(opened)
	return {
		item = "art_easel",
		rarity = "Rare",
		size = "medium",
		state = "bag",
		foundAt = 1,
		order = 0,
		opened = opened,
	}
end

H.test("Première relique : portée au musée, prête sans restauration, jamais perdue", function()
	local s = PitData.newState()
	H.eq(PitData.addToBag(s, "a", gangue(true), 5), true)
	H.eq(PitData.addToBag(s, "b", gangue(nil), 5), true)
	H.eq(PitData.carried(s).item, "art_easel")
	local loaded = PitData.sanitize(s) -- il quitte avant d'arriver au musée
	H.eq(loaded.gangues.a.opened, true)
	H.eq(loaded.gangues.a.state, "bag")
	H.eq(PitData.deposit(loaded), 2)
	H.eq(loaded.gangues.a.state, "ready")
	H.eq(loaded.gangues.b.state, "queued", "une Gangue normale se restaure toujours")
	H.eq(PitData.carried(loaded), nil)
	H.eq(PitData.consume(loaded, "a") ~= nil, true)
	H.eq(loaded.restored, 1)
end)

H.test("Départ au Gouffre : une place du bord avec des blocs à portée", function()
	local function near(broken, angle)
		local px, pz = math.cos(angle) * Pit.Start.radius, math.sin(angle) * Pit.Start.radius
		local count = 0
		for x = -Pit.Grid.radius, Pit.Grid.radius do
			for z = -Pit.Grid.radius, Pit.Grid.radius do
				if PitRules.inBounds(x, 1, z) and not broken[PitRules.key(x, 1, z)] then
					local dx, dz = x * Pit.Grid.blockSize - px, z * Pit.Grid.blockSize - pz
					count += if dx * dx + dz * dz <= Pit.Start.view ^ 2 then 1 else 0
				end
			end
		end
		return count
	end
	for degrees = 0, 345, 15 do
		local angle = PitRules.startAngle({}, math.rad(degrees))
		H.eq(near({}, angle) >= Pit.Start.minBlocks, true, "départ à " .. degrees)
		H.eq(PitRules.startClear(math.deg(angle)), true, "décor devant la caméra, départ à " .. degrees)
	end
	-- Tout le côté est (x >= 5) est déjà creusé : on n'y pose personne.
	local broken = {}
	for x = 5, Pit.Grid.radius do
		for z = -Pit.Grid.radius, Pit.Grid.radius do
			broken[PitRules.key(x, 1, z)] = true
		end
	end
	H.eq(near(broken, PitRules.startAngle(broken, 0)) >= Pit.Start.minBlocks, true)
	H.eq(
		type(PitRules.startAngle(
			setmetatable({}, {
				__index = function()
					return true
				end,
			}),
			0
		)),
		"number"
	)
end)

local function facts(changes)
	local f = { restored = 0, pickaxe = 1, rebirths = 0, crates = 0, nightPlaced = false }
	for key, value in changes do
		f[key] = value
	end
	return f
end

H.test("Objectifs : départ, ancien joueur, Rebirth, sauvegarde abîmée", function()
	H.eq(GoalRules.firstOpen(facts({ restored = 1 })), 1)
	H.eq(GoalRules.firstOpen(facts({ restored = 5, pickaxe = 3 })), 4, "objectifs déjà faits : passés sans cadeau")
	H.eq(
		GoalRules.firstOpen(facts({ restored = 50, pickaxe = 1, rebirths = 1, crates = 2, nightPlaced = true })),
		GoalRules.finished
	)
	H.eq(GoalRules.progress(Goals.List[2], facts({ restored = 99 })), 3, "jamais 99 / 3")
	H.eq(GoalRules.sanitize(nil).step, 0)
	H.eq(GoalRules.sanitize({ step = 0 / 0 }).step, 0)
	H.eq(GoalRules.sanitize({ step = 99 }).step, GoalRules.finished)
	-- Gangue de nuit passée en premier : une vieille sauvegarde (sans `order`) garde son objectif, une seule fois.
	H.eq(GoalRules.newState().order, nil, "Reconcile ne doit pas marquer une vieille sauvegarde")
	H.eq(GoalRules.sanitize({ step = 0 }).step, 0)
	local moved = GoalRules.sanitize({ step = 2 })
	H.eq(Goals.List[moved.step].id, "pickaxe")
	H.eq(GoalRules.sanitize(moved).step, moved.step, "jamais décalée deux fois")
	H.eq(GoalRules.sanitize({ step = 6 }).step, GoalRules.finished)
	-- Ignorée, elle ne bloque pas la suite ; posée, elle est réussie et non passée.
	H.eq(GoalRules.isSkipped(Goals.List[1], facts({ restored = 2 })), false)
	H.eq(GoalRules.isSkipped(Goals.List[1], facts({ restored = 3 })), true)
	H.eq(GoalRules.isSkipped(Goals.List[1], facts({ restored = 3, nightPlaced = true })), false)
end)

H.test("Objectifs : chaque ligne est complète", function()
	local kinds = { coins = true, dynamite = true, crate = true, fragments = true }
	for _, goal in Goals.List do
		H.eq(kinds[goal.reward.kind], true, goal.id)
		H.eq(goal.reward.amount > 0 and goal.target > 0, true, goal.id)
		H.eq(Icons.get(goal.icon) ~= Icons.get("star"), true, goal.id .. " : icône")
		H.eq(GoalRules.isDone(goal, facts({})), false, goal.id .. " : pas fait au départ")
		H.eq(
			GoalRules.isDone(goal, facts({ restored = 99, pickaxe = 9, crates = 9, nightPlaced = true })),
			true,
			goal.id .. " : faisable"
		)
	end
end)

H.test("Gangue de nuit : phases, première Épique, horloge truquée", function()
	local s = NightRules.newState()
	H.eq(NightRules.phase(s, 1000), "empty")
	H.eq(NightRules.readyAt(s), 0)
	s.startedAt = 1000
	local at = NightRules.readyAt(s)
	H.eq(at, 1000 + Night.hours * 3600)
	H.eq(NightRules.phase(s, at - 1), "sleeping")
	H.eq(NightRules.phase(s, at), "ready")
	H.eq(NightRules.rarity(s, 0), "Epic", "promise dans le message de la pose")
	s.opened = 1
	H.eq(NightRules.rarity(s, 0), "Rare")
	H.eq(NightRules.rarity(s, 0.9999), "Legendary")
	local sum = 0
	for _, entry in Night.Odds do
		sum += entry.chance
	end
	H.eq(sum, 100)
	H.eq(NightRules.sanitize({ startedAt = 9e9, opened = 2 }, 5000).startedAt, 5000, "jamais dans le futur")
	H.eq(NightRules.sanitize("x", 5000).startedAt, 0)
	local h, m = NightRules.timeLeft(7200, 0)
	H.eq(h * 60 + m, 120)
	h, m = NightRules.timeLeft(3599, 0)
	H.eq(h * 60 + m, 60)
end)

local Guide = H.shared("Config/Guide")
local GuideRules = H.shared("GuideRules")
local function ctx(changes)
	local c = {
		tutorialDone = true,
		goal = 1,
		rebirths = 0,
		seen = {},
		bag = 0,
		working = 0,
		cards = false,
		toolsWait = 0,
		atHome = false,
		canBuyPickaxe = false,
		giftReady = false,
	}
	for key, value in changes do
		c[key] = value
	end
	return c
end
local function nextId(changes)
	local entry = GuideRules.nextEntry(ctx(changes))
	return if entry ~= nil then entry.id else nil
end

H.test("Boutons présentés un par un, au bon moment", function()
	H.eq(nextId({}), nil, "rien d'utile : aucun voile")
	H.eq(nextId({ bag = 1 }), "g_bag")
	H.eq(nextId({ bag = 1, seen = { g_bag = true } }), nil, "une seule Gangue : on ne renvoie pas au musée")
	H.eq(nextId({ bag = 2, seen = { g_bag = true } }), "g_home")
	H.eq(nextId({ bag = 2, atHome = true, seen = { g_bag = true, g_home = true } }), "g_workshop")
	H.eq(nextId({ goal = 3, canBuyPickaxe = true }), "g_tools")
	H.eq(nextId({ goal = 3, canBuyPickaxe = true, working = 1 }), nil, "Outils attend la fin des restaurations")
	H.eq(nextId({ goal = 3, canBuyPickaxe = true, cards = true }), nil, "Outils attend la fermeture des cartes")
	H.eq(
		nextId({ goal = 3, canBuyPickaxe = true, working = 1, toolsWait = Guide.ToolsMaxWait }),
		"g_tools",
		"jamais bloqué"
	)
	H.eq(GuideRules.isShown("g_tools", ctx({ goal = 3, canBuyPickaxe = true, working = 1 })), false)
	H.eq(nextId({ goal = 3, giftReady = true }), nil)
	H.eq(nextId({ goal = 4, giftReady = true }), "g_gifts")
	H.eq(nextId({ bag = 3, tutorialDone = false }), nil, "jamais pendant le tutoriel")
	H.eq(nextId({ bag = 3, rebirths = 1 }), nil, "jamais un ancien joueur")
	H.eq(nextId({ bag = 3, goal = #Goals.List + 1 }), nil)
end)

H.test("Écran d'un débutant : seulement les boutons utiles ; ancien joueur : tous", function()
	local all = { "friends", "quests", "dynamite" }
	for _, entry in Guide.List do
		table.insert(all, entry.id)
	end
	for _, id in all do
		H.eq(GuideRules.isShown(id, ctx({})), false, id .. " : débutant")
		H.eq(GuideRules.isShown(id, ctx({ goal = 0 })), false, id .. " : pas encore chargé")
		H.eq(GuideRules.isShown(id, ctx({ tutorialDone = false })), false, id .. " : tutoriel")
		H.eq(GuideRules.isShown(id, ctx({ rebirths = 1 })), true, id .. " : Rebirth")
		H.eq(GuideRules.isShown(id, ctx({ goal = #Goals.List + 1 })), true, id .. " : objectifs finis")
	end
	H.eq(GuideRules.isShown("g_bag", ctx({ bag = 1 })), true, "utile : affiché même si le voile attend")
	H.eq(GuideRules.isShown("g_bag", ctx({ seen = { g_bag = true } })), true)
	H.eq(GuideRules.wantsNight(ctx({})), true)
	H.eq(GuideRules.wantsPit(ctx({})), false, "d'abord la Gangue de nuit")
	H.eq(GuideRules.wantsPit(ctx({ goal = 2 })), true)
	H.eq(
		GuideRules.wantsPit(ctx({ goal = 2, working = 1 })),
		false,
		"une relique se restaure : on ne le renvoie pas creuser"
	)
	H.eq(GuideRules.wantsPit(ctx({ goal = 3 })), false)
end)

H.test(
	"La Nuit des Voleurs et son annonce ne croisent jamais le compte à rebours, le film ni le bonus du Nouvel An",
	function()
		local NewYear = H.shared("Config/NewYear")
		local HeistRules = H.shared("HeistRules")
		for _, at in NewYear.Shows do
			for now = at - NewYear.countdownSeconds, at + NewYear.showSeconds, 5 do
				local phase = HeistRules.phase(now)
				H.eq(phase.active or phase.startsIn <= 300, false, "à " .. now - at .. " s de minuit")
			end
		end
	end
)

H.test("Notification de nuit : aucune langue, ou les quatre", function()
	if next(Night.notifications) ~= nil then
		for _, lang in { "en", "fr", "ru", "pt" } do
			H.eq(type(Night.notifications[lang]), "string", lang)
		end
	end
end)
