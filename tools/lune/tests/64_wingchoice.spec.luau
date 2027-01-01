--!nocheck
-- Tests du sélecteur d'Aile du Gouffre : Aile choisie, meilleure par défaut, un changement par heure.
local H = ...

local WingRules = H.shared("WingRules")

H.test("Aile du Gouffre : meilleure par défaut, choix gardé s'il est débloqué", function()
	H.eq(WingRules.best(0), "Classic", "Rebirth 0 : Classique")
	H.eq(WingRules.best(10), "Egypt", "Rebirth 10 : Égypte")
	H.eq(WingRules.lootWing(nil, 10), "Egypt", "sans choix : la meilleure")
	H.eq(WingRules.lootWing("Classic", 10), "Classic", "choix Classique gardé")
	H.eq(WingRules.lootWing("Egypt", 3), WingRules.best(3), "choix plus débloqué (Rebirth plus bas) : la meilleure")
	H.eq(WingRules.lootWing("Prehistory", 99), "Egypt", "Aile désactivée : la meilleure")
	H.eq(#WingRules.unlocked(10), if WingRules.get("Aztec").enabled then 3 else 2, "Ailes débloquées")
	H.eq(WingRules.unlocked(10)[1], "Classic", "dans l'ordre")
end)

H.test("Aile du Gouffre : un changement par heure", function()
	local hour = 3600
	H.eq(WingRules.canChoose("Classic", nil, 10, 0, 1000, hour), true, "premier changement : tout de suite")
	local ok, err = WingRules.canChoose("Egypt", "Classic", 10, 1000, 1000 + 60, hour)
	H.eq(ok, false, "une minute après : refusé")
	H.eq(err, "err.pit.wingCooldown", "message du délai")
	H.eq(WingRules.canChoose("Egypt", "Classic", 10, 1000, 1000 + hour, hour), true, "une heure après : permis")
	ok, err = WingRules.canChoose("Egypt", nil, 10, 0, 5, hour)
	H.eq(ok, false, "déjà l'Aile actuelle")
	H.eq(err, nil, "sans message")
	ok, err = WingRules.canChoose("Egypt", nil, 2, 0, 5, hour)
	H.eq(err, "err.wingLocked", "Aile verrouillée")
	H.eq(WingRules.nextChangeAt(0, hour), 0, "jamais changé : libre")
	H.eq(WingRules.nextChangeAt(100, hour), 3700, "prochain changement")
end)
