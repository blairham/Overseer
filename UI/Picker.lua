----------------------------------------------------------------------
-- Overseer - the picker: choose a spell, skill, profession or enchant from a list instead of typing its id.
--
-- One window, shared, over everything: a title, the class (spells only, starting on your target's class or
-- yours), a filter box, and the rows (name, level or group, id). A click puts the row's value in the field
-- that opened it and closes the picker. Rows come from O.Picks (generated data, Data/*.lua).
----------------------------------------------------------------------
local O = Overseer
local UI = O.UI
local C = O.Colors
local Picks = O.Picks

local ROW_H = 24
local TITLE = { spell = "Pick a spell", skill = "Pick a skill", profession = "Pick a profession", enchant = "Pick an enchant" }

local p    -- the window, built on first use

local function build()
    p = CreateFrame("Frame", "OverseerPicker", UIParent)
    p:SetSize(560, 460)
    p:SetPoint("CENTER")
    p:SetFrameStrata("DIALOG")
    p:SetToplevel(true)
    p:EnableMouse(true)
    p:SetMovable(true)
    p:RegisterForDrag("LeftButton")
    p:SetScript("OnDragStart", p.StartMoving)
    p:SetScript("OnDragStop", p.StopMovingOrSizing)
    table.insert(UISpecialFrames, "OverseerPicker")   -- Escape closes it
    p.bg = UI:Panel(p, "panel")
    p.bg:SetAllPoints()
    p.rows = {}

    p.title = UI:Text(p, 15, "sectionTitle", C.gold)
    p.title:SetPoint("TOPLEFT", 14, -12)
    p.close = UI:Button(p, "Close", 70, "dark", function() p:Hide() end)
    p.close:SetPoint("TOPRIGHT", -10, -8)

    local classes = {}
    for _, c in ipairs(Picks.Classes()) do classes[#classes + 1] = { value = c.id, label = c.name } end
    p.class = UI:Choice(p, classes, classes[1] and classes[1].value, function() p:Refresh() end, true)
    p.class:SetPoint("TOPLEFT", 14, -40)

    p.filter = UI:Input(p, 260, { placeholder = "Filter by name or id", onChange = function() p:Refresh() end,
        onEnter = function() if p.shown[1] then p:Pick(p.shown[1]) end end })

    local well = UI:Panel(p, "well")
    well:SetPoint("TOPLEFT", 10, -(40 + 2 * (UI.FIELD + 8)))
    well:SetPoint("BOTTOMRIGHT", -10, 10)
    p.scroll, p.child = UI:Scroll(well)
    p.scroll:SetPoint("TOPLEFT", 4, -4)
    p.scroll:SetPoint("BOTTOMRIGHT", -4, 4)
    p.empty = UI:Text(p.child, 12, "body", C.textSoft)
    p.empty:SetPoint("TOPLEFT", 8, -6)

    local function row(i)
        local r = p.rows[i]
        if r then return r end
        r = CreateFrame("Button", nil, p.child)
        r:SetHeight(ROW_H)
        local hl = r:CreateTexture(nil, "BACKGROUND")
        hl:SetTexture("Interface\\Buttons\\WHITE8x8"); hl:SetAllPoints()
        hl:SetVertexColor(C.panel.r, C.panel.g, C.panel.b, 0)
        r.name = UI:Text(r, 13, "medium", C.text)
        r.name:SetPoint("LEFT", 8, 0)
        r.note = UI:Text(r, 11, "caption", C.label)
        r.id = UI:Text(r, 11, "mono", C.labelDim)
        r.id:SetPoint("RIGHT", -8, 0)
        r.note:SetPoint("RIGHT", r.id, "LEFT", -12, 0)
        r.name:SetPoint("RIGHT", r.note, "LEFT", -8, 0)
        r:SetScript("OnEnter", function() hl:SetVertexColor(C.panel.r, C.panel.g, C.panel.b, 0.9) end)
        r:SetScript("OnLeave", function() hl:SetVertexColor(C.panel.r, C.panel.g, C.panel.b, 0) end)
        r:SetScript("OnClick", function(self) p:Pick(self.item) end)
        p.rows[i] = r
        return r
    end

    function p:Refresh()
        local list = Picks.Rows(self.kind, self.filter:GetText(), self.class:GetValue())
        self.shown = list
        for i, it in ipairs(list) do
            local r = row(i)
            r.item = it
            local rank = self.kind == "spell" and Picks.Rank(it.id) or ""
            r.name:SetText(it.label .. (rank ~= "" and ("  |cff9d9d9d" .. rank .. "|r") or ""))
            r.note:SetText(it.note)
            r.id:SetText(it.id)
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
            r:SetPoint("RIGHT", self.child, "RIGHT", 0, 0)
            r:Show()
        end
        for i = #list + 1, #self.rows do self.rows[i]:Hide() end
        self.empty:SetText(#list == 0 and "Nothing matches." or "")
        self.empty:SetShown(#list == 0)
        self.scroll:SetContentHeight(math.max(#list * ROW_H, 30))
    end

    function p:Pick(item)
        local done = self.onPick
        self:Hide()
        if done and item then done(item.value, item) end
    end
end

-- Open the picker for `kind` ("spell", "skill", "profession", "enchant"); onPick(value, row) gets the choice.
function UI:OpenPicker(kind, onPick)
    if not p then build() end
    p.kind, p.onPick = kind, onPick
    p.title:SetText(TITLE[kind] or "Pick")
    local spells = kind == "spell"
    p.class:SetShown(spells)
    if spells then p.class:SetValue(Picks.DefaultClass()) end
    p.filter:ClearAllPoints()
    p.filter:SetPoint("TOPLEFT", 14, spells and -(40 + UI.FIELD + 8) or -40)
    p.filter:SetText("")
    p:Refresh()
    p:Show()
    p:Raise()
    p.filter:SetFocus()
    return p
end
