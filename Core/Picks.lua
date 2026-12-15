----------------------------------------------------------------------
-- Overseer - what the pickers offer, from the generated data (Data/*.lua, tools/gendata.py).
--
--   spell       a class's trainer spells (O.Data.classSpells), by level; fills the spell id
--   skill       every skill line worth setting (O.Data.skills), in groups; fills the skill id
--   profession  the skill lines with recipes, which `learn all recipes` knows; fills the English name,
--               which is what that command matches
--   enchant     every permanent enchant a spell puts on an item (O.Data.enchants), grouped by the slot its
--               recipe goes on; fills the SpellItemEnchantment id `item enchant` takes
-- A catalog field asks for one with `picker = "spell"|"skill"|"profession"|"enchant"` (UI/Picker.lua draws it).
----------------------------------------------------------------------
local O = Overseer
local Picks = O:Module("Picks")

local function words(text)
    local out = {}
    for w in tostring(text or ""):lower():gmatch("%S+") do out[#out + 1] = w end
    return out
end

local function matches(hay, ws)
    hay = hay:lower()
    for _, w in ipairs(ws) do if not hay:find(w, 1, true) then return false end end
    return true
end

-- The classes with trainer spells: { { id, name }, ... } by id.
function Picks.Classes()
    local out = {}
    for id, name in pairs(O.Data.classes or {}) do out[#out + 1] = { id = id, name = name } end
    table.sort(out, function(a, b) return a.id < b.id end)
    return out
end

-- The class to start the spell picker on: your target's if it's a player, else yours.
function Picks.DefaultClass()
    local unit = (UnitExists and UnitExists("target") and UnitIsPlayer and UnitIsPlayer("target")) and "target" or "player"
    local _, _, id = UnitClass(unit)
    if id and O.Data.classSpells[id] then return id end
    return Picks.Classes()[1] and Picks.Classes()[1].id
end

-- A spell's rank, when the client can say ("Rank 3"), else "".
function Picks.Rank(id)
    local sub = C_Spell and C_Spell.GetSpellSubtext and C_Spell.GetSpellSubtext(id)
        or (GetSpellSubtext and GetSpellSubtext(id))
    return sub or ""
end

-- Rows for a picker: { { value = <what goes in the box>, label, note, group } } filtered by `text`'s words.
function Picks.Rows(kind, text, classId)
    local ws, out = words(text), {}
    if kind == "spell" then
        for _, s in ipairs(O.Data.classSpells[classId] or {}) do
            local id, level, name = s[1], s[2], s[3]
            if matches(name .. " " .. id, ws) then
                out[#out + 1] = { value = tostring(id), label = name, note = level > 0 and ("level " .. level) or "", id = id }
            end
        end
    elseif kind == "enchant" then
        for _, g in ipairs(O.Data.enchants or {}) do
            for _, e in ipairs(g[2]) do
                local id, recipe, name = e[1], e[2], e[3]
                if matches(recipe .. " " .. name .. " " .. g[1] .. " " .. id, ws) then
                    out[#out + 1] = { value = tostring(id), label = recipe, note = name ~= recipe and (g[1] .. ": " .. name) or g[1],
                                      id = id }
                end
            end
        end
    else
        for _, g in ipairs(O.Data.skills or {}) do
            for _, sk in ipairs(g[2]) do
                -- `learn all recipes` takes only the lines with recipes (SkillLine.CanLink, as its handler checks).
                if kind == "skill" or sk[3] == 1 then
                    if matches(sk[2] .. " " .. sk[1] .. " " .. g[1], ws) then
                        out[#out + 1] = { value = kind == "profession" and sk[2] or tostring(sk[1]), label = sk[2],
                                          note = g[1], id = sk[1] }
                    end
                end
            end
        end
    end
    return out
end
