--!nocheck
-- Équilibrage des Fouilles (2026-12-23) : rejoue la salle de combat PUIS le gardien avec les vraies valeurs (Config/Combat, Config/Digs) et une copie
-- simplifiée d'EnemyService et de BossAI. Les PV se gardent d'une salle à l'autre, comme en jeu. Pas simulés : piliers, dalles piégées, latence.
-- lune run tools/lune/sim_combat [combats=200] [bonus de combat en %=0]
-- Joueurs types : immobile (ne fait rien), débutant, moyen, bon. `see` = part des coups annoncés qu'il évite, `react` = temps de réaction (s),
-- `power` = retard moyen avant de relancer l'attaque spéciale (s ; nil = jamais).
local process = require("@lune/process")
local H = require("./harness")
local Combat = H.shared("Config/Combat")
local Digs = H.shared("Config/Digs")
local Rules = H.shared("CombatRules")

local RUNS = tonumber(process.args[1]) or 200
local BONUS = 1 + (tonumber(process.args[2]) or 0) / 100 -- futures reliques de combat : dégâts ET PV
local DT, WALK = 0.1, 16
local PROFILES = {
	{ id = "immobile", see = 0, react = 9, still = true },
	{ id = "débutant", see = 0.2, react = 0.45, power = 4 },
	{ id = "moyen", see = 0.5, react = 0.35, power = 1.5 },
	{ id = "bon", see = 0.8, react = 0.25, power = 0.3 },
}
local ROOMS = { Classic = { 80, 70 }, Egypt = { 50, 50 }, Aztec = { 50, 50 } }
local defs = {}
for _, def in Combat.Enemies do
	defs[def.id] = def
end

local function dist(a, b)
	return math.sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2)
end

local function fight(dig, profile, size, rng, tutorial)
	local half = { ROOMS[dig.id][1] / 2 - 3, ROOMS[dig.id][2] / 2 - 3 }
	local function clamp(p)
		p.x, p.z = math.clamp(p.x, -half[1], half[1]), math.clamp(p.z, -half[2], half[2])
	end
	local function go(p, x, z, step)
		local d = math.sqrt((x - p.x) ^ 2 + (z - p.z) ^ 2)
		if d > 0.01 then
			local k = math.min(1, step / d)
			p.x, p.z = p.x + (x - p.x) * k, p.z + (z - p.z) * k
			clamp(p)
		end
	end
	local function flee(p, from, step)
		local d = math.max(0.01, dist(p, from))
		go(p, p.x + (p.x - from.x) / d * 40, p.z + (p.z - from.z) / d * 40, step)
	end
	local maxHealth = Combat.Player.maxHealth * BONUS
	local players = {}
	for i = 1, size do
		players[i] =
			{ x = i * 2, z = half[2] - 4, hp = maxHealth, attackAt = 0, powerAt = 3, dodgeAt = -9, threats = {} }
	end
	local enemies, now = {}, 0
	local function spawn(id, x, z)
		if #enemies >= Combat.Scaling.maxEnemiesPerGroup then
			return false
		end
		local def = defs[id]
		local e = {
			def = def,
			x = x,
			z = z,
			hp = Rules.scaledHealth(def.health, size) * (if tutorial then Combat.TutorialHealthFactor else 1),
			state = "chase",
			stateEnd = 0,
			ready = {},
			rest = 0,
		}
		clamp(e)
		table.insert(enemies, e)
		return true
	end
	local function hurt(p, amount)
		if p.hp > 0 and now - p.dodgeAt >= Combat.Player.dodgeInvulnerability then
			p.hp -= amount
			if p.hp <= 0 then
				p.hp, p.revive, p.threats = 0, 0, {}
			end
		end
	end
	local function warnPlayer(p, from, radius, at)
		if rng() < profile.see then
			table.insert(
				p.threats,
				{ from = from, radius = radius, at = at, seen = now + profile.react * (0.7 + 0.6 * rng()) }
			)
		end
	end
	local function nearest(from)
		local best, bestD = nil, math.huge
		for _, p in players do
			if p.hp > 0 and dist(p, from) < bestD then
				best, bestD = p, dist(p, from)
			end
		end
		return best, bestD
	end
	local function hitArea(p, radius, amount)
		for i = #enemies, 1, -1 do
			local e = enemies[i]
			if dist(p, e) <= radius then
				e.hp -= amount * BONUS
				if e.hp <= 0 then
					table.remove(enemies, i)
				end
			end
		end
	end
	local function stepBoss(e, boss)
		if e.attack then
			if now >= e.stateEnd then
				local a = e.attack
				e.attack, e.rest, e.ready[a.id] = nil, now + 0.7, now + a.cooldown
				if a.id == "summon" then
					for i = 1, boss.summonCount do
						local angle = i / boss.summonCount * math.pi * 2
						spawn(boss.summonType, e.x + math.cos(angle) * 8, e.z + math.sin(angle) * 8)
					end
				else
					for _, p in players do
						if p.hp > 0 and dist(p, e.zone) <= a.radius then
							hurt(p, Rules.scaledDamage(a.damage, size))
						end
					end
				end
			end
			return
		end
		local target, d = nearest(e)
		if now < e.rest or target == nil then
			return
		end
		local options = {}
		for _, a in boss.attacks do
			if now >= (e.ready[a.id] or 0) then
				if
					(a.id == "summon" and #enemies <= 2)
					or (a.id == "sweep" and d <= a.radius + 2)
					or (a.id == "slam" and d <= 30)
				then
					table.insert(options, a)
				end
			end
		end
		if #options > 0 then
			local a = options[1 + math.floor(rng() * #options)]
			e.attack, e.stateEnd = a, now + a.telegraph
			if a.id ~= "summon" then
				local c = if a.id == "slam" then target else e
				e.zone = { x = c.x, z = c.z }
				for _, p in players do
					if p.hp > 0 and dist(p, e.zone) <= a.radius then
						warnPlayer(p, e.zone, a.radius, e.stateEnd)
					end
				end
			end
		elseif d > 4.5 then
			go(e, target.x, target.z, math.min(boss.speed * DT, d - 4.5))
		end
	end
	local function stepEnemy(e)
		local boss = Combat.Bosses[e.def.id]
		if boss then
			return stepBoss(e, boss)
		end
		if e.state == "windup" then
			if now >= e.stateEnd then
				if e.target.hp > 0 and dist(e.target, e) <= e.def.attackRange * 1.4 then
					hurt(e.target, Rules.scaledDamage(e.def.damage, size))
				end
				e.state, e.stateEnd = "recover", now + math.max(0.2, e.def.attackInterval - e.def.windup)
			end
		elseif e.state == "recover" then
			if now >= e.stateEnd then
				e.state = "chase"
			end
		else
			local target, d = nearest(e)
			if target == nil then
				return
			end
			if d <= e.def.attackRange * 0.9 then
				e.state, e.stateEnd, e.target = "windup", now + e.def.windup, target
				warnPlayer(target, e, e.def.attackRange * 1.4, e.stateEnd)
			else
				go(e, target.x, target.z, math.min(e.def.speed * DT, math.max(0, d - e.def.attackRange * 0.8)))
			end
		end
	end
	local function stepPlayer(p)
		if p.hp <= 0 then
			local helped = false
			for _, other in players do
				helped = helped or (other.hp > 0 and dist(other, p) <= Combat.Player.reviveRange)
			end
			p.revive = if helped then p.revive + DT else 0
			if p.revive >= Combat.Player.reviveSeconds then
				p.hp = maxHealth * Combat.Player.reviveHealthFraction
			end
			return
		end
		local danger = nil
		for i = #p.threats, 1, -1 do
			local t = p.threats[i]
			if now > t.at + 0.05 then
				table.remove(p.threats, i)
			elseif now >= t.seen and dist(p, t.from) <= t.radius + 0.5 and (danger == nil or t.at < danger.at) then
				danger = t
			end
		end
		if danger then
			local missing = danger.radius + 0.5 - dist(p, danger.from)
			local left = danger.at - now
			if missing > left * WALK and left <= 0.25 and now - p.dodgeAt >= Combat.Player.dodgeCooldown then
				p.dodgeAt = now
				flee(p, danger.from, Combat.Player.dodgeDistance)
			else
				flee(p, danger.from, WALK * DT)
			end
		elseif not profile.still then
			local goal, goalD, reach = nil, math.huge, 4.5
			for _, other in players do
				if other.hp <= 0 and profile.see >= 0.5 and dist(other, p) < goalD then
					goal, goalD, reach = other, dist(other, p), 5
				end
			end
			if goal == nil then
				for _, e in enemies do
					if dist(e, p) < goalD then
						goal, goalD = e, dist(e, p)
					end
				end
			end
			if goal and goalD > reach then
				go(p, goal.x, goal.z, math.min(WALK * DT, goalD - reach))
			end
		end
		if now >= p.attackAt then
			for _, e in enemies do
				if dist(p, e) <= Combat.Player.attackRange then
					p.attackAt = now + Combat.Player.attackInterval + DT / 2 -- cadence réelle mesurée en jeu : 0,83 à 0,92 s
					hitArea(p, Combat.Player.attackRange, Combat.Player.attackDamage)
					break
				end
			end
		end
		if profile.power and now >= p.powerAt then
			for _, e in enemies do
				if dist(p, e) <= Combat.Powers[1].radius - 2 then
					hitArea(p, Combat.Powers[1].radius, Combat.Powers[1].damage)
					p.powerAt = now + Combat.Powers[1].cooldown + profile.power * 2 * rng()
					break
				end
			end
		end
	end
	local queue = {}
	for _, entry in (if tutorial then dig.tutorialWaves else dig.waves)[1] do
		for _ = 1, Rules.enemyCount(entry.count, size) do
			table.insert(queue, entry.type)
		end
	end
	local room, roomTime, roomHp = "combat", 0, 0
	while now < 300 do
		now += DT
		if now > 1.5 then
			while #queue > 0 and spawn(queue[1], (rng() * 2 - 1) * half[1], (rng() * 2 - 1) * half[2] - 8) do
				table.remove(queue, 1)
			end
		end
		for _, e in table.clone(enemies) do
			stepEnemy(e)
		end
		local standing = 0
		for _, p in players do
			stepPlayer(p)
			standing += if p.hp > 0 then 1 else 0
		end
		if standing == 0 then
			return room, roomTime, now - roomTime, roomHp
		end
		if room == "combat" and #queue == 0 and #enemies == 0 and now > 2 then
			room, roomTime = "boss", now
			for _, p in players do
				roomHp += p.hp / maxHealth / size
				p.x, p.z, p.powerAt, p.threats = 0, half[2] - 4, now, {}
			end
			spawn(dig.bossId, 0, -half[2] / 2)
		elseif room == "boss" then
			local alive = false
			for _, e in enemies do
				alive = alive or e.def.boss
			end
			if not alive then
				return "win", roomTime, now - roomTime, roomHp
			end
		end
	end
	return room, roomTime, now - roomTime, roomHp
end

print(("%d combats par ligne, bonus de reliques %d %%"):format(RUNS, math.floor((BONUS - 1) * 100 + 0.5)))
for _, dig in Digs.List do
	for _, size in if dig.tutorial then { 0, 1, 2, 4 } else { 1, 2, 4 } do
		local tutorial = size == 0 -- la Faille d'entraînement, en solo
		size = math.max(1, size)
		print(("\n%s, %s"):format(dig.id, if tutorial then "tutoriel" else size .. " joueur(s)"))
		for index, profile in PROFILES do
			local state = 1234 + index
			local function rng()
				state = (state * 48271) % 2147483647
				return state / 2147483647
			end
			local wins, cleared, t1, t2, hp = 0, 0, 0, 0, 0
			for _ = 1, RUNS do
				local result, roomTime, rest, left = fight(dig, profile, size, rng, tutorial)
				if result ~= "combat" then
					cleared += 1
					t1 += roomTime
					hp += left
				end
				if result == "win" then
					wins += 1
					t2 += rest
				end
			end
			print(
				("  %-9s salle passée %3d %% (%2d s, reste %2d %% PV)   Fouille gagnée %3d %% (gardien %2d s)"):format(
					profile.id,
					cleared / RUNS * 100,
					t1 / math.max(1, cleared),
					hp / math.max(1, cleared) * 100,
					wins / RUNS * 100,
					t2 / math.max(1, wins)
				)
			)
		end
	end
end
