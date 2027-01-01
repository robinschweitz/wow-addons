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
    lootSlots = {},   -- slot -> { entry = active entry, link = item link } of the open loot window
    drops = {},   -- source:link -> entries of the copies still on the source (never listed twice)
    -- windowKey, windowNpc: the open loot window's source (a GUID) and its creature ID
    windowCount = 0,
    -- lastKill: { guid, npc } of the latest creature death, for chests
    -- groupSeenAt: when the ticker last saw a group
    handedSlots = {},   -- slot -> link handed out in this window, until the server empties it
    pendingHandouts = {},   -- loot slot -> request, until the server's loot line confirms it
}
ns.work = work
-- The functions of the parts split off this file; each part fills its own table.
local sharing = {}   -- SharedLedger.lua
local looting = {}   -- LootWindow.lua
local raidRolls = {}   -- Rolls.lua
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

-- specCounts: a player's main- and off-spec tally in one text ("1 MS / 0 OS
-- items"); a single number confused the raid when an off-spec win said 0.
function ns.specCounts(counts, name, token)
    local entry = counts[lower(name)] or {}
    return string.format(token and L["%d MS / %d OS tokens"] or L["%d MS / %d OS items"], entry.ms or 0, entry.os or 0)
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
-- The core's functions that do not fit in the main chunk's 200 locals.
local roster = { offeredRaids = {} }

-- recordAward stores an award and removes the item from the active list.
-- Items the recorder keeps without a roll are "held" (open) until rolled.
-- The award's spec comes from the recipient's roll, or for a held item from
-- the roll winner's (the master looter passes it on later).
local function recordAward(entry, recipient, state, confirmed)
    local takes = ns.currentRaid.takesAward()   -- may start tonight's raid first (FR-RL-088)
    local db = ensureDatabase()
    local winner = entry.winner and entry.winner.name
    local roll = raidRolls.findRoll(entry, recipient)
    if not roll and isPlayer(recipient) and winner then roll = raidRolls.findRoll(entry, winner) end
    local bundled = (entry.count or 1) > 1
    -- Before this award changes the tallies; a bundle keeps the log of its
    -- decision for every copy (its earlier copies count by now).
    local log = entry.bundleLog or raidRolls.sortedRollLog(entry)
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

-- roster.denied stops a change by someone who is not an editor (Access.lua)
-- and says why, in the window and in chat.
function roster.denied()
    if not ns.mayEdit or ns.mayEdit() then return false end
    ui.status(ns.deniedText())
    say(ns.deniedText())
    return true
end

local function selectedEntry()
    if not work.selected then return nil end
    for _, entry in ipairs(work.active) do
        if entry == work.selected then return entry end
    end
    work.selected = nil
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
            if npc then work.lastKill = { guid = destGUID, npc = npc, name = destName } end
        end
    elseif event == "PLAYER_LOGIN" then
        ensureDatabase()
        syncAt = GetTime() + 8
        ui.refresh()
    elseif event == "LOOT_OPENED" then
        looting.captureMasterLoot()
        if ns.rules then ns.rules.onLootOpened() end   -- FR-RL-038
        ui.refresh()
        ui.showMasterLoot()
    elseif event == "LOOT_CLOSED" then
        work.lootSlots, work.handedSlots, work.pendingHandouts = {}, {}, {}
        work.windowKey, work.windowNpc = nil, nil
        if ns.rules then ns.rules.onLootClosed() end
        ui.hideMasterLoot()
        ui.refresh()
    elseif event == "CHAT_MSG_SYSTEM" then
        -- The first boss kill binds the player: ask for the lock's ID (FR-RL-077).
        if INSTANCE_SAVED and ... == INSTANCE_SAVED then RequestRaidInfo() end
        raidRolls.recordRoll(...)
    elseif event == "PLAYER_ENTERING_WORLD" then
        saved.instance.here = nil
        if select(2, IsInInstance()) == "raid" then RequestRaidInfo() end
    elseif event == "UPDATE_INSTANCE_INFO" then
        saved.instance.update()
    elseif event == "CHAT_MSG_LOOT" then
        looting.onLootMessage(...)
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
        if LootFrame and LootFrame:IsShown() and looting.captureMasterLoot() then
            ui.refresh()
            ui.refreshMasterLoot()
        end
        -- Rules and the collector act once the candidates have arrived (FR-RL-038/048).
        if LootFrame and LootFrame:IsShown() and ns.rules then ns.rules.onLootOpened() end
        raidRolls.updateRollTimers()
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
    work.drops, work.lootSlots, work.pendingHandouts = {}, {}, {}
    ui.refresh()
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
    slots = function() return work.lootSlots end,
    announce = function(text) announce(text) end,   -- the group's chat (FR-RL-065)
   
    pending = function(slot) return work.pendingHandouts[slot] or work.handedSlots[slot] end,
    -- The collector (FR-RL-065): the next hand-out of `slot` is parked, an open item.
    park = function(slot) looting.parkSlots[slot] = "parked" end,
    -- The server sends the master-loot candidates after LOOT_OPENED (live, 2026-12-02).
    hasCandidates = function()
        for i = 1, 40 do
            if GetMasterLootCandidate(i) then return true end
        end
        return false
    end,
    -- One hand-out at a time: busy while one waits for its answer (FR-RL-065).
    busy = function(seconds)
        for _, pending in pairs(work.pendingHandouts) do
            if GetTime() - (pending.at or 0) < seconds then return true end
        end
        return false
    end,
    drop = function(slot) work.pendingHandouts[slot] = nil end,   -- an unanswered hand-out, tried again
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
    rolling = function() return raidRolls.rollingEntry() end,
    swap = function(on)
        local db = ensureDatabase()
        for i = table.getn(work.active), 1, -1 do table.remove(work.active, i) end
        work.selected, work.editing, saved.shown = nil, nil, nil
        work.drops, work.lootSlots, work.pendingHandouts = {}, {}, {}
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
    openRecords = openRecords,
    isMasterLooter = function()
        local method, partyLooter = GetLootMethod()
        return method == "master" and partyLooter == 0
    end,
    isToken = isToken,
   
    wishersOf = wishlists.wishersOf, wishOf = wishlists.wishOf, knowsWishlists = wishlists.known,
   
    itemIDFromLink = itemIDFromLink,
   
    startRoll = function(free) if free then raidRolls.startFreeRoll() else raidRolls.startSelectedRoll() end end,
    startLaterRoll = function(record) if not roster.denied() then raidRolls.startLaterRoll(record) end end,
    startLaterBundle = function(records) if not roster.denied() then raidRolls.startLaterBundle(records) end end,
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
    looting = looting,
    FOCUS_ROLLS = FOCUS_ROLLS, MAX_ACTIVE = MAX_ACTIVE, NO_TALLY = NO_TALLY, ROLL_LIMITS = ROLL_LIMITS,
    ROLL_MODES = ROLL_MODES, ROLL_SECONDS = ROLL_SECONDS, SPEC_NAMES = SPEC_NAMES, TIE_LIMITS = TIE_LIMITS,
    TIE_SECONDS = TIE_SECONDS, announce = announce, announceAward = announceAward,
    ensureDatabase = ensureDatabase, field = field, isBindOnEquip = isBindOnEquip, isPlayer = isPlayer,
    isToken = isToken, itemIDFromLink = itemIDFromLink, lower = lower, npcFromGUID = npcFromGUID,
    patternFromFormat = patternFromFormat, patterns = patterns, playerName = playerName, raidRolls = raidRolls,
    recordAward = recordAward, roster = roster, saved = saved, say = say, scanTip = scanTip,
    selectedEntry = selectedEntry, setRecipient = setRecipient, sharing = sharing, stateLabels = stateLabels,
    trim = trim, wishlists = wishlists,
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
        raidRolls.startSelectedRoll()
    elseif command == "roll" then
        raidRolls.rollBagItem(rest)
    elseif command == "free" then
        raidRolls.startFreeRoll()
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
            say(string.format(L["roll timer: %d seconds, tie-break: %d seconds."], raidRolls.rollSeconds(), raidRolls.tieSeconds()))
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
        for _, line in ipairs(HELP) do say(string.format(line, raidRolls.rollSeconds())) end
        for _, line in ipairs(ns.help) do say(line) end
    end
end

