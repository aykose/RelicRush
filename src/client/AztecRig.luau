--!strict

-- Monstres du Temple du Serpent, ARTICULÉS (2027-01-01) : chaque membre est une pièce de Config/StyleC, placée à chaque image.
-- Jaguars : hanches, genoux (les pieds suivent de vrais pas), coudes, tête, queue. Serpent : des anneaux qui se suivent, un cou en courbe, une mâchoire, une crête.
-- Tout passe par des ressorts : chaque membre part un peu après le précédent, rien ne bouge d'un bloc. Purement visuel : EnemyView donne l'état, ce module rend des positions.

local V3, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local sin, cos, pi = math.sin, math.cos, math.pi

export type State = {
	feet: CFrame, -- pieds du monstre, bascule des coups comprise
	ground: CFrame, -- au sol, sans bascule
	speed: number,
	walk: number, -- 0..1
	swing: number, -- 1 = annonce du coup, -1 = coup porté
	dead: number, -- 0..1
	rise: number, -- studs sous le sol pendant l'apparition (négatif)
}
type Spring = { x: number, v: number }
export type Rig = { step: (State, number) -> { CFrame }, names: { string } }

local AztecRig = {}

-- Ressort amorti (pas à pas court : stable même à 15 images par seconde).
local function pull(s: Spring, goal: number, freq: number, damping: number, dt: number): number
	local n = math.max(1, math.ceil(dt * 90))
	local h = dt / n
	for _ = 1, n do
		s.v += (freq * freq * (goal - s.x) - 2 * damping * freq * s.v) * h
		s.x += s.v * h
	end
	return s.x
end
local function spring(x: number?): Spring
	return { x = x or 0, v = 0 }
end
local function yawOf(cf: CFrame): number
	local look = cf.LookVector
	return math.atan2(-look.X, -look.Z)
end
local function wrap(a: number): number
	return (a + pi) % (2 * pi) - pi
end

-- Jambe en deux morceaux : le pied va à `foot` (repère des hanches), le genou se plie vers l'avant.
local function leg(hip: CFrame, foot: Vector3, thigh: number, shin: number): (CFrame, CFrame)
	local reach = math.clamp(foot.Magnitude, 0.3 * (thigh + shin), 0.995 * (thigh + shin))
	local bend = math.acos(math.clamp((reach * reach - thigh * thigh - shin * shin) / (2 * thigh * shin), -1, 1))
	local open = math.atan2(-foot.Z, -foot.Y) + math.atan2(shin * sin(bend), thigh + shin * cos(bend))
	local upper = hip * ANG(open, 0, 0)
	return upper, upper * CF(0, -thigh, 0) * ANG(-bend, 0, 0)
end

local JAGUARS = {
	jaguarWarrior = { prefix = "zj", size = 1, width = 1, beat = 1 },
	jaguarGuard = { prefix = "zk", size = 1.28, width = 1.13, beat = 0.8 },
}

local function jaguar(kind: { prefix: string, size: number, width: number, beat: number }, seed: number): Rig
	local S, W, P = kind.size, kind.width, kind.prefix
	local names = {}
	for _, n in
		{
			"torse",
			"tete",
			"cuisse",
			"tibia",
			"cuisse",
			"tibia",
			"bras",
			"lame",
			"bras",
			"bouclier2",
			"queue",
			"queue",
			"queue",
			"queue",
		}
	do
		table.insert(names, P .. "_" .. n)
	end
	local arm, trunk, head, turn, sway = spring(), spring(), spring(), spring(), spring()
	local phase, clock, lastYaw = seed * 2, seed * 3, nil :: number?
	local function step(s: State, dt: number): { CFrame }
		clock += dt
		local yaw = yawOf(s.ground)
		local rate = if lastYaw ~= nil and dt > 0 then wrap(yaw - lastYaw) / dt else 0
		lastYaw = yaw
		pull(turn, math.clamp(rate, -5, 5), 9, 0.6, dt)
		phase += math.min(s.speed * 1.55 / S, 15) * dt
		local w = s.walk
		local a = pull(arm, s.swing, if s.swing < 0 then 34 else 15, 0.62, dt)
		local b = pull(trunk, s.swing, if s.swing < 0 then 24 else 12, 0.7, dt)
		local c = pull(head, s.swing, 10, 0.45, dt)
		local up, hit = math.max(b, 0), math.max(-b, 0)
		local breath = sin(clock * 2.1 * kind.beat)
		local stride = sin(phase)

		-- Hanches : rebond deux fois par pas, il se ramasse pendant l'annonce et plonge en frappant.
		local high = 2.1 + 0.07 * cos(phase * 2) * w - 0.07 * w + 0.03 * breath * (1 - w) - 0.3 * up - 0.28 * hit
		local hips = s.feet
			* CF(0.06 * cos(phase) * w * S, high * S, (0.35 * up - 0.75 * hit) * S)
			* ANG(-0.05 * w, 0.16 * stride * w + 0.25 * up - 0.3 * hit, 0.05 * cos(phase) * w)
		local torso = hips
			* ANG(
				-0.1 * w - 0.03 * breath * (1 - w) + 0.24 * up - 0.5 * hit,
				-0.3 * stride * w - 0.5 * up + 0.75 * hit,
				-0.07 * cos(phase) * w + 0.05 * turn.x * w
			)
		local out = { torso }

		local neck = torso * CF(0, 1.72 * S, 0.1 * S)
		table.insert(
			out,
			neck
				* ANG(
					0.1 * w - 0.3 * math.max(c, 0) + 0.34 * math.max(-c, 0) + 0.04 * sin(clock * 2.1 + 0.8),
					0.2 * stride * w + 0.4 * up - 0.55 * hit + 0.1 * turn.x + 0.16 * sin(clock * 0.7 + seed) * (1 - w),
					0.05 * sin(clock * 1.3 + seed)
				)
		)

		for _, side in { 1, -1 } do
			local p = phase + (if side > 0 then 0 else pi)
			local hip = hips * CF(side * 0.48 * W * S, -0.05 * S, 0)
			-- Le pied se pose à plat, dans le repère du sol ; jambe gauche devant pendant le coup.
			local guard = side * (0.3 * up + 0.5 * hit)
			local ahead = -cos(p) * 0.78 * w + guard + 0.12 * side * (1 - w)
			local floor = s.feet
				* CF(side * (0.52 + 0.1 * (up + hit)) * W * S, (0.28 + math.max(0, sin(p)) * 0.55 * w) * S, ahead * S)
			local upper, lower = leg(hip, hip:PointToObjectSpace(floor.Position), 0.85 * S, 0.98 * S)
			table.insert(out, upper)
			table.insert(out, lower)
		end

		-- Bras de l'arme : se lève derrière la tête, puis fauche vers l'avant, coude en retard.
		local raise, slash = math.max(a, 0), math.max(-a, 0)
		local right = torso
			* CF(1.0 * W * S, 1.42 * S, 0)
			* ANG(
				-0.05 - 0.45 * stride * w + 2.8 * raise + 1.45 * slash,
				-0.45 * slash,
				0.2 + 0.25 * raise - 0.35 * slash
			)
		table.insert(out, right)
		table.insert(
			out,
			right
				* CF(0, -0.85 * S, 0)
				* ANG(0.3 + 0.08 * breath + 1.15 * raise - 0.1 * slash - 0.15 * stride * w, 0, 0)
		)
		local left = torso
			* CF(-1.0 * W * S, 1.42 * S, 0)
			* ANG(0.3 + 0.35 * stride * w + 0.5 * raise - 0.5 * slash, 0.1, -0.22 - 0.35 * slash)
		table.insert(out, left)
		table.insert(out, left * CF(0, -0.85 * S, 0) * ANG(1.15 + 0.06 * breath + 0.15 * raise, 0.25, 0))

		-- Queue : une onde part de la base, et elle traîne quand il tourne.
		pull(sway, -turn.x * 0.16, 7, 0.5, dt)
		local link = hips * CF(0, -0.05 * S, 0.55 * S) * ANG(-0.85 + 0.2 * up, 0, 0)
		for i = 1, 4 do
			link *= ANG(-0.28 + 0.06 * i, 0, 0.3 * sin(clock * (2.4 + 2 * w) - i * 0.8) + sway.x)
			table.insert(out, link)
			link *= CF(0, -0.5 * S, 0)
		end
		return out
	end
	return { step = step, names = names }
end

-- Éclaireur : petit, nerveux. Il bondit en courant, se tapit, puis saute lance en avant.
local function scout(seed: number): Rig
	local names =
		{ "zp_torse", "zp_tete", "zp_jambe", "zp_jambe", "zp_lance", "zp_bras", "zp_queue", "zp_queue", "zp_queue" }
	local arm, trunk, head = spring(), spring(), spring()
	local phase, clock = seed * 2, seed * 3
	local function step(s: State, dt: number): { CFrame }
		clock += dt
		phase += math.min(s.speed * 1.7, 17) * dt
		local w = s.walk
		local a = pull(arm, s.swing, if s.swing < 0 then 36 else 18, 0.6, dt)
		local b = pull(trunk, s.swing, if s.swing < 0 then 26 else 14, 0.6, dt)
		local c = pull(head, s.swing, 11, 0.4, dt)
		local up, hit = math.max(b, 0), math.max(-b, 0)
		local hop = math.abs(sin(phase)) * w
		local hips = s.feet
			* CF(0, 0.6 + 0.34 * hop - 0.2 * up + 0.5 * hit + 0.02 * sin(clock * 3), 0.25 * up - 0.9 * hit)
			* ANG(-0.16 * w + 0.2 * up - 0.5 * hit, 0.12 * sin(phase) * w, 0.09 * cos(phase) * w)
		local out = { hips }
		table.insert(
			out,
			hips
				* CF(0, 0.74, 0)
				* ANG(
					0.12 * w - 0.25 * math.max(c, 0) + 0.3 * math.max(-c, 0) + 0.05 * sin(clock * 3 + 1),
					0.3 * sin(clock * 1.1 + seed) * (1 - w),
					0.08 * sin(clock * 1.7 + seed) - 0.08 * cos(phase) * w
				)
		)
		for _, side in { 1, -1 } do
			local p = phase + (if side > 0 then 0 else pi)
			table.insert(
				out,
				hips * CF(side * 0.25, 0, 0) * ANG(0.85 * sin(p) * w + 0.4 * up - 0.6 * hit, 0, 0.05 * side)
			)
		end
		local raise, slash = math.max(a, 0), math.max(-a, 0)
		table.insert(
			out,
			hips
				* CF(0.45, 0.47, 0)
				* ANG(0.5 - 0.3 * sin(phase) * w - 0.7 * raise + 1.0 * slash, 0, 0.3)
				* CF(0, 0.3 * slash, 0)
		)
		table.insert(
			out,
			hips * CF(-0.45, 0.47, 0) * ANG(0.5 + 0.5 * sin(phase) * w + 0.8 * raise - 1.2 * slash, 0, -0.45)
		)
		local link = hips * CF(0, 0.1, 0.38) * ANG(-1.2, 0, 0)
		for i = 1, 3 do
			link *= ANG(-0.25, 0, 0.45 * sin(clock * (3.4 + 3 * w) - i * 0.9))
			table.insert(out, link)
			link *= CF(0, -0.29, 0)
		end
		return out
	end
	return { step = step, names = names }
end

-- SERPENT ------------------------------------------------------------------------------------------------------------------------------------
local RINGS, NECK = 34, 9 -- anneaux du corps, anneaux du cou
local GAP = 1.3 -- studs entre deux anneaux
local THICK = 1.25 -- rayon du corps (studs)
local HEAD = 1.435 -- échelle des pièces de la tête (fouilles_C/p_rig_azt.py : RIG_ST)

-- Corps au repos : deux boucles posées l'une sur l'autre, du cou (s = 0) vers la queue.
local COIL: { Vector3 } = {}
do
	local angle = pi / 2
	for i = 1, RINGS do
		local k = (i - 1) / (RINGS - 1)
		local radius = 3 + 2.1 * k
		angle += GAP / radius
		COIL[i] = V3(
			radius * cos(angle),
			THICK + 2.5 * (1 - math.clamp((k - 0.05) / 0.5, 0, 1)) ^ 1.5,
			0.9 * radius * sin(angle) + 0.9
		)
	end
end
local function thickness(i: number): number
	return THICK * (1 - 0.62 * math.clamp((i - 0.55 * RINGS) / (0.45 * RINGS), 0, 1) ^ 1.3)
end
-- Pièce « anneau » posée en `at`, son axe (Y) le long du corps.
local function along(at: Vector3, axis: Vector3, back: Vector3): CFrame
	local y = if axis.Magnitude > 1e-4 then axis.Unit else Vector3.yAxis
	local x = y:Cross(back)
	x = if x.Magnitude > 1e-3 then x.Unit else Vector3.xAxis
	return CFrame.fromMatrix(at, x, y, x:Cross(y))
end

local function serpent(seed: number): Rig
	local names = {}
	for i = 1, RINGS - 1 do
		table.insert(names, if i % 6 == 3 then "zb_bague" else "zb_anneau")
	end
	table.insert(names, "zb_bout")
	for _ = 1, NECK do
		table.insert(names, "zb_cou")
	end
	for _, n in { "zb_crane", "zb_machoire", "zb_langue", "zb_crete" } do
		table.insert(names, n)
	end
	local chain: { Vector3 } = {}
	local clock = seed
	local hx, hy, hz, pitch, jaw, crest, look =
		spring(), spring(9.2), spring(-1), spring(), spring(), spring(), spring()
	local bodyYaw: number? = nil
	local slide = 0 -- avance de l'ondulation : plus vite quand il rampe
	local function step(s: State, dt: number): { CFrame }
		clock += dt
		local w = s.walk
		slide += (1.3 + math.min(s.speed, 16) * 0.55) * dt
		local yaw = yawOf(s.ground)
		local by = bodyYaw or yaw
		by += wrap(yaw - by) * (1 - math.exp(-1.6 * dt)) -- la tête tourne d'abord, le corps suit
		bodyYaw = by
		local sink = s.rise
		local base = CF(s.ground.Position + V3(0, sink, 0)) * ANG(0, by, 0)
		local up, hit = math.max(s.swing, 0), math.max(-s.swing, 0)

		-- Corps : chaque anneau est tiré par celui d'avant ; à l'arrêt, il se love peu à peu.
		local tight = 1 - 0.1 * up + 0.05 * hit
		local follow = 1 - math.exp(-2.6 * (1 - w) ^ 2 * dt) -- en marche : aucune envie de se lover, il se déroule derrière sa tête
		for i = 1, RINGS do
			local c = COIL[i]
			local want = base * V3(c.X * tight, c.Y, c.Z * tight)
			local p = chain[i]
			if p == nil or (p - want).Magnitude > 60 then
				p = want
			elseif i == 1 then
				p = p:Lerp(want, 1 - math.exp(-14 * dt))
			else
				p = p:Lerp(want, follow)
				local before = chain[i - 1]
				local gap = p - before
				local far = gap.Magnitude
				if far > GAP then
					p = before + gap * (GAP / far)
				end
				-- La hauteur redescend toute seule : en marche, le ventre touche le sol.
				local low = s.ground.Position.Y + sink + thickness(i)
				p = V3(p.X, p.Y + (want.Y + (low - want.Y) * w - p.Y) * (1 - math.exp(-7 * dt)), p.Z)
			end
			chain[i] = p
		end
		-- Ondulation : une vague court du cou à la queue (sur le dessin seulement, la chaîne reste calme).
		local drawn: { Vector3 } = table.create(RINGS)
		for i = 1, RINGS do
			local a, b = chain[math.max(i - 1, 1)], chain[math.min(i + 1, RINGS)]
			local axis = b - a
			local side = V3(-axis.Z, 0, axis.X)
			side = if side.Magnitude > 1e-3 then side.Unit else Vector3.xAxis
			local wave = sin(i * 0.5 - slide * 2)
			local grow = math.min(1, (i - 1) / 5)
			drawn[i] = chain[i]
				+ side * (wave * grow * (0.14 + 1.9 * w))
				+ V3(0, math.max(0, sin(i * 0.5 - clock * 1.7)) * 0.1, 0)
		end

		-- Tête : elle se balance ; l'annonce la dresse en arrière, le coup la jette en avant.
		local facing = CF(s.ground.Position + V3(0, sink, 0)) * ANG(0, yaw, 0)
		local calm = 1 - math.min(1, up + hit)
		local fast = if s.swing < 0 then 27 else 8
		local x = pull(hx, (1.1 * sin(clock * 0.9) + 0.5 * sin(slide * 1.1) * w) * calm, 6, 0.6, dt)
		local y = pull(hy, 9.1 + 0.35 * sin(clock * 1.8) * calm + 2.2 * up - 6.2 * hit - 4.5 * s.dead, fast, 0.55, dt)
		local z = pull(hz, -1.2 - 0.6 * w + 0.4 * cos(clock * 1.3) * calm + 2.6 * up - 6.6 * hit, fast, 0.6, dt)
		pull(
			pitch,
			-0.06 + 0.07 * sin(clock * 1.8 + 0.6) * calm + 0.3 * up - 0.5 * hit,
			if s.swing < 0 then 24 else 9,
			0.5,
			dt
		)
		pull(jaw, 0.1 + 0.06 * sin(clock * 1.8) + 0.62 * up + 0.3 * hit, if s.swing < 0 then 30 else 10, 0.6, dt)
		pull(crest, 0.42 - 0.5 * up - 0.3 * hit + 0.05 * sin(clock * 1.5), 9, 0.35, dt)
		pull(look, 0.24 * sin(clock * 0.55) * calm, 5, 0.7, dt)
		local skull = facing * CF(x, y, z) * ANG(pitch.x - 0.2, look.x - x * 0.06, -x * 0.07 + 0.3 * s.dead)

		local out: { CFrame } = {}
		local back = s.ground.LookVector
		for i = 1, RINGS do
			local a, b = drawn[math.max(i - 1, 1)], drawn[math.min(i + 1, RINGS)]
			out[i] = along(drawn[i], a - b, Vector3.yAxis)
		end

		-- Cou : une courbe lisse du premier anneau jusqu'à la nuque.
		local p0 = drawn[1]
		local p3 = skull * V3(0, -0.1, 0.35)
		local lift = (p3 - p0).Magnitude
		local p1 = p0 + (p0 - drawn[3]).Unit * (lift * 0.3) + V3(0, lift * 0.28, 0)
		local p2 = p3 - skull.LookVector * (lift * 0.42) - V3(0, lift * 0.12, 0)
		local function curve(t: number): Vector3
			local u = 1 - t
			return p0 * (u * u * u) + p1 * (3 * u * u * t) + p2 * (3 * u * t * t) + p3 * (t * t * t)
		end
		for i = 1, NECK do
			local t = (i - 0.4) / NECK
			out[RINGS + i] = along(curve(t), curve(math.min(1, t + 0.05)) - curve(t - 0.05), -back)
		end

		local n = RINGS + NECK
		out[n + 1] = skull
		out[n + 2] = skull * CF(0, -0.4 * HEAD, -0.1 * HEAD) * ANG(-jaw.x, 0, 0)
		-- Langue : un coup bref toutes les deux secondes environ, rentrée le reste du temps.
		local flick = math.max(0, sin(clock * 2.9)) ^ 6
		out[n + 3] = skull
			* CF(0, -0.5 * HEAD, (0.2 - 1.5 * flick) * HEAD)
			* ANG(-0.15 - 0.5 * jaw.x + 0.25 * sin(clock * 23) * flick, 0, 0)
		out[n + 4] = skull * CF(0, 0.3 * HEAD, 0.45 * HEAD) * ANG(crest.x * -0.9 + 0.1, 0, 0)
		return out
	end
	return { step = step, names = names }
end

-- Rayon de chaque pièce (les anneaux du serpent sont modelés à 1 stud) ; 1 pour tout le reste.
function AztecRig.scaleOf(kind: string, index: number): number
	if kind ~= "serpent" then
		return 1
	elseif index <= RINGS then
		return thickness(index)
	elseif index <= RINGS + NECK then
		return THICK * (1 - 0.08 * (index - RINGS) / NECK)
	end
	return 1
end

function AztecRig.has(kind: string): boolean
	return kind == "serpent" or kind == "jaguarScout" or JAGUARS[kind] ~= nil
end

function AztecRig.new(kind: string, seed: number): Rig
	if kind == "serpent" then
		return serpent(seed)
	elseif kind == "jaguarScout" then
		return scout(seed)
	end
	return jaguar(JAGUARS[kind], seed)
end

return AztecRig
