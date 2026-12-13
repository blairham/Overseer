----------------------------------------------------------------------
-- Overseer - the screenshot tour: `/ov shots` opens each screen worth showing in turn and takes a game
-- screenshot of it, for the README. The files land in the game's Screenshots folder in tour order, as PNG;
-- the screenshot format is put back afterwards. Nothing here runs unless the command is typed.
----------------------------------------------------------------------
local O = Overseer

local S = O:Module("Shots")

S.SETTLE = 1.5 -- seconds a screen gets to draw and hear back from the server before its picture
S.GAP = 1.0    -- seconds after a picture, so the file is written before the next screen opens

-- Each stop: the file name it should end up with (docs/screenshots/<name>.png), how to open it, and
-- optionally `ready`, run once the screen has settled and given another settle before the picture (to pick the
-- first result of a search the screen ran). Nothing on the tour changes the world: searches and previews only.
S.TOUR = {
    { name = "desk",      open = function(W) W:Open("desk", "overview") end },
    { name = "tickets",   open = function(W) W:Open("desk", "tickets") end },
    { name = "gm-state",  open = function(W) W:Open("desk", "me") end },
    { name = "player",    open = function(W) W:OpenPlayer(UnitName("player")) end },
    { name = "gift",      open = function(W) return W:Open("items", "gift") end,
      ready = function(screen) if screen.results and screen.results[1] then screen:Select(screen.results[1]) end end },
    { name = "travel",    open = function(W) W:Open("travel", "go") end },
    { name = "builder",   open = function(W)
          local screen = W:Open("builder", "creatures")
          if screen.search then screen.search:SetText("Kodo"); screen:Find() end
          return screen
      end,
      ready = function(screen) if screen.results and screen.results[1] then screen:Select(screen.results[1]) end end },
    { name = "moderation", open = function(W) W:Open("moderation", "discipline") end },
    { name = "bots",      open = function(W) W:Open("bots", "fleet") end },
    { name = "console",   open = function(W) W:Open("console", "console") end },
    { name = "search",    open = function(W) W:OpenSearch("summon") end },
    { name = "settings",  open = function(W) W:Open("settings", "settings") end },
}

local function after(sec, fn)
    if C_Timer and C_Timer.After then C_Timer.After(sec, fn) else fn() end
end

-- Runs the tour. `take` is the screenshot function (the game's Screenshot unless a test passes its own).
function S:Run(take)
    if self.running then O:Print("the screenshot tour is already running"); return end
    take = take or Screenshot
    if not (take and O.Window) then O:Print("this client cannot take screenshots"); return end
    self.running = true
    local format = GetCVar and GetCVar("screenshotFormat")
    if SetCVar then SetCVar("screenshotFormat", "png") end
    if O.Bar then O.Bar:SetShown(true) end

    local i = 0
    local function step()
        i = i + 1
        local stop = self.TOUR[i]
        if not stop then
            if SetCVar and format then SetCVar("screenshotFormat", format) end
            self.running = false
            local names = {}
            for n, s in ipairs(self.TOUR) do names[n] = s.name end
            O:Print(#self.TOUR .. " screenshots taken, in this order: " .. table.concat(names, ", "))
            return
        end
        local ok, screen = pcall(stop.open, O.Window)
        if not ok then O:Print("could not open " .. stop.name .. ": " .. tostring(screen)) end
        local function shoot()
            if GameTooltip then GameTooltip:Hide() end -- the mouse may rest on a row and show its tooltip
            take()
            after(self.GAP, step)
        end
        after(self.SETTLE, function()
            if not (ok and stop.ready) then return shoot() end
            local fine, err = pcall(stop.ready, screen)
            if not fine then O:Print("could not ready " .. stop.name .. ": " .. tostring(err)) end
            after(self.SETTLE, shoot)
        end)
    end
    step()
end
