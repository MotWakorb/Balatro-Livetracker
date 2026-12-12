-- Tests for src/progress.lua. Run from the repository root with any Lua 5.1+ or LuaJIT:
--
--   lua tests/progress_test.lua
--
-- The game is not needed: a small fake of the globals the module reads is built here.

local failures, ran = 0, 0

local function check(name, actual, expected)
    ran = ran + 1
    if actual ~= expected then
        failures = failures + 1
        print(('FAIL  %s: expected %s, got %s'):format(name, tostring(expected), tostring(actual)))
    end
end

local function keys(items)
    local out = {}
    for i, item in ipairs(items) do out[i] = item.key end
    return table.concat(out, ',')
end

--- Builds a fresh fake game. Two jokers, two decks, one of everything else, three stakes.
local function fake_game()
    local wins = { joker = { j_a = 3, j_b = 1 }, deck = { b_red = 3 } }

    G = {
        SETTINGS = { profile = 1 },
        PROFILES = { { challenge_progress = { completed = { c_one = true } }, challenges_unlocked = 1 } },
        P_CENTER_POOLS = { Stake = { {}, {}, {} } },
        P_CENTERS = {
            j_a = { key = 'j_a', set = 'Joker', order = 1, discovered = true, unlocked = true },
            j_b = { key = 'j_b', set = 'Joker', order = 2, discovered = false, unlocked = false },
            j_hidden = { key = 'j_hidden', set = 'Joker', order = 3, discovered = false, no_collection = true },
            c_fool = { key = 'c_fool', set = 'Tarot', consumeable = true, order = 1, discovered = true },
            c_pluto = { key = 'c_pluto', set = 'Planet', consumeable = true, order = 1, discovered = false },
            c_modded = { key = 'c_modded', set = 'Zodiac', consumeable = true, order = 1, discovered = true },
            v_one = { key = 'v_one', set = 'Voucher', order = 1, discovered = true },
            p_one = { key = 'p_one', set = 'Booster', order = 1, discovered = true },
            e_foil = { key = 'e_foil', set = 'Edition', order = 2, discovered = false },
            b_red = { key = 'b_red', set = 'Back', order = 1, discovered = true, unlocked = true },
            b_blue = { key = 'b_blue', set = 'Back', order = 2, discovered = true, unlocked = false },
            b_omitted = { key = 'b_omitted', set = 'Back', order = 3, omit = true },
            m_glass = { key = 'm_glass', set = 'Enhanced', order = 1, discovered = true },
            c_base = { key = 'c_base', set = 'Default', order = 1 },
        },
        P_BLINDS = {
            bl_final = { key = 'bl_final', order = 1, discovered = false, boss = { showdown = true } },
            bl_hook = { key = 'bl_hook', order = 2, discovered = true, boss = {} },
        },
        P_TAGS = { tag_one = { key = 'tag_one', order = 1, discovered = true } },
        CHALLENGES = { { id = 'c_one' }, { id = 'c_two' } },
        STAGES = { MAIN_MENU = 1, RUN = 2 },
        STAGE = 1,
    }
    SMODS = {
        config = {},
        hide_from_collection = function(prototype) return prototype.no_collection end,
    }
    get_joker_win_sticker = function(center, index)
        assert(index, 'the tracker must ask for the stake index, not the sticker name')
        return wins.joker[center.key] or 0
    end
    get_deck_win_stake = function(key) return wins.deck[key] or 0 end
    return wins
end

local Progress = dofile('src/progress.lua')

-- Jokers ------------------------------------------------------------------------------------
fake_game()
local jokers = Progress.jokers()
check('jokers: hidden joker is left out, order kept', keys(jokers), 'j_a,j_b')
check('jokers: top stake means done', jokers[1].done, true)
check('jokers: lower stake is not done', jokers[2].done, false)
check('jokers: stake carried through', jokers[2].stake, 1)
check('jokers: locked flag', jokers[2].unlocked, false)

-- Decks -------------------------------------------------------------------------------------
local decks = Progress.decks()
check('decks: omitted deck is left out', keys(decks), 'b_red,b_blue')
check('decks: done', decks[1].done, true)
check('decks: never won', decks[2].stake, 0)

-- Challenges --------------------------------------------------------------------------------
local challenges = Progress.challenges()
check('challenges: count', #challenges, 2)
check('challenges: completed', challenges[1].done, true)
check('challenges: not completed', challenges[2].done, false)
check('challenges: unlocked by vanilla rule', challenges[1].unlocked, true)
check('challenges: locked by vanilla rule', challenges[2].unlocked, false)

-- Collection --------------------------------------------------------------------------------
local collection = Progress.collection()
check('collection: set order, modded consumables after Spectral', keys(collection),
    'Joker,Tarot,Planet,Zodiac,Voucher,Booster,Edition,Back,Blind,Tag')
check('collection: enhancements and base cards are not collected', collection[1].of, 2)
check('collection: joker tally', collection[1].tally, 1)
local blinds = collection[9]
check('collection: showdown blind sorts last', keys(blinds.items), 'bl_hook,bl_final')
check('collection: filter todo', keys(Progress.filter(blinds.items, 'todo')), 'bl_final')
check('collection: filter done', keys(Progress.filter(blinds.items, 'done')), 'bl_hook')
check('collection: filter all', #Progress.filter(blinds.items, 'all'), 2)

-- Summary -----------------------------------------------------------------------------------
local summary = Progress.summary()
check('summary: discovered tally', summary.discovered.tally, 9)
check('summary: discovered of', summary.discovered.of, 13)
check('summary: deck stake tally', summary.deck_stakes.tally, 3)
check('summary: deck stake of', summary.deck_stakes.of, 6)
check('summary: joker sticker tally', summary.joker_stickers.tally, 4)
check('summary: joker sticker of', summary.joker_stickers.of, 6)
check('summary: challenges', summary.challenges.tally .. '/' .. summary.challenges.of, '1/2')
-- (9/13 + 3/6 + 4/6 + 1/2) / 4 = 0.5897...
check('summary: percent rounds down like the game', summary.percent, 58)
check('summary: deck milestone counts whole decks', summary.milestones[2].done .. '/' .. summary.milestones[2].total, '1/2')
check('summary: joker milestone counts whole jokers', summary.milestones[3].done .. '/' .. summary.milestones[3].total, '1/2')
check('summary: milestone incomplete', summary.milestones[1].complete, false)

check('percent: exact hundred', Progress.percent(1), 100)
check('percent: just under', Progress.percent(0.9998), 99)
check('percent: float error does not lose a point', Progress.percent(0.29), 29)

-- Run status --------------------------------------------------------------------------------
check('run: nil outside a run', Progress.run_status(), nil)

local function start_run(game)
    G.STAGE = G.STAGES.RUN
    G.GAME = game
    G.jokers = { cards = {
        { config = { center = G.P_CENTERS.j_a, center_key = 'j_a' }, ability = { set = 'Joker' } },
        { config = { center = G.P_CENTERS.j_b, center_key = 'j_b' }, ability = { set = 'Joker' } },
        { config = { center = G.P_CENTERS.j_b, center_key = 'j_b' }, ability = { set = 'Joker' } },
        { config = { center = G.P_CENTERS.c_fool, center_key = 'c_fool' }, ability = { set = 'Tarot' } },
    } }
end

start_run({ stake = 3, selected_back = { effect = { center = G.P_CENTERS.b_blue } } })
local run = Progress.run_status()
check('run: counts', run.counts, true)
check('run: deck gain is stakes above the best win', run.deck.gain, 3)
check('run: duplicate jokers listed once, non-jokers ignored', keys(run.jokers), 'j_a,j_b')
check('run: finished joker gains nothing', run.jokers[1].gain, 0)
check('run: joker gain', run.jokers[2].gain, 2)
check('run: jokers gaining', run.jokers_gaining, 1)
check('run: no challenge', run.challenge, nil)

start_run({ stake = 1, selected_back = { effect = { center = G.P_CENTERS.b_red } } })
run = Progress.run_status()
check('run: lower stake than best gains nothing', run.deck.gain, 0)
check('run: joker already at this stake gains nothing', run.jokers[2].gain, 0)

start_run({ stake = 3, seeded = true, selected_back = { effect = { center = G.P_CENTERS.b_blue } } })
run = Progress.run_status()
check('run: seeded run does not count', run.counts, false)
check('run: seeded run gains nothing', run.deck.gain + run.jokers[2].gain, 0)
SMODS.config.seeded_unlocks = true
check('run: seeded run counts when Steamodded allows it', Progress.run_status().counts, true)
SMODS.config.seeded_unlocks = nil

start_run({ stake = 1, challenge = 'c_two', selected_back = { effect = { center = G.P_CENTERS.b_red } } })
run = Progress.run_status()
check('run: challenge run does not count for stickers', run.counts, false)
check('run: challenge not yet done', run.challenge.done, false)
start_run({ stake = 1, challenge = 'c_one' })
run = Progress.run_status()
check('run: challenge already done', run.challenge.done, true)
check('run: no deck is tolerated', run.deck, nil)

print(('%d checks, %d failed'):format(ran, failures))
os.exit(failures == 0 and 0 or 1)
