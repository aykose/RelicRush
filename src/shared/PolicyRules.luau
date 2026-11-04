--!strict

-- Règles PURES de conformité (PolicyService de Roblox) : transforme la réponse brute de GetPolicyInfoForPlayerAsync en deux décisions.
-- Principe : en cas de doute (réponse absente, champ manquant ou mal typé), on choisit le côté RESTRICTIF.
--   * achats aléatoires payants : restreints sauf si Roblox répond explicitement ArePaidRandomItemsRestricted == false ;
--   * échange d'objets payants : interdit sauf si Roblox répond explicitement IsPaidItemTradingAllowed == true.

local PolicyRules = {}

export type Decision = {
	paidRandomRestricted: boolean,
	paidTradingAllowed: boolean,
}

-- Décision appliquée tant que la politique n'est pas connue, ou si l'appel échoue.
PolicyRules.Restrictive = {
	paidRandomRestricted = true,
	paidTradingAllowed = false,
} :: Decision

function PolicyRules.decide(info: any): Decision
	if type(info) ~= "table" then
		return { paidRandomRestricted = true, paidTradingAllowed = false }
	end
	return {
		paidRandomRestricted = info.ArePaidRandomItemsRestricted ~= false,
		paidTradingAllowed = info.IsPaidItemTradingAllowed == true,
	}
end

-- Une caisse payante est vendable en tirage aléatoire seulement si la politique l'autorise ; sinon on propose l'achat direct (prix = valeur attendue) ou la version gratuite.
function PolicyRules.mayOfferPaidRandom(decision: Decision): boolean
	return not decision.paidRandomRestricted
end

-- Un objet payant (acheté en Robux) peut-il être échangé ? Un objet gratuit n'est pas concerné.
function PolicyRules.mayTrade(decision: Decision, itemIsPaid: boolean): boolean
	return (not itemIsPaid) or decision.paidTradingAllowed
end

return PolicyRules
