-- RaidLedger's shared ledger: every award change goes to the other addon users
-- in the group, so officers see the same list and a crashed master looter can
-- get the ledger back (/ledger sync). Sending and receiving live together,
-- because a message's format changes both. Split off RaidLedger.lua (wow-addons#60).
local _, ns = ...
local L = ns.L
local ui, work = ns.ui, ns.work
local ledger = ns.ledger   -- what RaidLedger.lua offers
local raidRolls, roster, saved, sharing = ledger.raidRolls, ledger.roster, ledger.saved, ledger.sharing
local ensureDatabase, field, isPlayer = ledger.ensureDatabase, ledger.field, ledger.isPlayer
local itemIDFromLink, lower, playerName = ledger.itemIDFromLink, ledger.lower, ledger.playerName
local say, scanTip, wishlists = ledger.say, ledger.scanTip, ledger.wishlists

---------------------------------------------------------------------------
-- Shared ledger: every award change goes to the other addon users in the
-- group, so officers see the same list and a crashed master looter can get
-- the ledger back (/ledger sync).
---------------------------------------------------------------------------
local SYNC_PREFIX = "FLLedger"
local outbox = {}

local NOTE_CODES = { ["re-roll"] = "r", ["not in tie-break"] = "t", passed = "p", ["not counted"] = "n", ["too late"] = "l",
    ["no focus left"] = "f" }

local function groupChannel()
    if GetNumRaidMembers() and GetNumRaidMembers() > 0 then return "RAID" end
    if GetNumPartyMembers() and GetNumPartyMembers() > 0 then return "PARTY" end
end

-- Messages wait while the group is gone for a moment (a loading screen, a party
-- turning into a raid) and go out when it is back within this time (FR-RL-080).
local GROUP_GAP = 60

local function queue(message)
    if ns.testMode then return end   -- test awards are never shared (FR-RL-041)
    if ns.currentRaid.silent(message) then return end   -- a raid brought into the group (FR-RL-088)
    if groupChannel() or (work.groupSeenAt and GetTime() - work.groupSeenAt < GROUP_GAP) then table.insert(outbox, message) end
end

-- queueOnce leaves out a message that still waits: it goes to the whole group,
-- so one copy answers everyone who asked.
local function queueOnce(message)
    for _, waiting in ipairs(outbox) do
        if waiting == message then return end
    end
    queue(message)
end

local function currentSession()
    local db = ensureDatabase()
    db.session = db.session or (field(playerName()) .. "-" .. time())
    return db.session
end

local rollCount = 0

-- shareRollStart tells wishlist addons that a roll (or a tie-break among
-- `tied`) is open for an item: "S;session;origin;rollKey;itemID;seconds;round;
-- tied,names". It jumps the queue, so award backlogs cannot delay it.
local function shareRollStart(entry, seconds, tied)
    if entry.disenchanter or not groupChannel() then return end
    if not entry.rollKey then
        rollCount = rollCount + 1
        entry.rollKey = field(playerName()) .. "-" .. time() .. "-" .. rollCount
    end
    local itemID = string.match(entry.item or "", "item:(%d+)")
    table.insert(outbox, 1, table.concat({ "S", currentSession(), field(playerName()), entry.rollKey,
        itemID or "", seconds, entry.round or 1, tied and table.concat(tied, ",") or "",
        string.sub(ensureDatabase().rollMode or "enhanced", 1, 1) }, ";"))   -- roll mode, FR-RW-012
end

-- currentSession names this raid's ledger; it changes with every new raid.
-- A correction of a saved raid carries that raid's key and a 20th field "1",
-- so ledgers that do not hold that raid ignore it (FR-RL-027); a shared
-- finished raid (FR-RL-030) has "2", which receivers keep.
local function encodeRecord(r, session, mark)
    -- Field 20: the mark; 21: the raid instance's ID (FR-RL-077); 22: the loot time
    -- (FR-RL-087). One before a field that is set is sent empty.
    local db = ensureDatabase()
    local raid = session and session ~= db.session and saved.find(session) or db
    local id = raid and raid.instance
    if id or r.lootedAt then mark = (mark or "") .. ";" .. (id or "") end
    if r.lootedAt then mark = mark .. ";" .. r.lootedAt end
    return table.concat({ "A", session or currentSession(), field(r.origin or playerName()), r.id, r.rev or 1, r.at or 0,
        r.itemID or "", r.npc or "", field(r.recipient), r.state or "manual", r.confirmed and 1 or 0,
        r.spec or "", r.roll or "", r.low or "", r.high or "", field(r.winner or ""), r.rolls or 0,
        r.token and 1 or "", r.time or "" }, ";") .. (mark and (";" .. mark) or "")
end

-- encodeLog splits a roll log into messages of at most ~200 characters. A focus
-- set by hand carries the code "h", so it uses up no focus win on the other
-- ledgers either (FR-RL-079); older versions read it as a roll without a note.
local function encodeLog(r, session)
    local entries = {}
    for _, e in ipairs(r.rollLog or {}) do
        local code = e.note and (NOTE_CODES[e.note] or "x") or ""
        if not e.note and roster.focusByHand(e) then code = "h" end
        table.insert(entries, table.concat({ field(e.name), e.value, e.low or 1, e.high or 100, e.round or 1,
            code, e.tally or "" }, ","))
    end
    local parts, current = {}, {}
    local length = 0
    for _, entry in ipairs(entries) do
        if length + string.len(entry) > 160 and table.getn(current) > 0 then
            table.insert(parts, current)
            current, length = {}, 0
        end
        table.insert(current, entry)
        length = length + string.len(entry) + 1
    end
    if table.getn(current) > 0 then table.insert(parts, current) end
    local messages = {}
    for index, part in ipairs(parts) do
        table.insert(messages, table.concat({ "L", session or currentSession(), field(r.origin or playerName()), r.id,
            index, table.getn(parts), table.concat(part, "/") }, ";"))
    end
    return messages
end

-- publish sends a changed award (with its roll log when withLog is set).
local function publish(record, withLog)
    if record.pending then return end   -- sent once the group's raid is known (FR-RL-088)
    record.origin = record.origin or playerName()
    record.rev = (record.rev or 0) + 1
    local raid = saved.raidOf(record)
    local session = (raid ~= ensureDatabase() or ns.currentRaid.brought()) and raid.session or nil
    queue(encodeRecord(record, session, session and "1" or nil))
    if withLog then
        for _, message in ipairs(encodeLog(record, session)) do queue(message) end
    end
    -- The audit log (AuditLog.lua, FR-RL-075): our own change, under our name.
    if ns.logRecord then
        ns.logRecord(raid, record, playerName(), nil, ns.addingByHand or (record.rev == 1 and "new") or nil)
    end
end

-- Receiving the shared ledger -------------------------------------------------
local STATES = { given = true, held = true, manual = true, deleted = true, parked = true, disenchanted = true, bank = true }
local NOTE_NAMES = { r = "re-roll", t = "not in tie-break", p = "passed", n = "not counted", l = "too late",
    f = "no focus left" }

local function split(text)
    local fields = {}
    for value in string.gmatch(text .. ";", "([^;]*);") do table.insert(fields, value) end
    return fields
end

local function inGroup(name)
    local key = lower(name)
    if GetNumRaidMembers() and GetNumRaidMembers() > 0 then
        for i = 1, GetNumRaidMembers() do
            if lower(GetRaidRosterInfo(i)) == key then return true end
        end
        return false
    end
    for i = 1, GetNumPartyMembers() do
        if lower(UnitName("party" .. i)) == key then return true end
    end
    return false
end

local function findShared(origin, id, raid)
    for _, record in ipairs((raid or ensureDatabase()).history) do
        if record.id == id and lower(record.origin or playerName()) == lower(origin) then return record end
    end
end

-- offerRaid tells the player that `sender`'s ledger holds raid `session`, which
-- is kept under HISTORY, and asks whether to make it the current raid: once per
-- raid, and again after each /ledger sync (FR-RL-022, FR-RL-026).
function saved.offer(session, sender)
    if roster.offeredRaids[session] then return end
    roster.offeredRaids[session] = true
    say(string.format(L["%s's ledger holds another raid; it is kept under HISTORY. Yours stays the current raid."], sender))
    StaticPopup_Show("RAIDLEDGER_FOLLOW_RAID", sender, nil, { session = session, sender = sender })
end

-- sessionStart: the start time in a raid session ("Name-<time>"), or nil.
local function sessionStart(session)
    return tonumber(string.match(session or "", "%-(%d+)$"))
end

-- keepBeside stores another ledger's raid under HISTORY without switching to it
-- (a few raids per sender, so a spammer cannot fill the list).
local function keepBeside(raid, session, sender, id)
    if raid then
        raid.instance = raid.instance or id
        return raid
    end
    local db = ensureDatabase()
    local key = lower(sender)
    local stored = saved.storedBy[key] or { n = 0 }
    saved.storedBy[key] = stored
    if not stored[session] then
        if stored.n >= saved.MAX_STORED then return nil end
        stored[session], stored.n = true, stored.n + 1
    end
    raid = { session = session, recorder = saved.recorderOf(session) or field(sender), history = {}, tallyAdjust = {},
        instance = id }
    table.insert(db.raids, 1, raid)
    saved.trim()
    return saved.find(session)
end

-- saved.hasOwn: whether the current raid holds awards this ledger recorded.
function saved.hasOwn()
    for _, record in ipairs(ensureDatabase().history) do
        if lower(record.origin or playerName()) == lower(playerName()) then return true end
    end
    return false
end

-- saved.dropRows: rolls of open awards stay with the raid they belong to, not in
-- the new raid's BEUTE (review of PR #55). An award that waited for the group's
-- raid moved along, so its row stays (FR-RL-088).
function saved.dropRows()
    local current = {}
    for _, record in ipairs(ensureDatabase().history) do current[record] = true end
    for i = table.getn(work.active), 1, -1 do
        if work.active[i].record and not current[work.active[i].record] then
            if work.selected == work.active[i] then work.selected = nil end
            table.remove(work.active, i)
        end
    end
end

-- saved.follows: whether raid `session`, sent by `sender`, becomes the current
-- raid (FR-RL-026, FR-RL-080, FR-RL-088). The raid that started last wins,
-- whoever sends it; only within one raid lock the master looter's does. A raid
-- that is over never comes back. `group` is what the sender's hello says of the
-- raid: "1" the group's, "0" brought along from before the group; "reopen" when
-- an editor continued it for the group.
function saved.follows(session, sender, id, group)
    local db = ensureDatabase()
    if group == "reopen" then return true end
    local master = ns.masterLooterName and ns.masterLooterName()
    local current, theirs = sessionStart(db.session) or (db.history[1] and db.startedAt) or nil, sessionStart(session)
    -- An empty raid that a player who is no editor started counts for nobody.
    if not db.history[1] and ns.mayEdit and not ns.mayEdit() and db.session
        and lower(saved.recorderOf(db.session)) == lower(playerName()) then current = nil end
    local brought = ns.currentRaid.brought()
    if group and theirs and theirs > time() + 300 then return false end   -- a hello from a wrong clock, or made up
    -- A raid brought along replaces neither the group's nor an empty ledger (a promotion spreads nothing).
    if group == "0" and not brought then return false end
    -- NEW RAID pressed outside the group counts only from its leader.
    if db.pressedAlone and not ns.currentRaid.leads() then
        if saved.instance.over(id) then return false end
        if not db.history[1] then return true end
    end
    -- The raid instance's ID decides first (FR-RL-077): the closed raid's
    -- instance before the NEW RAID press, or a lock that has reset, is old.
    if session == db.closedSession or saved.instance.over(id)
        or id and id == db.closedInstance and theirs and db.newRaidAt and theirs < db.newRaidAt then
        return false
    end
    -- A raid brought along gives way to the group's.
    if brought and group == "1" then return true end
    -- The lock the player is in is followed, whatever its start time says.
    local here = id and id == saved.instance.here
    -- A NEW RAID the player pressed: until its first loot, the other ledgers
    -- still hold last week's raid (FR-RL-023).
    if not here and theirs and db.oldBefore and theirs < db.oldBefore then return false end
    -- Two raids of one lock, or started in the same second: the master looter's.
    if master and ((id and id == db.instance) or (theirs and theirs == current)) then
        if isPlayer(master) then return false end
        if lower(master) == lower(sender) then return true end
        if saved.masterSession == db.session and saved.masterName == lower(master) then return false end
    end
    if (here and id ~= db.instance) or not current then return true end   -- ours is not of this lock
    return theirs ~= nil and theirs > current
end

-- acceptSession returns the raid a message about raid `session` belongs in:
-- the current raid (after switching to the sender's, when saved.follows says
-- so; the old one is kept under HISTORY), a saved one beside it, or nil.
-- mark "1" is a correction of a finished raid, which only ledgers holding
-- that raid apply (FR-RL-027); "2" a finished raid that is shared (FR-RL-030).
local function acceptSession(session, sender, mark, id, group)
    local db = ensureDatabase()
    if session == "" then return nil end
    local master = ns.masterLooterName and ns.masterLooterName()
    local fromMaster = not mark and master and lower(master) == lower(sender)
    if session == db.session then
        if fromMaster then saved.masterSession, saved.masterName = session, lower(sender) end
        return db
    end
    local raid = saved.find(session)
    if mark == "1" then return raid end
    if mark == "2" then
        -- A finished raid shared from VERLAUF (FR-RL-030): keep it, say so
        -- once, never switch to it.
        if not raid then
            local key = lower(sender)
            saved.sharedBy[key] = saved.sharedBy[key] or {}
            local mine = saved.sharedBy[key]
            if not mine[session] then
                if (mine.n or 0) >= 5 then return nil end
                mine[session], mine.n = true, (mine.n or 0) + 1
            end
            raid = { session = session, recorder = saved.recorderOf(session) or field(sender), history = {},
                tallyAdjust = {}, instance = id }
            saved.insert(raid)
            saved.trim()
            if not saved.find(session) then return nil end   -- older than every raid kept
        end
        if not saved.toldShared[session] then
            saved.toldShared[session] = true
            say(string.format(L["%s shared the raid of %s; it is kept under HISTORY."], sender, saved.label(raid)))
        end
        return raid
    end
    local own = saved.hasOwn()
    if saved.follows(session, sender, id, group) then
        local carried = ns.currentRaid.take()   -- awards that waited for the group's raid (FR-RL-088)
        own = own or db.history[1] ~= nil and ns.currentRaid.brought()
        if raid then
            raid.instance = raid.instance or id
            saved.reopen(raid, true)
        else
            saved.close()
            db.history, db.session, db.startedAt, db.raidID, db.disenchanter, db.tallyAdjust = {}, session, nil, nil, nil, {}
            db.instance, db.resetBy = id, nil
            db.trades, db.log = nil, nil   -- they stay with the raid saved.close() kept (FR-RL-075)
            ns.raidLooter.switched()   -- FR-RL-086
            work.editing = nil
        end
        if db.pressedAlone then db.oldBefore, db.closedSession, db.closedInstance = nil, nil, nil end
        db.brought, db.pressedAlone = nil, nil
        ns.currentRaid.put(carried)
        if fromMaster then saved.masterSession, saved.masterName = session, lower(sender) end
        if own then
            saved.dropRows()
            say(string.format(L["now following %s's raid; yours is kept under HISTORY."], sender))
        end
        return db
    end
    raid = keepBeside(raid, session, sender, id)
    if raid and own then saved.offer(session, sender) end
    return raid
end

-- A name from another ledger (origin, recipient, winner): a character name, never an escape code
-- (Addon Forge SC-019: received text is checked and bounded before it is shown or kept).
local function receivedName(value, optional)
    if value == nil or value == "" then return optional end
    return string.len(value) <= 48 and not string.find(value, "[|;%c]")
end

local function applyRecord(f, sender)
    local id, rev = tonumber(f[4]), tonumber(f[5])
    -- Only editors' ledgers change ours; what was refused is asked for again
    -- once the sender is an editor (FR-RL-080).
    if ns.trusts and not ns.trusts(sender) then
        if ns.catchUp then ns.catchUp.refused(sender) end
        return
    end
    if not id or not rev or f[3] == "" or table.getn(f) < 19 then return end
    -- A malformed line is dropped, never repaired (MSG-RL-1): its time and item must be numbers, its
    -- names names, its clock time HH:MM.
    local itemNumber = tonumber(f[7])
    if not ns.lootTime.wire(f[6]) or not itemNumber or itemNumber < 1 or itemNumber ~= math.floor(itemNumber) then return end
    if not receivedName(f[3]) or not receivedName(f[9]) or not receivedName(f[16], true) then return end
    if f[19] ~= "" and not string.find(f[19], "^%d%d?:%d%d$") then return end
    local lock = f[21] ~= "" and f[21] or nil
    if lock and not saved.instance.valid(lock) then return end
    if (f[22] or "") ~= "" and not ns.lootTime.wire(f[22]) then return end
    local raid = acceptSession(f[2], sender, (f[20] == "1" or f[20] == "2") and f[20] or nil, lock)
    if not raid then return end
    local db = ensureDatabase()
    local record = findShared(f[3], id, raid)
    if record and (record.rev or 0) >= rev then return end
    if raid == db then ns.currentRaid.received() end   -- counted by SYNC (FR-RL-089)
    local at = tonumber(f[6]) or 0
    local isNew = not record
    if not record then
        record = { id = id, origin = f[3] }
        local position = table.getn(raid.history) + 1
        for i, other in ipairs(raid.history) do
            if (other.at or 0) < at then position = i break end
        end
        table.insert(raid.history, position, record)
    end
    local itemID = tonumber(f[7])
    record.rev, record.at, record.itemID, record.npc = rev, at, itemID, tonumber(f[8])
    record.item = (itemID and select(2, GetItemInfo(itemID))) or record.item or ("item:" .. (itemID or 0))
    -- Not cached yet (item 50667 in the raid of 2026-10-19): ask the server;
    -- the history shows the link once it has arrived.
    if itemID and string.sub(record.item, 1, 5) == "item:" then
        scanTip:SetOwner(WorldFrame, "ANCHOR_NONE")
        scanTip:SetHyperlink("item:" .. itemID)
        scanTip:Hide()
    end
    record.recipient, record.state, record.confirmed = f[9], STATES[f[10]] and f[10] or "manual", f[11] == "1"
    record.spec = (f[12] == "ms" or f[12] == "os" or f[12] == "boe" or f[12] == "fr") and f[12] or nil
    record.roll, record.low, record.high = tonumber(f[13]), tonumber(f[14]), tonumber(f[15])
    record.winner = f[16] ~= "" and f[16] or nil
    record.rolls, record.token = tonumber(f[17]) or 0, f[18] == "1" or nil
    record.time = f[19] ~= "" and f[19] or date("%H:%M", at)
    record.lootedAt = record.lootedAt or tonumber(f[22])   -- a later line never changes it (FR-RL-087)
    -- Our own awards coming back (after a crash): never reuse their numbers.
    if lower(f[3]) == lower(playerName()) then db.nextID = math.max(db.nextID, id) end
    raid.startedAt = math.min(raid.startedAt or at, at)
    -- The audit log (FR-RL-075): the sender made or sent the change, never a payload name (SC-019).
    if ns.logRecord then ns.logRecord(raid, record, sender, isNew and at or nil, isNew and "new" or nil) end
    ui.refresh()
end

local function applyLog(f, sender)
    local id, part, total = tonumber(f[4]), tonumber(f[5]), tonumber(f[6])
    if ns.trusts and not ns.trusts(sender) then return end
    if not (id and part and total) or total > 40 then return end
    -- A log of a saved raid (shared or corrected) joins it without a question.
    local raid = (f[2] ~= ensureDatabase().session and saved.find(f[2])) or acceptSession(f[2], sender)
    local record = raid and findShared(f[3], id, raid)
    if not record then return end
    record.logParts = record.logParts or {}
    record.logParts[part] = f[7] or ""
    for i = 1, total do
        if not record.logParts[i] then return end
    end
    local log = {}
    for i = 1, total do
        for entry in string.gmatch(record.logParts[i], "[^/]+") do
            local name, value, low, high, round, code, tally = string.match(entry,
                "^([^,]*),(%d+),(%d+),(%d+),(%d+),(%a?),(%d*)$")
            if name then
                low, high = tonumber(low), tonumber(high)
                table.insert(log, { name = name, value = tonumber(value), low = low, high = high,
                    round = tonumber(round),
                    kind = code ~= "x" and (record.spec == "boe" and "boe" or raidRolls.rollKind(low, high)) or nil,
                    note = code == "x" and (low .. "-" .. high) or NOTE_NAMES[code], tally = tonumber(tally),
                    byHand = code == "h" or nil })
            end
        end
    end
    record.rollLog, record.logParts = log, nil
    ui.refresh()
end

-- openSnapshot lists the items still waiting in the roll list for wishlist
-- addons: "itemID:status:source:winner" with status o (open), r (rolling) or
-- w (won, not handed out yet) and source c (corpse) or a<award id> (an open
-- award being rolled later).
local lastOpenSnapshot = ""   -- nothing to share until items appear
local function openSnapshot()
    local parts = {}
    for _, entry in ipairs(work.active) do
        local itemID = itemIDFromLink(entry.item)
        if itemID then
            local status = entry.winner and "w" or (entry.endsAt and "r") or "o"
            local source = entry.later and entry.record and ("a" .. entry.record.id) or "c"
            table.insert(parts, table.concat({ itemID, status, source,
                entry.winner and field(entry.winner.name) or "" }, ":"))
        end
    end
    return table.concat(parts, ",")
end

local function shareOpenItems(force)
    if not groupChannel() or ns.currentRaid.brought() then return end
    local snapshot = openSnapshot()
    -- A ledger with no raid of its own has nothing to share: an empty list
    -- would start a raid newer than the master looter's, and wishlists would
    -- follow it and lose BEUTE (owner report 2026-12-07).
    if snapshot == "" and not ensureDatabase().session then return end
    if snapshot == lastOpenSnapshot and not force then return end
    lastOpenSnapshot = snapshot
    queue(table.concat({ "O", currentSession(), field(playerName()), snapshot, roster.modeCode() }, ";"))
end

-- answerSync sends our own awards, and the asker's (their backup), so a
-- master looter whose client crashed gets the ledger back, and the awards of
-- ledgers that are not in the group, which cannot answer (FR-RL-029).
local function answerSync(asker)
    shareOpenItems(true)
    ns.raidLooter.share()   -- FR-RL-086
    for _, fix in pairs(ensureDatabase().tallyAdjust or {}) do queueOnce(roster.encodeAdjust(fix)) end
    for i = table.getn(ensureDatabase().history), 1, -1 do
        local record = ensureDatabase().history[i]
        local origin = lower(record.origin or playerName())
        if origin == lower(playerName()) or origin == lower(asker) or not inGroup(record.origin or playerName()) then
            record.origin = record.origin or playerName()
            queueOnce(encodeRecord(record))
            for _, message in ipairs(encodeLog(record)) do queueOnce(message) end
        end
    end
end

local function requestSync()
    queue(table.concat({ "Q", ensureDatabase().session or "-", field(playerName()) }, ";"))
end

-- requestWishlists asks the group's RaidWishlist addons for their lists.
local function requestWishlists()
    queue("WQ;" .. field(playerName()))
end

-- What CatchUp.lua needs to compare ledgers and fill gaps (FR-RL-080).
ns.syncHooks = {
    queue = queueOnce, urgent = function(message) table.insert(outbox, 1, message) end,   -- before a running sync
    encodeRecord = encodeRecord, encodeLog = encodeLog, findShared = findShared,
    inGroup = inGroup, isName = receivedName, isInstance = saved.instance.valid, follows = saved.follows,
    requestSync = requestSync, acceptSession = acceptSession, answerSync = answerSync, publish = publish,
    over = saved.instance.over, split = split,
    busy = function() return outbox[1] ~= nil end,
}

-- applyNewRaid takes another editor's whole-raid reset (N, MSG-RL-16): the new
-- raid's key must be the sender's own, fresh (5 minutes ahead to an hour behind
-- this clock) and newer than the current raid; anything else changes nothing.

local function applyNewRaid(f, sender)
    if table.getn(f) ~= 2 or ns.testMode then return end
    local name, at = string.match(f[2], "^([%a\128-\255]+)%-(%d+)$")
    at = tonumber(at)
    if not name or lower(name) ~= lower(sender) or not at or at > time() + 300 or at < time() - 3600 then return end
    local db = ensureDatabase()
    local current = sessionStart(db.session) or db.startedAt
    if f[2] == db.session or (current and at <= current) then return end
    if not (ns.trusts and ns.trusts(sender)) then return end
    saved.startNewRaid(false, sender, f[2])
end
ns.syncHooks.startNewRaid = function(...) saved.startNewRaid(...) end

local function onAddonMessage(prefix, message, channel, sender)
    if prefix ~= SYNC_PREFIX or type(message) ~= "string" or not sender or isPlayer(sender) then return end
    if channel ~= "RAID" and channel ~= "PARTY" or not inGroup(sender) then return end
    local f = split(message)
    if ns.onMessage and ns.onMessage(f, sender) then return end   -- hellos, editors (Access.lua)
    if f[1] == "A" then
        applyRecord(f, sender)
    elseif f[1] == "L" then
        applyLog(f, sender)
    elseif f[1] == "Q" and lower(f[3] or "") == lower(sender) then
        answerSync(sender)
    elseif f[1] == "W" then
        if wishlists.apply(f, sender) then ui.refresh() end
    elseif f[1] == "T" then
        roster.applyAdjust(f, sender)
    elseif f[1] == "V" then
        ns.catchUp.overview(f, sender)
    elseif f[1] == "M" then
        ns.catchUp.missing(f, sender)
    elseif f[1] == "D" then
        roster.applyDisenchanter(f, sender)
    elseif f[1] == "N" then
        applyNewRaid(f, sender)
    elseif f[1] == "R" then
        ns.currentRaid.reopened(f, sender)   -- FR-RL-088
    elseif ns.moduleMessage then
        ns.moduleMessage(f, sender)   -- kinds of the modules, e.g. a mate's trade X (Modules.lua, FR-RL-060)
    end
end

-- What the other files use of this one.
sharing.GROUP_GAP, sharing.SYNC_PREFIX, sharing.acceptSession = GROUP_GAP, SYNC_PREFIX, acceptSession
sharing.currentSession, sharing.encodeLog, sharing.encodeRecord = currentSession, encodeLog, encodeRecord
sharing.groupChannel, sharing.inGroup, sharing.onAddonMessage = groupChannel, inGroup, onAddonMessage
sharing.outbox, sharing.publish, sharing.queue = outbox, publish, queue
sharing.receivedName, sharing.requestSync = receivedName, requestSync
sharing.requestWishlists, sharing.sessionStart = requestWishlists, sessionStart
sharing.shareOpenItems, sharing.shareRollStart = shareOpenItems, shareRollStart
ns.queue, ns.groupChannel = queue, groupChannel
