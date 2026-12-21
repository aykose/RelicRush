--!nocheck
-- Durée de la Renommée 1 (= Rebirth 1) pour un joueur seul : voir sim_player.luau pour le modèle.
-- `lune run tools/lune/sim_economy [parties] [renommée]` depuis la racine. Sert à régler l'ordre de grandeur, pas à prédire.

local process = require("@lune/process")
local SimPlayer = require("./sim_player")

local args = process.args
local runs = tonumber(args[1]) or 20
local renown = tonumber(args[2]) or 0
local total, minT, maxT = 0, math.huge, 0
for seed = 1, runs do
	local minutes = SimPlayer.run(seed, renown, seed == 1)
	total += minutes
	minT = math.min(minT, minutes)
	maxT = math.max(maxT, minutes)
end
print(
	("Renommée %d : moyenne %.1f min (min %.1f, max %.1f) sur %d parties"):format(
		renown + 1,
		total / runs,
		minT,
		maxT,
		runs
	)
)
