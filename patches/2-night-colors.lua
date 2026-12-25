-- Night mode only: keep coloured parts of a book readable.
-- To undo: delete this file and restart KOReader.
--
-- KOReader's night mode turns black text white, but keeps coloured text and backgrounds exactly
-- as they are. So a pale blue table row stays pale while its text turns white, and dark purple
-- code stays dark on black. This patch swaps light and dark for those colours too, keeping
-- their tint: pale blue becomes dark blue, dark purple becomes light purple. Images are untouched.

local Blitbuffer = require("ffi/blitbuffer")
local CreDocument = require("document/credocument")
local Event = require("ui/event")
local ReaderStyleTweak = require("apps/reader/modules/readerstyletweak")
local ReaderUI = require("apps/reader/readerui")
local Screen = require("device").screen
local UIManager = require("ui/uimanager")
local bit = require("bit")
local ffi = require("ffi")
local band, bor, bxor, lshift, rshift = bit.band, bit.bor, bit.bxor, bit.lshift, bit.rshift

---- Colours ----

local function pixels(bb)
    return ffi.cast("int32_t*", bb.data), tonumber(bb.stride) / 4 * bb.h
end

local function hasColor(bb)
    local p, n = pixels(bb)
    for i = 0, n - 1 do
        if band(bxor(p[i], rshift(p[i], 8)), 0xFFFF) ~= 0 then return true end -- red, green, blue differ
    end
    return false
end

local function clamp(v) return v < 0 and 0 or v > 255 and 255 or v end

-- `kept` is the page as KOReader draws it, with colours prepared to survive night mode's inversion.
-- `plain` is the same page without that preparation. They differ only where the book's own text,
-- backgrounds or borders are coloured, never in images. There, mirror the brightness but not the tint.
-- (The screen shows 255 - value, so 2 * brightness - colour ends up as colour + 255 - 2 * brightness.)
local function swapLightAndDark(kept, plain)
    local k, n = pixels(kept)
    local p = pixels(plain)
    for i = 0, n - 1 do
        local v = p[i]
        if k[i] ~= v then
            local r, g, b = band(v, 0xFF), band(rshift(v, 8), 0xFF), band(rshift(v, 16), 0xFF)
            local twice = rshift(r * 77 + g * 150 + b * 29, 7)
            k[i] = bor(clamp(twice - r), lshift(clamp(twice - g), 8), lshift(clamp(twice - b), 16), 0xFF000000)
        end
    end
end

local plain
local orig_drawCurrentView = CreDocument.drawCurrentView
function CreDocument:drawCurrentView(target, x, y, rect, pos)
    orig_drawCurrentView(self, target, x, y, rect, pos)
    if not Screen.night_mode or not self.render_color or not hasColor(self.buffer) then return end
    if plain and (plain.w ~= rect.w or plain.h ~= rect.h) then
        plain:free()
        plain = nil
    end
    plain = plain or Blitbuffer.new(rect.w, rect.h, Blitbuffer.TYPE_BBRGB32)
    self._document:drawCurrentPage(plain, true, self._nightmode_images, self._smooth_scaling, Screen.sw_dithering, false)
    swapLightAndDark(self.buffer, plain)
    target:blitFrom(self.buffer, x, y, 0, 0, rect.w, rect.h)
end

---- Links and headings ----

-- These are the light-page colours: on screen, headings turn white and links light blue (#6CB4FF).
-- A heading's own background goes too, because white text needs a dark one.
local NIGHT_CSS = [[
h1, h2, h3, h4, h5, h6, h1 *, h2 *, h3 *, h4 *, h5 *, h6 * { color: black !important; background-color: transparent !important; }
a[href], a[href] * { color: #1D65B0 !important; }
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
