# AGENTS.md — rules for AI agents working on this repository

The addons here are written by AI; the maintainer tests them in the game. These are the
conventions of the pack. Follow them so the addons keep behaving the same way.

## The client

- WoW **Forever** client, `## Interface: 16001`, the mainline UI (Blizzard_Menu, LargeSideTabButtonTemplate...), Lua 5.1.
- A Lua chunk may have at most **200 locals** in one function (the main chunk too). Large files are near it: prefer fields of an existing table to new top-level locals.
- **Secret values:** in instances and in chat lockdown the game hides some values from addons
  (`issecretvalue(x)` is true). They cannot be compared, used as table keys or printed. Check with
  `issecretvalue` (guarded: `if issecretvalue and issecretvalue(x)`) before using IDs, GUIDs, names
  and prefixes from events.
- **Taint:** never write into Blizzard tables or frames' fields; hook with `hooksecurefunc` / `HookScript`.
  Protected things (secure buttons, their parents) cannot be shown, hidden or moved in combat:
  check `InCombatLockdown()` and do it after `PLAYER_REGEN_ENABLED`.
- `GetRealmName()` is empty since 2026-11-22. **Character key = name + surname**:
  `name .. CHARACTERNAME_SURNAME_SEPARATOR .. surname` (from `Constants.CharacterNameSeparatorConsts`,
  fallback `" "`). Never `name-realm`.

## Each addon

- One folder, one `.lua` file (plus `.toc` and `README.md`), works **on its own**. Other addons
  (PetynkAddons, Auctionator, Syndicator, Questie, TomTom...) are optional: list them in
  `## OptionalDeps` and check they exist before use (`if PetynkAddons and PetynkAddons.AddTab then`).
- Code and comments in plain English, short sentences, written for a reader who is not a programmer.
  Keep the style of the surrounding code; small diffs.
- Every addon has the **version notice**: an addon message prefix (at most 16 characters) and one chat line
  when someone in the guild or group has a newer version. Copy the block from an existing addon.
- Versions (`## Version`) are bumped only when the maintainer decides on a release.
- New addon: add it to the table in the root `README.md`, to `PetynkAddons` (`ADDONS` list and its README),
  and a screenshot to `docs/<Addon>/`.

## Shared patterns (copied between addons, keep the copies the same)

- **Trackers** (CooldownTracker, CustomCounter, KillCounter, RestedTracker): the same skeleton
  (top bar, optional window frame with gear and X, `FitCorners`, Alt + drag with the `moving` flag
  and `StopMove()` when Alt is let go, `PetynkAddons.AddTracker`, `PetynkAddons.TrackerChanged()`
  after the Frame box). **A fix in one tracker must go into all four.** BuffChecker shares the window
  frame and Alt + drag.
- **/paf tabs:** `PetynkAddons.AddTab{ key, name, title, frame, width, height, insetTop }`, open with
  `PetynkAddons.ShowTab(key, show)`. Without PetynkAddons the addon shows its own window.
- **Auction house side tabs** (CraftProfit, WritFinder, ItemWorth): LibAHTab when present, otherwise
  the shared `AuctionHouseFrameTabSideBar` code (`PlaceSideTabs` / `MakeSideTab`), the same in each.
- **Auction house scans:** each scan is a new table; delayed callbacks keep `local this = scan` and
  check `scan == this`. A result line with price 0 is "not loaded yet", not a price.
- Saved data: one `SavedVariables` table per addon, filled with defaults on `ADDON_LOADED`; a first
  install (table `nil`) must not run migrations of old data.

## Before handing a change over

- `luac5.1 -p <file>.lua` for every changed Lua file (Lua 5.1 like the game; it also catches the 200-locals limit). Plain `luac` may be a newer Lua that accepts syntax the game does not.
- The maintainer tests in the game; commit only after the maintainer confirms it works, one commit per addon
  or per shared fix, message `Area: what and why`.
- This repository is **public**: no character names, account data or private paths in code,
  docs or screenshots.
