-- Let KOReader use the Apple Books fonts linked in <koreader data dir>/fonts.
-- To undo: delete this file and restart KOReader.
local DataStorage = require("datastorage")
local FontList = require("fontlist")
local FontSettings = require("ui/elements/font_settings")
local orig_getPath = FontSettings.getPath
function FontSettings:getPath(...)
    local dir = DataStorage:getDataDir() .. "/fonts"
    local path = orig_getPath(self, ...)
    return path and path ~= "" and (path .. ";" .. dir) or dir
end
-- On its first launch after an update, KOReader can list the fonts before add-ons load.
-- Without a fresh list it would quietly show books in another font.
FontList.fontlist, FontList.fontnames = {}, {}
