--!strict

-- Contrat client/serveur : la liste exacte des RemoteEvents. Aucun nom en dur ailleurs.
-- Le client n'envoie que des intentions ; tout ce qu'il envoie est validé par le serveur.
-- Pièces et revenu ne passent pas par un Remote : le serveur les écrit en attributs du joueur
-- (Player:GetAttribute("Coins") / ("IncomePerSecond")).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FOLDER_NAME = "Remotes"

local Remotes = {}

Remotes.Names = {
	-- Client -> serveur
	BuyRelic = "BuyRelic", -- (relicId: string) intention d'achat d'une relique du tapis
	StealBegin = "StealBegin", -- (victimUserId: number, slot: number) début du maintien devant une vitrine
	StealCommit = "StealCommit", -- () fin du maintien : le serveur vérifie la durée et revalide tout
	StealCancel = "StealCancel", -- () maintien relâché avant la fin
	UseNet = "UseNet", -- () la victime lance son filet sur le voleur (le serveur contrôle distance et cadence)
	ActivateAlarm = "ActivateAlarm", -- () active l'alarme (gratuite si rechargée, sinon payante)
	UpgradeDefense = "UpgradeDefense", -- (track: "net" | "alarm") améliore la sécurité d'un niveau, payé en pièces (le serveur décide du niveau, du prix, de la cadence)
	SellRelic = "SellRelic", -- (slot: number, itemId: string) vendre la relique posée dans cette vitrine (le serveur décide de tout)
	MoveRelic = "MoveRelic", -- (slot: number, itemId: string) déplacer la relique de ce socle vers un coffre (ou l'en sortir) ; le serveur choisit la destination
	RequestRebirth = "RequestRebirth", -- () demande de Rebirth (le serveur vérifie le seuil, l'état du joueur et applique le reset)
	UiOpened = "UiOpened", -- (name: string) une fenêtre vient de s'ouvrir : mesure seulement (liste blanche Config/Funnels)
	TutorialSkip = "TutorialSkip", -- () sauter l'étape COURANTE du tutoriel (une seule ; le serveur seul valide les étapes)
	TutorialAction = "TutorialAction", -- (action: string) le joueur a ouvert un écran ou touché « Compris » (le serveur ne retient que les actions de Tutorial.ClientActions)
	TutorialDummy = "TutorialDummy", -- (action: "begin" | "commit" | "cancel") vol d'entraînement du mannequin (le serveur vérifie tout)
	TutorialHintSeen = "TutorialHintSeen", -- (hintId: string) une astuce a été affichée (le serveur vérifie l'identifiant)
	CombatPower = "CombatPower", -- () utiliser le pouvoir de relique (le serveur vérifie expédition, état, délai, portée)
	CombatDodge = "CombatDodge", -- () esquiver (le serveur choisit la direction, la distance, applique le délai et fait le déplacement)
	ExpeditionJoin = "ExpeditionJoin", -- (mode: "solo" | "queue" | "tutorial", digId: string) demande à partir en expédition (le serveur vérifie la Fouille et son Aile, le droit, le délai)
	ExpeditionLeave = "ExpeditionLeave", -- () quitte la file d'attente
	ExpeditionExit = "ExpeditionExit", -- () les cartes de fin sont retournées : ramène-moi au musée (le serveur le fait de toute façon après Labyrinth.EndStaySeconds)
	ExpeditionAbandon = "ExpeditionAbandon", -- () abandonne la Fouille EN COURS : le joueur rentre chez lui, l'expédition compte pour lui (délai de la Faille), comme un KO non relevé
	CrateBuy = "CrateBuy", -- (crateId: string, count: number) acheter des caisses avec des Fragments (le serveur vérifie le prix, le stock, le plafond)
	CrateOpen = "CrateOpen", -- (crateId: string, count: number, wingId: string?) ouvrir des caisses du stock (le serveur tire, pose les reliques, met en réserve si besoin) ; wingId ne sert qu'à la caisse « Aile au choix » : le serveur vérifie que l'Aile est activée et débloquée
	CrateResult = "CrateResult", -- (crateId, { {itemId, mutationId, rarityId, placed} }) résultat d'une ouverture, au joueur concerné
	RewardSummary = "RewardSummary", -- ({ outcome, base, bonus, converted, crate, gangue, painting }) récompense d'une expédition (déjà versée), au joueur concerné : Fragments de base, bonus des coffres, Fragments à la place d'une caisse, caisse obtenue
	ShopBuy = "ShopBuy", -- (kind: "pass" | "pack", id: string) demande d'ouvrir la fenêtre d'achat Roblox d'un article de la boutique (le serveur vérifie l'article, l'identifiant Roblox et la possession)
	SeasonClaim = "SeasonClaim", -- (track: "free" | "premium", tier: number) réclamer la récompense d'un palier du Pass de Saison (le serveur vérifie tout)
	PlayGiftClaim = "PlayGiftClaim", -- () prendre le cadeau de jeu suivant (le serveur vérifie le temps joué aujourd'hui et l'ordre)
	NewYearClaim = "NewYearClaim", -- () prendre le palier suivant de la Route de Minuit (le serveur vérifie les points et l'ordre)
	NightAction = "NightAction", -- ("notify"? : la demande de notifications vient de se fermer) sinon poser ou ouvrir sa Gangue de nuit : le serveur sait lequel des deux (il vérifie le musée et l'heure)
	CodeRedeem = "CodeRedeem", -- (code: string) utiliser un code cadeau (le serveur vérifie le code, la limite globale et une fois par joueur)
	DailyClaim = "DailyClaim", -- () réclamer la récompense de connexion du jour (le serveur vérifie le jour UTC, le jour du cycle et que rien n'a déjà été réclamé)
	QuestClaim = "QuestClaim", -- (index: number) réclamer la récompense d'une quête quotidienne terminée (le serveur vérifie l'indice, la progression et que rien n'a déjà été réclamé)
	QuestClaimBonus = "QuestClaimBonus", -- () réclamer le bonus du jour (des Fragments) quand les 3 quêtes sont réclamées
	GoHome = "GoHome", -- () téléportation vers son musée (bouton « Maison »)
	RequestSnapshot = "RequestSnapshot", -- () le client est prêt et demande l'état du tapis (un push à l'arrivée serait perdu)
	-- Serveur -> client
	DodgeStart = "DodgeStart", -- (dirX, dirZ, distance, duration) l'esquive est accordée : le client joue l'élan (le serveur a décidé direction, distance et durée, et vérifiera le résultat)
	CombatHit = "CombatHit", -- (attackerUserId, kind: "swing" | "power", pickaxeLevel, { { id, amount } }) un coup vient d'être donné, aux joueurs du groupe ; affichage seulement (geste, impact, chiffres)
	EnemySnapshot = "EnemySnapshot", -- ({ {id, type, x, y, z, yaw, hp, windup} }) instantané des ennemis de son expédition, 10 Hz, aux joueurs du groupe
	ConveyorSnapshot = "ConveyorSnapshot", -- ({ {id, itemId, mutationId, spawnTime} }) réponse à RequestSnapshot
	RelicSpawned = "RelicSpawned", -- ({id, itemId, mutationId, spawnTime}) à tous
	RelicTaken = "RelicTaken", -- (relicId: string, takerUserId: number) à tous
	Announce = "Announce", -- ({itemId, mutationId}) à tous : une relique Divine ou Secrète vient d'apparaître
	LabyrinthMap = "LabyrinthMap", -- ({ cols, rows, ox, oz, pitchX, pitchZ, cells = { {c, r, k, cl, ex = { {c, r, fermée?} } } }, boss? }) plan DÉCOUVERT du labyrinthe, aux joueurs du groupe
	Notify = "Notify", -- (key: string) clé de traduction, au joueur concerné
	DigIntro = "DigIntro", -- (digId: string) au joueur, au début de SA première Fouille de cette Aile : écran qui explique quoi faire
	RelicBought = "RelicBought", -- ({ itemId, mutationId, newCodex, newRarity }) à l'ACHETEUR : retour de l'achat (son, message, première fois) ; affichage seulement
	RebirthDone = "RebirthDone", -- ({ level, slots, incomeBonus, titleId? }) au joueur qui vient de faire un Rebirth : écran de célébration ; affichage seulement
	-- Gouffre (refonte 2026-12-19). Le client n'envoie que des intentions ; la forme vient de la graine, le butin du serveur.
	PitHit = "PitHit", -- (x: number, y: number, z: number) un coup de pioche sur le bloc de cette case (le serveur vérifie case, exposition, portée, cadence, niveau)
	PitDeposit = "PitDeposit", -- () vider le sac dans l'Atelier (le joueur doit être dans son musée)
	PitBuy = "PitBuy", -- (kind: "pickaxe" | "backpack" | "table" | "speed") acheter le niveau suivant (le serveur décide du prix)
	PitDynamite = "PitDynamite", -- () utiliser une dynamite achetée, là où je suis (le serveur choisit les blocs et décide du butin)
	PitWing = "PitWing", -- (wingId: string) choisir l'Aile des reliques de ses Gangues (une Aile débloquée, un changement par heure)
	PitRequest = "PitRequest", -- () le client est prêt : demande l'état du Gouffre et de ses Gangues
	PitState = "PitState", -- ({ site, seed, broken = { "x,y,z" }, rubble = { "x,y,z" }, reached, tombOpen }) état du Gouffre, à un joueur (réponse) ou à tous (nouvelle graine)
	PitBroken = "PitBroken", -- ({ "x,y,z" }, byUserId, reached) blocs cassés, à tous ; reached = blocs du Noyau cassés (panneau de la porte)
	PitRefill = "PitRefill", -- ({ "x,y,z" }) cases remplies par les éboulis (Pit.Rubble), à tous : blocs ordinaires
	PitLoot = "PitLoot", -- ({ coins, fragments, size?, bagFull? }) butin d'un bloc, au joueur concerné ; affichage seulement
	PitMine = "PitMine", -- ({ pickaxe, backpack, tables, speed, gangues = PitData.publicView }) état personnel, au joueur concerné
	RestoreReveal = "RestoreReveal", -- ({ itemId, mutationId?, rarityId, known? : déjà possédée, pas de carte }) une Gangue restaurée vient d'entrer au musée : la révélation
	-- Échange (refonte 2026-12-19). Le serveur revalide tout au moment de l'échange (atomique, sans yield).
	TradeRequest = "TradeRequest", -- (targetUserId: number) proposer un échange
	TradeRespond = "TradeRespond", -- (accept: boolean) répondre à la proposition reçue
	TradeOffer = "TradeOffer", -- (relicIds: { string }) changer son offre (annule les confirmations)
	TradeConfirm = "TradeConfirm", -- () confirmer (refusé pendant le délai)
	TradeCancel = "TradeCancel", -- () fermer l'échange
	TradeIncoming = "TradeIncoming", -- (fromName: string, fromUserId: number, seconds: number) au joueur invité
	TradeState = "TradeState", -- ({ partner, partnerUserId, mine, theirs, myRelics, readyAt, confirmed }) aux deux joueurs ; nil = échange fermé
	-- Clubs (2027-01-01). Le serveur revalide tout dans le Club sauvegardé.
	ClubAction = "ClubAction", -- (action, ...) "create" (nom, tag, ouvert), "join" (id), "leave", "kick" (userId), "setOpen" (ouvert), "invite" (userId), "claim", "list"
	ClubState = "ClubState", -- ({ id, name, tag, owner, open, members = { { userId, blocks, joined } }, blocks, claimed, claimable, endsAt }) son Club ; nil = aucun
	ClubList = "ClubList", -- ({ { id, name, tag, members, blocks } }) Clubs ouverts, réponse à "list"
	ClubInvite = "ClubInvite", -- (clubId, name, tag, fromName, seconds) au joueur invité
	-- Marché du serveur (refonte 2026-12-19). Le serveur revalide tout à l'achat.
	MarketList = "MarketList", -- (slot: number, price: number) mettre en vente la relique de cette vitrine
	MarketCancel = "MarketCancel", -- (listingId: string) retirer son annonce
	MarketBuy = "MarketBuy", -- (listingId: string) acheter
	MarketRequest = "MarketRequest", -- () redemander la liste
	MarketState = "MarketState", -- ({ { id, seller, sellerUserId, relicId, itemId, mutationId, price } }) à tous les joueurs
	-- Réserve (2026-12-22). Le serveur revalide tout ; une action = une écriture sans yield.
	ReserveStore = "ReserveStore", -- (slot: number, itemId: string) ranger dans la Réserve la relique de cette vitrine (ou de ce coffre)
	ReserveExpose = "ReserveExpose", -- (entryId: string, slot: number?) exposer cette entrée : vitrine libre, ou ÉCHANGE avec la relique de `slot`
	ReserveSell = "ReserveSell", -- (entryId: string, itemId: string) vendre cette entrée de la Réserve
	Milestone = "Milestone", -- (kind: string, a: any, b: any) palier atteint (ex. "codexSet", ailes, bonus) : message de félicitation ; affichage seulement
}

-- Serveur uniquement : crée les RemoteEvents au démarrage.
function Remotes.create()
	assert(RunService:IsServer(), "Remotes.create ne s'appelle que côté serveur")
	if ReplicatedStorage:FindFirstChild(FOLDER_NAME) then
		return -- déjà créé : pas de doublon
	end
	local folder = Instance.new("Folder")
	folder.Name = FOLDER_NAME
	for _, name in Remotes.Names do
		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = folder
	end
	folder.Parent = ReplicatedStorage
end

-- Serveur et client : récupère un RemoteEvent (attend sa création côté client).
function Remotes.get(name: string): RemoteEvent
	local folder = ReplicatedStorage:WaitForChild(FOLDER_NAME, 30)
	assert(folder, `Remotes: dossier {FOLDER_NAME} introuvable (Remotes.create appelé ?)`)
	local remote = folder:WaitForChild(name, 30)
	assert(remote, `Remotes: RemoteEvent {name} introuvable`)
	return remote :: RemoteEvent
end

return Remotes
