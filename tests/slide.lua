-- Page slide and trackpad swipes, on the sample EPUB and (TEST_PDF=1) the sample PDF.
local T = dofile(os.getenv("TEST_DIR") .. "/lib.lua")
local Device = require("device")
local InfoMessage = require("ui/widget/infomessage")
local ReaderUI = require("apps/reader/readerui")
local SDL = require("ffi/SDL3")
local UIManager = require("ui/uimanager")
local ffi = require("ffi")
local Screen = Device.screen
local pdf = os.getenv("TEST_PDF") == "1"

ffi.cdef[[
struct test_surface { uint32_t flags; int format, w, h, pitch; uint8_t* pixels; };
SDL_Surface* SDL_RenderReadPixels(SDL_Renderer*, const SDL_Rect*);
]]

local frames, middle = 0, nil
Screen.on_slide_frame = function(t)
    frames = frames + 1
    if t > 0.1 and t < 0.6 and not middle then
        local surface = SDL.SDL.SDL_RenderReadPixels(SDL.renderer, nil)
        assert(surface ~= nil, "cannot read the window's pixels")
        local s = ffi.cast("struct test_surface*", surface)
        middle = { w = s.w, h = s.h, pitch = s.pitch, data = ffi.string(s.pixels, s.pitch * s.h) }
        SDL.SDL.SDL_DestroySurface(surface)
    end
end

local function page()
    local reader = ReaderUI.instance
    return (reader.rolling or reader.paging).current_page
end

local function screen()
    local bb = Screen.bb
    return { w = bb.w, h = bb.h, pitch = tonumber(bb.stride), data = ffi.string(bb.data, tonumber(bb.stride) * bb.h) }
end

local function same(a, ax, b, bx) -- compare a sample of one column in each picture (green, so channel order does not matter)
    for y = 7, a.h - 1, 7 do
        if math.abs(a.data:byte(y * a.pitch + ax * 4 + 2) - b.data:byte(y * b.pitch + bx * 4 + 2)) > 2 then return false end
    end
    return true
end

-- Is `mid` the old page moved by some distance, with the new page following right behind it?
local function isSlide(mid, old, new, forward)
    local w = old.w
    if mid.w ~= w or mid.h ~= old.h then return false end
    for offset = 1, w - 1 do
        local ok = true
        for x = 0, w - 1, 11 do
            local from_old = forward and x + offset or x - offset
            if from_old >= 0 and from_old < w then
                ok = same(mid, x, old, from_old)
            else
                ok = same(mid, x, new, forward and from_old - w or from_old + w)
            end
            if not ok then break end
        end
        if ok then return true end
    end
    return false
end

local function turn(diff)
    T.repaint()
    local old, from = screen(), page()
    frames, middle = 0, nil
    T.send("GotoViewRel", diff)
    UIManager:forceRePaint()
    return { frames = frames, moved = page() - from, mid = middle, old = old, new = screen() }
end

local function closeOthers()
    while UIManager:getTopmostVisibleWidget() ~= ReaderUI.instance do
        UIManager:close(UIManager:getTopmostVisibleWidget())
    end
end

---- Swipes ----

local clock = 1e9 -- fake event time, in nanoseconds
local WHEEL = SDL.SDL.SDL_EVENT_MOUSE_WHEEL
local function wheel(sizes, vertical, sign)
    for _, size in ipairs(sizes) do
        clock = clock + 16e6
        local x, y = vertical and 0 or size * sign, vertical and -size * sign or 0
        Device.input:handleSdlEv({ code = WHEEL, value = { x = x, y = y, integer_x = 0, integer_y = 0, timestamp = clock } })
    end
end
local FINGER = { 0.2, 0.6, 1.5, 3, 4.5, 5, 4.8 }
local MOMENTUM = {}
for i = 1, 60 do MOMENTUM[i] = 4.6 * 0.93 ^ i end
local function swipe(sign, vertical, tail)
    wheel(FINGER, vertical, sign)
    wheel({ unpack(MOMENTUM, 1, tail or #MOMENTUM) }, vertical, sign)
end
local function swiped(what, expected, action)
    clock = clock + 1e9
    T.send("GotoPage", 3)
    T.repaint()
    action()
    UIManager:forceRePaint()
    T.check(page() - 3 == expected, string.format("%s: %+d page(s)", what, page() - 3))
end

T.run(function(reader)
    local last = reader.document:getPageCount()
    assert(last >= 4, "the sample needs at least 4 pages, it has " .. last)

    T.send("GotoPage", 2)
    local r = turn(1)
    T.check(r.moved == 1 and r.frames > 5 and r.mid and isSlide(r.mid, r.old, r.new, true),
        "next page slides in from the right (" .. r.frames .. " frames)")
    r = turn(-1)
    T.check(r.moved == -1 and r.frames > 5 and r.mid and isSlide(r.mid, r.old, r.new, false),
        "previous page slides in from the left (" .. r.frames .. " frames)")

    T.send("GotoPage", last)
    r = turn(1)
    T.check(r.moved == 0 and r.frames == 0, "no slide at the end of the book")
    closeOthers()

    T.send("GotoPage", 2)
    T.repaint()
    UIManager:show(InfoMessage:new{ text = "A dialog" })
    UIManager:forceRePaint()
    r = turn(1)
    T.check(r.moved == 1 and r.frames == 0, "no slide under a dialog")
    closeOthers()

    G_reader_settings:makeFalse("swipe_animations")
    r = turn(1)
    T.check(r.moved == 1 and r.frames == 0, "no slide when page turn animations are off")
    G_reader_settings:makeTrue("swipe_animations")

    swiped("one swipe with momentum", 1, function() swipe(1) end)
    swiped("one swipe back", -1, function() swipe(-1) end)
    swiped("one vertical swipe", 1, function() swipe(1, true) end)
    swiped("one vertical swipe back", -1, function() swipe(-1, true) end)
    -- The second swipe starts while the first one's momentum is still arriving.
    swiped("two overlapping swipes back", -2, function() swipe(-1, false, 25) swipe(-1) end)
    swiped("forward, then straight back", 0, function() swipe(1, false, 25) swipe(-1) end)

    if pdf then
        T.send("SetScrollMode", true)
        T.repaint()
        frames = 0
        T.send("GotoViewRel", 1)
        UIManager:forceRePaint()
        T.check(frames == 0, "no slide in a PDF's continuous scroll mode")
    end
end)
