--!strict

-- Prix RÉELS des articles Robux, lus chez Roblox (MarketplaceService:GetProductInfo) au lieu des prix de Config/Products. Avec la tarification gérée de Roblox (prix régional, tests de prix),
-- le joueur paie un prix qui peut différer du prix par défaut : afficher le prix de la config serait faux. Le prix de la config sert seulement de REPLI quand la lecture échoue (réseau,
-- identifiant inconnu). Lecture seulement : l'achat reste décidé par le serveur (MonetizationService), jamais par ce prix. Un article sans identifiant (0) n'est jamais demandé.

local MarketplaceService = game:GetService("MarketplaceService")

local PriceCache = {}

export type Kind = "pass" | "product"

local prices: { [string]: number } = {} -- clé "pass:123" -> prix en Robux
local notForSale: { [string]: boolean } = {} -- Roblox répond, mais l'article n'a pas de prix (retiré de la vente)
local waiting: { [string]: { () -> () } } = {}

local function keyOf(kind: Kind, id: number): string
	return kind .. ":" .. tostring(id)
end

-- Prix déjà lu (nil s'il n'est pas encore connu, ou si l'article n'est pas en vente).
function PriceCache.get(kind: Kind, id: number): number?
	return prices[keyOf(kind, id)]
end

-- L'article répond mais n'est pas en vente.
function PriceCache.isNotForSale(kind: Kind, id: number): boolean
	return notForSale[keyOf(kind, id)] == true
end

-- Demande le prix en arrière-plan ; `onKnown` est rappelé (une fois) quand la réponse est arrivée, que le prix soit lu ou non (c'est à l'appelant de relire `get`). Plusieurs demandes
-- du même article partagent un seul appel réseau. Ne fait rien pour un identifiant <= 0.
function PriceCache.request(kind: Kind, id: number, onKnown: (() -> ())?)
	if id <= 0 then
		return
	end
	local key = keyOf(kind, id)
	if prices[key] ~= nil or notForSale[key] then
		if onKnown ~= nil then
			onKnown()
		end
		return
	end
	local list = waiting[key]
	if list ~= nil then
		if onKnown ~= nil then
			table.insert(list, onKnown)
		end
		return
	end
	local callbacks: { () -> () } = {}
	if onKnown ~= nil then
		table.insert(callbacks, onKnown)
	end
	waiting[key] = callbacks
	task.spawn(function()
		local infoType = if kind == "pass" then Enum.InfoType.GamePass else Enum.InfoType.Product
		local ok, info = pcall(function()
			return MarketplaceService:GetProductInfo(id, infoType)
		end)
		if ok and type(info) == "table" then
			local price = (info :: any).PriceInRobux
			if type(price) == "number" and price == price and price >= 0 then
				prices[key] = math.floor(price)
			else
				notForSale[key] = true
			end
		end
		-- Échec de lecture : rien n'est mémorisé (une prochaine demande réessaiera) ; l'écran garde le prix de repli.
		waiting[key] = nil
		for _, callback in callbacks do
			callback()
		end
	end)
end

return PriceCache
