-- Completion maths. No UI in here, so the tests can run it under plain Lua against a fake `G`.
--
-- Everything is counted the way the game counts it (set_profile_progress and
-- set_discover_tallies in the game's misc_functions.lua), and stake wins are read through the
-- game's own get_joker_win_sticker / get_deck_win_stake, so the numbers always agree with the
-- progress box on the game's Stats screen, with or without other mods adding content.

local Progress = {}

-- Collection sets in display order. Consumable types added by other mods slot in after Spectral.
local SET_ORDER = { Joker = 1, Tarot = 2, Planet = 3, Spectral = 4, Voucher = 101, Booster = 102, Edition = 103, Back = 104, Blind = 105, Tag = 106 }
local OTHER_CONSUMABLE_ORDER = 50

local function profile()
    return G.PROFILES[G.SETTINGS.profile]
end

local function hidden_from_collection(prototype)
    return SMODS and SMODS.hide_from_collection and SMODS.hide_from_collection(prototype) or false
end

local function by_order(a, b)
    local ao, bo = a.sort_order, b.sort_order
    if ao ~= bo then return ao < bo end
    return a.key < b.key
end

local function count_done(items)
    local done = 0
    for _, item in ipairs(items) do
        if item.done then done = done + 1 end
    end
    return done
end

--- The number of stakes; a deck or joker is finished when its highest win reaches this.
function Progress.max_stake()
    return #G.P_CENTER_POOLS.Stake
end

--- The set a center is counted under in the collection, or nil if the collection ignores it.
local function collection_set(center)
    if not center.set then return nil end
    if center.set == 'Joker' or center.consumeable or center.set == 'Edition' or center.set == 'Voucher'
        or center.set == 'Back' or center.set == 'Booster' then
        return center.set
    end
    return nil
end

--- Every joker that can earn a stake sticker, in collection order.
-- Each entry: { key, center, discovered, unlocked, stake, done }.
function Progress.jokers()
    local max, items = Progress.max_stake(), {}
    for key, center in pairs(G.P_CENTERS) do
        if center.set == 'Joker' and not center.omit and not hidden_from_collection(center) then
            local stake = get_joker_win_sticker(center, true) or 0
            items[#items + 1] = {
                key = key, center = center, sort_order = center.order or 0,
                discovered = center.discovered and true or false,
                unlocked = center.unlocked ~= false,
                stake = stake, done = stake >= max,
            }
        end
    end
    table.sort(items, by_order)
    return items
end

--- Every deck, in collection order. Each entry: { key, center, discovered, unlocked, stake, done }.
function Progress.decks()
    local max, items = Progress.max_stake(), {}
    for key, center in pairs(G.P_CENTERS) do
        if center.set == 'Back' and not center.omit then
            local stake = get_deck_win_stake(key) or 0
            items[#items + 1] = {
                key = key, center = center, sort_order = center.order or 0,
                discovered = center.discovered and true or false,
                unlocked = center.unlocked ~= false,
                stake = stake, done = stake >= max,
            }
        end
    end
    table.sort(items, by_order)
    return items
end

--- Every challenge, in the game's order. Each entry: { key, challenge, index, unlocked, done }.
function Progress.challenges()
    local completed = (profile().challenge_progress or {}).completed or {}
    local items = {}
    -- The game tallies with pairs(), so entries outside the array part are counted too.
    local seen = {}
    for index, challenge in ipairs(G.CHALLENGES) do
        seen[challenge] = true
        items[#items + 1] = { challenge = challenge, index = index }
    end
    for _, challenge in pairs(G.CHALLENGES) do
        if not seen[challenge] then items[#items + 1] = { challenge = challenge, index = #items + 1 } end
    end
    for _, item in ipairs(items) do
        local challenge = item.challenge
        item.key = challenge.id
        item.done = completed[challenge.id] and true or false
        if SMODS and SMODS.challenge_is_unlocked then
            item.unlocked = SMODS.challenge_is_unlocked(challenge, item.index) and true or false
        else
            item.unlocked = profile().all_unlocked or (profile().challenges_unlocked or 0) >= item.index
        end
    end
    return items
end

--- The collection, split into its sets. Returns a list of { key, items, tally, of } in display
-- order; each item is { key, prototype, set, discovered, unlocked, done } where `done` means
-- discovered. `prototype` is the center, blind or tag table from the game.
function Progress.collection()
    local sets, list = {}, {}
    local function add(set, key, prototype, sort_order)
        local entry = sets[set]
        if not entry then
            entry = { key = set, items = {}, sort_order = SET_ORDER[set] or OTHER_CONSUMABLE_ORDER }
            sets[set] = entry
            list[#list + 1] = entry
        end
        local discovered = prototype.discovered and true or false
        entry.items[#entry.items + 1] = {
            key = key, prototype = prototype, set = set, sort_order = sort_order,
            discovered = discovered, unlocked = prototype.unlocked ~= false, done = discovered,
        }
    end

    for key, center in pairs(G.P_CENTERS) do
        local set = collection_set(center)
        if set and not center.omit and not hidden_from_collection(center) then
            add(set, key, center, center.order or 0)
        end
    end
    for key, blind in pairs(G.P_BLINDS) do
        if not hidden_from_collection(blind) then
            -- Showdown blinds go last, as on the game's own blind screen.
            add('Blind', key, blind, (blind.order or 0) + ((blind.boss and blind.boss.showdown) and 1000 or 0))
        end
    end
    for key, tag in pairs(G.P_TAGS) do
        if not hidden_from_collection(tag) then add('Tag', key, tag, tag.order or 0) end
    end

    table.sort(list, by_order)
    for _, entry in ipairs(list) do
        table.sort(entry.items, by_order)
        entry.tally, entry.of = count_done(entry.items), #entry.items
    end
    return list
end

local function ratio(tally)
    return tally.of > 0 and tally.tally / tally.of or 0
end

--- A ratio as the whole-number percentage the game shows: math.floor(0.01 + 100 * ratio).
function Progress.percent(value)
    return math.floor(0.01 + 100 * value)
end

--- The four tallies behind the game's percentage, the overall figure, and the four milestones.
function Progress.summary()
    local max = Progress.max_stake()
    local jokers, decks, challenges, collection = Progress.jokers(), Progress.decks(), Progress.challenges(), Progress.collection()

    local discovered = { tally = 0, of = 0 }
    for _, set in ipairs(collection) do
        discovered.tally, discovered.of = discovered.tally + set.tally, discovered.of + set.of
    end
    local function stakes(items)
        local tally = 0
        for _, item in ipairs(items) do tally = tally + item.stake end
        return { tally = tally, of = #items * max }
    end

    local summary = {
        discovered = discovered,
        deck_stakes = stakes(decks),
        joker_stickers = stakes(jokers),
        challenges = { tally = count_done(challenges), of = #challenges },
    }
    summary.overall = (ratio(summary.discovered) + ratio(summary.deck_stakes) + ratio(summary.joker_stickers) + ratio(summary.challenges)) / 4
    summary.percent = Progress.percent(summary.overall)

    -- Milestones count whole items: a deck only counts once it has a win on the highest stake.
    summary.milestones = {
        { key = 'collection', done = discovered.tally, total = discovered.of },
        { key = 'decks', done = count_done(decks), total = #decks },
        { key = 'jokers', done = count_done(jokers), total = #jokers },
        { key = 'challenges', done = summary.challenges.tally, total = summary.challenges.of },
    }
    for _, milestone in ipairs(summary.milestones) do
        milestone.complete = milestone.total > 0 and milestone.done >= milestone.total
    end
    return summary
end

--- Keeps the items matching `mode`: 'todo' (not done), 'done', or anything else for all of them.
function Progress.filter(items, mode)
    if mode ~= 'todo' and mode ~= 'done' then return items end
    local kept = {}
    for _, item in ipairs(items) do
        if item.done == (mode == 'done') then kept[#kept + 1] = item end
    end
    return kept
end

--- What winning the current run would add. Returns nil outside a run. Otherwise:
-- { stake, counts, deck = { key, center, best, gain }?, jokers = { { key, center, best, gain } ... },
--   jokers_gaining, challenge = { key, done }? }
-- `counts` is false when the game will not record deck and joker wins for this run (seeded or
-- challenge runs); the gains are then all zero.
function Progress.run_status()
    if not (G.STAGE and G.STAGES and G.STAGE == G.STAGES.RUN and G.GAME and G.jokers) then return nil end

    local stake = G.GAME.stake or 1
    local seeded_unlocks = SMODS and SMODS.config and SMODS.config.seeded_unlocks
    local counts = ((not G.GAME.seeded and not G.GAME.challenge) or seeded_unlocks) and true or false
    local status = { stake = stake, counts = counts, jokers = {}, jokers_gaining = 0 }

    -- With the game's own stakes a win at stake N covers every stake below it, so the gain is
    -- the distance above the best win so far. Branching stakes from other mods can differ.
    local function gain(best)
        return counts and math.max(0, stake - best) or 0
    end

    local back = G.GAME.selected_back and G.GAME.selected_back.effect and G.GAME.selected_back.effect.center
    if back and back.key then
        local best = get_deck_win_stake(back.key) or 0
        status.deck = { key = back.key, center = back, best = best, gain = gain(best) }
    end

    local seen = {}
    for _, card in ipairs(G.jokers.cards or {}) do
        local center = card.config and card.config.center
        local key = card.config and card.config.center_key
        if key and center and card.ability and card.ability.set == 'Joker' and not seen[key] then
            seen[key] = true
            local best = get_joker_win_sticker(center, true) or 0
            local entry = { key = key, center = center, best = best, gain = gain(best) }
            status.jokers[#status.jokers + 1] = entry
            if entry.gain > 0 then status.jokers_gaining = status.jokers_gaining + 1 end
        end
    end

    if G.GAME.challenge then
        local completed = (profile().challenge_progress or {}).completed or {}
        status.challenge = { key = G.GAME.challenge, done = completed[G.GAME.challenge] and true or false }
    end
    return status
end

return Progress
