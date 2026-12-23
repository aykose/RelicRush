--!nocheck
-- Salle de combat des Fouilles : elle doit pouvoir faire perdre (2026-12-23). L'équilibrage fin se fait avec tools/lune/sim_combat.
local H = ...
local Combat = H.shared("Config/Combat")
local Digs = H.shared("Config/Digs")
local Rules = H.shared("CombatRules")

local defs = {}
for _, def in Combat.Enemies do
	defs[def.id] = def
end

do
	H.test("dégâts : inchangés en solo, plus forts en groupe, plafonnés à 4 joueurs", function()
		H.eq(Rules.scaledDamage(20, 1), 20, "solo")
		H.ok(Rules.scaledDamage(20, 4) > Rules.scaledDamage(20, 2), "plus fort à 4 qu'à 2")
		H.eq(Rules.scaledDamage(20, 99), Rules.scaledDamage(20, 4), "plafond")
	end)
	H.test("aucun coup ne met KO à lui seul un joueur en pleine forme, même à 4", function()
		for _, def in Combat.Enemies do
			H.ok(Rules.scaledDamage(def.damage, 4) < Combat.Player.maxHealth / 3, def.id)
		end
		for id, boss in Combat.Bosses do
			for _, attack in boss.attacks do
				H.ok(Rules.scaledDamage(attack.damage, 4) < Combat.Player.maxHealth / 2, id .. " " .. attack.id)
			end
		end
	end)
	H.test("salle de combat : un joueur immobile y perd en moins de 30 s ; l'entraînement reste doux", function()
		for _, dig in Digs.List do
			local function perSecond(wave)
				local total = 0
				for _, entry in wave do
					total += entry.count * defs[entry.type].damage / defs[entry.type].attackInterval
				end
				return total
			end
			H.ok(perSecond(dig.waves[1]) * 30 > Combat.Player.maxHealth, dig.id)
			H.ok(perSecond(dig.tutorialWaves[1]) * 10 < Combat.Player.maxHealth, dig.id .. " entraînement")
		end
	end)
end
