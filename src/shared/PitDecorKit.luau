--!strict

-- Les kits de décor 3D déjà faits dans Blender pour les Fouilles, réutilisés par le Gouffre (Config/Pit, champs `decor` et `door`) : un nom
-- de kit + un nom de pièce -> le maillage, sa taille réelle et la texture du kit. Partagé par le client (décor du bord) et le serveur (porte).

local ClassicDecor = require(script.Parent.Config.ClassicDecor)
local ExpeditionDecor = require(script.Parent.Config.ExpeditionDecor)

export type Resolved = { mesh: string, size: Vector3, texture: string }

local PitDecorKit = {}

local KITS: { [string]: { Pieces: { [string]: { mesh: string, size: Vector3 } }, texture: string } } = {
	Classic = ClassicDecor :: any,
	Egypt = ExpeditionDecor :: any,
}

function PitDecorKit.resolve(kit: string, piece: string): Resolved?
	local set = KITS[kit]
	local found = set and set.Pieces[piece]
	if set == nil or found == nil then
		return nil
	end
	return { mesh = found.mesh, size = found.size, texture = set.texture }
end

return PitDecorKit
