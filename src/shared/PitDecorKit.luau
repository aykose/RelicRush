--!strict

-- Les kits de décor 3D déjà faits dans Blender pour les Fouilles, réutilisés par le Gouffre (Config/Pit, champs `decor` et `door`) : un nom
-- de kit + un nom de pièce -> le maillage, sa taille réelle et la texture du kit. Partagé par le client (décor du bord) et le serveur (porte).

local ClassicDecor = require(script.Parent.Config.ClassicDecor)
local ExpeditionDecor = require(script.Parent.Config.ExpeditionDecor)
local StyleC = require(script.Parent.Config.StyleC)

export type Resolved = { mesh: string, size: Vector3, texture: string }

local PitDecorKit = {}

local KITS: { [string]: { Pieces: { [string]: { mesh: string, size: Vector3 } }, texture: string } } = {
	Classic = ClassicDecor :: any,
	Egypt = ExpeditionDecor :: any,
}

function PitDecorKit.resolve(kit: string, piece: string): Resolved?
	-- Aztèque : pièces nées en style C (`z_...`). On pose leur maillage principal, StyleCView ajoute l'or et les lumières par-dessus.
	if kit == "Aztec" then
		local def = StyleC.Pieces["z_" .. piece]
		local body = def and def.meshes[1]
		return if def ~= nil and body ~= nil then { mesh = body.mesh, size = body.size, texture = def.texture } else nil
	end
	local set = KITS[kit]
	local found = set and set.Pieces[piece]
	if set == nil or found == nil then
		return nil
	end
	return { mesh = found.mesh, size = found.size, texture = set.texture }
end

return PitDecorKit
