--!strict

-- Règles PURES de l'Échange direct et du marché (refonte 2026-12-19, section 9).
-- Le serveur (TradeService, à écrire en Studio) construit les vues des sauvegardes et appelle ces fonctions ; il déplace ensuite reliques et pièces
-- dans le MÊME pas d'exécution, sans yield (atomique) : les pièces passent par EconomyService, jamais écrites ici.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ReserveRules = require(ReplicatedStorage.Shared.ReserveRules)
local Pit = require(ReplicatedStorage.Shared.Config.Pit)
local Social2 = require(ReplicatedStorage.Shared.Config.Social2)

export type Offer = {
	relics: { string }, -- identifiants (GUID) des reliques proposées, du musée ou de la Réserve
}

-- Vue minimale d'une sauvegarde : ce dont les règles ont besoin, rien de plus.
export type RelicView = {
	slot: number?, -- vitrine ou coffre où elle est posée (une relique exposée s'échange : elle quitte sa vitrine)
	locked: boolean?, -- en cours de vol (MuseumService.isLocked) : jamais échangée tant que le vol n'est pas fini
	paid: boolean?, -- obtenue avec des Robux (caisse payante) : bloquée si la politique du pays l'interdit
	unique: boolean?, -- relique de l'Aile Secrète : elle ne se regagne pas, donc ne s'échange pas
	protected: boolean?, -- exigée pour la prochaine Renommée (gardée, jamais échangée par erreur)
}

export type Owner = {
	playTime: number,
	relics: { [string]: RelicView },
}

export type Session = {
	offers: { [number]: Offer }, -- 1 = celui qui a demandé, 2 = l'autre
	confirmed: { [number]: boolean },
	lockedUntil: number, -- os.clock() avant lequel personne ne peut confirmer
}

local TradeRules = {}

local function isWholeNumber(value: any): boolean
	return type(value) == "number" and value == value and value >= 0 and math.floor(value) == value and value < 1e15
end

-- Refus de principe (clé de traduction) ou nil.
function TradeRules.canTrade(owner: Owner): string?
	if owner.playTime < Social2.Trade.minPlayTimeSeconds then
		return "err.trade.tooNew"
	end
	return nil
end

-- Le bouton « Échanger » sert dans le hall et les musées, pas au-dessus du Gouffre (x, z : position au sol, Gouffre au centre).
function TradeRules.inZone(x: number, z: number): boolean
	local edge = Pit.Grid.radius * Pit.Grid.blockSize + Social2.Trade.pitMargin
	return x * x + z * z > edge * edge
end

-- L'offre est-elle valide pour ce propriétaire ? `paidTradingAllowed` : PolicyService.IsPaidItemTradingAllowed du joueur ET de son partenaire.
function TradeRules.validateOffer(offer: any, owner: Owner, paidTradingAllowed: boolean): string?
	if type(offer) ~= "table" or type(offer.relics) ~= "table" then
		return "err.trade.invalid"
	end
	if #offer.relics > Social2.Trade.maxRelicsPerSide then
		return "err.trade.tooMany"
	end
	local seen: { [string]: boolean } = {}
	for _, id in offer.relics do
		if type(id) ~= "string" or seen[id] then
			return "err.trade.invalid"
		end
		seen[id] = true
		local relic = owner.relics[id]
		if relic == nil then
			return "err.trade.notOwned"
		end
		if relic.locked then
			return "err.trade.locked"
		end
		if relic.unique then
			return "err.trade.unique"
		end
		if relic.protected then
			return "err.trade.protected"
		end
		if relic.paid and not paidTradingAllowed then
			return "err.trade.paidBlocked"
		end
	end
	return nil -- une offre vide est permise (un cadeau dans l'autre sens)
end

function TradeRules.newSession(now: number): Session
	return {
		offers = { { relics = {} }, { relics = {} } },
		confirmed = { false, false },
		lockedUntil = now + Social2.Trade.confirmDelaySeconds,
	}
end

-- Changer une offre annule TOUTES les confirmations et relance le délai : impossible de changer l'offre au dernier moment (arnaque classique).
function TradeRules.setOffer(session: Session, side: number, offer: Offer, now: number)
	session.offers[side] = offer
	session.confirmed = { false, false }
	session.lockedUntil = now + Social2.Trade.confirmDelaySeconds
end

function TradeRules.confirm(session: Session, side: number, now: number): boolean
	if now < session.lockedUntil then
		return false
	end
	local a, b = session.offers[1], session.offers[2]
	if #a.relics == 0 and #b.relics == 0 then
		return false -- rien à échanger
	end
	session.confirmed[side] = true
	return true
end

function TradeRules.isReady(session: Session): boolean
	return session.confirmed[1] and session.confirmed[2]
end

-- Déplacement des reliques (2026-12-29) : musée ET Réserve. Fonctions pures sur les tables de la sauvegarde, sans yield.
export type Moving = { item: string, mutation: string?, paid: boolean? }

-- Retire de la sauvegarde les reliques désignées (déjà validées par validateOffer) et les rend dans l'ordre.
function TradeRules.takeOut(
	relics: { [string]: ReserveRules.Record },
	reserve: { ReserveRules.Entry },
	ids: { string }
): { Moving }
	local out: { Moving } = {}
	for _, id in ids do
		local record = relics[id]
		if record ~= nil then
			relics[id] = nil
			table.insert(out, { item = record.item, mutation = record.mutation, paid = record.paid })
		else
			local entry = ReserveRules.take(reserve, id)
			if entry ~= nil then
				table.insert(out, { item = entry.item, mutation = entry.mutation, paid = entry.paid })
			end
		end
	end
	return out
end

-- Pose les reliques reçues : vitrine libre, sinon Réserve « en attente » (exposée seule dès qu'une vitrine se libère). Jamais perdue.
-- Rend le nombre de reliques parties en Réserve.
function TradeRules.putIn(
	relics: { [string]: ReserveRules.Record },
	reserve: { ReserveRules.Entry },
	list: { Moving },
	findSlot: () -> number?,
	makeId: () -> string
): number
	local stored = 0
	for _, entry in list do
		local slot = findSlot()
		if slot ~= nil then
			relics[makeId()] = { item = entry.item, mutation = entry.mutation, slot = slot, paid = entry.paid }
		else
			table.insert(reserve, { id = makeId(), item = entry.item, mutation = entry.mutation, paid = entry.paid })
			stored += 1
		end
	end
	return stored
end

-- Reliques identiques (même relique, même mutation) regroupées en une seule case « x5 ». Les ids de la Réserve passent d'abord :
-- on donne ce qui dort avant de vider une vitrine.
export type Listed = { id: string, itemId: string, mutationId: string?, reserve: boolean? }
export type Stack = { key: string, itemId: string, mutationId: string?, ids: { string } }

function TradeRules.stacks(list: { Listed }): { Stack }
	local byKey: { [string]: Stack } = {}
	local out: { Stack } = {}
	for pass = 1, 2 do
		for _, entry in list do
			if (entry.reserve == true) ~= (pass == 1) then
				continue
			end
			local key = entry.itemId .. "|" .. (entry.mutationId or "")
			local stack = byKey[key]
			if stack == nil then
				stack = { key = key, itemId = entry.itemId, mutationId = entry.mutationId, ids = {} }
				byKey[key] = stack
				table.insert(out, stack)
			end
			table.insert(stack.ids, entry.id)
		end
	end
	return out
end

-- Marché --------------------------------------------------------------------------------------------------------------------------------

-- Valeur de référence d'une relique : prix de base de sa rareté x multiplicateur de sa mutation (RelicInfo fournit ces deux nombres).
function TradeRules.referenceValue(basePrice: number, mutationMultiplier: number?): number
	return math.floor(basePrice * (mutationMultiplier or 1))
end

function TradeRules.priceBand(reference: number): (number, number)
	return math.floor(reference * Social2.Market.minPriceFactor), math.floor(reference * Social2.Market.maxPriceFactor)
end

function TradeRules.validateListingPrice(price: any, reference: number): string?
	if not isWholeNumber(price) or price <= 0 then
		return "err.market.price"
	end
	local low, high = TradeRules.priceBand(reference)
	if price < low or price > high then
		return "err.market.priceBand"
	end
	return nil
end

-- Ce que reçoit le vendeur (la taxe disparaît : puits de pièces).
function TradeRules.sellerProceeds(price: number): number
	return price - math.floor(price * Social2.Market.taxRate)
end

function TradeRules.isExpired(listedAt: number, now: number): boolean
	return now - listedAt >= Social2.Market.listingSeconds
end

function TradeRules.canList(owner: Owner, activeListings: number): string?
	if owner.playTime < Social2.Market.minPlayTimeSeconds then
		return "err.trade.tooNew"
	end
	if activeListings >= Social2.Market.maxListingsPerPlayer then
		return "err.market.full"
	end
	return nil
end

return TradeRules
