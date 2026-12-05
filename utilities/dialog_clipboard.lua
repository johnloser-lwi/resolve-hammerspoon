-- Cmd+C / V / X / A inside Resolve's dialogs (Mac-only addition).
--
-- Resolve's menu bar owns Cmd+C/V/X/A for its own timeline actions, so in the
-- macOS dialogs it opens (the "Colors" picker, Save/Open panels) those keys
-- never reach the text field. Re-sending the keystroke would be swallowed the
-- same way, so in a dialog this does the edit directly instead:
--
--   Cmd+V  types the clipboard text into the field
--   Cmd+C  reads the field's selected text (accessibility) onto the clipboard
--   Cmd+X  copy, then Delete
--   Cmd+A  selects the whole field (accessibility)
--
-- Anywhere else in Resolve (timeline, Inspector, ...) the keystroke is passed
-- through untouched. The accessibility lookups run in a hotkey callback, not
-- an event tap, and have a short timeout, so a hung Resolve can't stall input.
local config = require("config")
local keys   = require("lib.keys")
local util   = require("lib.util")

local D = {}

local TEXT_ROLES = { AXTextField = true, AXTextArea = true, AXComboBox = true }

local function attr(el, name)
    local ok, v = pcall(el.attributeValue, el, name)
    if ok then return v end
end

-- The focused text field, if it sits in a dialog rather than Resolve's own
-- main window. Returns nil when the keystroke should pass through.
local function dialogField()
    local app = hs.application.frontmostApplication()
    if not app then return nil end
    local ax = hs.axuielement.applicationElement(app)
    if not ax then return nil end
    pcall(ax.setTimeout, ax, (config.dialogClipboard or {}).axTimeout or 0.3)

    local el = attr(ax, "AXFocusedUIElement")
    if not el then return nil end
    local role = attr(el, "AXRole")
    if not TEXT_ROLES[role] then return nil end

    local win = attr(el, "AXWindow") or attr(el, "AXTopLevelUIElement")
    local how
    if not win then
        -- Walk up to the field's window. Save/Open panels are drawn by a
        -- separate macOS process, so their fields have no window above them
        -- at all: that alone means "dialog".
        local p = el
        for _ = 1, 40 do
            p = attr(p, "AXParent")
            if not p then break end
            local r = attr(p, "AXRole")
            if r == "AXWindow" or r == "AXSheet" then win = p break end
        end
    end
    local inDialog
    if not win then
        inDialog, how = true, "no window (system panel)"
    else
        local r, sub = attr(win, "AXRole"), attr(win, "AXSubrole")
        local top = attr(el, "AXTopLevelUIElement")
        inDialog = r == "AXSheet" or (top and attr(top, "AXRole") == "AXSheet")
            or (sub ~= nil and sub ~= "AXStandardWindow")
        how = tostring(r) .. "/" .. tostring(sub)
    end
    util.log.d(string.format("dialog clipboard: role=%s window=%s -> %s",
        tostring(role), how, inDialog and "dialog" or "pass"))
    if inDialog then return el end
end

function D.paste()
    if not dialogField() then return keys.send("^v") end
    local text = hs.pasteboard.getContents()
    if not text or text == "" then return end
    -- A copied hex code or file name often ends in a newline, which would
    -- press Return (closing the dialog) when typed.
    text = text:gsub("[\r\n]+$", "")
    hs.eventtap.keyStrokes(text)
end

local function copySelection(el)
    local sel = attr(el, "AXSelectedText")
    if not sel or sel == "" then return false end
    hs.pasteboard.setContents(sel)
    return true
end

function D.copy()
    local el = dialogField()
    if not el then return keys.send("^c") end
    copySelection(el)
end

function D.cut()
    local el = dialogField()
    if not el then return keys.send("^x") end
    if copySelection(el) then hs.eventtap.keyStroke({}, "delete", 0) end
end

function D.selectAll()
    local el = dialogField()
    if not el then return keys.send("^a") end
    local value = attr(el, "AXValue")
    local n = type(value) == "string" and (utf8.len(value) or #value) or 0
    pcall(el.setAttributeValue, el, "AXSelectedTextRange", { location = 0, length = n })
end

-- g: a group that is active only while Resolve is frontmost.
function D.bind(g)
    local cfg = config.dialogClipboard
    if cfg and cfg.enabled == false then return end
    g:bind("#v", D.paste)
    g:bind("#c", D.copy)
    g:bind("#x", D.cut)
    g:bind("#a", D.selectAll)
end

return D
