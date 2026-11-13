--!strict

-- Position des socles de vitrine dans un musée (repère local du sol : x vers la droite, z vers le fond, en studs). Pure : sert
-- au serveur (qui construit les socles à la demande, +2 par Rebirth) et à tout outil de décor. Les 6 premiers emplacements sont
-- ceux construits à la main ; les suivants occupent les côtés et le devant, hors du point d'apparition (x de -4 à 4, z de -16 à -8).
-- Le sol d'origine (46 x 38 à l'échelle 1) tenait 20 vitrines. Les 10 suivantes (21 à 30) sont sur DEUX RANGÉES AJOUTÉES au fond (z = 21 et 29) : les musées ont été allongés de 16 studs vers
-- le fond par tools/studio/extend_player_museums.luau (la salle de coffres a suivi). L'allée centrale reste libre jusqu'à la salle de coffres. Total 30 = Settings.Museum.maxSlots.
-- Les coordonnées ci-dessous sont celles de l'échelle 1 ; `position` les multiplie par Settings.Museum.scale (musées agrandis le 2026-11-13).

local Settings = require(script.Parent.Config.Settings)

local MuseumLayout = {}

local POSITIONS: { Vector2 } = {
	Vector2.new(-12, 4),
	Vector2.new(0, 4),
	Vector2.new(12, 4),
	Vector2.new(-12, 13),
	Vector2.new(0, 13),
	Vector2.new(12, 13),
	Vector2.new(20, 13),
	Vector2.new(-20, 13),
	Vector2.new(20, 4),
	Vector2.new(-20, 4),
	Vector2.new(-20, -4),
	Vector2.new(-12, -4),
	Vector2.new(-4, -4),
	Vector2.new(4, -4),
	Vector2.new(12, -4),
	Vector2.new(20, -4),
	Vector2.new(-20, -13),
	Vector2.new(-12, -13),
	Vector2.new(12, -13),
	Vector2.new(20, -13),
	-- Rangée ajoutée z = 21 (6 places), puis rangée z = 29 (4 places, le centre reste libre pour aller à la salle de coffres).
	Vector2.new(-20, 21),
	Vector2.new(-12, 21),
	Vector2.new(-4, 21),
	Vector2.new(4, 21),
	Vector2.new(12, 21),
	Vector2.new(20, 21),
	Vector2.new(-20, 29),
	Vector2.new(-12, 29),
	Vector2.new(12, 29),
	Vector2.new(20, 29),
}

assert(#POSITIONS == 30, "MuseumLayout: il faut 30 positions (Settings.Museum.maxSlots)")

MuseumLayout.capacity = #POSITIONS

-- Position (x, z) de la vitrine, nil si elle dépasse la capacité du musée.
function MuseumLayout.position(slot: number): Vector2?
	local base = POSITIONS[slot]
	return if base ~= nil then base * Settings.Museum.scale else nil
end

return MuseumLayout
