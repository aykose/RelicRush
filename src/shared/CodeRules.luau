--!strict

-- Codes cadeaux (2026-12-22, demande du propriétaire : codes en nombre LIMITÉ, offerts sur le Discord ou en jeu concours). Règles PURES.
-- La liste des codes n'est JAMAIS ici (ce module est lu par les clients) : elle vit dans la configuration Roblox « promoCodes »
-- (ConfigService, serveur seulement), modifiable sans republier le jeu. Mode d'emploi : docs/CODES.md.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CrateRules = require(ReplicatedStorage.Shared.CrateRules)
local DailyReward = require(ReplicatedStorage.Shared.Config.DailyReward)
local RelicInfo = require(ReplicatedStorage.Shared.RelicInfo)

export type Entry = {
	max: number, -- nombre total d'utilisations, tous serveurs confondus
	endsAt: number?, -- heure UTC (secondes) après laquelle le code est fini ; nil = pas de date de fin
	parts: { DailyReward.Part }, -- versés par DailyService.grantParts
	relic: string?, -- relique offerte (vitrine libre, sinon Réserve)
	mutation: string?,
}

local CodeRules = {}

CodeRules.maxLength = 24
CodeRules.minLength = 4
CodeRules.maxFragments = 5000 -- garde-fou contre une faute de frappe dans la configuration
CodeRules.maxCrates = 20
CodeRules.maxMinutes = 240
CodeRules.maxUsed = 500 -- codes mémorisés par joueur

-- Code tel que comparé : majuscules, sans espace. nil si la forme est impossible.
function CodeRules.normalize(raw: any): string?
	if type(raw) ~= "string" or #raw > 100 then
		return nil
	end
	local code = string.upper((string.gsub(raw, "%s", "")))
	if #code < CodeRules.minLength or #code > CodeRules.maxLength or string.match(code, "^[A-Z0-9_%-]+$") == nil then
		return nil
	end
	return code
end

local function count(value: any, limit: number): number?
	if type(value) ~= "number" or value ~= math.floor(value) or value < 1 or value > limit then
		return nil
	end
	return value
end

-- « 2026-12-31 » -> fin de cette journée (UTC). nil si la date est mal écrite.
function CodeRules.endOfDay(text: any): number?
	if type(text) ~= "string" then
		return nil
	end
	local y, m, d = string.match(text, "^(%d%d%d%d)%-(%d%d)%-(%d%d)$")
	local year, month, day = tonumber(y), tonumber(m), tonumber(d)
	if year == nil or month == nil or day == nil or month < 1 or month > 12 or day < 1 or day > 31 then
		return nil
	end
	return os.time({ year = year, month = month, day = day, hour = 23, min = 59, sec = 59 })
end

-- Une ligne de la configuration -> entrée propre, ou (nil, raison). Une ligne fausse est REFUSÉE en entier, jamais versée à moitié.
function CodeRules.parseEntry(raw: any): (Entry?, string?)
	if type(raw) ~= "table" then
		return nil, "pas un objet"
	end
	local known = {
		max = true,
		ends = true,
		fragments = true,
		minutes = true,
		crates = true,
		crate = true,
		relic = true,
		mutation = true,
	}
	for key in raw do
		if known[key] ~= true then
			return nil, "champ inconnu : " .. tostring(key)
		end
	end
	local max = count(raw.max, 1_000_000)
	if max == nil then
		return nil, "max manquant ou faux"
	end
	local entry: Entry = { max = max, parts = {} }
	if raw.ends ~= nil then
		entry.endsAt = CodeRules.endOfDay(raw.ends)
		if entry.endsAt == nil then
			return nil, "ends doit s'écrire AAAA-MM-JJ"
		end
	end
	if raw.fragments ~= nil and raw.minutes ~= nil then
		return nil, "fragments OU minutes, pas les deux" -- grantParts n'accepte qu'un élément refusable
	end
	if raw.fragments ~= nil then
		local amount = count(raw.fragments, CodeRules.maxFragments)
		if amount == nil then
			return nil, "fragments faux"
		end
		table.insert(entry.parts, { kind = "fragments", count = amount })
	end
	if raw.minutes ~= nil then
		local amount = count(raw.minutes, CodeRules.maxMinutes)
		if amount == nil then
			return nil, "minutes faux"
		end
		table.insert(entry.parts, { kind = "coins", minutes = amount })
	end
	if raw.crates ~= nil then
		local amount = count(raw.crates, CodeRules.maxCrates)
		local crateId = if raw.crate == nil then "basic" else raw.crate
		if amount == nil or type(crateId) ~= "string" or CrateRules.getCrate(crateId) == nil then
			return nil, "crates ou crate faux"
		end
		table.insert(entry.parts, { kind = "crate", crateId = crateId, count = amount })
	elseif raw.crate ~= nil then
		return nil, "crate sans crates"
	end
	if raw.relic ~= nil then
		if type(raw.relic) ~= "string" or RelicInfo.getItem(raw.relic) == nil then
			return nil, "relique inconnue"
		end
		entry.relic = raw.relic
	end
	if raw.mutation ~= nil then
		if entry.relic == nil or type(raw.mutation) ~= "string" or RelicInfo.getMutation(raw.mutation) == nil then
			return nil, "mutation inconnue ou sans relique"
		end
		entry.mutation = raw.mutation
	end
	if #entry.parts == 0 and entry.relic == nil then
		return nil, "aucune récompense"
	end
	return entry, nil
end

-- Toute la configuration -> codes valides, et la liste des lignes refusées (pour les logs du serveur).
function CodeRules.parse(raw: any): ({ [string]: Entry }, { string })
	local codes: { [string]: Entry } = {}
	local problems: { string } = {}
	if type(raw) ~= "table" then
		return codes, problems
	end
	for name, value in raw do
		local code = CodeRules.normalize(name)
		local entry, reason = CodeRules.parseEntry(value)
		if code == nil then
			table.insert(problems, tostring(name) .. " : nom impossible")
		elseif entry == nil then
			table.insert(problems, code .. " : " .. tostring(reason))
		else
			codes[code] = entry
		end
	end
	return codes, problems
end

-- Refus connu AVANT de toucher au compteur global (clé de texte), nil si on peut essayer.
function CodeRules.refusal(entry: Entry?, used: boolean, now: number): string?
	if entry == nil then
		return "err.code.unknown"
	elseif used then
		return "err.code.used"
	elseif entry.endsAt ~= nil and now > entry.endsAt then
		return "err.code.expired"
	end
	return nil
end

-- Nouveau compte global après une utilisation, nil s'il n'en reste plus.
function CodeRules.reserve(current: any, max: number): number?
	local taken = if type(current) == "number" and current == current then math.max(0, current) else 0
	return if taken < max then taken + 1 else nil
end

-- Codes déjà utilisés d'une sauvegarde quelconque.
function CodeRules.sanitizeUsed(raw: any): { [string]: boolean }
	local used: { [string]: boolean } = {}
	local total = 0
	if type(raw) == "table" then
		for name, value in raw do
			if value == true and CodeRules.normalize(name) == name and total < CodeRules.maxUsed then
				used[name] = true
				total += 1
			end
		end
	end
	return used
end

return CodeRules
