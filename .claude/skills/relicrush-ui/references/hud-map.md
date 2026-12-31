# HUD map (measured in Play, 2026-12-20, HUD cleanup the same day: Security button and 4 upgrade buttons moved into the Upgrades page; viewport 1914 x 812, inside DeviceSafeInsets)

Update this file each time a screen takes a zone. Positions are AbsolutePosition / AbsoluteSize
in pixels on desktop; on phone everything is scaled by UIScale, so keep the same relative zones.

## Taken zones

| Zone | Element (ScreenGui → child) | Position / size | DisplayOrder |
| --- | --- | --- | --- |
| Top left | DefenseHud → AlarmButton (only during the Night of Thieves + its 1-min warning, or while a shield runs: `HeistRules.alarmUseful`) | 12,6 · 140x40 | 11 |
| Top right | RelicRushHUD → Hud (coins + income/s) | right edge (`BaseUI.hugRight`: every element of the right side uses it, 2026-12-27) · 123x48 | 5 |
| Top centre (stack) | TutorialGui (bubble, Well done), TutorialHints, EventGui, HeistGui, TombGui, FeedbackGui → Pop, EventGui → FriendToast: see "Top stack" below | centre | 8 / 12 / 500 |
| Right, under the coins (theft) | DefenseHud → NetHolder.NetButton (« FILET ! », 180x84, UIScale width/1100 ≥ 0.68, only while a theft against you runs; takes the Pit column's place: PitUI hides the Column on the local attribute NetShown, 2026-12-22) | right edge (hugRight), top 90 | - |
| Right, under the coins | PitGui → Column (friend chip, Bag, Upgrades, Deposit when the bag is not empty, Workshop), top at y 90, kit buttons (Bag is a real button since 2026-12-27: blue, red when full) | right · 180x222, UIScale min(height fit, width/1100 ≥ 0.68) | 6 |
| Bottom left (stack) | HomeGui → HomeHolder.Home (bottom `BaseUI.leftStackBottom()`: -150 on Touch, -110 otherwise, 2026-12-22: it sat on the joystick on phone; every stack button uses it), InviteGui → InviteHolder.Invite (above it), GiftsGui → GiftsHolder.GiftsButton (« Cadeaux », order 3, ONE button for the daily gift, the play gifts and the New Year road since 2026-12-28: badge = number ready, small and quiet when nothing waits; opens the « CADEAUX » window, one card per source); CrateGui → CratesHolder.CratesButton (« Caisses (n) », only when a crate is unopened, above everything shown in the stack, 2026-12-27). The Market has NO HUD button: it opens from its counter in the Services museum | 12 · 150x44 kit buttons, holder UIScale width/1100 ≥ 0.68 | 5 / 17 |
| Centre | CodeGui → Dim (« CODES CADEAUX », 480x232), opened by the green « Codes » button at the end of the Shop tab bar (ShopUI → Tabs.OpenCodes; next to it the blue « Bug/Idée » button, Tabs.ReportBug, opens the Roblox feedback prompt; the bar is now full); no HUD button any more (2026-12-22, « too many buttons ») | centre | 16 |
| Bottom centre | RelicRushHUD → BuyButton, only when a conveyor relic is targeted | bottom -16 · 136x34 | 5 |
| Bottom centre | ToastGui → Toast (messages such as "Too far"): bottom -80, 240-420 x 34; on the Buy row (bottom -14) while the relic card shows; under the guide arrow (y 118) in a run. Never at the top: the character is in the middle of the screen | 500 |
| Bottom centre | Roblox hotbar (CoreGui Backpack, 2026-12-29, owner's choice: the native one): 60 px slots, bottom 70 px, drawn OVER our screens. `HotbarUI` hides it only behind a window, a `cover` moment, the welcome card, in a run, and on phone while the buy card shows (on a tall screen the card moves up). Never for a small top message: it blinked and the owner hated it. Not visible in MCP captures: read `CoreGui.RobloxGui.Backpack.Hotbar` | - |
| Bottom right | Roblox touch jump button (phone) | keep free | - |
| Centre | PitWingGui → Dim (« AILE DU GOUFFRE », 520x280, one tile per unlocked wing; opened by the Wing Altar in the world, at the edge of the Pit (PitAltarView, key F), shown from 2 unlocked wings; no HUD button any more, 2026-12-22). Rebuild buttons only on real state changes, never every second (a click between down and up is lost) | centre | 16 |
| Centre | BagGui → Dim (« CONTENU DU SAC », 560x260, 4 tiles by Gangue size; opened by the « Sac 3/5 » button of the Pit column). Short window titles get hidden by the centred icon: use 2+ words | centre | 16 |
| Right, left of the Pit column | "Quest ready" badge (QuestBadgeGui, 64 px, 188 px left of the right edge, y 90), below every window | top right | 6 |
| Centre | Windows / modals (centred on the WHOLE screen, same 12 px margin top and bottom, icon included; `options.height` must cover the content, e.g. Rift 496) (Shop, Catalogue, Season, Daily, Quest, Rebirth, Reserve, MyRelics, Upgrades, Security, Rift, Market, Trade): all `BaseUI.window`, fitted under the top bar | centre | 16-17 |
| Centre | WelcomeBackGui, TutorialGui → Welcome | centre | 8-19 |
| Full screen, short | GuideGui → 4 veils around the lit REAL button, Ring, Bubble 250x84, Later 130x40 (`client/Guide`, beginners only, 2026-12-31). A HUD button of `Config/Guide` sets its visibility from `Guide.shown(id)` | next to the button | 30 |
| Top stack, order -1 | GoalGui → Goal, 340x50 (scale width/1100 ≥ 0.84): the 5 early goals after the tutorial, then only « Night Gangue ready » (2026-12-31). Tap = go there. Never with the tutorial bubble; the « Objectif » line under the coins and calm hints wait until the goals end | top centre | 8 |
| Centre + world | NightGui → card « À DEMAIN ! » 480x336, once per account; the Night Gangue stand is in the player's museum (NightView, prompt drawn by DigPromptUI). No HUD button | centre | 17 |
| Centre + top stack | NewYearGui → window « ROUTE DE MINUIT » 690x362, panel "newYear". Compact countdown line in the top stack (order 2, 220x36; EventGui → Banner also shrinks to one 250x36 line after 7 s), giant countdown and greeting above the Pit (NewYearShow, 3D parts); same text on screen in NewYearBigGui only from the museums, the Pit or with a window open | 16 / 7 / 480 |
| Whole screen | FilmGui (midnight film, 84 s, NewYearFilm): hides every other ScreenGui while it plays; no skip button (owner's choice). Local attribute `Film` = "hall" / "stage" while playing. Replay button at the top right of the « ROUTE DE MINUIT » window | centre | 1000 |
| Centre + world | TradeGui → window « ÉCHANGE » 768x442 (inventory left, both offers right, DisplayOrder 20), opened by the « Échanger » round button near another player (TradePrompt, key T, drawn by DigPromptUI); no HUD button. Invitation: TradeInviteGui → Invite, 560x78 in the top stack (order 5.5). Feature off until 2027-01-03 | centre | 20 / 8 |
| Run only | CombatGui (Power 1520,460; Dodge 1424,520; AbandonHolder bottom centre -12, 230x44 labelled pill « Quitter la Fouille » / « Appuie encore pour quitter », 2026-12-22) | - | 6 |

## Top stack and one-at-a-time moments (`client/ScreenFlow`, 2026-12-20)

- Top centre is a STACK, not fixed rows: `ScreenFlow.stack(element, order)` places each visible element under the previous one
  (8 px from the top, 6 px gap). On the coins row when everything fits between the Roblox buttons and the coins, below the Roblox buttons otherwise (2026-12-27). Orders: 0 tutorial "Well done" / hint, 1 tutorial bubble, 2 event, 3 Night of Thieves,
  4 Tomb, 4.2 Core Fervor chip (TombGui → Fervor, 34 px night pill, 2026-12-21: Frame with gradient + child Label, never a gradient on a TextLabel: it tints the text), 4.5 Tomb team (TombGui → Team: "Tomb of the Pharaohs - 2/4 - leaving in 12 s" + Leave, only while queued at the Tomb door), 5 buy/steal feedback, 6 friend bonus message. A new top element joins the stack; never give it a fixed Y.
  Attribute `FlowFree = true` takes an element out (tutorial bubble at the bottom during the Rift, toast in a run).
- Moments go ONE AT A TIME through `ScreenFlow.show(kind, open(done), {priority, maxWait, replace, cover})`:
  Workshop reveal and crate reveal (4, cover), welcome back, daily auto-open and the first-Dig explanation of a wing (DigIntroGui, 3, cover, Got it locked 6 s) (3, cover), feedback (2, max 4 s, replace),
  tutorial "Well done" (1), hints (0). The daily auto-open also waits until no window is open (`BaseUI.anyPanelOpen`, `BaseUI.panelsChanged`). The tutorial bubble hides while a moment shows; `cover` moves the top stack off screen.
  A new popup that appears on its own (not on a click) must be a moment.
  The bottom toast (ToastGui) is disabled while a moment shows, so it never covers a window.

## Pit column: Dynamite (2026-12-22)

- PitGui → Column → Dynamite (order 5, under "Refine all", above the Workshop line): only within 50 studs of the Pit, if the player owns one
  or may buy one. Opens DynamiteGui (window 660x380, DisplayOrder 16, panel "dynamite"): use, buy, odds per depth.

## Known overlaps to watch

- Fixed since the top stack: toast vs Heist/Tomb banners, tutorial box vs Heist chip.
- On a short phone, a full stack (tutorial + event + Heist + Tomb + feedback + toast) can reach mid-screen: rare, check if a new
  persistent banner is added.

## Free zones

- Left middle (x 12, y ≈ 110-540): free, good for a vertical stack of round side buttons.
- Bottom centre left/right of BuyButton: free for 1-2 context buttons (same height).
- Right, under the Pit column (y > 560): free but close to the touch jump button on phone:
  check the simulator.

## DisplayOrder ladder

5 HUD · 6 gameplay columns · 7 events · 8 banners/tutorial · 10-12 crates, feedback ·
16-17 windows · 19 welcome back · 500 toasts. A new window uses 16; a modal on top of a window 17.

## Style rules (audit 2026-12-20)

- Fonts: GothamBlack (titles, buttons, banners), GothamBold / GothamMedium (body). No Antique, FredokaOne or other display font.
- Windows: `BaseUI.window` only; the title stays in accented capitals even when a screen rewrites it.
- Buttons: `BaseUI.skinButton` only (no flat TextButton with UICorner + UIStroke).
- Banners and pills: night background (`PARCH` → `PARCH_LIGHT` gradient), `OUTLINE` stroke 3, `TEXT` colour. No sand cartouche.
- Run screens build with `EgyptUI.Colors` (retinted by the dig theme): take kit colours from `BaseUI.Colors` (local `K`), because the Egypt palette has no PARCH, OUTLINE, SEPIA or INK_SOFT.

## Fewer HUD buttons (owner's rule, 2026-12-22)

- The owner finds the HUD too busy. A new feature gets an object in the world first (counter in the Services museum = a line in `PlatesView.PLATES` +
  `tools/studio/build_hub_booths.luau`, or an altar like `PitAltarView`), or a place inside an existing window. Permanent HUD buttons: Home, Invite, Upgrades.
## Gamepad (2026-12-23)

- A new window needs NO gamepad code if its backdrop is named `Dim` and its cross `Close` (`Gamepad.luau` selects, confines, closes with B).
  If closing has its own rule (lock, cancel), set `GamepadKeepOpen = true` on the backdrop.
- A new HUD action: add its key in `Config/Controls`, then `Gamepad.button(name, button, key, action, side)` (shows the key image only on gamepad).
- Test: Device Simulator `xbox` + Studio's Controller Emulator (click the pad picture). Keys sent by the keyboard tool count as a keyboard.
