-- Keep this computer's book styling local while your books folder syncs between devices.
-- Reading position, highlights, notes and status still live in the synced .sdr files.
-- Styling chosen here is kept in <koreader data dir>/settings/local_book_style.lua,
-- and the styling already in a synced .sdr file (phone, e-reader) is written back untouched.
-- The books folder is ~/Books, or the one given to install.sh with --books.
-- To undo: delete this file and restart KOReader.

local DataStorage = require("datastorage")
local DocSettings = require("docsettings")
local LuaSettings = require("luasettings")
local ffiUtil = require("ffi/util")
local util = require("util")

local books_dir = G_reader_settings:readSetting("local_book_style_dir") or os.getenv("HOME") .. "/Books"
-- KOReader may open books by the folder's real location, if the books folder is a link.
local SYNCED_DIRS = { books_dir, ffiUtil.realpath(books_dir) }
local store = LuaSettings:open(DataStorage:getSettingsDir() .. "/local_book_style.lua")

local STYLE_KEYS = {
    css = true, font_face = true, font_family_fonts = true,
    style_tweaks = true, style_tweaks_enabled = true,
    book_style_tweak = true, book_style_tweak_enabled = true, book_style_tweak_last_edit_pos = true,
    hyphenation = true, hyph_force_algorithmic = true, hyph_soft_hyphens_only = true,
    hyph_trust_soft_hyphens = true, floating_punctuation = true,
    invert_ui_layout = true, show_overlap_enable = true, page_overlap_style = true,
    render_mode = true, gamma = true,
    zoom_mode = true, zoom_factor = true, normal_zoom_mode = true,
    flipping_zoom_mode = true, flipping_scroll_mode = true,
}

local function isStyle(key)
    -- This one can change how saved positions are interpreted, so it stays shared.
    if key == "copt_block_rendering_mode" then return false end
    return STYLE_KEYS[key] or key:find("^copt_") ~= nil or key:find("^kopt_") ~= nil
end

local function split(data)
    local style, rest = {}, {}
    for k, v in pairs(data) do
        if type(k) == "string" and isStyle(k) then style[k] = v else rest[k] = v end
    end
    return style, rest
end

local function isSynced(path)
    for _, dir in ipairs(SYNCED_DIRS) do
        if path and path:sub(1, #dir + 1) == dir .. "/" then return true end
    end
    return false
end

-- Shared styling as last read, by settings table (needed when a book is renamed here).
local shared_style = setmetatable({}, { __mode = "k" })

local orig_open = DocSettings.open
function DocSettings:open(doc_path)
    local new = orig_open(self, doc_path)
    if isSynced(doc_path) then
        local style, data = split(new.data)
        local md5 = data.partial_md5_checksum
        for k, v in pairs(md5 and store.data[md5] or {}) do
            data[k] = type(v) == "table" and util.tableDeepCopy(v) or v
        end
        new.data = data
        shared_style[data] = style
    end
    return new
end

local orig_flush = DocSettings.flush
function DocSettings:flush(data, no_custom_metadata)
    data = data or self.data
    if not isSynced(data.doc_path) then
        return orig_flush(self, data, no_custom_metadata)
    end
    local style, out = split(data)
    local md5 = data.partial_md5_checksum
    if md5 then
        store.data[md5] = next(style) and util.tableDeepCopy(style) or nil
        store:flush()
    end
    -- Prefer what is on disk now: another device may have restyled the book since we opened it.
    local shared = shared_style[data] or {}
    local current = loadfile(self.doc_sidecar_dir .. "/" .. self.sidecar_filename, "t", {})
    local ok, stored = pcall(current or error)
    if ok and type(stored) == "table" then
        shared = split(stored)
    end
    for k, v in pairs(shared) do out[k] = v end
    return orig_flush(self, out, no_custom_metadata)
end
