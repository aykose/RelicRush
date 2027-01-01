--!strict

-- 2026-11-16 : les icônes 3D Blender (tools/blender/ui_icons.py, assets/ui/icons3d) ne sont gardées que pour les reliques (amphora = silhouette du catalogue) ; tout le reste est revenu aux icônes d'origine. Les autres rendus 3D restent dans assets/ui/icons3d.
-- 2026-12-27 : style « Velours et or », rendus Blender avec contour sombre (tools/blender/ui_icons_v2.py, assets/ui/icons_v2/final) : coin, bag, pick,
-- museum, friends, chest, rebirth, amphora, scarab, brush, lock, close, gangue, puis gift, crown, flask, star, bolt, book, gem, frame, bell,
-- check, arrow_up, arrow_white, question, ticket, net, person, chest_choice. Contour : tools/blender/ui_icons_v2_outline.py.
-- 2026-12-27 (soir) : rendus « style C » (RelicRush-Promo/ui_C/fini), validés par le propriétaire. Pas encore refaites : gangue, rebirth, arrow_white, net, teleporter, dig_khopesh, dig_sandal, eg_*.
-- Icônes de l'interface. 2026-11-09 : la plupart viennent de la bibliothèque Stud-UI (1022 icônes cartoon « 1st Outline », MIT, hébergées sur Roblox ; catalogue dans
-- .claude/skills/stud-ui-clean-roblox/references/icon-catalog.md). Restent nos propres images (tools/icons/make_icons.py) pour ce que Stud-UI n'a pas : amphora, net, arrow_white. frame = trophée (vitrines), bell = bouclier (alarme).
-- Pour changer une icône : régénérer le PNG, le téléverser (outil upload_image), remplacer l'identifiant ici. Aucun identifiant en dur dans les écrans : toujours `Icons.get(nom)`.

local Icons = {}

Icons.Ids = {
	scarab = "rbxassetid://110785960241174",
	gangue = "rbxassetid://99568800667131",
	pick = "rbxassetid://75583292386727",
	museum = "rbxassetid://124048170680443",
	close = "rbxassetid://125317557457401",
	brush = "rbxassetid://124388375336087",
	coin = "rbxassetid://106645952370955",
	gem = "rbxassetid://130709234198153",
	bell = "rbxassetid://132478931745935",
	bag = "rbxassetid://77667501509219",
	chest = "rbxassetid://92964528375190",
	book = "rbxassetid://118805192482504",
	gift = "rbxassetid://117481399750713",
	rebirth = "rbxassetid://132049221164084",
	bolt = "rbxassetid://109415343551002",
	crown = "rbxassetid://111036609790268",
	ticket = "rbxassetid://73475701619705",
	star = "rbxassetid://132642896976693",
	frame = "rbxassetid://75358004609618",
	flask = "rbxassetid://93708303235889",
	clover = "rbxassetid://94330597102762",
	arrow_up = "rbxassetid://106778586466062",
	arrow_white = "rbxassetid://84270964379323",
	check = "rbxassetid://122250002083405",
	lock = "rbxassetid://126405350039801",
	person = "rbxassetid://132502445461540",
	friends = "rbxassetid://94891235368675",
	question = "rbxassetid://118347999846357",
	amphora = "rbxassetid://72644643183975",
	home = "rbxassetid://124048170680443",
	net = "rbxassetid://94377645431540",
	chest_choice = "rbxassetid://132367734201670", -- caisse « Aile au choix » (violette, étoile)
	clock = "rbxassetid://122606451030458", -- Stud-UI « Golden Clock 1st Outline » : revenu hors ligne, durées
	coins_s = "rbxassetid://106645952370955", -- pile de pièces
	coins_m = "rbxassetid://106645952370955", -- sac de pièces
	coins_l = "rbxassetid://106645952370955", -- coffre qui déborde de pièces
	sword = "rbxassetid://96528712615187", -- Stud-UI « Sword 1st Outline » : bouton Pouvoir du combat
	shoe = "rbxassetid://127637075560740", -- Stud-UI « Blue Shoe 1st Outline » : bouton Esquive
	teleporter = "rbxassetid://94460672023499", -- Stud-UI « Teleporter 1st Outline » : bouton Quitter la Fouille
	-- Fouilles (2026-12-27, tools/blender/ui_icons_digs.py) : une version par Fouille, choisie par Config/DigLooks.
	dig_sword = "rbxassetid://96528712615187",
	dig_khopesh = "rbxassetid://103580198569705",
	dig_macuahuitl = "rbxassetid://116626925531230",
	dig_serpent = "rbxassetid://120686365543549",
	dig_calendar = "rbxassetid://112871623594716",
	dig_boot = "rbxassetid://127637075560740",
	dig_sandal = "rbxassetid://139405258968564",
	dig_ghost = "rbxassetid://119591902887550",
	dig_anubis = "rbxassetid://87669995849366",
	dig_painting = "rbxassetid://75358004609618",
	dig_sarco = "rbxassetid://137240194072477",
	eg_ankh = "rbxassetid://79178453727642", -- thème Égypte : rendus 3D Blender (ui_icons.py)
	eg_eye = "rbxassetid://77638878082762",
	eg_scarab = "rbxassetid://110785960241174",
	eg_pyramid = "rbxassetid://140525841168978",
	tile_hiero = "rbxassetid://105480520505018", -- bande de hiéroglyphes 128 x 32 (assets/ui/tiles/hiero.png)
	tile_sandstone = "rbxassetid://80261266967872", -- joints de briques de grès 64 x 64
	tile_stripe = "rbxassetid://107468568447000", -- rayures diagonales 64 x 64 (assets/ui/tiles/stripe.png), motif du thème Classique
	tile_diamond = "rbxassetid://129904715666100", -- losanges 64 x 64 (diamond.png), motif des éléments mis en valeur
	frame_corner = "rbxassetid://99978359232437", -- feuilles d'or et rubis des coins de fenêtre (2026-12-27)
	stud_tile = "rbxassetid://119250364881458", -- motif de studs 56 x 56 (assets/ui/tiles/stud.png), filigrane des boutons et bandeaux Stud
} :: { [string]: string }

-- Image d'une icône ("" si le nom est inconnu : l'écran affiche alors un cadre vide plutôt que de planter).
function Icons.get(name: string): string
	return Icons.Ids[name] or ""
end

return Icons
