-- RaidLedger: the master looter of the raid (FR-RL-086, wow-addons#58).
-- The loot method button gives master loot to: the default master looter an
-- editor chose for this raid, else the last player the client reported as
-- master looter in this raid, else the group leader who clicks. A chosen player
-- who is missing means no switch, never the next one.
-- Saved with the raid, like the disenchanter:
--   looter      { name, at, got }   the default; without a name: (automatic)
--   lastLooter  { name, got }       the last master looter
-- `at` orders the changes of all ledgers (the newest wins); `got` is when this
-- ledger learned it, to tell tonight's choice from an earlier group's.
-- Message (prefix FLLedger): ML;<changedAt>;<name, or - for (automatic)>
local _, ns = ...
local L = ns.L
local looter = {}
ns.raidLooter = looter

local MAX_AHEAD = 300   -- a choice more than 5 minutes ahead of our clock is refused

local function db() return ns.ensureDatabase() end
local function inRaid()
    local _, kind = IsInInstance()
    return (GetNumRaidMembers() or 0) > 0 and kind ~= "pvp"
end

-- member: a raid member's name as the client writes it, and whether they are online.
local function member(name)
    for i = 1, GetNumRaidMembers() or 0 do
        local other, _, _, _, _, _, _, online = GetRaidRosterInfo(i)
        if other and ns.lower(other) == ns.lower(name) then return other, online and true or false end
    end
end

-- tonight: learned since this player joined the group.
local function tonight(entry) return entry ~= nil and (entry.got or 0) >= (db().joinedAt or 0) end

-- counts: whether an entry is this raid's. One from before the group counts
-- only once the raid brought along is known to be the group's (FR-RL-088).
local function counts(entry)
    if not entry then return nil end
    if (ns.currentRaid.brought() or not db().session) and not tonight(entry) then return nil end
    return entry
end

local function default() return (counts(db().looter) or {}).name end
local function last() return (counts(db().lastLooter) or {}).name end

local function changedAt()
    local at = (counts(db().looter) or {}).at or 0
    return at <= time() + MAX_AHEAD and at or 0
end

-- record keeps the master looter the client reports; group loot keeps the last one.
local function record()
    if not inRaid() then return end
    ns.currentRaid.look()   -- a new group is noticed before its master looter
    local name = ns.masterLooterName()
    if name and member(name) then db().lastLooter = { name = name, got = time() } end
end

-- looter.target: who gets master loot from the leader's click, or nil when
-- that player is missing (the leader is told).
function looter.target()
    local name = inRaid() and (default() or last())
    if not name then return ns.playerName() end
    local found, online = member(name)
    if found and online then return found end
    ns.say(string.format(
        L["loot method not changed: %s is not in the raid or offline. Choose a master looter in RULES or with /ledger looter."], name))
end

-- looter.share sends the choice to the raid, from an editor's ledger only.
function looter.share()
    if changedAt() == 0 or not inRaid() or not ns.mayEdit() then return end
    ns.syncHooks.queue("ML;" .. changedAt() .. ";" .. (default() or "-"))
end

---------------------------------------------------------------------------
-- Its line in REGELN
---------------------------------------------------------------------------
ns.rules.row("looter", L["Master looter"], L["Gets the loot when the loot method switches to master loot."], 208)
local button = ns.flatButton(RaidLedgerRulesWindow, "", 208, "RaidLedgerMasterLooter")
ns.rules.place("looter", button, 0)
ns.asMenu(button)   -- FR-RL-091

function looter.text() return string.format(L["MASTER LOOTER: %s"], default() or L["(automatic)"]) end
local function refresh() button:SetText(looter.text()) end

-- set: this ledger's player chooses `name`, or nil for (automatic).
local function set(name)
    if not inRaid() then return ns.say(L["the master looter can only be chosen in a raid."]) end
    if not ns.mayEdit() then return ns.say(ns.deniedText()) end
    ns.currentRaid.look()
    local found = name and member(name)
    if name and not found then return ns.say(string.format(L["%s is not in the raid."], name)) end
    db().looter = { name = found, at = math.max(time(), changedAt() + 1), got = time() }
    looter.share()
    ns.say(string.format(L["master looter of the raid: %s (from the next switch to master loot)."], found or L["(automatic)"]))
    refresh()
end

-- looter.accept takes an editor's newer choice (MSG-RL-18); anything malformed
-- or a player who is not in the raid changes nothing (Addon Forge SC-019).
function looter.accept(f, sender)
    if table.getn(f) ~= 3 or not inRaid() then return end
    ns.currentRaid.look()
    local at = string.find(f[2], "^%d+$") and string.len(f[2]) <= 10 and tonumber(f[2])
    if not at or at > time() + MAX_AHEAD or at <= changedAt() then return end
    local name = f[3] ~= "-" and member(f[3]) or nil
    if (f[3] ~= "-" and not name) or not ns.trusts(sender) then return end
    local before = default()
    db().looter = { name = name, at = at, got = time() }
    if name ~= before then
        ns.say(string.format(L["%s set the raid's master looter: %s."], sender, name or L["(automatic)"]))
    end
    refresh()
end

---------------------------------------------------------------------------
-- The raid changes (called by RaidLedger.lua)
---------------------------------------------------------------------------
-- looter.newRaid: NEW RAID goes back to (automatic). An editor's reset gets a
-- time, so that an older choice shared later does not come back; `at` comes
-- with another editor's reset. When the addon itself starts tonight's raid
-- (last week's lock is over), what was chosen since joining stays.
function looter.newRaid(at)
    local data = db()
    local keep = ns.currentRaid.keep ~= nil
    -- Newer than the choice before it, also when its sender's clock was ahead of ours.
    local clearedAt = math.max(at or time(), changedAt() + 1)
    local kept = keep and tonight(data.looter) and data.looter.name
    if not (keep and tonight(data.lastLooter)) then data.lastLooter = nil end
    data.looter = nil
    if at or (ns.groupChannel() and ns.mayEdit()) then
        data.looter = { name = kept or nil, at = clearedAt + (kept and 1 or 0), got = time() }
    end
    if kept then looter.share() end
    record()   -- whoever is master looter now is the new raid's
    refresh()
end

-- looter.switched: another raid is the current one, `raid` when it was saved
-- here. Tonight's choice moves along; otherwise the saved raid's comes back.
-- `group`: an editor continued it for the group, so it counts as chosen now.
function looter.switched(raid, group)
    local data = db()
    raid = raid or {}
    if not (tonight(data.looter) and data.looter.name) then data.looter = raid.looter end
    if not tonight(data.lastLooter) then data.lastLooter = raid.lastLooter end
    if group and data.looter then
        data.looter = { name = data.looter.name, at = math.max(time(), data.looter.at + 1), got = time() }
        looter.share()
    end
    refresh()
end

button:SetScript("OnClick", function(self)
    if not inRaid() or not ns.mayEdit() then return set() end   -- says why not
    ns.openNameMenu(self, L["(automatic)"], set)
end)
button:SetScript("OnHide", function(self) ns.closeNameMenu(self) end)
ns.tip(button, function()
    return L["Who gets master loot when the loot method button switches to it. (automatic): the raid's last master looter."]
        .. "\n" .. string.format(L["Now: %s"], default() or last() or L["the raid leader"])
end)

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("PARTY_LOOT_METHOD_CHANGED")
events:RegisterEvent("RAID_ROSTER_UPDATE")
events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" and ForgeTestBridge and ForgeTestBridge.RegisterFrame then
        ForgeTestBridge:RegisterFrame("RaidLedgerMasterLooter", button)
    end
    record()
    refresh()
end)
RaidLedgerRulesWindow:HookScript("OnShow", refresh)

RaidLedger:RegisterModule("MasterLooter", {
    commands = {
        looter = function(rest)
            local name = ns.trim(rest or "")
            if name == "" then return ns.say(L["usage: /ledger looter <name>|auto"]) end
            set(ns.lower(name) ~= "auto" and name or nil)
        end,
    },
    help = { L["/ledger looter <name>|auto - who gets master loot in this raid (auto: the last master looter)"] },
})
