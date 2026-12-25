-- Styling stays on this computer; the synced .sdr file keeps the other device's styling and gets
-- this computer's reading position. TEST_PHASE 1 and 2 are two launches of KOReader.
local T = dofile(os.getenv("TEST_DIR") .. "/lib.lua")
local DataStorage = require("datastorage")
local DocSettings = require("docsettings")
local dump = require("dump")
local ffiUtil = require("ffi/util")
local util = require("util")

local HOME = os.getenv("HOME")
local BOOK = HOME .. "/Books/sample.epub"
local SDR = HOME .. "/Books/sample.sdr/metadata.epub.lua"

local function read(path) return assert(loadfile(path))() end
local function write(path, data)
    util.makePath((util.splitFilePathName(path)))
    util.writeToFile("return " .. dump(data), path)
end

local PHONE_STYLE = {
    copt_font_size = 40, copt_visible_pages = 1, copt_line_spacing = 130, copt_h_page_margins = { 5, 5 },
    font_face = "Noto Serif", show_overlap_enable = true, style_tweaks_enabled = false, css = "./data/epub.css",
}
local function keepsPhoneStyle(data, changes)
    for k, v in pairs(PHONE_STYLE) do
        if changes and changes[k] ~= nil then v = changes[k] end
        if dump(data[k], nil, true) ~= dump(v, nil, true) then return false end
    end
    -- and nothing of this computer's styling was added
    return data.copt_b_page_margin == nil and data.kopt_font_size == nil
end

if os.getenv("TEST_PHASE") == "1" then
    local data = {
        doc_path = "/sdcard/Books/sample.epub", partial_md5_checksum = util.partialMD5(BOOK),
        summary = { status = "reading", note = "from the phone" }, percent_finished = 0.01,
    }
    for k, v in pairs(PHONE_STYLE) do data[k] = v end
    write(SDR, data)

    T.run(function(reader)
        T.check(reader.document.configurable.font_size == 18 and reader.document:getFontFace() == "Iowan Old Style",
            "book opens with this computer's styling, not the phone's")
        T.send("SetFontSize", 23)
        T.send("GotoPage", 4)
        T.repaint()
        reader:saveSettings()
        local saved = read(SDR)
        T.check(keepsPhoneStyle(saved), "synced file keeps the phone's styling")
        T.check(saved.last_xpointer == reader.document:getXPointer() and saved.percent_finished > 0.1, "synced file gets the new reading position")
        T.check(saved.summary.note == "from the phone", "synced file keeps the phone's note")

        saved.copt_font_size, saved.font_face = 44, "Noto Sans"
        write(SDR, saved)
        T.send("GotoPage", 3)
        T.repaint()
        reader:saveSettings()
        saved = read(SDR)
        T.check(keepsPhoneStyle(saved, { copt_font_size = 44, font_face = "Noto Sans" }), "restyling on the phone while the book is open here survives")
        T.check(saved.last_xpointer == reader.document:getXPointer(), "and the reading position is still saved")
    end)
    return
end

local CHANGED = { copt_font_size = 44, font_face = "Noto Sans" }
T.run(function(reader)
    T.check(reader.document.configurable.font_size == 23, "this computer's font size comes back after a restart")
    T.check(DocSettings:open(BOOK).data.show_overlap_enable == false, "so does a setting turned off here but on there")
    reader:saveSettings()
    T.check(keepsPhoneStyle(read(SDR), CHANGED), "synced file still has the phone's styling")

    -- A file that is damaged or missing for a moment must not cost the phone its styling.
    util.writeToFile("return { half a fi", SDR)
    reader:saveSettings()
    T.check(not keepsPhoneStyle(read(SDR), {}) and keepsPhoneStyle(read(SDR), CHANGED), "phone's styling is written back over a damaged file")
    os.remove(SDR)
    reader:saveSettings()
    T.check(keepsPhoneStyle(read(SDR), CHANGED), "phone's styling is written back if the file went missing")

    -- Rename, as KOReader's file browser does it.
    local position = read(SDR).last_xpointer
    local renamed = HOME .. "/Books/renamed.epub"
    ffiUtil.copyFile(BOOK, renamed)
    DocSettings.updateLocation(BOOK, renamed)
    local moved = read(HOME .. "/Books/renamed.sdr/metadata.epub.lua")
    T.check(keepsPhoneStyle(moved, CHANGED) and moved.last_xpointer == position, "renaming keeps the phone's styling and the position")
    T.check(DocSettings:open(renamed).data.copt_font_size == 23, "renaming keeps this computer's styling")

    -- Same book, but outside the synced folder: KOReader's normal behaviour. "Books 2" also starts with "Books".
    for _, dir in ipairs({ "/Elsewhere", "/Books 2" }) do
        local path, sdr = HOME .. dir .. "/sample.epub", HOME .. dir .. "/sample.sdr/metadata.epub.lua"
        write(sdr, { doc_path = path, partial_md5_checksum = util.partialMD5(BOOK), copt_font_size = 33 })
        ffiUtil.copyFile(BOOK, path)
        local store = util.readFromFile(DataStorage:getSettingsDir() .. "/local_book_style.lua")
        local outside = DocSettings:open(path)
        local opened = outside.data.copt_font_size
        outside:saveSetting("copt_font_size", 35)
        outside:flush()
        T.check(opened == 33 and read(sdr).copt_font_size == 35
            and util.readFromFile(DataStorage:getSettingsDir() .. "/local_book_style.lua") == store, "books in ~" .. dir .. " are left alone")
    end
end)
