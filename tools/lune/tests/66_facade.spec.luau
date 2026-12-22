--!nocheck
-- Tests de la façade qui suit les étages : couronne posée sur le dernier étage, bandeau caché à 1 étage, colonnes allongées.
local H = ...

local FacadeRules = H.shared("FacadeRules")

H.test("Façade : couronne posée sur les murs du dernier étage", function()
	H.eq(FacadeRules.delta(2), 0, "2 étages : dessin d'origine")
	H.near(FacadeRules.delta(1), 19.6 - 42.5, 1e-6, "1 étage : la couronne descend sur le rez-de-chaussée")
	H.near(FacadeRules.delta(3), 19.6 + 42 - 42.5, 1e-6, "3 étages : elle monte sur le 3e")
	H.near(42.5 + FacadeRules.delta(6), FacadeRules.wallTop(6), 1e-6, "6 étages : sur les murs du 6e")
end)

H.test("Façade : rangement des pièces et plan", function()
	H.eq(FacadeRules.classify(52.5, 61.4), "crown", "fronton")
	H.eq(FacadeRules.classify(19.6, 42.5), "upper", "bandeau")
	H.eq(FacadeRules.classify(5.3, 47.2), "shaft", "fût de colonne")
	H.eq(FacadeRules.classify(2, 5.3), "keep", "socle de colonne")
	local kind, d, visible = FacadeRules.plan(19.6, 42.5, 1, false)
	H.eq(kind, "upper", "bandeau")
	H.eq(visible, false, "caché à 1 étage")
	kind, d, visible = FacadeRules.plan(19.6, 42.5, 4, false)
	H.eq(visible, true, "visible dès 2 étages")
	kind, d = FacadeRules.plan(42.5, 44.7, 5, true)
	H.eq(d, 0, "salle des coffres : ne monte pas")
	kind, d = FacadeRules.plan(42.5, 44.7, 1, true)
	H.ok(d < 0, "mais descend à 1 étage")
end)
