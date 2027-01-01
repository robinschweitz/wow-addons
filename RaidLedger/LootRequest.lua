-- RaidLedger: an editor asks the group leader for another loot method (FR-RL-094,
-- wow-addons#35). In 3.3.5a only the group's leader can change it, but often another
-- player hands out the loot: their loot method button (Raid.lua) and /ledger loot send a
-- request, and the leader's RaidLedger makes the change at once and says who asked.
-- Message (prefix FLLedger): LM;<master|group>
-- It names no player: master loot goes to the raid's master looter (FR-RL-086).
local _, ns = ...
local L = ns.L
local request = {}
ns.lootRequest = request

local ANSWER_TIME = 5   -- seconds until the loot manager is told that nothing changed
local NAMES = { master = L["master loot"], group = L["group loot"] }
local waiting           -- { method, leader, till }: our request the client has not confirmed yet

-- leaderName: who leads the party or raid, nil without a group.
local function leaderName()
    for i = 1, GetNumRaidMembers() or 0 do
        local name, rank = GetRaidRosterInfo(i)
        if name and rank == 2 then return name end
    end
    if (GetNumRaidMembers() or 0) > 0 or (GetNumPartyMembers() or 0) == 0 then return nil end
    local index = GetPartyLeaderIndex()
    return UnitName(index and index > 0 and "party" .. index or "player")
end

local function inBattleground()
    local _, kind = IsInInstance()
    return kind == "pvp"
end

-- request.may: whether this player is a loot manager, an editor who does not lead the group.
function request.may()
    return ns.groupChannel() ~= nil and not inBattleground() and not ns.leadsGroup() and ns.mayEdit()
end

-- change is the leader's switch: to group loot, or to master loot with the raid's
-- master looter, by name: the client reads the argument as a player name, so "player"
-- would not work (live run 62c8ab7d3742). Nobody is switched to when that player is missing.
function request.change(method)
    if method == "group" then return SetLootMethod("group") end
    local name = ns.raidLooter.target()
    if name then SetLootMethod("master", name) end
end

-- request.ask sends this player's request to the leader.
function request.ask(method)
    if not ns.groupChannel() or inBattleground() then return ns.say(L["not in a group."]) end
    if GetLootMethod() == method then
        return ns.say(string.format(L["the loot method is already %s."], NAMES[method]))
    end
    if ns.leadsGroup() then return request.change(method) end
    if not ns.mayEdit() then return ns.say(ns.deniedText()) end
    local leader = leaderName()
    if not leader then return end
    local user = ns.ledgerUsers()[ns.lower(leader)]
    if not (user and user.ledger) then
        return ns.say(string.format(L["%s does not run RaidLedger and has to switch the loot method by hand."], leader))
    end
    waiting = { method = method, leader = leader, till = GetTime() + ANSWER_TIME }
    ns.syncHooks.urgent("LM;" .. method)
    ns.say(string.format(L["asked %s to switch to %s."], leader, NAMES[method]))
end

-- accept makes the change an editor asks the leader for (MSG-RL-19). Anything else is
-- dropped: another method, more fields, a sender who is no editor (Addon Forge SC-019).
local function accept(f, sender)
    local method = f[2]
    if table.getn(f) ~= 2 or not NAMES[method or ""] then return end
    if not ns.leadsGroup() or inBattleground() or not ns.trusts(sender) or GetLootMethod() == method then return end
    ns.say(string.format(L["%s asked for %s."], sender, NAMES[method]))
    request.change(method)
end

local events = CreateFrame("Frame")
events:RegisterEvent("PARTY_LOOT_METHOD_CHANGED")
events:SetScript("OnEvent", function()
    if waiting and GetLootMethod() == waiting.method then waiting = nil end
end)
events:SetScript("OnUpdate", function()
    if not waiting or GetTime() < waiting.till then return end
    local leader = waiting.leader
    waiting = nil
    if ns.groupChannel() then
        ns.say(string.format(L["the loot method did not change. %s has to switch it by hand."], leader))
    end
end)

RaidLedger:RegisterModule("LootRequest", {
    commands = {
        loot = function(rest)
            local method = ns.lower(ns.trim(rest or ""))
            if not NAMES[method] then return ns.say(L["usage: /ledger loot master|group"]) end
            request.ask(method)
        end,
    },
    messages = { LM = accept },
    help = { L["/ledger loot master|group - switch the loot method, or ask the group leader to"] },
})
