--!strict

-- Règles pures de la salle de coffres, partagées serveur et client (numérotation des socles et décision d'un déplacement).
-- Aucune lecture de Workspace ni de sauvegarde ici : tout arrive par argument, donc tout est testable.

local Settings = require(script.Parent.Config.Settings)

local VaultRules = {}

-- Un numéro de socle est un coffre (et non une vitrine).
function VaultRules.isVaultSlot(slot: number): boolean
	local base = Settings.Vault.vaultBase
	return slot > base and slot <= base + Settings.Vault.maxVaults
end

function VaultRules.toSlot(vaultIndex: number): number
	return Settings.Vault.vaultBase + vaultIndex
end

-- Coffres que le joueur possède (départ + achetés), plafonné au nombre de socles construits.
function VaultRules.ownedCount(extraVaults: number): number
	return math.clamp(Settings.Vault.startingVaults + extraVaults, 0, Settings.Vault.maxVaults)
end

-- Ce coffre est utilisable par ce joueur.
function VaultRules.isUsable(slot: number, extraVaults: number): boolean
	return VaultRules.isVaultSlot(slot) and slot - Settings.Vault.vaultBase <= VaultRules.ownedCount(extraVaults)
end

-- Part du revenu d'une relique selon son emplacement.
function VaultRules.incomeFactor(slot: number): number
	return if VaultRules.isVaultSlot(slot) then Settings.Vault.incomeRate else 1
end

export type MoveContext = {
	now: number, -- os.clock() du serveur
	lastMoveAt: number, -- dernier déplacement réussi du joueur (-math.huge si jamais)
	stealRisk: boolean?, -- on peut voler en ce moment (Nuit des Voleurs ou sa minute d'alerte) : le délai entre deux déplacements s'applique
	relicLocked: boolean, -- la relique est visée ou portée par un voleur
	beingRobbed: boolean, -- un vol est en cours contre ce joueur
	distance: number, -- joueur - socle de départ (NaN si inconnue)
	destinationFree: boolean,
	destinationUsable: boolean,
}

-- Clé de refus, ou nil si le déplacement est permis. Écrit en positif : une valeur inconnue (NaN) refuse.
function VaultRules.checkMove(ctx: MoveContext): string?
	if ctx.relicLocked or ctx.beingRobbed then
		return "err.vault.underAttack"
	end
	-- Délai seulement quand on peut voler (retour du propriétaire, 2026-12-22 : attendre 20 s entre chaque relique pour ranger son coffre
	-- était pénible). Il sert à empêcher d'esquiver un vol ; hors de la Nuit, personne ne peut voler. nil = on applique le délai (prudence).
	if ctx.stealRisk ~= false and not (ctx.now - ctx.lastMoveAt >= Settings.Vault.moveCooldown) then
		return "err.vault.cooldown"
	end
	if not (ctx.distance <= Settings.Vault.moveRange) then
		return "err.vault.tooFar"
	end
	if not ctx.destinationUsable or not ctx.destinationFree then
		return "err.vault.full"
	end
	return nil
end

return VaultRules
