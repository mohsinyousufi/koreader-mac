-- The Apple font is really used, not only named in the settings.
local T = dofile(os.getenv("TEST_DIR") .. "/lib.lua")

T.run(function(reader)
    -- settings.lua repeats these, and a KOReader update could change them.
    local ours = dofile(os.getenv("TEST_DIR") .. "/../settings.lua").footer_defaults
    local theirs, wrong = require("apps/reader/modules/readerfooter").default_settings, {}
    for k, v in pairs(theirs) do
        -- What is missing counts as off. Battery depends on the Mac.
        if (ours[k] or false) ~= v and k ~= "battery" then table.insert(wrong, k) end
    end
    T.check(#wrong == 0, "footer defaults match KOReader's " .. table.concat(wrong, ", "))

    local doc = reader.document
    T.check(doc:getFontFace() == "Iowan Old Style", "book font: " .. tostring(doc:getFontFace()))
    local file = require("libs/libkoreader-cre").getFontFaceFilenameAndFaceIndex("Iowan Old Style")
    T.check(file and file:find("/fonts/Iowan Old Style.ttc", 1, true), "font file: " .. tostring(file))
    -- If the font were missing, KOReader would draw both of these in the same fallback font.
    T.send("GotoPage", 3)
    T.repaint()
    local iowan = T.px.hash()
    for _, other in ipairs({ "Charter", "A font that does not exist" }) do
        doc:setFontFace(other)
        T.send("UpdatePos")
        T.repaint()
        T.check(T.px.hash() ~= iowan, "page looks different in: " .. other)
    end
end)
