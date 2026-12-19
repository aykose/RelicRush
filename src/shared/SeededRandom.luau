--!strict

-- Hachage et nombres pseudo-aléatoires DÉTERMINISTES, identiques sur le serveur, le client et les tests hors Studio.
-- Sert à la FORME du Gouffre (couche et type de chaque bloc) : le serveur envoie une graine, chaque client reconstruit la même grille sans
-- recevoir 3 000 blocs. Ne JAMAIS s'en servir pour un butin : la graine est publique, un tricheur pourrait prévoir le résultat.
-- Le butin utilise Random.new() côté serveur (voir PitRules.rollLoot).

local SeededRandom = {}

local MOD = 2 ^ 32

-- Produit modulo 2^32 sans perte : un produit 32 x 32 bits dépasse les 53 bits de précision d'un nombre Luau, on le découpe en deux moitiés.
local function mul32(a: number, b: number): number
	local high = a // 65536
	local low = a % 65536
	return ((high * b) % 65536 * 65536 + low * b) % MOD
end

-- Mélange un entier sur 32 bits (« lowbias32 » : bon brassage pour un coût faible).
local function mix(value: number): number
	local x = value % MOD
	x = bit32.bxor(x, bit32.rshift(x, 16))
	x = mul32(x, 0x7feb352d)
	x = bit32.bxor(x, bit32.rshift(x, 15))
	x = mul32(x, 0x846ca68b)
	x = bit32.bxor(x, bit32.rshift(x, 16))
	return x
end

-- Valeur dans [0, 1) qui ne dépend que de la graine et des coordonnées.
function SeededRandom.at(seed: number, x: number, y: number, z: number, salt: number?): number
	local h = mix(seed + 0x9e3779b9)
	h = mix(h + (x + 1024) * 73856093)
	h = mix(h + (y + 1024) * 19349663)
	h = mix(h + (z + 1024) * 83492791)
	h = mix(h + (salt or 0) * 2654435761)
	return h / MOD
end

-- Générateur séquentiel (pour les tests et les tirages hors grille) : rend une fonction qui donne un nombre dans [0, 1) à chaque appel.
function SeededRandom.stream(seed: number): () -> number
	local state = mix(seed)
	return function(): number
		state = mix(state + 0x6d2b79f5)
		return state / MOD
	end
end

return SeededRandom
