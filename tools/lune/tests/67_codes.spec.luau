--!nocheck
-- Codes cadeaux : écriture du code, lignes de configuration refusées en entier, limite globale, une fois par joueur.
local H = ...

local CodeRules = H.shared("CodeRules")
local Relics = H.shared("Config/Relics")
local Locale = H.shared("Config/Locale")

H.test("Codes : texte tapé", function()
	H.eq(CodeRules.normalize(" noel 2026 "), "NOEL2026", "majuscules, sans espace")
	H.eq(CodeRules.normalize("abc"), nil, "trop court")
	H.eq(CodeRules.normalize("NOËL2026"), nil, "pas d'accent")
	H.eq(CodeRules.normalize(string.rep("A", 25)), nil, "trop long")
	H.eq(CodeRules.normalize(42), nil, "pas un texte")
end)

H.test("Codes : une ligne fausse est refusée en entier", function()
	local good = CodeRules.parseEntry({ max = 100, ends = "2026-12-31", fragments = 50, crates = 2, crate = "choice" })
	H.eq(good.max, 100, "max")
	H.eq(#good.parts, 2, "deux éléments")
	H.ok(CodeRules.parseEntry({ max = 5, relic = Relics.Items[1].id, mutation = "Gilded" }) ~= nil, "relique mutée")
	for name, bad in
		{
			sansMax = { fragments = 10 },
			sansCadeau = { max = 10 },
			champInconnu = { max = 10, fragment = 10 },
			deuxRefusables = { max = 10, fragments = 10, minutes = 5 },
			negatif = { max = 10, fragments = -5 },
			tropGros = { max = 10, fragments = 1e9 },
			caisse = { max = 10, crates = 1, crate = "nexistepas" },
			relique = { max = 10, relic = "nexistepas" },
			mutationSeule = { max = 10, fragments = 1, mutation = "Gilded" },
			date = { max = 10, fragments = 1, ends = "31/12/2026" },
		}
	do
		H.eq((CodeRules.parseEntry(bad)), nil, name)
	end
	local codes, problems =
		CodeRules.parse({ ["noel2026"] = { max = 1, fragments = 1 }, ["X"] = { max = 1, fragments = 1 } })
	H.ok(codes.NOEL2026 ~= nil, "nom normalisé")
	H.eq(#problems, 1, "le mauvais est signalé")
	H.eq(next((CodeRules.parse(nil))), nil, "pas de configuration : aucun code")
end)

H.test("Codes : limite globale, date de fin, une fois par joueur", function()
	H.eq(CodeRules.reserve(nil, 2), 1, "premier")
	H.eq(CodeRules.reserve(1, 2), 2, "dernier")
	H.eq(CodeRules.reserve(2, 2), nil, "épuisé")
	local entry = CodeRules.parseEntry({ max = 5, fragments = 1, ends = "2026-12-31" })
	H.eq(CodeRules.refusal(entry, false, entry.endsAt), nil, "encore bon à la dernière seconde")
	H.eq(CodeRules.refusal(entry, false, entry.endsAt + 1), "err.code.expired", "fini après")
	H.eq(CodeRules.refusal(entry, true, 0), "err.code.used", "déjà utilisé")
	H.eq(CodeRules.refusal(nil, false, 0), "err.code.unknown", "inconnu")
	local used = CodeRules.sanitizeUsed({ NOEL2026 = true, ["mauvais nom"] = true, AUTRE = 1 })
	H.eq(used.NOEL2026, true, "gardé")
	H.eq(used["mauvais nom"], nil, "jeté")
	H.eq(used.AUTRE, nil, "jeté")
end)

H.test("Codes : textes EN et FR", function()
	for _, key in
		{
			"code.button",
			"code.caption",
			"code.hint",
			"code.placeholder",
			"code.submit",
			"ok.code.claimed",
			"ok.code.relic",
			"err.code.unknown",
			"err.code.used",
			"err.code.expired",
			"err.code.empty",
			"err.code.retry",
			"err.code.wait",
		}
	do
		H.ok(Locale.get("en-us", key) ~= key, key .. " EN")
		H.ok(Locale.get("fr-fr", key) ~= key, key .. " FR")
	end
end)
