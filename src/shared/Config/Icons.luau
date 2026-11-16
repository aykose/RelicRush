--!strict

-- 2026-11-16 : les icônes 3D Blender (tools/blender/ui_icons.py, assets/ui/icons3d) ne sont gardées que pour les reliques (amphora = silhouette du catalogue) ; tout le reste est revenu aux icônes d'origine. Les autres rendus 3D restent dans assets/ui/icons3d.
-- Icônes de l'interface. 2026-11-09 : la plupart viennent de la bibliothèque Stud-UI (1022 icônes cartoon « 1st Outline », MIT, hébergées sur Roblox ; catalogue dans
-- .claude/skills/stud-ui-clean-roblox/references/icon-catalog.md). Restent nos propres images (tools/icons/make_icons.py) pour ce que Stud-UI n'a pas : amphora, net, arrow_white. frame = trophée (vitrines), bell = bouclier (alarme).
-- Pour changer une icône : régénérer le PNG, le téléverser (outil upload_image), remplacer l'identifiant ici. Aucun identifiant en dur dans les écrans : toujours `Icons.get(nom)`.

local Icons = {}

Icons.Ids = {
	coin = "rbxassetid://81781760189273",
	gem = "rbxassetid://78816608245900",
	bell = "rbxassetid://116965577082727",
	bag = "rbxassetid://81391800986893",
	chest = "rbxassetid://96112047202196",
	book = "rbxassetid://116366045684496",
	gift = "rbxassetid://112283631133933",
	rebirth = "rbxassetid://79642633995767",
	bolt = "rbxassetid://127328968787687",
	crown = "rbxassetid://99075977473111",
	ticket = "rbxassetid://121825811165728",
	star = "rbxassetid://105103627769338",
	frame = "rbxassetid://85191169051998",
	flask = "rbxassetid://118252360438374",
	clover = "rbxassetid://83040598127035",
	arrow_up = "rbxassetid://120868141819368",
	arrow_white = "rbxassetid://70582126899993",
	check = "rbxassetid://75340450258025",
	lock = "rbxassetid://99673707827333",
	person = "rbxassetid://84565274576236",
	friends = "rbxassetid://104726247016522",
	question = "rbxassetid://108603309206651",
	amphora = "rbxassetid://131464797699289",
	home = "rbxassetid://113557408634141",
	net = "rbxassetid://113377391200616",
	chest_choice = "rbxassetid://108603309206651", -- caisse « Aile au choix » (violette, étoile)
	coins_s = "rbxassetid://81781760189273", -- pile de pièces
	coins_m = "rbxassetid://81781760189273", -- sac de pièces
	coins_l = "rbxassetid://81781760189273", -- coffre qui déborde de pièces
	sword = "rbxassetid://115124820780410", -- Stud-UI « Sword 1st Outline » : bouton Pouvoir du combat
	shoe = "rbxassetid://98292714980053", -- Stud-UI « Blue Shoe 1st Outline » : bouton Esquive
	teleporter = "rbxassetid://94460672023499", -- Stud-UI « Teleporter 1st Outline » : bouton Quitter la Fouille
	eg_ankh = "rbxassetid://79178453727642", -- thème Égypte : rendus 3D Blender (ui_icons.py)
	eg_eye = "rbxassetid://77638878082762",
	eg_scarab = "rbxassetid://118686611584975",
	eg_pyramid = "rbxassetid://140525841168978",
	tile_hiero = "rbxassetid://105480520505018", -- bande de hiéroglyphes 128 x 32 (assets/ui/tiles/hiero.png)
	tile_sandstone = "rbxassetid://80261266967872", -- joints de briques de grès 64 x 64
	tile_stripe = "rbxassetid://107468568447000", -- rayures diagonales 64 x 64 (assets/ui/tiles/stripe.png), motif du thème Classique
	tile_diamond = "rbxassetid://129904715666100", -- losanges 64 x 64 (diamond.png), motif des éléments mis en valeur
	stud_tile = "rbxassetid://119250364881458", -- motif de studs 56 x 56 (assets/ui/tiles/stud.png), filigrane des boutons et bandeaux Stud
} :: { [string]: string }

-- Image d'une icône ("" si le nom est inconnu : l'écran affiche alors un cadre vide plutôt que de planter).
function Icons.get(name: string): string
	return Icons.Ids[name] or ""
end

return Icons
