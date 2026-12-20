# Checklist before saying a UI is done

Copy this list in the reply and tick it. A screen is not done with one box empty.

## Code
- [ ] No raw text: every string is a Locale key, EN + FR added.
- [ ] No asset id in the screen: `Icons.get`. No RGB in the screen: `C.*` tokens.
- [ ] Buttons skinned with `BaseUI.skinButton`; windows with `BaseUI.window`/`modal` + `bindPanel`.
- [ ] Rules (timers, phases, prices) in `src/shared`, pure, with a Lune test.
- [ ] Timers from server time (`Workspace:GetServerTimeNow()`), not `os.clock()`.
- [ ] `ResetOnSpawn = false`, `ScreenInsets` set, `DisplayOrder` from the ladder in hud-map.md.
- [ ] `BaseUI.hideInExpedition(gui)` unless it is a run screen.
- [ ] Input: `PreferredInput`, not `TouchEnabled`.
- [ ] `stylua src && selene src` clean; `lune run tools/lune/run_tests` OK; luau-lsp <= 61 errors.

## In Play (Studio)
- [ ] Reached as a player would: walk, key, click. Not by firing remotes or teleporting
      (MovementGuard sends the character home).
- [ ] Screenshot taken and looked at: outline, relief, readable text, icon loads.
- [ ] Every state seen: empty, normal, full, locked, error, and each phase of a timer.
- [ ] FR (player LocaleId fr) and EN both fit; long names shrink (`BaseUI.fit`), never cut.
- [ ] Console clean (only the known 203785492 warning).

## Phone (Device Simulator)
- [ ] iPhone landscape 750 x 381: nothing covers coins, jump button, alarm, Pit column, banners.
- [ ] Tablet: not giant (UITextSizeConstraint holds).
- [ ] Touch targets >= 44 px after UIScale.

## After
- [ ] hud-map.md updated if a zone was used.
- [ ] Studio tests still pass (`tools/studio/run_tests.luau`).
- [ ] Note in the vault if a new lesson was learned.
