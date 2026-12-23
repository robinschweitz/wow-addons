-- SPDX-License-Identifier: GPL-2.0-only
-- RaidWishlist awards: this raid's awards and open items as the ledgers share
-- them (MSG-RW-2, MSG-RW-3), the raid the wishlist follows (FR-RW-008,
-- FR-RW-010) and the player's tally.
-- Moved from RaidWishlist.lua (#60); the other files reach it through ns.awards.
local _, ns = ...
local L = ns.L
local wl = ns.wl
local NO_TALLY, ensureDatabase, findWish, isPlayer, isToken, itemLink, lower, manualSync, say, status =
    wl.NO_TALLY, wl.ensureDatabase, wl.findWish, wl.isPlayer, wl.isToken, wl.itemLink, wl.lower, wl.manualSync, wl.say, wl.status

local function sessionTime(session)
    return tonumber(string.match(session or "", "%-(%d+)$")) or 0
end

-- awardOwner is who an award counts for: the recipient, or the roll winner
-- while the master looter holds the item for them.
local function awardOwner(award)
    return (award.state == "held" and award.winner) or award.recipient
end

-- An open award waits for its roll: parked with a raider, or kept by the
-- master looter without a roll yet.
local function isOpenAward(award)
    return award.state == "parked" or (award.state == "held" and not award.spec and not award.winner)
end

local function sortedAwards(raid)
    local db = ensureDatabase()
    local list = {}
    for _, award in pairs((raid or db.raid).awards) do table.insert(list, award) end
    table.sort(list, function(a, b)
        if (a.at or 0) ~= (b.at or 0) then return (a.at or 0) > (b.at or 0) end
        return a.key < b.key
    end)
    return list
end

-- myTally counts your awards this raid in two separate lists, like the
-- ledger: items { ms, os } and tokens { ms, os }.
local function myTally()
    local items, tokens = { ms = 0, os = 0 }, { ms = 0, os = 0 }
    for _, award in ipairs(sortedAwards()) do
        if award.state ~= "deleted" and not NO_TALLY[award.state] and (award.spec == "ms" or award.spec == "os")
            and isPlayer(awardOwner(award)) then
            local list = award.token and tokens or items
            list[award.spec] = list[award.spec] + 1
        end
    end
    return items, tokens
end

-- received marks wishlist items this player already got (or won) this raid;
-- the addon does not roll on them again.
local function refreshReceived()
    local _, char = ensureDatabase()
    for _, entry in ipairs(char.items) do entry.received = nil end
    for _, award in ipairs(sortedAwards()) do
        -- Holding an item until its roll is not receiving it.
        if award.state ~= "deleted" and not NO_TALLY[award.state] and not isOpenAward(award)
            and isPlayer(awardOwner(award)) then
            local entry = findWish(award.itemID)
            if entry then entry.received = true end
        end
    end
end

-- followSession keeps this raid's lists: a newer raid replaces them, an older
-- one (a stale ledger) is ignored.
local function followSession(session)
    local db = ensureDatabase()
    if session == "" then return false end
    if session ~= db.raid.session then
        if db.raid.session and sessionTime(session) < sessionTime(db.raid.session) then return false end
        manualSync.archive()
        db.raid = { session = session, awards = {}, corpse = {} }
    end
    db.raid.corpse = db.raid.corpse or {}
    return true
end

-- Past raids (FR-RW-010): the raids this wishlist followed before, kept with
-- their awards, at most as many as the player chooses (SETTINGS).
manualSync.DEFAULT_KEEP = 20
function manualSync.keep() return ensureDatabase().keepRaids or manualSync.DEFAULT_KEEP end

function manualSync.findPast(session)
    for index, raid in ipairs(ensureDatabase().pastRaids) do
        if raid.session == session then return raid, index end
    end
end

function manualSync.trim()
    local past = ensureDatabase().pastRaids
    while table.getn(past) > manualSync.keep() do table.remove(past) end
end

-- manualSync.archive keeps the followed raid, when it has awards, as a past raid.
function manualSync.archive()
    local db = ensureDatabase()
    if not db.raid.session or not next(db.raid.awards) then return end
    local _, index = manualSync.findPast(db.raid.session)
    if index then table.remove(db.pastRaids, index) end
    table.insert(db.pastRaids, 1, { session = db.raid.session, awards = db.raid.awards })
    manualSync.trim()
end

-- manualSync.addShared keeps a raid another ledger shared from its history as
-- a past raid, in date order (FR-RW-011), and says so once.
manualSync.told = {}
function manualSync.addShared(session, sender)
    local past = ensureDatabase().pastRaids
    local raid = { session = session, awards = {} }
    local position = table.getn(past) + 1
    for i, other in ipairs(past) do
        if sessionTime(other.session) < sessionTime(session) then position = i break end
    end
    table.insert(past, position, raid)
    manualSync.trim()
    if not manualSync.findPast(session) then return nil end   -- older than every raid kept
    if not manualSync.told[session] then
        manualSync.told[session] = true
        say(string.format(L["%s shared the raid of %s; < on THIS RAID shows it."], sender or "?",
            date("%d.%m.", sessionTime(session))))
    end
    return raid
end

-- manualSync.shownRaid is the raid THIS RAID shows: the followed one, or the
-- past raid number `manualSync.shown` (only for looking back).
function manualSync.shownRaid()
    local db = ensureDatabase()
    local index = manualSync.shown or 0
    if index > table.getn(db.pastRaids) then index = 0 end
    manualSync.shown = index
    return index > 0 and db.pastRaids[index] or db.raid
end

-- manualSync.offerReopened answers a ledger that continues an older raid
-- ("R;session;origin"): say so and ask once whether to follow it.
function manualSync.offerReopened(f)
    local session = f[2] or ""
    if session == "" or session == ensureDatabase().raid.session or manualSync.offered[session] then return end
    manualSync.offered[session] = true
    say(string.format(L["%s continues an older raid."], f[3] or "?"))
    StaticPopup_Show("RAIDWISHLIST_FOLLOW_RAID", f[3] or "?", nil, { session = session })
end

-- manualSync.offerOlderRaid answers a /wish sync that brought an older raid (FR-RW-009):
-- say so, and ask once per sync and raid whether to show that raid instead.
-- Older raids that arrive without a sync of the player's own stay silent.
function manualSync.offerOlderRaid(session, origin)
    if session == "" or not manualSync.at or GetTime() - manualSync.at > 60 then return end
    if manualSync.offered[session] then return end
    manualSync.offered[session] = true
    say(string.format(L["%s's ledger holds an older raid than the one shown."], origin))
    StaticPopup_Show("RAIDWISHLIST_FOLLOW_RAID", origin, nil, { session = session })
end

-- applyOpenItems stores a ledger's list of loot still waiting in its roll list:
-- "itemID:status:source:winner,...", status o/r/w, source c (corpse) or
-- a<award id> (an open award being rolled later).
-- A name from a ledger (origin, recipient, winner): a character name, never an escape code
-- (Addon Forge SC-019: received text is checked and bounded before it is shown or kept).
function ns.receivedName(value, optional)
    if value == nil or value == "" then return optional end
    return string.len(value) <= 48 and not string.find(value, "[|;%c]")
end

-- The raid's roll mode in S and O (FR-RW-012, RaidLedger FR-RL-073): n, e or f;
-- empty or missing (an older ledger) is enhanced; anything else is malformed (nil).
function ns.rollModeCode(value)
    if value == nil or value == "" then return "e" end
    if value == "n" or value == "e" or value == "f" then return value end
end

-- A positive whole number, as item IDs and roll lengths are.
function ns.positiveWhole(value, max)
    local n = tonumber(value)
    return n and n >= 1 and n == math.floor(n) and (not max or n <= max) and n or nil
end

local function applyOpenItems(f)
    if f[3] == "" or not ns.receivedName(f[3]) or not ns.rollModeCode(f[5]) then return false end
    -- A malformed list is dropped whole (MSG-RW-3), never kept with its bad entries left out.
    for item in string.gmatch(f[4] or "", "[^,]+") do
        local itemID, _, _, winner = string.match(item, "^(%d+):(%a):(%w+):(.*)$")
        if not itemID or not ns.receivedName(winner, true) then return false end
    end
    -- An empty list of another raid (a raider's own ledger answering a sync)
    -- is no raid to follow: it would hide the master looter's BEUTE.
    if (f[4] or "") == "" and f[2] ~= ensureDatabase().raid.session then return false end
    if not followSession(f[2]) then manualSync.offerOlderRaid(f[2] or "", f[3]) return false end
    local list = {}
    for item in string.gmatch(f[4] or "", "[^,]+") do
        local itemID, itemStatus, source, winner = string.match(item, "^(%d+):(%a):(%w+):(.*)$")
        if itemID then
            table.insert(list, { itemID = tonumber(itemID), status = itemStatus, source = source,
                winner = winner ~= "" and winner or nil })
        end
    end
    ensureDatabase().raid.corpse[lower(f[3])] = list
    ensureDatabase().raid.mode = ns.rollModeCode(f[5])
    return true
end

local function applyAward(f, sender)
    local id, rev = tonumber(f[4]), tonumber(f[5])
    if not id or not rev or f[3] == "" or table.getn(f) < 19 then return false end
    -- A malformed award is dropped, never repaired (MSG-RW-2): time and item numbers, names names.
    if not tonumber(f[6]) or not ns.positiveWhole(f[7]) then return false end
    if not ns.receivedName(f[3]) or not ns.receivedName(f[9]) or not ns.receivedName(f[16], true) then return false end
    local db = ensureDatabase()
    local raid
    if f[20] == "1" or f[20] == "2" then
        -- A finished raid's award (a correction, or shared from VERLAUF,
        -- FR-RW-011) never changes the raid this wishlist follows.
        if f[2] == db.raid.session then raid = db.raid
        else raid = manualSync.findPast(f[2]) or (f[20] == "2" and manualSync.addShared(f[2], sender)) end
        if not raid then return false end
    elseif followSession(f[2]) then
        raid = db.raid   -- after followSession: a new raid is a new table
    else
        manualSync.offerOlderRaid(f[2], f[3])
        -- A raid kept from before gets its corrections; others are ignored.
        raid = manualSync.findPast(f[2])
        if not raid then return false end
    end
    local key = lower(f[3]) .. ":" .. id
    local award = raid.awards[key]
    if award and award.rev >= rev then return false end
    local itemID = tonumber(f[7])
    award = award or { key = key }
    award.rev, award.at, award.itemID = rev, tonumber(f[6]) or 0, itemID
    award.item = itemLink(itemID)
    award.recipient, award.state = f[9], f[10]
    award.spec = (f[12] == "ms" or f[12] == "os" or f[12] == "fr") and f[12] or nil
    award.roll, award.winner = tonumber(f[13]), f[16] ~= "" and f[16] or nil
    award.token = f[18] == "1" or isToken(award.item) or nil
    raid.awards[key] = award
    if raid ~= db.raid then return true end
    -- An enhanced win of mine costs X until the next export brings the new balance.
    local _, char = ensureDatabase()
    local low, high = tonumber(f[14]), tonumber(f[15])
    local mine = award.state ~= "deleted" and isPlayer(award.winner or award.recipient)
    char.spent = char.spent or {}
    -- balanceAt, not exportedAt: editing a wish makes a new list version but
    -- not a new balance (lists saved before 2.3.0 have only exportedAt).
    if mine and low and high == low + 99 and low > 1 and award.at >= (char.balanceAt or char.exportedAt or 0) then
        char.spent[key] = low - 1
    else
        char.spent[key] = nil
    end
    return true
end

-- openItems lists what is still to be rolled: corpse loot from the ledgers'
-- lists, and open awards (with their roll status from those lists).
local function openItems()
    local db = ensureDatabase()
    local list, rolling = {}, {}
    for origin, items in pairs(db.raid.corpse or {}) do
        for _, item in ipairs(items) do
            if item.source == "c" then
                table.insert(list, { itemID = item.itemID, item = itemLink(item.itemID), where = L["on the corpse"],
                    status = item.status, winner = item.winner })
            else
                rolling[origin .. ":" .. string.sub(item.source, 2)] = item
            end
        end
    end
    for _, award in ipairs(sortedAwards()) do
        if isOpenAward(award) then
            local live = rolling[award.key]
            table.insert(list, { itemID = award.itemID, item = award.item, where = string.format(L["with %s"], award.recipient),
                status = live and live.status or "o", winner = live and live.winner })
        end
    end
    return list
end

ns.awards = {
    sessionTime = sessionTime, awardOwner = awardOwner, isOpenAward = isOpenAward,
    sortedAwards = sortedAwards, myTally = myTally, refreshReceived = refreshReceived,
    followSession = followSession, applyOpenItems = applyOpenItems, applyAward = applyAward,
    openItems = openItems,
}
