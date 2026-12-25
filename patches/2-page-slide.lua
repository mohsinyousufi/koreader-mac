-- Slide pages like Apple Books, and turn exactly one page per trackpad swipe.
-- Uses KOReader's own "Page turn animations" switch (menu: Taps and gestures > Page turns).
-- To undo: delete this file and restart KOReader.

local Device = require("device")
local Event = require("ui/event")
local ReaderPaging = require("apps/reader/modules/readerpaging")
local ReaderUI = require("apps/reader/readerui")
local UIManager = require("ui/uimanager")
local ffi = require("ffi")
local SDL = require("ffi/SDL3")
local Screen = Device.screen
local lib = SDL.SDL

local DURATION_MS = 280

ffi.cdef[[
struct SDL_FRect { float x, y, w, h; };
void SDL_PumpEvents(void);
bool SDL_HasEvent(uint32_t);
uint64_t SDL_GetTicksNS(void);
void SDL_DelayNS(uint64_t);
]]

Device.canDoSwipeAnimation = function() return true end
if G_reader_settings:hasNot("swipe_animations") then
    G_reader_settings:makeTrue("swipe_animations")
end

-- The open book, if it is showing whole pages with no menu or dialog on top.
local function pagedReader()
    local reader = ReaderUI.instance
    if not reader or not reader.document or UIManager:getTopmostVisibleWidget() ~= reader then return end
    if reader.rolling then
        return reader.view.view_mode == "page" and reader or nil
    end
    return reader.paging and not reader.view.page_scroll and reader or nil
end

---- Animation ----

function Screen:setSwipeAnimations(enabled)
    local reader = enabled and self.bb:getRotation() == 0 and pagedReader()
    self.swipe_animations = reader and true or false
    self.swipe_from = reader and (reader.rolling or reader.paging).current_page
end

function Screen:setSwipeDirection(forward)
    self.swipe_forward = forward
end

-- PDFs don't announce page turns, so do it for them.
local orig_gotoPage = ReaderPaging._gotoPage
function ReaderPaging:_gotoPage(number, ...)
    local from = self.current_page
    if from and from > 0 and number and number ~= from and number >= 1 and number <= (self.number_of_pages or 0) then
        self.ui:handleEvent(Event:new("PageChangeAnimation", number > from))
    end
    return orig_gotoPage(self, number, ...)
end

local spare, spare_w, spare_h
local function nowMs() return tonumber(lib.SDL_GetTicksNS()) / 1e6 end

local function slide(bb, forward)
    local w, h = SDL.w, SDL.h
    if spare and (spare_w ~= w or spare_h ~= h) then
        SDL.destroyTexture(spare)
        spare = nil
    end
    -- The window's texture still holds the old page; draw the new one into the other texture.
    local old, new = SDL.texture, spare or SDL.createTexture(w, h)
    lib.SDL_UpdateTexture(new, nil, bb.data, bb.stride)
    SDL.texture, spare, spare_w, spare_h = new, old, w, h

    local dir = forward and 1 or -1
    local rect_old, rect_new = ffi.new("SDL_FRect", 0, 0, w, h), ffi.new("SDL_FRect", 0, 0, w, h)
    local start = nowMs()
    while true do
        local frame_start = nowMs()
        local t = (frame_start - start) / DURATION_MS
        -- Another key press or click is waiting: jump to the end so fast flipping stays fast.
        lib.SDL_PumpEvents()
        if t >= 1 or lib.SDL_HasEvent(lib.SDL_EVENT_KEY_DOWN) or lib.SDL_HasEvent(lib.SDL_EVENT_MOUSE_BUTTON_DOWN) then
            break
        end
        local offset = math.floor(w * (1 - (1 - t) ^ 3) + 0.5)
        rect_old.x = -dir * offset
        rect_new.x = dir * (w - offset)
        lib.SDL_RenderClear(SDL.renderer)
        lib.SDL_RenderTexture(SDL.renderer, old, nil, rect_old)
        lib.SDL_RenderTexture(SDL.renderer, new, nil, rect_new)
        if Screen.on_slide_frame then Screen.on_slide_frame(t) end
        lib.SDL_RenderPresent(SDL.renderer) -- normally waits for the display
        local spent = nowMs() - frame_start
        if spent < 4 then lib.SDL_DelayNS(math.floor((4 - spent) * 1e6)) end
    end
    lib.SDL_RenderClear(SDL.renderer)
    lib.SDL_RenderTexture(SDL.renderer, new, nil, nil)
    lib.SDL_RenderPresent(SDL.renderer)
end

local orig_render = Screen._render
function Screen:_render(bb, x, y, w, h)
    if self.swipe_animations and w * h >= 0.8 * SDL.w * SDL.h then
        self.swipe_animations = false
        local reader = pagedReader()
        -- Nothing to slide if the page didn't change (e.g. at the end of the book).
        if reader and (reader.rolling or reader.paging).current_page ~= self.swipe_from then
            return slide(bb, self.swipe_forward)
        end
    end
    return orig_render(self, bb, x, y, w, h)
end

---- One page per swipe ----

local swipe = { last = -math.huge, turned = -math.huge, sum = 0, dir = 0, armed = true, peak = 0, low = 0 }

-- Takes a scroll delta (positive = forward) and returns 1, -1 or nil.
-- macOS keeps sending "momentum" after the fingers lift; that must not turn more pages.
local function swipeTurn(delta, ms)
    if delta == 0 then return end
    local size, dir = math.abs(delta), delta > 0 and 1 or -1
    if ms - swipe.last > 120 or dir ~= swipe.dir then
        swipe.armed, swipe.sum = true, 0
    end
    swipe.last, swipe.dir = ms, dir
    if not swipe.armed then
        if size >= swipe.peak then
            swipe.peak, swipe.low = size, size
        elseif size < swipe.low then
            swipe.low = size
        end
        -- Speeding up again after slowing down means a new swipe.
        if ms - swipe.turned > 200 and swipe.low < swipe.peak * 0.5 and size > swipe.low * 2 + 0.3 then
            swipe.armed, swipe.sum = true, 0
        else
            return
        end
    end
    swipe.sum = swipe.sum + size
    if swipe.sum >= 1 then
        swipe.armed, swipe.turned, swipe.peak, swipe.low = false, ms, size, size
        return dir
    end
end
Screen.swipeTurn = swipeTurn

local orig_handleSdlEv = Device.input.handleSdlEv
Device.input.handleSdlEv = function(input, ev)
    if ev.code == lib.SDL_EVENT_MOUSE_WHEEL then
        local reader = pagedReader()
        if reader then
            local x, y = ev.value.x, ev.value.y
            local turn = swipeTurn(math.abs(x) > math.abs(y) and x or -y, tonumber(ev.value.timestamp) / 1e6)
            if turn then reader:handleEvent(Event:new("GotoViewRel", turn)) end
            return
        end
    end
    return orig_handleSdlEv(input, ev)
end
