-- Small helper for tests that run inside a real KOReader. Loaded as a "2-zz" patch by ./prove.
local Device = require("device")
local Event = require("ui/event")
local ReaderUI = require("apps/reader/readerui")
local UIManager = require("ui/uimanager")
local ffi = require("ffi")
local Screen = Device.screen

local T = { failed = false }
local out = assert(io.open(os.getenv("TEST_OUT"), "w"))

function T.check(ok, what)
    out:write(ok and "  ok    " or "  FAIL  ", what, "\n")
    out:flush()
    return ok
end

function T.wait(seconds)
    local co = coroutine.running()
    UIManager:scheduleIn(seconds or 0.05, function() T.resume(co) end)
    coroutine.yield()
end

function T.resume(co)
    local ok, err = coroutine.resume(co)
    if not ok then T.check(false, debug.traceback(co, tostring(err))) end
    if coroutine.status(co) == "dead" then
        if ok then out:write("DONE\n") end
        out:close()
        UIManager:quit(0)
    end
end

-- Run `test(reader)` once the book is open.
function T.run(test)
    local co = coroutine.create(function()
        repeat T.wait(0.2) until ReaderUI.instance and ReaderUI.instance.document
        T.wait(0.5)
        -- Close KOReader's first-launch messages, which would cover the page.
        while UIManager:getTopmostVisibleWidget() ~= ReaderUI.instance do
            UIManager:close(UIManager:getTopmostVisibleWidget())
        end
        test(ReaderUI.instance)
    end)
    UIManager:scheduleIn(0.1, function() T.resume(co) end)
end

function T.repaint()
    T.wait()
    UIManager:setDirty("all", "full")
    UIManager:forceRePaint()
end

function T.send(name, ...)
    ReaderUI.instance:handleEvent(Event:new(name, ...))
end

---- Pixels, exactly as they are sent to the window ----

local px = {}
T.px = px

function px.get(x, y)
    local bb = Screen.bb
    local p = ffi.cast("uint8_t*", bb.data) + y * tonumber(bb.stride) + x * 4
    return { p[0], p[1], p[2] }
end

local function luminance(c)
    local function f(v)
        v = v / 255
        return v <= 0.03928 and v / 12.92 or ((v + 0.055) / 1.055) ^ 2.4
    end
    return 0.2126 * f(c[1]) + 0.7152 * f(c[2]) + 0.0722 * f(c[3])
end

-- WCAG contrast: 1 is invisible, 4.5 is the usual minimum for reading, 21 is black on white.
function px.contrast(a, b)
    local la, lb = luminance(a), luminance(b)
    return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05)
end

function px.show(c) return string.format("#%02x%02x%02x", c[1], c[2], c[3]) end

-- Find `text` on its page and return its background colour, its text colour and its box.
function px.text(text)
    local doc = ReaderUI.instance.document
    local found = doc:findAllText(text, false, 0, 1, false)
    assert(found and found[1], "not in the book: " .. text)
    T.send("GotoXPointer", found[1].start)
    T.repaint()
    local box = assert(doc:getScreenBoxesFromPositions(found[1].start, found[1]["end"], true)[1], "not on screen: " .. text)
    local counts, colors, bg = {}, {}, nil
    for y = box.y, box.y + box.h - 1 do
        for x = box.x, box.x + box.w - 1 do
            local c = px.get(x, y)
            local key = px.show(c)
            colors[key], counts[key] = c, (counts[key] or 0) + 1
            if not bg or counts[key] > counts[bg] then bg = key end
        end
    end
    -- Letter edges are blended, so the text colour is the commonest colour among those furthest from the background.
    local best = 0
    for _, c in pairs(colors) do best = math.max(best, px.contrast(c, colors[bg])) end
    local fg = bg
    for key, c in pairs(colors) do
        if px.contrast(c, colors[bg]) > best * 0.9 and (fg == bg or counts[key] > counts[fg]) then fg = key end
    end
    return colors[bg], colors[fg], box
end

function px.hash()
    local bb = Screen.bb
    return require("ffi/sha2").md5(ffi.string(bb.data, tonumber(bb.stride) * bb.h))
end

return T
