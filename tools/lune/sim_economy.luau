--!nocheck
-- Simulation de la nouvelle boucle (refonte 2026-12-19) : un joueur creuse seul, achète la meilleure pioche, le sac et les tables dès qu'il peut,
-- expose ses meilleures reliques, vend le reste. Mesure le temps pour atteindre le seuil de Renommée 1.
-- `lune run tools/lune/sim_economy [graines]` depuis la racine. Modèle volontairement simple : sert à régler l'ordre de grandeur, pas à prédire.

local process = require("@lune/process")
local H = require("./harness")

local Pit = H.shared("Config/Pit")
local Relics = H.shared("Config/Relics")
local Restore = H.shared("Config/Restore")
local PitRules = H.shared("PitRules")
local ToolRules = H.shared("ToolRules")
local RestoreRules = H.shared("RestoreRules")
local SeededRandom = H.shared("SeededRandom")
local Settings = H.shared("Config/Settings")

local site = PitRules.getSite("Classic")
local THRESHOLD = 700_000 -- seuil de Renommée 1 (Config/Rebirth)
local TRIP_SECONDS = 20 -- aller-retour Gouffre - musée
local MOVE_SECONDS = 0.4 -- se placer devant le bloc suivant
local SELL_RATE = Settings.Museum.sellRate
local SLOTS = Settings.Museum.startingSlots

local rarity = {}
for _, r in Relics.Rarities do
	rarity[r.id] = r
end

local function simulate(seed: number, verbose: boolean)
	local random = SeededRandom.stream(seed)
	local t = 0
	local coins = 500
	local pick, bag, tables = 1, 1, 1
	local carried = {}
	local queue = {} -- Gangues à restaurer
	local jobs = {}
	local display = {} -- revenus des vitrines
	local log = {}
	local firstGangueAt, firstIncomeAt

	local function income()
		local total = 0
		for _, v in display do
			total += v
		end
		return total
	end

	local function place(rarityId)
		local value = rarity[rarityId].income
		if #display < SLOTS then
			table.insert(display, value)
			firstIncomeAt = firstIncomeAt or t
			return
		end
		table.sort(display)
		if value > display[1] then
			display[1] = value -- l'ancienne relique part en réserve (prudent : on ne compte pas sa vente)
		else
			coins += math.floor(rarity[rarityId].price * SELL_RATE)
		end
	end

	local function advance(seconds)
		-- revenu passif et restaurations en arrière-plan
		for _ = 1, seconds * 10 do
			t += 0.1
			coins += income() * 0.1
			for i = 1, tables do
				local job = jobs[i]
				if job and t >= job.done then
					place(job.rarity)
					jobs[i] = nil
				end
				if jobs[i] == nil and #queue > 0 then
					local g = table.remove(queue, 1)
					jobs[i] =
						{ rarity = g.rarity, done = t + RestoreRules.duration(g.size, 1, false, firstIncomeAt == nil) }
				end
			end
		end
	end

	local function shop()
		local bought = true
		while bought do
			bought = false
			local p = ToolRules.nextPickaxePrice(pick, site)
			local b = ToolRules.nextBackpackPrice(bag, site)
			local tp = RestoreRules.nextTablePrice(tables, site.coinScale)
			if p and coins >= p then
				coins -= p
				pick += 1
				bought = true
				table.insert(log, ("%5.1f min  pioche %d"):format(t / 60, pick))
			elseif b and coins >= b and b <= (p or math.huge) then
				coins -= b
				bag += 1
				bought = true
			elseif tp and coins >= tp and #queue > 2 then
				coins -= tp
				tables += 1
				bought = true
			end
		end
	end

	while coins < THRESHOLD and t < 4 * 3600 do
		-- couche la plus profonde permise par la pioche
		local layerIndex = 1
		for i, layer in Pit.Layers do
			if layer.minPickaxe <= pick then
				layerIndex = i
			end
		end
		local y = 0
		for i = 1, layerIndex - 1 do
			y += Pit.Layers[i].rows
		end
		y += 1
		local block = PitRules.blockAt(site, seed, math.floor(random() * 9) - 4, y, math.floor(random() * 9) - 4)
		local hits = math.ceil(block.health / ToolRules.hitDamage(pick, site, 0, block.health, block.layer.minHits))
		advance(hits / ToolRules.pickaxe(pick).speed + MOVE_SECONDS)
		local loot = PitRules.rollLoot(site, block, 1, 1, random)
		coins += loot.coins
		if loot.gangue then
			firstGangueAt = firstGangueAt or t
			table.insert(carried, loot.gangue)
			-- tutoriel : la toute première Gangue se rapporte tout de suite au musée
			if #carried >= ToolRules.capacity(bag, false) or firstIncomeAt == nil then
				advance(TRIP_SECONDS)
				for _, g in carried do
					table.insert(queue, g)
				end
				carried = {}
				shop()
			end
		end
		shop()
	end
	if verbose then
		for _, line in log do
			print(line)
		end
		print(
			("première Gangue %.0f s, premier revenu %.0f s, revenu final %d/s, couche max %d"):format(
				firstGangueAt or -1,
				firstIncomeAt or -1,
				income(),
				pick
			)
		)
	end
	return t / 60
end

local args = process.args
local runs = tonumber(args[1]) or 20
local total, minT, maxT = 0, math.huge, 0
for seed = 1, runs do
	local minutes = simulate(seed, seed == 1)
	total += minutes
	minT = math.min(minT, minutes)
	maxT = math.max(maxT, minutes)
end
print(("Renommée 1 : moyenne %.1f min (min %.1f, max %.1f) sur %d parties"):format(total / runs, minT, maxT, runs))
