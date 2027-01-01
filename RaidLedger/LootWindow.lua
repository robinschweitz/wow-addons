-- RaidLedger's loot window: what lies on the corpse or in the chest, the
-- master-loot handouts (recorded once the client confirms them) and the items
-- parked with a raider. Split off RaidLedger.lua (wow-addons#60).
local _, ns = ...
local L = ns.L
local ui, work = ns.ui, ns.work
local ledger = ns.ledger   -- what RaidLedger.lua offers
local looting, roster, saved, sharing = ledger.looting, ledger.roster, ledger.saved, ledger.sharing
local MAX_ACTIVE, NO_TALLY, announceAward = ledger.MAX_ACTIVE, ledger.NO_TALLY, ledger.announceAward
local ensureDatabase, field, finishLaterRoll = ledger.ensureDatabase, ledger.field, ledger.finishLaterRoll
local isPlayer, isToken, itemIDFromLink = ledger.isPlayer, ledger.isToken, ledger.itemIDFromLink
local lower, npcFromGUID, patternFromFormat = ledger.lower, ledger.npcFromGUID, ledger.patternFromFormat
local patterns, playerName, recordAward = ledger.patterns, ledger.playerName, ledger.recordAward
local selectedEntry, startLaterRoll = ledger.selectedEntry, ledger.startLaterRoll
local stateLabels, trim = ledger.stateLabels, ledger.trim

-- lootSlotOf returns the slot of `entry` in the open master-loot window, if any.
local function lootSlotOf(entry)
    if not entry then return nil end
    local method = GetLootMethod()
    if method ~= "master" then return nil end
    for slot, info in pairs(work.lootSlots) do
        if info.entry == entry and GetLootSlotLink(slot) == info.link then return slot end
    end
end

local function candidateIndex(name)
    for i = 1, 40 do
        local candidate = GetMasterLootCandidate(i)
        if candidate and lower(candidate) == lower(name) then return i end
    end
end

-- The loot source identifies a corpse or chest across reopened loot windows:
-- the dead target's GUID, else the dead corpse under the mouse (a right-click
-- loots without targeting), else the latest creature death (chests).
local function ensureWindowSource()
    if work.windowKey then return end
    work.windowCount = work.windowCount + 1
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
        work.windowKey, work.windowNpc = guid, npcFromGUID(guid)
        if ns.learnName then ns.learnName(work.windowNpc, name) end
        roster.windowBoss = ns.corpseBoss and ns.corpseBoss(work.windowNpc) or nil   -- FR-RL-064
        -- FR-RL-074: a corpse that is no boss is trash; its items are checked one by one.
        roster.windowTrash = not (worldBoss or (ns.isBossNpc and ns.isBossNpc(work.windowNpc)))
        -- FR-RL-078: a world boss's own corpse is its boss, also when no table names it.
        if worldBoss and not roster.windowBoss then roster.windowBoss, roster.windowOwnBoss = work.windowNpc, true end
    elseif work.lastKill then
        work.windowKey, work.windowNpc = "kill:" .. work.lastKill.guid, work.lastKill.npc
        if ns.learnName then ns.learnName(work.lastKill.npc, work.lastKill.name) end
        roster.windowChest = ns.chestName and ns.chestName() or nil   -- FR-RL-063
        roster.windowBoss = ns.chestBoss and ns.chestBoss(roster.windowChest) or nil
    else
        work.windowKey, work.windowNpc = "window:" .. work.windowCount, nil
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
    local key = work.windowKey .. ":" .. item
    seen[key] = (seen[key] or 0) + 1
    local copies = work.drops[key] or {}
    work.drops[key] = copies
    local entry = copies[seen[key]]
    if entry then
        work.lootSlots[slot] = { entry = entry, link = item, key = key }
        return
    end
    -- Identical tokens from one corpse are one bundle, rolled once (raid
    -- feedback 2026-10-19), while nothing has been rolled for it yet.
    if isToken(item) then
        for _, other in ipairs(work.active) do
            if other.window == work.windowKey and other.item == item and not other.later and not other.rollLog then
                other.count = (other.count or 1) + 1
                table.insert(copies, other)
                work.lootSlots[slot] = { entry = other, link = item, key = key }
                ui.refresh()
                return
            end
        end
    end
    entry = { slot = slot, item = item, npc = work.windowNpc, boss = roster.windowBoss, chest = roster.windowChest, rolls = {},
        window = work.windowKey, lootedAt = ns.lootTime.now() }   -- the first look at it (FR-RL-087)
    table.insert(copies, entry)
    table.insert(roster.windowEntries, entry)
    work.lootSlots[slot] = { entry = entry, link = item, key = key }
    table.insert(work.active, 1, entry)
    while table.getn(work.active) > MAX_ACTIVE do table.remove(work.active) end
    -- New loot needs attention: leave the roll log of an old award.
    if not selectedEntry() then work.selected = entry end
    ui.refresh()
end

local function captureMasterLoot()
    local count = GetNumLootItems() or 0
    local oldSlots, changed = work.lootSlots, false
    work.lootSlots = {}
    local seen = {}
    for slot = 1, count do
        if work.handedSlots[slot] and work.handedSlots[slot] == GetLootSlotLink(slot) then
            -- Handed out, not emptied yet: it is no copy left on the source.
            changed = changed or oldSlots[slot] ~= nil
        else
            work.handedSlots[slot] = nil
            addMasterLootItem(slot, seen)
        end
    end
    for slot, old in pairs(oldSlots) do
        local current = work.lootSlots[slot]
        if not current or current.entry ~= old.entry or current.link ~= old.link then changed = true end
    end
    for slot in pairs(work.lootSlots) do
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
    if not work.windowKey or not ns.lootWindowBoss or roster.windowOwnBoss then return end
    local boss
    if roster.windowCorpse then boss = ns.corpseBoss and ns.corpseBoss(work.windowNpc) else boss = ns.lootWindowBoss() end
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
    local copies = info and info.key and work.drops[info.key]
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

-- completeMasterHandout changes the ledger only after the client confirms the
-- recipient received the item. GiveMasterLoot itself can be rejected silently.
local function completeMasterHandout(pending)
    local slot, info, entry = pending.slot, pending.info, pending.entry
    forgetCopy(info)
    work.handedSlots[slot] = pending.link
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
    local info = work.lootSlots[slot]
    local link = (info and info.link) or GetLootSlotLink(slot)
    if not name or not link then return end
    local mode = parkSlots[slot]
    parkSlots[slot] = nil
    local entry = info and info.entry or { item = link, npc = work.windowNpc, boss = roster.windowBoss, chest = roster.windowChest,
        rolls = {} }
    work.pendingHandouts[slot] = { slot = slot, info = info, entry = entry, link = link, name = name, mode = mode, at = GetTime() }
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
    for slot, pending in pairs(work.pendingHandouts) do
        if itemIDFromLink(pending.link) == itemID and lower(pending.name) == lower(name) then
            work.pendingHandouts[slot] = nil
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

-- What the other files use of this one.
looting.captureMasterLoot, looting.onLootMessage = captureMasterLoot, onLootMessage
looting.parkSlots = parkSlots
ns.core.lootSlotOf = lootSlotOf
ns.ruleHooks.candidateIndex = candidateIndex
