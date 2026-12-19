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

-- Dégâts d'un coup dans ce Site : puissance x échelle du Site x bonus de Renommée.
function ToolRules.damage(level: number, site: Pit.Site, renown: number): number
	local bonus = 1 + Tools.Rules.renownPowerBonus * math.max(0, renown)
	return ToolRules.pickaxe(level).power * site.healthScale * bonus
end

-- Prix du niveau SUIVANT (nil = niveau max). Le prix suit l'échelle de pièces du Site.
function ToolRules.nextPickaxePrice(level: number, site: Pit.Site): number?
	local nextOne = Tools.Pickaxes[level + 1]
	if nextOne == nil then
		return nil
	end
	return nextOne.price * site.coinScale
end

function ToolRules.nextBackpackPrice(level: number, site: Pit.Site): number?
	local nextOne = Tools.Backpacks[level + 1]
	if nextOne == nil then
		return nil
	end
	return nextOne.price * site.coinScale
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

return ToolRules
