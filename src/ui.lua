-- The tracker screens: a hub with the game's progress box and one button per milestone, and a
-- view behind each button listing what is done and what is not.
--
-- Everything is drawn with the game's own pieces (cards, tag and blind sprites, tooltips,
-- buttons), so undiscovered and locked items look and behave exactly as they do in the
-- Collection, and items added by other mods show up without any extra work.

local Progress = LiveTracker.Progress
local UI = {}
LiveTracker.UI = UI

-- What the tracker is showing. Kept between openings so it comes back where it was left.
UI.state = { view = 'hub', filter = 'todo', set = 'Joker' }

local FILTERS = { 'todo', 'done', 'all' }
local LIST_COLUMN_LENGTH, LIST_MAX_COLUMNS = 10, 3
local SPRITES_PER_ROW = 8
local DIM = G.C.JOKER_GREY -- secondary text

local function loc(key)
    return localize('blt_' .. key)
end

local function reveal()
    return LiveTracker.config.reveal_undiscovered and true or false
end

local function text(str, scale, colour)
    return { n = G.UIT.T, config = { text = str, scale = scale or 0.4, colour = colour or G.C.UI.TEXT_LIGHT, shadow = true } }
end

local function row(nodes, config)
    config = config or {}
    config.align = config.align or 'cm'
    return { n = G.UIT.R, config = config, nodes = nodes }
end

local function column(nodes, config)
    config = config or {}
    config.align = config.align or 'cm'
    return { n = G.UIT.C, config = config, nodes = nodes }
end

--------------------------------------------------------------------------------------------
-- Names
--------------------------------------------------------------------------------------------

local SET_LABELS = {
    Joker = 'b_jokers', Tarot = 'b_tarot_cards', Planet = 'b_planet_cards', Spectral = 'b_spectral_cards',
    Voucher = 'b_vouchers', Booster = 'b_booster_packs', Edition = 'b_editions', Back = 'b_decks',
    Blind = 'b_blinds', Tag = 'b_tags',
}

local function set_label(set)
    -- Consumable types from other mods follow the game's own naming, e.g. b_zodiac_cards.
    local label = localize(SET_LABELS[set] or ('b_' .. set:lower() .. '_cards'))
    return label ~= 'ERROR' and label or set
end

local function deck_name(key)
    return localize { type = 'name_text', set = 'Back', key = key }
end

local function stake_name(level)
    local stake = G.P_CENTER_POOLS.Stake[level]
    return stake and localize { type = 'name_text', set = 'Stake', key = stake.key } or tostring(level)
end

--------------------------------------------------------------------------------------------
-- Shared pieces
--------------------------------------------------------------------------------------------

local function title_row(title, tally, of)
    return row({
        text(title, 0.55),
        tally and text(('   %d / %d'):format(tally, of), 0.4, DIM) or nil,
    }, { padding = 0.05 })
end

local function filter_row()
    local buttons = {}
    for _, filter in ipairs(FILTERS) do
        buttons[#buttons + 1] = UIBox_button {
            col = true, button = 'blt_open', ref_table = { filter = filter }, label = { loc('filter_' .. filter) },
            minw = 2.4, minh = 0.6, scale = 0.4,
            colour = UI.state.filter == filter and G.C.RED or G.C.UI.BACKGROUND_INACTIVE,
        }
    end
    return row(buttons, { padding = 0.08 })
end

local function empty_row(items_exist)
    local key = (UI.state.filter == 'todo' and items_exist) and 'all_done' or 'nothing_here'
    return row({ text(loc(key), 0.6, UI.state.filter == 'todo' and G.C.GREEN or DIM) },
        { minh = 3, minw = 8, padding = 0.2 })
end

--- A dark rounded panel, as behind the cards in the game's Collection.
local function panel(nodes)
    return row(nodes, { r = 0.1, colour = G.C.BLACK, emboss = 0.05, padding = 0.1 })
end

--------------------------------------------------------------------------------------------
-- Card grid: pages of real cards, following Steamodded's SMODS.card_collection_UIBox.
--------------------------------------------------------------------------------------------

local GRID_LAYOUT = {
    Booster = { rows = { 4, 4 }, card_scale = 1.27, w_mod = 1.25, h_mod = 1.3 },
    default = { rows = { 5, 5 }, card_scale = 1, w_mod = 1, h_mod = 0.95 },
}

--- Returns the nodes showing `items` (entries from Progress with a `center` or `prototype`).
local function card_grid(items, layout, modify_card)
    local rows, row_totals, per_page, area_nodes = {}, {}, 0, {}
    G.your_collection = {}
    for j, size in ipairs(layout.rows) do
        if per_page >= #items then break end -- no empty rows under a short list
        rows[j], row_totals[j] = size, per_page
        per_page = per_page + size
        G.your_collection[j] = CardArea(
            G.ROOM.T.x + 0.2 * G.ROOM.T.w / 2, G.ROOM.T.h,
            (layout.w_mod * size + 0.25) * G.CARD_W, layout.h_mod * G.CARD_H,
            { card_limit = size, type = 'title', highlight_limit = 0, collection = true })
        area_nodes[#area_nodes + 1] = row({ { n = G.UIT.O, config = { object = G.your_collection[j] } } },
            { padding = 0.07, no_fill = true })
    end

    local pages = math.ceil(#items / per_page)
    local show_hidden = reveal()

    G.FUNCS.blt_cards_page = function(e)
        if not e or not e.cycle_config then return end
        for j = 1, #G.your_collection do
            local area = G.your_collection[j]
            for i = #area.cards, 1, -1 do
                local card = area:remove_card(area.cards[i])
                card:remove()
            end
        end
        local first = per_page * (e.cycle_config.current_option - 1)
        for j = 1, #rows do
            local area = G.your_collection[j]
            for i = 1, rows[j] do
                local item = items[first + row_totals[j] + i]
                if not item then break end
                local center = item.center or item.prototype
                local card = Card(area.T.x + area.T.w / 2, area.T.y, G.CARD_W * layout.card_scale, G.CARD_H * layout.card_scale,
                    G.P_CARDS.empty, center,
                    { bypass_discovery_center = show_hidden, bypass_discovery_ui = show_hidden })
                if modify_card then modify_card(card, center) end
                area:emplace(card)
            end
        end
        INIT_COLLECTION_CARD_ALERTS()
    end
    G.FUNCS.blt_cards_page { cycle_config = { current_option = 1 } }

    local nodes = { panel(area_nodes) }
    if pages > 1 then
        local options = {}
        for i = 1, pages do options[i] = localize('k_page') .. ' ' .. i .. '/' .. pages end
        nodes[#nodes + 1] = row({ create_option_cycle {
            options = options, w = 4.5, cycle_shoulders = true, opt_callback = 'blt_cards_page', current_option = 1,
            colour = G.C.RED, no_pips = true, focus_args = { snap_to = true, nav = 'wide' },
        } })
    end
    return nodes
end

local function joker_sticker(card, center)
    card.sticker = get_joker_win_sticker(center)
end

local function show_edition(card, center)
    if center.discovered or reveal() then card:set_edition(center.key, true, true) end
end

--------------------------------------------------------------------------------------------
-- Sprite grids for blinds and tags, as on the game's own Blinds and Tags screens.
--------------------------------------------------------------------------------------------

local function sprite_rows(cells)
    local rows = {}
    for i, cell in ipairs(cells) do
        local r = math.ceil(i / SPRITES_PER_ROW)
        rows[r] = rows[r] or row({})
        table.insert(rows[r].nodes, column({ cell }, { padding = 0.1 }))
    end
    return { panel(rows) }
end

local function blind_grid(items)
    local cells = {}
    for _, item in ipairs(items) do
        local blind = item.prototype
        local shown = item.discovered or reveal()
        local sprite = SMODS.create_sprite(0, 0, 1.2, 1.2, shown and blind.atlas or 'blind_chips', shown and blind.pos or G.b_undiscovered.pos)
        sprite:define_draw_steps({ { shader = 'dissolve', shadow_height = 0.05 }, { shader = 'dissolve' } })
        sprite.float = true
        sprite.states.hover.can = true
        sprite.states.drag.can = false
        sprite.states.collide.can = true
        sprite.config = { blind = blind, force_focus = true }
        sprite.hover = function()
            if G.CONTROLLER.dragging.target and not G.CONTROLLER.using_touch then return end
            if sprite.hovering or not sprite.states.visible then return end
            sprite.hovering = true
            sprite.hover_tilt = 3
            sprite:juice_up(0.05, 0.02)
            play_sound('chips1', math.random() * 0.1 + 0.55, 0.12)
            sprite.config.h_popup = create_UIBox_blind_popup(blind, shown)
            sprite.config.h_popup_config = { align = 'cl', offset = { x = -0.1, y = 0 }, parent = sprite }
            Node.hover(sprite)
        end
        sprite.stop_hover = function()
            sprite.hovering = false
            Node.stop_hover(sprite)
            sprite.hover_tilt = 0
        end
        cells[#cells + 1] = { n = G.UIT.O, config = { object = sprite, focus_with_object = true } }
    end
    return sprite_rows(cells)
end

local function tag_grid(items)
    local cells = {}
    for _, item in ipairs(items) do
        local tag = Tag(item.key, true)
        if not (item.discovered or reveal()) then tag.hide_ability = true end
        cells[#cells + 1] = (tag:generate_UI())
    end
    return sprite_rows(cells)
end

--------------------------------------------------------------------------------------------
-- Text lists for decks and challenges.
--------------------------------------------------------------------------------------------

--- Lays `rows` out in columns of LIST_COLUMN_LENGTH; anything past the last column is summed up.
local function list_columns(rows)
    local columns, shown = {}, math.min(#rows, LIST_COLUMN_LENGTH * LIST_MAX_COLUMNS)
    for i = 1, shown do
        local c = math.ceil(i / LIST_COLUMN_LENGTH)
        columns[c] = columns[c] or column({}, { align = 'tm', padding = 0.05 })
        table.insert(columns[c].nodes, rows[i])
    end
    local nodes = { panel(columns) }
    if shown < #rows then
        nodes[#nodes + 1] = row({ text(localize { type = 'variable', key = 'blt_and_more', vars = { #rows - shown } }, 0.35, DIM) })
    end
    return nodes
end

local function list_row(cells, done)
    return row(cells, { align = 'cl', padding = 0.07, r = 0.1, minh = 0.5, colour = done and darken(G.C.GREEN, 0.5) or G.C.L_BLACK })
end

local function deck_list(items)
    local max, rows = Progress.max_stake(), {}
    for _, item in ipairs(items) do
        local status
        if item.stake > 0 then
            status = text(stake_name(item.stake), 0.35)
        elseif not item.unlocked then
            status = text(localize('k_locked'), 0.35, DIM)
        else
            status = text(loc('no_win'), 0.35, DIM)
        end
        rows[#rows + 1] = list_row({
            column({ text(deck_name(item.key), 0.4) }, { align = 'cl', minw = 3.2, maxw = 3.2 }),
            column({ status }, { align = 'cl', minw = 2.3, maxw = 2.3 }),
            column({ text(item.stake .. '/' .. max, 0.35, DIM) }, { align = 'cr', minw = 0.8 }),
        }, item.stake >= max)
    end
    return list_columns(rows)
end

local function challenge_list(items)
    local rows = {}
    for _, item in ipairs(items) do
        local shown = item.unlocked or reveal()
        local name = shown and localize(item.key, 'challenge_names') or localize('k_locked')
        rows[#rows + 1] = list_row({
            column({ text(tostring(item.index), 0.35, DIM) }, { align = 'cr', minw = 0.5 }),
            column({ text(name, 0.4, shown and G.C.UI.TEXT_LIGHT or DIM) }, { align = 'cl', minw = 3.6, maxw = 3.6 }),
            column({ text(loc(item.done and 'completed' or 'not_completed'), 0.35, item.done and G.C.GREEN or DIM) },
                { align = 'cl', minw = 2.2, maxw = 2.2 }),
        }, item.done)
    end
    return list_columns(rows)
end

--------------------------------------------------------------------------------------------
-- Views
--------------------------------------------------------------------------------------------

local function view(contents)
    return create_UIBox_generic_options { back_func = 'blt_open_hub', contents = contents, padding = 0.1 }
end

local function append(target, nodes)
    for _, node in ipairs(nodes) do target[#target + 1] = node end
    return target
end

--- The body for a list of items: the right kind of grid or list, or a line saying it is empty.
local function body(all_items, build)
    local items = Progress.filter(all_items, UI.state.filter)
    if #items == 0 then return { empty_row(#all_items > 0) } end
    return build(items)
end

local definitions = {}

function definitions.hub()
    -- Refresh the tallies the game keeps in the profile; its progress box reads them.
    G.focused_profile = G.SETTINGS.profile -- the progress box colours itself by this
    set_discover_tallies()
    set_profile_progress()
    local summary = Progress.summary()

    local buttons = {}
    for _, milestone in ipairs(summary.milestones) do
        buttons[#buttons + 1] = UIBox_button {
            button = 'blt_open', ref_table = { view = milestone.key }, label = { loc('milestone_' .. milestone.key) },
            count = { tally = milestone.done, of = milestone.total }, minw = 5.5, minh = 1.2,
            colour = milestone.complete and G.C.GREEN or G.C.RED,
        }
    end
    buttons[#buttons + 1] = create_toggle {
        label = loc('reveal_undiscovered'), ref_table = LiveTracker.config, ref_value = 'reveal_undiscovered',
        callback = LiveTracker.save_config, label_scale = 0.35,
    }

    -- During a run: what winning it would add, in full (the run panel shows only the totals).
    local left = { create_progress_box() }
    local run = Progress.run_status()
    if run then
        local lines, run_rows = LiveTracker.HUD.lines(run), {}
        for i = 2, #lines do
            run_rows[#run_rows + 1] = row({ text(lines[i][1], 0.35, lines[i][2]) }, { align = 'cl' })
        end
        if #run_rows > 0 then
            table.insert(run_rows, 1, row({ text(loc('this_run'), 0.45) }, { align = 'cl' }))
            left[#left + 1] = row({ column(run_rows, { align = 'cl', padding = 0.03 }) },
                { align = 'cl', r = 0.1, colour = G.C.BLACK, emboss = 0.05, padding = 0.12, minw = 7.5 })
        end
    end

    return create_UIBox_generic_options { contents = {
        column(left, { padding = 0.1 }),
        column(buttons, { padding = 0.1 }),
    } }
end

function definitions.collection()
    local sets = Progress.collection()
    local current, tally, of = nil, 0, 0
    for _, set in ipairs(sets) do
        tally, of = tally + set.tally, of + set.of
        if set.key == UI.state.set then current = set end
    end
    current = current or sets[1]
    UI.state.set = current.key

    local set_rows = {}
    for i, set in ipairs(sets) do
        local r = math.ceil(i / 5)
        set_rows[r] = set_rows[r] or row({}, { padding = 0.04 })
        table.insert(set_rows[r].nodes, UIBox_button {
            col = true, button = 'blt_open', ref_table = { set = set.key },
            label = { ('%s  %d/%d'):format(set_label(set.key), set.tally, set.of) },
            minw = 3.1, minh = 0.5, scale = 0.33,
            colour = set.key == current.key and G.C.RED or (set.tally >= set.of and darken(G.C.GREEN, 0.3) or G.C.UI.BACKGROUND_INACTIVE),
        })
    end

    local build
    if current.key == 'Blind' then
        build = blind_grid
    elseif current.key == 'Tag' then
        build = tag_grid
    elseif current.key == 'Back' then
        build = function(items)
            -- The deck rows show stake wins, which the collection entries do not carry.
            local wanted, decks = {}, {}
            for _, item in ipairs(items) do wanted[item.key] = true end
            for _, deck in ipairs(Progress.decks()) do
                if wanted[deck.key] then decks[#decks + 1] = deck end
            end
            return deck_list(decks)
        end
    else
        local modify = current.key == 'Joker' and joker_sticker or current.key == 'Edition' and show_edition or nil
        build = function(items) return card_grid(items, GRID_LAYOUT[current.key] or GRID_LAYOUT.default, modify) end
    end

    local contents = { title_row(loc('milestone_collection'), tally, of) }
    append(contents, set_rows)
    contents[#contents + 1] = filter_row()
    return view(append(contents, body(current.items, build)))
end

function definitions.jokers()
    local jokers, done = Progress.jokers(), 0
    for _, joker in ipairs(jokers) do
        if joker.done then done = done + 1 end
    end
    local layout = { rows = { 5, 5, 5 }, card_scale = 1, w_mod = 1, h_mod = 0.95 }
    local contents = { title_row(loc('milestone_jokers'), done, #jokers), filter_row() }
    return view(append(contents, body(jokers, function(items) return card_grid(items, layout, joker_sticker) end)))
end

function definitions.decks()
    local decks, done = Progress.decks(), 0
    for _, deck in ipairs(decks) do
        if deck.done then done = done + 1 end
    end
    local contents = { title_row(loc('milestone_decks'), done, #decks), filter_row() }
    return view(append(contents, body(decks, deck_list)))
end

function definitions.challenges()
    local challenges, done = Progress.challenges(), 0
    for _, challenge in ipairs(challenges) do
        if challenge.done then done = done + 1 end
    end
    local contents = { title_row(loc('milestone_challenges'), done, #challenges), filter_row() }
    return view(append(contents, body(challenges, challenge_list)))
end

--------------------------------------------------------------------------------------------
-- Opening and closing
--------------------------------------------------------------------------------------------

--- Shows the tracker, optionally changing what it shows first: { view, filter, set }.
function UI.open(change)
    for key, value in pairs(change or {}) do UI.state[key] = value end
    if not definitions[UI.state.view] then UI.state.view = 'hub' end
    G.SETTINGS.paused = true
    G.FUNCS.overlay_menu { definition = definitions[UI.state.view]() }
    G.OVERLAY_MENU.blt_tracker = true
end

function UI.is_open()
    return G.OVERLAY_MENU and G.OVERLAY_MENU ~= true and G.OVERLAY_MENU.blt_tracker or false
end

--- The hotkey: opens the tracker, or closes it if it is what is on screen. Leaves any other
-- menu alone.
function UI.toggle()
    if UI.is_open() then
        G.FUNCS.exit_overlay_menu()
    elseif not G.OVERLAY_MENU and not (G.CONTROLLER and G.CONTROLLER.text_input_hook)
        and (G.STAGE == G.STAGES.MAIN_MENU or G.STAGE == G.STAGES.RUN) then
        UI.open { view = 'hub' }
    end
end

G.FUNCS.blt_open_hub = function()
    UI.open { view = 'hub' }
end

--- Button callback: the button's ref_table says what to change, e.g. { view = 'jokers' }.
G.FUNCS.blt_open = function(e)
    UI.open(e and e.config and e.config.ref_table)
end

--------------------------------------------------------------------------------------------
-- A button in the game's Options menu, under Stats.
--------------------------------------------------------------------------------------------

local base_create_UIBox_options = create_UIBox_options
function create_UIBox_options(...)
    local definition = base_create_UIBox_options(...)
    -- The menu's buttons sit three levels down in create_UIBox_generic_options. If another mod
    -- or a game update changes that shape, leave the menu as it is; the hotkey still works.
    local ok, container = pcall(function() return definition.nodes[1].nodes[1].nodes[1] end)
    if ok and type(container) == 'table' and type(container.nodes) == 'table' then
        -- The game leaves nil gaps in this list for buttons that do not apply, so it is rebuilt
        -- without them rather than inserted into.
        local last = 0
        for index in pairs(container.nodes) do
            if type(index) == 'number' and index > last then last = index end
        end
        local buttons, placed = {}, false
        local tracker = UIBox_button { label = { loc('title') }, button = 'blt_open_hub', minw = 5 }
        for index = 1, last do
            local node = container.nodes[index]
            if node then
                buttons[#buttons + 1] = node
                local inner = type(node) == 'table' and node.nodes and node.nodes[1]
                if not placed and inner and inner.config and inner.config.button == 'high_scores' then
                    buttons[#buttons + 1] = tracker
                    placed = true
                end
            end
        end
        if not placed then buttons[#buttons + 1] = tracker end
        container.nodes = buttons
    end
    return definition
end

return UI
