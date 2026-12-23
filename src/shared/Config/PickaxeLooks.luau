--!strict

-- Apparence de la pioche tenue en main, par niveau (mêmes noms que tool.pickaxe.N). Purement visuel : la puissance est dans Config/Tools.
-- head = lames, band = bague et pommeau, handle = manche. glow = petite lumière (pioches rares seulement, pour le mobile).

export type Look = {
	head: Color3,
	material: Enum.Material,
	band: Color3,
	handle: Color3,
	glow: Color3?,
}

local OAK = Color3.fromRGB(150, 92, 48)
local WALNUT = Color3.fromRGB(96, 58, 34)
local EBONY = Color3.fromRGB(46, 34, 38)
local BRASS = Color3.fromRGB(214, 170, 72)
local IRON = Color3.fromRGB(120, 124, 134)

local PickaxeLooks: { Look } = {
	{ head = Color3.fromRGB(186, 130, 76), material = Enum.Material.Wood, band = WALNUT, handle = OAK },
	{ head = Color3.fromRGB(214, 122, 74), material = Enum.Material.Metal, band = WALNUT, handle = OAK },
	{ head = Color3.fromRGB(150, 154, 162), material = Enum.Material.Metal, band = WALNUT, handle = OAK },
	{ head = Color3.fromRGB(206, 214, 226), material = Enum.Material.Metal, band = BRASS, handle = OAK },
	{ head = Color3.fromRGB(255, 200, 50), material = Enum.Material.Metal, band = IRON, handle = WALNUT },
	{ head = Color3.fromRGB(64, 190, 120), material = Enum.Material.SmoothPlastic, band = BRASS, handle = WALNUT },
	{ head = Color3.fromRGB(226, 44, 70), material = Enum.Material.SmoothPlastic, band = BRASS, handle = WALNUT },
	{ head = Color3.fromRGB(48, 104, 236), material = Enum.Material.SmoothPlastic, band = BRASS, handle = WALNUT },
	{
		head = Color3.fromRGB(58, 42, 84),
		material = Enum.Material.SmoothPlastic,
		band = Color3.fromRGB(170, 90, 255),
		handle = EBONY,
	},
	{
		head = Color3.fromRGB(130, 236, 255),
		material = Enum.Material.SmoothPlastic,
		band = Color3.fromRGB(240, 246, 255),
		handle = EBONY,
		glow = Color3.fromRGB(130, 236, 255),
	},
	{
		head = Color3.fromRGB(196, 150, 255),
		material = Enum.Material.Neon,
		band = Color3.fromRGB(240, 246, 255),
		handle = EBONY,
		glow = Color3.fromRGB(190, 140, 255),
	},
	{
		head = Color3.fromRGB(255, 206, 70),
		material = Enum.Material.Neon,
		band = Color3.fromRGB(36, 92, 220),
		handle = EBONY,
		glow = Color3.fromRGB(255, 206, 70),
	},
}

return PickaxeLooks
