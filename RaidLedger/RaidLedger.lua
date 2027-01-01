-- RaidLedger: raid roll and master-loot award ledger for WoW 3.3.5a / Lua 5.1.
-- Records who really received each item (master-loot handouts, confirmed by the
-- loot chat line), allows manual corrections and exports the ledger for the
-- raid website (RS2;LOOT).
local addonName, ns = ...
local L = ns.L
local Ledger = CreateFrame("Frame")   -- events and timers; the window is UI.lua's
-- The window (UI.lua and the tab files) fills these in; the core only calls them.
local ui = { status = function() end, refresh = function() end, suggest = function() end,
    show = function() end, shown = function() return false end,
    showMasterLoot = function() end, hideMasterLoot = function() end, refreshMasterLoot = function() end }
ns.ui = ui
local MAX_HISTORY = 250
local MAX_ACTIVE = 10
-- Default roll and tie-break lengths; /ledger timer changes them (saved).
local ROLL_SECONDS = 30
local TIE_SECONDS = 15
local ROLL_LIMITS = { 3, 300 }
local TIE_LIMITS = { 5, 120 }
local EXPORT_FORMAT = "RS2"
-- Tokens are not counted in the item tally (matched in the item link's name).
local TOKEN_NAMES = { "Weiheabzeichen" }
-- "boe": a free roll for any character on a bind-on-equip item nobody wanted
-- for this character; it counts in no tally (the website's BOE method).
local SPEC_NAMES = { ms = L["main spec"], os = L["off spec"], boe = L["BoE"], fr = L["focus roll"] }
-- The roll mode (FR-RL-073): which rolls count. Focus rolls are 101-200, 2 won per player and raid.
local ROLL_MODES = { normal = true, enhanced = true, focus = true }
local FOCUS_ROLLS = 2
-- Items nobody wants go to the disenchanter or the guild bank: they keep their
-- holder (who has the item) but count for nobody.
local NO_TALLY = { disenchanted = true, bank = true }

-- What several files read and change; they always go through this table, so none
-- keeps a stale copy when another replaces a value (wow-addons#60).
local work = {
    active = {},
    -- selected: the selected entry table (not an index: inserts shift indices)
    -- editing: the history record whose recipient is being corrected
    -- groupSeenAt: when the ticker last saw a group
}
ns.work = work
-- The functions of the parts split off this file; each part fills its own table.
local sharing = {}   -- SharedLedger.lua
local lootSlots = {}    -- slot -> { entry = active entry, link = item link } of the open loot window
local drops = {}        -- source:link -> entries of the copies still on the source (never listed twice)
local windowKey, windowNpc
local windowCount = 0
local lastKill          -- { guid, npc } of the latest creature death, for chests
local patterns = {}
local syncAt            -- when to ask the group for the shared ledger (after login)
local wishAskAt         -- when to ask the group's wishlist addons for their lists
local groupSize = 0
local wishlists = ns.wishlists   -- members' wishlists (Wishlists.lua)

local function trim(value)
    return (value or ""):match("^%s*(.-)%s*$")
end

local function lower(value)
    return string.lower(value or "")
end

-- field strips characters that would break the export or the ledger display.
local function field(value)
    return (string.gsub(value or "", "[|;\r\n]", ""))
end

local function itemIDFromLink(link)
    if type(link) ~= "string" then return nil end
    return tonumber(string.match(link, "item:(%d+)"))
end

-- npcFromGUID reads the creature ID from a 3.3.5a GUID such as 0xF130003B6900182E.
local function npcFromGUID(guid)
    if type(guid) ~= "string" then return nil end
    local kind = string.sub(guid, 3, 5)
    if kind ~= "F13" and kind ~= "F15" then return nil end
    return tonumber(string.sub(guid, 7, 12), 16)   -- six hex digits: 0xF130 + ID + counter
end

-- patternFromFormat turns a client format string (LOOT_ITEM, RANDOM_ROLL_RESULT)
-- into an anchored Lua pattern. Localized clients use positional specifiers
-- ("%1$s" on deDE); "%1" would otherwise become an invalid back-reference.
local function patternFromFormat(format)
    if type(format) ~= "string" or format == "" then return nil end
    format = format:gsub("%%%d+%$", "%%")
    format = format:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1")
    format = format:gsub("%%s", "(.-)")
    format = format:gsub("%%d", "(%%d+)")
    return "^" .. format .. "$"
end

local function playerName()
    return UnitName("player") or ""
end

local function isPlayer(name)
    return lower(name) == lower(playerName())
end

local function say(text)
    DEFAULT_CHAT_FRAME:AddMessage("RaidLedger: " .. text)
end

-- announce goes to raid chat in a raid, party chat in a party, else local chat.
-- announce sends to raid or party chat; with `warning` (the start of a roll
-- or tie-break, FR-RL-010) as a raid warning when the player may send one.
local function announce(text, warning)
    if GetNumRaidMembers() and GetNumRaidMembers() > 0 then
        SendChatMessage(text, (warning and (IsRaidLeader() or IsRaidOfficer())) and "RAID_WARNING" or "RAID")
    elseif GetNumPartyMembers() and GetNumPartyMembers() > 0 then
        SendChatMessage(text, "PARTY")
    else
        DEFAULT_CHAT_FRAME:AddMessage("RaidLedger: " .. text)
    end
end

-- Loot rules (decided by the raid): /rnd 100 is main spec, /rnd 99 off spec.
-- An enhanced main-spec roll is 1+X..100+X with X = min(EP, 50) (the guild
-- website's rule), so any X from 1 to 50 counts (2-101 up to 51-150). Main spec
-- always beats off spec; within one spec the player with the fewest items this
-- raid wins, and the roll decides between equal tallies.
local function rollKind(low, high)
    if low == 1 and high == 100 then return "ms" end
    if low == 1 and high == 99 then return "os" end
    if high == low + 99 and low >= 2 and low <= 51 then return "ms" end
    if low == 101 and high == 200 then return "fr" end   -- focus roll (FR-RL-073)
end

-- isBindOnEquip reads the item's tooltip (3.3.5a has no bind type in
-- GetItemInfo). Cached per item; an item the client has not seen yet reads as
-- not BoE.
local scanTip = CreateFrame("GameTooltip", "RaidLedgerScanTip", nil, "GameTooltipTemplate")
local bindOnEquip = {}
local function isBindOnEquip(link)
    local id = tonumber(string.match(link or "", "item:(%d+)"))
    if not id or not ITEM_BIND_ON_EQUIP then return false end
    if bindOnEquip[id] == nil then
        scanTip:SetOwner(WorldFrame, "ANCHOR_NONE")
        scanTip:SetHyperlink("item:" .. id)
        local found = false
        for i = 2, math.min(scanTip:NumLines(), 6) do
            local line = _G["RaidLedgerScanTipTextLeft" .. i]
            if line and line:GetText() == ITEM_BIND_ON_EQUIP then found = true end
        end
        local seen = scanTip:NumLines() > 0
        scanTip:Hide()
        if not seen then return false end   -- not cached yet: ask again later
        bindOnEquip[id] = found
    end
    return bindOnEquip[id]
end

local function isToken(link)
    for _, name in ipairs(TOKEN_NAMES) do
        if string.find(link or "", name, 1, true) then return true end
    end
    return false
end

-- rollLabel describes a counted roll: "MS", "MS 21-120" (with points), "OS" or "focus".
local function rollLabel(r)
    if r.kind == "fr" then return L["focus"] end
    if r.kind == "os" then return "OS" end
    if r.kind == "boe" then return "BoE" end
    if r.low and r.low > 1 then return "MS " .. r.low .. "-" .. r.high end
    return "MS"
end

local function itemCount(n, token)
    if token then return n == 1 and L["1 token"] or string.format(L["%d tokens"], n) end
    return n == 1 and L["1 item"] or string.format(L["%d items"], n)
end

-- specCounts: a player's main- and off-spec tally in one text ("1 MS / 0 OS
-- items"); a single number confused the raid when an off-spec win said 0.
function ns.specCounts(counts, name, token)
    local entry = counts[lower(name)] or {}
    return string.format(token and L["%d MS / %d OS tokens"] or L["%d MS / %d OS items"], entry.ms or 0, entry.os or 0)
end

-- ranksAbove orders counted rolls: main spec first, then the fewest items, then
-- the highest roll.
local KIND_RANK = { fr = 3, ms = 2, os = 1 }   -- a focus roll beats main spec (FR-RL-073)
local function ranksAbove(a, b)
    if a.kind ~= b.kind then return (KIND_RANK[a.kind] or 0) > (KIND_RANK[b.kind] or 0) end
    if (a.tally or 0) ~= (b.tally or 0) then return (a.tally or 0) < (b.tally or 0) end
    return a.value > b.value
end

local function ensureDatabase()
    RaidLedgerDB = RaidLedgerDB or {}
    local db = RaidLedgerDB
    db.history = db.history or {}
    db.raids = db.raids or {}   -- finished raids, newest first (FR-RL-023)
    db.nextID = db.nextID or 0
    -- Records from version 1.0 have no stable ID yet; number them oldest first.
    for i = table.getn(db.history), 1, -1 do
        local record = db.history[i]
        if not record.id then
            db.nextID = db.nextID + 1
            record.id = db.nextID
            record.itemID = record.itemID or itemIDFromLink(record.item)
            record.state = record.state or "manual"
            record.confirmed = true
        end
    end
    return db
end

local function rollSeconds() return ensureDatabase().rollSeconds or ROLL_SECONDS end
local function tieSeconds() return ensureDatabase().tieSeconds or TIE_SECONDS end

-- reminders: the seconds left at which a roll of this length is announced
-- again - half and a quarter of its time, rounded to whole seconds.
local function reminders(seconds)
    return { math.floor(seconds / 2 + 0.5), math.floor(seconds / 4 + 0.5) }
end

---------------------------------------------------------------------------
-- Raid history (FR-RL-023 to FR-RL-028). The current raid lives in the
-- database itself (history, session, startedAt, raidID, disenchanter,
-- tallyAdjust); a saved raid in db.raids has the same fields plus recorder
-- and closedAt. Functions that take a `raid` work on either.
---------------------------------------------------------------------------
-- storedBy: the other raids each sender stored since the login, at most
-- MAX_STORED (FR-RL-026), so a ledger cannot push our saved raids out with
-- made-up raids. masterSession: the raid the master looter's ledger last sent.
local saved = { DEFAULT_KEEP = 20, MAX_STORED = 5, storedBy = {}, sharedBy = {}, toldShared = {} }

-- announceAward tells the raid who got an item, so nobody has to ask.
local function announceAward(record, how)
    if record.state == "parked" then
        announce(string.format(L["[Loot] %s is parked with %s until it is rolled."], record.item, record.recipient))
        return
    elseif record.state == "disenchanted" then
        announce(string.format(L["[Loot] %s will be disenchanted (%s)."], record.item, record.recipient))
        return
    elseif record.state == "bank" then
        announce(string.format(L["[Loot] %s goes to the guild bank (%s)."], record.item, record.recipient))
        return
    end
    -- The winner needs to know which raider currently holds the item.
    local recipient = record.recipient
    if record.holder and lower(record.holder) ~= lower(record.recipient) then
        how = how or string.format(L["pick it up from %s"], record.holder)
    elseif record.state == "held" and record.winner and lower(record.winner) ~= lower(record.recipient) then
        recipient = record.winner   -- an award saved before 2026-10-26
    end
    local spec = record.spec and (" - " .. SPEC_NAMES[record.spec]) or ""
    -- A rule's hand-out with announcing off is told to this player only (FR-RL-038).
    local send = (record.rule and ns.rules and not ns.rules.announces()) and say or announce
    send(string.format(L["[Loot] %s goes to %s%s%s."], record.item, recipient, spec,
        how and (" (" .. how .. ")") or ""))
end

local function isActive(entry)
    for _, candidate in ipairs(work.active) do
        if candidate == entry then return true end
    end
    return false
end

-- sortedRollLog copies an entry's roll log for the ledger: by round (1 = the
-- roll, 2+ = tie-breaks), counted rolls in winning order (main spec, fewest
-- items, highest roll), then ignored rolls in the order they came in.
local function sortedRollLog(entry)
    if not entry.rollLog then return {} end
    local counts = saved.tallies(isToken(entry.item), entry)
    local log = {}
    for index, r in ipairs(entry.rollLog) do
        local copy = { name = r.name, value = r.value, round = r.round, note = r.note, order = index,
            kind = r.kind, low = r.low, high = r.high, was = r.was, byHand = r.byHand }
        if r.kind and not r.note then copy.tally = saved.tallyOf(counts, r.name, r.kind) end
        table.insert(log, copy)
    end
    table.sort(log, function(a, b)
        if a.round ~= b.round then return a.round < b.round end
        if (a.note == nil) ~= (b.note == nil) then return a.note == nil end
        if a.note == nil and (a.kind ~= b.kind or a.tally ~= b.tally or a.value ~= b.value) then
            return ranksAbove(a, b)
        end
        return a.order < b.order
    end)
    for _, r in ipairs(log) do r.order = nil end
    return log
end
-- The core's functions that do not fit in the main chunk's 200 locals.
local roster = { offeredRaids = {} }

local function findRoll(entry, name)
    -- A bundle's winners from before a tie-break are not in its latest rolls.
    for _, r in ipairs(entry.winners or {}) do
        if lower(r.name) == lower(name) then return r end
    end
    for _, r in ipairs(entry.rolls or {}) do
        if lower(r.name) == lower(name) then return r end
    end
end

-- recordAward stores an award and removes the item from the active list.
-- Items the recorder keeps without a roll are "held" (open) until rolled.
-- The award's spec comes from the recipient's roll, or for a held item from
-- the roll winner's (the master looter passes it on later).
local function recordAward(entry, recipient, state, confirmed)
    local takes = ns.currentRaid.takesAward()   -- may start tonight's raid first (FR-RL-088)
    local db = ensureDatabase()
    local winner = entry.winner and entry.winner.name
    local roll = findRoll(entry, recipient)
    if not roll and isPlayer(recipient) and winner then roll = findRoll(entry, winner) end
    local bundled = (entry.count or 1) > 1
    -- Before this award changes the tallies; a bundle keeps the log of its
    -- decision for every copy (its earlier copies count by now).
    local log = entry.bundleLog or sortedRollLog(entry)
    if bundled then entry.bundleLog = log end
    -- A bundle copy belongs to the roller it was won by.
    if bundled and roll then winner = roll.name end
    -- Kept by the recorder for its roll winner, the item is the winner's award
    -- at once; chat says where to pick it up (trades are not tracked).
    -- Kept without a roll, it is an open item until it is rolled.
    local holder
    -- An item rule's hand-out (FR-RL-038) is given, also to the master looter.
    local byRule = entry.ruleTarget and lower(entry.ruleTarget) == lower(recipient)
    if state ~= "parked" and not NO_TALLY[state] and isPlayer(recipient) and not byRule then
        if winner and lower(winner) ~= lower(recipient) then
            holder, recipient = recipient, winner
        elseif not winner then
            state = "held"
        end
    end
    db.nextID = db.nextID + 1
    local record = {
        id = db.nextID,
        item = entry.item or L["Unknown item"],
        itemID = itemIDFromLink(entry.item),
        npc = entry.npc,
        boss = entry.boss,
        picked = entry.picked,   -- a boss picked by hand stays it (FR-RL-078)
        chest = entry.chest,
        rule = byRule or nil,
        recipient = field(recipient),
        state = state,
        holder = holder and field(holder),
        confirmed = confirmed and true or false,
        rolls = table.getn(entry.rolls or {}),
        roll = roll and roll.value,
        spec = roll and roll.kind,
        low = roll and roll.low,
        high = roll and roll.high,
        winner = winner,
        token = isToken(entry.item) or nil,
        rollLog = log,
        time = date("%H:%M"),
        at = time(),
        lootedAt = entry.lootedAt or ns.lootTime.now(),   -- FR-RL-087: added by hand or from the bags: now
        pending = not takes or nil,
    }
    table.insert(db.history, 1, record)
    db.startedAt = db.startedAt or record.at
    while table.getn(db.history) > MAX_HISTORY do
        table.remove(db.history)
    end
    if NO_TALLY[record.state] then record.roll, record.spec, record.low, record.high, record.winner = nil, nil, nil, nil, nil end
    if bundled then
        -- One copy of a bundle: the rest stays in the loot list for the next
        -- winner (the callers put that name in the box).
        local owner = lower(roll and roll.name or recipient)
        entry.count = entry.count - 1
        -- entry.awarded counts the copies each player got (FR-RL-059: a
        -- player may win several); the hand-out takes one of their wins.
        entry.awarded = entry.awarded or {}
        entry.awarded[owner] = (tonumber(entry.awarded[owner]) or 0) + 1
        for i = 1, table.getn(entry.winners or {}) do
            if lower(entry.winners[i].name) == owner then
                table.remove(entry.winners, i)
                break
            end
        end
        entry.winner = entry.winners and entry.winners[1]
        sharing.publish(record, true)
        return record
    end
    entry.record = record
    sharing.publish(record, true)
    for index = table.getn(work.active), 1, -1 do
        if work.active[index] == entry then table.remove(work.active, index) end
    end
    if work.selected == entry then work.selected = nil end
    return record
end

-- buildExport renders "RS2;LOOT;<raidID>;<recorder>;<startedAt>;<exportedAt>"
-- (raid ID 0 when none is known: the website imports into the raid staff opened)
-- followed by "<id>;<awardedAt>;<npcID or ->;<itemID or ->;<recipient>;<state>;
-- <roll or ->;<ms|os|->;<low-high or ->;<roll winner or ->" per award, oldest
-- first. The winner tells the website who a held item goes to. The range shows
-- enhanced rolls (e.g. 21-120), whose points the website deducts. IDs never change, so the website can update lines it
-- already imported; removed awards stay in the export as "deleted" tombstones.
-- The separator is ";" because "|" starts escape sequences ("|T", "|c") in a
-- WoW EditBox, and character names cannot contain ";".
local function buildExport(raidID, recorder, startedAt, exportedAt, history)
    local lines = { table.concat({ EXPORT_FORMAT, "LOOT", tostring(raidID), field(recorder),
        tostring(startedAt or exportedAt), tostring(exportedAt) }, ";") }
    for i = table.getn(history), 1, -1 do
        local r = history[i]
        lines[table.getn(lines) + 1] = table.concat({ tostring(r.id), tostring(r.at or 0),
            r.npc and tostring(r.npc) or "-", r.itemID and tostring(r.itemID) or "-",
            field(r.recipient), r.state or "manual", r.roll and tostring(r.roll) or "-",
            r.spec or "-", r.low and (r.low .. "-" .. r.high) or "-",
            r.winner and field(r.winner) ~= "" and field(r.winner) or "-" }, ";")
    end
    return table.concat(lines, "\n")
end

local stateLabels = { given = L["GIVEN"], held = L["HELD BY YOU"], manual = L["MANUAL"], deleted = L["REMOVED"],
    parked = L["OPEN"], disenchanted = L["DISENCHANT"], bank = L["GUILD BANK"] }

-- The roll mode (FR-RL-073): "normal", "enhanced" (default) or "focus".
function roster.rollMode() return ensureDatabase().rollMode or "enhanced" end
function roster.setRollMode(mode)
    if not ROLL_MODES[mode] then return false end
    ensureDatabase().rollMode = mode ~= "enhanced" and mode or nil
    ui.refresh()
    return true
end
-- roster.modeCode: the mode as wishlist addons read it in S and O (n, e, f; RaidWishlist FR-RW-012).
function roster.modeCode() return string.sub(roster.rollMode(), 1, 1) end
-- roster.modeKind: the kind of a roll in this mode; nil when it does not count.
function roster.modeKind(low, high)
    local kind, mode = rollKind(low, high), roster.rollMode()
    if kind == "fr" and mode ~= "focus" then return nil end
    if kind == "ms" and low > 1 and mode ~= "enhanced" then return nil end
    return kind
end
-- roster.rollStartText: the roll start line names the rolls that count.
function roster.rollStartText()
    local mode = roster.rollMode()
    if mode == "normal" then return L["[Loot] %s - /rnd now! %d seconds. /rnd 100 main spec, /rnd 99 off spec."] end
    if mode == "focus" then
        return L["[Loot] %s - /rnd now! %d seconds. /rnd 100 main spec, /rnd 99 off spec, /rnd 101-200 focus (2 per raid)."]
    end
    return L["[Loot] %s - /rnd now! %d seconds. /rnd 100 main spec (enhanced: 1+X to 100+X, X up to 50), /rnd 99 off spec."]
end
-- roster.focusByHand: whether the logged roll `r` counts as focus only because
-- someone set it by hand, here (`was`) or on the ledger that sent it (`byHand`).
function roster.focusByHand(r)
    if r.kind ~= "fr" then return false end
    return r.byHand or (r.was ~= nil and not string.find(r.was, "(101-200)", 1, true)) or false
end
-- roster.rolledFocus: whether `name` really rolled 101-200 for this win. A focus
-- set by hand is only shown: it uses up none of the 2 focus wins (FR-RL-079).
function roster.rolledFocus(win, log, name)
    if win.low ~= 101 or win.high ~= 200 then return false end
    for _, r in ipairs(log or {}) do
        if r.kind == "fr" and not r.note and lower(r.name) == lower(name) then
            return not roster.focusByHand(r)
        end
    end
    return true
end
-- roster.kindOf: what an award or roll counts as: "ms", "enh" (main spec with
-- points), "fr", "os" or "none"; a free BoE roll has none of them.
function roster.kindOf(spec, low)
    if spec == "boe" then return nil end
    if spec == "ms" and low and low > 1 and low <= 51 then return "enh" end
    return spec or "none"
end
-- roster.offers: whether the roll mode of `raid` has `kind`; `own` (the kind it
-- is now) is always offered (FR-RL-079).
function roster.offers(kind, own, raid)
    local mode = (raid or ensureDatabase()).rollMode or "enhanced"
    if kind == "enh" then return mode == "enhanced" or own == "enh" end
    if kind == "fr" then return mode == "focus" or own == "fr" end
    return true
end
-- roster.focusWon: items `name` won with a rolled focus roll this raid, decided
-- ones included; a lost focus roll is not used up (FR-RL-073).
function roster.focusWon(name)
    local key, n = lower(name), 0
    for _, r in ipairs(ensureDatabase().history) do
        if r.spec == "fr" and r.state ~= "deleted" and lower((r.state == "held" and r.winner) or r.recipient or "") == key
            and roster.rolledFocus(r, r.rollLog, name) then
            n = n + 1
        end
    end
    for _, entry in ipairs(work.active) do
        for _, w in ipairs(entry.winners or { entry.winner }) do
            if w.kind == "fr" and lower(w.name) == key and roster.rolledFocus(w, entry.rollLog, name) then n = n + 1 end
        end
    end
    return n
end
-- roster.soleEnhanced: when the item's only main-spec roll is enhanced, it
-- counts as plain main spec without its points, which the player keeps (FR-RL-073).
function roster.soleEnhanced(entry)
    local main
    for _, r in ipairs(entry.rolls) do
        if r.kind == "ms" then
            if main then return end
            main = r
        end
    end
    if main and main.low and main.low > 1 then
        main.value = main.value - (main.low - 1)
        main.low, main.high, main.kept = 1, 100, true
    end
end

-- roster.denied stops a change by someone who is not an editor (Access.lua)
-- and says why, in the window and in chat.
function roster.denied()
    if not ns.mayEdit or ns.mayEdit() then return false end
    ui.status(ns.deniedText())
    say(ns.deniedText())
    return true
end

local function activeRollCount(entry)
    return table.getn(entry.rolls)
end

local function selectedEntry()
    if not work.selected then return nil end
    for _, entry in ipairs(work.active) do
        if entry == work.selected then return entry end
    end
    work.selected = nil
end

-- Rolls belong to the entry whose roll is running, not to whatever row the
-- master looter happens to have selected (new loot or clicks must not steal them).
local function rollingEntry()
    local latest
    for _, entry in ipairs(work.active) do
        if entry.endsAt and not entry.winner and (not latest or entry.startedAt > latest.startedAt) then
            latest = entry
        end
    end
    return latest
end

-- lootSlotOf returns the slot of `entry` in the open master-loot window, if any.
local function lootSlotOf(entry)
    if not entry then return nil end
    local method = GetLootMethod()
    if method ~= "master" then return nil end
    for slot, info in pairs(lootSlots) do
        if info.entry == entry and GetLootSlotLink(slot) == info.link then return slot end
    end
end

local function candidateIndex(name)
    for i = 1, 40 do
        local candidate = GetMasterLootCandidate(i)
        if candidate and lower(candidate) == lower(name) then return i end
    end
end

-- raidMembers lists the group: name, raid group and class token.
function roster.members()
    local members = {}
    local count = GetNumRaidMembers()
    if count and count > 0 then
        for i = 1, count do
            local name, _, group, _, _, class = GetRaidRosterInfo(i)
            if name then table.insert(members, { name = name, group = group or 1, class = class }) end
        end
        return members
    end
    for i = 0, GetNumPartyMembers() do
        local unit = i == 0 and "player" or ("party" .. i)
        local name = UnitName(unit)
        if name then table.insert(members, { name = name, group = 1, class = select(2, UnitClass(unit)) }) end
    end
    return members
end

-- winningRoll is the top counted roll of the last round in a sorted roll log.
local function winningRoll(log)
    local best
    for _, r in ipairs(log) do
        if not r.note and (not best or r.round > best.round) then best = r end
    end
    return best
end

-- openRecords: awards still to be rolled (parked, or kept without a roll),
-- oldest first, except those whose later roll is already in the roll list.
local function openRecords()
    local rolling, list = {}, {}
    for _, entry in ipairs(work.active) do
        if entry.later and entry.records then
            for _, record in ipairs(entry.records) do rolling[record] = true end
        elseif entry.later and entry.record then
            rolling[entry.record] = true
        end
    end
    local history = ensureDatabase().history
    for i = table.getn(history), 1, -1 do
        local record = history[i]
        if saved.isOpenAward(record) and not rolling[record] then table.insert(list, record) end
    end
    return list
end

-- The loot source identifies a corpse or chest across reopened loot windows:
-- the dead target's GUID, else the dead corpse under the mouse (a right-click
-- loots without targeting), else the latest creature death (chests).
local function ensureWindowSource()
    if windowKey then return end
    windowCount = windowCount + 1
    local guid, name, worldBoss
    for _, unit in ipairs({ "target", "mouseover" }) do
        if not guid and UnitExists(unit) and UnitIsDead(unit) and not UnitIsPlayer(unit) then
            guid, name = UnitGUID(unit), UnitName(unit)
            worldBoss = UnitClassification and UnitClassification(unit) == "worldboss"
        end
    end
    -- Boss names (FR-RL-040, Bosses.lua): a corpse teaches its name; loot from
    -- no corpse (gunship, Valithria) belongs to a boss fight that just ended.
    roster.windowBoss, roster.windowChest, roster.windowCorpse = nil, nil, guid and true or nil
    roster.windowTrash, roster.windowOwnBoss = nil, nil
    roster.windowEntries = {}
    if guid then
        windowKey, windowNpc = guid, npcFromGUID(guid)
        if ns.learnName then ns.learnName(windowNpc, name) end
        roster.windowBoss = ns.corpseBoss and ns.corpseBoss(windowNpc) or nil   -- FR-RL-064
        -- FR-RL-074: a corpse that is no boss is trash; its items are checked one by one.
        roster.windowTrash = not (worldBoss or (ns.isBossNpc and ns.isBossNpc(windowNpc)))
        -- FR-RL-078: a world boss's own corpse is its boss, also when no table names it.
        if worldBoss and not roster.windowBoss then roster.windowBoss, roster.windowOwnBoss = windowNpc, true end
    elseif lastKill then
        windowKey, windowNpc = "kill:" .. lastKill.guid, lastKill.npc
        if ns.learnName then ns.learnName(lastKill.npc, lastKill.name) end
        roster.windowChest = ns.chestName and ns.chestName() or nil   -- FR-RL-063
        roster.windowBoss = ns.chestBoss and ns.chestBoss(roster.windowChest) or nil
    else
        windowKey, windowNpc = "window:" .. windowCount, nil
        roster.windowChest = ns.chestName and ns.chestName() or nil   -- FR-RL-063
        roster.windowBoss = ns.chestBoss and ns.chestBoss(roster.windowChest) or nil
    end
end

-- Each copy of an item on a source is listed once, however often the corpse
-- is opened: the n-th copy of a link in the window is the n-th copy listed
-- from that source and not handed out yet. Slots are no key, since the client
-- lists the remaining items from slot 1 on when a corpse is opened again
-- (raid of 2026-10-26: reopening the boss listed its loot again).
local function addMasterLootItem(slot, seen)
    local item = GetLootSlotLink(slot)
    if not item or item == "" then return end
    -- Only items at or above the group's loot threshold are worth a roll.
    local _, _, _, quality = GetLootSlotInfo(slot)
    local threshold = GetLootThreshold()
    if quality and threshold and quality < threshold then return end
    ensureWindowSource()
    -- FR-RL-074: from a trash corpse only an item a boss can drop reaches BEUTE.
    if roster.windowTrash and not (ns.canComeFromBoss and ns.canComeFromBoss(item)) then return end
    local key = windowKey .. ":" .. item
    seen[key] = (seen[key] or 0) + 1
    local copies = drops[key] or {}
    drops[key] = copies
    local entry = copies[seen[key]]
    if entry then
        lootSlots[slot] = { entry = entry, link = item, key = key }
        return
    end
    -- Identical tokens from one corpse are one bundle, rolled once (raid
    -- feedback 2026-10-19), while nothing has been rolled for it yet.
    if isToken(item) then
        for _, other in ipairs(work.active) do
            if other.window == windowKey and other.item == item and not other.later and not other.rollLog then
                other.count = (other.count or 1) + 1
                table.insert(copies, other)
                lootSlots[slot] = { entry = other, link = item, key = key }
                ui.refresh()
                return
            end
        end
    end
    entry = { slot = slot, item = item, npc = windowNpc, boss = roster.windowBoss, chest = roster.windowChest, rolls = {},
        window = windowKey, lootedAt = ns.lootTime.now() }   -- the first look at it (FR-RL-087)
    table.insert(copies, entry)
    table.insert(roster.windowEntries, entry)
    lootSlots[slot] = { entry = entry, link = item, key = key }
    table.insert(work.active, 1, entry)
    while table.getn(work.active) > MAX_ACTIVE do table.remove(work.active) end
    -- New loot needs attention: leave the roll log of an old award.
    if not selectedEntry() then work.selected = entry end
    ui.refresh()
end

local handedSlots = {}   -- slot -> link handed out in this window, until the server empties it

local function captureMasterLoot()
    local count = GetNumLootItems() or 0
    local oldSlots, changed = lootSlots, false
    lootSlots = {}
    local seen = {}
    for slot = 1, count do
        if handedSlots[slot] and handedSlots[slot] == GetLootSlotLink(slot) then
            -- Handed out, not emptied yet: it is no copy left on the source.
            changed = changed or oldSlots[slot] ~= nil
        else
            handedSlots[slot] = nil
            addMasterLootItem(slot, seen)
        end
    end
    for slot, old in pairs(oldSlots) do
        local current = lootSlots[slot]
        if not current or current.entry ~= old.entry or current.link ~= old.link then changed = true end
    end
    for slot in pairs(lootSlots) do
        if not oldSlots[slot] then changed = true end
    end
    if changed then roster.refreshWindowBoss() end
    return changed
end

-- roster.refreshWindowBoss: the client lists an item it has not cached yet
-- without a link and adds it a moment later (live, 2026-12-02: a first
-- gunship chest showed only "NPC 37035"). When the items now name a boss
-- (FR-RL-064), it becomes the window's boss, also for its items listed or
-- handed out before that still carry the old guess; a boss picked by hand stays.
function roster.refreshWindowBoss()
    if not windowKey or not ns.lootWindowBoss or roster.windowOwnBoss then return end
    local boss
    if roster.windowCorpse then boss = ns.corpseBoss and ns.corpseBoss(windowNpc) else boss = ns.lootWindowBoss() end
    local old = roster.windowBoss
    if not boss or boss == old then return end
    roster.windowBoss = boss
    for _, entry in ipairs(roster.windowEntries or {}) do
        if entry.boss == old and not entry.picked then entry.boss = boss end
        if entry.record and entry.record.boss == old and not entry.record.picked then entry.record.boss = boss end
    end
end

-- forgetCopy: a handed-out copy has left its source.
local function forgetCopy(info)
    local copies = info and info.key and drops[info.key]
    if not copies then return end
    for i, entry in ipairs(copies) do
        if entry == info.entry then
            table.remove(copies, i)
            return
        end
    end
end

-- onGiveMasterLoot runs after every master-loot handout, from this ledger or
-- from the default master-loot menu, and records the real recipient.
local parkSlots = {}     -- loot slot -> state ("parked", "disenchanted", "bank") of a special handout
local pendingHandouts = {} -- loot slot -> request, until the server's loot line confirms it
local finishLaterRoll   -- defined with the award button

-- completeMasterHandout changes the ledger only after the client confirms the
-- recipient received the item. GiveMasterLoot itself can be rejected silently.
local function completeMasterHandout(pending)
    local slot, info, entry = pending.slot, pending.info, pending.entry
    forgetCopy(info)
    handedSlots[slot] = pending.link
    local record = entry.record
    if record then
        -- Recorded by hand before the handout: the handout is the truth.
        record.recipient, record.holder = field(pending.name), nil
        record.state = pending.mode or "given"
        if not pending.mode and isPlayer(pending.name) then
            if record.winner and lower(record.winner) ~= lower(pending.name) then
                record.recipient, record.holder = field(record.winner), field(pending.name)
            elseif not record.winner then
                record.state = "held"
            end
        end
        if NO_TALLY[pending.mode] then record.roll, record.spec, record.low, record.high, record.winner = nil, nil, nil, nil, nil end
        record.confirmed = true
        sharing.publish(record)
    else
        record = recordAward(entry, pending.name, pending.mode or "given", true)
        ui.suggest(entry)   -- a bundle's next winner
    end
    ui.status(string.format(L["Award #%d confirmed: %s received the item."], record.id, record.recipient))
    announceAward(record)
    ui.refresh()
    ui.refreshMasterLoot()
end

local function onGiveMasterLoot(slot, candidate)
    local name = GetMasterLootCandidate(candidate)
    local info = lootSlots[slot]
    local link = (info and info.link) or GetLootSlotLink(slot)
    if not name or not link then return end
    local mode = parkSlots[slot]
    parkSlots[slot] = nil
    local entry = info and info.entry or { item = link, npc = windowNpc, boss = roster.windowBoss, chest = roster.windowChest,
        rolls = {} }
    pendingHandouts[slot] = { slot = slot, info = info, entry = entry, link = link, name = name, mode = mode, at = GetTime() }
    ui.status(string.format(L["Giving %s to %s; waiting for loot confirmation."], link, name))
end
hooksecurefunc("GiveMasterLoot", onGiveMasterLoot)

-- onLootMessage confirms a handout once the server's loot line arrives.
local function onLootMessage(message)
    patterns.lootOther = patterns.lootOther or patternFromFormat(LOOT_ITEM)
    patterns.lootSelf = patterns.lootSelf or patternFromFormat(LOOT_ITEM_SELF)
    local name, link
    if patterns.lootOther then name, link = string.match(message or "", patterns.lootOther) end
    if not name and patterns.lootSelf then
        link = string.match(message or "", patterns.lootSelf)
        name = link and playerName()
    end
    local itemID = itemIDFromLink(link)
    if not itemID then return end
    for slot, pending in pairs(pendingHandouts) do
        if itemIDFromLink(pending.link) == itemID and lower(pending.name) == lower(name) then
            pendingHandouts[slot] = nil
            completeMasterHandout(pending)
            return
        end
    end
    for _, record in ipairs(ensureDatabase().history) do
        -- Only the recorder confirms and announces an award: another ledger in
        -- the group gets the confirmation with the shared record (two ledgers
        -- announced every item twice in the raid of 2026-10-19).
        if not record.confirmed and record.state ~= "deleted" and record.itemID == itemID
            and lower(record.holder or record.recipient) == lower(name) and lower(record.origin or playerName()) == lower(playerName()) then
            record.confirmed = true
            sharing.publish(record)
            ui.status(string.format(L["Award #%d confirmed: %s received the item."], record.id, record.recipient))
            announceAward(record)
            ui.refresh()
            ui.refreshMasterLoot()
            return
        end
    end
end

-- setRecipient corrects an award by hand, e.g. when someone else held a unique
-- item for a moment and traded it on to the winner. Without a name the
-- current player target is used. With `roll` (a re-decided roll), that roll's
-- player becomes the award's winner.
local function setRecipient(record, name, roll, raid)
    if roster.denied() then return false end
    name = trim(name)
    if name == "" then
        if not UnitExists("target") or not UnitIsPlayer("target") then
            say(L["give a name or target the recipient."])
            return false
        end
        name = UnitName("target")
    end
    record.recipient = field(name)
    if roll then record.winner, record.spec = roll.name, roll.kind end
    -- A correction names who has the item; it also closes an open award.
    record.state, record.holder = "manual", nil
    record.confirmed = true
    record.roll, record.low, record.high = roll and roll.value, roll and roll.low, roll and roll.high
    sharing.publish(record, roll ~= nil)   -- a re-decided roll changed the log too
    ui.status(string.format(L["Award #%d now goes to %s."], record.id, record.recipient))
    -- A saved raid's correction is not news for this raid's chat.
    if not raid or raid == ensureDatabase() then announceAward(record, L["corrected"]) end
    ui.refresh()
    return true
end

local function deleteRecord(record)
    if roster.denied() then return end
    if record.state == "deleted" then
        say(string.format(L["no award #%s."], tostring(record.id)))
        return
    end
    record.state = "deleted"
    sharing.publish(record)   -- stays selected in VERGABEN, where it can be restored
    ui.status(string.format(L["Award #%d removed; the export keeps it as deleted."], record.id))
    ui.refresh()
end

local function rollPattern()
    return patternFromFormat(RANDOM_ROLL_RESULT or "%s rolls %d (%d-%d)")
end

-- roster.applyRoll counts one roll for the running roll; test mode
-- (FR-RL-041, TestMode.lua) feeds its made-up rolls through it too. Without a
-- running roll it is a late roll (FR-RL-034).
function roster.applyRoll(name, value, lo, hi)
    local low, high = lo, hi
    local kind = roster.modeKind(lo, hi)
    local entry = rollingEntry()
    if not entry then return roster.lateRoll(name, value, lo, hi, kind) end
    -- A free BoE roll takes plain /rnd 100 only.
    if entry.free then kind = (lo == 1 and hi == 100) and "boe" or nil end
    -- Ignored rolls are kept in the roll log with the reason, for disputes.
    local note
    if not kind then
        -- Only /rnd 100, /rnd 99 and enhanced main-spec ranges count (in a free
        -- roll only /rnd 100); "/rnd 1000" would otherwise win.
        note = low .. "-" .. high
    elseif entry.tieBreak and not entry.tieBreak[name] then
        -- During a tie-break only the tied players may roll.
        note = "not in tie-break"
    elseif kind == "fr" and roster.focusWon(name) >= FOCUS_ROLLS then
        note = "no focus left"   -- FR-RL-073: 2 focus wins per raid
    else
        -- The first roll counts; re-rolls are ignored.
        for _, existing in ipairs(entry.rolls) do
            if existing.name == name then note = "re-roll" end
        end
    end
    entry.rollLog = entry.rollLog or {}
    table.insert(entry.rollLog, { name = name, value = value, round = entry.round or 1, note = note,
        kind = kind, low = lo, high = hi })
    if note then return end
    table.insert(entry.rolls, { name = name, value = value, kind = kind, low = lo, high = hi,
        tally = saved.tallyOf(saved.tallies(isToken(entry.item), entry), name, kind) })
    table.sort(entry.rolls, ranksAbove)
    ui.refresh()
end

local function recordRoll(message)
    local name, roll, low, high = string.match(message or "", rollPattern())
    if not name or not roll then return end
    roster.applyRoll(name, tonumber(roll) or 0, tonumber(low), tonumber(high))
end

-- startSelectedRoll starts a roll for the selected item; with `free` a free
-- BoE roll for any character.
local function startSelectedRoll(free)
    if roster.denied() then return end
    local entry = selectedEntry()
    if not entry then
        ui.status(L["Select a master-loot item before starting a roll."])
        return
    end
    -- Tonight's raid first: the last raid's items must not count in this roll (FR-RL-088).
    if not ns.currentRaid.ready(function()
        work.selected = entry
        startSelectedRoll(free)
    end) then return end
    entry.free = (free or entry.disenchanter) and true or nil
    entry.nobody = nil
    entry.rolls = {}
    entry.rollLog = {}
    entry.round = 1
    entry.winner = nil
    entry.tieBreak = nil
    local seconds = rollSeconds()
    entry.endsAt = GetTime() + seconds
    entry.startedAt = GetTime()
    entry.reminders = reminders(seconds)
    entry.rollKey = nil
    -- Late /rnd lines go to this roll until the next one starts (FR-RL-034);
    -- not for free, disenchanter or bundle rolls.
    roster.lastRolled = not (entry.free or entry.disenchanter or (entry.count or 1) > 1) and entry or nil
    if entry.disenchanter then
        announce(string.format(L["[Loot] Disenchanter roll: /rnd 100 now, %d seconds. The winner disenchants this raid's unwanted items."], seconds), true)
        ui.status(string.format(L["%d-second disenchanter roll started."], seconds))
    elseif free then
        -- Not shared: wishlists only prompt for main- and off-spec rolls.
        announce(string.format(L["[Loot] %s - free BoE roll for any character! /rnd 100, %d seconds."], entry.item, seconds), true)
        ui.status(string.format(L["%d-second free BoE roll started."], seconds))
    else
        local item = (entry.count or 1) > 1 and (entry.count .. "x " .. entry.item) or entry.item
        announce(string.format(roster.rollStartText(), item, seconds), true)
        sharing.shareRollStart(entry, seconds)
        ui.status(string.format(L["%d-second raid roll started."], seconds))
    end
    ui.refresh()
end

-- startFreeRoll posts an item again for any character (bind on equip): the
-- popup's entry, or the selected item for /ledger free.
local function startFreeRoll(entry)
    if entry then
        if not isActive(entry) then return end
        work.selected, work.editing = entry, nil
    end
    entry = selectedEntry()
    if entry and entry.endsAt and not entry.winner then
        say(L["a roll is already running for this item."])
        return
    end
    startSelectedRoll(true)
end

StaticPopupDialogs["RAIDLEDGER_FREE_ROLL"] = {
    text = L["Nobody rolled on %s. Post it again now as a free BoE roll for any character? (Later: select it and /ledger free)"],
    button1 = L["NOW"],
    button2 = L["LATER"],
    OnAccept = function(_, entry) startFreeRoll(entry) end,
    timeout = 0,
    whileDead = 1,
    hideOnEscape = 1,
}

local function joinNames(names)
    local count = table.getn(names)
    if count == 1 then return names[1] end
    return table.concat(names, ", ", 1, count - 1) .. L[" and "] .. names[count]
end

-- Ends a roll: a single top roll wins; a shared top roll starts a tie-break in
-- which only the tied players roll again (and which can tie again).
local function finishRoll(entry)
    entry.endsAt = nil
    if entry.disenchanter and activeRollCount(entry) == 0 then
        roster.endDisenchanterRoll(entry, nil)
        return
    end
    if activeRollCount(entry) == 0 then
        entry.nobody = true
        announce(string.format(L["[Loot] %s - nobody wanted it."], entry.item))
        -- Open tokens are still with their holders: back to OPEN ITEMS (FR-RL-016),
        -- saying that nobody wanted them (FR-RL-031).
        if entry.records then
            for _, record in ipairs(entry.records) do record.nobody = true end
            for index = table.getn(work.active), 1, -1 do
                if work.active[index] == entry then table.remove(work.active, index) end
            end
            if work.selected == entry then work.selected = nil end
            ui.refresh()
            return
        end
        -- Nobody needs a BoE item for this character: offer it to everyone.
        if not entry.free and isBindOnEquip(entry.item) then
            local dialog = StaticPopup_Show("RAIDLEDGER_FREE_ROLL", entry.item, nil, entry)
            -- The popup may land in any StaticPopup slot: expose this one to plans.
            if dialog and ForgeTestBridge and ForgeTestBridge.RegisterFrame then
                ForgeTestBridge:RegisterFrame("RaidLedgerFreeRollNow", _G[dialog:GetName() .. "Button1"])
                ForgeTestBridge:RegisterFrame("RaidLedgerFreeRollText", _G[dialog:GetName() .. "Text"])
            end
        end
        return
    end
    -- Tallies may have changed during the roll (other awards): rank again.
    local counts = saved.tallies(isToken(entry.item), entry)   -- tokens rank by the token tally
    for _, roll in ipairs(entry.rolls) do roll.tally = saved.tallyOf(counts, roll.name, roll.kind) end
    table.sort(entry.rolls, ranksAbove)
    if not entry.free then roster.soleEnhanced(entry) end
    if (entry.count or 1) > 1 and not entry.free then return roster.finishBundle(entry) end
    local best = entry.rolls[1]
    local top = best.value
    local tied = {}
    for _, roll in ipairs(entry.rolls) do
        if roll.kind == best.kind and roll.tally == best.tally and roll.value == top then
            table.insert(tied, roll.name)
        end
    end
    if table.getn(tied) > 1 then
        roster.tieBreak(entry, tied, top)
        return
    end
    if entry.disenchanter then
        roster.endDisenchanterRoll(entry, best)
        return
    end
    entry.winner = entry.rolls[1]
    entry.tieBreak = nil
    ui.suggest(entry)
    if entry.free then
        announce(string.format(L["[Loot] %s - free BoE roll won by %s (%d)."], entry.item, best.name, best.value))
        return
    end
    -- A same-spec roll as high as the winner's that lost on the item count
    -- looks like a missed tie-break: say why (FR-RL-036).
    local beaten
    for _, roll in ipairs(entry.rolls) do
        if roll ~= best and roll.kind == best.kind and roll.value >= best.value
            and (roll.tally or 0) > (best.tally or 0) and (not beaten or roll.value > beaten.value) then
            beaten = roll
        end
    end
    announce(string.format(L["[Loot] %s won by %s (%d) - %s%s, %s so far."], entry.item, best.name, best.value,
        SPEC_NAMES[best.kind], best.low and best.low > 1 and (" " .. best.low .. "-" .. best.high) or "",
        ns.specCounts(counts, best.name, isToken(entry.item)))
        .. (beaten and string.format(L[" %s (%d) has more items this raid."], beaten.name, beaten.value) or "")
        .. (best.kept and string.format(L[" Only main-spec roll: %s keeps the points."], best.name) or ""))
    if entry.later then finishLaterRoll(entry, best.name) end
end

-- roster.tieBreak starts a tie-break in which only the `tied` players roll.
function roster.tieBreak(entry, tied, value)
    table.sort(tied)
    entry.tieBreak = {}
    for _, name in ipairs(tied) do entry.tieBreak[name] = true end
    entry.rolls = {}
    entry.round = (entry.round or 1) + 1
    local seconds = tieSeconds()
    entry.endsAt = GetTime() + seconds
    entry.startedAt = GetTime()
    entry.reminders = reminders(seconds)
    announce(string.format(L["[Loot] %s - tie between %s (%d)! %s: /rnd again, %d seconds."],
        entry.item, joinNames(tied), value, table.concat(tied, ", "), seconds), true)
    sharing.shareRollStart(entry, seconds, tied)
end

-- roster.shareCopies is the one place that decides who gets which copy of a
-- token bundle (FR-RL-059, chosen by the user on 2026-12-02: "reihum"). It
-- takes the rollers best first and returns one roll per copy: one each in roll
-- order, then again from the best roll. Another rule changes only this
-- function, roster.copyCut and their specs (token_bundles.spec.lua).
function roster.shareCopies(order, copies)
    local out, n = {}, table.getn(order)
    if n == 0 then return out end
    for i = 0, copies - 1 do table.insert(out, order[(i % n) + 1]) end
    return out
end

-- roster.copyCut is the place in the roll order where a tie decides a copy:
-- the last copy with more rollers than copies, else who gets one copy more
-- (0: every roller gets the same number of copies, a tie decides nothing).
function roster.copyCut(rollers, copies)
    if rollers > copies then return copies end
    return copies % rollers
end

-- roster.finishBundle decides a bundle of identical tokens (entry.count
-- copies, raid feedback 2026-10-19) with roster.shareCopies. A tie matters
-- only at roster.copyCut: the players above it keep their place
-- (entry.fixed), the players below it theirs (entry.below), while the tied
-- players roll again. Copies already handed out (entry.awarded) stay with
-- their players.
function roster.finishBundle(entry)
    local function same(a, b) return a.kind == b.kind and a.tally == b.tally and a.value == b.value end
    local fixed, below, given = entry.fixed or {}, entry.below or {}, entry.awarded or {}
    local copies = entry.count
    for _, n in pairs(given) do copies = copies + (tonumber(n) or 1) end
    local order = {}
    for _, r in ipairs(fixed) do table.insert(order, r) end
    local first = table.getn(order)
    for _, r in ipairs(entry.rolls) do table.insert(order, r) end
    local last = table.getn(order)
    for _, r in ipairs(below) do table.insert(order, r) end
    local cut = roster.copyCut(table.getn(order), copies)
    if cut > first and cut < last and same(order[cut], order[cut + 1]) then
        local tied, under, value = {}, {}, order[cut]
        for i = first + 1, last do
            local r = order[i]
            if same(r, value) then table.insert(tied, r.name)
            elseif ranksAbove(r, value) then table.insert(fixed, r)
            else table.insert(under, r) end
        end
        for _, r in ipairs(below) do table.insert(under, r) end
        entry.fixed, entry.below = fixed, under
        roster.tieBreak(entry, tied, value.value)
        return
    end
    local left, winners = {}, {}
    for name, n in pairs(given) do left[name] = tonumber(n) or 1 end
    for _, r in ipairs(roster.shareCopies(order, copies)) do
        local key = string.lower(r.name)
        if (left[key] or 0) > 0 then
            left[key] = left[key] - 1
        elseif table.getn(winners) < entry.count then
            table.insert(winners, r)
        end
    end
    entry.fixed, entry.below, entry.tieBreak = nil, nil, nil
    entry.winners, entry.winner = winners, winners[1]
    ui.suggest(entry)
    local names, seen = {}, {}
    for _, r in ipairs(winners) do
        local key = string.lower(r.name)
        if seen[key] then
            seen[key].n = seen[key].n + 1
        else
            seen[key] = { roll = r, n = 1 }
            table.insert(names, seen[key])
        end
    end
    for i, won in ipairs(names) do
        names[i] = string.format("%s (%d)", won.roll.name, won.roll.value) .. (won.n > 1 and (" x" .. won.n) or "")
    end
    announce(string.format(L["[Loot] %dx %s won by %s."], entry.count, entry.item, table.concat(names, ", ")))
    if table.getn(winners) < entry.count then
        announce(string.format(L["[Loot] %s - %d left: nobody wanted it."], entry.item, entry.count - table.getn(winners)))
    end
    if entry.records then
        local log = sortedRollLog(entry)
        for index, record in ipairs(entry.records) do
            local roll = winners[index]
            if roll then
                local holder = record.recipient
                record.rollLog, record.rolls = log, table.getn(entry.rolls or {})
                record.roll, record.spec, record.low, record.high = roll.value, roll.kind, roll.low, roll.high
                record.winner, record.recipient, record.state = field(roll.name), field(roll.name), "manual"
                record.holder = lower(holder) ~= lower(roll.name) and field(holder) or nil
                record.confirmed = true
                sharing.publish(record, true)
                announceAward({ item = record.item, recipient = record.winner, spec = record.spec },
                    record.holder and string.format(L["pick it up from %s"], record.holder) or nil)
            else
                -- A copy nobody won stays open and says so (FR-RL-031).
                record.nobody = true
            end
        end
        for index = table.getn(work.active), 1, -1 do
            if work.active[index] == entry then table.remove(work.active, index) end
        end
        if work.selected == entry then work.selected = nil end
        ui.refresh()
    end
end

-- Passes and recounts work on the roll log: a struck roll gets a note, a
-- recount changes the logged roll and keeps what was rolled in `was`. Once the
-- roll has ended the winner is decided again from the latest round that still
-- has counted rolls (after a tie-break: the tied players, then the earlier rolls).
-- roster.lateRoll keeps a /rnd that came after the last roll ended in that
-- roll's log as "too late" (FR-RL-034): on the item while it is still in the
-- loot list, else on its award. It counts only once it is allowed.
function roster.lateRoll(name, value, low, high, kind)
    local entry = roster.lastRolled
    if not entry or entry.endsAt then return end
    local log, record
    if isActive(entry) then
        entry.rollLog = entry.rollLog or {}
        log = entry.rollLog
    elseif entry.record and entry.record.rollLog then
        record = entry.record
        log = record.rollLog
    end
    if not log then return end
    local note = kind and "too late" or (low .. "-" .. high)
    for _, r in ipairs(log) do
        if string.lower(r.name) == string.lower(name) then note = "re-roll" end
    end
    table.insert(log, { name = name, value = value, round = 1, note = note, kind = kind, low = low, high = high })
    if record then sharing.publish(record, true) end
    if note == "too late" then
        ui.status(string.format(L["%s rolled too late (%d): right-click the roll to allow it."], name, value))
    end
    ui.refresh()
end

-- roster.late: `name`'s late rolls in a log, which ALLOW counts.
function roster.late(entry, name)
    local found = {}
    for _, r in ipairs(entry.rollLog or {}) do
        if r.kind and r.note == "too late" and string.lower(r.name) == string.lower(name) then table.insert(found, r) end
    end
    return found
end

function roster.counted(entry, name)
    local found = {}
    for _, r in ipairs(entry.rollLog or {}) do
        if r.kind and not r.note and string.lower(r.name) == string.lower(name) then table.insert(found, r) end
    end
    table.sort(found, function(a, b) return (a.round or 1) > (b.round or 1) end)
    return found
end

function roster.rank(entry, round)
    local counts = saved.tallies(isToken(entry.item), entry)
    local rolls = {}
    for _, r in ipairs(entry.rollLog or {}) do
        if r.kind and not r.note and (r.round or 1) == round then
            table.insert(rolls, { name = r.name, value = r.value, kind = r.kind, low = r.low, high = r.high,
                tally = saved.tallyOf(counts, r.name, r.kind) })
        end
    end
    table.sort(rolls, ranksAbove)
    return rolls
end

function roster.decide(entry)
    local round = 0
    for _, r in ipairs(entry.rollLog or {}) do
        if r.kind and not r.note and (r.round or 1) > round then round = r.round or 1 end
    end
    entry.winner, entry.winners, entry.tieBreak, entry.bundleLog = nil, nil, nil, nil
    -- A bundle keeps the copies decided before a tie-break, unless their
    -- player no longer has a counted roll.
    for _, kept in ipairs({ entry.fixed or {}, entry.below or {} }) do
        for i = table.getn(kept), 1, -1 do
            if not roster.counted(entry, kept[i].name)[1] then table.remove(kept, i) end
        end
    end
    entry.rolls = roster.rank(entry, round)
    finishRoll(entry)
end

-- roster.change strikes or recounts a player's logged rolls and announces it.
function roster.change(item, logs, how, points, free)
    local strike = how == "pass" or how == "none"
    if how == "allow" then
        for _, r in ipairs(logs) do r.note = nil end
        announce(string.format(L["[Loot] %s - %s's late roll counts (%d)."], item, logs[1].name, logs[1].value))
        return true
    end
    if free and not strike then
        say(L["a free BoE roll only takes /rnd 100; pass or none only."])
        return false
    end
    local name = logs[1].name
    for _, r in ipairs(logs) do
        if strike then
            r.note = how == "pass" and "passed" or "not counted"
        else
            -- The roll without points (a focus roll: without its 100); enhanced main spec adds them again.
            local base = r.value - ((r.kind ~= "os" and r.low and r.low > 1) and (r.low - 1) or 0)
            r.was = r.was or string.format("%d (%d-%d)", r.value, r.low or 1, r.high or 100)
            local add = how == "enh" and points or 0
            if how == "os" then
                r.kind, r.low, r.high, r.value = "os", 1, 99, base
            elseif how == "fr" then
                r.kind, r.low, r.high, r.value = "fr", 101, 200, base + 100
            else
                r.kind, r.low, r.high, r.value = "ms", 1 + add, 100 + add, base + add
            end
        end
    end
    local r = logs[1]
    if how == "pass" then
        announce(string.format(L["[Loot] %s - %s passes."], item, name))
    elseif how == "none" then
        announce(string.format(L["[Loot] %s - %s's roll does not count."], item, name))
    else
        announce(string.format(L["[Loot] %s - %s's roll counts as %s (%d)."], item, name,
            SPEC_NAMES[r.kind] .. (r.low > 1 and (" " .. r.low .. "-" .. r.high) or ""), r.value))
    end
    return true
end

-- roster.apply: how = "pass", "none" (strike the roll), "ms", "os", "fr" or "enh"
-- with `points` (0-50), for `name`'s roll on the selected item, or on the
-- award `record` (its roll log in the awards tab). Without a record, the
-- award shown in the awards tab counts when that tab is open (chat commands).
function roster.apply(name, how, points, record)
    if roster.denied() then return end
    record = record or (work.editing and ui.tab and ui.tab() == "awards" and work.editing)
    if record then return roster.applyAward(record, name, how, points) end
    local entry = selectedEntry()
    local logs = entry and (how == "allow" and roster.late or roster.counted)(entry, name or "") or {}
    if not logs[1] then
        say(string.format(how == "allow" and L["%s has no late roll on the selected item."]
            or L["%s has no counted roll on the selected item."], name or "?"))
        return
    end
    if not roster.change(entry.item, logs, how, points, entry.free) then return end
    name = logs[1].name
    local strike = how == "pass" or how == "none"
    if entry.endsAt and not entry.winner then
        -- Still rolling. A tie-break with fewer than two tied players left is decided now.
        local left = 0
        if entry.tieBreak and strike then
            for tied in pairs(entry.tieBreak) do
                if string.lower(tied) == string.lower(name) then entry.tieBreak[tied] = nil end
            end
            for _ in pairs(entry.tieBreak) do left = left + 1 end
        end
        if entry.tieBreak and strike and left < 2 then
            entry.endsAt = nil
            roster.decide(entry)
        else
            entry.rolls = roster.rank(entry, entry.round or 1)
        end
    else
        roster.decide(entry)
    end
    ui.refresh()
end

-- roster.sortLog orders a roll log like sortedRollLog: by round, counted rolls
-- in winning order, then ignored rolls as they came in.
function roster.sortLog(log)
    local order = {}
    for i, r in ipairs(log) do order[r] = i end
    table.sort(log, function(a, b)
        if (a.round or 1) ~= (b.round or 1) then return (a.round or 1) < (b.round or 1) end
        if (a.note == nil) ~= (b.note == nil) then return a.note == nil end
        if a.note == nil and (a.kind ~= b.kind or a.tally ~= b.tally or a.value ~= b.value) then
            return ranksAbove(a, b)
        end
        return order[a] < order[b]
    end)
end

-- roster.applyAward: a pass or recount on a given-out award (rules of
-- 2026-10-17). If someone else now wins, the award goes to them like a manual
-- recipient change; with nobody valid left (or a tie) the master looter decides.
function roster.applyAward(record, name, how, points)
    local logs = (how == "allow" and roster.late or roster.counted)(record, name or "")
    if not logs[1] then
        say(string.format(how == "allow" and L["%s has no late roll on award #%d."]
            or L["%s has no counted roll on award #%d."], name or "?", record.id))
        return
    end
    if record.state ~= "given" and record.state ~= "held" and record.state ~= "manual" then
        say(string.format(L["award #%d is not with a player; change it by hand."], record.id))
        return
    end
    if not roster.change(record.item, logs, how, points, record.spec == "boe") then return end
    -- Rank again as if this award had not happened: its holder's tally without it.
    local round = 0
    for _, r in ipairs(record.rollLog) do
        if r.kind and not r.note and (r.round or 1) > round then round = r.round or 1 end
    end
    local counts = saved.tallies(record.token)
    local holder = lower((record.state == "held" and record.winner) or record.recipient or "")
    local rolls = {}
    for _, r in ipairs(record.rollLog) do
        if r.kind and not r.note then
            r.tally = saved.tallyOf(counts, r.name, r.kind)
            if lower(r.name) == holder and record.spec == r.kind then r.tally = math.max(r.tally - 1, 0) end
            if (r.round or 1) == round then table.insert(rolls, r) end
        end
    end
    table.sort(rolls, ranksAbove)
    roster.sortLog(record.rollLog)
    local best, second = rolls[1], rolls[2]
    if not best then
        ui.status(string.format(L["Award #%d: no valid roll is left; decide who gets it (DE, BANK or another recipient)."], record.id))
    elseif second and second.kind == best.kind and second.tally == best.tally and second.value == best.value then
        ui.status(string.format(L["Award #%d: %s and %s tie; decide who gets it."], record.id, best.name, second.name))
    elseif lower(best.name) ~= lower(record.recipient or "") then
        setRecipient(record, best.name, best)
        return
    else
        record.winner, record.spec = best.name, best.kind
        record.roll, record.low, record.high = best.value, best.low, best.high
    end
    sharing.publish(record, true)   -- the struck or recounted roll reaches the other ledgers
    ui.refresh()
end

function roster.askPoints(name, record)
    local entry = record or selectedEntry()
    local r = entry and roster.counted(entry, name or "")[1]
    roster.points = (r and r.kind == "ms" and r.low and r.low > 1) and (r.low - 1) or 0
    StaticPopup_Show("RAIDLEDGER_POINTS", name, nil, { name = name, record = record })
end

-- roster.askAwardPoints: ENHANCED under COUNTS AS (FR-RL-079).
function roster.askAwardPoints(record)
    if roster.denied() then return end
    roster.points = roster.kindOf(record.spec, record.low) == "enh" and record.low - 1 or 0
    StaticPopup_Show("RAIDLEDGER_POINTS", record.recipient, nil, { award = record })
end

StaticPopupDialogs["RAIDLEDGER_POINTS"] = {
    text = L["Points for %s's enhanced roll (1+X to 100+X, X 0-50; 0 = plain main spec):"],
    button1 = OKAY,
    button2 = CANCEL,
    hasEditBox = 1,
    maxLetters = 2,
    OnShow = function(self)
        local box = _G[self:GetName() .. "EditBox"]
        if box then
            box:SetText(tostring(roster.points or 0))
            box:HighlightText()
        end
    end,
    OnAccept = function(self, data)
        local box = _G[self:GetName() .. "EditBox"]
        local points = tonumber(box and box:GetText() or "")
        if points and points >= 0 and points <= 50 and points == math.floor(points) then
            if data.award then roster.setSpec(data.award, "enh", points)
            else roster.apply(data.name, "enh", points, data.record) end
        else
            say(L["usage: /ledger count <name> ms|fr|os|none|allow|enh <0-50>"])
        end
    end,
    EditBoxOnEnterPressed = function(self)
        local dialog = self:GetParent()
        StaticPopupDialogs["RAIDLEDGER_POINTS"].OnAccept(dialog, dialog.data)
        dialog:Hide()
    end,
    EditBoxOnEscapePressed = function(self) self:GetParent():Hide() end,
    timeout = 0,
    whileDead = 1,
    hideOnEscape = 1,
}

-- The window shows whole seconds (math.ceil), so it is redrawn only when one
-- of them changes, not on every 0.25 s tick (a full redraw of a busy loot
-- list each tick ran out of the offline instruction budget, 2026-12-07).
local shownSeconds
local function updateRollTimers()
    local running = false
    local seconds = 0
    for _, entry in ipairs(work.active) do
        if entry.endsAt and not entry.winner then
            running = true
            local remaining = entry.endsAt - GetTime()
            seconds = seconds + math.ceil(remaining)
            if remaining <= 0 then
                finishRoll(entry)
                ui.refresh()
            else
                -- One message even if a slow frame passed both reminders.
                local left
                while entry.reminders and entry.reminders[1] and remaining <= entry.reminders[1] do
                    left = table.remove(entry.reminders, 1)
                end
                if left then announce(string.format(L["[Loot] %s - %d seconds left."], entry.item, left)) end
            end
        end
    end
    -- Keep the countdown in the window ticking between rolls.
    if not running then
        shownSeconds = nil
    elseif seconds ~= shownSeconds and ui.shown() then
        shownSeconds = seconds
        ui.refresh()
    end
end

-- The disenchanter roll (raid of 2026-10-26): once per raid everyone may roll
-- /rnd 100 to become the raid's disenchanter, who then gets every item marked
-- DE. It runs as a loot-list entry, so it has the usual timer, reminders and
-- tie-breaks, and counts in no tally. Shared as "D;session;name".
function roster.startDisenchanterRoll()
    if roster.denied() then return false end
    -- /rnd results go to the latest roll: never take them from a running one.
    local running = rollingEntry()
    if running and not running.disenchanter then
        say(L["finish the running roll first."])
        return false
    end
    for _, entry in ipairs(work.active) do
        if entry.disenchanter then
            work.selected, work.editing = entry, nil
            if entry.endsAt then
                say(L["a disenchanter roll is already running."])
                ui.refresh()
                return false
            end
            startSelectedRoll()
            return true
        end
    end
    local entry = { item = L["Disenchanter roll"], disenchanter = true, rolls = {} }
    table.insert(work.active, 1, entry)
    while table.getn(work.active) > MAX_ACTIVE do table.remove(work.active) end
    work.selected, work.editing = entry, nil
    ui.show("loot")
    startSelectedRoll()
    return true
end

function roster.endDisenchanterRoll(entry, best)
    for index = table.getn(work.active), 1, -1 do
        if work.active[index] == entry then table.remove(work.active, index) end
    end
    if work.selected == entry then work.selected = work.active[1] end   -- back to the loot
    if not best then
        announce(L["[Loot] Nobody rolled to disenchant; DE gives items to the name in the box."])
        ui.refresh()
        return
    end
    roster.setDisenchanterName(ensureDatabase(), field(best.name), playerName())
    announce(string.format(L["[Loot] %s is the disenchanter for this raid (%d)."], best.name, best.value))
    ui.status(string.format(L["%s disenchants this raid: DE gives items to them."], best.name))
    if sharing.groupChannel() then sharing.queue(table.concat({ "D", sharing.currentSession(), field(best.name) }, ";")) end
    ui.refresh()
end

-- roster.setDisenchanter chooses the raid's disenchanter by hand (FR-RL-011).
function roster.setDisenchanter(name)
    if roster.denied() then return false end
    name = trim(name)
    if name == "" or string.find(name, "[%s;|]") or string.len(name) > 24 then
        say(L["usage: /ledger de <name>"])
        return false
    end
    roster.setDisenchanterName(ensureDatabase(), field(name), playerName())
    announce(string.format(L["[Loot] %s is the disenchanter for this raid."], name))
    ui.status(string.format(L["%s disenchants this raid: DE gives items to them."], name))
    if sharing.groupChannel() then sharing.queue(table.concat({ "D", sharing.currentSession(), field(name) }, ";")) end
    ui.refresh()
    return true
end

function roster.applyDisenchanter(f, sender)
    if ns.trusts and not ns.trusts(sender) then return end
    if not f[3] or not string.match(f[3], "^[^%s;|]+$") or string.len(f[3]) > 24 then return end
    local raid = sharing.acceptSession(f[2], sender)
    if not raid then return end
    roster.setDisenchanterName(raid, f[3], sender)
    ui.refresh()
end

-- roster.setDisenchanterName sets a raid's disenchanter; a change is logged
-- under `by` (FR-RL-075).
function roster.setDisenchanterName(raid, name, by)
    local changed = lower(raid.disenchanter or "") ~= lower(name or "")
    raid.disenchanter = name
    if changed and ns.logEntry then ns.logEntry(raid, { kind = "disenchanter", who = name, by = by }) end
end

function roster.disenchanter() return ensureDatabase().disenchanter end

-- startLaterRoll rolls an open award (parked, or held without a roll): the
-- item joins the roll list, the roll runs as usual, and its result is written
-- onto the same award.
local function startLaterRoll(record)
    record.nobody = nil
    for _, entry in ipairs(work.active) do
        if entry.record == record and entry.later then
            work.selected = entry
            work.editing = nil
            startSelectedRoll()
            return
        end
    end
    local entry = { item = record.item, npc = record.npc, boss = record.boss, picked = record.picked, chest = record.chest, rolls = {},
        record = record, later = true }
    table.insert(work.active, 1, entry)
    while table.getn(work.active) > MAX_ACTIVE do table.remove(work.active) end
    work.selected = entry
    ui.show("loot")
    startSelectedRoll()
end

-- startLaterBundle rolls matching open tokens together. Their physical copies
-- are already held by raiders, so the winning records change together.
local function startLaterBundle(records)
    if table.getn(records) < 2 then return startLaterRoll(records[1]) end
    for _, record in ipairs(records) do record.nobody = nil end
    local first = records[1]
    local entry = { item = first.item, npc = first.npc, boss = first.boss, picked = first.picked, chest = first.chest, rolls = {},
        records = records, later = true, count = table.getn(records) }
    table.insert(work.active, 1, entry)
    while table.getn(work.active) > MAX_ACTIVE do table.remove(work.active) end
    work.selected = entry
    ui.show("loot")
    startSelectedRoll()
end

-- Rolls on items in the bags (raider feedback 2026-10-18): Alt+click a bag
-- item, or /ledger roll <item link>. The item is in the roller's bags, so it
-- is an award held by them: an open one for that item is rolled, otherwise a
-- new held award is recorded first. The roll then runs like any later roll,
-- and the winner is the recipient at once.
local function mayStartRolls()
    if ns.mayEdit then return ns.mayEdit() end   -- the editors decide in a group (FR-RL-055)
    local raid, party = GetNumRaidMembers() or 0, GetNumPartyMembers() or 0
    if raid == 0 and party == 0 then return true end
    local method, partyMaster, raidMaster = GetLootMethod()
    if method == "master" then
        if raid > 0 and raidMaster and isPlayer(UnitName("raid" .. raidMaster)) then return true end
        if raid == 0 and partyMaster == 0 then return true end
    end
    if raid > 0 then return (IsRaidLeader() or IsRaidOfficer()) and true or false end
    return IsPartyLeader("player") and true or false
end

-- bagLink finds an item ID's link in the bags (for /ledger roll <itemID>).
local function bagLink(itemID)
    for bag = 0, NUM_BAG_SLOTS or 4 do
        for slot = 1, GetContainerNumSlots(bag) or 0 do
            local link = GetContainerItemLink(bag, slot)
            if itemIDFromLink(link) == itemID then return link end
        end
    end
end

local function rollBagItem(link)
    link = trim(link)
    if string.match(link, "^%d+$") then
        local found = bagLink(tonumber(link))
        if not found then
            say(string.format(L["item %s is not in your bags."], link))
            return
        end
        link = found
    end
    local itemID = itemIDFromLink(link)
    if not itemID then
        say(L["usage: /ledger roll <item link> (or Alt+click the item in your bags)"])
        return
    end
    if not mayStartRolls() then
        say(ns.deniedText and ns.deniedText() or L["only the master looter or the raid lead can start rolls."])
        return
    end
    ui.show("loot")
    for _, entry in ipairs(work.active) do
        if entry.later and entry.record and entry.record.itemID == itemID and entry.endsAt and not entry.winner then
            work.selected, work.editing = entry, nil
            ui.refresh()
            ui.status(string.format(L["%s is already being rolled."], entry.item))
            return
        end
    end
    local record
    for _, r in ipairs(ensureDatabase().history) do
        if r.itemID == itemID and saved.isOpenAward(r) and isPlayer(r.recipient) then
            record = r
            break
        end
    end
    record = record or recordAward({ item = link, rolls = {} }, playerName(), "held", true)
    startLaterRoll(record)
end
ns.rollBagItem = rollBagItem

if ContainerFrameItemButton_OnModifiedClick then
    hooksecurefunc("ContainerFrameItemButton_OnModifiedClick", function(self, button)
        if button ~= "LeftButton" or not IsAltKeyDown() or IsShiftKeyDown() or IsControlKeyDown() then return end
        rollBagItem(GetContainerItemLink(self:GetParent():GetID(), self:GetID()))
    end)
end

-- finishLaterRoll records the winner of a later roll: the winner becomes the
-- recipient at once, and chat tells them who currently holds the item.
finishLaterRoll = function(entry, recipient)
    local record = entry.record
    local holder = record.recipient
    local roll = findRoll(entry, recipient)
    record.rollLog = sortedRollLog(entry)
    record.rolls = table.getn(entry.rolls or {})
    record.roll, record.spec = roll and roll.value, roll and roll.kind
    record.low, record.high = roll and roll.low, roll and roll.high
    record.winner = field(recipient)
    record.confirmed, record.nobody = true, nil
    local how
    record.recipient, record.state = field(recipient), "manual"
    if lower(holder) ~= lower(recipient) then
        record.holder = holder
        how = string.format(L["pick it up from %s"], holder)
    end
    for index = table.getn(work.active), 1, -1 do
        if work.active[index] == entry then table.remove(work.active, index) end
    end
    if work.selected == entry then work.selected = nil end
    sharing.publish(record, true)
    announceAward({ item = record.item, recipient = record.winner, spec = record.spec }, how)
    if how then ui.status(string.format(L["Award #%d goes to %s (%s)."], record.id, record.winner, how))
    else ui.status(string.format(L["Award #%d recorded for %s."], record.id, record.winner)) end
    ui.refresh()
end

-- Actions on loot and awards. The window passes the name from its box; every
-- action returns true when it did something, so the window can clear the box.

-- handOut gives the selected loot item to `holder` as `state` ("given",
-- "parked", "disenchanted", "bank"): through the master-loot window when the
-- item is still in it (the GiveMasterLoot hook records it), else recorded by hand.
local function handOut(holder, state)
    local entry = selectedEntry()
    if not entry or entry.disenchanter then
        ui.status(L["Select a loot item first."])
        return false
    end
    if entry.later then
        -- An open item: a won roll goes to its winner; anything else changes
        -- its award directly (FR-RL-007).
        if state == "given" and entry.rollLog and entry.rollLog[1] then
            finishLaterRoll(entry, holder)
            return true
        end
        for index = table.getn(work.active), 1, -1 do
            if work.active[index] == entry then table.remove(work.active, index) end
        end
        if work.selected == entry then work.selected = nil end
        return roster.handOutRecord(entry.record, state, holder)
    end
    local slot = lootSlotOf(entry)
    if slot then
        local index = candidateIndex(holder)
        if not index then
            ui.status(string.format(L["%s cannot receive this item (not a master-loot candidate)."], holder))
            return false
        end
        if state ~= "given" then parkSlots[slot] = state end
        GiveMasterLoot(slot, index)
        return true
    end
    local record = recordAward(entry, holder, state == "given" and "manual" or state, true)
    announceAward(record)
    if state == "parked" then
        ui.status(string.format(L["Award #%d is open, held by %s until it is rolled."], record.id, holder))
    elseif NO_TALLY[state] then
        ui.status(string.format(L["Award #%d: %s (%s)."], record.id, stateLabels[state], holder))
    else
        ui.status(string.format(L["Award #%d recorded for %s."], record.id, holder))
    end
    ui.suggest(entry)   -- a bundle's next winner
    ui.refresh()
    return true
end

-- roster.handOutRecord hands out an open item without a roll (FR-RL-007):
-- to a player ("given"), for disenchanting or the bank, or parked with
-- another holder. Chat names the raider from whom to pick it up.
function roster.handOutRecord(record, state, name)
    if roster.denied() then return false end
    name = trim(name)
    if state == "disenchanted" and ensureDatabase().disenchanter then name = ensureDatabase().disenchanter end
    if name == "" then
        if state == "given" then
            ui.status(L["Choose or enter a recipient name."])
            return false
        end
        name = record.recipient or playerName()   -- it stays with whoever holds it
    end
    local holder = record.holder or record.recipient
    record.recipient = field(name)
    record.holder = (holder and lower(holder) ~= lower(name)) and field(holder) or nil
    record.state = (state == "given") and "manual" or state
    record.winner, record.roll, record.spec, record.low, record.high = nil, nil, nil, nil, nil
    record.confirmed, record.nobody = true, nil
    sharing.publish(record)
    announceAward(record)
    if state == "parked" then
        ui.status(string.format(L["Award #%d is open, held by %s until it is rolled."], record.id, record.recipient))
    elseif NO_TALLY[state] then
        ui.status(string.format(L["Award #%d: %s (%s)."], record.id, stateLabels[state], record.recipient))
    else
        ui.status(string.format(L["Award #%d recorded for %s."], record.id, record.recipient))
    end
    ui.refresh()
    return true
end

-- roster.giveSelected: GIVE + RECORD for the selected loot item.
function roster.giveSelected(name)
    if roster.denied() then return false end
    name = trim(name)
    if not selectedEntry() then
        ui.status(L["Select a loot roll before recording an award."])
        return false
    end
    if name == "" then
        ui.status(L["Choose or enter a recipient name."])
        return false
    end
    return handOut(name, "given")
end

-- roster.parkSelected / roster.giveAwaySelected: PARK, DE and BANK for the
-- selected loot item; without a name the item stays with you.
function roster.parkSelected(name)
    if roster.denied() then return false end
    name = trim(name)
    return handOut(name ~= "" and name or playerName(), "parked")
end

function roster.giveAwaySelected(state, name)
    if roster.denied() then return false end
    name = trim(name)
    -- The raid's disenchanter gets every DE item, whatever the box holds.
    if state == "disenchanted" and ensureDatabase().disenchanter then name = ensureDatabase().disenchanter end
    return handOut(name ~= "" and name or playerName(), state)
end

-- roster.parkRecord marks a recorded award as parked with `name` (else its
-- current holder) until it is rolled; an open award is rolled instead.
function roster.parkRecord(record, name)
    if roster.denied() then return false end
    if saved.isOpenAward(record) then
        startLaterRoll(record)
        return true
    end
    if record.state == "deleted" then
        ui.status(L["Restore the award before parking it."])
        return false
    end
    name = trim(name)
    record.recipient = field(name ~= "" and name or record.holder or record.recipient)
    record.holder = nil
    record.state, record.winner, record.spec, record.roll = "parked", nil, nil, nil
    record.low, record.high, record.confirmed = nil, nil, true
    sharing.publish(record)
    announceAward(record)
    ui.status(string.format(L["Award #%d is open, held by %s until it is rolled."], record.id, record.recipient))
    ui.refresh()
    return true
end

-- roster.addOpenItem adds raid loot RaidLedger never saw on a corpse (for
-- example tokens that reached a raider without a master-loot window) as an
-- open item held by `holder`, one copy per call (FR-RL-033). The text must be
-- a real item link; the stored link is the client's own when it knows the item.
function roster.addOpenItem(text, holder)
    if roster.denied() then return false end
    text = trim(text or "")
    local link = string.match(text, "^|c%x%x%x%x%x%x%x%x|Hitem:[%d:%-]+|h%[[^%]|]+%]|h|r$")
    local itemID = link and itemIDFromLink(link)
    if not itemID then
        ui.status(L["Shift-click an item into the item box first."])
        return false
    end
    link = select(2, GetItemInfo(itemID)) or link
    holder = trim(holder or "")
    if holder == "" then holder = playerName() end
    if not isPlayer(holder) and not sharing.inGroup(holder) then
        ui.status(string.format(L["%s is not in the raid."], field(holder)))
        return false
    end
    -- Keep the roster's spelling of a typed name ("bob" is Bob).
    for _, member in ipairs(roster.members()) do
        if lower(member.name) == lower(holder) then holder = member.name end
    end
    ns.addingByHand = "added"   -- the audit log marks it (FR-RL-075)
    local record = recordAward({ item = link, rolls = {} }, holder, "parked", true)
    ns.addingByHand = nil
    ui.status(string.format(L["Award #%d is open, held by %s until it is rolled."], record.id, record.recipient))
    ui.refresh()
    return true
end

-- roster.giveAwayRecord marks a recorded award for disenchanting or the bank.
function roster.giveAwayRecord(record, state, name)
    if roster.denied() then return false end
    name = trim(name)
    record.recipient = field(name ~= "" and name or record.recipient)
    record.state, record.winner, record.confirmed = state, nil, true
    record.roll, record.spec, record.low, record.high = nil, nil, nil, nil
    sharing.publish(record)
    announceAward(record)
    ui.status(string.format(L["Award #%d: %s (%s)."], record.id, stateLabels[state], record.recipient))
    ui.refresh()
    return true
end

-- roster.changeRecipient gives a recorded (or removed) award to `name`.
function roster.changeRecipient(record, name)
    name = trim(name)
    if name == "" then
        ui.status(L["Enter the new recipient's name."])
        return false
    end
    return setRecipient(record, name, nil, saved.raidOf(record)) and true or false
end

-- roster.kindName: "main spec", "enhanced", "focus roll", "off spec", "no tally".
function roster.kindName(spec, low)
    if roster.kindOf(spec, low) == "enh" then return L["enhanced"] end
    return spec and (SPEC_NAMES[spec] or spec) or L["no tally"]
end

-- roster.setSpec: what an award counts as (FR-RL-079): "ms", "enh" with
-- `points`, "fr", "os" or "none". Main spec takes the points of an enhanced roll
-- off, enhanced adds them; the other kinds keep the roll as it was rolled.
function roster.setSpec(record, spec, points)
    if roster.denied() then return false end
    local low = record.low or 1
    if spec == "enh" or (spec == "ms" and low > 1 and low <= 51) then
        local add = spec == "enh" and points or 0
        record.roll = record.roll and record.roll - (low - 1) + add
        record.low, record.high = 1 + add, 100 + add
    end
    record.spec = (spec == "enh" and "ms") or (spec ~= "none" and spec) or nil
    sharing.publish(record)
    ui.status(string.format(L["award #%d counts for %s."], record.id, roster.kindName(record.spec, record.low)))
    ui.refresh()
    return true
end

Ledger:RegisterEvent("PLAYER_LOGIN")
Ledger:RegisterEvent("LOOT_OPENED")
Ledger:RegisterEvent("LOOT_CLOSED")
Ledger:RegisterEvent("CHAT_MSG_SYSTEM")
Ledger:RegisterEvent("CHAT_MSG_LOOT")
Ledger:RegisterEvent("RAID_ROSTER_UPDATE")
Ledger:RegisterEvent("PARTY_MEMBERS_CHANGED")
Ledger:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
Ledger:RegisterEvent("CHAT_MSG_ADDON")
Ledger:RegisterEvent("PLAYER_ENTERING_WORLD")
Ledger:RegisterEvent("UPDATE_INSTANCE_INFO")
Ledger:SetScript("OnEvent", function(self, event, ...)
    if event == "COMBAT_LOG_EVENT_UNFILTERED" then
        local _, subEvent, _, _, _, destGUID, destName = ...
        if subEvent == "UNIT_DIED" then
            local npc = npcFromGUID(destGUID)
            if npc then lastKill = { guid = destGUID, npc = npc, name = destName } end
        end
    elseif event == "PLAYER_LOGIN" then
        ensureDatabase()
        syncAt = GetTime() + 8
        ui.refresh()
    elseif event == "LOOT_OPENED" then
        captureMasterLoot()
        if ns.rules then ns.rules.onLootOpened() end   -- FR-RL-038
        ui.refresh()
        ui.showMasterLoot()
    elseif event == "LOOT_CLOSED" then
        lootSlots, handedSlots, pendingHandouts = {}, {}, {}
        windowKey, windowNpc = nil, nil
        if ns.rules then ns.rules.onLootClosed() end
        ui.hideMasterLoot()
        ui.refresh()
    elseif event == "CHAT_MSG_SYSTEM" then
        -- The first boss kill binds the player: ask for the lock's ID (FR-RL-077).
        if INSTANCE_SAVED and ... == INSTANCE_SAVED then RequestRaidInfo() end
        recordRoll(...)
    elseif event == "PLAYER_ENTERING_WORLD" then
        saved.instance.here = nil
        if select(2, IsInInstance()) == "raid" then RequestRaidInfo() end
    elseif event == "UPDATE_INSTANCE_INFO" then
        saved.instance.update()
    elseif event == "CHAT_MSG_LOOT" then
        onLootMessage(...)
    elseif event == "CHAT_MSG_ADDON" then
        sharing.onAddonMessage(...)
    else
        -- New raiders bring their wishlists; ask once the group has settled.
        local size = math.max(GetNumRaidMembers() or 0, GetNumPartyMembers() or 0)
        if size > groupSize and not syncAt then wishAskAt = GetTime() + 5 end
        -- Invited long after the login: ask for the raid's awards too (FR-RL-080).
        if size > 0 and groupSize == 0 and not syncAt then ns.catchUp.joined() end
        groupSize = size
        ns.currentRaid.look()
        ui.refresh()
    end
end)
-- Timers run on a separate, always-shown frame: WoW only fires OnUpdate for
-- visible frames, so hiding the ledger must not freeze a running roll.
local ticker = CreateFrame("Frame")
local tickElapsed = 0
ticker:SetScript("OnUpdate", function(_, elapsed)
    tickElapsed = tickElapsed + elapsed
    if tickElapsed >= 0.25 then
        tickElapsed = 0
        if LootFrame and LootFrame:IsShown() and captureMasterLoot() then
            ui.refresh()
            ui.refreshMasterLoot()
        end
        -- Rules and the collector act once the candidates have arrived (FR-RL-038/048).
        if LootFrame and LootFrame:IsShown() and ns.rules then ns.rules.onLootOpened() end
        updateRollTimers()
        sharing.shareOpenItems()
        -- Shared ledger: at most four addon messages per second.
        local channel = sharing.groupChannel()
        if channel then
            work.groupSeenAt = GetTime()
            if sharing.outbox[1] then SendAddonMessage(sharing.SYNC_PREFIX, table.remove(sharing.outbox, 1), channel) end
        elseif sharing.outbox[1] then
            local waited = not work.groupSeenAt or GetTime() - work.groupSeenAt >= sharing.GROUP_GAP
            for i = table.getn(sharing.outbox), 1, -1 do
                -- A roll start is worthless later: its time runs out meanwhile.
                if waited or string.sub(sharing.outbox[i], 1, 2) == "S;" then table.remove(sharing.outbox, i) end
            end
        end
        ns.catchUp.tick()
        ns.currentRaid.tick()
        if syncAt and GetTime() >= syncAt then
            syncAt = nil
            if sharing.groupChannel() then
                sharing.requestSync()
                sharing.requestWishlists()
            end
        end
        if wishAskAt and GetTime() >= wishAskAt then
            wishAskAt = nil
            if sharing.groupChannel() then sharing.requestWishlists() end
        end
    end
end)

-- roster.clearActive discards unfinished loot work, including open awards.
function roster.clearActive()
    for i = table.getn(work.active), 1, -1 do table.remove(work.active, i) end
    local history = ensureDatabase().history
    for i = table.getn(history), 1, -1 do
        if saved.isOpenAward(history[i]) then table.remove(history, i) end
    end
    work.selected = nil
    drops, lootSlots, pendingHandouts = {}, {}, {}
    ui.refresh()
end

-- roster.setTimers sets the roll and tie-break lengths for new rolls (nil keeps
-- one, "reset" both); false when a length is outside its limits.
function roster.setTimers(roll, tie)
    local db = ensureDatabase()
    if roll == "reset" then
        db.rollSeconds, db.tieSeconds = nil, nil
        return true
    end
    if (roll and (roll ~= math.floor(roll) or roll < ROLL_LIMITS[1] or roll > ROLL_LIMITS[2]))
        or (tie and (tie ~= math.floor(tie) or tie < TIE_LIMITS[1] or tie > TIE_LIMITS[2])) then
        return false
    end
    if roll then db.rollSeconds = roll ~= ROLL_SECONDS and roll or nil end
    if tie then db.tieSeconds = tie ~= TIE_SECONDS and tie or nil end
    return true
end

-- Shared helpers for the window (UI.lua and the tabs), Raid.lua and Access.lua.
ns.ensureDatabase, ns.say, ns.field, ns.trim, ns.lower = ensureDatabase, say, field, trim, lower
ns.playerName, ns.isPlayer, ns.patternFromFormat = playerName, isPlayer, patternFromFormat
ns.setStatus = function(text) ui.status(text) end
ns.raidID = function() return ensureDatabase().raidID end

ns.historyCount = function() return table.getn(ensureDatabase().history) end
ns.members = roster.members
ns.commands = {}   -- chat commands of the other files: /ledger <name> ...
ns.help = {}

-- Item rules (FR-RL-038, Rules.lua) read the open loot window's slots.
ns.ruleHooks = {
    slots = function() return lootSlots end,
    announce = function(text) announce(text) end,   -- the group's chat (FR-RL-065)
    candidateIndex = candidateIndex,
    pending = function(slot) return pendingHandouts[slot] or handedSlots[slot] end,
    -- The collector (FR-RL-065): the next hand-out of `slot` is parked, an open item.
    park = function(slot) parkSlots[slot] = "parked" end,
    -- The server sends the master-loot candidates after LOOT_OPENED (live, 2026-12-02).
    hasCandidates = function()
        for i = 1, 40 do
            if GetMasterLootCandidate(i) then return true end
        end
        return false
    end,
    -- One hand-out at a time: busy while one waits for its answer (FR-RL-065).
    busy = function(seconds)
        for _, pending in pairs(pendingHandouts) do
            if GetTime() - (pending.at or 0) < seconds then return true end
        end
        return false
    end,
    drop = function(slot) pendingHandouts[slot] = nil end,   -- an unanswered hand-out, tried again
    isMasterLooter = function()
        local method, partyLooter = GetLootMethod()
        return method == "master" and partyLooter == 0
    end,
}

-- Test mode (FR-RL-041, TestMode.lua): the current raid's data is put aside
-- while it runs and comes back unchanged; test awards count on from the real
-- award numbers, which come back afterwards too.
local TEST_KEYS = { "history", "nextID", "session", "startedAt", "tallyAdjust", "disenchanter", "modules", "log" }
ns.testHooks = {
    applyRoll = function(name, value, lo, hi) roster.applyRoll(name, value, lo, hi) end,
    rolling = function() return rollingEntry() end,
    swap = function(on)
        local db = ensureDatabase()
        for i = table.getn(work.active), 1, -1 do table.remove(work.active, i) end
        work.selected, work.editing, saved.shown = nil, nil, nil
        drops, lootSlots, pendingHandouts = {}, {}, {}
        roster.lastRolled = nil   -- a late /rnd must never reach a test item, nor a test /rnd a real one (FR-RL-034)
        if on then
            roster.testBackup = {}
            for _, key in ipairs(TEST_KEYS) do roster.testBackup[key] = db[key] end
            db.history, db.session, db.startedAt, db.tallyAdjust, db.disenchanter = {}, nil, nil, {}, nil
            db.modules = {}   -- the modules' data too (FR-RL-060)
            db.log = nil      -- and the audit log (FR-RL-075)
        elseif roster.testBackup then
            for _, key in ipairs(TEST_KEYS) do db[key] = roster.testBackup[key] end
            roster.testBackup = nil
        end
        ui.refresh()
    end,
    addItem = function(link)
        local entry = { item = link, rolls = {}, test = true, lootedAt = ns.lootTime.now() }
        table.insert(work.active, entry)
        if not selectedEntry() then work.selected = entry end
        ui.refresh()
        return entry
    end,
}

-- ns.core: what the window reads and does. State stays here; the window only
-- draws it and passes names typed or clicked.
ns.core = {
    raidLine = function() return saved.raidLine() end,
    roster = roster, L = L, SPEC_NAMES = SPEC_NAMES, stateLabels = stateLabels, NO_TALLY = NO_TALLY,
    ROLL_LIMITS = ROLL_LIMITS, TIE_LIMITS = TIE_LIMITS, MAX_ACTIVE = MAX_ACTIVE, EXPORT_FORMAT = EXPORT_FORMAT,
    active = function() return work.active end,
    history = function() return ensureDatabase().history end,
    selectedEntry = selectedEntry,
    editing = function() return work.editing end,
    select = function(entry) work.selected = entry end,
    edit = function(record) work.editing = record end,
    openRecords = openRecords, lootSlotOf = lootSlotOf, activeRollCount = activeRollCount,
    isMasterLooter = function()
        local method, partyLooter = GetLootMethod()
        return method == "master" and partyLooter == 0
    end,
    sortedRollLog = sortedRollLog, isToken = isToken,
    rollLabel = rollLabel, itemCount = itemCount, ranksAbove = ranksAbove, winningRoll = winningRoll,
    wishersOf = wishlists.wishersOf, wishOf = wishlists.wishOf, knowsWishlists = wishlists.known,
   
    itemIDFromLink = itemIDFromLink, isActive = isActive,
    rollSeconds = rollSeconds, tieSeconds = tieSeconds,
    startRoll = function(free) if free then startFreeRoll() else startSelectedRoll() end end,
    startLaterRoll = function(record) if not roster.denied() then startLaterRoll(record) end end,
    startLaterBundle = function(records) if not roster.denied() then startLaterBundle(records) end end,
    isBindOnEquip = isBindOnEquip,
    deleteRecord = deleteRecord,
    newRaid = function() saved.startNewRaid() end,
    -- Raid history (HistoryTab.lua); the awards tab shows `shownRaid`.
    raids = function() return ensureDatabase().raids end,
    current = function() return ensureDatabase() end,
    shownRaid = function()
        local raid = saved.shown
        if raid then
            for _, other in ipairs(ensureDatabase().raids) do
                if other == raid then return raid end
            end
            saved.shown = nil
        end
        return ensureDatabase()
    end,
    showRaid = function(raid) saved.shown = raid work.editing = nil end,
   
    askReopen = function(raid)
        if roster.denied() then return end
        if ns.testMode then return say(L["not in test mode: end it first (/ledger test off)."]) end
        StaticPopup_Show("RAIDLEDGER_REOPEN_RAID", saved.label(raid), nil, raid)
    end,
    askDelete = function(raid)
        if ns.testMode then return say(L["not in test mode: end it first (/ledger test off)."]) end
        StaticPopup_Show("RAIDLEDGER_DELETE_RAID", saved.label(raid), nil, raid)
    end,
    -- shareRaid sends a saved raid's awards and logs, marked "2" (FR-RL-030).
    shareRaid = function(raid)
        if not sharing.groupChannel() then
            say(L["not in a group: nothing to share."])
            return 0
        end
        local count = 0
        for i = table.getn(raid.history), 1, -1 do
            local record = raid.history[i]
            record.origin = record.origin or playerName()
            sharing.queue(sharing.encodeRecord(record, raid.session, "2"))
            for _, message in ipairs(sharing.encodeLog(record, raid.session)) do sharing.queue(message) end
            count = count + 1
        end
        say(string.format(L["sharing the raid of %s: %d awards, about %d seconds."], saved.label(raid), count,
            math.ceil(table.getn(sharing.outbox) / 4)))
        return count
    end,
    -- Shared awards of items this client had not cached yet (item 50667 in the
    -- raid of 2026-10-19) get their link once the item is known.
    refreshLinks = function()
        for _, record in ipairs(ensureDatabase().history) do
            if string.sub(record.item or "", 1, 5) == "item:" then
                record.item = select(2, GetItemInfo(record.itemID or 0)) or record.item
            end
        end
    end,
    sync = function()
        if not sharing.groupChannel() then
            say(L["not in a group: nothing to sync."])
            return
        end
        roster.syncAskedAt, roster.offeredRaids = GetTime(), {}
        ns.currentRaid.sync()
        say(L["asked the group's ledgers for this raid's awards."])
    end,
    export = function(raid)
        if ns.testMode then return nil end   -- FR-RL-041: test awards never reach the website
        local db = ensureDatabase()
        raid = raid or db
        if table.getn(raid.history) == 0 then return nil end
        return buildExport(raid.raidID or 0, raid == db and playerName() or raid.recorder or playerName(), raid.startedAt,
            time(), raid.history)
    end,
}

-- What the parts split off this file need from it (they load after it).
ns.ledger = {
    NO_TALLY = NO_TALLY, ensureDatabase = ensureDatabase, field = field, isPlayer = isPlayer, isToken = isToken,
    itemIDFromLink = itemIDFromLink, lower = lower, playerName = playerName, rollKind = rollKind,
    roster = roster, saved = saved, say = say, scanTip = scanTip, sharing = sharing, trim = trim,
    wishlists = wishlists,
}

local HELP = {
    L["/ledger - show or hide the ledger"],
    L["/ledger start - start a %d s /rnd roll for the selected item"],
    L["/ledger timer [seconds] [tie-break seconds] - roll lengths for new rolls; /ledger timer reset"],
    L["/ledger free - post the selected item again: free BoE roll for any character (/rnd 100)"],
    L["/ledger roll <item link or ID> - roll an item from your bags (or Alt+click it in your bags)"],
    L["/ledger set <#> [name] - change the recipient of award #, or to your target"],
    L["/ledger del <#> - remove award # (exported as deleted)"],
    L["/ledger spec <#> ms|fr|os|none|enh <0-50> - set which tally award # counts for"],
    L["/ledger pass <name> - the player passes: the next-best roll wins"],
    L["/ledger count <name> ms|fr|os|none|allow|enh <0-50> - change how a roll on the selected item counts (allow: a late roll)"],
    L["/ledger tally - items per player this raid (main spec / off spec)"],
    L["/ledger deroll - roll the raid's disenchanter (/rnd 100); DE then gives items to them"],
    L["/ledger de <name> - make <name> the raid's disenchanter without a roll"],
    L["/ledger raid <id> - set the website raid ID"],
    L["/ledger export - show the website export"],
    L["/ledger sync - ask the group's other ledgers for this raid's awards"],
    L["/ledger newraid (or CLEAR) - start the next raid, the last one is kept under HISTORY; add confirm to skip the question"],
    L["/ledger keep <number> - how many finished raids HISTORY keeps"],
    L["/ledger clear - drop all active rolls;  /ledger reset - the window back to the middle, normal size and scale"],
}

SLASH_RAIDLEDGER1 = "/ledger"
SLASH_RAIDLEDGER2 = "/raidledger"
SlashCmdList["RAIDLEDGER"] = function(message)
    local command, rest = trim(message):match("^(%S*)%s*(.-)$")
    command = string.lower(command or "")
    if command == "reset" then
        ui.resetPosition()
    elseif command == "clear" then
        roster.clearActive()
    elseif command == "start" then
        startSelectedRoll()
    elseif command == "roll" then
        rollBagItem(rest)
    elseif command == "free" then
        startFreeRoll()
    elseif command == "deroll" then
        roster.startDisenchanterRoll()
    elseif command == "de" then
        roster.setDisenchanter(rest)
    elseif command == "pass" then
        local name = rest:match("^(%S+)$")
        if name then roster.apply(name, "pass") else say(L["usage: /ledger pass <name>"]) end
    elseif command == "count" then
        local name, how, points = rest:match("^(%S+)%s+(%a+)%s*(%d*)$")
        how, points = how and string.lower(how), tonumber(points)
        if name and (how == "ms" or how == "fr" or how == "os" or how == "none" or how == "allow") and not points then
            roster.apply(name, how)
        elseif name and how == "enh" and points and points <= 50 then
            roster.apply(name, "enh", points)
        else
            say(L["usage: /ledger count <name> ms|fr|os|none|allow|enh <0-50>"])
        end
    elseif command == "timer" then
        -- /ledger timer [roll] [tie], /ledger timer tie <s>, /ledger timer reset.
        -- Applies to rolls started afterwards; a running roll keeps its time.
        local db = ensureDatabase()
        local args = {}
        for word in string.gmatch(string.lower(rest), "%S+") do table.insert(args, word) end
        local roll, tie
        if args[1] == "reset" and not args[2] then
            db.rollSeconds, db.tieSeconds = nil, nil
        elseif args[1] == "tie" and args[2] and not args[3] then
            tie = tonumber(args[2])
            if not tie then args.bad = true end
        elseif args[1] then
            roll, tie = tonumber(args[1]), args[2] and tonumber(args[2])
            if not roll or (args[2] and not tie) or args[3] then args.bad = true end
        end
        if args.bad or (roll and (roll ~= math.floor(roll) or roll < ROLL_LIMITS[1] or roll > ROLL_LIMITS[2]))
            or (tie and (tie ~= math.floor(tie) or tie < TIE_LIMITS[1] or tie > TIE_LIMITS[2])) then
            say(string.format(L["usage: /ledger timer [seconds] [tie-break seconds] (roll %d-%d, tie-break %d-%d), or /ledger timer reset"],
                ROLL_LIMITS[1], ROLL_LIMITS[2], TIE_LIMITS[1], TIE_LIMITS[2]))
        else
            if roll then db.rollSeconds = roll ~= ROLL_SECONDS and roll or nil end
            if tie then db.tieSeconds = tie ~= TIE_SECONDS and tie or nil end
            say(string.format(L["roll timer: %d seconds, tie-break: %d seconds."], rollSeconds(), tieSeconds()))
        end
    elseif command == "set" then
        if roster.denied() then return end
        local id, origin, name = saved.number(rest)
        local record = id and saved.pick(id, origin)
        if record then setRecipient(record, name) elseif not id then say(L["usage: /ledger set <#> [name]"]) end
    elseif command == "del" then
        if roster.denied() then return end
        local id, origin, more = saved.number(rest)
        local record = id and more == "" and saved.pick(id, origin)
        if record then deleteRecord(record) elseif not id or more ~= "" then say(L["usage: /ledger del <#>"]) end
    elseif command == "spec" then
        if roster.denied() then return end
        local id, origin, kind = saved.number(rest)
        local spec, points = string.match(kind or "", "^(%a+)%s*(%d*)$")
        spec, points = spec and string.lower(spec), tonumber(points)
        if not spec or ((spec ~= "ms" and spec ~= "fr" and spec ~= "os" and spec ~= "none") or points)
            and not (spec == "enh" and points and points <= 50) then
            say(L["usage: /ledger spec <#> ms|fr|os|none|enh <0-50>"])
        else
            local record = saved.pick(id, origin)
            if not record then return end
            roster.setSpec(record, spec, points)
            say(string.format(L["award #%d counts for %s."], record.id, roster.kindName(record.spec, record.low)))
        end
    elseif command == "sync" then
        ns.core.sync()
    elseif command == "tally" then
        -- Two separate lists: items, then tokens.
        for _, tokens in ipairs({ false, true }) do
            local names, counts = {}, saved.tallies(tokens)
            local known = {}
            for _, record in ipairs(ensureDatabase().history) do
                table.insert(known, (record.state == "held" and record.winner) or record.recipient)
            end
            for _, fix in pairs(roster.adjustments()) do table.insert(known, fix.name) end   -- corrected only
            for _, name in ipairs(known) do
                if counts[lower(name)] and not names[lower(name)] then
                    names[lower(name)] = true
                    table.insert(names, name)
                end
            end
            table.sort(names, function(a, b) return lower(a) < lower(b) end)
            if tokens and table.getn(names) > 0 then say(L["tokens this raid:"]) end
            if not tokens and table.getn(names) == 0 then say(L["no items counted this raid yet."]) end
            for _, name in ipairs(names) do
                say(string.format(L["%s: %d main spec, %d off spec%s"], name, saved.tallyOf(counts, name, "ms"),
                    saved.tallyOf(counts, name, "os"), tokens and L[" (tokens)"] or ""))
            end
        end
    elseif command == "raid" then
        local id = rest:match("^(%d+)$")
        if id then
            saved.setRaidID(id)
            say(string.format(L["raid ID %s."], id))
        else
            say(L["usage: /ledger raid <id>"])
        end
    elseif command == "export" then
        ui.show("export")
    elseif command == "keep" then
        if saved.setKeep(rest) then say(string.format(L["HISTORY keeps the last %d raids."], saved.keep()))
        else say(L["usage: /ledger keep <number> (at least 1)"]) end
    elseif command == "newraid" then
        if string.lower(rest) == "confirm" then saved.startNewRaid() else saved.askNewRaid() end
    elseif command == "" or command == "toggle" then
        ui.toggle()
    elseif ns.commands[command] then
        ns.commands[command](rest)
    else
        for _, line in ipairs(HELP) do say(string.format(line, rollSeconds())) end
        for _, line in ipairs(ns.help) do say(line) end
    end
end

