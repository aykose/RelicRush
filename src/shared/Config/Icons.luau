--!strict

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
	amphora = "rbxassetid://119723336563869",
	home = "rbxassetid://113557408634141",
	net = "rbxassetid://113377391200616",
	-- Guides du musée affichés derrière les plaques du hub (tools/icons/make_guides.py -> assets/ui/guides/), uniforme de la couleur de la plaque. Clé : guide_<menu>.
	guide_shop = "rbxassetid://92941228097847",
	guide_catalogue = "rbxassetid://70778702912281",
	guide_daily = "rbxassetid://91733915438379",
	guide_quests = "rbxassetid://86917106457659",
	guide_season = "rbxassetid://129658876202818",
	guide_rebirth = "rbxassetid://138165145106509",
	stud_tile = "rbxassetid://119250364881458", -- motif de studs 56 x 56 (assets/ui/tiles/stud.png), filigrane des boutons et bandeaux Stud
} :: { [string]: string }

-- Image d'une icône ("" si le nom est inconnu : l'écran affiche alors un cadre vide plutôt que de planter).
function Icons.get(name: string): string
	return Icons.Ids[name] or ""
end

return Icons
