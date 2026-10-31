--!strict

-- Textes EN/FR. Aucune chaîne en dur dans l'UI : on passe par Locale.get(localeId, clé).

local Locale = {}

Locale.Default = "en"

Locale.Strings = {
	en = {
		["rarity.common"] = "Common",
		["rarity.uncommon"] = "Uncommon",
		["rarity.rare"] = "Rare",
		["rarity.epic"] = "Epic",
		["rarity.legendary"] = "Legendary",
		["rarity.mythic"] = "Mythic",
		["rarity.divine"] = "Divine",
		["rarity.secret"] = "Secret",

		["mutation.golden"] = "Golden",
		["mutation.cursed"] = "Cursed",
		["mutation.void"] = "Void",
		["mutation.rainbow"] = "Rainbow",
		["mutation.frozen"] = "Frozen",
		["mutation.pumpkin"] = "Pumpkin",

		["boost.rarity"] = "Rarity luck",
		["boost.mutation"] = "Mutation luck",
		["boost.global"] = "Global luck",

		["relic.w1_common"] = "Common relic",
		["relic.w1_uncommon"] = "Uncommon relic",
		["relic.w1_rare"] = "Rare relic",
		["relic.w1_epic"] = "Epic relic",
		["relic.w1_legendary"] = "Legendary relic",
		["relic.w1_mythic"] = "Mythic relic",
		["relic.w1_divine"] = "Divine relic",
		["relic.w1_secret"] = "Secret relic",

		["ui.coins"] = "Coins",
		["ui.perSecond"] = "{0}/s",
		["ui.buy"] = "Buy",
		["ui.home"] = "Home",
		["ui.announce"] = "A {0} relic appeared: {1}!",
		["ui.price"] = "Price: {0}",
		["ui.income"] = "Income: {0}/s",
		["ui.offlineEarned"] = "Welcome back! You earned {0} coins while away.",
		["ui.slot"] = "Display case {0}",
		["ui.empty"] = "Empty",
		["err.notEnoughCoins"] = "Not enough coins.",
		["err.museumFull"] = "Your museum is full.",
		["err.noMuseum"] = "Your museum is not ready yet.",
		["err.cannotSell"] = "This relic cannot be sold.",
		["ok.sold"] = "Relic sold!",
		["ui.sell"] = "Sell for {0}",
		["err.tooFar"] = "Too far from the relic.",
		["err.alreadyTaken"] = "Someone took it first!",
		["err.tryAgain"] = "Something went wrong, try again.",
		["err.dataLoad"] = "Could not load your data. Please rejoin.",
		["err.sessionEnded"] = "Your session ended. Please rejoin.",
	},
	fr = {
		["rarity.common"] = "Commune",
		["rarity.uncommon"] = "Peu commune",
		["rarity.rare"] = "Rare",
		["rarity.epic"] = "Épique",
		["rarity.legendary"] = "Légendaire",
		["rarity.mythic"] = "Mythique",
		["rarity.divine"] = "Divine",
		["rarity.secret"] = "Secrète",

		["mutation.golden"] = "Dorée",
		["mutation.cursed"] = "Maudite",
		["mutation.void"] = "Du Vide",
		["mutation.rainbow"] = "Arc-en-ciel",
		["mutation.frozen"] = "Gelée",
		["mutation.pumpkin"] = "Citrouille",

		["boost.rarity"] = "Chance de rareté",
		["boost.mutation"] = "Chance de mutation",
		["boost.global"] = "Chance globale",

		["relic.w1_common"] = "Relique commune",
		["relic.w1_uncommon"] = "Relique peu commune",
		["relic.w1_rare"] = "Relique rare",
		["relic.w1_epic"] = "Relique épique",
		["relic.w1_legendary"] = "Relique légendaire",
		["relic.w1_mythic"] = "Relique mythique",
		["relic.w1_divine"] = "Relique divine",
		["relic.w1_secret"] = "Relique secrète",

		["ui.coins"] = "Pièces",
		["ui.perSecond"] = "{0}/s",
		["ui.buy"] = "Acheter",
		["ui.home"] = "Maison",
		["ui.announce"] = "Une relique {0} est apparue : {1} !",
		["ui.price"] = "Prix : {0}",
		["ui.income"] = "Revenu : {0}/s",
		["ui.offlineEarned"] = "Bon retour ! Tu as gagné {0} pièces pendant ton absence.",
		["ui.slot"] = "Vitrine {0}",
		["ui.empty"] = "Vide",
		["err.notEnoughCoins"] = "Pas assez de pièces.",
		["err.museumFull"] = "Ton musée est plein.",
		["err.noMuseum"] = "Ton musée n'est pas encore prêt.",
		["err.cannotSell"] = "Cette relique ne peut pas être vendue.",
		["ok.sold"] = "Relique vendue !",
		["ui.sell"] = "Vendre pour {0}",
		["err.tooFar"] = "Trop loin de la relique.",
		["err.alreadyTaken"] = "Quelqu'un l'a prise avant toi !",
		["err.tryAgain"] = "Un problème est survenu, réessaie.",
		["err.dataLoad"] = "Impossible de charger tes données. Reconnecte-toi.",
		["err.sessionEnded"] = "Ta session s'est terminée. Reconnecte-toi.",
	},
} :: { [string]: { [string]: string } }

-- localeId : valeur de Player.LocaleId (ex. "fr-fr"). Repli : langue par défaut, puis la clé elle-même.
-- Les "{0}", "{1}"... sont remplacés par les arguments.
function Locale.get(localeId: string, key: string, ...: any): string
	local lang = string.lower(string.sub(localeId, 1, 2))
	local strings = Locale.Strings[lang] or Locale.Strings[Locale.Default]
	local text = strings[key] or Locale.Strings[Locale.Default][key] or key
	local args = { ... }
	if #args == 0 then
		return text
	end
	local result = string.gsub(text, "{(%d+)}", function(index)
		local value = args[tonumber(index) :: number + 1]
		return if value ~= nil then tostring(value) else ""
	end)
	return result
end

return Locale
