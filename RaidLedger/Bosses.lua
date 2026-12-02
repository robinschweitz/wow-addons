-- RaidLedger boss names (FR-RL-040): which boss an item or award came from.
-- The core keeps each loot source's creature ID (`npc`, exported to the
-- website) and, for chests, the boss of the last boss fight (`boss`). This
-- file turns them into names, in this order:
--   1. the name the client gave that creature when its loot was taken
--      (RaidLedgerDB.npcNames, so it is in the client's language),
--   2. the built-in table below (always for bosses made of several creatures,
--      such as the Blood Prince Council),
--   3. the creature ID itself.
-- Names are learned only for creatures whose loot was taken, so the saved
-- list stays as small as the loot list.
local _, ns = ...
local L = ns.L

local CHEST_WINDOW = 300   -- seconds after a boss fight in which a chest belongs to it

-- Icecrown Citadel. `fixed` bosses consist of several creatures and always
-- show the table's name. ASSUMPTION: the gunship's and Valithria's IDs are the
-- units the client shows during those fights (boss1-boss4 or the target);
-- to be checked live.
local BOSSES = {
    [36612] = { name = "Lord Marrowgar" },
    [36855] = { name = "Lady Deathwhisper" },
    [36948] = { name = "Gunship Battle", fixed = true },   -- Muradin Bronzebeard
    [36939] = { name = "Gunship Battle", fixed = true },   -- High Overlord Saurfang
    [37540] = { name = "Gunship Battle", fixed = true },   -- The Skybreaker
    [37215] = { name = "Gunship Battle", fixed = true },   -- Orgrim's Hammer
    [37813] = { name = "Deathbringer Saurfang" },
    [36626] = { name = "Festergut" },
    [36627] = { name = "Rotface" },
    [36678] = { name = "Professor Putricide" },
    [37970] = { name = "Blood Prince Council", fixed = true },   -- Prince Valanar
    [37972] = { name = "Blood Prince Council", fixed = true },   -- Prince Keleseth
    [37973] = { name = "Blood Prince Council", fixed = true },   -- Prince Taldaram
    [37955] = { name = "Blood-Queen Lana'thel" },
    [36789] = { name = "Valithria Dreamwalker" },
    [36853] = { name = "Sindragosa" },
    [36597] = { name = "The Lich King" },
}

local bosses = {}
ns.bosses = bosses

-- npcFromGUID reads the creature ID from a 3.3.5a GUID (same rule as the core).
local function npcFromGUID(guid)
    if type(guid) ~= "string" then return nil end
    local kind = string.sub(guid, 3, 5)
    if kind ~= "F13" and kind ~= "F15" then return nil end
    return tonumber(string.sub(guid, 9, 12), 16)
end

local function names()
    local db = ns.ensureDatabase()
    db.npcNames = db.npcNames or {}
    return db.npcNames
end

-- ns.learnName keeps the client's name of a creature whose loot was taken.
function ns.learnName(npc, name)
    npc = tonumber(npc)
    if not npc or type(name) ~= "string" then return end
    name = ns.field(ns.trim(name))
    -- A creature the client does not know yet is "Unknown" (UNKNOWNOBJECT).
    if name == "" or name == (UNKNOWNOBJECT or "Unknown") then return end
    names()[npc] = name
end

-- bosses.nameOf: the name of creature `npc`, or nil without an ID.
function bosses.nameOf(npc)
    npc = tonumber(npc)
    if not npc then return nil end
    local known = BOSSES[npc]
    if known and known.fixed then return L[known.name] end
    local learned = names()[npc]
    if learned then return learned end
    if known then return L[known.name] end
    return string.format(L["NPC %d"], npc)
end

-- bosses.sourceOf: where an active entry or award came from ("Other" when
-- neither a corpse nor a recent boss fight is known).
function bosses.sourceOf(x)
    if not x then return nil end
    return bosses.nameOf(x.boss) or bosses.nameOf(x.npc) or L["Other"]
end

-- ns.addSourceLine adds "From: <boss>" to the shown tooltip.
function ns.addSourceLine(x)
    local source = bosses.sourceOf(x)
    if source then GameTooltip:AddLine(string.format(L["From: %s"], source), 0.75, 0.85, 0.92) end
end

---------------------------------------------------------------------------
-- The last boss fight, for chests (gunship, Valithria): a boss unit
-- (boss1-boss4), or a target or group member's target that is a known boss
-- or classified "worldboss". The fight's time moves on while the boss is seen
-- and when combat ends after it was seen.
---------------------------------------------------------------------------
local lastBoss          -- { npc, name, at }
local seenInCombat = false

local function noteBoss(unit)
    -- A dead boss (its corpse targeted for loot) is no fight that goes on.
    if not UnitExists(unit) or UnitIsPlayer(unit) or UnitIsDead(unit) then return false end
    local npc = npcFromGUID(UnitGUID(unit))
    if not npc then return false end
    local classification = UnitClassification and UnitClassification(unit)
    if not BOSSES[npc] and classification ~= "worldboss" and not string.find(unit, "^boss") then return false end
    lastBoss = { npc = npc, name = UnitName(unit), at = time() }
    if UnitAffectingCombat("player") then seenInCombat = true end
    return true
end

function bosses.scan()
    for i = 1, 4 do noteBoss("boss" .. i) end
    noteBoss("target")
    local prefix, count = "raid", GetNumRaidMembers() or 0
    if count == 0 then prefix, count = "party", GetNumPartyMembers() or 0 end
    for i = 1, count do noteBoss(prefix .. i .. "target") end
end

-- ns.chestBoss: the creature ID of the boss whose fight ended at most
-- CHEST_WINDOW seconds ago, for loot that comes from no corpse.
function ns.chestBoss()
    if not lastBoss or time() - lastBoss.at > CHEST_WINDOW then return nil end
    ns.learnName(lastBoss.npc, lastBoss.name)
    return lastBoss.npc
end

---------------------------------------------------------------------------
-- /ledger bosses: the shown raid's awards per boss, in the order of their
-- first award.
---------------------------------------------------------------------------
function bosses.report(raid)
    local order, groups = {}, {}
    for i = table.getn(raid.history or {}), 1, -1 do   -- history is newest first
        local record = raid.history[i]
        if record.state ~= "deleted" then
            local source = bosses.sourceOf(record)
            if not groups[source] then
                groups[source] = {}
                table.insert(order, source)
            end
            table.insert(groups[source], record)
        end
    end
    if table.getn(order) == 0 then
        ns.say(L["no awards to list by boss."])
        return
    end
    for _, source in ipairs(order) do
        local list = groups[source]
        ns.say(string.format(L["%s: %d item(s)"], source, table.getn(list)))
        for _, record in ipairs(list) do
            ns.say(string.format("  %s -> %s", record.item or "?", record.recipient or "?"))
        end
    end
end

local commands, help = {}, {}   -- registered at the end (FR-RL-060)
commands.bosses = function()
    bosses.report(ns.core.shownRaid())
end
table.insert(help, L["/ledger bosses - the shown raid's loot per boss"])

local events = CreateFrame("Frame")
events:RegisterEvent("INSTANCE_ENCOUNTER_ENGAGE_UNIT")
events:RegisterEvent("PLAYER_TARGET_CHANGED")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:RegisterEvent("UNIT_TARGET")
events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_DISABLED" then
        seenInCombat = false
        bosses.scan()
    elseif event == "PLAYER_REGEN_ENABLED" then
        if lastBoss and seenInCombat then lastBoss.at = time() end
        seenInCombat = false
    elseif event == "UNIT_TARGET" then
        -- Raid members change targets all the time: scan at most once a
        -- second, and only in combat.
        if UnitAffectingCombat("player") and GetTime() >= (bosses.nextScan or 0) then
            bosses.nextScan = GetTime() + 1
            bosses.scan()
        end
    else
        bosses.scan()
    end
end)

RaidLedger:RegisterModule("Bosses", { commands = commands, help = help })   -- FR-RL-060
