# Acoplao!! — agent guide

World of Warcraft addon: moves the addon buttons of the minimap to a Mac-style dock with magnification.
Siblings with the same conventions under `D:\Source\WowAddons\`: `Aggreao`, `Completao`, `Embolsao`, `Emboscao`, `Fabrikao`...
Developed on WoW Forever first; the TOC also lists Retail, TBC Anniversary and Classic Era (untested there).

## How to work with the maintainer

- **Chat in Spanish from Spain** ("tú", never voseo). **Everything committed is in English**; Spanish only in the
  esES/esMX table of `Localization/Locale.lua` and the esES/esMX TOC notes.
- Windows machine. Merging to `master` and releasing only happen when the maintainer asks.

## Layout

- `Acoplao.lua` — events, when to scan, `/acoplao`
- `Modules/Settings/Settings.lua` — `ns.db` = `AcoplaoDB`, account-wide
- `Modules/Dock/Layout.lua` — the magnification geometry, no frames
- `Modules/Dock/Styles.lua` — the other styles (radial, fan, chest, minimap, portal): places and paths, no frames
- `Bindings.xml` — the key that opens the icons around the mouse (loaded by the game, not listed in the TOC)
- `Modules/Dock/Finder.lua` — which children of the minimap are addon buttons
- `Modules/Dock/Skin.lua` — the rounded-square look, reversible
- `Modules/Dock/Dock.lua` — frames, taking and giving back buttons, animation, dragging
- `Modules/UI/Launchers.lua` — the minimap button and the loose icon that open the floating bar
- `Modules/UI/Preferences.lua`
- `Icons/` — artwork, 128x128 32-bit TGA: `Acoplao` is the full emblem, `Minimap` only its A, readable at 21 px
- `Media/*.tga` — drawn by `lua tools/textures.lua`; edit the script, not the files; `Media/*.ogg` by `sh tools/sounds.sh`

## Things to keep

- Sizes are computed from the **resting** positions, never from the magnified ones; otherwise the icons tremble.
- The dock never takes protected frames: it would become protected itself and couldn't be animated in combat.
- `hooksecurefunc` hooks can't be removed: each one checks that the button is still in the dock.
- `OnUpdate` only runs while the bar is open or something is moving (tests check it).
- LibDBIcon fixes the strata and level of its buttons: unfix them before setting ours, or they end up behind the plate.
- A closed bar is transparent with the mouse disabled; never hide its buttons: addon menus close when their button hides.
- What `adopt` / `Skin_Apply` change, `release` / `Skin_Remove` must put back.

## CurseForge

- The page text is `CURSEFORGE_DESCRIPTION.md`, pasted by hand; its logo is `images/icon.png`.
- `images/screencaps/` (a GIF per style, `preferences.png`) goes to `https://media.joanvilarino.online/acoplao/images/screencaps/`
  with `.github/workflows/sync-media.yml`, on a push to master touching it. Secret `ACOPLAO_MEDIA_SSH_KEY`: the key of
  `acoplao-deploy` on the maintainer's VPS, a user that can only rrsync into `/srv/embolsao-media/acoplao`.
- Release: `.github/workflows/release.yml`, run by hand on a tag; needs `CF_API_KEY` in the `release` environment and
  `X-Curse-Project-ID` in the TOC.

## Commands (repo root)

```powershell
lua test/busted.lua
luacheck -q -- Acoplao.lua Localization Modules Acoplao.test.lua test setupTests.lua
robocopy . "D:\Games\World of Warcraft\_forever_\Interface\AddOns\Acoplao" *.lua *.toc *.tga *.ogg *.xml /S /PURGE /XD test tools images .github .git .claude /XF *.test.lua setupTests.lua
```
