--!strict

-- Cartes à retourner de la fin d'une Fouille : quelles cartes montrer pour un résumé RewardSummary (calcul pur, testé par Lune). Les récompenses sont déjà
-- versées par le serveur ; ici on ne décide que de l'affichage.

export type Summary = {
	victory: boolean,
	played: boolean, -- faux : le joueur n'a pas combattu, il ne gagne ni Fragments ni caisse
	fragments: number, -- total versé (base, coffres, caisse convertie)
	converted: number, -- part du total qui remplace une caisse (stock plein)
	crate: boolean,
	gangue: boolean,
	relic: string?, -- « placed » (vitrine), « reserve » ou nil
}

export type Card = { kind: string, amount: number, locked: boolean }

local EndCards = {}

local function whole(value: any): number
	return if type(value) == "number"
			and value == value
			and math.abs(value) < 1e9
		then math.max(0, math.floor(value))
		else 0
end

-- Lecture prudente : un champ manquant ou absurde ne doit jamais planter l'écran (le joueur y est bloqué).
function EndCards.read(payload: any): Summary?
	if type(payload) ~= "table" then
		return nil
	end
	local converted = whole(payload.converted)
	return {
		victory = payload.outcome == "victory",
		played = payload.played ~= false,
		fragments = whole(payload.base) + whole(payload.bonus) + converted,
		converted = converted,
		crate = payload.crate == true,
		gangue = payload.gangue == true,
		relic = if payload.painting == "placed" or payload.painting == "reserve" then payload.painting else nil,
	}
end

-- Cartes de gauche à droite, la plus belle d'abord. Défaite : en plus, ce que la victoire aurait donné, en cartes fermées (elles ne se retournent pas).
function EndCards.build(summary: Summary): { Card }
	local cards: { Card } = {}
	local function add(kind: string, amount: number, locked: boolean?)
		table.insert(cards, { kind = kind, amount = amount, locked = locked == true })
	end
	if summary.relic ~= nil then
		add("relic", 1)
	end
	if summary.gangue then
		add("gangue", 1)
	end
	if summary.crate then
		add("crate", 1)
	end
	if summary.played then
		add("fragments", summary.fragments)
	end
	if not summary.victory then
		add("gangue", 0, true)
		add("crate", 0, true)
	end
	return cards
end

-- Nombre de cartes que le joueur doit toucher avant que l'écran se ferme.
function EndCards.toFlip(cards: { Card }): number
	local count = 0
	for _, card in cards do
		if not card.locked then
			count += 1
		end
	end
	return count
end

return EndCards
