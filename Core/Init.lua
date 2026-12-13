----------------------------------------------------------------------
-- Overseer - the namespace, events, a small message bus, saved variables and the slash command.
-- Loaded first: every other file reads `Overseer` from here.
----------------------------------------------------------------------
Overseer = Overseer or {}
local O = Overseer

O.NAME    = "Overseer"
O.VERSION = "0.0.0-dev"
O.MEDIA   = "Interface\\AddOns\\Overseer\\Media\\"

----------------------------------------------------------------------
-- Game events: O:On(event, fn) registers fn(event, ...) for a game event.
----------------------------------------------------------------------
local eventFrame = CreateFrame("Frame")
local eventHandlers = {}
O.eventFrame = eventFrame

function O:On(event, fn)
    local list = eventHandlers[event]
    if not list then
        list = {}
        eventHandlers[event] = list
        eventFrame:RegisterEvent(event)
    end
    list[#list + 1] = fn
end

eventFrame:SetScript("OnEvent", function(_, event, ...)
    local list = eventHandlers[event]
    if not list then return end
    for i = 1, #list do list[i](event, ...) end
end)

----------------------------------------------------------------------
-- The addon's own messages: O:Listen(name, fn) and O:Fire(name, ...). Screens listen for
-- "STATE_CHANGED", "LOG_CHANGED", "TRANSPORT_CHANGED" and redraw.
----------------------------------------------------------------------
local listeners = {}

function O:Listen(name, fn)
    listeners[name] = listeners[name] or {}
    local list = listeners[name]
    list[#list + 1] = fn
end

function O:Fire(name, ...)
    local list = listeners[name]
    if not list then return end
    for i = 1, #list do
        local ok, err = pcall(list[i], ...)
        if not ok and geterrorhandler then geterrorhandler()(err) end
    end
end

----------------------------------------------------------------------
-- Output
----------------------------------------------------------------------
function O:Print(msg)
    local frame = DEFAULT_CHAT_FRAME
    if frame then frame:AddMessage("|cffffd100Overseer|r: " .. tostring(msg)) end
end

----------------------------------------------------------------------
-- Saved variables. Defaults are merged in at ADDON_LOADED (Core/Boot.lua), keys the player already has
-- are kept.
----------------------------------------------------------------------
O.DEFAULTS = {
    window   = {},                      -- geometry: left, top, width, height
    bar      = { shown = true },        -- the compact GM bar and its position
    minimap  = { angle = 200, hide = false },
    log      = {},                      -- the command log, newest last
    rooms    = {},                      -- the entry each room was last left on
    favorites = { player = {}, item = {}, creature = {}, object = {}, place = {} },   -- Core/Favorites.lua
    settings = {
        confirmDanger = true,           -- ask before a destructive action
        logMax        = 300,            -- command log entries kept
        transport     = "auto",         -- "auto", "addon" or "chat"
        scale         = 1,
    },
}

local function merge(into, from)
    for k, v in pairs(from) do
        if type(v) == "table" then
            if type(into[k]) ~= "table" then into[k] = {} end
            merge(into[k], v)
        elseif into[k] == nil then
            into[k] = v
        end
    end
end

function O:InitDB()
    if type(OverseerDB) ~= "table" then OverseerDB = {} end
    merge(OverseerDB, self.DEFAULTS)
    self.db = OverseerDB
    return self.db
end

function O:Setting(key) return self.db and self.db.settings[key] end
function O:SetSetting(key, value)
    if not self.db then return end
    self.db.settings[key] = value
    self:Fire("SETTINGS_CHANGED", key, value)
end

----------------------------------------------------------------------
-- Modules: a file registers itself with O:Module(name, mod); Boot calls mod:Init() in load order once the
-- saved variables are in.
----------------------------------------------------------------------
O.modules = {}
function O:Module(name, mod)
    mod = mod or {}
    mod.name = name
    self.modules[#self.modules + 1] = mod
    self[name] = mod
    return mod
end

----------------------------------------------------------------------
-- Slash: /overseer and /ov.
--   /ov              open or close the window
--   /ov bar          show or hide the GM bar
--   /ov run <cmd>    run a GM command through Overseer (no leading dot needed)
--   /ov spy [name]   open the player card for name (or your target)
--   /ov reset        put the window back in the middle of the screen
--   /ov probe        test the connection to the server again
--   /ov shots        open each screen in turn and take a screenshot of it (for the README)
----------------------------------------------------------------------
SLASH_OVERSEER1 = "/overseer"
SLASH_OVERSEER2 = "/ov"
SlashCmdList.OVERSEER = function(input)
    input = input and input:match("^%s*(.-)%s*$") or ""
    local verb, rest = input:match("^(%S+)%s*(.*)$")
    verb = verb and verb:lower()
    if not verb then
        if O.Window then O.Window:Toggle() end
    elseif verb == "bar" then
        if O.Bar then O.Bar:Toggle() end
    elseif verb == "run" and rest ~= "" then
        O.Transport:Run(rest, nil, { source = "slash" })
    elseif verb == "spy" or verb == "why" then
        if O.Window then O.Window:OpenPlayer(rest ~= "" and rest or nil) end
    elseif verb == "reset" then
        if O.Window then O.Window:ResetPosition() end
    elseif verb == "probe" then
        O.Transport:Probe(true)
    elseif verb == "shots" then
        if O.Shots then O.Shots:Run() end
    elseif verb == "search" then
        if O.Window then O.Window:OpenSearch(rest) end
    else
        O:Print("/ov - open or close  |  /ov bar  |  /ov run <command>  |  /ov spy [name]  |  /ov search <text>  |  /ov reset  |  /ov probe  |  /ov shots")
    end
end
