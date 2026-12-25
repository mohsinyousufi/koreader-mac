-- A books folder chosen with `./install.sh --books`, here through a link to its real location.
local T = dofile(os.getenv("TEST_DIR") .. "/lib.lua")
local DocSettings = require("docsettings")
local util = require("util")

T.run(function(reader)
    T.check(reader.document.file:find("/Real/", 1, true), "book is open from the folder's real location")
    T.check(reader.document.configurable.font_size == 18, "the phone's font size is ignored in the chosen folder")
    reader:saveSettings()
    local sdr = reader.document.file:gsub("%.epub$", ".sdr/metadata.epub.lua")
    T.check(assert(loadfile(sdr))().copt_font_size == 40, "and kept in the synced file")

    local default = os.getenv("HOME") .. "/Books/sample"
    util.makePath(default .. ".sdr")
    util.writeToFile("return { copt_font_size = 33 }", default .. ".sdr/metadata.epub.lua")
    T.check(DocSettings:open(default .. ".epub").data.copt_font_size == 33, "~/Books is left alone when another folder is chosen")
end)
