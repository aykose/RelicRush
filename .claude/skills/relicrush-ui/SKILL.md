---
name: relicrush-ui
description: Relic Rush house rules for ANY player-facing UI - new screen, HUD element, banner, button, popup, shop card, BillboardGui/SurfaceGui text, icon change, or restyle. Load it BEFORE writing or changing any file in src/client that builds GUI, and before choosing colors, fonts or icons. It fixes one style (tokens, fonts, components from BaseUI), the free HUD zones, the icon sources, mobile rules and the Play/iPhone check that must pass before saying "done". Takes priority over the generic UI skills in this folder (roblox-ui, roblox-gui, roblox-user-interfaces, stud-ui-clean-roblox), which are only references.
---

# Relic Rush UI rules

One style, one kit, the same checks for every screen. These rules come from
`ROBLOX_STYLE_GUIDE.md` (the owner's guide, it wins on any conflict), the code in
`src/client/BaseUI.luau`, and bugs found in Play. Follow them in this order.

## 0. Before writing anything

1. Read `ROBLOX_STYLE_GUIDE.md` sections 1-3 (rule of the project CLAUDE.md).
2. Read `references/tokens.md` (colors, fonts, sizes) and `references/hud-map.md` (where things already sit).
3. Say in ONE line which BaseUI components the screen will use. If one is missing, add it to
   `BaseUI` (shared kit), never style it locally in the screen.
4. Structural UI decisions (new main menu, new theme, moving the HUD) go through `/conseil` first.

## 1. Non-negotiable

- **Text**: never a raw string. `Locale.get(player.LocaleId, key, ...)`; add the key in EN and FR
  (`Config/LocaleRefonte.luau` for new work). Check the FR text fits: it is ~20 % longer.
- **Server decides**: the UI shows state and sends intents (RemoteEvent). Timers count down from a
  server time (`Workspace:GetServerTimeNow()` + an end time sent by the server), never a local clock.
- **Icons**: `Icons.get(name)` from `Config/Icons.luau` only. No `rbxassetid://` in a screen.
  See `references/icons.md`.
- **Colors**: `BaseUI.Colors` (`C.*`) only, by ROLE (see tokens). A new color = a new named token
  in BaseUI with a comment saying its role.
- **Pure logic out of the UI**: any rule (phase, price, countdown, sorting) goes in `src/shared`
  as a pure function with a Lune test (`tools/lune/tests`), the screen only displays it.
  Example: `PitRules.tombPhase` for `TombUI`.

## 2. Style (current choice: "Déco costaud", 2026-11-08)

Night-blue windows, gold double rule, thick candy buttons gold / turquoise / carnelian, dark
outline on everything. Details and values: `references/tokens.md`.

- Every element: `UICorner` 8-16 px, `UIStroke` 3 px `C.OUTLINE` with
  `ApplyStrokeMode = Border`, vertical `UIGradient` (light top, darker bottom).
- Text on colored fill: white or cream + a text `UIStroke` 2 px (Contextual) in a dark shade of
  the fill. Text on night background: `C.TEXT`; secondary: `C.INK_SOFT`.
- `TextScaled = true` + `UITextSizeConstraint` (MaxTextSize 22-28 for HUD, 40 for titles).
  Long FR names: `BaseUI.fit(label)` instead of TextScaled cuts.
- Buttons: `BaseUI.skinButton(button, kind)` (gives bevel, shine, studs, click juice and sound).
  Never a flat TextButton.
- Windows: `BaseUI.window(...)` (title band, icon disc, red X) or `BaseUI.modal(...)`.
  Register with `BaseUI.bindPanel` so only one panel is open at a time.
- Rarity colors: always from `RelicInfo.getRarity(id).color`, same order everywhere
  (Common grey → ... → Secret). Never re-pick them.
- Banners (event, countdown): copy the pattern of `HeistUI` / `TombUI`
  (one TextLabel, gradient, `UIScale` fit, pop once on phase change).

## 3. Layout and mobile (phone first)

- `ScreenGui`: `ResetOnSpawn = false`, `ZIndexBehavior = Sibling`,
  `ScreenInsets = DeviceSafeInsets` (CoreUISafeInsets for anything near the top-left Roblox
  buttons). Set `DisplayOrder` from the table in `references/hud-map.md`.
- Place a new element only in a FREE zone of `references/hud-map.md`, then update that file.
- Size: Scale or Offset + a `UIScale` driven by screen width
  (`math.clamp(gui.AbsoluteSize.X / 1100, 0.62, 1)`, as in HeistUI). Never only Offset.
- Touch targets >= 44 px after scaling. Nothing under the touch jump button (bottom right) or
  the Roblox top bar.
- Device: `UserInputService.PreferredInput` (Touch / KeyboardAndMouse / Gamepad) and its changed
  signal. Never `TouchEnabled` or `LastInputType`. Key hints: `GetStringForKeyCode`.
- Hide during a Dig run: `BaseUI.hideInExpedition(gui)` unless the screen is for the run.
- Lists: `UIListLayout` / `UIGridLayout` + `UIPadding`; scrolling with
  `AutomaticCanvasSize`. No manual grids.

## 4. Motion and sound

- Open panel: scale 0.8 → 1, `Back`, 0.2-0.25 s, dark backdrop. Close: 0.15 s.
- Button: built into `skinButton` (hover 1.05, press 0.92). Don't redo it.
- Pop once when something changes (phase, reward). Never loop an animation on something that asks
  for no action.
- Sounds: `BaseUI.play(name)` with names from `Config/Sounds`. Click, success, error are distinct.
- Numbers that grow (coins) roll up, they don't jump.

## 5. World UI (BillboardGui / SurfaceGui)

- Billboard: size in studs (`UDim2.fromScale` + `Size` studs), `MaxDistance` set, `AlwaysOnTop`
  only for things the player must find. Same tokens and font as screen UI.
- ProximityPrompt: parent it to an Attachment at EYE height (≈ ground + 4). Roblox hides prompts
  whose parent point is off screen (Rift bug, 2026-12-19).

## 6. Done means checked in Play (all of it)

Run `references/checklist.md`. Short version:

1. `stylua src && selene src` clean, Lune tests pass, luau-lsp errors not above the baseline (61).
2. Play in Studio, reach the screen **as a player** (walk, press the key, click), not by firing
   a remote. Screenshot it.
3. Device Simulator: iPhone (750 x 381 landscape, the smallest) + a tablet. Nothing covers the
   coins, the jump button or another banner. FR text fits.
4. Compare the screenshot with the guide on quality (outline, relief, readability). If it looks
   flat or cheap, iterate before saying done.
5. Console clean (only known warning: asset 203785492).
6. Update `references/hud-map.md` if a zone was taken.
