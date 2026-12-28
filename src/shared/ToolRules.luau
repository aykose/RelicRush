--!strict

-- Règles PURES des outils du Gouffre : puissance réelle, prix réel, prochain achat, contrôle de cadence des coups.
-- Partagées serveur (qui décide) et client (qui affiche les prix). Testées hors Studio (tools/lune).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Pit = require(ReplicatedStorage.Shared.Config.Pit)
local Tools = require(ReplicatedStorage.Shared.Config.Tools)

local ToolRules = {}

function ToolRules.pickaxe(level: number): Tools.Pickaxe
	return Tools.Pickaxes[math.clamp(level, 1, #Tools.Pickaxes)]
end

function ToolRules.backpack(level: number): Tools.Backpack
	return Tools.Backpacks[math.clamp(level, 1, #Tools.Backpacks)]
end

-- Bonus de puissance de la Renommée : +renownPowerBonus par niveau, plafonné à renownPowerMax.
function ToolRules.renownBonus(renown: number): number
	return math.min(Tools.Rules.renownPowerMax, Tools.Rules.renownPowerBonus * math.max(0, renown))
end

-- Dégâts d'un coup dans ce Site : puissance x échelle du Site x bonus de Renommée (plafonné).
function ToolRules.damage(level: number, site: Pit.Site, renown: number): number
	return ToolRules.pickaxe(level).power * site.healthScale * (1 + ToolRules.renownBonus(renown))
end

-- Dégâts d'un coup sur CE bloc : jamais plus que PV / minHits (arrondi au-dessus), pour qu'il faille toujours au moins `minHits` coups
-- de sa couche, même avec la meilleure pioche (décision du 2026-12-21). PV entiers : ceil(PV / n) x n >= PV, donc n coups suffisent.
function ToolRules.hitDamage(level: number, site: Pit.Site, renown: number, health: number, minHits: number?): number
	local raw = ToolRules.damage(level, site, renown)
	local hits = math.max(1, minHits or 1)
	return math.min(raw, math.ceil(health / hits))
end

-- Hausse des prix de la pioche et du sac selon le nombre de Rebirths, plafonnée.
function ToolRules.priceFactor(rebirths: number): number
	return 1 + math.min(Tools.Rules.rebirthPriceMax, Tools.Rules.rebirthPriceBonus * math.max(0, rebirths))
end

-- Prix du niveau SUIVANT (nil = niveau max). Le prix suit l'échelle de pièces du Site et le nombre de Rebirths.
function ToolRules.nextPickaxePrice(level: number, site: Pit.Site, rebirths: number): number?
	local nextOne = Tools.Pickaxes[level + 1]
	if nextOne == nil then
		return nil
	end
	return math.round(nextOne.price * site.coinScale * ToolRules.priceFactor(rebirths))
end

function ToolRules.nextBackpackPrice(level: number, site: Pit.Site, rebirths: number): number?
	local nextOne = Tools.Backpacks[level + 1]
	if nextOne == nil then
		return nil
	end
	return math.round(nextOne.price * site.coinScale * ToolRules.priceFactor(rebirths))
end

function ToolRules.capacity(level: number, hasBigBackpackPass: boolean): number
	local capacity = ToolRules.backpack(level).capacity
	if hasBigBackpackPass then
		capacity = math.floor(capacity * Tools.Rules.bigBackpackPassFactor)
	end
	return capacity
end

-- Contrôle de cadence : `lastHitAt` = heure du coup précédent accepté. Rend true si ce coup arrive assez tard.
-- La tolérance absorbe la latence sans laisser un auto-clicker dépasser la vitesse de la pioche.
function ToolRules.hitAllowed(level: number, lastHitAt: number?, now: number): boolean
	if lastHitAt == nil then
		return true
	end
	local minInterval = 1 / (ToolRules.pickaxe(level).speed * Tools.Rules.hitRateTolerance)
	return now - lastHitAt >= minInterval
end

-- Niveau de pioche minimal pour une couche (affiché sur le permis de profondeur).
function ToolRules.minLevelForLayer(layerIndex: number): number
	local layer = Pit.Layers[layerIndex]
	return if layer ~= nil then layer.minPickaxe else math.huge
end

-- Geste d'un doigt dans le Gouffre (2026-12-22). `moved` : distance parcourue depuis l'appui (pixels), `elapsed` : secondes depuis l'appui,
-- `ended` : le doigt vient de se lever. Rend "drag" (caméra : jamais de coup), "hold" (creuser en continu), "tap" (un seul coup) ou "wait".
function ToolRules.touchDig(
	moved: number,
	elapsed: number,
	ended: boolean,
	dragPixels: number,
	holdSeconds: number
): string
	if moved > dragPixels then
		return "drag"
	end
	if elapsed >= holdSeconds then
		return if ended then "wait" else "hold"
	end
	return if ended then "tap" else "wait"
end

return ToolRules
