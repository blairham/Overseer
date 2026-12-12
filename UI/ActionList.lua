----------------------------------------------------------------------
-- Overseer - catalog actions drawn as cards.
--
-- A card: the action's name, a line on what it does and what it works on, its fields, a Run button, the
-- exact command it will send (so the interface teaches the commands), and the server's answer underneath.
--   * a field with `picker` has a Pick... button that opens a list (spells, skills, professions)
--   * an action whose only field is an on/off choice is two buttons that run at once (On, Off)
--   * a destructive action asks first, naming the command
--   * on a screen with a subject bar (players), every Player field takes the name typed there
----------------------------------------------------------------------
local O = Overseer
local UI = O.UI
local C = O.Colors

local FIELD_W = { player = 170, text = 220, quoted = 220, number = 100 }
local BLOCK_H = 44     -- a field's caption and box
local MAX_LINES = 14   -- output lines shown under a card

local function isToggle(action)
    local f = action.fields
    return f and #f == 1 and f[1].type == "choice" and #f[1].options == 2
end

local TARGET_NOTE = {
    player   = "Works on your target, or on you with nothing targeted.",
    creature = "Target a creature first.",
    object   = "Works on the nearest object.",
}

----------------------------------------------------------------------
-- One card
----------------------------------------------------------------------
local function buildCard(list, action)
    local card = UI:Card(list.child)
    card.action, card.blocks = action, {}

    card.title = UI:Text(card, 14, "sectionTitle", action.danger and C.inkBad or C.paperTitle)
    card.title:SetText(action.label)
    local note = action.desc
    if action.target then note = (note and (note .. " ") or "") .. TARGET_NOTE[action.target] end
    if note then
        card.desc = UI:Text(card, 12, "body", C.paperSoft)
        card.desc:SetWordWrap(true)
        card.desc:SetText(note)
    end

    if isToggle(action) then
        card.toggle = true
        local f = action.fields[1]
        card.onBtn = UI:Button(card, f.options[1].label, 56, "pill", function() list:Run(card, { [f.key] = f.options[1].value }) end)
        card.offBtn = UI:Button(card, f.options[2].label, 56, "pill", function() list:Run(card, { [f.key] = f.options[2].value }) end)
        card.onBtn:SetHeight(UI.FIELD - 2); card.offBtn:SetHeight(UI.FIELD - 2)
    else
        for _, f in ipairs(action.fields or {}) do
            local bySubject = list.subject and f.type == "player" and f.key == "name"
            if not bySubject then
                local block = CreateFrame("Frame", nil, card)
                block.field = f
                block.caption = UI:Text(block, 11, "caption", C.paperSoft)
                block.caption:SetPoint("TOPLEFT", 0, 0)
                block.caption:SetText(f.label .. (f.optional and "  (optional)" or ""))
                if f.type == "choice" then
                    block.widget = UI:Choice(block, f.options, f.default, function() list:Preview(card) end)
                    block.w = math.max(block.widget:GetWidth(), 120)
                else
                    block.widget = UI:Input(block, FIELD_W[f.type] or 200, {
                        paper = true, placeholder = f.placeholder,
                        onChange = function() list:Preview(card) end,
                        onEnter = function() list:Run(card) end,
                    })
                    if f.default then block.widget:SetText(f.default) end
                    block.w = FIELD_W[f.type] or 200
                    -- A list to choose from instead of typing an id (UI/Picker.lua).
                    if f.picker then
                        block.pick = UI:Button(block, "Pick...", 64, "pill", function()
                            UI:OpenPicker(f.picker, function(value)
                                block.widget:SetText(value)
                                list:Preview(card)
                            end)
                        end)
                        block.pick:SetHeight(UI.FIELD - 2)
                        block.pick:SetPoint("LEFT", block.widget, "RIGHT", 6, 0)
                        block.w = block.w + 70
                    end
                end
                block.widget:SetPoint("TOPLEFT", 0, -16)
                block.caption:SetWidth(block.w)
                block:SetSize(block.w, BLOCK_H)
                card.blocks[#card.blocks + 1] = block
            end
        end
        card.run = UI:Button(card, action.danger and "Run..." or "Run", 84, action.danger and "danger" or "primary",
            function() list:Run(card) end)
        card.preview = UI:Text(card, 11, "mono", C.paperSoft)
    end
    card.out = UI:Text(card, 11, "mono", C.paperInk)
    card.out:SetWordWrap(true)
    card.out:SetJustifyV("TOP")
    card.status = UI:Text(card, 11, "badge", C.paperSoft)
    return card
end

-- Lay a card out at `width`; returns its height.
local function layoutCard(card, width)
    local pad = UI.PAD
    local y = -10
    card.title:ClearAllPoints()
    card.title:SetPoint("TOPLEFT", pad, y)
    if card.toggle then
        card.offBtn:ClearAllPoints(); card.onBtn:ClearAllPoints()
        card.offBtn:SetPoint("TOPRIGHT", -pad, -8)
        card.onBtn:SetPoint("RIGHT", card.offBtn, "LEFT", -4, 0)
        card.title:SetPoint("RIGHT", card.onBtn, "LEFT", -8, 0)
    else
        card.title:SetPoint("RIGHT", -pad, 0)
    end
    y = y - 20
    if card.desc then
        card.desc:ClearAllPoints()
        card.desc:SetPoint("TOPLEFT", pad, y)
        card.desc:SetWidth(width - 2 * pad - (card.toggle and 130 or 0))
        y = y - math.ceil(card.desc:GetStringHeight()) - 4
    end
    if card.toggle then
        y = math.min(y, -38)
    else
        local x, rowTop = pad, y - 4
        for _, b in ipairs(card.blocks) do
            if x > pad and x + b.w > width - pad then
                x, rowTop = pad, rowTop - BLOCK_H - 2
            end
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", x, rowTop)
            x = x + b.w + 12
        end
        y = #card.blocks > 0 and (rowTop - BLOCK_H - 4) or (y - 4)
        card.run:ClearAllPoints()
        card.run:SetPoint("TOPLEFT", pad, y)
        card.preview:ClearAllPoints()
        card.preview:SetPoint("LEFT", card.run, "RIGHT", 10, 0)
        card.preview:SetPoint("RIGHT", card, "RIGHT", -pad, 0)
        y = y - UI.FIELD - 6
    end
    card.status:ClearAllPoints()
    card.out:ClearAllPoints()
    if card.status:GetText() and card.status:GetText() ~= "" then
        card.status:SetPoint("TOPLEFT", pad, y)
        y = y - 16
        card.out:SetPoint("TOPLEFT", pad, y)
        card.out:SetWidth(width - 2 * pad)
        local h = (card.out:GetText() and card.out:GetText() ~= "") and math.ceil(card.out:GetStringHeight()) or 0
        y = y - h - 4
    end
    local height = -y + 8
    card:SetHeight(height)
    return height
end

----------------------------------------------------------------------
-- The list
----------------------------------------------------------------------
-- opts.subject = "player": draw the player bar.
function UI:ActionList(parent, opts)
    opts = opts or {}
    local list = CreateFrame("Frame", nil, parent)
    list.cards, list.order = {}, {}
    list.subject = opts.subject

    local top = 0
    if opts.subject == "player" then
        local bar = UI:Panel(list, "panel")
        bar:SetPoint("TOPLEFT", 0, 0)
        bar:SetPoint("TOPRIGHT", -8, 0)
        bar:SetHeight(UI.FIELD + 20)
        local lab = UI:Text(bar, 13, "medium", C.gold2)
        lab:SetPoint("LEFT", UI.PAD, 0)
        lab:SetText("Player")
        list.who = UI:Input(bar, 200, { placeholder = "Character name",
            onChange = function() list:PreviewAll() end, onEnter = function(t) list.who:ClearFocus() end })
        list.who:SetPoint("LEFT", lab, "RIGHT", 10, 0)
        local tgt = UI:Button(bar, "Use target", 90, "dark", function() list:UseTarget(true) end)
        tgt:SetPoint("LEFT", list.who, "RIGHT", 8, 0)
        local me = UI:Button(bar, "Me", 50, "dark", function() list.who:SetText(UnitName("player")); list:PreviewAll() end)
        me:SetPoint("LEFT", tgt, "RIGHT", 6, 0)
        list.star = UI:StarButton(bar, "player", function()
            local name = O.Favorites.Id("player", list.who:GetText())
            return name and { id = name, name = name } or nil
        end)
        list.star:SetPoint("LEFT", me, "RIGHT", 6, 0)
        local hint = UI:Text(bar, 11, "caption", C.label)
        hint:SetPoint("LEFT", list.star, "RIGHT", 12, 0)
        hint:SetPoint("RIGHT", -UI.PAD, 0)
        hint:SetText("Every action below uses this player.")
        list.subjectBar = bar
        top = UI.FIELD + 28
    end

    list.scroll, list.child = UI:Scroll(list)
    list.scroll:SetPoint("TOPLEFT", 0, -top)
    list.scroll:SetPoint("BOTTOMRIGHT", 0, 0)
    list.scroll:HookScript("OnSizeChanged", function() list:Relayout() end)

    list.empty = UI:Text(list.child, 13, "body", C.textSoft)
    list.empty:SetPoint("TOPLEFT", 4, -4)
    list.empty:Hide()

    function list:UseTarget(force)
        if not self.who then return end
        if UnitExists("target") and UnitIsPlayer("target") then
            -- The first value only: TrinityCore looks characters up by bare name and has no realm suffix.
            local name = UnitName("target")
            if force or self.who:GetText() == "" then self.who:SetText(name) end
        elseif force then
            O:Print("Target a player first.")
        end
        self:PreviewAll()
    end

    function list:SetSubject(name)
        if self.who and name then self.who:SetText(name); self:PreviewAll() end
    end

    function list:Values(card, extra)
        local values = {}
        for _, b in ipairs(card.blocks) do
            values[b.field.key] = b.field.type == "choice" and b.widget:GetValue() or b.widget:GetText()
        end
        if self.who then values.name = self.who:GetText() end
        for k, v in pairs(extra or {}) do values[k] = v end
        return values
    end

    function list:Preview(card)
        if not card.preview then return end
        local cmd, why = O.Catalog:Render(card.action, self:Values(card))
        if cmd then
            card.preview:SetText("." .. cmd)
            card.preview:SetTextColor(C.paperSoft.r, C.paperSoft.g, C.paperSoft.b)
        else
            if self.who and why and why:find("^Player") then why = "Type a player name at the top." end
            card.preview:SetText(why or "")
            card.preview:SetTextColor(C.paperRule.r, C.paperRule.g, C.paperRule.b)
        end
    end

    function list:PreviewAll()
        if self.star then self.star:Refresh() end
        for _, card in pairs(self.cards) do if card:IsShown() then self:Preview(card) end end
    end

    function list:ShowResult(card, req)
        local ink, word = UI:StatusInk(req.status)
        card.status:SetText(UI:ForPaper(word .. "  ." .. req.cmd))
        card.status:SetTextColor(ink.r, ink.g, ink.b)
        local lines = {}
        for i = 1, math.min(#req.lines, MAX_LINES) do lines[i] = req.lines[i] end
        if #req.lines > MAX_LINES then lines[#lines + 1] = string.format("... %d more lines in the Console", #req.lines - MAX_LINES) end
        card.out:SetText(UI:ForPaper(table.concat(lines, "\n")))
        self:Relayout()
    end

    function list:ShowError(card, text)
        card.status:SetText(text)
        card.status:SetTextColor(C.inkBad.r, C.inkBad.g, C.inkBad.b)
        card.out:SetText("")
        self:Relayout()
    end

    function list:Run(card, extra)
        local action = card.action
        local cmd, why = O.Catalog:Render(action, self:Values(card, extra))
        if not cmd then
            if self.who and why and why:find("^Player") then why = "Type a player name at the top first." end
            return self:ShowError(card, why)
        end
        local function go()
            card.req = O.Transport:Run(cmd, function(req) list:ShowResult(card, req) end,
                { source = "card", label = action.label })
            if card.req then self:ShowResult(card, card.req) end
        end
        if action.danger and O:Setting("confirmDanger") then
            UI:Confirm(action.label .. "?\n\n|cffffd100." .. cmd .. "|r", go)
        else
            go()
        end
    end

    -- Show these actions, in order.
    function list:SetActions(actions, emptyText)
        for _, card in pairs(self.cards) do card:Hide() end
        self.order = {}
        for _, a in ipairs(actions) do
            local card = self.cards[a.id]
            if not card then
                card = buildCard(self, a)
                self.cards[a.id] = card
            end
            card:Show()
            self.order[#self.order + 1] = card
            self:Preview(card)
        end
        self.empty:SetText(emptyText or "")
        self.empty:SetShown(#actions == 0 and emptyText ~= nil)
        self:Relayout()
        self.scroll:ScrollToTop()
    end

    function list:Relayout()
        local width = self.scroll:ContentWidth()
        if width < 50 then return end
        local y = 0
        for _, card in ipairs(self.order) do
            card:ClearAllPoints()
            card:SetPoint("TOPLEFT", self.child, "TOPLEFT", 0, -y)
            card:SetWidth(width)
            y = y + layoutCard(card, width) + 12
        end
        self.scroll:SetContentHeight(y + (#self.order == 0 and 30 or 0))
    end

    -- Toggles show the state Overseer last set.
    local function paintToggles()
        for _, card in pairs(list.cards) do
            if card.toggle then
                local key = O.State.TOGGLES[card.action.id]
                local v = key and O.State:Get(key)
                card.onBtn:SetSelected(v == true)
                card.offBtn:SetSelected(v == false)
            end
        end
    end
    O:Listen("STATE_CHANGED", paintToggles)
    O:Listen("REQUEST_OUTPUT", function(req)
        for _, card in pairs(list.cards) do
            if card.req == req and card:IsVisible() then list:ShowResult(card, req) end
        end
    end)
    local origSet = list.SetActions
    function list:SetActions(...)
        origSet(self, ...)
        paintToggles()
    end
    return list
end
