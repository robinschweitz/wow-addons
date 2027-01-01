-- RaidLedger wishlists: the lists RaidWishlist shares with "W" messages
-- (MSG-RL-4). Kept for this session only; the ledger asks again after a
-- login or /reload. The core (RaidLedger.lua) sends the request ("WQ") and
-- passes each "W" message to wishlists.apply; the loot and award tabs read
-- them through ns.core.
local _, ns = ...
local wishlists = {}
ns.wishlists = wishlists

local lists = {}    -- lower(name) -> { name, at, items = { [itemID] = { spec, enhanced, rank } } }

local function lower(value)
    return string.lower(value or "")
end

-- apply reads "W;<exported at>;<part>;<parts>;<itemID>:<m|o>:<0|1>:<rank>,...".
-- Part 1 starts a fresh copy of the sender's list.
function wishlists.apply(f, sender)
    local at, part, parts = tonumber(f[2]) or 0, tonumber(f[3]), tonumber(f[4])
    if not part or not parts or part < 1 or part > parts or parts > 20 then return false end
    local key = lower(sender)
    local list = lists[key]
    if part == 1 or not list or list.at ~= at then
        list = { name = sender, at = at, items = {} }
        lists[key] = list
    end
    for itemID, spec, enhanced, rank in string.gmatch(f[5] or "", "(%d+):([mo]):([01]):(%d+)") do
        list.items[tonumber(itemID)] = { spec = spec == "o" and "os" or "ms", enhanced = enhanced == "1", rank = tonumber(rank) }
    end
    return true
end

-- wishersOf lists who wished for an item: main spec first, then by rank.
function wishlists.wishersOf(itemID)
    local list = {}
    if not itemID then return list end
    for _, wishlist in pairs(lists) do
        local wish = wishlist.items[itemID]
        if wish then
            table.insert(list, { name = wishlist.name, spec = wish.spec, enhanced = wish.enhanced, rank = wish.rank })
        end
    end
    table.sort(list, function(a, b)
        if a.spec ~= b.spec then return a.spec == "ms" end
        if a.rank ~= b.rank then return a.rank < b.rank end
        return a.name < b.name
    end)
    return list
end

function wishlists.wishOf(name, itemID)
    local wishlist = lists[lower(name or "")]
    return wishlist and itemID and wishlist.items[itemID]
end

function wishlists.known()
    return next(lists) ~= nil
end
