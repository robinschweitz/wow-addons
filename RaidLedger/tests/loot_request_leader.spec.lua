-- FR-RL-094 (wow-addons#35): the group leader's ledger (Tester) makes the change an editor asks for.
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
local function asked(message, sender)
    calls = {}
    forge.fire("CHAT_MSG_ADDON", "FLLedger", message, "RAID", sender)
    return calls
end
-- "Plündermeister" stands for two English texts, so a line is compared in the client's language.
local function said(format, ...)
    local args = { ... }
    for i, value in ipairs(args) do args[i] = forge.L(value) end
    local text = string.format(forge.L(format), unpack(args))
    for _, line in ipairs(forge.chat()) do
        if string.find(line.message or line.text or tostring(line), text, 1, true) then return true end
    end
    return false
end
local function raid(carl)
    forge.raid({ { name = "Tester", rank = 2 }, "Bob", { name = "Carl", online = carl }, "Dave" })
    forge.leader(true)
    forge.fire("RAID_ROSTER_UPDATE")
    forge.advance(1, 0.25)
end

test("FR-RL-094 AC-01 (FR-RL-086 AC-05) an editor's request gives master loot to the raid's master looter at once", function()
    raid()
    forge.advance(12, 0.25)
    forge.slash("/ledger allow Bob")
    forge.slash("/ledger looter Carl")
    expect(asked("LM;master", "Bob")).toEqual({ { "master", "Carl" } })
    expect(said("%s asked for %s.", "Bob", "master loot")).toBe(true)
end)

test("FR-RL-094 AC-02 an editor's request switches to group loot", function()
    report("master", 3)
    expect(asked("LM;group", "Bob")).toEqual({ { "group" } })
    expect(said("%s asked for %s.", "Bob", "group loot")).toBe(true)
end)

test("FR-RL-094 what already is changes nothing", function()
    expect(asked("LM;master", "Bob")).toEqual({})
    report("group")
    expect(asked("LM;group", "Bob")).toEqual({})
end)

test("FR-RL-094 AC-03 AC-05 a request never names the master looter", function()
    expect(asked("LM;master;Bob", "Bob")).toEqual({})
    expect(asked("LM;freeforall", "Bob")).toEqual({})
end)

test("FR-RL-094 AC-04 who is no editor changes nothing", function()
    expect(asked("LM;master", "Dave")).toEqual({})
    expect(said("%s asked for %s.", "Dave", "master loot")).toBe(false)
end)

test("FR-RL-094 a missing master looter: nothing switches and the leader is told who is missing", function()
    raid(false)
    expect(asked("LM;master", "Bob")).toEqual({})
    expect(said("loot method not changed: %s is not in the raid or offline. Choose a master looter in RULES or with /ledger looter.", "Carl")).toBe(true)
    raid()
end)

test("FR-RL-094 AC-08 the leader's own click and command switch directly", function()
    forge.slash("/ledger lootbutton show")
    calls = {}
    forge.click("RaidLedgerLootMethod")
    expect(calls).toEqual({ { "master", "Carl" } })
    calls = {}
    forge.slash("/ledger loot master")
    expect(calls).toEqual({ { "master", "Carl" } })
    for _, m in ipairs(forge.addonMessages()) do expect(string.find(m.message, "^LM;")).toBeNil() end
end)

test("FR-RL-094 a ledger that does not lead the group leaves a request alone", function()
    forge.raid({ "Tester", { name = "Lead", rank = 2 }, "Bob", "Carl" })
    forge.leader(false)
    forge.fire("RAID_ROSTER_UPDATE")
    expect(asked("LM;master", "Lead")).toEqual({})
    expect(#forge.errors()).toBe(0)
end)
