-- Multi Transform plugin (Mac-only addition). Same keys as WippZoom, but
-- Multi Transform has a button for each action in its Inspector "Quick" tab.
-- Each macro first clicks Inspector > Effects > Open FX > Quick so the button
-- is on screen, clicks it, then puts the cursor back.
-- Positions: config.multiTransform.
--
--   Ctrl+Alt+A  Copy B to A (refresh match)   Ctrl+Alt+W  Punch In  (B +0.1)
--   Ctrl+Alt+D  Swap A and B                  Ctrl+Alt+S  Punch Out (B -0.1)
local config = require("config")
local mouse  = require("lib.mouse")
local util   = require("lib.util")

local MT = {}

local function press(button)
    util.async(function()
        local c = config.multiTransform
        local orig = mouse.pos()
        for _, tab in ipairs({ c.effectsTab, c.openFXTab, c.quickTab }) do
            mouse.clickAt(tab)
            if (c.tabDelay or 0) > 0 then util.sleep(c.tabDelay) end
        end
        mouse.clickAt(c[button])
        mouse.warp(orig)
    end)
end

function MT.bind(g)
    g:bind("^!a", function() press("copyBtoA") end)
    g:bind("^!d", function() press("swap") end)
    g:bind("^!w", function() press("punchIn") end)
    g:bind("^!s", function() press("punchOut") end)
end

return MT
