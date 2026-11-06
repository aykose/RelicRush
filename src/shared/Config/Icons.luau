--!strict

-- Icônes de l'interface « musée » (style cartoon) : identifiants des images téléversées dans Roblox. Source : tools/icons/make_icons.py (PNG dans assets/ui/icons/).
-- Pour changer une icône : régénérer le PNG, le téléverser (outil upload_image), remplacer l'identifiant ici. Aucun identifiant en dur dans les écrans : toujours `Icons.get(nom)`.

local Icons = {}

Icons.Ids = {
	coin = "rbxassetid://95755481385886",
	gem = "rbxassetid://92592965968765",
	bell = "rbxassetid://101632779219090",
	bag = "rbxassetid://131253515658857",
	chest = "rbxassetid://100901660314486",
	book = "rbxassetid://106501711627042",
	gift = "rbxassetid://108230939023959",
	rebirth = "rbxassetid://110212660300269",
	bolt = "rbxassetid://128991866132730",
	crown = "rbxassetid://90981400622136",
	ticket = "rbxassetid://98839536838237",
	star = "rbxassetid://112354566185970",
	frame = "rbxassetid://134702684508078",
	flask = "rbxassetid://100916898012076",
	clover = "rbxassetid://132821598446810",
	arrow_up = "rbxassetid://137516325080884",
	arrow_white = "rbxassetid://70582126899993",
	check = "rbxassetid://133637757642184",
	lock = "rbxassetid://131065414868195",
	person = "rbxassetid://133794022276044",
	friends = "rbxassetid://102321074283877",
	question = "rbxassetid://86083816374664",
	amphora = "rbxassetid://119723336563869",
	home = "rbxassetid://120353573559484",
	net = "rbxassetid://113377391200616",
} :: { [string]: string }

-- Image d'une icône ("" si le nom est inconnu : l'écran affiche alors un cadre vide plutôt que de planter).
function Icons.get(name: string): string
	return Icons.Ids[name] or ""
end

return Icons
