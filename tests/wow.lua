-- A headless stand-in for the WoW client API: enough to load every Overseer file in TOC order, fire the
-- real events and drive the transport and the screens. Frames are permissive mocks: unknown methods do
-- nothing, so this catches Overseer's own mistakes (nil locals, bad catalog data, wrong module wiring),
-- not misuse of the real widget API. That still needs the game.
local M = { sent = {}, chat = {}, now = 100, timers = {}, events = {}, frames = {}, printed = {} }

-- Lua 5.1 names the addon code may use, on a newer interpreter.
unpack = unpack or table.unpack
math.atan2 = math.atan2 or math.atan
tinsert, tremove = table.insert, table.remove

local frameMT = {}
local function newFrame(kind, name)
    local f = { __kind = kind, __scripts = {}, __shown = kind ~= "GameTooltip", __text = "", __w = 800, __h = 500,
                __points = 0 }
    setmetatable(f, frameMT)
    M.frames[#M.frames + 1] = f
    if name then _G[name] = f; f.__name = name end
    return f
end

local methods = {
    SetScript = function(self, k, fn) self.__scripts[k] = fn end,
    GetScript = function(self, k) return self.__scripts[k] end,
    HookScript = function(self, k, fn)
        local old = self.__scripts[k]
        self.__scripts[k] = old and function(...) old(...); fn(...) end or fn
    end,
    RegisterEvent = function(self, e) M.events[e] = M.events[e] or {}; table.insert(M.events[e], self) end,
    Show = function(self) self.__shown = true; if self.__scripts.OnShow then self.__scripts.OnShow(self) end end,
    Hide = function(self) self.__shown = false end,
    SetShown = function(self, v) if v then self:Show() else self:Hide() end end,
    IsShown = function(self) return self.__shown end,
    IsVisible = function(self) return self.__shown end,
    SetText = function(self, t) self.__text = t == nil and "" or tostring(t) end,
    GetText = function(self) return self.__text end,
    SetWidth = function(self, w) self.__w = w end,
    SetHeight = function(self, h) self.__h = h end,
    SetSize = function(self, w, h) self.__w, self.__h = w, h end,
    GetWidth = function(self) return self.__w end,
    GetHeight = function(self) return self.__h end,
    GetStringWidth = function(self) return #self.__text * 6 end,
    GetStringHeight = function() return 14 end,
    GetVerticalScroll = function() return 0 end,
    GetLeft = function() return 100 end,
    GetTop = function() return 700 end,
    GetCenter = function() return 500, 400 end,
    GetEffectiveScale = function() return 1 end,
    -- Tooltips: as in the game, an owned tooltip shows itself when filled, and its lines are the
    -- <name>TextLeft<n> font strings.
    SetOwner = function(self, owner) self.__owner = owner end,
    ClearLines = function(self) self.__lines = {} end,
    SetHyperlink = function(self, link)
        self.__lines = { link }
        if self.__name then
            local fs = _G[self.__name .. "TextLeft1"] or newFrame("FontString", self.__name .. "TextLeft1")
            fs:SetText(link)
        end
        if self.__owner then self.__shown = true end
    end,
    NumLines = function(self) return #(self.__lines or {}) end,
    GetTextColor = function() return 1, 1, 1, 1 end,
    IsEnabled = function(self) return self.__enabled ~= false end,
    SetEnabled = function(self, v) self.__enabled = v and true or false end,
    Enable = function(self) self.__enabled = true end,
    Disable = function(self) self.__enabled = false end,
    HasFocus = function(self) return self.__focus == true end,
    SetFocus = function(self) self.__focus = true end,
    ClearFocus = function(self) self.__focus = false end,
    SetFont = function() return true end,
    CreateTexture = function() return newFrame("Texture") end,
    CreateFontString = function() return newFrame("FontString") end,
    GetFrameLevel = function() return 1 end,
    SetPoint = function(self) self.__points = self.__points + 1 end,
    -- Model frames: remember what was asked for, so a test can see what a preview would draw.
    SetCreature = function(self, id, display) self.__creature, self.__display, self.__model = id, display, nil end,
    SetDisplayInfo = function(self, display) self.__display, self.__creature, self.__model = display, nil, nil end,
    SetModel = function(self, file) self.__model, self.__creature, self.__display = file, nil, nil end,
    ClearModel = function(self) self.__model, self.__creature, self.__display = nil, nil, nil end,
}
-- WoW's widget methods are capitalised; Overseer's own fields are not. Only a missing method is a no-op,
-- so a field the addon never set reads as nil, as on a real frame.
frameMT.__index = function(_, k)
    if methods[k] then return methods[k] end
    if type(k) == "string" and k:match("^%u") then return function() end end
    return nil
end

function CreateFrame(kind, name) return newFrame(kind, name) end
UIParent, Minimap = newFrame("Frame"), newFrame("Frame")
DEFAULT_CHAT_FRAME = newFrame("Frame")
DEFAULT_CHAT_FRAME.AddMessage = function(_, msg) table.insert(M.printed, msg) end
GameTooltip = newFrame("GameTooltip")
UISpecialFrames, StaticPopupDialogs, SlashCmdList = {}, {}, {}
STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
ITEM_QUALITY_COLORS = { [4] = { r = 0.64, g = 0.21, b = 0.93 } }
YES, CANCEL = "Yes", "Cancel"

function GetTime() return M.now end
function GetLocale() return "enUS" end
function GetCursorPosition() return 0, 0 end
function UnitName(u) if u == "player" then return "Gamemaster" end if u == "target" then return M.target end end
function UnitExists(u) return u == "target" and M.target ~= nil end
function UnitIsPlayer(u) return u == "target" and M.target ~= nil end
-- The classes' ids are ChrClasses ids: you play a mage; any target is a shaman.
function UnitClass(u)
    if u == "player" then return "Mage", "MAGE", 8 end
    if u == "target" and M.target then return "Shaman", "SHAMAN", 7 end
end
function IsInGuild() return M.inGuild end
function IsInRaid() return false end
function IsInGroup() return false end
function IsControlKeyDown() return false end
function IsModifiedClick() return false end
-- Like the Forever client (a modern one): item functions live in C_Item; the old globals GetItemInfo,
-- GetItemIcon and IsEquippableItem do not exist, so calling one fails the tests as it fails the game.
C_Item = {
    GetItemInfo = function(id) if id == 19019 then return "Thunderfury", "|Hitem:19019|h[Thunderfury]|h", 5, 0, 0, 0, 0, 1 end end,
    GetItemIconByID = function() return "Interface\\Icons\\INV_Sword_39" end,
    IsEquippableItem = function(id) return id == 19019 end,
}
function StaticPopup_Show(_, text) M.popup = text; return { } end
function ReloadUI() end
function geterrorhandler() return function(e) error(e, 0) end end
function hooksecurefunc() end
M.filters = {}
function ChatFrame_AddMessageEventFilter(event, fn) M.filters[event] = fn end
date = os.date

C_ChatInfo = {
    RegisterAddonMessagePrefix = function(p) M.prefix = p; return true end,
    SendAddonMessage = function(prefix, text, channel, target)
        table.insert(M.sent, { prefix = prefix, text = text, channel = channel, target = target })
        return true
    end,
}
function SendChatMessage(text, kind, _, target) table.insert(M.chat, { text = text, kind = kind, target = target }) end
C_Timer = { After = function(sec, fn) table.insert(M.timers, { at = M.now + sec, fn = fn }) end }

-- Advance the clock, running timers and every frame's OnUpdate.
function M.advance(sec)
    local step = 0.05
    local t = 0
    while t < sec - 1e-9 do
        M.now = M.now + step
        t = t + step
        for _, f in ipairs(M.frames) do
            local fn = f.__shown and f.__scripts.OnUpdate
            if fn then fn(f, step) end
        end
        local due = {}
        for i = #M.timers, 1, -1 do
            if M.timers[i].at <= M.now + 1e-9 then table.insert(due, 1, table.remove(M.timers, i)) end
        end
        for _, d in ipairs(due) do d.fn() end
    end
end

function M.fire(event, ...)
    for _, f in ipairs(M.events[event] or {}) do
        local fn = f.__scripts.OnEvent
        if fn then fn(f, event, ...) end
    end
end

-- Pretend to be the server's AddonChannelCommandHandler: answer what the client sent.
function M.reply(text) M.fire("CHAT_MSG_ADDON", "TrinityCore", text, "WHISPER", "Gamemaster") end

function M.load(root)
    local toc = io.open(root .. "/Overseer.toc"):read("*a")
    for line in toc:gmatch("[^\n]+") do
        if not line:match("^%s*#") and line:match("%.lua%s*$") then
            local path = root .. "/" .. line:gsub("\\", "/"):gsub("%s+$", "")
            local chunk = assert(loadfile(path))
            chunk("Overseer", {})
        end
    end
end

return M
