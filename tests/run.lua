-- Headless tests: lua tests/run.lua (from the repository root).
local root = arg and arg[1] or "."
package.path = root .. "/tests/?.lua;" .. package.path
local W = require("wow")

local passed, failed = 0, 0
local function check(cond, what)
    if cond then passed = passed + 1 else failed = failed + 1; print("FAIL: " .. what) end
end
local function eq(a, b, what) check(a == b, what .. " (got " .. tostring(a) .. ", want " .. tostring(b) .. ")") end

W.load(root)
local function sentSince(n, text)
    for i = n + 1, #W.sent do if W.sent[i].text:find(text, 1, true) then return true end end
    return false
end
local O = Overseer
W.fire("ADDON_LOADED", "Overseer")
check(O.started, "boot ran")
eq(W.prefix, "TrinityCore", "the addon channel prefix is registered")
for _, msg in ipairs(W.printed) do check(not msg:find("could not start"), "every module started: " .. msg) end

------------------------------------------------------------------ the catalog
local ids = {}
for _, a in ipairs(O.Catalog.actions) do
    check(not ids[a.id], "unique action id " .. a.id)
    ids[a.id] = true
    check(O.UI:Room(a.room) ~= nil, a.id .. ": room " .. tostring(a.room) .. " exists")
    local found = false
    for _, e in ipairs(O.UI:Room(a.room) and O.UI:Room(a.room).entries or {}) do if e.id == a.entry then found = true end end
    check(found, a.id .. ": entry " .. tostring(a.entry) .. " exists in room " .. a.room)
    -- Every {key} in the template has a field, and every field appears in the template.
    for key in a.cmd:gmatch("{([%w_]+)}") do
        local has = false
        for _, f in ipairs(a.fields or {}) do if f.key == key then has = true end end
        check(has, a.id .. ": {" .. key .. "} has a field")
    end
    for _, f in ipairs(a.fields or {}) do check(a.cmd:find("{" .. f.key .. "}", 1, true) ~= nil, a.id .. ": field " .. f.key .. " is used") end
    -- Filled with sample values it renders a command with nothing left unresolved.
    local values = {}
    for _, f in ipairs(a.fields or {}) do
        values[f.key] = f.type == "number" and "5" or (f.type == "choice" and f.options[1].value or (f.type == "player" and "Arthas" or "word"))
    end
    local cmd, why = O.Catalog:Render(a, values)
    check(cmd ~= nil and not cmd:find("[{}]"), a.id .. " renders (" .. tostring(cmd or why) .. ")")
end
-- Every room entry without a custom screen has at least one action.
for _, r in ipairs(O.UI.ROOMS) do
    for _, e in ipairs(r.entries) do
        if not e.screen then check(#O.Catalog:For(r.id, e.id) > 0, "entry " .. r.id .. "/" .. e.id .. " has actions") end
    end
end

local A = O.Catalog.byId
eq(O.Catalog:Render(A["md.banchar"], { name = "Arthas", duration = "7d", reason = "spamming trade" }),
   "ban character Arthas 7d spamming trade", "ban renders in TrinityCore's order")
eq(O.Catalog:Render(A["pl.revive"], {}), "revive", "an empty optional player acts on the target")
eq(O.Catalog:Render(A["md.kick"], { name = "Arthas" }), "kick Arthas", "an empty optional reason is dropped")
eq(O.Catalog:Render(A["it.mail"], { name = "Jaina", subject = 'Say "hi"', body = "Welcome" }),
   [[send mail Jaina "Say 'hi'" "Welcome"]], "quoted fields are quoted, inner quotes softened")
eq(O.Catalog:Render(A["tr.xyz"], { x = "1", y = "2" }), "go xyz 1 2", "optional trailing numbers are dropped")
eq(O.Catalog:Render(A["me.speed"], {}), "modify speed all 1", "a default fills an empty required field")
local _, why = O.Catalog:Render(A["pl.summon"], {})
check(why and why:find("needed"), "a missing required field is refused")
_, why = O.Catalog:Render(A["pl.level"], { name = "Arthas", level = "abc" })
check(why and why:find("number"), "a non-number is refused")
_, why = O.Catalog:Render(A["pl.appear"], { name = "Two Words" })
check(why and why:find("spaces"), "a name with spaces is refused")
eq(O.Catalog:Render(A["pl.levelup"], { name = "Justice-Thunderfury", levels = "24" }), "levelup Justice 24",
   "a realm suffix is dropped: the server looks characters up by bare name")
eq(O.Catalog:Render(A["pl.level"], { name = "Justice-Thunderfury", level = "25" }), "character level Justice 25",
   "a realm suffix is dropped from character level too")
eq(O.Catalog:Render(A["wd.announce"], { text = "100% off" }), "announce 100% off", "a percent sign survives the template")
check(#O.Catalog:Search("ban") >= 4, "search finds the ban actions")
check(#O.Catalog:Search("reload loot") == 1, "search needs every word")
check(#O.Catalog:Search("zzzz") == 0, "search can find nothing")
eq(O.Catalog:Render(A["bt.add"], {}), "bot add priest dps", "bot add defaults to a damage priest")
eq(O.Catalog:Render(A["bt.add"], { class = "warrior", role = "tank" }), "bot add warrior tank", "bot add takes class then role")
eq(O.Catalog:Render(A["bt.call"], {}), "bot call all", "calling with no name brings every bot")
check(select(2, O.Catalog:Render(A["bt.dismiss"], {})) ~= nil, "sending a bot home needs a name")
eq(O.Catalog:Render(A["bt.broker.6110000"], {}), "go creature id 6110000", "a broker card goes to that broker")
check(#O.Catalog:For("bots", "hire") == 2 + 40, "every hire broker has a card")
check(#O.Catalog:Search("goldshire") == 1, "a town finds its broker")
check(A["bt.broker.6110201"].label == "Go to Booty Bay (Black Market Broker)", "an entry's block names the broker kind")
check(A["bt.status"] ~= nil and A["bt.wipefleet"] ~= nil, "the fleet actions stay in the catalog")

-- ForeverGMPanel parity: each command that panel sends is a catalog action rendering exactly this, in the
-- argument order of the ForeverCore handler (cs_*.cpp, cs_playerbot_v2.cpp).
local parity = {
    { "bt.status", {}, "playerbot status" },
    { "bt.list", {}, "playerbot list" },
    { "bt.list", { page = "2" }, "playerbot list 2" },
    { "bt.count", {}, "playerbot count" },
    { "bt.health", {}, "playerbot health" },
    { "bt.fleethealth", {}, "playerbot fleethealth" },
    { "bt.activity", {}, "playerbot activity" },
    { "bt.levels", {}, "playerbot levels" },
    { "bt.maps", {}, "playerbot maps" },
    { "bt.population", {}, "playerbot population" },
    { "bt.stuck", {}, "playerbot stuck" },
    { "bt.loginall", {}, "playerbot loginall" },
    { "bt.loginall", { cap = "20" }, "playerbot loginall 20" },
    { "bt.logoutall", {}, "playerbot logoutall" },
    { "bt.summonall", {}, "playerbot summonall" },
    { "bt.levelall", { level = "60" }, "playerbot levelall 60" },
    { "bt.reload", {}, "playerbot reload" },
    { "bt.login", { name = "Raveni" }, "playerbot login Raveni" },
    { "bt.logout", { name = "Raveni" }, "playerbot logout Raveni" },
    { "bt.delete", { name = "Raveni" }, "playerbot delete Raveni" },
    { "bt.wipefleet", {}, "playerbot wipefleet confirm" },
    { "bt.worldpop", {}, "bot population" },
    { "bt.setpop", {}, "bot population medium" },
    { "bt.setpop", { level = "file" }, "bot population file" },
    { "me.casttime", { state = "on" }, "cheat casttime on" },
    { "me.power", { state = "off" }, "cheat power off" },
    { "me.waterwalk", { state = "on" }, "cheat waterwalk on" },
    { "me.taxi", { state = "on" }, "cheat taxi on" },
    { "me.cheats", {}, "cheat status" },
    { "pl.explore", {}, "cheat explore 1" },
    { "me.morph", { display = "1234" }, "morph 1234" },
    { "me.demorph", {}, "demorph" },
    { "me.scale", { scale = "1.5" }, "modify scale 1.5" },
    { "me.die", {}, "die" },
    { "me.respawn", {}, "respawn" },
    { "me.cooldowns", {}, "cooldown" },
    { "me.dismount", {}, "dismount" },
    { "me.save", {}, "save" },
    { "me.bank", {}, "bank" },
    { "me.mailbox", {}, "mailbox" },
    { "me.auras", {}, "list auras" },
    { "me.guid", {}, "guid" },
    { "me.time", {}, "time" },
    { "pl.repair", {}, "repairitems" },
    { "pl.repair", { name = "Jaina" }, "repairitems Jaina" },
    { "pl.combatstop", { name = "Jaina" }, "combatstop Jaina" },
    { "pl.learnlevel", {}, "learn all mylevel" },
    { "pl.learncrafts", { name = "Jaina" }, "learn all crafts Jaina" },
    { "pl.learnrecipes", { profession = "Enchanting" }, "learn all recipes Enchanting" },
    { "pl.setskill", { skill = "333", level = "300", max = "300" }, "setskill 333 300 300" },
    { "pl.setskill", { skill = "333", level = "150" }, "setskill 333 150" },
    { "pl.unaura", {}, "unaura all" },
    { "pl.unauraself", {}, "unaura self all" },
    { "pl.deleted", {}, "character deleted list" },
    { "pl.restore", { who = "Arthas", newname = "Arthos" }, "character deleted restore Arthas Arthos" },
    { "pl.purge", { who = "Arthas" }, "character deleted delete Arthas" },
    { "pl.erase", { name = "Arthas" }, "character erase Arthas" },
    { "pl.pdumpw", { file = "arthas.dump", name = "Arthas" }, "pdump write arthas.dump Arthas" },
    { "pl.pdumpl", { file = "arthas.dump", account = "BOB", newname = "Arthos" }, "pdump load arthas.dump BOB Arthos" },
    { "bd.npctemp", { entry = "68" }, "npc add temp noloot 68" },
    { "bd.npccome", {}, "cometome" },
    { "bd.npcfollow", {}, "npc follow" },
    { "bd.npcunfollow", {}, "npc follow stop" },
    { "bd.npcsay", { text = "For the Alliance!" }, "npc say For the Alliance!" },
    { "bd.npcyell", { text = "Run!" }, "npc yell Run!" },
    { "bd.npclist", { entry = "68" }, "list creature 68" },
    { "bd.npcgo", { guid = "4567" }, "go creature 4567" },
    { "bd.gotemp", { entry = "123" }, "gobject add temp 123 30" },
    { "bd.goinfo", { entry = "123" }, "gobject info 123" },
    { "bd.goinfoguid", { guid = "4567" }, "gobject info guid 4567" },
    { "bd.goactivate", { guid = "4567" }, "gobject activate 4567" },
    { "bd.gomove", { guid = "4567" }, "gobject move 4567" },
    { "bd.goturn", { guid = "4567" }, "gobject turn 4567" },
    { "bd.golist", { entry = "123", count = "5" }, "list object 123 5" },
    { "bd.gogo", { guid = "4567" }, "go gameobject 4567" },
    { "bd.gogoid", { entry = "123" }, "go gameobject id 123" },
    { "wd.gmnotify", { text = "Restart soon" }, "gmnotify Restart soon" },
    { "wd.evinfo", { id = "12" }, "event info 12" },
    { "wd.quest", { text = "Defias" }, "lookup quest Defias" },
    { "wd.spell", { text = "Frostbolt" }, "lookup spell Frostbolt" },
    { "sv.idlerestart", {}, "server idlerestart 300" },
    { "sv.idleshutdown", { seconds = "60", reason = "patch" }, "server idleshutdown 60 patch" },
    { "sv.exit", {}, "server exit" },
    { "it.enchant", { enchant = "1900" }, "item enchant mainhand 1900" },
    { "it.enchant", { slot = "chest", enchant = "1891" }, "item enchant chest 1891" },
    { "it.enchant", { slot = "back", enchant = "0" }, "item enchant back 0" },
    { "sv.reloadconfig", {}, "reload config" },
}
for _, p in ipairs(parity) do
    local a = A[p[1]]
    check(a ~= nil, "parity action " .. p[1] .. " exists")
    if a then eq(O.Catalog:Render(a, p[2]), p[3], p[1] .. " renders") end
end
-- Whatever deletes, wipes, stops the server or rewrites saved spawns asks first.
for _, id in ipairs({ "bt.logoutall", "bt.levelall", "bt.reload", "bt.delete", "bt.wipefleet", "me.die", "pl.purge", "pl.erase",
                      "pl.pdumpw", "pl.pdumpl", "bd.gomove", "bd.goturn", "sv.idlerestart", "sv.idleshutdown", "sv.exit",
                      "sv.reloadconfig" }) do
    check(A[id] and A[id].danger, id .. " is destructive and asks first")
end
for _, id in ipairs({ "bt.status", "bt.count", "bt.summonall", "bt.worldpop", "me.cheats", "wd.quest" }) do
    check(A[id] and not A[id].danger, id .. " runs without asking")
end
-- The Bots room is a door, with every entry reachable, and its actions turn up in search.
local bots = O.UI:Room("bots")
check(bots ~= nil and not bots.hidden, "the Bots room is a door")
for _, e in ipairs(bots and bots.entries or {}) do check(#O.Catalog:For("bots", e.id) > 0, "bots/" .. e.id .. " has actions") end
local found = {}
for _, a in ipairs(O.Catalog:Search("playerbot")) do found[a.id] = true end
check(found["bt.wipefleet"] and found["bt.status"], "search finds the bot actions")
check(#O.Catalog:Search("wipe") == 1, "search finds wipefleet by a tag")
-- The new cheats are toggles the GM bar can show.
for _, id in ipairs({ "me.casttime", "me.power", "me.waterwalk", "me.taxi" }) do check(O.State.TOGGLES[id] ~= nil, id .. " is a toggle") end

------------------------------------------------------------------ generated data (tools/gendata.py)
local DATA = O.Data
eq(DATA.classes[8], "Mage", "class names come from ChrClasses")
local frostbolt
for _, s in ipairs(DATA.classSpells[8] or {}) do if s[1] == 116 then frostbolt = s end end
check(frostbolt and frostbolt[3] == "Frostbolt" and frostbolt[2] == 4, "a mage trainer teaches Frostbolt (116) at 4, named from SpellName")
local sorted = true
for cls, list in pairs(DATA.classSpells) do
    for i = 2, #list do if list[i][2] < list[i - 1][2] then sorted = false end end
end
check(sorted, "class spells are in level order")
local skillNames = {}
for _, g in ipairs(DATA.skills) do for _, s in ipairs(g[2]) do skillNames[s[1]] = s[2] end end
eq(skillNames[333], "Enchanting", "skills are named from SkillLine")
eq(DATA.skills[1][1], "Professions", "professions come first")
eq(DATA.objectModels[1], 196979, "an object display's model FileDataID")

------------------------------------------------------------------ items
local it = O.Items.ParseLine("19019 - |cffffffff|Hitem:19019::::::::::::|h[Thunderfury, Blessed Blade of the Windseeker]|h|r")
eq(it and it.id, 19019, "a lookup line's id")
eq(it and it.name, "Thunderfury, Blessed Blade of the Windseeker", "a lookup line's name, comma and all")
eq(O.Items.ParseLine("Only the first 50 results are shown."), nil, "the result-cap line is not an item")
local set = O.Items.ParseSetLine("209 - |cffffffff|Hitemset:209|h[Judgement Armor ]|h|r")
eq(set and set.id, 209, "a set line's id")
eq(set and set.name, "Judgement Armor", "a set line's name, without the trailing space")
eq(O.Items.Direct("19019").id, 19019, "a typed number is the item")
eq(O.Items.Direct("|cffa335ee|Hitem:19019::::|h[Thunderfury]|h|r").id, 19019, "a pasted link is the item")
eq(O.Items.Direct("Thunderfury"), nil, "a name is not direct")
eq(O.Items:GiftCommand(19019, "Jaina", 2, "bags"), "additem to Jaina 19019 2", "gift into bags")
eq(O.Items:GiftCommand(19019, "Jaina", 1, "mail", "", ""), [[send items Jaina "A gift" "From the game masters." 19019:1]],
   "gift by mail with default words")
check(select(2, O.Items:GiftCommand(19019, "", 1, "bags")) ~= nil, "a gift needs a recipient")
check(select(2, O.Items:GiftCommand(19019, "Jaina", 0, "bags")) ~= nil, "a gift needs a count of 1 or more")
check(select(2, O.Items:GiftCommand(19019, "Jaina", 1.5, "bags")) ~= nil, "a gift needs a whole count")
eq(O.Items:SetGiftCommand({ id = 209, name = "Judgement" }, "Jaina", "bags"), "additem set 209", "a set into bags")
check(select(2, O.Items:SetGiftCommand({ id = 209 }, "Jaina", "mail")) ~= nil, "a set can't be mailed without its pieces")

------------------------------------------------------------------ the transport
local T = O.Transport
eq(T.mode, "unknown", "no mode before login")
eq(T.Clean("  ..gm on  "), "gm on", "leading dots and spaces are dropped")
eq(T.Echo(1), "0001", "echo ids are four characters")
eq(T.Echo(36 * 36 * 36 * 36 - 1), "zzzz", "the last echo id")

-- A command made before the connection is known waits, and the probe starts.
W.fire("PLAYER_ENTERING_WORLD")
local early = T:Run(".gm on")
eq(early.status, "waiting", "a command before the probe waits")
W.advance(2.1)
eq(T.mode, "probing", "the probe started after login")
local ping = W.sent[#W.sent]
check(ping and ping.text:match("^p%w%w%w%w$") and ping.channel == "WHISPER" and ping.target == "Gamemaster",
      "the first ping is a whisper to yourself")
W.reply("a" .. ping.text:sub(2, 5))
eq(T.mode, "addon", "an answered ping selects the addon channel")
eq(T.channel, "WHISPER", "on the channel that answered")
W.advance(0.3)
local sentEarly = W.sent[#W.sent]
check(sentEarly and sentEarly.text:match("^i%w%w%w%wgm on$"), "the waiting command is sent once connected")
local echo = sentEarly.text:sub(2, 5)
local done
early.cb = function(req) done = req end
W.reply("a" .. echo)
eq(early.status, "running", "an ack marks it running")
W.reply("m" .. echo .. "GM mode is ON")
W.reply("o" .. echo)
eq(early.status, "ok", "o finishes it ok")
eq(early.lines[1], "GM mode is ON", "its output is kept")
check(done == early, "the callback ran")
eq(O.State:Get("gm"), true, "a successful 'gm on' from anywhere sets the state")

-- Replies for an unknown echo are ignored; a failure is a failure.
W.reply("oZZZZ")
local bad = T:Run("npc set level 999")
W.advance(0.3)
local becho = W.sent[#W.sent].text:sub(2, 5)
W.reply("m" .. becho .. "Incorrect syntax.")
W.reply("f" .. becho)
eq(bad.status, "fail", "f finishes it failed")

-- No answer at all times out.
local lost = T:Run("server info")
W.advance(T.TIMEOUT + 1)
eq(lost.status, "timeout", "an unanswered command times out")

-- The rate limit spreads a burst over time instead of sending it at once.
local before = #W.sent
for i = 1, 20 do T:Run("additem 6948 " .. i) end
W.advance(0.05)
check(#W.sent - before <= 2, "a burst is not sent all at once (" .. (#W.sent - before) .. ")")
W.advance(3)
eq(#W.sent - before, 20, "the whole burst is sent in the end")

-- Too long for one addon message: it goes by chat instead.
local long = T:Run("announce " .. string.rep("x", 300))
eq(long.via, "chat", "an over-long command falls back to chat")
check(W.chat[#W.chat].kind == "WHISPER" and W.chat[#W.chat].target == "Gamemaster", "chat commands whisper yourself, never SAY")

-- Probing again with no answer anywhere falls back to chat; output is collected from system messages.
T:Probe(true)
W.advance(T.PROBE_WAIT * 2 + 0.2)
eq(T.mode, "chat", "no answer on any channel falls back to chat")
local viaChat = T:Run("gps")
eq(W.chat[#W.chat].text, ".gps", "chat mode types the dot command")
W.fire("CHAT_MSG_SYSTEM", "You are at Stormwind")
W.advance(T.CHAT_WINDOW + 0.1)
eq(viaChat.status, "done", "a chat command ends 'done'")
eq(viaChat.lines[1], "You are at Stormwind", "system messages in its window are its output")
W.fire("CHAT_MSG_SYSTEM", "Unrelated later message")
eq(#viaChat.lines, 1, "messages after its window are not")

-- With a guild, the probe tries guild after whisper.
W.inGuild = true
T:Probe(true)
W.advance(T.PROBE_WAIT + 0.1)
local second = W.sent[#W.sent]
eq(second.channel, "GUILD", "the second ping is on guild")
W.reply("a" .. second.text:sub(2, 5))
eq(T.channel, "GUILD", "and guild is kept when it answers")

------------------------------------------------------------------ the log
check(#O.Log:Entries() >= 5, "the log holds this session's commands")
eq(O.Log:Entries(1)[1], viaChat.cb == nil and O.Log.session[#O.Log.session] or nil, "newest first")
O.Log:Save()
check(#O.db.log > 0, "the log is saved at logout")

------------------------------------------------------------------ the UI: every room and entry opens
for _, r in ipairs(O.UI.ROOMS) do
    for _, e in ipairs(r.entries) do
        local ok, err = pcall(O.Window.Open, O.Window, r.id, e.id)
        check(ok, "open " .. r.id .. "/" .. e.id .. (ok and "" or (": " .. tostring(err))))
    end
end
W.target = "Thrall"
local ok, err = pcall(O.Window.OpenPlayer, O.Window, nil)
check(ok, "the player card opens for the target" .. (ok and "" or (": " .. tostring(err))))
ok, err = pcall(O.Window.OpenSearch, O.Window, "ban")
check(ok, "search opens with a query" .. (ok and "" or (": " .. tostring(err))))

-- The gift screen end to end: pick an item, send it to the target.
local gift = O.Window:Open("items", "gift")
gift.search:SetText("19019")
gift:Find()
check(gift.selected and gift.selected.id == 19019, "a typed id selects the item")
check(gift.model:IsShown(), "wearable gear shows the model preview")
check(gift.tipBox:IsShown(), "the item tooltip preview shows")
eq(gift.tipLines[1] and gift.tipLines[1].left:GetText(), "item:19019", "the preview draws the item's tooltip lines")
check(not gift.scan:IsShown(), "the tooltip the preview reads is never left shown for a tooltip addon to draw")
local row = gift.rows[1]
check(row and row.item, "the search lists the item")
row:GetScript("OnEnter")(row)
row:GetScript("OnClick")(row)
check(not GameTooltip:IsShown(), "hovering or clicking a result opens no floating tooltip")
eq(gift.who:GetText(), "Thrall", "the recipient defaults to the target")
gift.count:SetText("3")
gift:Preview()
eq(gift.cmd:GetText(), ".additem to Thrall 19019 3", "the gift command is previewed")
local sends = #W.sent
gift:Gift()
W.advance(3)   -- behind any ticket refreshes still in the rate-limited outbox
check(sentSince(sends, "additem to Thrall 19019 3"), "Gift sends the command")
eq(O.Items:Recent()[1].id, 19019, "a gifted item is remembered")

-- A destructive action card asks first and runs only on Yes.
local list = O.Window:Open("moderation", "bans")
local card = list.cards["md.banchar"]
for _, b in ipairs(card.blocks) do
    if b.field.key == "name" then b.widget:SetText("Arthas") elseif b.field.key == "reason" then b.widget:SetText("botting") end
end
sends = #W.sent
W.popup = nil
list:Run(card)
check(W.popup and W.popup:find("ban character Arthas 1d botting", 1, true), "a ban asks, naming the command")
W.advance(0.3)
check(not sentSince(sends, "ban character"), "nothing is sent before Yes")

-- So does wiping the bot fleet, from the Bots room.
local botList = O.Window:Open("bots", "remove")
sends = #W.sent
W.popup = nil
botList:Run(botList.cards["bt.wipefleet"])
check(W.popup and W.popup:find("playerbot wipefleet confirm", 1, true), "wiping the fleet asks, naming the command")
W.advance(0.3)
check(not sentSince(sends, "wipefleet"), "the fleet is not wiped before Yes")

------------------------------------------------------------------ favorites
local FV = O.Favorites
check(FV:Add("player", { id = "Jaina", name = "Jaina" }) ~= nil, "a player can be starred")
check(FV:Has("player", "jaina"), "a starred player is found without regard to case")
FV:Add("player", { id = "JAINA" })
eq(#FV:List("player"), 1, "starring the same player twice keeps one")
check(FV:Add("item", { id = "19019", name = "Thunderfury" }) ~= nil and FV:Has("item", 19019), "an item is kept by its entry number")
eq(FV:Add("item", { id = "Thunderfury" }), nil, "an item needs its entry, not a name")
eq(FV:Add("creature", { id = 68 }).name, "Creature 68", "a nameless entry gets a name")
eq(FV:Toggle("creature", { id = 68 }), false, "toggling a starred creature unstars it")
eq(#FV:Search("thunder"), 1, "search finds a favorite by name")
eq(#FV:Search("19019"), 1, "and by id")
eq(#FV:Search("thunder jaina"), 0, "search needs every word")
check(O.db.favorites.item[1].id == 19019, "favorites are saved in OverseerDB")
-- The old place list is folded in; `tele add` and `tele del` that worked star and unstar a place.
O.db.favorites.tele = { "GMIsland", { name = "Old Ironforge" } }
FV:Migrate()
check(FV:Has("place", "GMIsland") and FV:Has("place", "Old Ironforge") and O.db.favorites.tele == nil, "the old place list is folded into places")
O:Fire("REQUEST_DONE", { cmd = "tele add Stormwind Gate", status = "ok" })
check(FV:Has("place", "Stormwind Gate"), "a place saved with tele add is starred")
O:Fire("REQUEST_DONE", { cmd = "tele add Broken Place", status = "fail" })
check(not FV:Has("place", "Broken Place"), "a failed tele add stars nothing")
O:Fire("REQUEST_DONE", { cmd = "tele del Stormwind Gate", status = "ok" })
check(not FV:Has("place", "Stormwind Gate"), "tele del unstars it")

-- Every room that deals in a kind has its favorites; the Desk has them all.
for _, where in ipairs({ { "players", "player" }, { "items", "item" }, { "builder", "creature" }, { "builder", "object" },
                         { "travel", "place" } }) do
    local e = O.UI:Entry(where[1], "favorites")
    local has = false
    for _, k in ipairs(e and e.id == "favorites" and e.kinds or {}) do if k == where[2] then has = true end end
    check(has, where[1] .. " has favorite " .. where[2] .. "s")
end
local favScreen = O.Window:Open("desk", "favorites")
local shownRows = 0
for _, r in ipairs(favScreen.rows) do if r:IsShown() then shownRows = shownRows + 1 end end
eq(shownRows, #FV:List("player") + #FV:List("item") + #FV:List("creature") + #FV:List("object") + #FV:List("place"),
   "the Desk lists every favorite")
local placeScreen = O.Window:Open("travel", "favorites")
placeScreen.add:SetText("Goldshire")
placeScreen:AddTyped()
check(FV:Has("place", "Goldshire"), "a place can be starred by typing its name")
local itemScreen = O.Window:Open("items", "favorites")
itemScreen.add:SetText("abc")
itemScreen:AddTyped()
check(itemScreen.info:GetText():find("entry"), "an item favorite needs a number")
-- Opening a favorite does the thing it is for.
local function favRow(screen, kind, id)
    for _, r in ipairs(screen.rows) do if r:IsShown() and r.fkind == kind and tostring(r.rec.id) == tostring(id) then return r end end
end
placeScreen = O.Window:Open("travel", "favorites")
sends = #W.sent
favRow(placeScreen, "place", "Goldshire").open:GetScript("OnClick")()
W.advance(0.5)
check(sentSince(sends, "tele Goldshire"), "a favorite place's button teleports there")
local plScreen = O.Window:Open("players", "favorites")
favRow(plScreen, "player", "Jaina").open:GetScript("OnClick")()
eq(O.Window:Open("players", "card").who:GetText(), "Jaina", "a favorite player opens their card")
FV:Add("item", { id = 2589, name = "Linen Cloth" })
itemScreen = O.Window:Open("items", "favorites")
favRow(itemScreen, "item", 2589).open:GetScript("OnClick")()
local giftNow = O.Window:Open("items", "gift")
check(giftNow.selected and giftNow.selected.id == 2589, "a favorite item opens the gift screen on it")
favRow(itemScreen, "item", 19019).remove:GetScript("OnClick")()
check(not FV:Has("item", 19019), "Remove unstars it")
-- The star on the gift screen and on the player bar.
giftNow:Select({ id = 19019, name = "Thunderfury" })
giftNow.star:GetScript("OnClick")(giftNow.star)
check(FV:Has("item", 19019) and giftNow.star.selected, "the gift screen stars its item")
local card2 = O.Window:Open("players", "card")
card2:SetSubject("Jaina")
check(card2.star.selected, "the player bar's star is on for a starred name")
card2:SetSubject("Thrall")
check(not card2.star.selected, "and off for a new one")
card2.star:GetScript("OnClick")(card2.star)
check(FV:Has("player", "Thrall") and card2.star.selected, "the player bar stars the name typed")
-- Search shows matching favorites as buttons that open them.
local search = O.Window:Open("search", "search")
search:Update("thrall")
check(search.favs[1] and search.favs[1]:IsShown() and search.favs[1].rec.id == "Thrall", "search shows a matching favorite")
search:Update("zzzz")
check(not search.favRow:IsShown(), "and hides the row when none match")

------------------------------------------------------------------ builder: find, preview, place
-- Answer the newest request for `cmd` as the server would: its lines, then ok (or failed).
local function answer(cmd, lines, failed)
    W.advance(0.5)
    for i = #W.sent, 1, -1 do
        local echo = W.sent[i].text:match("^i(%w%w%w%w)" .. cmd:gsub("%p", "%%%0") .. "$")
        if echo then
            W.reply("a" .. echo)
            for _, l in ipairs(lines or {}) do W.reply("m" .. echo .. l) end
            W.reply((failed and "f" or "o") .. echo)
            return true
        end
    end
    return false
end
local SP = O.Spawns
local npcLine = "68 - |cffffffff|Hcreature_entry:68|h[Stormwind City Guard]|h|r "
local goLine = "1617 - |cffffffff|Hgameobject_entry:1617|h[Silverleaf]|h|r "
local pc = SP.ParseLine("creature", npcLine)
check(pc and pc.id == 68 and pc.name == "Stormwind City Guard", "a lookup creature line (trinity_string 514)")
local po = SP.ParseLine("object", goLine)
check(po and po.id == 1617 and po.name == "Silverleaf", "a lookup object line (trinity_string 516)")
eq(SP.ParseLine("object", "Only the first 50 results are shown."), nil, "the result-cap line is no object")

local npcs = O.Window:Open("builder", "creatures")
eq(npcs.kind, "creature", "Find a creature picks creatures")
npcs.search:SetText("guard")
npcs:Find()
check(answer("lookup creature guard", { npcLine, "69 - |cffffffff|Hcreature_entry:69|h[Timber Wolf]|h|r " }), "the creature search asks the server")
eq(#npcs.results, 2, "both creatures are listed")
npcs:Select(npcs.results[1])
eq(npcs.model.__creature, 68, "a creature is previewed by its entry")
check(npcs.model:IsShown(), "and its model shows")
sends = #W.sent
npcs:RunAction(npcs.buttons[1].actionId)
W.advance(0.5)
check(sentSince(sends, "npc add 68"), "Spawn here sends npc add")
sends = #W.sent
npcs:RunAction(npcs.buttons[2].actionId)
W.advance(0.5)
check(sentSince(sends, "npc add temp noloot 68"), "Spawn for now sends a temporary spawn")
npcs.star:GetScript("OnClick")(npcs.star)
check(FV:Has("creature", 68), "a picked creature can be starred")

local objs = O.Window:Open("builder", "objects")
eq(objs.kind, "object", "Find an object picks objects")
check(objs.star.kind == "object", "its star stars objects")
objs.search:SetText("1617")
objs:Find()
check(objs.selected and objs.selected.id == 1617, "a typed entry selects the object")
check(answer("gobject info 1617", { "Entry: 1617", "Type: 3", "DisplayID: 1", "Name: Silverleaf" }), "its model is asked of the server")
eq(objs.model.__model, O.Data.objectModels[1], "the object's display becomes its model FileDataID")
check(objs.model:IsShown(), "and the model shows")
eq(SP.displays[1617] and SP.displays[1617].name, "Silverleaf", "the answer is kept")
sends = #W.sent
objs:Select({ id = 1617 })
W.advance(0.5)
check(not sentSince(sends, "gobject info"), "a second look at it asks nothing")
eq(objs.model.__model, O.Data.objectModels[1], "and draws it from what was kept")
objs:Select({ id = 999001 })
answer("gobject info 999001", { "Entry: 999001", "DisplayID: 99999999" })
check(not objs.model:IsShown() and objs.modelNote:GetText():find("No model"), "a display the client lacks says so")
objs:Select({ id = 1617 })
sends = #W.sent
objs:RunAction(objs.buttons[2].actionId)
W.advance(0.5)
check(sentSince(sends, "gobject add temp 1617 30"), "Try for 30 seconds places it for now")
-- A favorite creature's Show opens the picker on it.
O.Window:Open("builder", "creatures"):Select({ id = 69 })
local bfav = O.Window:Open("builder", "favorites")
favRow(bfav, "creature", 68).open:GetScript("OnClick")()
local npcsAgain = O.Window:Open("builder", "creatures")
check(npcsAgain.selected and npcsAgain.selected.id == 68, "a favorite creature opens Find a creature on it")

------------------------------------------------------------------ pickers: spells, skills, professions
local PK = O.Picks
local function ids(rows) local out = {} for _, r in ipairs(rows) do out[r.value] = true end return out end
check(ids(PK.Rows("spell", "frostbolt", 8))["116"], "the mage spell list has Frostbolt (116)")
eq(#PK.Rows("spell", "frostbolt", 1), 0, "a warrior's doesn't")
check(ids(PK.Rows("spell", "116", 8))["116"], "the spell filter takes an id too")
eq(PK.Rows("skill", "enchanting")[1].value, "333", "the skill picker fills the skill id")
eq(PK.Rows("profession", "enchanting")[1].value, "Enchanting", "the profession picker fills the name learn all recipes matches")
eq(#PK.Rows("profession", "herbalism"), 0, "a skill without recipes isn't offered for learn all recipes")
eq(#PK.Rows("profession", "swords"), 0, "nor is a weapon skill")
check(ids(PK.Rows("skill", "swords"))["43"], "but setskill can set a weapon skill")
local savedTarget = W.target
W.target = nil
eq(PK.DefaultClass(), 8, "the spell picker starts on your class")
W.target = "Thrall"
eq(PK.DefaultClass(), 7, "or your target's when you target a player")
W.target = savedTarget

-- On a card: Pick... opens the list, a click fills the field and the preview.
local charList = O.Window:Open("players", "character")
local function pickBlock(card, key) for _, b in ipairs(card.blocks) do if b.field.key == key then return b end end end
local learnCard = charList.cards["pl.learn"]
local lb = pickBlock(learnCard, "spell")
check(lb and lb.pick, "Teach spell has a Pick button")
lb.pick:GetScript("OnClick")()
local picker = OverseerPicker
check(picker and picker:IsShown() and picker.kind == "spell", "it opens the spell picker")
picker.class:SetValue(8)
picker.filter:SetText("frostbolt")
picker:Refresh()
local fb
for _, r in ipairs(picker.rows) do if r:IsShown() and r.item.value == "116" then fb = r end end
check(fb ~= nil, "Frostbolt is listed for a mage")
fb:GetScript("OnClick")(fb)
eq(lb.widget:GetText(), "116", "picking it fills the spell id")
check(not picker:IsShown(), "and closes the picker")
charList:SetSubject("Jaina")
eq(learnCard.preview:GetText(), ".learn 116", "the card previews the picked spell")
local skillCard = charList.cards["pl.setskill"]
pickBlock(skillCard, "skill").pick:GetScript("OnClick")()
eq(picker.kind, "skill", "setskill opens the skill picker")
check(not picker.class:IsShown(), "which has no class row")
picker.filter:SetText("enchanting"); picker:Refresh()
picker.rows[1]:GetScript("OnClick")(picker.rows[1])
eq(pickBlock(skillCard, "skill").widget:GetText(), "333", "picking Enchanting fills 333")
local recipeCard = charList.cards["pl.learnrecipes"]
pickBlock(recipeCard, "profession").pick:GetScript("OnClick")()
eq(picker.kind, "profession", "learn all recipes opens the profession picker")
picker.filter:SetText("tailor"); picker:Refresh()
picker.rows[1]:GetScript("OnClick")(picker.rows[1])
eq(recipeCard.preview:GetText(), ".learn all recipes Tailoring", "picking Tailoring fills its name")
for _, id in ipairs({ "pl.unlearn", "pl.unaura", "pl.unauraself" }) do
    check(pickBlock(charList.cards[id], "spell").pick ~= nil, id .. " has a spell picker")
end

-- Enchants: Crusader is 1900 (SpellItemEnchantment), applied by the recipe Enchant Weapon - Crusader (spell 20034).
local function row(rows, value) for _, r in ipairs(rows) do if r.value == value then return r end end end
local crusader = row(PK.Rows("enchant", "crusader"), "1900")
check(crusader ~= nil, "the enchant picker finds Crusader by name")
eq(crusader and crusader.label, "Enchant Weapon - Crusader", "labeled with its recipe")
check(crusader and crusader.note:find("Weapon", 1, true) and crusader.note:find("Crusader", 1, true), "noted with its group and enchant name")
check(row(PK.Rows("enchant", "1900"), "1900") ~= nil, "and by its id")
check(row(PK.Rows("enchant", "weapon crusader"), "1900") ~= nil, "and by group and name together")
check(row(PK.Rows("enchant", "greater stats"), "1891") ~= nil, "the +4 stats chest enchant is 1891")
eq(#PK.Rows("enchant", "no such enchant anywhere"), 0, "an unmatched filter lists nothing")
local itemList = O.Window:Open("items", "more")
local enchantCard = itemList.cards["it.enchant"]
local eb = pickBlock(enchantCard, "enchant")
check(eb and eb.pick, "Enchant an equipped item has a Pick button")
eb.pick:GetScript("OnClick")()
eq(picker.kind, "enchant", "it opens the enchant picker")
eq(picker.title:GetText(), "Pick an enchant", "titled for enchants")
check(not picker.class:IsShown(), "with no class row")
picker.filter:SetText("crusader"); picker:Refresh()
local cr
for _, r in ipairs(picker.rows) do if r:IsShown() and r.item.value == "1900" then cr = r end end
check(cr ~= nil, "Crusader is listed")
if cr then cr:GetScript("OnClick")(cr) end
eq(eb.widget:GetText(), "1900", "picking Crusader fills 1900")

------------------------------------------------------------------ tickets
local TK = O.Tickets
-- The exact strings ForeverCore's world database holds (trinity_string 2017-2025), colors and all.
local function listLine(id, who, age, assigned)
    return "|cffaaffaaTicket|r:|cffaaccff " .. id .. ".|r |cff00ff00Created by|r:|cff00ccff " .. who .. "|r " ..
        "|cff00ff00Created|r:|cff00ccff " .. age .. " ago|r " ..
        (assigned and ("|cff00ff00Assigned to|r:|cff00ccff " .. assigned .. "|r ") or "")
end
local l = TK.ParseListLine(listLine(5, "Thrall", "3m 12s", "Jaina"))
eq(l and l.id, 5, "a ticket line's id")
eq(l and l.player, "Thrall", "a ticket line's player")
eq(l and l.age, "3m 12s", "a ticket line's age")
eq(l and l.ageSeconds, 192, "its age in seconds")
eq(l and l.assigned, "Jaina", "who it's assigned to")
eq(TK.ParseListLine(listLine(6, "Garrosh", "1d 2h")).assigned, nil, "an unassigned ticket")
eq(TK.ParseListLine("Showing list of open tickets."), nil, "the list's heading is not a ticket")
local closeLine = "|cffaaffaaTicket|r:|cffaaccff 5.|r |cff00ff00Created by|r:|cff00ccff Thrall|r |cff00ff00Closed by|r:|cff00ccff Jaina|r "
eq(TK.ParseListLine(closeLine), nil, "a broadcast is not a list line")
local b = TK.ParseBroadcast(closeLine)
eq(b and b.what, "closed", "a close broadcast")
eq(b and b.by, "Jaina", "who closed it")
eq(TK.ParseBroadcast(listLine(5, "Thrall", "3m", "Jaina")), nil, "a list line is not a broadcast, even with Assigned to")
eq(TK.ParseBroadcast("|cffaaffaaTicket|r:|cffaaccff 5.|r |cff00ff00Created by|r:|cff00ccff Thrall|r |cff00ff00Assigned to|r:|cff00ccff Jaina|r ").what,
   "assigned", "an assign broadcast")
eq(TK.ParseBroadcast("|cffaaffaaTicket|r:|cffaaccff 5.|r |cff00ff00Created by|r:|cff00ccff Thrall|r |cff00ff00Assigned to|r:|cff00ccff Jaina|r |cff00ccffJaina|r |cff00ff00Added comment|r: [on it]|r").what,
   "comment", "a comment broadcast")
eq(TK.ParseBroadcast("You are at Stormwind"), nil, "an unrelated system message")
-- A message with a newline arrives as two lines (the server splits on \n).
local msg, comment = TK.ParseView({
    listLine(5, "Thrall", "3m", "Jaina") .. "|cff00ff00Ticket Message|r: [I fell through the world",
    "near Goldshire [again]]|r |cff00ff00GM Comment|r: [checked the logs]|r" })
eq(msg, "I fell through the world\nnear Goldshire [again]", "a two-line message, brackets inside kept")
eq(comment, "checked the logs", "the GM comment")
msg, comment = TK.ParseView({ listLine(7, "Anduin", "10s") .. "|cff00ff00Ticket Message|r: [help]|r " })
eq(msg, "help", "a message with no comment")
eq(comment, nil, "and no comment")
eq(TK.Command({ kind = "bug", id = 5 }, "close"), "ticket bug close 5", "close command")
eq(TK.Command({ kind = "complaint", id = 2 }, "assign", "Jaina"), "ticket complaint assign 2 Jaina", "assign command")
eq(TK.Command({ kind = "suggestion", id = 9 }, "comment", "line one\nline two"), "ticket suggestion comment 9 line one line two",
   "a comment is one line")
check(select(2, TK.Command({ kind = "bug", id = 5 }, "assign", "")) ~= nil, "assign needs a name")
check(select(2, TK.Command({ kind = "bug", id = 5 }, "comment", "  ")) ~= nil, "a comment needs text")

-- A refresh asks for all three lists and reads what comes back.
T:SetMode("addon", "WHISPER")
local function answer(match, lines, op)
    for i = #W.sent, 1, -1 do
        local m = W.sent[i]
        if m.text:find(match, 1, true) and not m.answered then
            m.answered = true
            local e = m.text:sub(2, 5)
            for _, ln in ipairs(lines) do W.reply("m" .. e .. ln) end
            W.reply((op or "o") .. e)
            return true
        end
    end
    return false
end
W.advance(3)   -- drain anything queued
local refreshed = false
TK:Refresh(function() refreshed = true end)
W.advance(1)
check(answer("ticket bug list", { "Showing list of open tickets.", listLine(5, "Thrall", "3m 12s", "Jaina"), listLine(6, "Garrosh", "1d 2h") }), "the bug list was asked for")
check(answer("ticket complaint list", { "Showing list of open tickets.", listLine(2, "Sylvanas", "40s") }), "the complaint list was asked for")
check(answer("ticket suggestion list", {}, "f"), "the suggestion list was asked for")
check(refreshed, "the refresh finished when all three answered")
local n, unread = TK:Count()
eq(n, 3, "three open tickets")
eq(unread, 3, "all unread at first")
check(TK.denied.suggestion, "a refused list is remembered as no permission")
local sorted = TK:Sorted({ sort = "age" })
eq(sorted[1].player, "Garrosh", "oldest first by default")
eq(TK:Sorted({ sort = "player" })[1].player, "Garrosh", "by player")
eq(TK:Sorted({ sort = "id", desc = true })[1].id, 6, "by id, reversed")
eq(#TK:Sorted({ kind = "complaint" }), 1, "one type only")
eq(#TK:Sorted({ hideOthers = true }), 2, "hiding tickets other GMs have")
local garrosh = TK.list["bug:6"]
TK:MarkRead(garrosh)
check(TK:IsRead(garrosh), "a ticket can be marked read")
eq(select(2, TK:Count()), 2, "unread count drops")

-- Viewing keeps the message across a refresh; a refresh that drops a ticket drops its read mark.
TK:View(garrosh)
W.advance(1)
answer("ticket bug view 6", { listLine(6, "Garrosh", "1d 2h") .. "|cff00ff00Ticket Message|r: [stuck in a wall]|r " })
eq(TK.list["bug:6"].message, "stuck in a wall", "a view fills the message")
TK:Refresh()
W.advance(1)
answer("ticket bug list", { listLine(6, "Garrosh", "1d 3h") })
answer("ticket complaint list", {})
answer("ticket suggestion list", {})
eq(TK.list["bug:6"].message, "stuck in a wall", "the message survives a refresh")
check(TK:IsRead(TK.list["bug:6"]), "and so does the read mark")
eq(TK.list["bug:5"], nil, "a ticket gone from the list is gone")

-- An action whose request comes back with a line failed; a clean ok succeeded.
local okv, errv
TK:Act(TK.list["bug:6"], "assign", "Gamemaster", function(ok, err) okv, errv = ok, err end)
W.advance(1)
answer("ticket bug assign 6 Gamemaster", { "Ticket 6 is already assigned to someone else." })
eq(okv, false, "an error line means it failed")
eq(errv, "Ticket 6 is already assigned to someone else.", "and says why")
TK:Act(TK.list["bug:6"], "close", nil, function(ok) okv = ok end)
W.advance(1)
answer("ticket bug close 6", {})
eq(okv, true, "a clean ok means it worked")

-- Any GM's change, seen as a broadcast, refreshes the lists; a list line seen in chat does not.
W.advance(3)
-- Answer the refreshes the actions above started, so none is still in flight.
for _ = 1, 4 do
    for _, kind in ipairs(TK.TYPES) do answer("ticket " .. kind .. " list", {}) end
end
check(not TK.refreshing, "no refresh is left in flight")
local before = #W.sent
W.fire("CHAT_MSG_SYSTEM", listLine(9, "Varian", "5s"))
W.advance(1.5)
check(not sentSince(before, "ticket bug list"), "a list line in chat does not trigger a refresh (no loop over chat)")
W.fire("CHAT_MSG_SYSTEM", closeLine)
W.fire("CHAT_MSG_SYSTEM", closeLine)
W.advance(1.5)
local lists = 0
for i = before + 1, #W.sent do if W.sent[i].text:find("ticket bug list", 1, true) then lists = lists + 1 end end
eq(lists, 1, "a burst of broadcasts refreshes once")

-- The screen: open a ticket, it is read, its message is asked for; assign to me sends the command.
answer("ticket complaint list", {}); answer("ticket suggestion list", {})
answer("ticket bug list", { listLine(11, "Malfurion", "2m") })
W.advance(1)
local ts = O.Window:Open("desk", "tickets")
W.advance(1)
answer("ticket bug list", { listLine(11, "Malfurion", "2m") }); answer("ticket complaint list", {}); answer("ticket suggestion list", {})
local t11 = TK.list["bug:11"]
check(t11 ~= nil, "the screen shows the refreshed list")
ts:Open(t11)
check(TK:IsRead(t11), "opening a ticket marks it read")
W.advance(1)
check(answer("ticket bug view 11", { listLine(11, "Malfurion", "2m") .. "|cff00ff00Ticket Message|r: [lost my pet]|r " }), "opening asks for its message")
eq(ts.message:GetText(), "lost my pet", "the message is shown")
before = #W.sent
ts:Do("assign", UnitName("player"))
W.advance(1)
check(sentSince(before, "ticket bug assign 11 Gamemaster"), "Assign to me sends the command")

------------------------------------------------------------------ the gift list fills from a real lookup
-- The lines ForeverCore actually sent (from the in-game saved log), with the client's legacy item globals absent.
check(GetItemInfo == nil, "the stub client has no global GetItemInfo, like the Forever client")
local g = O.Window:Open("items", "gift")
g.search:SetText("Thunderfury")
local findReq
local origRun = T.Run
T.Run = function(self, cmd, cb, opts) findReq = origRun(self, cmd, cb, opts); return findReq end
g:Find()
T.Run = origRun
W.advance(1)
check(findReq and findReq.cmd == "lookup item Thunderfury", "Find asks the server")
local fecho = findReq.echo
for _, ln in ipairs({
    "289294 - |cffffffff|Hitem:289294:0:0:0:0:0:0:0:0|h[Thunderfury, Blessed Blade of the Windseeker]|h|r ",
    "17802 - |cffffffff|Hitem:17802:0:0:0:0:0:0:0:0|h[Thunderfury, Blessed Blade of the Windseeker DEPRECATED]|h|r ",
    "19019 - |cffffffff|Hitem:19019:0:0:0:0:0:0:0:0|h[Thunderfury, Blessed Blade of the Windseeker]|h|r " }) do
    if fecho then W.reply("m" .. fecho .. ln) else W.fire("CHAT_MSG_SYSTEM", ln) end
end
if fecho then W.reply("o" .. fecho) else W.advance(T.CHAT_WINDOW + 0.1) end
eq(#g.results, 3, "the three Thunderfury results are in the list")
local shown = 0
for _, r in ipairs(g.rows) do if r:IsShown() then shown = shown + 1 end end
eq(shown, 3, "and three rows are drawn")
eq(g.rows[3].name:GetText(), "Thunderfury", "a cached item shows the client's own name")

------------------------------------------------------------------ server colors on parchment
local UIx = O.UI
check(UIx.ContrastOnPaper(1, 1, 1) < 2, "white on the paper is unreadable (the instrument can say so)")
local white = UIx:ForPaper("|cffffffffStormwind|r")
local wr, wg, wb = white:match("|cff(%x%x)(%x%x)(%x%x)")
check(wr and UIx.ContrastOnPaper(tonumber(wr, 16) / 255, tonumber(wg, 16) / 255, tonumber(wb, 16) / 255) >= 4.5,
      "white server text is darkened to 4.5:1 on the paper (" .. white .. ")")
check(white:find("Stormwind|r", 1, true) ~= nil, "the words and the reset are kept")
local epic = UIx:ForPaper("|cffa335ee[Thunderfury]|r")
local er, eg, eb = epic:match("|cff(%x%x)(%x%x)(%x%x)")
er, eg, eb = tonumber(er, 16), tonumber(eg, 16), tonumber(eb, 16)
check(eb > er and er > eg, "a quality color keeps its hue (purple stays purple)")
eq(UIx:ForPaper("|cff3a2a17dark ink|r"), "|cff3a2a17dark ink|r", "a color already readable is left alone")
eq(UIx:ForPaper("plain"), "plain", "uncolored text is unchanged")
-- And a card's output goes through it.
local tl = O.Window:Open("travel", "places")
local tcard = tl.cards["tr.lookup"]
tl:ShowResult(tcard, { status = "ok", cmd = "lookup tele storm", lines = { "|cffffffff|Htele:1|h[Stormwind]|h|r" } })
check(not tcard.out:GetText():find("|cffffffff", 1, true), "a card's output has no white left in it")

------------------------------------------------------------------ chat mode: one command at a time
-- The Forever client drops addon whispers, so in practice Overseer runs over chat. A ticket refresh sends three
-- lists; over chat only timing ties output to a command, so they must go one at a time.
T:SetMode("chat", nil)
W.advance(5)
for _ = 1, 4 do W.advance(T.CHAT_WINDOW + 0.1) end   -- let anything queued finish
W.advance(T.TIMEOUT + 1)                               -- and addon requests nobody answered time out
check(not TK.refreshing and T:ChatQueueSize() == 0, "nothing in flight before the chat test")
local chatBefore = #W.chat
TK:Refresh()
eq(#W.chat - chatBefore, 1, "over chat, a refresh sends one list at a time")
eq(W.chat[#W.chat].text, ".ticket bug list", "the bug list first")
eq(T:ChatQueueSize(), 2, "the other two wait their turn")
local filter = W.filters.CHAT_MSG_SYSTEM
check(filter ~= nil, "a chat filter is registered")
local bugLine = listLine(21, "Uther", "1m")
check(filter(nil, "CHAT_MSG_SYSTEM", bugLine) == true, "a background list line is hidden from chat")
W.fire("CHAT_MSG_SYSTEM", bugLine)
W.advance(T.CHAT_WINDOW + 0.1)
eq(W.chat[#W.chat].text, ".ticket complaint list", "then the complaint list")
W.fire("CHAT_MSG_SYSTEM", listLine(3, "Kael", "2m"))
W.advance(T.CHAT_WINDOW + 0.1)
eq(W.chat[#W.chat].text, ".ticket suggestion list", "then the suggestion list")
W.advance(T.CHAT_WINDOW + 0.1)
check(TK.list["bug:21"] ~= nil, "the bug ticket is filed as a bug")
check(TK.list["complaint:3"] ~= nil, "the complaint is filed as a complaint, not under the last list sent")
eq(TK.list["suggestion:3"], nil, "and not as a suggestion")
-- A command the GM runs prints in chat as usual.
T:Run("gps")
check(not filter(nil, "CHAT_MSG_SYSTEM", "You are at Stormwind"), "a command run by hand still prints")
W.advance(T.CHAT_WINDOW + 0.1)

------------------------------------------------------------------ the GM bar moves by any part of it
local bar = OverseerBar
check(bar and bar:IsShown(), "the GM bar is shown by default")
local dragBg = bar.__scripts.OnDragStart and bar.__scripts.OnDragStop
check(dragBg ~= nil, "the bar's background starts a drag")
local buttons, draggableButtons = 0, 0
-- Every button laid on the bar drags it too: find them by the toggles and the crest the bar keeps.
for _, b in ipairs(bar.toggles or {}) do
    buttons = buttons + 1
    if b.__scripts.OnDragStart then draggableButtons = draggableButtons + 1 end
end
check(buttons > 0 and draggableButtons == buttons, "the toggle buttons drag the bar too")
O.db.bar.left, O.db.bar.top = nil, nil
bar.__scripts.OnDragStart(bar)
bar.__scripts.OnDragStop(bar)
eq(O.db.bar.left, 100, "dropping the bar saves where it is")

------------------------------------------------------------------ the screenshot tour
do
    local shots, opened = 0, {}
    local printedBefore = #W.printed
    O.Shots:Run(function() shots = shots + 1; opened[shots] = O.Window:IsShown() end)
    W.advance((2 * O.Shots.SETTLE + O.Shots.GAP) * #O.Shots.TOUR + 1)
    eq(shots, #O.Shots.TOUR, "the tour takes one screenshot per stop")
    for i = 1, shots do check(opened[i], "the window is open for screenshot " .. i) end
    check(not O.Shots.running, "the tour finishes")
    for i = printedBefore + 1, #W.printed do check(not W.printed[i]:find("could not"), "every tour stop opens and readies: " .. W.printed[i]) end
end

------------------------------------------------------------------
print(string.format("%d passed, %d failed", passed, failed))
os.exit(failed == 0 and 0 or 1)
