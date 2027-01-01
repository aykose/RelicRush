--!strict

-- Règles PURES des Clubs (guildes légères ; choix du propriétaire du 2027-01-01) et des bonus de compagnie dans le Gouffre. Aucun service.
-- Le nom et le tag sont des textes de joueur : le serveur les fait AUSSI passer par TextService avant de les afficher (ClubService).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local Social2 = require(ReplicatedStorage.Shared.Config.Social2)

export type Member = { joined: number, blocks: number } -- blocks : cassés cette semaine pour ce Club

-- Un Club, tel qu'il est sauvegardé. Les clés de `members` et `by` sont des UserId en TEXTE (JSON).
export type Club = {
	id: string,
	name: string,
	tag: string,
	owner: number,
	open: boolean, -- true : tout le monde peut entrer ; false : sur invitation
	week: number,
	blocks: number,
	members: { [string]: Member },
	last: { week: number, blocks: number, by: { [string]: number } }?, -- semaine d'avant : ses coffres se prennent encore
}

-- Dans la sauvegarde du joueur. `claims` : dernier palier pris, par numéro de semaine (en texte), TOUS Clubs confondus.
export type PlayerState = { id: string?, claims: { [string]: number } }

export type Claim = { week: number, tier: number }

local ClubRules = {}

-- Lettres latines (accents compris) et cyrilliques, chiffres : la moitié des joueurs de la pub sont russes ou brésiliens.
local function isLetterOrDigit(code: number): boolean
	return (code >= 48 and code <= 57)
		or (code >= 65 and code <= 90)
		or (code >= 97 and code <= 122)
		or (code >= 0xC0 and code <= 0x17F and code ~= 0xD7 and code ~= 0xF7)
		or (code >= 0x400 and code <= 0x45F)
end

-- Nom : lettres, chiffres, apostrophes, tirets et espaces simples, longueur bornée (en caractères). Rend la clé du refus ou nil.
function ClubRules.validateName(name: any): string?
	if type(name) ~= "string" then
		return "err.club.name"
	end
	local length = if #name <= Social2.Clubs.nameMax * 4 then utf8.len(name) else math.huge
	if length == nil then
		return "err.club.name" -- texte abîmé
	elseif length < Social2.Clubs.nameMin or length > Social2.Clubs.nameMax then
		return "err.club.nameLength"
	end
	for _, code in utf8.codes(name) do
		local joins = code == 32 or code == 39 or code == 0x2019 or code == 45 -- « Pharaons d'Or »
		if not joins and not isLetterOrDigit(code) then
			return "err.club.name"
		end
	end
	if string.match(name, "^ ") or string.match(name, " $") or string.find(name, "  ", 1, true) then
		return "err.club.name"
	end
	return nil
end

-- Tag : exactement tagLength lettres ou chiffres, mis en majuscules.
function ClubRules.normalizeTag(tag: any): string?
	if type(tag) ~= "string" or #tag > Social2.Clubs.tagLength * 4 or utf8.len(tag) ~= Social2.Clubs.tagLength then
		return nil
	end
	for _, code in utf8.codes(tag) do
		if not isLetterOrDigit(code) then
			return nil
		end
	end
	return Locale.upper(tag)
end

function ClubRules.canJoin(memberCount: number): boolean
	return memberCount < Social2.Clubs.maxMembers
end

-- Semaine (UTC, commence le lundi) pour l'objectif hebdomadaire. Le 1er janvier 1970 était un jeudi : décalage de 3 jours.
function ClubRules.weekNumber(now: number): number
	return math.floor((now / 86400 + 3) / 7)
end

function ClubRules.weekEnd(week: number): number
	return ((week + 1) * 7 - 3) * 86400
end

function ClubRules.count(club: Club): number
	local total = 0
	for _ in club.members do
		total += 1
	end
	return total
end

function ClubRules.newClub(id: string, name: string, tag: string, open: boolean, userId: number, now: number): Club
	return {
		id = id,
		name = name,
		tag = tag,
		owner = userId,
		open = open,
		week = ClubRules.weekNumber(now),
		blocks = 0,
		members = { [tostring(userId)] = { joined = now, blocks = 0 } },
	}
end

-- Nouvelle semaine : les compteurs repartent à zéro, la semaine d'avant est gardée pour ses coffres. À appeler avant toute écriture.
function ClubRules.roll(club: Club, week: number)
	if week <= club.week then
		return
	end
	if week == club.week + 1 then
		local by: { [string]: number } = {}
		for userId, member in club.members do
			if member.blocks > 0 then
				by[userId] = member.blocks
			end
		end
		club.last = { week = club.week, blocks = club.blocks, by = by }
	else
		club.last = nil
	end
	club.week, club.blocks = week, 0
	for _, member in club.members do
		member.blocks = 0
	end
end

-- Rend la clé du refus, ou nil si le joueur est membre à la fin.
function ClubRules.addMember(club: Club, userId: number, invited: boolean, now: number): string?
	local key = tostring(userId)
	if club.members[key] ~= nil then
		return nil
	elseif next(club.members) == nil then
		return "err.club.gone" -- le dernier membre vient de partir : il va être effacé
	elseif not club.open and not invited then
		return "err.club.closed"
	elseif not ClubRules.canJoin(ClubRules.count(club)) then
		return "err.club.full"
	end
	club.members[key] = { joined = now, blocks = 0 }
	return nil
end

-- Le chef s'en va : le plus ancien membre prend sa place. Un Club sans membre est à effacer.
function ClubRules.removeMember(club: Club, userId: number)
	club.members[tostring(userId)] = nil
	if club.owner ~= userId then
		return
	end
	local heir: string? = nil
	for key, member in club.members do
		local best = if heir ~= nil then club.members[heir] else nil
		if best == nil or member.joined < best.joined or (member.joined == best.joined and key < heir :: string) then
			heir = key
		end
	end
	club.owner = if heir ~= nil then tonumber(heir) :: number else 0
end

-- Blocs cassés par des membres. Ceux d'un joueur parti entre-temps ne comptent plus.
function ClubRules.addBlocks(club: Club, amounts: { [string]: number })
	for key, amount in amounts do
		local member = club.members[key]
		if member ~= nil then
			member.blocks += amount
			club.blocks += amount
		end
	end
end

-- Nombre de paliers atteints par le Club.
function ClubRules.tiersReached(blocks: number): number
	local reached = 0
	for index, tier in Social2.Clubs.Tiers do
		if blocks >= tier.blocks then
			reached = index
		end
	end
	return reached
end

-- Coffres que ce joueur peut prendre : cette semaine et celle d'avant. Il doit avoir creusé un peu pour CE Club, et un palier ne se prend
-- qu'une fois par semaine, même en changeant de Club.
function ClubRules.claimable(club: Club, userId: number, claims: { [string]: number }, week: number): { Claim }
	local key = tostring(userId)
	local result: { Claim } = {}
	local function check(ofWeek: number, blocks: number, own: number)
		if own >= Social2.Clubs.minOwnBlocks then
			for tier = (claims[tostring(ofWeek)] or 0) + 1, ClubRules.tiersReached(blocks) do
				table.insert(result, { week = ofWeek, tier = tier })
			end
		end
	end
	local last = club.last
	if last ~= nil and last.week == week - 1 then
		check(last.week, last.blocks, last.by[key] or 0)
	end
	local member = club.members[key]
	if member ~= nil and (club.week == week or club.week == week - 1) then
		check(club.week, club.blocks, member.blocks)
	end
	return result
end

function ClubRules.newState(): PlayerState
	return { claims = {} }
end

function ClubRules.sanitize(raw: any, week: number): PlayerState
	local clean = ClubRules.newState()
	if type(raw) ~= "table" then
		return clean
	end
	if type(raw.id) == "string" and #raw.id > 0 and #raw.id <= 40 then
		clean.id = raw.id
	end
	if type(raw.claims) == "table" then
		for _, ofWeek in { week - 1, week } do -- les semaines plus vieilles ne servent plus
			local tier = raw.claims[tostring(ofWeek)]
			if type(tier) == "number" and tier == tier then
				clean.claims[tostring(ofWeek)] = math.clamp(math.floor(tier), 0, #Social2.Clubs.Tiers)
			end
		end
	end
	return clean
end

-- Multiplicateur de chance de Gangue dû à la compagnie (s'ajoute aux potions et événements côté serveur).
function ClubRules.companyLuck(clubmateInPit: boolean, friendNearby: boolean): number
	local bonus = 0
	if clubmateInPit then
		bonus += Social2.Clubs.nearbyLuckBonus
	end
	if friendNearby then
		bonus += Social2.Clubs.friendNearbyLuckBonus
	end
	return 1 + bonus
end

return ClubRules
