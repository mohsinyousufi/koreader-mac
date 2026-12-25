-- Let KOReader use the Apple Books fonts linked in <koreader data dir>/fonts.
-- To undo: delete this file and restart KOReader.
local DataStorage = require("datastorage")
local FontSettings = require("ui/elements/font_settings")
local orig_getPath = FontSettings.getPath
function FontSettings:getPath(...)
    local dir = DataStorage:getDataDir() .. "/fonts"
    local path = orig_getPath(self, ...)
    return path and path ~= "" and (path .. ";" .. dir) or dir
end
