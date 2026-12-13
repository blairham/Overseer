----------------------------------------------------------------------
-- Overseer - the rooms: the window's top bar holds rooms named for tasks, each with its entries down the
-- side. An entry opens a screen: `screen` names a custom one (Screens/*), otherwise the entry's catalog
-- actions are drawn as cards (UI/ActionList.lua). `subject = "player"` adds the player bar on top: the name
-- typed there fills every action's Player field.
----------------------------------------------------------------------
local O = Overseer
local UI = O.UI

UI.ROOMS = {
    { id = "desk", label = "Desk", entries = {
        { id = "overview", label = "Overview",     screen = "desk" },
        { id = "tickets",  label = "Tickets",      screen = "tickets",
          badge = function() local n, unread = O.Tickets:Count(); return n > 0 and (unread > 0 and string.format(" (%d new)", unread) or string.format(" (%d)", n)) or "" end },
        { id = "me",       label = "My GM state" },
        { id = "tools",    label = "Quick actions" },
        { id = "server",   label = "Server" },
        { id = "favorites", label = "Favorites", screen = "favorites", title = "Everything you starred" },
    } },
    { id = "players", label = "Players", entries = {
        { id = "card",      label = "Player card", subject = "player" },
        { id = "character", label = "Character",   subject = "player" },
        { id = "find",      label = "Find players" },
        { id = "deleted",   label = "Deleted and dumps" },
        { id = "favorites", label = "Favorite players", screen = "favorites", kinds = { "player" }, title = "Favorite players" },
    } },
    { id = "items", label = "Items", entries = {
        { id = "gift", label = "Gift an item", screen = "gift" },
        { id = "mail", label = "Mail" , subject = "player" },
        { id = "more", label = "More" },
        { id = "find", label = "Find" },
        { id = "favorites", label = "Favorite items", screen = "favorites", kinds = { "item" }, title = "Favorite items" },
    } },
    { id = "travel", label = "Travel", entries = {
        { id = "go",     label = "Go somewhere" },
        { id = "places", label = "Places" },
        { id = "favorites", label = "Favorite places", screen = "favorites", kinds = { "place" }, title = "Favorite places" },
    } },
    { id = "builder", label = "Builder", entries = {
        { id = "creatures", label = "Find a creature", screen = "spawnpicker", kind = "creature" },
        { id = "objects",   label = "Find an object",  screen = "spawnpicker", kind = "object" },
        { id = "npc",    label = "Creatures" },
        { id = "object", label = "Objects" },
        { id = "favorites", label = "Favorites", screen = "favorites", kinds = { "creature", "object" }, title = "Favorite creatures and objects" },
    } },
    { id = "moderation", label = "Moderation", entries = {
        { id = "discipline", label = "Discipline", subject = "player" },
        { id = "bans",       label = "Bans" },
    } },
    { id = "world", label = "World", entries = {
        { id = "messages", label = "Messages" },
        { id = "events",   label = "Events" },
        { id = "lookup",   label = "Quests and spells" },
    } },
    { id = "server", label = "Server", entries = {
        { id = "control", label = "Control" },
        { id = "reload",  label = "Reload data" },
    } },
    { id = "bots", label = "Bots", entries = {
        { id = "party",   label = "My party" },
        { id = "hire",    label = "Hire brokers" },
        { id = "reports", label = "Reports" },
        { id = "world",   label = "World bots" },
        { id = "fleet",   label = "Fleet" },
        { id = "remove",  label = "Delete bots" },
    } },
    { id = "console", label = "Console", entries = {
        { id = "console", label = "Command log", screen = "console" },
    } },
    -- Reached from the title bar's tools, never drawn as a door.
    { id = "search",   label = "Search",   hidden = true, entries = { { id = "search",   label = "Search",   screen = "search" } } },
    { id = "settings", label = "Settings", hidden = true, entries = { { id = "settings", label = "Settings", screen = "settings" } } },
}

function UI:Room(id)
    for _, r in ipairs(self.ROOMS) do if r.id == id then return r end end
end

function UI:Entry(roomId, entryId)
    local r = self:Room(roomId)
    if not r then return nil end
    for _, e in ipairs(r.entries) do if e.id == entryId then return e end end
    return r.entries[1]
end

-- Where an action lives, for search results: room, entry.
function UI:EntryOfAction(action)
    return self:Room(action.room), self:Entry(action.room, action.entry)
end

-- Custom screens register here: UI.screens[name] = { Build = function(parent) return frame end }
-- The frame may define :OnShow(entry, args) and is built once, on first open.
UI.screens = {}
function UI:Screen(name, def) self.screens[name] = def; return def end
