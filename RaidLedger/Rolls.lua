-- RaidLedger's rolls: which /rnd counts in which roll mode, starting and ending
-- a roll, tie-breaks, late and corrected rolls, the disenchanter's roll and
-- rolls for items already handed out. Split off RaidLedger.lua (wow-addons#60).
local _, ns = ...
local L = ns.L
local ui, work = ns.ui, ns.work
local ledger = ns.ledger   -- what RaidLedger.lua offers
local raidRolls, roster, saved, sharing = ledger.raidRolls, ledger.roster, ledger.saved, ledger.sharing
local FOCUS_ROLLS, MAX_ACTIVE, ROLL_LIMITS = ledger.FOCUS_ROLLS, ledger.MAX_ACTIVE, ledger.ROLL_LIMITS
local ROLL_MODES, ROLL_SECONDS, SPEC_NAMES = ledger.ROLL_MODES, ledger.ROLL_SECONDS, ledger.SPEC_NAMES
local TIE_LIMITS, TIE_SECONDS, announce = ledger.TIE_LIMITS, ledger.TIE_SECONDS, ledger.announce
local announceAward, ensureDatabase, field = ledger.announceAward, ledger.ensureDatabase, ledger.field
local isBindOnEquip, isPlayer, isToken = ledger.isBindOnEquip, ledger.isPlayer, ledger.isToken
local itemIDFromLink, lower, patternFromFormat = ledger.itemIDFromLink, ledger.lower, ledger.patternFromFormat
local playerName, recordAward, say = ledger.playerName, ledger.recordAward, ledger.say
local selectedEntry, setRecipient, trim = ledger.selectedEntry, ledger.setRecipient, ledger.trim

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

-- ranksAbove orders counted rolls: main spec first, then the fewest items, then
-- the highest roll.
local KIND_RANK = { fr = 3, ms = 2, os = 1 }   -- a focus roll beats main spec (FR-RL-073)
local function ranksAbove(a, b)
    if a.kind ~= b.kind then return (KIND_RANK[a.kind] or 0) > (KIND_RANK[b.kind] or 0) end
    if (a.tally or 0) ~= (b.tally or 0) then return (a.tally or 0) < (b.tally or 0) end
    return a.value > b.value
end

local function rollSeconds() return ensureDatabase().rollSeconds or ROLL_SECONDS end
local function tieSeconds() return ensureDatabase().tieSeconds or TIE_SECONDS end

-- reminders: the seconds left at which a roll of this length is announced
-- again - half and a quarter of its time, rounded to whole seconds.
local function reminders(seconds)
    return { math.floor(seconds / 2 + 0.5), math.floor(seconds / 4 + 0.5) }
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

local function findRoll(entry, name)
    -- A bundle's winners from before a tie-break are not in its latest rolls.
    for _, r in ipairs(entry.winners or {}) do
        if lower(r.name) == lower(name) then return r end
    end
    for _, r in ipairs(entry.rolls or {}) do
        if lower(r.name) == lower(name) then return r end
    end
end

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

local function activeRollCount(entry)
    return table.getn(entry.rolls)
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

-- winningRoll is the top counted roll of the last round in a sorted roll log.
local function winningRoll(log)
    local best
    for _, r in ipairs(log) do
        if not r.note and (not best or r.round > best.round) then best = r end
    end
    return best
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
    if entry.later then raidRolls.finishLaterRoll(entry, best.name) end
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
local function finishLaterRoll(entry, recipient)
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

-- What the other files use of this one.
raidRolls.findRoll, raidRolls.finishLaterRoll = findRoll, finishLaterRoll
raidRolls.recordRoll, raidRolls.rollBagItem, raidRolls.rollKind = recordRoll, rollBagItem, rollKind
raidRolls.rollSeconds, raidRolls.rollingEntry = rollSeconds, rollingEntry
raidRolls.sortedRollLog, raidRolls.startFreeRoll = sortedRollLog, startFreeRoll
raidRolls.startLaterBundle, raidRolls.startLaterRoll = startLaterBundle, startLaterRoll
raidRolls.startSelectedRoll, raidRolls.tieSeconds = startSelectedRoll, tieSeconds
raidRolls.updateRollTimers = updateRollTimers
ns.core.activeRollCount = activeRollCount
ns.core.sortedRollLog = sortedRollLog
ns.core.rollLabel = rollLabel
ns.core.itemCount = itemCount
ns.core.ranksAbove = ranksAbove
ns.core.winningRoll = winningRoll
ns.core.isActive = isActive
ns.core.rollSeconds = rollSeconds
ns.core.tieSeconds = tieSeconds
