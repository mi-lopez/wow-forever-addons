# WoW Forever Multibox Addons

Two World of Warcraft addons that make **multiboxing a 5-character team from one PC** practical: one panel on your main shows what every alt needs, alts get unified keybinds and a minimal interface, and each account keeps its own graphics settings.

Built for **WoW Forever** (classic-era content on a modern client, `## Interface: 16001`). Most features use standard modern APIs (`C_QuestLog`, `C_SpellBook`, `C_ChatInfo`), so they should be easy to adapt to other Classic clients.

> Companion tool: [wow-switcher](https://github.com/mi-lopez/wow-switcher), Alt+1..5 window switching for multiboxing on Windows.

## Addons

| Folder | In-game name | Command | Purpose |
|---|---|---|---|
| `addons/CentroDeMando` | **Command Center** | `/cm` | Team panel, quest sync, auto quests, unified keybinds, clean UI for alts, invite and mark |
| `addons/AjustesPorCuenta` | **Account Settings** | `/apc` | Per-account graphics, sound and FPS settings, plus solo/multi profiles |

## Command Center (`/cm`)

### Team panel (on your main)
A single window that every client feeds through addon messages:

- **Status per character:** bags, gold, durability, XP and buffs.
- **Alerts column:** buffs about to expire, and **Well Fed** missing or under 1 minute.
- **Quests your alts are missing**, with a one-click **Share** button. A keybinding shares the next missing quest.
- **Objective progress table:** every alt's quest counters (`8/10 Kobolds slain`) side by side, grouped by zone like the native quest log. Zones collapse, dungeon quests are tagged, and cells are colored (done, partial, not started).

### Automatic quests (on alts)
Accepts shared quests and turns in completed ones automatically, including quest greetings and gossip. It skips repeatable and trivial quests and turn-ins with a reward choice. Hold **Shift** while talking to an NPC to skip it.

It turns itself off on any character that loads [OneForAll](https://www.curseforge.com/wow/addons), so it never conflicts.

### Unified keybinds (`/cm binds`)
Puts the same role on the same key for every class, so muscle memory carries over between characters:

- `E` main nuke, `R` second nuke, `Q` instant/DoT, `S` execute, `1` interrupt, `3`/`4` AoE, `T` crowd control, `G` decurse, and so on.

How it works:

- Creates the macros and places them on the bottom action bars, then binds the keys per character.
- Damage macros **assist the party leader**, and healing macros use **mouseover**.
- Utility keys on every class: follow the leader, racial, drink (prefers food buffs), potion/healthstone.
- `/cm binds undo` restores the previous bars and bindings.
- The layouts are plain tables in `Binds.lua`, so they are easy to edit.

Only keys reachable from WASD are used (`1-5 Q E R T S F G Z X C V` and their Shift variants), with no Alt or Ctrl.

A printable keybind map is included in [`docs/`](docs).

### Clean UI for alts (`/cm ui`)
Bartender-style hiding with no taint. Bars, menus, chat and the minimap fade to alpha 0, and mouse input on them is turned off. Only these stay visible:

- target and target-of-target portraits;
- party frames, larger on the healer and smaller on DPS;
- buffs;
- the Cooldown Manager;
- a larger cast bar placed low on the screen, in your **class color** (the class color applies on every character).

Protected frames are only touched out of combat.

### Other commands

| Command | Description |
|---|---|
| `/cm` | Show or hide the panel |
| `/cm invite` | Invites the team. Once everyone is in, it builds a **raid-marker macro** bound to `F1`, with one marker per class. Markers are protected, so they must come from a keypress. |
| `/cm invite set Name Surname, ...` | Sets the team list |
| `/cm solo` / `/cm multi` | Switch a character between playing alone (OneForAll and guides on) and as an alt (off), then reload |
| `/cm border` | Thin class-colored border around the screen, to tell clients apart at a glance |
| `/cm party N` | Party frame scale for this account (`0` = automatic) |
| `/cm surname A, B` | Which character surnames the panel tracks |
| `/cm scale N` | Panel scale |
| `/cm share` | Share the next quest an alt is missing |
| `/cm auto` | Toggle automatic quests |
| `/cm debug` | Communication diagnostics |
| `/cm reset` | Reset the panel position |

## Account Settings (`/apc`)

Multiboxing means several WoW accounts sharing one `Config.wtf`. This addon stores **graphics, sound and FPS settings per account** and restores them on login, so the main can stay pretty while the alts run on potato settings.

| Command | Description |
|---|---|
| `/apc` | Show the current profile and help |
| `/apc low` | Apply a low graphics preset and save it for this account |
| `/apc save` / `/apc apply` | Save the current settings, or re-apply the saved ones |
| `/apc solo` / `/apc multi` | Switch between settings for playing alone and with all clients |
| `/apc fps auto\|on\|off` | Alt FPS mode (60 FPS, 30 in background). `auto` turns it on when you are in a 5-man group and not the leader. |
| `/apc dump` | Writes cvars, action bars, bindings, spells and macros into SavedVariables, for troubleshooting |

## Installation

1. Download this repository (**Code → Download ZIP**).
2. Copy `addons/CentroDeMando` and `addons/AjustesPorCuenta` into `World of Warcraft\<your client>\Interface\AddOns\`.
3. Restart the game client (a `/reload` is not enough for new addons) and enable them on every character of the team.
4. On each alt, run `/cm binds` and `/reload`. Set your team with `/cm surname` and `/cm invite set`.

The **main** is detected as the character that has OneForAll loaded. Without OneForAll, use `/cm ui` to toggle the clean interface manually.

## Repository layout

```
addons/
  CentroDeMando/      Command Center (panel, quests, binds, clean UI)
  AjustesPorCuenta/   Account Settings
docs/
  Mapa de binds WoW.pdf   printable keybind map
  pdf-generator/gen.js    source of the map (HTML → PDF)
```

## Notes

- In-game text is English. Code comments are in Spanish.
- Addon messages respect the 255-byte limit and the client throttle, using a send queue with retry.
- No secure or protected actions run automatically: targeting, raid markers and spell casts always come from a key you press.

## License

[MIT](LICENSE)
