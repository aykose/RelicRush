--!nocheck
-- Étape 3 de docs/PLAN_TOMBEAUX.md : à quelle fréquence le Tombeau s'ouvre-t-il ? Cible : 20 à 40 min entre la graine et l'ouverture.
-- `lune run tools/lune/sim_tomb [heures]` depuis la racine.
--
-- Modèle (ordre de grandeur, pas une prédiction) :
-- - chaque joueur suit la courbe de sim_player (pioches achetées dès que possible, tout remis à zéro à chaque Renommée = Rebirth) ;
-- - seul un joueur qui a la pioche minimale de la DERNIÈRE couche peut compter pour le Tombeau ; il passe BOTTOM_SHARE de son temps
--   au fond : un puits jusqu'à la dernière couche, puis des blocs de la première rangée de cette couche, de côté (PitRules.isExposed) ;
-- - les autres joueurs n'aident pas (prudent : en vrai ils creusent le haut des puits) ; les éboulis sont ignorés ;
-- - ouverture = max(fin du creusement, graine + minWaitSeconds), jamais après graine + maxWaitSeconds (ouverture forcée) ;
--   puis openSeconds + refillSeconds avant la graine suivante.

local process = require("@lune/process")
local H = require("./harness")
local SimPlayer = require("./sim_player")

local Pit = H.shared("Config/Pit")
local PitRules = H.shared("PitRules")
local ToolRules = H.shared("ToolRules")
local SeededRandom = H.shared("SeededRandom")

local site = PitRules.getSite("Classic")
local BOTTOM_SHARE = 0.5 -- part du temps d'un joueur « fond » passée à creuser pour le Tombeau
local MOVE_SECONDS = 0.4
local STEP = 5 -- secondes par pas de simulation
local MAX_RENOWN = 9 -- Aile Classique : Renommées 0 à 9 (le serveur regroupe par Aile)
local Tomb = Pit.Tomb
local lastLayer = Pit.Layers[#Pit.Layers]
local bottomPick = lastLayer.minPickaxe

local function blockSeconds(layer, pick: number, renown: number): number
	local health = layer.health * site.healthScale
	local hits = math.ceil(health / ToolRules.hitDamage(pick, site, renown, health, layer.minHits))
	return hits / ToolRules.pickaxe(pick).speed + MOVE_SECONDS
end

-- Travail pour ouvrir, en secondes d'un joueur de référence (pioche minimale du fond, Renommée 0).
local function workNeeded(players: number): number
	local shaft = 0
	for _, layer in Pit.Layers do
		local rows = if layer == lastLayer then 1 else layer.rows
		shaft += rows * blockSeconds(layer, bottomPick, 0)
	end
	local columns = math.ceil(PitRules.tombThreshold(players) * PitRules.columnCount() - 1e-9)
	return shaft + (columns - 1) * blockSeconds(lastLayer, bottomPick, 0)
end
local REF_BLOCK = blockSeconds(lastLayer, bottomPick, 0)

-- Courbes de progression mises en cache : [renommée][graine] = { minutes, pickAt }.
local curves = {}
local function curve(renown: number, seed: number)
	curves[renown] = curves[renown] or {}
	local key = seed % 12 + 1
	if curves[renown][key] == nil then
		local minutes, pickAt = SimPlayer.run(key, renown, false)
		curves[renown][key] = { seconds = minutes * 60, pickAt = pickAt }
	end
	return curves[renown][key]
end

local function newPlayer(random, renown: number, phase: number, id: number)
	local c = curve(renown, id)
	return { renown = renown, id = id, curve = c, started = -phase * c.seconds }
end

local function pickOf(p, t: number): number
	local elapsed = t - p.started
	local pick = 1
	for level, at in p.curve.pickAt do
		if at <= elapsed and level > pick then
			pick = level
		end
	end
	return pick
end

local function update(p, t: number)
	while t - p.started >= p.curve.seconds do
		p.started += p.curve.seconds
		p.renown = math.min(p.renown + 1, MAX_RENOWN)
		p.id += 7
		p.curve = curve(p.renown, p.id)
	end
end

-- Rend la liste des durées graine -> ouverture (minutes) et le nombre d'ouvertures forcées / au minimum.
local function server(count: number, renownOf, phased: boolean, hours: number, seed: number)
	local random = SeededRandom.stream(seed)
	local players = {}
	for i = 1, count do
		table.insert(players, newPlayer(random, renownOf(random), if phased then random() else 0, seed * 31 + i))
	end
	local need = workNeeded(count)
	local results, forced, atMin = {}, 0, 0
	local firstAt
	local t, seededAt, done = 0, 0, 0
	while t < hours * 3600 do
		local rate = 0
		for _, p in players do
			update(p, t)
			local pick = pickOf(p, t)
			if pick >= bottomPick then
				rate += BOTTOM_SHARE * REF_BLOCK / blockSeconds(lastLayer, pick, p.renown)
			end
		end
		done += rate * STEP
		t += STEP
		local waited = t - seededAt
		local open = (done >= need and waited >= Tomb.minWaitSeconds) or waited >= Tomb.maxWaitSeconds
		if open then
			if waited >= Tomb.maxWaitSeconds and done < need then
				forced += 1
			elseif waited <= Tomb.minWaitSeconds + STEP then
				atMin += 1
			end
			table.insert(results, waited / 60)
			firstAt = firstAt or t / 60
			t += Tomb.openSeconds + Tomb.refillSeconds
			seededAt, done = t, 0
		end
	end
	return results, forced, atMin, firstAt or hours * 60
end

local function report(label: string, renownOf, phased: boolean, hours: number)
	print(label)
	for _, count in { 1, 2, 4, 8, 11 } do
		local all, forced, atMin, first = {}, 0, 0, 0
		for seed = 1, 8 do
			local r, f, m, firstAt = server(count, renownOf, phased, hours, seed)
			first += firstAt / 8
			table.move(r, 1, #r, #all + 1, all)
			forced += f
			atMin += m
		end
		table.sort(all)
		local sum = 0
		for _, v in all do
			sum += v
		end
		print(
			("  %2d joueurs : 1er Tombeau %4.1f min, %3.1f par heure, graine -> ouverture %4.1f min (médiane %4.1f), forcées %3d %%, au minimum %3d %%"):format(
				count,
				first,
				#all / 8 / hours,
				sum / #all,
				all[math.max(1, math.ceil(#all / 2))],
				math.floor(100 * forced / #all + 0.5),
				math.floor(100 * atMin / #all + 0.5)
			)
		)
	end
end

local hours = tonumber(process.args[1]) or 6

print("Pioche minimale du fond : " .. bottomPick .. ". Moment où un joueur l'achète, par Renommée (sim_player) :")
for renown = 0, MAX_RENOWN do
	local total, sumPick, withPick = 0, 0, 0
	for key = 1, 12 do
		local c = curve(renown, key)
		total += c.seconds
		if c.pickAt[bottomPick] then
			sumPick += c.pickAt[bottomPick]
			withPick += 1
		end
	end
	local share = 0
	for key = 1, 12 do
		local c = curve(renown, key)
		if c.pickAt[bottomPick] then
			share += (c.seconds - c.pickAt[bottomPick]) / c.seconds
		end
	end
	print(
		("  Renommée %d : dure %5.1f min, pioche %d à %5.1f min (%2d/12), part du temps avec : %3d %%"):format(
			renown,
			total / 12 / 60,
			bottomPick,
			if withPick > 0 then sumPick / withPick / 60 else -1,
			withPick,
			math.floor(100 * share / 12 + 0.5)
		)
	)
end

report("Serveur neuf (tous Renommée 0, même départ) :", function()
	return 0
end, false, hours)
report("Débutants (Renommée 0 à 2, avancement au hasard) :", function(random)
	return math.floor(random() * 3)
end, true, hours)
report("Mélange (Renommée 0 à 9, avancement au hasard) :", function(random)
	return math.floor(random() * (MAX_RENOWN + 1))
end, true, hours)
