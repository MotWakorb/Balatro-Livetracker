-- The deck's best-stake sticker on the top card of the deck pile during a run, as the
-- Collection shows it. The game itself only shows stickers on jokers.

local Marks = {}
LiveTracker.Marks = Marks

local function clear_sticker()
    local card = Marks.sticker_card
    if card then
        -- Only take back what was put there: the card may since have been given a sticker of its own.
        if card.sticker == Marks.sticker then card.sticker = nil end
        Marks.sticker_card = nil
    end
end

--- Takes the sticker off again.
function Marks.clear()
    clear_sticker()
    Marks.sticker = nil
end

--- Works out which sticker the deck pile should carry. `status` is Progress.run_status(), or nil
-- outside a run. Called a couple of times a second.
function Marks.refresh(status)
    if not (status and status.deck) or LiveTracker.config.show_deck_sticker == false then return Marks.clear() end
    Marks.sticker = get_deck_win_sticker(status.deck.center)
end

--- Keeps the sticker on whichever card is on top of the pile. Called every frame, so a card
-- that is dealt loses the sticker at once.
function Marks.follow_deck_top()
    local top = Marks.sticker and G.deck and G.deck.cards and G.deck.cards[1] or nil
    if top ~= Marks.sticker_card then
        clear_sticker()
        if top and not top.sticker then
            top.sticker = Marks.sticker
            Marks.sticker_card = top
        end
    elseif top and top.sticker ~= Marks.sticker then
        top.sticker = Marks.sticker -- the deck's best stake changed (a run was won)
    end
end

return Marks
