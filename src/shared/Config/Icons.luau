--!strict

-- 2026-11-16 : coin, gem, chest, gift, ticket, flask, star, crown, bag, lock, check, question = rendus 3D Blender (tools/blender/ui_icons.py, assets/ui/icons3d, 256 px) ; les autres viennent encore de Stud-UI.
-- Icônes de l'interface. 2026-11-09 : la plupart viennent de la bibliothèque Stud-UI (1022 icônes cartoon « 1st Outline », MIT, hébergées sur Roblox ; catalogue dans
-- .claude/skills/stud-ui-clean-roblox/references/icon-catalog.md). Restent nos propres images (tools/icons/make_icons.py) pour ce que Stud-UI n'a pas : amphora, net, arrow_white. frame = trophée (vitrines), bell = bouclier (alarme).
-- Pour changer une icône : régénérer le PNG, le téléverser (outil upload_image), remplacer l'identifiant ici. Aucun identifiant en dur dans les écrans : toujours `Icons.get(nom)`.

local Icons = {}

Icons.Ids = {
	coin = "rbxassetid://73161515070603",
	gem = "rbxassetid://79934619407971",
	bell = "rbxassetid://116965577082727",
	bag = "rbxassetid://99081642754573",
	chest = "rbxassetid://99593145813770",
	book = "rbxassetid://116366045684496",
	gift = "rbxassetid://89298908319613",
	rebirth = "rbxassetid://79642633995767",
	bolt = "rbxassetid://127328968787687",
	crown = "rbxassetid://107014998202575",
	ticket = "rbxassetid://119677353545516",
	star = "rbxassetid://92462471064031",
	frame = "rbxassetid://85191169051998",
	flask = "rbxassetid://82517038324101",
	clover = "rbxassetid://83040598127035",
	arrow_up = "rbxassetid://120868141819368",
	arrow_white = "rbxassetid://70582126899993",
	check = "rbxassetid://137552447285878",
	lock = "rbxassetid://79323728564380",
	person = "rbxassetid://84565274576236",
	friends = "rbxassetid://104726247016522",
	question = "rbxassetid://117087127581301",
	amphora = "rbxassetid://119723336563869",
	home = "rbxassetid://113557408634141",
	net = "rbxassetid://113377391200616",
	chest_choice = "rbxassetid://109078119156846", -- caisse « Aile au choix » (violette, étoile)
	coins_s = "rbxassetid://118609096255281", -- pile de pièces
	coins_m = "rbxassetid://73766634428207", -- sac de pièces
	coins_l = "rbxassetid://107398469630167", -- coffre qui déborde de pièces
	tile_stripe = "rbxassetid://107468568447000", -- rayures diagonales 64 x 64 (assets/ui/tiles/stripe.png), motif du thème Classique
	tile_diamond = "rbxassetid://129904715666100", -- losanges 64 x 64 (diamond.png), motif des éléments mis en valeur
	stud_tile = "rbxassetid://119250364881458", -- motif de studs 56 x 56 (assets/ui/tiles/stud.png), filigrane des boutons et bandeaux Stud
} :: { [string]: string }

-- Image d'une icône ("" si le nom est inconnu : l'écran affiche alors un cadre vide plutôt que de planter).
function Icons.get(name: string): string
	return Icons.Ids[name] or ""
end

return Icons
