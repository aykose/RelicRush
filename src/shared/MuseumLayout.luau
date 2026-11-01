--!strict

-- Position des socles de vitrine dans un musée (repère local du sol : x vers la droite, z vers le fond, en studs). Pure : sert
-- au serveur (qui construit les socles à la demande, +2 par Rebirth) et à tout outil de décor. Les 6 premiers emplacements sont
-- ceux construits à la main ; les suivants occupent les côtés et le devant, hors du point d'apparition (x de -4 à 4, z de -16 à -8).
-- Le sol (46 x 38) tient 20 vitrines : agrandir les musées avant le Rebirth 8 (voir docs/DECISIONS.md).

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
}

MuseumLayout.capacity = #POSITIONS

-- Position (x, z) de la vitrine, nil si elle dépasse la capacité du musée.
function MuseumLayout.position(slot: number): Vector2?
	return POSITIONS[slot]
end

return MuseumLayout
