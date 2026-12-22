--!strict

-- Règles PURES de l'Échange direct et du marché (refonte 2026-12-19, section 9).
-- Le serveur (TradeService, à écrire en Studio) construit les vues des sauvegardes et appelle ces fonctions ; il déplace ensuite reliques et pièces
-- dans le MÊME pas d'exécution, sans yield (atomique) : les pièces passent par EconomyService, jamais écrites ici.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Social2 = require(ReplicatedStorage.Shared.Config.Social2)

export type Offer = {
	relics: { string }, -- identifiants (GUID) des reliques proposées
	coins: number,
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
	coins: number,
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

-- L'offre est-elle valide pour ce propriétaire ? `paidTradingAllowed` : PolicyService.IsPaidItemTradingAllowed du joueur ET de son partenaire.
function TradeRules.validateOffer(offer: any, owner: Owner, paidTradingAllowed: boolean): string?
	if type(offer) ~= "table" or type(offer.relics) ~= "table" then
		return "err.trade.invalid"
	end
	if not isWholeNumber(offer.coins) then
		return "err.trade.invalid"
	end
	if offer.coins > owner.coins then
		return "err.trade.noCoins"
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
		offers = { { relics = {}, coins = 0 }, { relics = {}, coins = 0 } },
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
	if #a.relics == 0 and a.coins == 0 and #b.relics == 0 and b.coins == 0 then
		return false -- rien à échanger
	end
	session.confirmed[side] = true
	return true
end

function TradeRules.isReady(session: Session): boolean
	return session.confirmed[1] and session.confirmed[2]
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
