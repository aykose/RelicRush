--!nocheck
-- Animation de creusage (2026-12-23) : le geste suit la cadence de la pioche, l'impact est rapide, et le corps revient à la marche normale.
local H = ...

local Tools = H.shared("Config/Tools")
local SwingRules = H.shared("SwingRules")

H.test("Coup de pioche : fini avant le coup suivant, à tous les niveaux", function()
	for _, pickaxe in Tools.Pickaxes do
		local duration = SwingRules.duration(pickaxe.speed)
		H.ok(duration > 0 and duration <= 1 / pickaxe.speed, `niveau {pickaxe.level}`)
	end
end)

H.test("Coup de pioche : levée, impact, puis remontée", function()
	local d = 0.4
	H.eq(SwingRules.strike(0, d), 0, "départ levée")
	H.ok(math.abs(SwingRules.strike(d * SwingRules.CONTACT, d) - 1) < 1e-6, "impact")
	H.eq(SwingRules.strike(d, d), 0, "revenue levée")
	H.eq(SwingRules.strike(d * 10, d), 0, "reste levée après")
end)

H.test("Coup de pioche : le corps est rendu à la fin", function()
	local d = 0.4
	H.eq(SwingRules.weight(1, 0, d), 1, "plein pendant le coup")
	H.ok(not SwingRules.finished(d, d), "pas rangée tout de suite")
	local last = d + SwingRules.HOLD + SwingRules.FADE_OUT
	H.ok(SwingRules.weight(5, last, d) < 1e-6 and SwingRules.finished(last + 1e-6, d), "rangée après la pause")
end)

local Combat = H.shared("Config/Combat")

H.test("Combat : le geste touche puis finit avant le coup suivant, et le corps fait un tour entier", function()
	local d = SwingRules.ATTACK_DURATION
	H.ok(d < Combat.Player.attackInterval, "fini avant le coup suivant")
	H.ok(d + SwingRules.HOLD >= Combat.Player.attackInterval, "la pioche reste en garde entre deux coups")
	H.ok(SwingRules.contactDelay(d, SwingRules.ATTACK_CONTACT) < 0.3, "contact rapide")
	H.eq(SwingRules.spin(0, d), 0, "départ du tour")
	H.ok(SwingRules.spin(d * 0.1, d) < 0, "élan en arrière avant le tour")
	H.eq(SwingRules.spin(d, d), 1, "tour complet : le corps revient exactement en place")
	H.eq(SwingRules.reach(d * 0.3, d), 1, "pioche tendue pendant le tour")
	H.eq(SwingRules.reach(d, d), 0, "revenue en garde")
end)

H.test("Gestes : aucun saut d'une image à l'autre", function()
	local d = 0.5
	local curves = { SwingRules.strike, SwingRules.spin, SwingRules.reach, SwingRules.hop }
	for index, curve in curves do
		for i = 1, 200 do
			local change = math.abs(curve(i / 200 * d, d) - curve((i - 1) / 200 * d, d))
			H.ok(change < 0.08, `courbe {index}, instant {i}`)
		end
	end
	H.eq(SwingRules.hop(d * SwingRules.POWER_CONTACT, d), 0, "retombé au contact")
end)
