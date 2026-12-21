--!nocheck
-- Étape 3 de docs/PLAN_TOMBEAUX.md : à quelle fréquence le Tombeau s'ouvre-t-il ? Cible : environ 25 min entre la graine et l'ouverture.
-- `lune run tools/lune/sim_tomb [heures] [variante|all] [part]` depuis la racine (part = part du temps au fond, 0,5 par défaut).
--
-- Modèle (ordre de grandeur, pas une prédiction) :
-- - chaque joueur suit la courbe de sim_player (pioches achetées dès que possible, tout remis à zéro à chaque Renommée = Rebirth) ;
-- - seul un joueur qui a la pioche minimale de la couche « verrou » compte pour le Tombeau ; il passe `share` de son temps au fond ;
--   il casse `blocksPerColumn` blocs du verrou par colonne, de côté (PitRules.isExposed) ; le puits d'accès est ignoré (moins d'une minute) ;
-- - les autres joueurs n'aident pas (prudent : en vrai ils creusent le haut des puits) ; les éboulis sont ignorés ;
-- - ouverture = max(fin du creusement, graine + minWait), jamais après graine + maxWaitSeconds (ouverture forcée) ;
--   puis openSeconds + refillSeconds avant la graine suivante.
-- Par défaut : les vrais réglages (variante « config »). `all` : aussi les variantes comparées le 2026-12-21 avant de choisir le Noyau.

local process = require("@lune/process")
local H = require("./harness")
local SimPlayer = require("./sim_player")

local Pit = H.shared("Config/Pit")
local PitRules = H.shared("PitRules")
local ToolRules = H.shared("ToolRules")
local SeededRandom = H.shared("SeededRandom")

local site = PitRules.getSite("Classic")
local MOVE_SECONDS = 0.4
local STEP = 5 -- secondes par pas de simulation
local MAX_RENOWN = 9 -- Aile Classique : Renommées 0 à 9 (le serveur regroupe par Aile)
local Tomb = Pit.Tomb
local crystal = Pit.Layers[#Pit.Layers - 1]
local core = Pit.Layers[#Pit.Layers]

-- Une couche « dure » : `hits` coups pour TOUTES les pioches permises (PV = coups, donc 1 dégât par coup après le plafond de minHits).
local function hardLayer(minPickaxe: number, hits: number)
	return { health = hits, minHits = hits, minPickaxe = minPickaxe }
end

local VARIANTS = {
	-- Les vrais réglages (Config/Pit : couche Noyau et Pit.Tomb), décision du 2026-12-21.
	{
		id = "config",
		label = "Config actuelle : Noyau, PitRules.tombNeeded, délai minimum de Pit.Tomb",
		gate = core,
		needed = PitRules.tombNeeded,
		minWait = Tomb.minWaitSeconds,
	},
	-- Variantes comparées le 2026-12-21 (ancien seuil par colonnes : 35 % à 8 joueurs ou plus, 35 % de ce seuil au moins).
	{
		id = "ancien",
		label = "Ancien : 1re rangée de la dernière couche, délai minimum 25 min",
		gate = crystal,
		blocksPerColumn = 1,
		minWait = 1500,
	},
	{
		id = "fond",
		label = "Toute la couche cristal (une rangée par bloc de colonne), minimum 10 min",
		gate = crystal,
		blocksPerColumn = crystal.rows,
		minWait = 600,
	},
	{
		id = "noyau40",
		label = "Couche Noyau, pioche 10, 40 coups par bloc, 1 rangée, minimum 10 min",
		gate = hardLayer(10, 40),
		blocksPerColumn = 1,
		minWait = 600,
	},
	{
		id = "noyau80",
		label = "Couche Noyau, pioche 10, 80 coups par bloc, 1 rangée, minimum 10 min",
		gate = hardLayer(10, 80),
		blocksPerColumn = 1,
		minWait = 600,
	},
	{
		id = "p12",
		label = "Couche Noyau, pioche 12 (2 M), 20 coups par bloc, 1 rangée, minimum 10 min",
		gate = hardLayer(12, 20),
		blocksPerColumn = 1,
		minWait = 600,
	},
	-- Seuil proportionnel : chaque joueur présent ajoute `perPlayer` blocs du verrou (chacun apporte en moyenne la même force de creusage).
	{
		id = "prop60",
		label = "Noyau, pioche 10, 60 coups, 30 blocs par joueur, minimum 10 min (25 à 30 min en jeu normal)",
		gate = hardLayer(10, 60),
		perPlayer = 30,
		minWait = 600,
	},
	{
		id = "prop60i",
		label = "Noyau, pioche 10, 60 coups, 50 blocs par joueur, minimum 10 min (environ 23 min en creusage intensif, part 1)",
		gate = hardLayer(10, 60),
		perPlayer = 50,
		minWait = 600,
	},
	{
		id = "prop30",
		label = "Noyau, pioche 10, 30 coups, 32 blocs par joueur, minimum 10 min",
		gate = hardLayer(10, 30),
		perPlayer = 32,
		minWait = 600,
	},
}

local function blockSeconds(layer, pick: number, renown: number): number
	local health = layer.health * site.healthScale
	local hits = math.ceil(health / ToolRules.hitDamage(pick, site, renown, health, layer.minHits))
	return hits / ToolRules.pickaxe(pick).speed + MOVE_SECONDS
end

-- Blocs du verrou à casser pour ouvrir, selon le nombre de joueurs (seuil actuel de PitRules.tombThreshold).
local function blocksNeeded(variant, players: number): number
	if variant.needed then
		return variant.needed(players)
	end
	if variant.perPlayer then
		return variant.perPlayer * math.max(1, players)
	end
	local threshold = 0.35 * math.clamp(math.max(1, players) / 8, 0.35, 1)
	local columns = math.ceil(threshold * PitRules.columnCount() - 1e-9)
	return columns * variant.blocksPerColumn
end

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

local function newPlayer(renown: number, phase: number, id: number)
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

-- Rend les durées graine -> ouverture (minutes), le nombre d'ouvertures forcées et l'heure du 1er Tombeau (minutes).
local function server(variant, share: number, count: number, renownOf, phased: boolean, hours: number, seed: number)
	local random = SeededRandom.stream(seed)
	local players = {}
	for i = 1, count do
		table.insert(players, newPlayer(renownOf(random), if phased then random() else 0, seed * 31 + i))
	end
	local need = blocksNeeded(variant, count)
	local gate = variant.gate
	local results, forced = {}, 0
	local firstAt
	local t, seededAt, done = 0, 0, 0
	while t < hours * 3600 do
		local rate = 0
		for _, p in players do
			update(p, t)
			local pick = pickOf(p, t)
			if pick >= gate.minPickaxe then
				rate += share / blockSeconds(gate, pick, p.renown)
			end
		end
		done += rate * STEP
		t += STEP
		local waited = t - seededAt
		if (done >= need and waited >= variant.minWait) or waited >= Tomb.maxWaitSeconds then
			if done < need then
				forced += 1
			end
			table.insert(results, waited / 60)
			firstAt = firstAt or t / 60
			t += Tomb.openSeconds + Tomb.refillSeconds
			seededAt, done = t, 0
		end
	end
	return results, forced, firstAt or hours * 60
end

local SCENARIOS = {
	{
		label = "Débutants (Renommée 0 à 2)",
		renownOf = function(random)
			return math.floor(random() * 3)
		end,
	},
	{
		label = "Mélange (Renommée 0 à 9)",
		renownOf = function(random)
			return math.floor(random() * (MAX_RENOWN + 1))
		end,
	},
}

local function report(variant, share: number, hours: number)
	print(("%s  [%s]"):format(variant.label, variant.id))
	for _, scenario in SCENARIOS do
		print("  " .. scenario.label)
		for _, count in { 1, 2, 4, 8, 11 } do
			local all, forced, first = {}, 0, 0
			for seed = 1, 8 do
				local r, f, firstAt = server(variant, share, count, scenario.renownOf, true, hours, seed)
				table.move(r, 1, #r, #all + 1, all)
				forced += f
				first += firstAt / 8
			end
			table.sort(all)
			local sum = 0
			for _, v in all do
				sum += v
			end
			print(
				("    %2d joueurs : 1er %4.1f min | %3.1f / h | graine -> ouverture %4.1f min (médiane %4.1f, de %4.1f à %4.1f) | forcées %3d %%"):format(
					count,
					first,
					#all / 8 / hours,
					sum / #all,
					all[math.max(1, math.ceil(#all / 2))],
					all[1],
					all[#all],
					math.floor(100 * forced / #all + 0.5)
				)
			)
		end
	end
end

local args = process.args
local hours = tonumber(args[1]) or 6
local wanted = args[2] or "config"
local share = tonumber(args[3]) or 0.5

print(
	("Part du temps au fond : %d %%. Moment de l'achat des pioches 10 et 12, par Renommée (sim_player) :"):format(
		share * 100
	)
)
for renown = 0, MAX_RENOWN do
	local total, line = 0, ""
	for key = 1, 12 do
		total += curve(renown, key).seconds
	end
	for _, level in { 10, 12 } do
		local sum, with, owned = 0, 0, 0
		for key = 1, 12 do
			local c = curve(renown, key)
			if c.pickAt[level] then
				sum += c.pickAt[level]
				with += 1
				owned += (c.seconds - c.pickAt[level]) / c.seconds
			end
		end
		line ..= ("  pioche %d à %5.1f min (%2d/12, %3d %% du temps)"):format(
			level,
			if with > 0 then sum / with / 60 else -1,
			with,
			math.floor(100 * owned / 12 + 0.5)
		)
	end
	print(("  Renommée %d : %5.1f min%s"):format(renown, total / 12 / 60, line))
end

for _, variant in VARIANTS do
	if wanted == "all" or wanted == variant.id then
		report(variant, share, hours)
	end
end
