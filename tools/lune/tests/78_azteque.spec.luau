--!nocheck
-- Aile Aztèque : 24 reliques (5/4/4/3/3/2/2/1), chacune avec son modèle et son nom dans les 4 langues.
local H = ...

local Relics = H.shared("Config/Relics")
local RelicModels = H.shared("Config/RelicModels")
local Locale = H.shared("Config/Locale")

H.test("Aztèque : 24 reliques, bonnes raretés, modèle et nom partout", function()
	local counts, total = {}, 0
	for _, item in Relics.Items do
		if item.wing == "Aztec" then
			total += 1
			counts[item.rarity] = (counts[item.rarity] or 0) + 1
			H.ok(RelicModels.get(item.id) ~= nil, "modèle de " .. item.id)
			for _, lang in { "en", "fr", "ru", "pt" } do
				H.ok(Locale.Strings[lang][item.nameKey] ~= nil, item.id .. " en " .. lang)
			end
		end
	end
	H.eq(total, 24, "24 reliques")
	local wanted = { Common = 5, Uncommon = 4, Rare = 4, Epic = 3, Legendary = 3, Mythic = 2, Divine = 2, Secret = 1 }
	for rarity, count in wanted do
		H.eq(counts[rarity], count, rarity)
	end
end)
