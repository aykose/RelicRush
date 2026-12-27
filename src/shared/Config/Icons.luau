--!strict

-- 2026-11-16 : les icônes 3D Blender (tools/blender/ui_icons.py, assets/ui/icons3d) ne sont gardées que pour les reliques (amphora = silhouette du catalogue) ; tout le reste est revenu aux icônes d'origine. Les autres rendus 3D restent dans assets/ui/icons3d.
-- 2026-12-27 : style « Velours et or », rendus Blender avec contour sombre (tools/blender/ui_icons_v2.py, assets/ui/icons_v2/final) : coin, bag, pick,
-- museum, friends, chest, rebirth, amphora, scarab, brush, lock, close, gangue, puis gift, crown, flask, star, bolt, book, gem, frame, bell,
-- check, arrow_up, arrow_white, question, ticket, net, person, chest_choice. Contour : tools/blender/ui_icons_v2_outline.py.
-- Icônes de l'interface. 2026-11-09 : la plupart viennent de la bibliothèque Stud-UI (1022 icônes cartoon « 1st Outline », MIT, hébergées sur Roblox ; catalogue dans
-- .claude/skills/stud-ui-clean-roblox/references/icon-catalog.md). Restent nos propres images (tools/icons/make_icons.py) pour ce que Stud-UI n'a pas : amphora, net, arrow_white. frame = trophée (vitrines), bell = bouclier (alarme).
-- Pour changer une icône : régénérer le PNG, le téléverser (outil upload_image), remplacer l'identifiant ici. Aucun identifiant en dur dans les écrans : toujours `Icons.get(nom)`.

local Icons = {}

Icons.Ids = {
	scarab = "rbxassetid://129042835448643",
	gangue = "rbxassetid://99568800667131",
	pick = "rbxassetid://101884200704986",
	museum = "rbxassetid://88059403714556",
	close = "rbxassetid://85546901538617",
	brush = "rbxassetid://82444341849354",
	coin = "rbxassetid://111617118062859",
	gem = "rbxassetid://116624171636357",
	bell = "rbxassetid://125042104409701",
	bag = "rbxassetid://139143772469865",
	chest = "rbxassetid://86996459861520",
	book = "rbxassetid://124487985833824",
	gift = "rbxassetid://126712165955728",
	rebirth = "rbxassetid://132049221164084",
	bolt = "rbxassetid://113592314507298",
	crown = "rbxassetid://139212321449372",
	ticket = "rbxassetid://121649750977734",
	star = "rbxassetid://106195353359900",
	frame = "rbxassetid://99089012378177",
	flask = "rbxassetid://113776891370936",
	clover = "rbxassetid://83040598127035",
	arrow_up = "rbxassetid://136498463794318",
	arrow_white = "rbxassetid://84270964379323",
	check = "rbxassetid://121221995149922",
	lock = "rbxassetid://94945318455040",
	person = "rbxassetid://99388921714879",
	friends = "rbxassetid://75663404215320",
	question = "rbxassetid://120885867876882",
	amphora = "rbxassetid://111184828601181",
	home = "rbxassetid://88059403714556",
	net = "rbxassetid://94377645431540",
	chest_choice = "rbxassetid://81342191465698", -- caisse « Aile au choix » (violette, étoile)
	clock = "rbxassetid://138525712797372", -- Stud-UI « Golden Clock 1st Outline » : revenu hors ligne, durées
	coins_s = "rbxassetid://111617118062859", -- pile de pièces
	coins_m = "rbxassetid://111617118062859", -- sac de pièces
	coins_l = "rbxassetid://111617118062859", -- coffre qui déborde de pièces
	sword = "rbxassetid://115124820780410", -- Stud-UI « Sword 1st Outline » : bouton Pouvoir du combat
	shoe = "rbxassetid://98292714980053", -- Stud-UI « Blue Shoe 1st Outline » : bouton Esquive
	teleporter = "rbxassetid://94460672023499", -- Stud-UI « Teleporter 1st Outline » : bouton Quitter la Fouille
	-- Fouilles (2026-12-27, tools/blender/ui_icons_digs.py) : une version par Fouille, choisie par Config/DigLooks.
	dig_sword = "rbxassetid://103825021583140",
	dig_khopesh = "rbxassetid://103580198569705",
	dig_boot = "rbxassetid://76575282907687",
	dig_sandal = "rbxassetid://139405258968564",
	dig_ghost = "rbxassetid://95993541858739",
	dig_anubis = "rbxassetid://88771816849915",
	dig_painting = "rbxassetid://117298287772593",
	dig_sarco = "rbxassetid://74823172097635",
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
