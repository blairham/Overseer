----------------------------------------------------------------------
-- Overseer - Items > Gift an item: find any item or item set, preview it, give it to anyone.
--
--   left    a search (Items or Sets), then the results: icon, name in its quality color, id. Before a
--           search, the items gifted lately. Click one to preview it, shift-click to link it in chat.
--   right   the preview: your character wearing it (gear only; drag to turn), the item's tooltip text, and
--           the gift: who (a name, Me, Target), how many, into their bags or by mail.
-- A number or a shift-clicked link in the search box is that item directly, no server round trip.
----------------------------------------------------------------------
local O = Overseer
local UI = O.UI
local C = O.Colors
local Items = O.Items

local ROW_H = 30
local MODEL_W = 170

UI:Screen("gift", { Build = function(parent)
    local s = CreateFrame("Frame", nil, parent)
    s.results, s.rows, s.mode = {}, {}, "items"

    ------------------------------------------------------------------ search row
    local modeChoice = UI:Choice(s, { { value = "items", label = "Items" }, { value = "sets", label = "Sets" } }, "items",
        function(v) s.mode = v; s:Find() end, true)
    modeChoice:SetPoint("TOPLEFT", 0, 0)
    s.search = UI:Input(s, 260, { placeholder = "Item name, id, or shift-click an item",
        onEnter = function() s:Find() end,
        onChange = function(t) if Items.Direct(t) then s:Find() end end })
    s.search:SetPoint("LEFT", modeChoice, "RIGHT", 10, 0)
    local find = UI:Button(s, "Find", 70, "primary", function() s:Find() end)
    find:SetPoint("LEFT", s.search, "RIGHT", 6, 0)
    s.info = UI:Text(s, 11, "caption", C.label)
    s.info:SetPoint("LEFT", find, "RIGHT", 10, 0)
    s.info:SetPoint("RIGHT", s, "RIGHT", 0, 0)

    ------------------------------------------------------------------ results (left)
    local left = UI:Panel(s, "well")
    left:SetPoint("TOPLEFT", 0, -(UI.FIELD + 10))
    left:SetPoint("BOTTOMLEFT", 0, 0)
    left:SetPoint("RIGHT", s, "CENTER", -30, 0)
    s.listTitle = UI:Text(left, nil, "colHeader", C.gold2)
    s.listTitle:SetPoint("TOPLEFT", 10, -8)
    s.scroll, s.child = UI:Scroll(left)
    s.scroll:SetPoint("TOPLEFT", 4, -26)
    s.scroll:SetPoint("BOTTOMRIGHT", -4, 4)
    s.empty = UI:Text(s.child, 12, "body", C.textSoft)
    s.empty:SetPoint("TOPLEFT", 8, -6)
    s.empty:SetPoint("RIGHT", -8, 0)
    s.empty:SetWordWrap(true)

    local function row(i)
        local r = s.rows[i]
        if r then return r end
        r = CreateFrame("Button", nil, s.child)
        r:SetHeight(ROW_H)
        local hl = r:CreateTexture(nil, "BACKGROUND")
        hl:SetTexture("Interface\\Buttons\\WHITE8x8"); hl:SetAllPoints()
        hl:SetVertexColor(C.panel.r, C.panel.g, C.panel.b, 0); r.hl = hl
        r.icon = r:CreateTexture(nil, "ARTWORK")
        r.icon:SetSize(24, 24); r.icon:SetPoint("LEFT", 6, 0)
        r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        r.name = UI:Text(r, 13, "medium", C.text)
        r.name:SetPoint("LEFT", r.icon, "RIGHT", 8, 0)
        r.name:SetPoint("RIGHT", -60, 0)
        r.id = UI:Text(r, 11, "mono", C.labelDim)
        r.id:SetPoint("RIGHT", -8, 0)
        r:SetScript("OnEnter", function(self)
            if not self.selected then hl:SetVertexColor(C.panel.r, C.panel.g, C.panel.b, 0.9) end
        end)
        r:SetScript("OnLeave", function(self)
            if not self.selected then hl:SetVertexColor(C.panel.r, C.panel.g, C.panel.b, 0) end
        end)
        r:SetScript("OnClick", function(self)
            if IsModifiedClick and IsModifiedClick("CHATLINK") and self.item and not self.item.set then
                local info = Items.Info(self.item.id)
                if info.link and ChatEdit_InsertLink then ChatEdit_InsertLink(info.link) end
                return
            end
            s:Select(self.item)
        end)
        s.rows[i] = r
        return r
    end

    function s:PaintRow(r)
        local item = r.item
        if item.set then
            r.icon:SetTexture("Interface\\Icons\\INV_Chest_Plate03")
            r.name:SetText(item.name)
            r.name:SetTextColor(C.gold2.r, C.gold2.g, C.gold2.b)
        else
            local info = Items.Info(item.id)
            r.icon:SetTexture(info.icon)
            r.name:SetText(info.name or item.name)
            local q = info.quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[info.quality]
            local col = q or C.text
            r.name:SetTextColor(col.r, col.g, col.b)
        end
        r.id:SetText(item.id)
        r.selected = self.selected == item
        r.hl:SetVertexColor(C.wood.r, C.wood.g, C.wood.b, r.selected and 1 or 0)
    end

    function s:ShowList(list, title, emptyText)
        self.results = list
        self.listTitle:SetText(title)
        for i, item in ipairs(list) do
            local r = row(i)
            r.item = item
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
            r:SetPoint("RIGHT", self.child, "RIGHT", 0, 0)
            self:PaintRow(r)
            r:Show()
        end
        for i = #list + 1, #self.rows do self.rows[i]:Hide() end
        self.empty:SetText(emptyText or "")
        self.empty:SetShown(#list == 0)
        self.scroll:SetContentHeight(math.max(#list * ROW_H, 40))
        self.scroll:ScrollToTop()
    end

    function s:ShowRecent()
        local recent = Items:Recent()
        self:ShowList(recent, "Gifted lately",
            "Search for any item by name, type its id, or shift-click an item from your bags or a chat link into the box.\n\n" ..
            "Then choose who gets it, how many, and whether it goes straight into their bags or by mail.")
    end

    function s:Find()
        local text = self.search:GetText()
        if text == "" then return self:ShowRecent() end
        self.info:SetText("Searching...")
        local lookup = self.mode == "sets" and Items.LookupSets or Items.Lookup
        lookup(Items, text, function(results, info)
            if info.tooShort then
                self.info:SetText("Type at least two letters.")
                return
            end
            local n = #results
            local what = self.mode == "sets" and "set" or "item"
            self.info:SetText(info.direct and "" or (n == 0 and ("No " .. what .. " found.") or
                (string.format("%d %s%s", n, what, n == 1 and "" or "s") .. (info.capped and " (the server stopped at its limit; be more specific)" or ""))))
            self:ShowList(results, self.mode == "sets" and "Item sets" or "Items", "Nothing matched.")
            if n == 1 then self:Select(results[1]) end
        end)
    end

    ------------------------------------------------------------------ preview and gift (right)
    local right = UI:Panel(s, "panel")
    right:SetPoint("TOPLEFT", s, "TOP", -22, -(UI.FIELD + 10))
    right:SetPoint("BOTTOMRIGHT", 0, 0)
    s.right = right

    s.star = UI:StarButton(right, "item", function()
        local item = s.selected
        if not item or item.set then return nil end
        return { id = item.id, name = Items.Info(item.id).name or item.name }
    end)
    s.star:SetPoint("TOPRIGHT", -10, -8)
    s.pTitle = UI:Text(right, 15, "sectionTitle", C.gold)
    s.pTitle:SetPoint("TOPLEFT", 12, -12)
    s.pTitle:SetPoint("RIGHT", s.star, "LEFT", -8, 0)
    s.pTitle:SetText("Choose an item")

    -- Your character wearing it.
    local model = CreateFrame("DressUpModel", nil, right)
    model:SetPoint("TOPLEFT", 8, -36)
    model:SetSize(MODEL_W, 220)
    model:EnableMouse(true)
    model:SetScript("OnMouseDown", function(self) self.turning = GetCursorPosition() end)
    model:SetScript("OnMouseUp", function(self) self.turning = nil end)
    model:SetScript("OnUpdate", function(self)
        if not self.turning then return end
        local x = GetCursorPosition()
        self.facing = (self.facing or 0) + (x - self.turning) * 0.02
        self.turning = x
        self:SetFacing(self.facing)
    end)
    model:Hide()
    s.model = model
    s.modelHint = UI:Text(right, 10, "caption", C.labelDim)
    s.modelHint:SetPoint("TOP", model, "BOTTOM", 0, -2)
    s.modelHint:SetText("Drag to turn")

    -- The item's tooltip text, drawn as the panel's own text. Not a shown GameTooltip: a tooltip addon
    -- (PrettyTooltip and the like) redraws any shown, anchored tooltip in a frame of its own at the TOOLTIP
    -- strata, so an inline one escaped the panel, covered the form and stayed up for as long as the item
    -- was selected. A scanner that is never anchored reads the lines; they go in a scroll area right of the
    -- model and above the form. The screen shows no floating tooltip at all: the panel is the preview.
    local scan = CreateFrame("GameTooltip", "OverseerGiftScanner", UIParent, "GameTooltipTemplate")
    local tipBox, tipChild = UI:Scroll(right)
    tipBox:Hide()
    s.scan, s.tipBox, s.tipLines = scan, tipBox, {}

    -- The item's tooltip as lines: { left, right, r, g, b, rr, rg, rb }.
    function s:ReadTip(id)
        scan:SetOwner(UIParent, "ANCHOR_NONE")
        scan:ClearLines()
        scan:SetHyperlink("item:" .. id)
        local lines = {}
        for i = 1, scan:NumLines() or 0 do
            local l, r = _G["OverseerGiftScannerTextLeft" .. i], _G["OverseerGiftScannerTextRight" .. i]
            local lt = l and l:GetText()
            local rt = r and r:IsShown() and r:GetText()
            if (lt and lt ~= "") or (rt and rt ~= "") then
                local line = { left = lt or "" }
                line.r, line.g, line.b = 1, 1, 1
                if l then line.r, line.g, line.b = l:GetTextColor() end
                if rt and rt ~= "" then
                    line.right = rt
                    line.rr, line.rg, line.rb = r:GetTextColor()
                end
                lines[#lines + 1] = line
            end
        end
        scan:Hide()
        return lines
    end

    function s:DrawTip(lines)
        local width = self.tipBox:ContentWidth() - 8
        local y = 4
        for i, line in ipairs(lines) do
            local row = self.tipLines[i]
            if not row then
                row = { left = UI:Text(tipChild, i == 1 and 14 or 12, i == 1 and "medium" or "body"),
                        right = UI:Text(tipChild, 12, "body") }
                row.left:SetWordWrap(true)
                row.right:SetJustifyH("RIGHT")
                self.tipLines[i] = row
            end
            row.left:ClearAllPoints()
            row.left:SetPoint("TOPLEFT", tipChild, "TOPLEFT", 4, -y)
            row.left:SetText(line.left)
            row.left:SetTextColor(line.r or 1, line.g or 1, line.b or 1)
            row.left:Show()
            if line.right then
                row.right:ClearAllPoints()
                row.right:SetPoint("TOPRIGHT", tipChild, "TOPRIGHT", -4, -y)
                row.right:SetText(line.right)
                row.right:SetTextColor(line.rr or 1, line.rg or 1, line.rb or 1)
                row.right:Show()
                row.left:SetWidth(math.max(20, width - row.right:GetStringWidth() - 12))
            else
                row.right:Hide()
                row.left:SetWidth(width)
            end
            y = y + row.left:GetStringHeight() + (i == 1 and 6 or 3)
        end
        for i = #lines + 1, #self.tipLines do
            self.tipLines[i].left:Hide(); self.tipLines[i].right:Hide()
        end
        self.tipBox:SetShown(#lines > 0)
        self.tipBox:SetContentHeight(y + 4)
        self.tipBox:ScrollToTop()
    end

    -- The preview's lines for the selected item; nil when it has none.
    function s:TipLines()
        local item = self.selected
        if not item then return nil end
        if not item.set then return self:ReadTip(item.id) end
        if Items.SetPieces(item.id) then return nil end
        return {
            { left = item.name, r = 1, g = 0.82, b = 0 },
            { left = "Item set " .. item.id },
            { left = "This client can't list the set's pieces, so there's no preview. Into bags still gives every piece.",
              r = 0.8, g = 0.8, b = 0.8 },
        }
    end

    -- Who, how many, how.
    local form = CreateFrame("Frame", nil, right)
    form:SetPoint("BOTTOMLEFT", 12, 12)
    form:SetPoint("BOTTOMRIGHT", -12, 12)
    form:SetHeight(200)
    s.form = form
    tipBox:SetPoint("BOTTOMRIGHT", form, "TOPRIGHT", 0, 8)
    tipBox:HookScript("OnSizeChanged", function() if tipBox:IsShown() then s:DrawTip(s:TipLines() or {}) end end)

    local function caption(textValue, anchor, dy)
        local t = UI:Text(form, 11, "caption", C.label)
        t:SetPoint("TOPLEFT", anchor or form, anchor and "BOTTOMLEFT" or "TOPLEFT", 0, dy or 0)
        t:SetText(textValue)
        return t
    end

    local whoCap = caption("For")
    s.who = UI:Input(form, 170, { placeholder = "Character name", onChange = function() s:Preview() end,
        onEnter = function() s:Gift() end })
    s.who:SetPoint("TOPLEFT", whoCap, "BOTTOMLEFT", 0, -3)
    local meBtn = UI:Button(form, "Me", 44, "dark", function() s.who:SetText(UnitName("player")); s:Preview() end)
    meBtn:SetPoint("LEFT", s.who, "RIGHT", 6, 0)
    local tgtBtn = UI:Button(form, "Target", 64, "dark", function()
        if UnitExists("target") and UnitIsPlayer("target") then s.who:SetText((UnitName("target"))) else O:Print("Target a player first.") end
        s:Preview()
    end)
    tgtBtn:SetPoint("LEFT", meBtn, "RIGHT", 4, 0)

    local countCap = caption("How many", s.who, -8)
    s.count = UI:Input(form, 70, { onChange = function() s:Preview() end, onEnter = function() s:Gift() end })
    s.count:SetText("1")
    s.count:SetPoint("TOPLEFT", countCap, "BOTTOMLEFT", 0, -3)
    local px = 6
    s.quick = {}
    for _, n in ipairs({ 1, 5, 20, "Stack" }) do
        local b = UI:Button(form, tostring(n), n == "Stack" and 54 or 36, "darkpill", function()
            if n == "Stack" then
                local info = s.selected and not s.selected.set and Items.Info(s.selected.id)
                s.count:SetText(tostring(info and info.stack or 1))
            else
                s.count:SetText(tostring(n))
            end
            s:Preview()
        end)
        b:SetHeight(UI.FIELD - 2)
        b:SetPoint("LEFT", s.count, "RIGHT", px, 0)
        px = px + b:GetWidth() + 4
        s.quick[#s.quick + 1] = b
    end

    local howCap = caption("Deliver", s.count, -8)
    s.how = UI:Choice(form, { { value = "bags", label = "Into their bags" }, { value = "mail", label = "By mail" } }, "bags",
        function() s:Layout(); s:Preview() end, true)
    s.how:SetPoint("TOPLEFT", howCap, "BOTTOMLEFT", 0, -3)

    s.subject = UI:Input(form, 150, { placeholder = "Mail subject", onChange = function() s:Preview() end })
    s.subject:SetPoint("LEFT", s.how, "RIGHT", 10, 0)
    s.body = UI:Input(form, 150, { placeholder = "Mail text", onChange = function() s:Preview() end })
    s.body:SetPoint("LEFT", s.subject, "RIGHT", 6, 0)

    s.giftBtn = UI:Button(form, "Gift", 90, "primary", function() s:Gift() end)
    s.giftBtn:SetPoint("TOPLEFT", s.how, "BOTTOMLEFT", 0, -12)
    s.cmd = UI:Text(form, 11, "mono", C.labelDim)
    s.cmd:SetPoint("LEFT", s.giftBtn, "RIGHT", 10, 0)
    s.cmd:SetPoint("RIGHT", form, "RIGHT", 0, 0)
    s.result = UI:Text(form, 11, "body", C.textSoft)
    s.result:SetPoint("TOPLEFT", s.giftBtn, "BOTTOMLEFT", 0, -6)
    s.result:SetPoint("RIGHT", form, "RIGHT", 0, 0)
    s.result:SetWordWrap(true)

    function s:Layout()
        local mail = self.how:GetValue() == "mail"
        self.subject:SetShown(mail)
        self.body:SetShown(mail)
        local isSet = self.selected and self.selected.set
        self.count:SetShown(not isSet)
        countCap:SetShown(not isSet)
        for _, b in ipairs(self.quick) do b:SetShown(not isSet) end
    end

    -- The command the Gift button will send, or why it can't yet.
    function s:Command()
        local item = self.selected
        if not item then return nil, "Choose an item on the left." end
        if item.set then
            return Items:SetGiftCommand(item, self.who:GetText(), self.how:GetValue(), self.subject:GetText(), self.body:GetText())
        end
        return Items:GiftCommand(item.id, self.who:GetText(), self.count:GetText(), self.how:GetValue(),
            self.subject:GetText(), self.body:GetText())
    end

    function s:Preview()
        local cmd, why = self:Command()
        if cmd then
            local note = ""
            if self.selected and self.selected.set and self.how:GetValue() == "bags" then
                note = "   (goes to your target, or you with no player targeted)"
            end
            self.cmd:SetText("." .. cmd .. note)
            self.cmd:SetTextColor(C.labelDim.r, C.labelDim.g, C.labelDim.b)
        else
            self.cmd:SetText(why or "")
            self.cmd:SetTextColor(C.warn.r, C.warn.g, C.warn.b)
        end
        self.giftBtn:SetEnabled(cmd ~= nil)
    end

    function s:ShowItemPreview()
        local item = self.selected
        self.model:Hide(); self.modelHint:Hide()
        if not item then self.tipBox:Hide(); return end
        local pieces = item.set and Items.SetPieces(item.id) or nil
        local wearable = item.set and pieces ~= nil
            or (not item.set and ((C_Item and C_Item.IsEquippableItem and C_Item.IsEquippableItem(item.id))
                                   or (IsEquippableItem and IsEquippableItem(item.id))))
        local tipLeft = 12
        if wearable then
            self.model:Show(); self.modelHint:Show()
            self.model:SetUnit("player")
            if self.model.Dress then self.model:Dress() end
            self.model.facing = 0
            self.model:SetFacing(0)
            if pieces then
                for _, id in ipairs(pieces) do self.model:TryOn("item:" .. id) end
            else
                self.model:TryOn("item:" .. item.id)
            end
            tipLeft = MODEL_W + 16
        end
        self.tipBox:ClearAllPoints()
        self.tipBox:SetPoint("TOPLEFT", self.right, "TOPLEFT", tipLeft, -36)
        self.tipBox:SetPoint("BOTTOMRIGHT", self.form, "TOPRIGHT", 0, 8)
        self:DrawTip(self:TipLines() or {})
    end

    function s:Select(item)
        self.selected = item
        if item then
            local info = not item.set and Items.Info(item.id)
            self.pTitle:SetText((info and info.name) or item.name)
        else
            self.pTitle:SetText("Choose an item")
        end
        for _, r in ipairs(self.rows) do if r:IsShown() and r.item then self:PaintRow(r) end end
        self.star:Refresh()
        self:ShowItemPreview()
        self:Layout()
        self:Preview()
    end

    function s:Gift()
        local cmd, why = self:Command()
        if not cmd then
            self.result:SetText(why)
            return
        end
        local item = self.selected
        local label = item.set and ("Gift set " .. item.name) or ("Gift " .. (Items.Info(item.id).name or item.name))
        if not item.set then Items:Remember({ id = item.id, name = Items.Info(item.id).name or item.name }) end
        self.result:SetText("Sending...")
        O.Transport:Run(cmd, function(req)
            local _, word = UI:StatusInk(req.status)
            local col = UI:StatusColor(req.status)
            local first = req.lines[1] or ""
            s.result:SetText(O:ColorCode(col) .. word .. "|r  " .. first)
        end, { source = "gift", label = label })
    end

    -- Opened with an item (a favorite): that item, selected.
    function s:OnOpen(_, item)
        if item and item.id then
            self.opened = true
            self:Select({ id = tonumber(item.id), name = item.name })
            self:Layout()
        end
        if not self.opened then
            self.opened = true
            self:ShowRecent()
            self:Layout()
            self:Preview()
        end
        if self.who:GetText() == "" and UnitExists("target") and UnitIsPlayer("target") then
            self.who:SetText((UnitName("target")))
            self:Preview()
        end
    end

    -- Item names and icons arrive from the server a moment after first asked for.
    O:Listen("ITEM_INFO", function()
        if not s:IsVisible() then return end
        for _, r in ipairs(s.rows) do if r:IsShown() and r.item then s:PaintRow(r) end end
        if s.selected and not s.selected.set then
            local info = Items.Info(s.selected.id)
            if info.name then s.pTitle:SetText(info.name) end
            s:DrawTip(s:TipLines() or {})   -- the first read may have been "Retrieving item information"
        end
    end)
    return s
end })
