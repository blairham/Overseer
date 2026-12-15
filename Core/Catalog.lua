----------------------------------------------------------------------
-- Overseer - the catalog: every action the interface offers, as data.
--
-- An action:
--   id       unique, "room.thing"
--   room     the room it lives in; entry: the entry (side list) inside that room
--   label    what the button says; desc: one line under it
--   cmd      the command, without the dot; {key} is replaced by the field of that key
--   fields   { key, label, type, optional, default, placeholder, options }
--            type: "player" (a character name; empty + optional = your target), "text", "number",
--                  "quoted" (wrapped in double quotes, for mail subjects), "choice" (options = { {value, label} })
--   danger   destructive: asks first (settings.confirmDanger), drawn in red
--   target   "player", "creature" or "object": works on what you have targeted; said on the card
--   tags     extra words the search matches
--   picker   on a field: "spell", "skill", "profession" or "enchant" adds a Pick... button with a list (Core/Picks.lua)
-- Commands and argument orders are checked against ForeverCore's src/server/scripts/Commands/cs_*.cpp (and the
-- custom scripts under src/server/scripts/Custom, where a row says so).
----------------------------------------------------------------------
local O = Overseer
local Catalog = O:Module("Catalog")

local P_OPT  = { key = "name", label = "Player", type = "player", optional = true, placeholder = "Name, or empty for your target" }
local P_REQ  = { key = "name", label = "Player", type = "player", placeholder = "Character name" }
local REASON = { key = "reason", label = "Reason", type = "text", placeholder = "Shown to the player and in the log" }

local function onoff(key)
    return { key = key, label = "State", type = "choice", default = "on",
             options = { { value = "on", label = "On" }, { value = "off", label = "Off" } } }
end

Catalog.actions = {
    ------------------------------------------------------------------ Desk: my GM state
    { id = "me.gm",       room = "desk", entry = "me", label = "GM mode",            cmd = "gm {state}", fields = { onoff("state") },
      desc = "The GM tag, and players can't attack you.", tags = "tag" },
    { id = "me.visible",  room = "desk", entry = "me", label = "Visible to players", cmd = "gm visible {state}", fields = { onoff("state") },
      tags = "invisible invis hide" },
    { id = "me.fly",      room = "desk", entry = "me", label = "Fly",                cmd = "gm fly {state}", fields = { onoff("state") } },
    { id = "me.chat",     room = "desk", entry = "me", label = "GM chat badge",      cmd = "gm chat {state}", fields = { onoff("state") } },
    { id = "me.whispers", room = "desk", entry = "me", label = "Accept whispers",    cmd = "whispers {state}", fields = { onoff("state") } },
    { id = "me.god",      room = "desk", entry = "me", label = "God mode",           cmd = "cheat god {state}", fields = { onoff("state") },
      desc = "Take no damage.", tags = "invulnerable cheat" },
    { id = "me.cooldown", room = "desk", entry = "me", label = "No cooldowns",       cmd = "cheat cooldown {state}", fields = { onoff("state") }, tags = "cheat" },
    { id = "me.casttime", room = "desk", entry = "me", label = "No cast time",       cmd = "cheat casttime {state}", fields = { onoff("state") }, tags = "cheat instant" },
    { id = "me.power",    room = "desk", entry = "me", label = "No mana cost",       cmd = "cheat power {state}", fields = { onoff("state") }, tags = "cheat mana energy rage" },
    { id = "me.waterwalk", room = "desk", entry = "me", label = "Water walking",     cmd = "cheat waterwalk {state}", fields = { onoff("state") }, tags = "cheat" },
    { id = "me.taxi",     room = "desk", entry = "me", label = "All flight paths",   cmd = "cheat taxi {state}", fields = { onoff("state") },
      desc = "Every flight master knows every path.", tags = "cheat flight taxi" },
    { id = "me.cheats",   room = "desk", entry = "me", label = "Which cheats are on", cmd = "cheat status", tags = "cheat" },
    { id = "me.speed",    room = "desk", entry = "me", label = "Speed",              cmd = "modify speed all {speed}",
      fields = { { key = "speed", label = "Speed (1 = normal, up to 50)", type = "number", default = "1" } }, target = "player",
      desc = "Sets your target's speed, or yours with nothing targeted.", tags = "run fast" },
    { id = "me.gps",      room = "desk", entry = "me", label = "Where am I?",        cmd = "gps", desc = "Map, zone, coordinates and phase.", tags = "location coordinates" },
    -- Quick actions: on your target, or on you with nothing targeted.
    { id = "me.morph",    room = "desk", entry = "tools", label = "Change model", cmd = "morph {display}", target = "player",
      fields = { { key = "display", label = "Display id", type = "number" } }, desc = "Your target's look, or yours.", tags = "morph disguise" },
    { id = "me.demorph",  room = "desk", entry = "tools", label = "Restore model", cmd = "demorph", target = "player", tags = "morph" },
    { id = "me.scale",    room = "desk", entry = "tools", label = "Size", cmd = "modify scale {scale}", target = "player",
      fields = { { key = "scale", label = "Scale (1 = normal, 0.1 to 10)", type = "number", default = "1" } }, tags = "scale grow shrink" },
    { id = "me.cooldowns", room = "desk", entry = "tools", label = "Reset cooldowns", cmd = "cooldown", target = "player" },
    { id = "me.dismount", room = "desk", entry = "tools", label = "Dismount", cmd = "dismount" },
    { id = "me.save",     room = "desk", entry = "tools", label = "Save my character", cmd = "save" },
    { id = "me.bank",     room = "desk", entry = "tools", label = "Open my bank", cmd = "bank" },
    { id = "me.mailbox",  room = "desk", entry = "tools", label = "Open a mailbox", cmd = "mailbox", tags = "mail" },
    { id = "me.auras",    room = "desk", entry = "tools", label = "List auras", cmd = "list auras", target = "player",
      desc = "Every aura on your target, or on you.", tags = "buffs debuffs" },
    { id = "me.guid",     room = "desk", entry = "tools", label = "Target's GUID", cmd = "guid", target = "player" },
    { id = "me.time",     room = "desk", entry = "tools", label = "Server time", cmd = "time", tags = "clock" },
    { id = "me.die",      room = "desk", entry = "tools", label = "Kill target", cmd = "die", target = "creature", danger = true,
      desc = "Kills the creature or player you have targeted.", tags = "slay" },
    { id = "me.respawn",  room = "desk", entry = "tools", label = "Respawn", cmd = "respawn", target = "creature",
      desc = "Your dead target, or every corpse around you." },
    { id = "me.gmlist",   room = "desk", entry = "server", label = "GMs online",     cmd = "gm ingame" },
    { id = "srv.info",    room = "desk", entry = "server", label = "Server info",    cmd = "server info", desc = "Uptime, players online, version.", tags = "uptime players" },
    { id = "srv.motd",    room = "desk", entry = "server", label = "Message of the day", cmd = "server motd" },

    ------------------------------------------------------------------ Players: the player card
    { id = "pl.pinfo",    room = "players", entry = "card", label = "Player info",   cmd = "pinfo {name}", fields = { P_OPT },
      desc = "Account, level, location, money, played time, IP, bans.", tags = "spy why info lookup" },
    { id = "pl.appear",   room = "players", entry = "card", label = "Go to player",  cmd = "appear {name}", fields = { P_REQ }, tags = "teleport tele" },
    { id = "pl.summon",   room = "players", entry = "card", label = "Summon to me",  cmd = "summon {name}", fields = { P_REQ }, tags = "teleport bring" },
    { id = "pl.revive",   room = "players", entry = "card", label = "Revive",        cmd = "revive {name}", fields = { P_OPT }, tags = "resurrect res" },
    { id = "pl.freeze",   room = "players", entry = "card", label = "Freeze",        cmd = "freeze {name}", fields = { P_OPT }, tags = "root stop" },
    { id = "pl.unfreeze", room = "players", entry = "card", label = "Unfreeze",      cmd = "unfreeze {name}", fields = { P_OPT } },
    { id = "pl.recall",   room = "players", entry = "card", label = "Send back",     cmd = "recall {name}", fields = { P_OPT },
      desc = "Back to where they were before your last teleport of them." },
    { id = "pl.repair",   room = "players", entry = "card", label = "Repair all items", cmd = "repairitems {name}", fields = { P_OPT }, tags = "durability" },
    { id = "pl.combatstop", room = "players", entry = "card", label = "End combat", cmd = "combatstop {name}", fields = { P_OPT } },
    { id = "pl.explore",  room = "players", entry = "card", label = "Reveal the map", cmd = "cheat explore {reveal}", target = "player",
      fields = { { key = "reveal", label = "Map", type = "choice", default = "1",
                   options = { { value = "1", label = "Reveal all" }, { value = "0", label = "Hide all" } } } }, tags = "cheat explore" },
    { id = "pl.unstuck",  room = "players", entry = "card", label = "Unstuck",       cmd = "unstuck {name} {where}",
      fields = { P_REQ, { key = "where", label = "To", type = "choice", default = "graveyard",
                          options = { { value = "graveyard", label = "Graveyard" }, { value = "inn", label = "Inn (hearth)" } } } } },
    { id = "pl.level",    room = "players", entry = "character", label = "Set level", cmd = "character level {name} {level}",
      fields = { P_REQ, { key = "level", label = "Level", type = "number" } } },
    { id = "pl.levelup",  room = "players", entry = "character", label = "Level up", cmd = "levelup {name} {levels}",
      fields = { P_REQ, { key = "levels", label = "Levels", type = "number", default = "1" } } },
    { id = "pl.money",    room = "players", entry = "character", label = "Give money", cmd = "modify money {copper}", target = "player",
      fields = { { key = "copper", label = "Copper (10000 = 1 gold; negative takes)", type = "number" } }, tags = "gold" },
    { id = "pl.rename",   room = "players", entry = "character", label = "Force rename at next login", cmd = "character rename {name}", fields = { P_REQ } },
    { id = "pl.customize", room = "players", entry = "character", label = "Allow customize at next login", cmd = "character customize {name}", fields = { P_REQ }, tags = "appearance" },
    { id = "pl.faction",  room = "players", entry = "character", label = "Allow faction change", cmd = "character changefaction {name}", fields = { P_REQ } },
    { id = "pl.race",     room = "players", entry = "character", label = "Allow race change", cmd = "character changerace {name}", fields = { P_REQ } },
    { id = "pl.rtalents", room = "players", entry = "character", label = "Reset talents", cmd = "reset talents {name}", fields = { P_OPT }, danger = true },
    { id = "pl.rspells",  room = "players", entry = "character", label = "Reset spells", cmd = "reset spells {name}", fields = { P_OPT }, danger = true },
    { id = "pl.rstats",   room = "players", entry = "character", label = "Reset stats", cmd = "reset stats {name}", fields = { P_OPT }, danger = true },
    { id = "pl.learn",    room = "players", entry = "character", label = "Teach spell", cmd = "learn {spell}", target = "player",
      fields = { { key = "spell", label = "Spell id or link", type = "text", picker = "spell" } } },
    { id = "pl.unlearn",  room = "players", entry = "character", label = "Unlearn spell", cmd = "unlearn {spell}", target = "player",
      fields = { { key = "spell", label = "Spell id or link", type = "text", picker = "spell" } } },
    { id = "pl.learnlevel", room = "players", entry = "character", label = "Teach class spells for their level", cmd = "learn all mylevel {name}",
      fields = { P_OPT }, desc = "Class, trainer and weapon skills up to the character's level (ForeverCore).", tags = "learn all spells" },
    { id = "pl.learncrafts", room = "players", entry = "character", label = "Teach every profession", cmd = "learn all crafts {name}",
      fields = { P_OPT }, tags = "learn all professions" },
    { id = "pl.learnrecipes", room = "players", entry = "character", label = "Teach every recipe of a profession", cmd = "learn all recipes {profession}",
      target = "player", fields = { { key = "profession", label = "Profession", type = "text", placeholder = "Enchanting, Tailoring...", picker = "profession" } },
      desc = "And sets that skill to its maximum.", tags = "learn all crafts" },
    { id = "pl.setskill", room = "players", entry = "character", label = "Set a skill", cmd = "setskill {skill} {level} {max}", target = "player",
      fields = { { key = "skill", label = "Skill id or link", type = "text", picker = "skill" }, { key = "level", label = "Level", type = "number" },
                 { key = "max", label = "Maximum", type = "number", optional = true } }, tags = "profession weapon" },
    { id = "pl.unaura",   room = "players", entry = "character", label = "Remove auras from target", cmd = "unaura {spell}", target = "player",
      fields = { { key = "spell", label = "Spell id, or all", type = "text", default = "all", picker = "spell" } }, tags = "buffs debuffs" },
    { id = "pl.unauraself", room = "players", entry = "character", label = "Remove auras from me", cmd = "unaura self {spell}",
      fields = { { key = "spell", label = "Spell id, or all", type = "text", default = "all", picker = "spell" } }, tags = "buffs debuffs" },
    { id = "pl.lookupacc", room = "players", entry = "find", label = "Characters on an account", cmd = "lookup player account {account}",
      fields = { { key = "account", label = "Account name", type = "text" } }, tags = "alts" },
    { id = "pl.lookupip", room = "players", entry = "find", label = "Characters from an IP", cmd = "lookup player ip {ip}",
      fields = { { key = "ip", label = "IP address", type = "text" } }, tags = "alts" },
    { id = "pl.lookupmail", room = "players", entry = "find", label = "Characters by email", cmd = "lookup player email {email}",
      fields = { { key = "email", label = "Email", type = "text" } } },

    ------------------------------------------------------------------ Players: deleted characters and dumps
    { id = "pl.deleted",  room = "players", entry = "deleted", label = "Deleted characters", cmd = "character deleted list {filter}",
      fields = { { key = "filter", label = "Name or guid (empty for all)", type = "text", optional = true } } },
    { id = "pl.restore",  room = "players", entry = "deleted", label = "Restore a deleted character", cmd = "character deleted restore {who} {newname} {account}",
      fields = { { key = "who", label = "Name or guid", type = "text" },
                 { key = "newname", label = "New name", type = "text", optional = true },
                 { key = "account", label = "To account", type = "text", optional = true } } },
    { id = "pl.purge",    room = "players", entry = "deleted", label = "Purge a deleted character", cmd = "character deleted delete {who}", danger = true,
      fields = { { key = "who", label = "Name or guid", type = "text" } }, desc = "Removes it from the database. It can't be restored after." },
    { id = "pl.erase",    room = "players", entry = "deleted", label = "Erase a character", cmd = "character erase {name}", danger = true,
      fields = { P_REQ }, desc = "Kicks them and deletes the character for good. It can't be restored.", tags = "delete" },
    { id = "pl.pdumpw",   room = "players", entry = "deleted", label = "Dump a character to a file", cmd = "pdump write {file} {name}", danger = true,
      fields = { { key = "file", label = "File on the server", type = "text" }, P_REQ }, desc = "Overwrites the file if it exists.", tags = "pdump backup export" },
    { id = "pl.pdumpl",   room = "players", entry = "deleted", label = "Load a character from a file", cmd = "pdump load {file} {account} {newname}", danger = true,
      fields = { { key = "file", label = "File on the server", type = "text" }, { key = "account", label = "Into account", type = "text" },
                 { key = "newname", label = "New name", type = "text", optional = true } }, tags = "pdump import" },

    ------------------------------------------------------------------ Travel
    { id = "tr.tele",     room = "travel", entry = "go", label = "Teleport to a place", cmd = "tele {loc}",
      fields = { { key = "loc", label = "Place", type = "text", placeholder = "Stormwind, Orgrimmar, GMIsland..." } }, tags = "port go" },
    { id = "tr.teleother", room = "travel", entry = "go", label = "Teleport a player to a place", cmd = "tele name {name} {loc}",
      fields = { P_REQ, { key = "loc", label = "Place", type = "text" } } },
    { id = "tr.telegroup", room = "travel", entry = "go", label = "Teleport my target's group", cmd = "tele group {loc}", target = "player",
      fields = { { key = "loc", label = "Place", type = "text" } } },
    { id = "tr.xyz",      room = "travel", entry = "go", label = "Go to coordinates", cmd = "go xyz {x} {y} {z} {map}",
      fields = { { key = "x", label = "X", type = "number" }, { key = "y", label = "Y", type = "number" },
                 { key = "z", label = "Z", type = "number", optional = true }, { key = "map", label = "Map id", type = "number", optional = true } } },
    { id = "tr.gocreature", room = "travel", entry = "go", label = "Go to a creature", cmd = "go creature id {entry}",
      fields = { { key = "entry", label = "Creature entry", type = "number" } } },
    { id = "tr.lookup",   room = "travel", entry = "places", label = "Find a place", cmd = "lookup tele {text}",
      fields = { { key = "text", label = "Part of the name", type = "text" } }, tags = "search" },
    { id = "tr.add",      room = "travel", entry = "places", label = "Save where I stand", cmd = "tele add {loc}",
      fields = { { key = "loc", label = "Name for it", type = "text" } } },
    { id = "tr.del",      room = "travel", entry = "places", label = "Delete a saved place", cmd = "tele del {loc}", danger = true,
      fields = { { key = "loc", label = "Place", type = "text" } } },

    ------------------------------------------------------------------ Items and rewards
    { id = "it.add",      room = "items", entry = "more", label = "Add item", cmd = "additem {item} {count}", target = "player",
      desc = "To your target, or to you.", tags = "give",
      fields = { { key = "item", label = "Item id or link", type = "text" }, { key = "count", label = "Count", type = "number", default = "1" } } },
    { id = "it.addto",    room = "items", entry = "more", label = "Add item to a player", cmd = "additem to {name} {item} {count}",
      fields = { P_REQ, { key = "item", label = "Item id or link", type = "text" }, { key = "count", label = "Count", type = "number", default = "1" } } },
    -- `item enchant <slot> <enchant>` is ForeverCore's own, in src/server/scripts/Custom/Classic/world/
    -- classic_item_commands.cpp, not a cs_*.cpp: on the selected player, or on you with nobody selected; the slot is
    -- a name or 0-18, the enchant a SpellItemEnchantment id, an enchanting recipe link, or 0 to take the permanent
    -- enchant off. Same permission as .additem.
    { id = "it.enchant",  room = "items", entry = "more", label = "Enchant an equipped item", cmd = "item enchant {slot} {enchant}",
      target = "player", desc = "Your target's gear, or yours.", tags = "enchant gear item weapon armor",
      fields = { { key = "slot", label = "Slot", type = "choice", default = "mainhand", options = {
                     { value = "mainhand", label = "Main hand" }, { value = "offhand", label = "Off hand" },
                     { value = "ranged", label = "Ranged" }, { value = "head", label = "Head" },
                     { value = "neck", label = "Neck" }, { value = "shoulders", label = "Shoulders" },
                     { value = "back", label = "Back" }, { value = "chest", label = "Chest" },
                     { value = "shirt", label = "Shirt" }, { value = "tabard", label = "Tabard" },
                     { value = "wrists", label = "Wrists" }, { value = "hands", label = "Hands" },
                     { value = "waist", label = "Waist" }, { value = "legs", label = "Legs" },
                     { value = "feet", label = "Feet" }, { value = "finger1", label = "Ring 1" },
                     { value = "finger2", label = "Ring 2" }, { value = "trinket1", label = "Trinket 1" },
                     { value = "trinket2", label = "Trinket 2" } } },
                 { key = "enchant", label = "Enchant", type = "text", picker = "enchant",
                   placeholder = "Enchant id, or 0 to remove" } } },
    { id = "it.mailitems", room = "items", entry = "mail", label = "Mail items", cmd = "send items {name} {subject} {body} {items}",
      fields = { P_REQ, { key = "subject", label = "Subject", type = "quoted" }, { key = "body", label = "Text", type = "quoted" },
                 { key = "items", label = "Items (id:count id:count ...)", type = "text" } } },
    { id = "it.mailmoney", room = "items", entry = "mail", label = "Mail money", cmd = "send money {name} {subject} {body} {copper}",
      fields = { P_REQ, { key = "subject", label = "Subject", type = "quoted" }, { key = "body", label = "Text", type = "quoted" },
                 { key = "copper", label = "Copper", type = "number" } } },
    { id = "it.mail",     room = "items", entry = "mail", label = "Mail a letter", cmd = "send mail {name} {subject} {body}",
      fields = { P_REQ, { key = "subject", label = "Subject", type = "quoted" }, { key = "body", label = "Text", type = "quoted" } } },
    { id = "it.lookup",   room = "items", entry = "find", label = "Find an item", cmd = "lookup item {text}",
      fields = { { key = "text", label = "Part of the name", type = "text" } }, tags = "search" },
    { id = "it.who",      room = "items", entry = "find", label = "Who has this item", cmd = "list item {item}",
      fields = { { key = "item", label = "Item link (shift-click the item into the box)", type = "text" } } },

    ------------------------------------------------------------------ Builder (first pass: by target)
    { id = "bd.npcadd",   room = "builder", entry = "npc", label = "Spawn creature", cmd = "npc add {entry}",
      fields = { { key = "entry", label = "Creature entry", type = "number" } }, desc = "Where you stand, saved to the world." },
    { id = "bd.npcinfo",  room = "builder", entry = "npc", label = "Creature info", cmd = "npc info", target = "creature" },
    { id = "bd.npctemp",  room = "builder", entry = "npc", label = "Spawn creature for now", cmd = "npc add temp {loot} {entry}",
      fields = { { key = "loot", label = "Loot", type = "choice", default = "noloot",
                   options = { { value = "noloot", label = "No loot" }, { value = "loot", label = "Lootable" } } },
                 { key = "entry", label = "Creature entry", type = "number" } }, desc = "Not saved: gone once it dies or the server restarts.", tags = "temporary" },
    { id = "bd.npccome",  room = "builder", entry = "npc", label = "Come to me", cmd = "cometome", target = "creature", desc = "Walks to you; not saved." },
    { id = "bd.npcfollow", room = "builder", entry = "npc", label = "Follow me", cmd = "npc follow", target = "creature" },
    { id = "bd.npcunfollow", room = "builder", entry = "npc", label = "Stop following", cmd = "npc follow stop", target = "creature" },
    { id = "bd.npcsay",   room = "builder", entry = "npc", label = "Make it say", cmd = "npc say {text}", target = "creature",
      fields = { { key = "text", label = "Words", type = "text" } } },
    { id = "bd.npcyell",  room = "builder", entry = "npc", label = "Make it yell", cmd = "npc yell {text}", target = "creature",
      fields = { { key = "text", label = "Words", type = "text" } } },
    { id = "bd.npclist",  room = "builder", entry = "npc", label = "Where it spawns", cmd = "list creature {entry} {count}",
      fields = { { key = "entry", label = "Creature entry", type = "number" }, { key = "count", label = "At most", type = "number", optional = true } },
      tags = "spawns list" },
    { id = "bd.npcgo",    room = "builder", entry = "npc", label = "Go to a creature spawn", cmd = "go creature {guid}",
      fields = { { key = "guid", label = "Spawn id", type = "number" } }, tags = "teleport" },
    { id = "bd.npcmove",  room = "builder", entry = "npc", label = "Move creature here", cmd = "npc move", target = "creature" },
    { id = "bd.npclevel", room = "builder", entry = "npc", label = "Set creature level", cmd = "npc set level {level}", target = "creature",
      fields = { { key = "level", label = "Level", type = "number" } } },
    { id = "bd.npcdel",   room = "builder", entry = "npc", label = "Delete creature", cmd = "npc delete", target = "creature", danger = true },
    { id = "bd.npcnear",  room = "builder", entry = "npc", label = "Creatures near me", cmd = "npc near {dist}",
      fields = { { key = "dist", label = "Distance", type = "number", default = "10" } } },
    { id = "bd.npcfind",  room = "builder", entry = "npc", label = "Find a creature", cmd = "lookup creature {text}",
      fields = { { key = "text", label = "Part of the name", type = "text" } }, tags = "search" },
    { id = "bd.goadd",    room = "builder", entry = "object", label = "Spawn object", cmd = "gobject add {entry}",
      fields = { { key = "entry", label = "Object entry", type = "number" } } },
    { id = "bd.gotemp",   room = "builder", entry = "object", label = "Spawn object for now", cmd = "gobject add temp {entry} {seconds}",
      fields = { { key = "entry", label = "Object entry", type = "number" }, { key = "seconds", label = "For seconds", type = "number", default = "30" } },
      desc = "Not saved: gone after the time.", tags = "temporary try" },
    { id = "bd.goinfo",   room = "builder", entry = "object", label = "Object info", cmd = "gobject info {entry}",
      fields = { { key = "entry", label = "Object entry", type = "number" } }, desc = "Type, display id, size." },
    { id = "bd.goinfoguid", room = "builder", entry = "object", label = "Placed object info", cmd = "gobject info guid {guid}",
      fields = { { key = "guid", label = "Spawn id", type = "number" } } },
    { id = "bd.goactivate", room = "builder", entry = "object", label = "Use object", cmd = "gobject activate {guid}",
      fields = { { key = "guid", label = "Spawn id", type = "number" } }, desc = "Opens a door or chest, pulls a lever.", tags = "activate door" },
    { id = "bd.gomove",   room = "builder", entry = "object", label = "Move object here", cmd = "gobject move {guid}", danger = true,
      fields = { { key = "guid", label = "Spawn id", type = "number" } }, desc = "Saved to the world." },
    { id = "bd.goturn",   room = "builder", entry = "object", label = "Turn object my way", cmd = "gobject turn {guid}", danger = true,
      fields = { { key = "guid", label = "Spawn id", type = "number" } }, desc = "Faces it the way you face. Saved to the world.", tags = "rotate" },
    { id = "bd.golist",   room = "builder", entry = "object", label = "Where it spawns", cmd = "list object {entry} {count}",
      fields = { { key = "entry", label = "Object entry", type = "number" }, { key = "count", label = "At most", type = "number", optional = true } },
      tags = "spawns list gameobject" },
    { id = "bd.gogo",     room = "builder", entry = "object", label = "Go to an object", cmd = "go gameobject {guid}",
      fields = { { key = "guid", label = "Spawn id", type = "number" } }, tags = "teleport" },
    { id = "bd.gogoid",   room = "builder", entry = "object", label = "Go to an object by entry", cmd = "go gameobject id {entry}",
      fields = { { key = "entry", label = "Object entry", type = "number" } }, tags = "teleport" },
    { id = "bd.gonear",   room = "builder", entry = "object", label = "Objects near me", cmd = "gobject near {dist}",
      fields = { { key = "dist", label = "Distance", type = "number", default = "10" } } },
    { id = "bd.gotarget", room = "builder", entry = "object", label = "Nearest object", cmd = "gobject target",
      desc = "Shows the nearest object and its spawn id." },
    { id = "bd.godel",    room = "builder", entry = "object", label = "Delete object", cmd = "gobject delete {guid}", danger = true,
      fields = { { key = "guid", label = "Spawn id", type = "number" } } },
    { id = "bd.gofind",   room = "builder", entry = "object", label = "Find an object", cmd = "lookup object {text}",
      fields = { { key = "text", label = "Part of the name", type = "text" } }, tags = "search gameobject" },

    ------------------------------------------------------------------ Moderation
    { id = "md.kick",     room = "moderation", entry = "discipline", label = "Kick", cmd = "kick {name} {reason}", danger = true,
      fields = { P_REQ, { key = "reason", label = "Reason", type = "text", optional = true } } },
    { id = "md.mute",     room = "moderation", entry = "discipline", label = "Mute", cmd = "mute {name} {minutes} {reason}",
      fields = { P_REQ, { key = "minutes", label = "Minutes", type = "number", default = "15" }, REASON } },
    { id = "md.unmute",   room = "moderation", entry = "discipline", label = "Unmute", cmd = "unmute {name}", fields = { P_REQ } },
    { id = "md.banchar",  room = "moderation", entry = "bans", label = "Ban character", cmd = "ban character {name} {duration} {reason}", danger = true,
      fields = { P_REQ, { key = "duration", label = "Duration (1d, 12h, 30m; -1 = forever)", type = "text", default = "1d" }, REASON } },
    { id = "md.banacc",   room = "moderation", entry = "bans", label = "Ban account", cmd = "ban account {account} {duration} {reason}", danger = true,
      fields = { { key = "account", label = "Account", type = "text" }, { key = "duration", label = "Duration", type = "text", default = "1d" }, REASON } },
    { id = "md.unbanchar", room = "moderation", entry = "bans", label = "Unban character", cmd = "unban character {name}", fields = { P_REQ } },
    { id = "md.unbanacc", room = "moderation", entry = "bans", label = "Unban account", cmd = "unban account {account}",
      fields = { { key = "account", label = "Account", type = "text" } } },
    { id = "md.baninfo",  room = "moderation", entry = "bans", label = "Ban history", cmd = "baninfo character {name}", fields = { P_REQ } },
    { id = "md.banlist",  room = "moderation", entry = "bans", label = "Banned characters", cmd = "banlist character {filter}",
      fields = { { key = "filter", label = "Name contains", type = "text", default = "%" } } },

    ------------------------------------------------------------------ World
    { id = "wd.announce", room = "world", entry = "messages", label = "Announce to everyone", cmd = "announce {text}",
      fields = { { key = "text", label = "Message", type = "text" } }, tags = "broadcast" },
    { id = "wd.notify",   room = "world", entry = "messages", label = "Notify on screen", cmd = "notify {text}",
      fields = { { key = "text", label = "Message", type = "text" } }, desc = "Shown in the middle of every player's screen." },
    { id = "wd.gmannounce", room = "world", entry = "messages", label = "Announce to GMs", cmd = "gmannounce {text}",
      fields = { { key = "text", label = "Message", type = "text" } } },
    { id = "wd.gmnotify", room = "world", entry = "messages", label = "Notify GMs on screen", cmd = "gmnotify {text}",
      fields = { { key = "text", label = "Message", type = "text" } } },
    { id = "wd.events",   room = "world", entry = "events", label = "Active events", cmd = "event activelist" },
    { id = "wd.evstart",  room = "world", entry = "events", label = "Start event", cmd = "event start {id}",
      fields = { { key = "id", label = "Event id", type = "number" } } },
    { id = "wd.evstop",   room = "world", entry = "events", label = "Stop event", cmd = "event stop {id}",
      fields = { { key = "id", label = "Event id", type = "number" } } },
    { id = "wd.evfind",   room = "world", entry = "events", label = "Find an event", cmd = "lookup event {text}",
      fields = { { key = "text", label = "Part of the name", type = "text" } } },
    { id = "wd.evinfo",   room = "world", entry = "events", label = "Event details", cmd = "event info {id}",
      fields = { { key = "id", label = "Event id", type = "number" } } },
    { id = "wd.quest",    room = "world", entry = "lookup", label = "Find a quest", cmd = "lookup quest {text}",
      fields = { { key = "text", label = "Part of the name", type = "text" } }, tags = "search" },
    { id = "wd.spell",    room = "world", entry = "lookup", label = "Find a spell", cmd = "lookup spell {text}",
      fields = { { key = "text", label = "Part of the name", type = "text" } }, tags = "search" },

    ------------------------------------------------------------------ Server
    { id = "sv.setmotd",  room = "server", entry = "control", label = "Set message of the day", cmd = "server set motd {text}",
      fields = { { key = "text", label = "Message", type = "text" } } },
    { id = "sv.tickets",  room = "server", entry = "control", label = "Turn the ticket system on or off", cmd = "ticket togglesystem",
      desc = "Switches whether players can open tickets. Run it again to switch back.", tags = "tickets support" },
    { id = "sv.saveall",  room = "server", entry = "control", label = "Save all players", cmd = "saveall" },
    { id = "sv.restart",  room = "server", entry = "control", label = "Restart server", cmd = "server restart {seconds} {reason}", danger = true,
      fields = { { key = "seconds", label = "In seconds", type = "number", default = "300" }, { key = "reason", label = "Reason", type = "text", optional = true } } },
    { id = "sv.shutdown", room = "server", entry = "control", label = "Shut down server", cmd = "server shutdown {seconds} {reason}", danger = true,
      fields = { { key = "seconds", label = "In seconds", type = "number", default = "300" }, { key = "reason", label = "Reason", type = "text", optional = true } } },
    { id = "sv.cancel",   room = "server", entry = "control", label = "Cancel restart / shutdown", cmd = "server shutdown cancel" },
    { id = "sv.idlerestart", room = "server", entry = "control", label = "Restart when empty", cmd = "server idlerestart {seconds} {reason}", danger = true,
      desc = "Counts down only while no one is online.",
      fields = { { key = "seconds", label = "In seconds", type = "number", default = "300" }, { key = "reason", label = "Reason", type = "text", optional = true } } },
    { id = "sv.idleshutdown", room = "server", entry = "control", label = "Shut down when empty", cmd = "server idleshutdown {seconds} {reason}", danger = true,
      desc = "Counts down only while no one is online.",
      fields = { { key = "seconds", label = "In seconds", type = "number", default = "300" }, { key = "reason", label = "Reason", type = "text", optional = true } } },
    { id = "sv.exit",     room = "server", entry = "control", label = "Stop server now", cmd = "server exit", danger = true,
      desc = "No countdown and no warning: everyone is disconnected at once.", tags = "shutdown kill" },
    { id = "sv.reloadall", room = "server", entry = "reload", label = "Reload everything", cmd = "reload all", danger = true,
      desc = "Reloads every table the server can reload live. Can stall the server for a moment." },
    { id = "sv.reloadtele", room = "server", entry = "reload", label = "Reload teleport locations", cmd = "reload game_tele" },
    { id = "sv.reloadconfig", room = "server", entry = "reload", label = "Reload worldserver.conf", cmd = "reload config", danger = true,
      desc = "Reads the config again without a restart.", tags = "configuration" },
    { id = "sv.reloadloot", room = "server", entry = "reload", label = "Reload loot", cmd = "reload all loot" },
    { id = "sv.reloadquest", room = "server", entry = "reload", label = "Reload quests", cmd = "reload all quest" },
    { id = "sv.reloadnpc", room = "server", entry = "reload", label = "Reload NPC data", cmd = "reload all npc" },

    ------------------------------------------------------------------ Bots (PlayerbotV2, src/modules/PlayerbotV2/Commands/cs_playerbot_v2.cpp)
    -- Your own companions: `.bot add|call|dismiss|list|hire` (every player, not GM-only).
    { id = "bt.add",      room = "bots", entry = "party", label = "Add a bot to my party", cmd = "bot add {class} {role}",
      fields = { { key = "class", label = "Class", type = "choice", default = "priest", options = {
                     { value = "warrior", label = "Warrior" }, { value = "paladin", label = "Paladin" }, { value = "hunter", label = "Hunter" },
                     { value = "rogue", label = "Rogue" }, { value = "priest", label = "Priest" }, { value = "shaman", label = "Shaman" },
                     { value = "mage", label = "Mage" }, { value = "warlock", label = "Warlock" }, { value = "druid", label = "Druid" } } },
                 { key = "role", label = "Role", type = "choice", default = "dps", options = {
                     { value = "tank", label = "Tank" }, { value = "healer", label = "Healer" }, { value = "dps", label = "Damage" } } } },
      desc = "Made at your level, geared, and put in your group. On a hired-bots realm it calls a bot you hired, or hires one next to a broker.",
      tags = "playerbot companion group party hire" },
    { id = "bt.mine",     room = "bots", entry = "party", label = "My bots", cmd = "bot list",
      desc = "Your companions, out or saved.", tags = "playerbot companion" },
    { id = "bt.call",     room = "bots", entry = "party", label = "Call a bot", cmd = "bot call {who}",
      fields = { { key = "who", label = "Bot", type = "text", default = "all", placeholder = "Bot name, or all" } },
      desc = "Logs it in if needed, brings it to you and groups it.", tags = "playerbot companion summon party" },
    { id = "bt.dismiss",  room = "bots", entry = "party", label = "Send a bot home", cmd = "bot dismiss {who}",
      fields = { { key = "who", label = "Bot", type = "text", placeholder = "Bot name, or all" } },
      desc = "Logs it out and takes it out of your group; it stays yours.", tags = "playerbot companion party" },
    { id = "bt.hire",     room = "bots", entry = "hire", label = "Hiring rules here", cmd = "bot hire",
      desc = "Whether this realm makes you hire, and what each grade costs where you stand.", tags = "playerbot hire price sellsword" },
    { id = "bt.hiremode", room = "bots", entry = "hire", label = "Hire my bots", cmd = "bot hire {state}", fields = { onoff("state") },
      desc = "Your own choice, only when the realm leaves it to each player (Playerbot.Hire.Mode 2).", tags = "playerbot hire" },
    { id = "bt.status",  room = "bots", entry = "reports", label = "System status", cmd = "playerbot status", tags = "playerbot" },
    { id = "bt.count",    room = "bots", entry = "reports", label = "How many bots", cmd = "playerbot count",
      desc = "Bots that exist, are online, and the pool accounts.", tags = "playerbot" },
    { id = "bt.list",     room = "bots", entry = "reports", label = "List bots", cmd = "playerbot list {page}",
      fields = { { key = "page", label = "Page (30 per page, from 0)", type = "number", optional = true } }, tags = "playerbot" },
    { id = "bt.fleethealth", room = "bots", entry = "reports", label = "Fleet overview", cmd = "playerbot fleethealth", tags = "playerbot" },
    { id = "bt.health",   room = "bots", entry = "reports", label = "Health report", cmd = "playerbot health", tags = "playerbot" },
    { id = "bt.activity", room = "bots", entry = "reports", label = "What they're doing", cmd = "playerbot activity", tags = "playerbot" },
    { id = "bt.levels",   room = "bots", entry = "reports", label = "Levels", cmd = "playerbot levels", tags = "playerbot" },
    { id = "bt.maps",     room = "bots", entry = "reports", label = "Where they are", cmd = "playerbot maps", tags = "playerbot" },
    { id = "bt.stuck",    room = "bots", entry = "reports", label = "Stuck bots", cmd = "playerbot stuck", tags = "playerbot" },
    { id = "bt.population", room = "bots", entry = "reports", label = "Population by level", cmd = "playerbot population",
      desc = "Target and actual bots per level bracket and faction.", tags = "playerbot" },
    { id = "bt.worldpop", room = "bots", entry = "world", label = "World bots now", cmd = "bot population",
      desc = "How many world bots the realm has right now.", tags = "playerbot population" },
    { id = "bt.setpop",   room = "bots", entry = "world", label = "Set world bots", cmd = "bot population {level}",
      fields = { { key = "level", label = "How many", type = "choice", default = "medium",
                   options = { { value = "off", label = "Off" }, { value = "low", label = "Low" }, { value = "medium", label = "Medium" },
                               { value = "high", label = "High" }, { value = "file", label = "As the config files say" } } } },
      desc = "Until the next restart. A step down logs world bots out first.", tags = "playerbot population" },
    { id = "bt.loginall", room = "bots", entry = "fleet", label = "Log in all bots", cmd = "playerbot loginall {cap}",
      fields = { { key = "cap", label = "At most (default 100)", type = "number", optional = true } }, tags = "playerbot" },
    { id = "bt.logoutall", room = "bots", entry = "fleet", label = "Log out all bots", cmd = "playerbot logoutall", danger = true, tags = "playerbot" },
    { id = "bt.summonall", room = "bots", entry = "fleet", label = "Summon all bots to me", cmd = "playerbot summonall",
      desc = "Every online bot of the fleet.", tags = "playerbot teleport" },
    { id = "bt.levelall", room = "bots", entry = "fleet", label = "Set every bot's level", cmd = "playerbot levelall {level}", danger = true,
      fields = { { key = "level", label = "Level", type = "number" } }, desc = "Online bots out of combat.", tags = "playerbot" },
    { id = "bt.login",    room = "bots", entry = "fleet", label = "Log in one bot", cmd = "playerbot login {name}", fields = { P_REQ }, tags = "playerbot" },
    { id = "bt.logout",   room = "bots", entry = "fleet", label = "Log out one bot", cmd = "playerbot logout {name}", fields = { P_REQ }, tags = "playerbot" },
    { id = "bt.reload",   room = "bots", entry = "fleet", label = "Reload bot settings", cmd = "playerbot reload", danger = true,
      desc = "Reads playerbot.conf again; some keys need a restart.", tags = "playerbot config" },
    { id = "bt.delete",   room = "bots", entry = "remove", label = "Delete a bot", cmd = "playerbot delete {name}", danger = true,
      fields = { P_REQ }, desc = "For good. Log it out first; refuses characters that aren't bots.", tags = "playerbot" },
    { id = "bt.wipefleet", room = "bots", entry = "remove", label = "Delete every bot", cmd = "playerbot wipefleet confirm", danger = true,
      desc = "Hard-deletes every bot character and spawns the fleet from scratch.", tags = "playerbot wipe" },
}

-- The hire brokers (sql/custom/world/2026_10_31_20_world_forever_hire_brokers.sql and
-- 2026_11_25_30_world_forever_westfall_sellsword.sql): talk to one to hire a bot. Entries 6110000-6110099 sell
-- Sellswords (any level), 6110100-6110199 Veterans too (level cap), 6110200-6110299 Legends (level cap).
-- Each is one `.go creature id` card, so a town name finds its broker in search.
local BROKERS = {
    { 6110000, "Goldshire", "A" },        { 6110001, "Kharanos", "A" },          { 6110002, "Dolanaar", "A" },
    { 6110003, "Lakeshire", "A" },        { 6110004, "Darkshire", "A" },         { 6110005, "Menethil Harbor", "A" },
    { 6110006, "Southshore", "A" },       { 6110007, "Astranaar", "A" },         { 6110008, "Auberdine", "A" },
    { 6110009, "Theramore", "A" },        { 6110010, "Thelsamar", "A" },         { 6110011, "Stonetalon Peak", "A" },
    { 6110012, "Nijel's Point", "A" },    { 6110013, "Feathermoon Stronghold", "A" }, { 6110014, "Aerie Peak", "A" },
    { 6110030, "Sentinel Hill", "A" },
    { 6110015, "Razor Hill", "H" },       { 6110016, "Bloodhoof Village", "H" }, { 6110017, "Brill", "H" },
    { 6110018, "The Crossroads", "H" },   { 6110019, "The Sepulcher", "H" },     { 6110020, "Tarren Mill", "H" },
    { 6110021, "Splintertree Post", "H" }, { 6110022, "Hammerfall", "H" },       { 6110023, "Camp Taurajo", "H" },
    { 6110024, "Stonard", "H" },          { 6110025, "Freewind Post", "H" },     { 6110026, "Sun Rock Retreat", "H" },
    { 6110027, "Kargath", "H" },          { 6110028, "Shadowprey Village", "H" }, { 6110029, "Camp Mojache", "H" },
    { 6110100, "Stormwind", "A" },        { 6110101, "Ironforge", "A" },         { 6110102, "Darnassus", "A" },
    { 6110103, "Orgrimmar", "H" },        { 6110104, "Thunder Bluff", "H" },     { 6110105, "Undercity", "H" },
    { 6110200, "Gadgetzan", "N" },        { 6110201, "Booty Bay", "N" },         { 6110202, "Ratchet", "N" },
}
local BROKER_KIND = {
    [0] = { "Sellsword Captain", "Sellswords at your level, any level." },
    [1] = { "Veteran Recruiter", "Sellswords, and Veterans in raid gear at the level cap." },
    [2] = { "Black Market Broker", "Legends in best-in-slot gear, at the level cap." },
}
local FACTION = { A = "Alliance", H = "Horde", N = "both factions" }
for _, b in ipairs(BROKERS) do
    local kind = BROKER_KIND[math.floor((b[1] - 6110000) / 100)]
    Catalog.actions[#Catalog.actions + 1] = {
        id = "bt.broker." .. b[1], room = "bots", entry = "hire",
        label = "Go to " .. b[2] .. " (" .. kind[1] .. ")", cmd = "go creature id " .. b[1],
        desc = kind[2] .. " " .. FACTION[b[3]] .. ".", tags = "playerbot hire broker teleport " .. kind[1]:lower(),
    }
end

Catalog.byId = {}
for _, a in ipairs(Catalog.actions) do Catalog.byId[a.id] = a end

-- The actions of one room entry, in catalog order.
function Catalog:For(room, entry)
    local out = {}
    for _, a in ipairs(self.actions) do
        if a.room == room and (entry == nil or a.entry == entry) then out[#out + 1] = a end
    end
    return out
end

local function trim(s) return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end

-- The command an action runs with `values` (key -> string). Returns cmd, or nil and the reason.
function Catalog:Render(action, values)
    values = values or {}
    local out = action.cmd
    for _, f in ipairs(action.fields or {}) do
        local v = trim(values[f.key])
        if v == "" and f.default ~= nil and not f.optional then v = tostring(f.default) end
        if v == "" then
            if not f.optional then return nil, (f.label or f.key) .. " is needed." end
        elseif f.type == "number" then
            if not tonumber(v) then return nil, (f.label or f.key) .. " must be a number." end
        elseif f.type == "quoted" then
            v = '"' .. v:gsub('"', "'") .. '"'
        elseif f.type == "player" then
            if v:find("%s") then return nil, (f.label or f.key) .. ": a character name has no spaces." end
            -- "Name-Realm" (a target, a chat link, a copied name) reads to the server as a name that does not
            -- exist: it looks characters up by bare name. Character names cannot contain "-".
            v = v:gsub("%-.*$", "")
        end
        out = out:gsub("{" .. f.key .. "}", (v:gsub("%%", "%%%%")))
    end
    out = out:gsub("{[%w_]+}", "")
    out = trim(out:gsub("%s%s+", " "))
    return out
end

-- Every action whose label, command, description or tags contain all of `query`'s words.
function Catalog:Search(query)
    local words = {}
    for w in tostring(query or ""):lower():gmatch("%S+") do words[#words + 1] = w end
    if #words == 0 then return {} end
    local out = {}
    for _, a in ipairs(self.actions) do
        local hay = (a.label .. " " .. a.cmd .. " " .. (a.desc or "") .. " " .. (a.tags or "") .. " " .. a.room):lower()
        local all = true
        for _, w in ipairs(words) do
            if not hay:find(w, 1, true) then all = false; break end
        end
        if all then out[#out + 1] = a end
    end
    return out
end
