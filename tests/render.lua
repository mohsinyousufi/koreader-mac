-- Colours on real pages. TEST_MODE is night or light. Light pages are saved as checksums, so that
-- ./prove can compare them with KOReader running without 2-night-colors.lua.
local T = dofile(os.getenv("TEST_DIR") .. "/lib.lua")
local px = T.px
local Screen = require("device").screen
local night = os.getenv("TEST_MODE") == "night"
local shots = os.getenv("TEST_SHOTS")

local TEXTS = {
    "Crimson heading", "Plain words", "Fruit", "Tinted apple", "Untinted pear", "Second plum",
    "Greyhead bird", "Navyhead bird", "Ordinary wren", "Yellowed finch", "Banner heading",
    "Another heading", "chapterlink", "keywordish", "commentary", "stringy", "31415", "plaincode", "Callout words",
}

local function image(reader)
    local _, _, box = px.text("Callout words")
    -- The orange square is below the callout.
    for y = box.y + box.h, Screen:getHeight() - 1 do
        local c = px.get(box.x + 40, y)
        if c[1] == 230 and c[2] == 120 and c[3] == 20 then return true end
    end
end

-- Half-transparent orange on the callout's tint, as the author's light page shows it.
local function glass()
    local _, _, box = px.text("Glassy picture")
    for y = box.y + box.h, Screen:getHeight() - 1 do
        local c = px.get(box.x + 40, y)
        if math.abs(c[1] - 242) < 12 and math.abs(c[2] - 182) < 12 and math.abs(c[3] - 122) < 24 then return true end
    end
end

T.run(function(reader)
    T.check(Screen.night_mode == night, "KOReader is in " .. os.getenv("TEST_MODE") .. " mode")
    local bg, fg = {}, {}
    for _, text in ipairs(TEXTS) do
        bg[text], fg[text] = px.text(text)
        local contrast = px.contrast(bg[text], fg[text])
        T.check(contrast >= 4.5, string.format("%-16s %s on %s, contrast %.1f", text, px.show(fg[text]), px.show(bg[text]), contrast))
    end
    T.check(image(reader), "image keeps its own colours")

    T.check(glass(), "translucent image on a tint keeps its colours")

    local row, plain = bg["Tinted apple"], bg["Untinted pear"]
    T.check(px.show(row) ~= px.show(plain) and row[3] > row[1], "striped rows are still striped, and still bluish")
    local link = fg["chapterlink"]
    if night then
        T.check(px.show(plain) == "#000000", "page is black")
        T.check(link[3] > 220 and link[3] > link[1] + 80, "link is light blue")
        T.check(px.show(fg["Crimson heading"]) == "#ffffff", "heading is white")
        for _, text in ipairs({ "Tinted apple", "Callout words", "plaincode", "Yellowed finch" }) do
            T.check(px.contrast(bg[text], { 0, 0, 0 }) < 2.5, "background is dark behind: " .. text)
        end
        local purple = fg["keywordish"]
        T.check(purple[1] > purple[2] and purple[3] > purple[2], "purple code is still purple")

        T.send("ToggleNightmodeImages", false)
        local same = true
        for _, text in ipairs(TEXTS) do
            local b, f = px.text(text)
            same = same and px.show(b) == px.show(bg[text]) and px.show(f) == px.show(fg[text])
        end
        T.check(same, "text and backgrounds look the same with KOReader's Invert Images turned off")
        T.send("ToggleNightmodeImages", true)
    else
        T.check(px.show(plain) == "#ffffff", "page is white")
        T.check(px.show(row) == "#f1f6fc", "striped row has the author's colour")
    end

    if shots then
        for name, text in pairs({ tables = "Plain words", code = "Another heading" }) do
            px.text(text)
            Screen:shot(shots .. "/" .. name .. "-" .. os.getenv("TEST_MODE") .. ".png")
        end
    end

    -- Checksums of every page, then again after switching modes there and back.
    local function hashes()
        local list = {}
        for page = 1, reader.document:getPageCount() do
            T.send("GotoPage", page)
            T.repaint()
            table.insert(list, px.hash())
        end
        return table.concat(list, "\n") .. "\n"
    end
    local before = hashes()
    require("ui/uimanager"):broadcastEvent(require("ui/event"):new("ToggleNightMode"))
    T.wait(0.3)
    local other = hashes()
    require("ui/uimanager"):broadcastEvent(require("ui/event"):new("ToggleNightMode"))
    T.wait(0.3)
    T.check(before ~= other and hashes() == before, "switching night mode off and on again gives the same pages")
    local f = assert(io.open(os.getenv("TEST_OUT") .. ".pages", "w"))
    f:write(night and other or before)
    f:close()
end)
