-- RaidLedger's raid history and tallies: the finished raids kept under HISTORY
-- (FR-RL-023 to FR-RL-028), starting, reopening and deleting a raid, the raid
-- instance's lock (FR-RL-077), and what every player got so far, with the
-- corrections made by hand. Split off RaidLedger.lua (wow-addons#60).
local _, ns = ...
local L = ns.L
local ui, work = ns.ui, ns.work
local ledger = ns.ledger   -- what RaidLedger.lua offers
local roster, saved = ledger.roster, ledger.saved
local NO_TALLY, acceptSession, currentSession = ledger.NO_TALLY, ledger.acceptSession, ledger.currentSession
local ensureDatabase, field, groupChannel = ledger.ensureDatabase, ledger.field, ledger.groupChannel
local isToken, lower, outbox, playerName = ledger.isToken, ledger.lower, ledger.outbox, ledger.playerName
local queue, receivedName, requestSync, say = ledger.queue, ledger.receivedName, ledger.requestSync, ledger.say
local sessionStart, trim = ledger.sessionStart, ledger.trim

function saved.keep() return ensureDatabase().keepRaids or saved.DEFAULT_KEEP end

-- saved.recorderOf reads who started a raid from its key ("Name-<time>").
function saved.recorderOf(session)
    return string.match(session or "", "^(.-)%-%d+$")
end

function saved.find(session)
    for _, raid in ipairs(ensureDatabase().raids) do
        if raid.session == session then return raid end
    end
end

-- saved.raidOf: the raid (current or saved) an award belongs to.
function saved.raidOf(record)
    local db = ensureDatabase()
    for _, r in ipairs(db.history) do
        if r == record then return db end
    end
    for _, raid in ipairs(db.raids) do
        for _, r in ipairs(raid.history) do
            if r == record then return raid end
        end
    end
    return db
end

-- saved.time: when a raid started, from its first award or its key.
function saved.time(raid)
    return raid.startedAt or tonumber(string.match(raid.session or "", "%-(%d+)$")) or 0
end

-- saved.insert adds a raid in date order, newest first.
function saved.insert(raid)
    local raids = ensureDatabase().raids
    local position = table.getn(raids) + 1
    for i, other in ipairs(raids) do
        if saved.time(other) < saved.time(raid) then position = i break end
    end
    table.insert(raids, position, raid)
end

-- saved.trim drops the oldest raids beyond the number the player keeps.
function saved.trim()
    local raids = ensureDatabase().raids
    while table.getn(raids) > saved.keep() do table.remove(raids) end
end

-- saved.close keeps the current raid as a saved raid, when it holds anything.
function saved.close(by)
    local db = ensureDatabase()
    local hasTally = next(db.tallyAdjust or {}) ~= nil
    if table.getn(db.history) == 0 and not hasTally then return end
    local session = db.session or (field(playerName()) .. "-" .. time())
    table.insert(db.raids, 1, { session = session, recorder = saved.recorderOf(session) or playerName(),
        history = db.history, startedAt = db.startedAt, raidID = db.raidID, disenchanter = db.disenchanter,
        tallyAdjust = db.tallyAdjust or {}, trades = db.trades, log = db.log, rollMode = db.rollMode,
        looter = db.looter, lastLooter = db.lastLooter,   -- the raid's master looter (FR-RL-086)
        closedAt = time(), instance = db.instance, closedBy = by })   -- who reset it (FR-RL-083)
    saved.trim()
end

-- saved.pick: the current raid's award that a command names as "<#>" or
-- "<#>@<recorder>" (FR-RL-081). Every ledger numbers its own awards, so a
-- number may be there twice; then it lists them and picks none.
function saved.pick(id, origin)
    local found = {}
    for _, record in ipairs(ensureDatabase().history) do
        if record.id == tonumber(id)
            and (not origin or lower(record.origin or playerName()) == lower(origin)) then
            table.insert(found, record)
        end
    end
    if table.getn(found) == 1 then return found[1] end
    if not found[1] then
        say(string.format(L["no award #%s."], id .. (origin and "@" .. origin or "")))
        return nil
    end
    say(string.format(L["award #%d exists %d times. Write which one you mean:"], id, table.getn(found)))
    for _, record in ipairs(found) do
        say(string.format("%d@%s  %s -> %s", record.id, record.origin or playerName(), record.item or "?",
            record.recipient or "?"))
    end
end

-- saved.number splits "1 Bob" and "1@Anna Bob" into number, recorder, rest.
function saved.number(text)
    local id, rest = string.match(text, "^#?(%d+)(.*)$")
    if not id then return nil end
    local origin, after = string.match(rest, "^@(%S+)(.*)$")
    return id, origin, trim(after or rest)
end

-- tallies counts this raid's awards per player and spec ({ ms = n, os = n }),
-- keyed by lower-case name. Items and tokens (Weiheabzeichen) are separate
-- lists: tallies() counts items, tallies(true) tokens. Removed awards and
-- awards without a spec (handed out without a roll) do not count; a held item
-- counts for its winner. Items already won in the roll list but not handed
-- out yet count for their winners too (raid of 2026-10-19: loot stayed on the
-- corpse while it was rolled, and the next roll said "0 items so far"), except
-- the entry `except` that is being decided.
local function tallies(tokens, except, raid)
    local db = ensureDatabase()
    raid = raid or db
    local counts = {}
    local function add(name, spec)
        local key = lower(name)
        counts[key] = counts[key] or { ms = 0, os = 0 }
        counts[key][spec] = counts[key][spec] + 1
    end
    for _, r in ipairs(raid.history) do
        if (r.spec == "ms" or r.spec == "os") and r.state ~= "deleted" and not NO_TALLY[r.state]
            and (r.token and true or false) == (tokens and true or false) then
            add((r.state == "held" and r.winner) or r.recipient, r.spec)
        end
    end
    for _, entry in ipairs(raid == db and work.active or {}) do
        if entry ~= except and not entry.free and (isToken(entry.item) and true or false) == (tokens and true or false) then
            for _, w in ipairs(entry.winners or { entry.winner }) do
                if w.kind == "ms" or w.kind == "os" then add(w.name, w.kind) end
            end
        end
    end
    -- Corrections by hand (the tally tab) on top; a tally never drops below 0.
    for key, fix in pairs(raid.tallyAdjust or {}) do
        local ms, os = fix[tokens and "tms" or "ms"] or 0, fix[tokens and "tos" or "os"] or 0
        if ms ~= 0 or os ~= 0 then
            counts[key] = counts[key] or { ms = 0, os = 0 }
            counts[key].ms = math.max(0, counts[key].ms + ms)
            counts[key].os = math.max(0, counts[key].os + os)
        end
    end
    return counts
end

-- isOpenAward: an item handed out only to be held until it is rolled - parked
-- with a raider (unique items) or kept by the master looter without a roll.
local function isOpenAward(r)
    return r.state == "parked" or (r.state == "held" and not r.winner and not r.spec)
end

local function tallyOf(counts, name, kind)
    local entry = counts[lower(name)]
    return entry and entry[kind] or 0
end

local function summaryLine(name)
    local items, tokens = tallies(), tallies(true)
    local focus = ns.core.focusCount(name)
    return string.format(L["%s this raid: items %d MS / %d OS, tokens %d MS / %d OS"], name,
        tallyOf(items, name, "ms"), tallyOf(items, name, "os"), tallyOf(tokens, name, "ms"), tallyOf(tokens, name, "os"))
        .. (focus > 0 and string.format(L[", focus %d"], focus) or "")   -- FR-RL-079
end
-- roster.focusCount: the focus awards SPIELER shows for `name` in `raid` (this
-- raid by default), rolled or set by hand, items and tokens, with the
-- corrections. Nothing ranks by it (FR-RL-079).
function roster.focusCount(name, raid)
    local db = ensureDatabase()
    raid = raid or db
    local key, n = lower(name), 0
    for _, r in ipairs(raid.history) do
        if r.spec == "fr" and r.state ~= "deleted" and not NO_TALLY[r.state]
            and lower((r.state == "held" and r.winner) or r.recipient or "") == key then n = n + 1 end
    end
    for _, entry in ipairs(raid == db and work.active or {}) do
        for _, w in ipairs(entry.winners or { entry.winner }) do
            if w.kind == "fr" and lower(w.name) == key then n = n + 1 end
        end
    end
    local fix = (raid.tallyAdjust or {})[key]
    return math.max(0, n + (fix and fix.fr or 0))
end
-- roster.showsFocus: whether `raid` rolls focus, or has a focus award or correction.
function roster.showsFocus(raid)
    raid = raid or ensureDatabase()
    if raid.rollMode == "focus" then return true end
    for _, r in ipairs(raid.history) do
        if r.spec == "fr" and r.state ~= "deleted" then return true end
    end
    for _, fix in pairs(raid.tallyAdjust or {}) do
        if (fix.fr or 0) ~= 0 then return true end
    end
    return false
end

-- The raid instance's ID (FR-RL-077): "high:low" of the lock the server
-- gives at the first boss kill. `here` is the lock of the raid instance the
-- player is in (from the last UPDATE_INSTANCE_INFO); db.locks remembers when
-- each raid lock seen resets, so an old raid's lock is known to be over.
local instance = {}

-- instance.valid: two numbers of at most 10 digits each (a 64-bit ID's high and low word).
function instance.valid(value)
    local high, low = string.match(value or "", "^(%d+):(%d+)$")
    return high ~= nil and string.len(high) <= 10 and string.len(low) <= 10
end

function instance.update()
    local db = ensureDatabase()
    db.locks = db.locks or {}
    local name, kind, difficulty = GetInstanceInfo()
    instance.here = nil
    for i = 1, (GetNumSavedInstances() or 0) do
        local savedName, low, reset, savedDifficulty, _, _, high, isRaid = GetSavedInstanceInfo(i)
        if savedName and isRaid and low and reset then
            local id = (high or 0) .. ":" .. low
            db.locks[id] = time() + reset
            if kind == "raid" and savedName == name and savedDifficulty == difficulty then instance.here = id end
        end
    end
    for id, resetAt in pairs(db.locks) do
        if resetAt < time() - 30 * 86400 then db.locks[id] = nil end
    end
    -- One ID per raid: the current raid keeps the first lock it learns, but
    -- only a lock of the week it ran in (Robin's review of PR #34, AC-03): a
    -- raid lock lasts a week, so its week began 7 days before its reset. Last
    -- week's raid without an ID must not take tonight's lock, or NEW RAID
    -- would call the lead's raid in it old. An hour allows for a raid leader's
    -- PC clock, which names the raid's start.
    if instance.here and not db.instance and instance.ranIn(db, instance.here) then db.instance = instance.here end
end

-- instance.ranIn: whether the current raid started in the week of lock `id`
-- (a raid without a start, an empty new one, did).
function instance.ranIn(db, id)
    local resetAt = db.locks and db.locks[id]
    local started = sessionStart(db.session) or db.startedAt
    if not resetAt or not started then return true end
    return started >= resetAt - 7 * 86400 - 3600
end

function instance.over(id)
    local resetAt = id and ensureDatabase().locks and ensureDatabase().locks[id]
    return resetAt ~= nil and resetAt <= time()
end

---------------------------------------------------------------------------
-- Tally corrections (UI feedback 2026-10-19): editors add or take items per
-- player on top of the awards, e.g. for loot from before the ledger ran. Four
-- counters: items main/off spec (ms, os), tokens main/off spec (tms, tos).
-- Shared as "T;session;name;ms;os;tms;tos;changedAt", reset by a new raid,
-- never in the website export. A corrected focus count (fr, FR-RL-079) follows
-- as a ninth field, which older ledgers do not read.
---------------------------------------------------------------------------
local ADJUST_KEYS = { "ms", "os", "tms", "tos", "fr" }

function roster.encodeAdjust(fix)
    return table.concat({ "T", currentSession(), field(fix.name), fix.ms or 0, fix.os or 0, fix.tms or 0, fix.tos or 0,
        fix.at or 0, fix.fr }, ";")
end

function roster.adjustments()
    local db = ensureDatabase()
    db.tallyAdjust = db.tallyAdjust or {}
    return db.tallyAdjust
end

-- roster.adjustTally changes one counter of `name` by `delta` (or sets all to
-- 0 with counter "reset").
function roster.adjustTally(name, counter, delta)
    if roster.denied() then return false end
    name = field(trim(name))
    if name == "" then return false end
    local all = roster.adjustments()
    local fix = all[lower(name)] or { name = name, ms = 0, os = 0, tms = 0, tos = 0 }
    local old = { ms = fix.ms, os = fix.os, tms = fix.tms, tos = fix.tos, fr = fix.fr }
    if counter == "reset" then
        for _, key in ipairs(ADJUST_KEYS) do fix[key] = fix[key] and 0 end
    else
        fix[counter] = (fix[counter] or 0) + delta
    end
    fix.at = math.max(time(), (fix.at or 0) + 1)
    all[lower(name)] = fix
    queue(roster.encodeAdjust(fix))
    if ns.logTally then ns.logTally(ensureDatabase(), fix.name, old, fix, playerName()) end   -- FR-RL-075
    ui.refresh()
    return true
end

function roster.applyAdjust(f, sender)
    if ns.trusts and not ns.trusts(sender) then return end
    local at = tonumber(f[8])
    if not at or (f[3] or "") == "" then return end
    -- A malformed correction is dropped, never read as zeros (MSG-RL-5): four whole counts and a name.
    if not receivedName(f[3]) then return end
    for i = 4, 7 do
        local count = tonumber(f[i])
        if not count or count ~= math.floor(count) or math.abs(count) > 999 then return end
    end
    local focus = f[9] ~= "" and f[9] or nil
    if focus then
        focus = tonumber(focus)
        if not focus or focus ~= math.floor(focus) or math.abs(focus) > 999 then return end
    end
    local raid = acceptSession(f[2], sender)
    if not raid then return end
    raid.tallyAdjust = raid.tallyAdjust or {}
    local all = raid.tallyAdjust
    local key = lower(f[3])
    if all[key] and (all[key].at or 0) >= at then return end
    local old = all[key]
    all[key] = { name = f[3], ms = tonumber(f[4]) or 0, os = tonumber(f[5]) or 0, tms = tonumber(f[6]) or 0,
        tos = tonumber(f[7]) or 0, at = at, fr = focus or (old and old.fr) }   -- an older ledger sends no focus count
    if ns.logTally then ns.logTally(raid, f[3], old, all[key], sender) end   -- FR-RL-075
    ui.refresh()
end

function ns.resetTallyAdjustments()
    ensureDatabase().tallyAdjust = {}
end

local function setRaidID(value)
    ensureDatabase().raidID = tonumber(value)
    ui.refresh()
end

-- A new raid starts an empty ledger, so its loot is never exported under the
-- previous raid's ID. The finished raid is kept under HISTORY (FR-RL-023).
-- Award IDs keep counting up.
-- startNewRaid(quiet, by, session): `by` and `session` come with another editor's
-- whole-raid reset (N, FR-RL-083): who reset the raid, and the new raid's key.
local function startNewRaid(quiet, by, session)
    if ns.testMode then
        say(L["not in test mode: end it first (/ledger test off)."])
        return
    end
    local db = ensureDatabase()
    local keep = ns.currentRaid.keep or {}
    local carried = quiet and {} or ns.currentRaid.take()   -- FR-RL-088
    saved.close(not quiet and (by or field(playerName())) or nil)
    db.history = {}
    db.startedAt = nil
    db.raidID = nil
    -- After a NEW RAID the player pressed, the raid it closed (by its key) and
    -- every raid that started before it are old: another ledger's sync answer
    -- keeps them under HISTORY (acceptSession, FR-RL-023). A raid that started
    -- after it is followed (a raider who joined late and pressed NEW RAID); no
    -- time limit (Robin's review of PR #23: the raid instance's ID will decide).
    -- Reopening or following a raid (quiet) clears both.
    db.oldBefore, db.closedSession, db.closedInstance, db.newRaidAt = nil, nil, nil, nil
    if not quiet and db.session then
        db.closedSession = db.session
        local started = sessionStart(db.session)
        db.oldBefore = started and started + 1
        -- FR-RL-077: the closed raid's instance, and when NEW RAID was pressed.
        db.closedInstance, db.newRaidAt = db.instance, time()
    end
    db.brought = nil
    db.pressedAlone = not quiet and not groupChannel() and time() or nil   -- FR-RL-088
    db.instance = nil   -- NEW RAID always starts a new raid, also in the same lock
    db.session = nil   -- the next award starts a new shared ledger
    db.disenchanter = nil
    db.trades = nil
    db.log = nil   -- the audit log stays with its raid (FR-RL-075)
    work.editing = nil
    ns.resetTallyAdjustments()
    saved.shown = nil
    db.resetBy = not quiet and (by or field(playerName())) or nil   -- shown in the status bar (FR-RL-084)
    if session then
        -- Another editor's reset: its new raid is the current one at once (FR-RL-083). Every raid
        -- that started before it is old, also on a ledger that had no raid yet (review of PR #55).
        db.session = session
        db.oldBefore = sessionStart(session)
        say(string.format(L["%s started a new raid for the whole group at %s; your raid is kept under HISTORY."],
            by, date("!%H:%M", ns.lootTime.now())))
    elseif not quiet and groupChannel() and ns.mayEdit and ns.mayEdit() then
        -- An editor's NEW RAID resets the raid for the whole group (FR-RL-083, MSG-RL-16).
        db.session = field(playerName()) .. "-" .. time()
        table.insert(outbox, 1, "N;" .. db.session)
        say(L["new raid for the whole group: the award ledger is empty; the last raid is kept under HISTORY."])
    elseif not quiet then
        say(L["new raid: the award ledger is empty; the last raid is kept under HISTORY."])
    end
    -- A reopened saved raid (quiet) keeps the item rules (FR-RL-069) and the roll mode (FR-RL-073).
    if not quiet and ns.rules and ns.rules.reset and not keep.rules then ns.rules.reset() end
    if not quiet and not keep.mode then db.rollMode = nil end
    if quiet then ns.raidLooter.switched() else ns.raidLooter.newRaid(session and sessionStart(session)) end   -- FR-RL-086
    ns.currentRaid.put(carried)
    if not quiet then saved.dropRows() end
    if ns.refreshOptions then ns.refreshOptions() end
    ui.refresh()
end

-- saved.reopen makes a saved raid the current raid again (FR-RL-025); the
-- current raid is kept under HISTORY. Wishlists are told with
-- "R;session;origin", since they follow only newer raids by themselves; a
-- ledger that only follows another ledger's raid (`follow`) tells nobody.
-- saved.raidLine is the current raid in one line for the status bar
-- (FR-RL-084): whose raid, since when, its raid ID and who reset it; nil
-- before any raid.
function saved.raidLine()
    local db = ensureDatabase()
    if not db.session and not db.resetBy then return nil end
    local reset = db.resetBy and string.format(L[", reset by %s"], db.resetBy) or ""
    if not db.session or table.getn(db.history or {}) == 0 then return L["New raid, no loot yet"] .. reset end
    local owner = string.match(db.session, "^(.-)%-%d+$") or "?"
    local start = sessionStart(db.session) or db.startedAt
    local id = db.raidID and string.format(" (#%s)", tostring(db.raidID)) or ""
    return string.format(L["Raid of %s since %s"], owner, ns.lootTime.show(start)) .. id .. reset
end

-- An editor's `group` reopening is the group's: the others follow it (FR-RL-088).
function saved.reopen(raid, follow, group)
    local db = ensureDatabase()
    group = group and groupChannel() and ns.mayEdit and ns.mayEdit()
    for i, other in ipairs(db.raids) do
        if other == raid then table.remove(db.raids, i) break end
    end
    -- Chosen by hand: awards that still wait stay with the raid left (FR-RL-088).
    if not follow then for _, record in ipairs(db.history) do record.pending = nil end end
    startNewRaid(true)
    db.history, db.session, db.startedAt = raid.history, raid.session, raid.startedAt
    db.raidID, db.disenchanter, db.tallyAdjust = raid.raidID, raid.disenchanter, raid.tallyAdjust or {}
    db.trades, db.log, db.instance = raid.trades, raid.log, raid.instance
    if not follow then queue(table.concat({ "R", raid.session, field(playerName()), group and "1" or nil }, ";")) end
    if group then db.oldBefore = time() end   -- the raid just left does not come back with a hello
    ns.raidLooter.switched(raid, group)   -- FR-RL-086
    ui.refresh()
end

-- saved.delete removes a saved raid from this ledger only (FR-RL-028).
function saved.delete(raid)
    local raids = ensureDatabase().raids
    for i, other in ipairs(raids) do
        if other == raid then
            table.remove(raids, i)
            if saved.shown == raid then saved.shown = nil end
            say(string.format(L["raid of %s deleted from your ledger."], saved.label(raid)))
            ui.refresh()
            return true
        end
    end
end

-- saved.label names a raid for lists and questions: "03.11. 19:30  Admin";
-- `short` leaves out the recorder.
function saved.label(raid, short)
    local at = raid.startedAt or tonumber(string.match(raid.session or "", "%-(%d+)$"))
    local when = at and ns.lootTime.show(at, "%d.%m. %H:%M") or ""
    if short then return when end
    return (when ~= "" and when .. "  " or "") .. (raid.recorder or saved.recorderOf(raid.session) or "?")
end

function saved.setKeep(value)
    value = tonumber(value)
    if not value or value < 1 or value ~= math.floor(value) then return false end
    ensureDatabase().keepRaids = value ~= saved.DEFAULT_KEEP and value or nil
    saved.trim()
    ui.refresh()
    return true
end

-- roster.followRaid replaces this ledger with another ledger's raid (FR-RL-022)
-- and asks the group again, so that raid's awards arrive.
function roster.followRaid(data)
    if not data or not data.session then return end
    local raid = saved.find(data.session)
    if raid then
        saved.reopen(raid)
    else
        startNewRaid(true)
        ensureDatabase().session = data.session
    end
    say(string.format(L["now following %s's raid; asked the group for its awards."], data.sender or "?"))
    requestSync()
end

StaticPopupDialogs["RAIDLEDGER_FOLLOW_RAID"] = {
    text = L["%s's ledger holds another raid. Make it your current raid? Yours is kept under HISTORY."],
    button1 = YES,
    button2 = NO,
    OnAccept = function(_, data) roster.followRaid(data) end,
    timeout = 0,
    whileDead = 1,
    hideOnEscape = 1,
}

StaticPopupDialogs["RAIDLEDGER_REOPEN_RAID"] = {
    text = L["Continue the raid of %s? The current raid is kept under HISTORY."],
    button1 = YES,
    button2 = NO,
    OnAccept = function(_, raid) saved.reopen(raid, nil, true) say(string.format(L["the raid of %s is the current raid again."], saved.label(raid))) end,
    timeout = 0,
    whileDead = 1,
    hideOnEscape = 1,
}

StaticPopupDialogs["RAIDLEDGER_DELETE_RAID"] = {
    text = L["Delete the raid of %s from your ledger? Other players keep their copy."],
    button1 = YES,
    button2 = NO,
    OnAccept = function(_, raid) saved.delete(raid) end,
    OnCancel = function() end,
    timeout = 0,
    whileDead = 1,
    hideOnEscape = 1,
}

-- askNewRaid asks before NEW RAID and says when it resets the whole group (FR-RL-083).
local function askNewRaid()
    local dialog = StaticPopupDialogs["RAIDLEDGER_NEW_RAID"]
    dialog.text = (groupChannel() and ns.mayEdit and ns.mayEdit())
        and L["Start a new raid for the whole group? Every ledger in the group keeps the current raid under HISTORY."]
        or L["Start a new raid? The current raid is kept under HISTORY."]
    StaticPopup_Show("RAIDLEDGER_NEW_RAID")
end
ns.askNewRaid = askNewRaid

StaticPopupDialogs["RAIDLEDGER_NEW_RAID"] = {
    text = L["Start a new raid? The current raid is kept under HISTORY."],
    button1 = YES,
    button2 = NO,
    OnAccept = function() startNewRaid() end,
    timeout = 0,
    whileDead = 1,
    hideOnEscape = 1,
}

-- What the other files use of this one.
saved.askNewRaid, saved.instance, saved.isOpenAward = askNewRaid, instance, isOpenAward
saved.setRaidID, saved.startNewRaid, saved.tallies = setRaidID, startNewRaid, tallies
saved.tallyOf = tallyOf
ns.core.tallies = tallies
ns.core.tallyOf = tallyOf
ns.core.summaryLine = summaryLine
ns.core.isOpenAward = isOpenAward
ns.core.raidLabel = saved.label
ns.core.keepRaids = saved.keep
ns.core.setKeepRaids = saved.setKeep
ns.core.focusCount = roster.focusCount
ns.syncHooks.isInstance = instance.valid
ns.syncHooks.over = instance.over
ns.setRaidID = setRaidID
