# HUD map (measured in Play, 2026-12-20, HUD cleanup the same day: Security button and 4 upgrade buttons moved into the Upgrades page; viewport 1914 x 812, inside DeviceSafeInsets)

Update this file each time a screen takes a zone. Positions are AbsolutePosition / AbsoluteSize
in pixels on desktop; on phone everything is scaled by UIScale, so keep the same relative zones.

## Taken zones

| Zone | Element (ScreenGui → child) | Position / size | DisplayOrder |
| --- | --- | --- | --- |
| Top left | DefenseHud → AlarmButton (only during the Night of Thieves + its 1-min warning, or while a shield runs: `HeistRules.alarmUseful`) | 12,6 · 140x40 | 11 |
| Top right | RelicRushHUD → Hud (coins + income/s) | right edge · 166x54 | 5 |
| Top centre, row 1 | HeistGui → Banner (small 300x34 at y 6; big 500x60 at y 64 during warning/Night) | centre | 8 |
| Top centre, row 1 | TutorialHints → step box (≈ y 10-110) | centre | 8 |
| Top centre, row 2 | ToastGui → Toast (messages) | 737,82 · 440x56 | 500 |
| Top centre, row 3 | TombGui → Banner | y 132 · 500x56 | 8 |
| Right, under the coins | PitGui → Column (friend chip, Bag, Upgrades, Deposit when the bag is not empty, Workshop), top at y 100, kit buttons | right · 180x214, UIScale min(height fit, width/1100 ≥ 0.68) | 6 |
| Bottom left (stack) | HomeGui → HomeHolder.Home (bottom -94), InviteGui → InviteHolder.Invite (above it), DailyGui → DailyButton (gift, above Invite, only when a reward waits) | 12 · 150x44 kit buttons, holder UIScale width/1100 ≥ 0.68 | 5 / 17 |
| Bottom centre | RelicRushHUD → BuyButton, only when a conveyor relic is targeted | bottom -16 · 136x34 | 5 |
| Bottom right | Roblox touch jump button (phone) | keep free | - |
| Centre | Windows / modals (Shop, Catalogue, Season, Daily, Quest, Rebirth, Reserve, MyRelics, Upgrades, Security) | centre | 16-17 |
| Centre | WelcomeBackGui, TutorialGui → Welcome | centre | 8-19 |
| Run only | CombatGui (Power 1520,460; Dodge 1424,520; Abandon 800,694) | - | 6 |

## Known overlaps to watch

- Toast (y 82-138) can touch the big Heist banner (y 64-124) and the Tomb banner (y 132-188)
  when they show at the same time. If a new top message is needed, use the Toast, not a 4th row.
- The tutorial step box and the small Heist chip share the top centre.

## Free zones

- Left middle (x 12, y ≈ 110-540): free, good for a vertical stack of round side buttons.
- Bottom centre left/right of BuyButton: free for 1-2 context buttons (same height).
- Right, under the Pit column (y > 560): free but close to the touch jump button on phone:
  check the simulator.

## DisplayOrder ladder

5 HUD · 6 gameplay columns · 7 events · 8 banners/tutorial · 10-12 crates, feedback ·
16-17 windows · 19 welcome back · 500 toasts. A new window uses 16; a modal on top of a window 17.
