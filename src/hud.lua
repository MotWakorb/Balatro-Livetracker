-- The run panel: a few lines below the consumables during a run, showing how far along the
-- next unfinished milestone is, with a bar. What a win would add is
-- listed on the tracker's first screen. It is display only: no background and nothing to click.
--
-- The panel is rebuilt only when what it says changes, checked twice a second.

local Progress = LiveTracker.Progress
local HUD = {}
LiveTracker.HUD = HUD

local CHECK_INTERVAL = 0.5 -- seconds between checks
local MAX_JOKER_LINES = 6
local GOAL_INTERVAL = 2 -- seconds between recounts of the milestone bar

local function loc(key, ...)
    if select('#', ...) > 0 then
        return localize { type = 'variable', key = 'blt_' .. key, vars = { ... } }
    end
    return localize('blt_' .. key)
end

--- What winning this run would add, in full, as { text, colour } pairs (the first is a title). `status` is Progress.run_status().
function HUD.lines(status)
    local good, plain, dim = G.C.GREEN, G.C.UI.TEXT_LIGHT, G.C.JOKER_GREY -- shown on the tracker's first screen
    local lines = { { '', plain } }

    if status.challenge then
        lines[#lines + 1] = status.challenge.done and { loc('hud_challenge_done'), dim } or { loc('hud_challenge_todo'), good }
    end

    if not status.counts then
        if not status.challenge then lines[#lines + 1] = { loc('hud_seeded'), dim } end
        return lines
    end

    if status.deck then
        if status.deck.gain > 0 then
            lines[#lines + 1] = { loc('hud_deck_gain', status.deck.gain), good }
        elseif status.deck.best >= Progress.max_stake() then
            lines[#lines + 1] = { loc('hud_deck_complete'), dim }
        else
            lines[#lines + 1] = { loc('hud_deck_no_gain'), dim }
        end
    end

    if #status.jokers > 0 then
        lines[#lines + 1] = { loc('hud_jokers', status.jokers_gaining, #status.jokers), status.jokers_gaining > 0 and good or dim }
        local listed = 0
        for _, joker in ipairs(status.jokers) do
            if joker.gain > 0 then
                listed = listed + 1
                if listed > MAX_JOKER_LINES then
                    lines[#lines + 1] = { loc('and_more', status.jokers_gaining - MAX_JOKER_LINES), dim }
                    break
                end
                local name = localize { type = 'name_text', set = 'Joker', key = joker.key }
                lines[#lines + 1] = { '  ' .. name .. ' +' .. joker.gain, plain }
            end
        end
    end
    return lines
end

--- The milestone the bar follows: the first one not yet complete, in the order Completionist,
-- Completionist+, Completionist++, then 100% (which by then only lacks challenges). Returns
-- { key, done, total }. Recounted every GOAL_INTERVAL seconds, since it only moves when
-- something is discovered or a run is won.
local function current_goal(now)
    local cache = HUD.goal_cache
    -- The game sets its clock back on the way through the main menu, so a count is also stale
    -- when the clock reads earlier than the moment it was taken.
    if cache and now < cache.expires and now >= cache.expires - GOAL_INTERVAL then return cache.goal end
    local by_key = {}
    for _, milestone in ipairs(Progress.summary().milestones) do by_key[milestone.key] = milestone end
    local goal
    for _, key in ipairs { 'collection', 'decks', 'jokers' } do
        if not goal and not by_key[key].complete then goal = by_key[key] end
    end
    goal = goal or { key = 'full', done = by_key.challenges.done, total = by_key.challenges.total }
    HUD.goal_cache = { goal = goal, expires = now + GOAL_INTERVAL }
    return goal
end

-- Sizes at hud_scale 1, in game units.
local PANEL_WIDTH = 2.6

local function small(str, scale, colour)
    return { n = G.UIT.T, config = { text = str, scale = scale, colour = colour or G.C.UI.TEXT_LIGHT, shadow = true } }
end

--- The panel's two lines of text for a milestone: its name with how far along it is, and how
-- many of its items (jokers, decks...) it still lacks.
function HUD.captions(goal)
    local left = goal.total - goal.done
    if left <= 0 then return loc('hud_goal_all_done'), loc('hud_goal_complete') end
    -- Rounded down, so it only reads 100% when nothing is left.
    local percent = math.floor(100 * goal.done / goal.total)
    return loc('hud_title', loc('hud_goal_' .. goal.key), percent), loc('hud_left_' .. goal.key .. (left == 1 and '_one' or ''), left)
end

--- The panel: plain text and a bar over the table, with no background and nothing to click.
-- The tracker itself is under Options > LiveTracker. `k` is the size multiplier from the config.
local function definition(goal, k)
    local title, caption = HUD.captions(goal)
    local function line(nodes)
        return { n = G.UIT.R, config = { align = 'cl' }, nodes = nodes }
    end
    return { n = G.UIT.ROOT, config = { align = 'cm', colour = G.C.CLEAR }, nodes = {
        { n = G.UIT.C, config = { align = 'cl', padding = 0.03 * k, minw = PANEL_WIDTH * k, colour = G.C.CLEAR }, nodes = {
            line { small(title, 0.36 * k) },
            line { small(caption, 0.27 * k, goal.done < goal.total and G.C.UI.TEXT_LIGHT or G.C.MONEY) },
            line { { n = G.UIT.C, config = {
                align = 'cm', minw = PANEL_WIDTH * k, minh = 0.36 * k, r = 0.08, colour = adjust_alpha(G.C.BLACK, 0.6),
                progress_bar = { max = math.max(goal.total, 1), ref_table = goal, ref_value = 'done', empty_col = adjust_alpha(G.C.BLACK, 0.6), filled_col = adjust_alpha(G.C.BLUE, 0.9) },
            }, nodes = { small(goal.done .. '/' .. goal.total, 0.27 * k) } } },
        } },
    } }
end

function HUD.remove()
    if HUD.box then
        if not HUD.box.REMOVED then HUD.box:remove() end
        HUD.box, HUD.signature = nil, nil
    end
end

local function refresh()
    local status = Progress.run_status()
    LiveTracker.Marks.refresh(status)
    if not (status and LiveTracker.config.show_hud) then return HUD.remove() end

    local goal = current_goal(G.TIMERS and G.TIMERS.REAL or 0)
    local k = math.max(0.5, math.min(2, tonumber(LiveTracker.config.hud_scale) or 1))
    local signature = table.concat({ goal.key, goal.done, goal.total, k }, '\n')
    if HUD.box and not HUD.box.REMOVED and signature == HUD.signature then return end

    HUD.remove()
    HUD.box = UIBox {
        definition = definition(goal, k),
        -- Below the consumables in the top right, pushed out towards the screen edge so it stays
        -- clear of the blind selection and the shop.
        config = G.consumeables and { align = 'bm', offset = { x = (G.consumeables.T.w - PANEL_WIDTH * k) / 2 + 0.6, y = 0.5 }, major = G.consumeables, bond = 'Weak' }
            or { align = 'cri', offset = { x = 0.6, y = 0 }, major = G.ROOM_ATTACH, bond = 'Weak' },
    }
    HUD.signature = signature
end

--- Called every frame; does its work at most once per CHECK_INTERVAL.
function HUD.update()
    if HUD.failed then return end
    if not pcall(LiveTracker.Marks.follow_deck_top) then HUD.failed = true return end
    local now = G.TIMERS and G.TIMERS.REAL or 0
    if HUD.next_check and now < HUD.next_check and now >= HUD.next_check - CHECK_INTERVAL then return end
    HUD.next_check = now + CHECK_INTERVAL

    -- A fault here must not take the game down every frame: report it once and switch the panel
    -- off until the game is restarted.
    local ok, err = pcall(refresh)
    if not ok then
        HUD.failed = true
        pcall(HUD.remove)
        pcall(LiveTracker.Marks.clear)
        sendErrorMessage('Run panel switched off after an error: ' .. tostring(err), 'LiveTracker')
    end
end

local base_update = Game.update
function Game:update(dt)
    base_update(self, dt)
    HUD.update()
end

return HUD
