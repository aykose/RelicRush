--!strict
-- RÉSERVE du musée (retours du propriétaire, 2026-12-22) : un stockage ILLIMITÉ de reliques hors vitrine.
-- - Elle ne rapporte rien et ne se vole jamais (elle n'est pas dans data.relics, seule liste que le vol et le revenu lisent).
-- - Elle compte pour le Codex (DataService le recalcule), pas pour les reliques exigées par le Rebirth.
-- - Deux sortes d'entrées : « en attente » (arrivées seules, musée plein : caisse, Atelier, échange) que le serveur pose dès
--   qu'une vitrine se libère, et « rangées » (`kept`, le joueur les a rangées lui-même) qui n'en sortent que s'il le demande.
-- Fonctions PURES sur les tables de la sauvegarde : une seule écriture par action, sans yield, jamais de relique perdue ni dupliquée.
-- Le service (ReserveService) vérifie avant : joueur, musée, vitrine utilisable, relique non verrouillée par un vol.

local ReserveRules = {}

export type Entry = { id: string?, item: string, mutation: string?, paid: boolean?, kept: boolean? }
export type Record = { item: string, mutation: string?, slot: number?, paid: boolean? }

-- Donne un identifiant aux entrées qui n'en ont pas (anciennes sauvegardes, entrées ajoutées par d'autres modules) :
-- le client désigne une entrée par son identifiant, jamais par sa position (qui bouge).
function ReserveRules.ensureIds(list: { Entry }, makeId: () -> string): number
	local added = 0
	for _, entry in list do
		if type(entry.id) ~= "string" or entry.id == "" then
			entry.id = makeId()
			added += 1
		end
	end
	return added
end

function ReserveRules.indexOf(list: { Entry }, id: string): number?
	for index, entry in list do
		if entry.id == id then
			return index
		end
	end
	return nil
end

-- Reliques en double (retour du 2026-12-27) : item de la Réserve aussi exposé au musée (`displayed`), ou présent deux fois dans la Réserve.
-- La mutation ne compte pas : une version dorée d'une relique qu'on a déjà reste un double.
function ReserveRules.duplicates(list: { Entry }, displayed: { string }): { [string]: boolean }
	local counts: { [string]: number } = {}
	for _, itemId in displayed do
		counts[itemId] = 1
	end
	local result: { [string]: boolean } = {}
	for _, entry in list do
		counts[entry.item] = (counts[entry.item] or 0) + 1
		if counts[entry.item] >= 2 then
			result[entry.item] = true
		end
	end
	return result
end

-- Retire et rend l'entrée, nil si elle n'existe pas.
function ReserveRules.take(list: { Entry }, id: string): Entry?
	local index = ReserveRules.indexOf(list, id)
	if index == nil then
		return nil
	end
	return table.remove(list, index)
end

-- Range une relique du musée dans la Réserve (rangée : elle n'en ressortira que sur demande). Refuse si elle n'existe pas ou si
-- la Réserve a atteint son plafond technique. Rend la nouvelle entrée.
function ReserveRules.store(
	relics: { [string]: Record },
	list: { Entry },
	relicId: string,
	maxEntries: number,
	makeId: () -> string
): Entry?
	local record = relics[relicId]
	if record == nil or #list >= maxEntries then
		return nil
	end
	relics[relicId] = nil
	local entry: Entry =
		{ id = makeId(), item = record.item, mutation = record.mutation, paid = record.paid, kept = true }
	table.insert(list, entry)
	return entry
end

-- Expose une entrée de la Réserve sur la vitrine `slot` (déjà vérifiée utilisable par le service). Si une relique y est posée
-- (`occupantId`), elle prend la place de l'entrée dans la Réserve (ÉCHANGE, toujours possible : la Réserve garde la même taille).
-- `newRelicId` : identifiant de la relique créée dans le musée. Rend (true) ou (false, clé d'erreur).
function ReserveRules.expose(
	relics: { [string]: Record },
	list: { Entry },
	entryId: string,
	slot: number,
	newRelicId: string,
	makeId: () -> string
): (boolean, string?)
	local index = ReserveRules.indexOf(list, entryId)
	if index == nil or relics[newRelicId] ~= nil then
		return false, "err.tryAgain"
	end
	local occupantId: string? = nil
	for id, record in relics do
		if record.slot == slot then
			occupantId = id
			break
		end
	end
	local entry = list[index]
	if occupantId ~= nil then
		local occupant = relics[occupantId]
		relics[occupantId] = nil
		-- La relique remplacée prend la place exacte de l'entrée : l'ordre de la Réserve ne saute pas.
		list[index] =
			{ id = makeId(), item = occupant.item, mutation = occupant.mutation, paid = occupant.paid, kept = true }
	else
		table.remove(list, index)
	end
	relics[newRelicId] = { item = entry.item, mutation = entry.mutation, slot = slot, paid = entry.paid }
	return true, nil
end

-- Entrées que le serveur pose tout seul dès qu'une vitrine se libère (pas celles que le joueur a rangées).
function ReserveRules.isPending(entry: Entry): boolean
	return entry.kept ~= true
end

-- Attribut lu par le client : « id|item|mutation|k » séparés par « ; » (k = 1 si rangée), `limit` entrées au plus.
function ReserveRules.encode(list: { Entry }, limit: number): string
	local parts: { string } = {}
	for index, entry in list do
		if index > limit then
			break
		end
		table.insert(
			parts,
			(entry.id or "")
				.. "|"
				.. entry.item
				.. "|"
				.. (entry.mutation or "")
				.. "|"
				.. (if entry.kept then "1" else "")
		)
	end
	return table.concat(parts, ";")
end

-- Lecture côté client. Une entrée illisible est ignorée (jamais d'erreur d'affichage).
function ReserveRules.decode(raw: any): { Entry }
	local list: { Entry } = {}
	if type(raw) ~= "string" or raw == "" then
		return list
	end
	for part in string.gmatch(raw, "[^;]+") do
		local id, item, mutation, kept = string.match(part, "^([^|]*)|([^|]+)|([^|]*)|?([^|]*)$")
		if id ~= nil and id ~= "" and item ~= nil then
			table.insert(list, {
				id = id,
				item = item,
				mutation = if mutation ~= nil and mutation ~= "" then mutation else nil,
				kept = kept == "1",
			})
		end
	end
	return list
end

return ReserveRules
