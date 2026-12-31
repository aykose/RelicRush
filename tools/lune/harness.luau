--!nocheck
-- Charge les modules PURS de src/shared hors de Studio, avec Lune (https://lune-org.github.io/docs).
-- Simule juste ce qu'il faut de Roblox : game:GetService("ReplicatedStorage").Shared -> src/shared, `script`, require(instance).
-- Un module qui touche au vrai moteur (Instance.new, workspace, RunService...) ne se charge pas ici : il se teste dans Studio.

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local taskLib = require("@lune/task")
local roblox = require("@lune/roblox") -- types de données Roblox (Vector3, Color3, CFrame, Enum...)

local Harness = {}

local ROOT = "src"
local cache: { [string]: any } = {}
local loading: { [string]: boolean } = {}

-- Index des fichiers construit AVANT tout require : les fonctions de @lune/fs peuvent céder la main (yield), ce qui est interdit dans un métaméthode.
local files: { [string]: boolean } = {}
local dirs: { [string]: boolean } = {}
local function scan(dir: string)
	dirs[dir] = true
	for _, name in fs.readDir(dir) do
		local path = dir .. "/" .. name
		if fs.isDir(path) then
			scan(path)
		else
			files[path] = true
		end
	end
end
scan(ROOT)

local nodeMeta = {}
local function node(path: string, name: string)
	return setmetatable({ __path = path, Name = name }, nodeMeta)
end

local function parentPath(path: string): string?
	local parent = string.match(path, "^(.*)/[^/]+$")
	return parent
end

nodeMeta.__index = function(self, key)
	if key == "Parent" then
		local parent = parentPath(self.__path)
		if parent == nil then
			return nil
		end
		return node(parent, string.match(parent, "([^/]+)$"))
	end
	if key == "WaitForChild" or key == "FindFirstChild" then
		return function(this, childName)
			return this[childName]
		end
	end
	local child = self.__path .. "/" .. key
	if files[child .. ".luau"] or dirs[child] then
		return node(child, key)
	end
	error(("harness: %s n'a pas d'enfant %s"):format(self.__path, tostring(key)), 2)
end

local services = {
	ReplicatedStorage = setmetatable({ __path = ROOT .. "/__rs", Name = "ReplicatedStorage" }, {
		__index = function(_, key)
			if key == "Shared" then
				return node(ROOT .. "/shared", "Shared")
			end
			error("harness: ReplicatedStorage." .. tostring(key) .. " inconnu", 2)
		end,
	}),
	-- Locale demande seulement si l'on est dans Studio (langue forcée pour les tests) : ici, non.
	RunService = {
		IsStudio = function()
			return false
		end,
	},
}

local fakeGame = {
	GetService = function(_, name)
		local service = services[name]
		if service == nil then
			error("harness: service " .. name .. " indisponible hors de Studio (module non pur ?)", 2)
		end
		return service
	end,
}

-- Random de Roblox (absent de Lune) : générateur déterministe à graine (LCG), assez pour les règles pures (labyrinthe, tirages).
local RandomShim = {}
RandomShim.__index = RandomShim
function RandomShim.new(seed: number?)
	return setmetatable({ state = math.floor(seed or os.clock() * 1000) % 2147483647 + 1 }, RandomShim)
end
function RandomShim:NextNumber(min: number?, max: number?): number
	self.state = (self.state * 48271) % 2147483647
	local unit = self.state / 2147483647
	local low, high = min or 0, max or 1
	return low + (high - low) * unit
end
function RandomShim:NextInteger(min: number, max: number): number
	return math.min(max, min + math.floor(self:NextNumber() * (max - min + 1)))
end

local function requireNode(target)
	if type(target) == "string" then
		return require(target)
	end
	local path = target.__path
	local file = path .. ".luau"
	local scriptNode = target
	if not files[file] then
		file = path .. "/init.luau"
		if not files[file] then
			error("harness: module introuvable " .. path, 2)
		end
	end
	if cache[file] ~= nil then
		return cache[file]
	end
	if loading[file] then
		error("harness: require circulaire sur " .. file, 2)
	end
	loading[file] = true
	local env = {
		game = fakeGame,
		script = scriptNode,
		require = requireNode,
		task = taskLib,
		Random = RandomShim,
	}
	for _, name in
		{
			"Vector3",
			"Vector2",
			"Color3",
			"CFrame",
			"UDim",
			"UDim2",
			"Enum",
			"NumberRange",
			"NumberSequence",
			"ColorSequence",
			"BrickColor",
			"Rect",
		}
	do
		env[name] = roblox[name]
	end
	local chunk = luau.load(fs.readFile(file), { debugName = file, environment = env })
	local ok, result = pcall(chunk)
	loading[file] = nil
	if not ok then
		error(result, 0)
	end
	cache[file] = result
	return result
end

-- Harness.shared("Config/Settings") ou Harness.shared("DigSiteRules")
function Harness.shared(relative: string)
	local path = ROOT .. "/shared/" .. relative
	return requireNode(node(path, string.match(path, "([^/]+)$")))
end

-- Mini cadre de test : Harness.test("nom", function(expect) ... end), puis Harness.finish().
local passed, failed = 0, 0
local failures: { string } = {}

function Harness.test(name: string, fn)
	local ok, err = pcall(fn)
	if ok then
		passed += 1
	else
		failed += 1
		table.insert(failures, name .. " : " .. tostring(err))
	end
end

function Harness.eq(actual, expected, label: string?)
	if actual ~= expected then
		error(("%s attendu %s, obtenu %s"):format(label or "valeur", tostring(expected), tostring(actual)), 2)
	end
end

function Harness.ok(cond, label: string?)
	if not cond then
		error((label or "condition") .. " fausse", 2)
	end
end

function Harness.near(actual: number, expected: number, tolerance: number, label: string?)
	if math.abs(actual - expected) > tolerance then
		error(("%s attendu ~%s (+-%s), obtenu %s"):format(label or "valeur", expected, tolerance, actual), 2)
	end
end

function Harness.summary(): (number, number, { string })
	return passed, failed, failures
end

return Harness
