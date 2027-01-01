-- FR-RL-094 (wow-addons#35): an editor who does not lead the group asks for a change of the
-- loot method; the leader's RaidLedger makes it. This file is the loot manager's ledger
-- (Tester), loot_request_leader.spec.lua the leader's.
local calls, method, masterIndex

before_load(function()
    calls, method, masterIndex = {}, "group", nil
    forge.stub("SetLootMethod", function(...) table.insert(calls, { ... }) end)
    forge.stub("GetLootMethod", function() return method, nil, masterIndex end)
end)

local function report(newMethod, index)
    method, masterIndex = newMethod, index
    forge.fire("PARTY_LOOT_METHOD_CHANGED")
end
local function receive(message, sender) forge.fire("CHAT_MSG_ADDON", "FLLedger", message, "RAID", sender) end
-- "Plündermeister" stands for two English texts, so a line is compared in the client's language.
local function said(format, ...)
    local args = { ... }
    for i, value in ipairs(args) do args[i] = forge.L(value) end
    local text = string.format(forge.L(format), unpack(args))
    local n = 0
    for _, line in ipairs(forge.chat()) do
        if string.find(line.message or line.text or tostring(line), text, 1, true) then n = n + 1 end
    end
    return n
end
local function requests()
    local out = {}
    for _, m in ipairs(forge.addonMessages()) do
        if string.find(m.message, "^LM;") then table.insert(out, m.message) end
    end
    return out
end
local function shown() return forge.shown("RaidLedgerLootMethod") end

test("FR-RL-094 AC-04 who is no editor gets no button and cannot ask", function()
    forge.raid({ "Tester", { name = "Lead", rank = 2 }, "Carl" })
    forge.leader(false)
    forge.fire("RAID_ROSTER_UPDATE")
    forge.advance(12, 0.25)
    forge.slash("/ledger lootbutton show")
    expect(shown()).toBe(false)
    forge.slash("/ledger loot master")
    forge.advance(2, 0.25)
    expect(requests()).toEqual({})
    expect(said("Only the editors may change the ledger: %s.", "Lead")).toBe(1)
end)

test("FR-RL-094 AC-06 a leader whose RaidLedger never said hello has to switch by hand", function()
    receive("E;" .. time() .. ";Lead,Tester", "Lead")
    expect(shown()).toBe(true)
    forge.click("RaidLedgerLootMethod")
    forge.advance(7, 0.25)
    expect(requests()).toEqual({})
    expect(calls).toEqual({})
    expect(said("%s does not run RaidLedger and has to switch the loot method by hand.", "Lead")).toBe(1)
    expect(said("the loot method did not change. %s has to switch it by hand.", "Lead")).toBe(0)
end)

test("FR-RL-094 AC-01 the click asks the leader; the button follows the client, not the click", function()
    receive("H;2.13.0;1;;", "Lead")
    forge.click("RaidLedgerLootMethod")
    forge.advance(1, 0.25)
    expect(requests()).toEqual({ "LM;master" })
    expect(calls).toEqual({})
    expect(said("asked %s to switch to %s.", "Lead", "master loot")).toBe(1)
    expect(forge.english(forge.text("RaidLedgerLootMethod"))).toBe("LOOT: GROUP")
    report("master", 3)
    expect(forge.english(forge.text("RaidLedgerLootMethod"))).toBe("LOOT: MASTER (Carl)")
    forge.advance(7, 0.25)
    expect(said("the loot method did not change. %s has to switch it by hand.", "Lead")).toBe(0)
end)

test("FR-RL-094 AC-02 /ledger loot group asks for group loot", function()
    forge.slash("/ledger loot group")
    forge.advance(1, 0.25)
    expect(requests()).toEqual({ "LM;master", "LM;group" })
    report("group")
end)

test("FR-RL-094 AC-07 no change within 5 seconds: the loot manager is told, once", function()
    forge.slash("/ledger loot master")
    forge.advance(4, 0.25)
    expect(said("the loot method did not change. %s has to switch it by hand.", "Lead")).toBe(0)
    forge.advance(8, 0.25)
    expect(said("the loot method did not change. %s has to switch it by hand.", "Lead")).toBe(1)
end)

test("FR-RL-094 only group and master loot can be asked for, and not what already is", function()
    local before = #requests()
    forge.slash("/ledger loot freeforall")
    forge.slash("/ledger loot")
    expect(said("usage: /ledger loot master|group")).toBe(2)
    forge.slash("/ledger loot group")
    expect(said("the loot method is already %s.", "group loot")).toBe(1)
    forge.advance(2, 0.25)
    expect(#requests()).toBe(before)
end)

test("FR-RL-094 AC-09 the switched-off button stays hidden, the command still asks", function()
    local before = #requests()
    forge.slash("/ledger lootbutton off")
    expect(shown()).toBe(false)
    forge.slash("/ledger loot master")
    forge.advance(1, 0.25)
    expect(#requests()).toBe(before + 1)
    report("master", 3)
    forge.slash("/ledger lootbutton show")
    forge.slash("/ledger lootbutton on")
end)

test("FR-RL-094 AC-04 off the editor list the button goes at once", function()
    forge.slash("/ledger lootbutton show")
    expect(shown()).toBe(true)
    receive("E;" .. (time() + 60) .. ";Lead,Carl", "Lead")
    expect(shown()).toBe(false)
end)

test("FR-RL-094 AC-10 the button fits a long name", function()
    receive("E;" .. (time() + 120) .. ";Lead,Carl,Tester", "Lead")
    forge.raid({ "Tester", { name = "Lead", rank = 2 }, "Schattenfürst" })
    forge.leader(false)
    forge.fire("RAID_ROSTER_UPDATE")
    report("master", 3)
    expect(shown()).toBe(true)
    forge.sketch("loot-request", "RaidLedgerLootMethod")
    expect(forge.layoutIssues("RaidLedgerLootMethod")).toEqual({})
    expect(#forge.errors()).toBe(0)
end)
