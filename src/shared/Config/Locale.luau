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
		["ui.steal"] = "Steal",
		["ui.stolen"] = "(stolen)",
		["ui.carry"] = "Bring it home! {0}s",
		["ok.stealGrabbed"] = "Got it! Bring it back to your museum!",
		["ok.delivered"] = "Relic delivered to your museum!",
		["warn.stealStarted"] = "Someone is stealing one of your relics!",
		["err.relicStolen"] = "One of your relics was stolen!",
		["err.steal.own"] = "You cannot steal from yourself.",
		["err.steal.busy"] = "You are already carrying a relic, or it is being stolen.",
		["err.steal.vault"] = "This display case cannot be robbed.",
		["err.steal.protected"] = "This player is protected right now.",
		["err.steal.newPlayer"] = "This player is too new to be robbed.",
		["err.steal.alarm"] = "The alarm is on!",
		["err.steal.limit"] = "Too many thefts. Try again later.",
		["err.steal.early"] = "You let go too early.",
		["err.steal.expired"] = "Too late, the relic went back to its owner.",
		["err.steal.lost"] = "The theft failed.",
		["err.steal.victimLeft"] = "The owner left, the relic stays with them.",
		["err.steal.stunned"] = "You are stunned!",
		["err.steal.netted"] = "You were netted! The relic went back.",
		["ok.netted"] = "Got the thief! Relic safe.",
		["err.net.tooFar"] = "Too far from the thief!",
		["ui.net"] = "NET!",
		["ui.stealAlert"] = "{0} is stealing from you!",
		["ui.alarm"] = "Alarm",
		["ui.alarmFree"] = "Alarm: free",
		["ui.alarmPrice"] = "Alarm: {0}",
		["ui.alarmActive"] = "Alarm: {0}s",
		["ok.alarmOn"] = "Alarm on!",
		["err.alarm.active"] = "The alarm is already on.",
		["err.alarm.cooldown"] = "The alarm is recharging.",
		["err.steal.thiefAlarm"] = "You cannot steal while your own alarm is on.",
		["ui.alarmCooldown"] = "Alarm in {0}s",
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
		["ui.steal"] = "Voler",
		["ui.stolen"] = "(volée)",
		["ui.carry"] = "Rapporte-la ! {0} s",
		["ok.stealGrabbed"] = "Tu l'as ! Rapporte-la dans ton musée !",
		["ok.delivered"] = "Relique livrée dans ton musée !",
		["warn.stealStarted"] = "Quelqu'un vole une de tes reliques !",
		["err.relicStolen"] = "Une de tes reliques a été volée !",
		["err.steal.own"] = "Tu ne peux pas te voler toi-même.",
		["err.steal.busy"] = "Tu portes déjà une relique, ou celle-ci est déjà visée.",
		["err.steal.vault"] = "Cette vitrine ne peut pas être cambriolée.",
		["err.steal.protected"] = "Ce joueur est protégé pour le moment.",
		["err.steal.newPlayer"] = "Ce joueur est trop récent pour être volé.",
		["err.steal.alarm"] = "L'alarme est active !",
		["err.steal.limit"] = "Trop de vols. Réessaie plus tard.",
		["err.steal.early"] = "Tu as relâché trop tôt.",
		["err.steal.expired"] = "Trop tard, la relique est retournée à son propriétaire.",
		["err.steal.lost"] = "Le vol a échoué.",
		["err.steal.victimLeft"] = "Le propriétaire est parti, la relique reste chez lui.",
		["err.steal.stunned"] = "Tu es étourdi !",
		["err.steal.netted"] = "Tu t'es fait filer ! La relique est retournée.",
		["ok.netted"] = "Voleur attrapé ! Relique sauvée.",
		["err.net.tooFar"] = "Trop loin du voleur !",
		["ui.net"] = "FILET !",
		["ui.stealAlert"] = "{0} te vole une relique !",
		["ui.alarm"] = "Alarme",
		["ui.alarmFree"] = "Alarme : gratuite",
		["ui.alarmPrice"] = "Alarme : {0}",
		["ui.alarmActive"] = "Alarme : {0} s",
		["ok.alarmOn"] = "Alarme activée !",
		["err.alarm.active"] = "L'alarme est déjà active.",
		["err.alarm.cooldown"] = "L'alarme se recharge.",
		["err.steal.thiefAlarm"] = "Tu ne peux pas voler tant que ta propre alarme est active.",
		["ui.alarmCooldown"] = "Alarme dans {0} s",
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
