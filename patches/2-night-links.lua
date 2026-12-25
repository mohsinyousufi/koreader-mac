-- In night mode only: make book links light blue and headings white.
-- To undo: delete this file and restart KOReader.

local Event = require("ui/event")
local ReaderStyleTweak = require("apps/reader/modules/readerstyletweak")
local ReaderUI = require("apps/reader/readerui")
local Screen = require("device").screen
local UIManager = require("ui/uimanager")

-- Night mode turns black text white, but leaves coloured text (e.g. dark red) as it is.
local NIGHT_CSS = [[
h1, h2, h3, h4, h5, h6, h1 *, h2 *, h3 *, h4 *, h5 *, h6 * { color: black !important; }
a[href], a[href] * { color: #6CB4FF !important; }
]]

local orig_updateCssText = ReaderStyleTweak.updateCssText
function ReaderStyleTweak:updateCssText(apply)
    orig_updateCssText(self, false)
    if Screen.night_mode then
        self.css_text = (self.css_text or "") .. "\n" .. NIGHT_CSS
    end
    if apply then
        self.ui:handleEvent(Event:new("ApplyStyleSheet"))
    end
end

local orig_toggleNightMode = Screen.toggleNightMode
function Screen:toggleNightMode()
    orig_toggleNightMode(self)
    UIManager:nextTick(function()
        local reader = ReaderUI.instance
        if reader and reader.rolling and reader.styletweak then
            reader.styletweak:updateCssText(true)
        end
    end)
end
