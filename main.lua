-- Balatro LiveTracker: completion tracking inside the game. Loaded by Steamodded.
--
--   src/progress.lua  the counting, with no UI (tested under plain Lua in tests/)
--   src/ui.lua        the tracker screens and the Options menu button
--   src/marks.lua     the deck's best-stake sticker on the deck pile during a run
--   src/hud.lua       the panel shown during a run

LiveTracker = {
    mod = SMODS.current_mod,
    config = SMODS.current_mod.config,
}

function LiveTracker.save_config()
    SMODS.save_mod_config(LiveTracker.mod)
end

local function load(path)
    local chunk, err = SMODS.load_file(path)
    if not chunk then error('LiveTracker could not load ' .. path .. ': ' .. tostring(err)) end
    return chunk()
end

LiveTracker.Progress = load('src/progress.lua')
load('src/ui.lua')
load('src/marks.lua')
load('src/hud.lua')

-- F4 opens and closes the tracker.
SMODS.Keybind {
    key = 'toggle_tracker',
    key_pressed = 'f4',
    action = function()
        LiveTracker.UI.toggle()
    end,
}

-- The Config tab on the mod's page in the Mods menu.
SMODS.current_mod.config_tab = function()
    return { n = G.UIT.ROOT, config = { align = 'cm', padding = 0.2, r = 0.1, colour = G.C.BLACK, minw = 8, minh = 4 }, nodes = {
        create_toggle {
            label = localize('blt_show_hud'), ref_table = LiveTracker.config, ref_value = 'show_hud',
            callback = LiveTracker.save_config, w = 5,
        },
        create_toggle {
            label = localize('blt_show_deck_sticker'), ref_table = LiveTracker.config, ref_value = 'show_deck_sticker',
            callback = LiveTracker.save_config, w = 5,
        },
        create_toggle {
            label = localize('blt_reveal_undiscovered'), ref_table = LiveTracker.config, ref_value = 'reveal_undiscovered',
            callback = LiveTracker.save_config, w = 5,
        },
        UIBox_button { label = { localize('blt_open_tracker') }, button = 'blt_open_hub', minw = 5, colour = G.C.BLUE },
    } }
end
