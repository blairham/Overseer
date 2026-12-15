# Overseer

Game master tools for TrinityCore servers, built for [ForeverCore](https://github.com/blairham/ForeverCore) and the
WoW: Forever client (Classic 1.60.1, `## Interface: 16001`). It has the wood, parchment and gold look of
[GuildOS](https://github.com/danielcosta42/guildos).

**Find the thing, then act on it.** Overseer is organized around what you want to do, not around command names:
pick a player, an item, a place or a creature, and the actions that make sense for it are right there. Every button
shows the exact `.command` it sends, so you also learn the commands as you go.

![The Desk: connection, quick toggles, shortcuts and recent commands, with the GM bar above](docs/screenshots/desk.jpg)

## What's in it

| Room | What it's for |
|---|---|
| **Desk** | Connection status, quick toggles (GM, visible, fly, god, whispers, cooldowns, cast time, mana, water walking, flight paths), quick actions (morph, size, auras, kill, respawn, bank, mailbox), shortcuts, recent commands, and **Tickets**: bug, complaint and suggestion tickets with unread marks, sorting, assign, comment, close and the player's card, kept current as any GM changes them |
| **Players** | The player card: one name at the top, then go to, summon, revive, repair, freeze, info, level, money, rename, resets, learning spells, professions and skills, removing auras, and finding alts by account, IP or email; deleted characters (list, restore, purge), erase, and character dumps |
| **Items** | **Gift an item**: search any item or item set, preview it (tooltip and your character wearing it), then give it to anyone, straight into their bags or by mail; enchant an equipped item, picking the enchant by name |
| **Travel** | Teleport yourself, a player or a group; coordinates; find and save places |
| **Builder** | **Find a creature / an object**: search by name or entry, see it turning in 3D, then spawn it, try it for a moment, go to one or list where it spawns; spawn (saved or for now), move, turn, use, inspect, list and delete creatures and objects; make a creature follow, come, say or yell |
| **Moderation** | Kick, mute, ban (character or account), unban, ban history |
| **World** | Announcements, on-screen notices (to everyone or to GMs), game events and their details, finding quests and spells |
| **Server** | MOTD, save, restart or shutdown with a countdown (or once the server is empty), stop now, cancel, reload data and the config |
| **Bots** | PlayerbotV2: your party (add a bot by class and role, list, call, send home), hiring (the realm's rules and prices, and a teleport to each of the 40 hire brokers by town), fleet reports (status, count, list, health, activity, levels, maps, stuck, population), world bot population, log in / out, summon and level the fleet, delete a bot or wipe the fleet |
| **Console** | Every command run, with its full output, and a box to run any command at all |

**Pickers**: the spell fields (teach, unlearn, remove auras) have a Pick... button listing your target's
class's trainer spells by level; setskill lists every skill, learn all recipes the professions with recipes, and
Enchant an equipped item (Items) every permanent enchant, by the slot its recipe goes on, searchable by recipe name,
enchant name or id.

**Favorites**: star players (on the player bar), items (on the gift screen), creatures and objects (in the
Builder) and places (saving one with `.tele add` stars it). Each room lists its own, the Desk lists them all, and
search finds them.

Plus a **search** over all actions (Ctrl-F or the magnifier), a small **GM bar** for use while playing, and a
minimap button.

Destructive actions (bans, kicks, resets, deletes, erases, shutdowns, wiping the bot fleet) show the exact command and wait for Yes.

## Screenshots

| | |
|---|---|
| <img src="docs/screenshots/player.jpg" alt="The player card, showing what Player info returned (account email and IP blanked out)"><br>The player card, showing what Player info returned (account email and IP blanked out) | <img src="docs/screenshots/gift.jpg" alt="Gift an item: the preview shows the tooltip and your character holding it"><br>Gift an item: the preview shows the tooltip and your character holding it |
| <img src="docs/screenshots/builder.jpg" alt="Find a creature: search by name, pick one, spawn it"><br>Find a creature: search by name, pick one, spawn it | <img src="docs/screenshots/tickets.jpg" alt="Tickets: bugs, complaints and suggestions, with assign, comment and close"><br>Tickets: bugs, complaints and suggestions, with assign, comment and close |
| <img src="docs/screenshots/gm-state.jpg" alt="My GM state: every toggle with On and Off"><br>My GM state: every toggle with On and Off | <img src="docs/screenshots/travel.jpg" alt="Travel: teleport yourself, a player or a group"><br>Travel: teleport yourself, a player or a group |
| <img src="docs/screenshots/moderation.jpg" alt="Moderation: kick, mute and unmute the player named at the top"><br>Moderation: kick, mute and unmute the player named at the top | <img src="docs/screenshots/bots.jpg" alt="Bots: run the PlayerbotV2 fleet"><br>Bots: run the PlayerbotV2 fleet |
| <img src="docs/screenshots/console.jpg" alt="Console: every command run, with its full output"><br>Console: every command run, with its full output | <img src="docs/screenshots/search.jpg" alt="Search: every action, by what it does"><br>Search: every action, by what it does |
| <img src="docs/screenshots/settings.jpg" alt="Settings"><br>Settings | |

## How it talks to the server

TrinityCore has a command channel for addons built in. Overseer sends each command as an addon message with a
four-character id, and the server answers with that id: acknowledged, each line of output, then ok or failed. So
every reply lands under the button that caused it, and the server checks your RBAC permissions exactly as if you
had typed the command. It needs `AddonChannel = 1` in `worldserver.conf`, which is the default.

At login Overseer pings the server. If nothing answers, it falls back to typing the commands into chat (as a
whisper to yourself, so nothing is said aloud). They still work, but their output is matched by timing.

## Install

Copy or link this folder into the game's `Interface/AddOns` as `Overseer`:

```sh
make install WOW_ADDONS="/path/to/WoW/_classic_era_/Interface/AddOns"   # a symlink to this checkout
make package                                                             # or dist/Overseer-<version>.zip
```

Then `/ov` in game.

| Command | Does |
|---|---|
| `/ov` | open or close the window |
| `/ov bar` | show or hide the GM bar |
| `/ov spy [name]` | the player card for a name, or your target |
| `/ov search <words>` | search the actions |
| `/ov run <command>` | run any GM command through Overseer |
| `/ov probe` | test the connection again |
| `/ov reset` | put the window back in the middle |

## Development

`make test` runs the headless tests: every file loads in TOC order against a stubbed WoW API, then the tests drive
the transport, the catalog, gifting and every screen. Needs `lua` (5.1 or newer). It can't stand in for the game,
so anything visual still needs a look in the client.

The screenshots in `docs/screenshots/` come from `/ov shots`: in the game, it opens each screen in turn and takes a
screenshot of it (PNG, in the game's `Screenshots` folder, in the order it prints). Crop them to the window and
check them before committing: the player card shows the account's email and last IP.

`Data/` is generated: `make data` rebuilds it with `tools/gendata.py` from the server's world database (the
spells each class trainer teaches, the display ids objects use) and the client's DB2 files (spell, class and skill
names, object models, permanent enchants). It only reads; the defaults point at the kind cluster and
`~/forever-server/data/dbc/enUS`, and `--mysql` / `--dbc` change them. `--only enchants` rebuilds just
`Data/Enchants.lua`, which needs no database.

See [docs/DESIGN.md](docs/DESIGN.md) for the design and what comes next, and [AGENTS.md](AGENTS.md) for how
the code is laid out.

## License

MIT. The look (art, palette, style code and window layout) comes from GuildOS, MIT, (c) 2026 danielcosta42.
Fonts are under the SIL Open Font License. See [LICENSE](LICENSE).
