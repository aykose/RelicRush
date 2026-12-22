--!strict
-- Façade des musées qui GRANDIT avec les étages (2026-12-22, « le musée démarre avec 1 étage ; les murs et le toit montent avec les étages »).
-- La façade de la place est construite pour DEUX niveaux (bandeau de murs 19,6 -> 42,5, corniche et fronton au-dessus). Chaque pièce est rangée
-- d'après sa hauteur d'ORIGINE dans le repère du sol :
--   "crown" (bas >= crownFrom)            : corniche, chapiteaux, fronton, enseigne -> décalés de `delta` (posés sur les murs du dernier étage) ;
--   "upper" (upperFrom <= bas < crownFrom) : bandeau du 2e niveau -> caché tant que le musée n'a qu'un étage ;
--   "shaft" (bas < upperFrom, haut proche de crownFrom) : fûts des colonnes -> allongés (ou raccourcis) de `delta` par le haut ;
--   "keep"                                 : le reste (socles des colonnes, bagues) ne bouge pas.
-- La salle des coffres (derrière le mur du fond) ne monte jamais au-dessus de son dessin d'origine (delta plafonné à 0).
-- Module pur (testé sous Lune) ; MuseumService l'applique aux pièces.

local Settings = require(script.Parent.Config.Settings)

local FacadeRules = {}

export type Kind = "crown" | "upper" | "shaft" | "keep"

-- Haut des murs du dernier étage, dans le repère du sol.
function FacadeRules.wallTop(floors: number): number
	local f = Settings.Museum.facade
	return f.groundTop + (math.max(floors, 1) - 1) * Settings.Museum.floorHeight
end

-- Décalage vertical de la couronne pour `floors` étages (0 = dessin d'origine, 2 niveaux).
function FacadeRules.delta(floors: number): number
	local f = Settings.Museum.facade
	if floors == f.designFloors then
		return 0
	end
	return FacadeRules.wallTop(floors) - f.designTop
end

function FacadeRules.classify(bottom: number, top: number): Kind
	local f = Settings.Museum.facade
	if bottom >= f.crownFrom then
		return "crown"
	elseif bottom >= f.upperFrom then
		return "upper"
	elseif top >= f.crownFrom - f.shaftSlack then
		return "shaft"
	end
	return "keep"
end

-- Ce qu'il faut faire d'une pièce : (kind, décalage ou allongement, visible). `behindBack` = pièce de la salle des coffres.
function FacadeRules.plan(bottom: number, top: number, floors: number, behindBack: boolean): (Kind, number, boolean)
	local kind = FacadeRules.classify(bottom, top)
	local delta = FacadeRules.delta(floors)
	if behindBack then
		delta = math.min(delta, 0)
	end
	if kind == "upper" then
		return kind, 0, floors >= Settings.Museum.facade.designFloors
	elseif kind == "keep" then
		return kind, 0, true
	end
	return kind, delta, true
end

return FacadeRules
