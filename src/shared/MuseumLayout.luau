--!strict

-- Position des socles de vitrine dans un musée : des ÉTAGES de 6 socles (Settings.Museum.slotsPerFloor). Le socle numéro n est sur l'étage ceil(n / 6), à la place ((n - 1) % 6) + 1 de cet étage. L'étage 1 est
-- le grand hall d'origine (ses 6 socles construits à la main) ; dès que le 7e socle est débloqué, le serveur construit l'étage 2 (sol, murs, ascenseur) au-dessus, et ainsi de suite jusqu'à 6 étages
-- (36 socles = Settings.Museum.maxSlots : 24 par les Rebirths, +6 du passe Vitrines, +6 réservés à l'abonnement). Les ajouts futurs de socles se feront en LONGUEUR (étages plus profonds), pas en hauteur.
-- Pure : sert au serveur (qui construit les étages et les socles à la demande) et à tout outil de décor. Les coordonnées sont dans le repère du sol d'origine (x vers la droite, z vers le fond, en
-- studs, échelle 1) ; `position` les multiplie par Settings.Museum.scale (musées agrandis le 2026-11-13). La hauteur d'un étage est Settings.Museum.floorHeight (déjà à l'échelle).

local Settings = require(script.Parent.Config.Settings)

local MuseumLayout = {}

-- Les 6 places d'UN étage (les mêmes sur tous les étages) : deux rangées de trois, loin de l'ascenseur (coin avant gauche) et du point d'apparition (centre avant).
local FLOOR_POSITIONS: { Vector2 } = {
	Vector2.new(-12, 4),
	Vector2.new(0, 4),
	Vector2.new(12, 4),
	Vector2.new(-12, 13),
	Vector2.new(0, 13),
	Vector2.new(12, 13),
}

assert(#FLOOR_POSITIONS == Settings.Museum.slotsPerFloor, "MuseumLayout: il faut slotsPerFloor places par étage")

MuseumLayout.slotsPerFloor = Settings.Museum.slotsPerFloor
MuseumLayout.capacity = Settings.Museum.maxSlots

assert(
	Settings.Museum.maxSlots == Settings.Museum.slotsPerFloor * Settings.Museum.maxFloors,
	"MuseumLayout: maxSlots doit valoir slotsPerFloor x maxFloors"
)

-- Étage (1, 2, 3...) du socle, nil si le numéro dépasse la capacité du musée.
function MuseumLayout.floorOf(slot: number): number?
	if slot < 1 or slot > MuseumLayout.capacity or slot ~= math.floor(slot) then
		return nil
	end
	return (slot - 1) // MuseumLayout.slotsPerFloor + 1
end

-- Nombre d'étages nécessaires pour `slots` socles débloqués (au moins 1).
function MuseumLayout.floorsFor(slots: number): number
	return math.clamp(math.ceil(slots / MuseumLayout.slotsPerFloor), 1, Settings.Museum.maxFloors)
end

-- Position (x, z) du socle sur SON étage, nil si le numéro dépasse la capacité du musée.
function MuseumLayout.position(slot: number): Vector2?
	if MuseumLayout.floorOf(slot) == nil then
		return nil
	end
	local base = FLOOR_POSITIONS[(slot - 1) % MuseumLayout.slotsPerFloor + 1]
	return base * Settings.Museum.scale
end

-- Hauteur du sol de l'étage par rapport au sol du rez-de-chaussée (0 pour l'étage 1).
function MuseumLayout.floorOffset(floor: number): number
	return (floor - 1) * Settings.Museum.floorHeight
end

return MuseumLayout
