-- Used by install.sh and uninstall.sh. Runs on KOReader's own LuaJIT, inside KOReader's folder.
-- Usage: luajit settings.lua install|uninstall <settings.reader.lua> <our settings.lua> <state file> [books folder]
local action, settings_file, ours_file, state_file, books_dir = unpack(arg)
require("setupkoenv")
local lfs = require("libs/libkoreader-lfs")
local LuaSettings = require("luasettings")

if lfs.attributes(settings_file, "mode") == "file" and not loadfile(settings_file) then
    io.stderr:write("KOReader's settings file is damaged; nothing was changed: " .. settings_file .. "\n")
    os.exit(1)
end
local settings = LuaSettings:open(settings_file)
local state = LuaSettings:open(state_file)

local function same(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then return a == b end
    for k, v in pairs(a) do if not same(v, b[k]) then return false end end
    for k in pairs(b) do if a[k] == nil then return false end end
    return true
end

local function contains(current, applied)
    for k, v in pairs(applied) do if not current or not same(current[k], v) then return false end end
    return true
end

-- Settings that came from us and still have our value go back to what they were.
local function restore(current, applied, previous)
    for k, v in pairs(applied) do
        if same(current[k], v) then current[k] = previous[k] end
    end
end

if action == "install" then
    -- Only the first install sets the display settings, so updating the add-ons keeps later changes.
    if not state.data.applied then
        local ours = dofile(ours_file)
        local footer, footer_if_new = ours.footer, ours.footer_if_new
        ours.footer, ours.footer_if_new = nil, nil
        local previous = {}
        for k, v in pairs(ours) do
            previous[k], settings.data[k] = settings.data[k], v
        end
        state.data = { applied = ours, previous = previous, footer = footer }
        if not settings.data.footer then state.data.footer_if_new = footer_if_new end
        settings.data.footer = settings.data.footer or footer_if_new
        state.data.previous_footer = {}
        for k, v in pairs(footer) do
            state.data.previous_footer[k], settings.data.footer[k] = settings.data.footer[k], v
        end
        state:flush()
    end
    if books_dir then settings.data.local_book_style_dir = books_dir end
else
    if state.data.applied then
        restore(settings.data, state.data.applied, state.data.previous)
        if state.data.footer_if_new then
            -- There was no footer before. Remove it whole, unless it was changed since: KOReader can't draw half of one.
            if contains(settings.data.footer, state.data.footer) and contains(settings.data.footer, state.data.footer_if_new) then
                settings.data.footer = nil
            end
        elseif settings.data.footer then
            restore(settings.data.footer, state.data.footer, state.data.previous_footer)
        end
    end
    settings.data.local_book_style_dir = nil
end
settings:flush()
