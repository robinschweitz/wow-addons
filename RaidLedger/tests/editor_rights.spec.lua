-- FR-RL-055 (wow-addons#44, decided 2026-12-11): in a raid only editors change the ledger. The raid
-- leader is always an editor, nobody is removed automatically and editors change the list. Since
-- 2026-12-13 the master looter is always an editor too, without anybody's click.
-- Solo and party: editor_rights_groups.spec.lua.
local CREST = "|cffa335ee|Hitem:20513:0:0:0:0:0:0:0:80|h[Abyssal Crest]|h|r"

before_load(function()
    forge.item(20513, { name = "Abyssal Crest", link = CREST, quality = 4 })
end)

local function db() return forge.saved("RaidLedgerDB") end

local function receive(message, sender)
    forge.fire("CHAT_MSG_ADDON", "FLLedger", message, "RAID", sender)
end

local SESSION = "Lead-1281052000"
local function award(n, recipient, by)
    return "A;" .. SESSION .. ";" .. (by or "Lead") .. ";" .. n .. ";1;1281052900;20513;;" .. recipient
        .. ";given;1;ms;50;1;100;" .. recipient .. ";1;;12:01"
end

local function listed(name)
    for _, editor in ipairs(db().editors or {}) do
        if editor == name then return true end
    end
    return false
end

local function chatSays(text)
    for _, line in ipairs(forge.chat()) do
        if string.find(forge.english(line.message or line.text or tostring(line)), text, 1, true) then return true end
    end
    return false
end

local function masterLootTo()   -- raid1 is the master looter (forge.masterLoot)
    forge.masterLoot({})
    forge.fire("PARTY_LOOT_METHOD_CHANGED")
    forge.advance(1, 0.25)
end

test("FR-RL-055 AC-01 in a raid the raid leader is an editor, and their awards count", function()
    forge.raid({ { name = "Tester" }, { name = "Lead", rank = 2 }, "Bob", "Cara" })
    forge.advance(1, 0.25)
    expect(listed("Lead")).toBe(true)
    receive(award(1, "Bob"), "Lead")
    expect(#db().history).toBe(1)
end)

test("FR-RL-055 AC-02 the list is never open: a raider off the list changes nothing", function()
    receive(award(2, "Cara", "Bob"), "Bob")
    expect(#db().history).toBe(1)
    forge.slash("/ledger allow Dora")
    expect(listed("Dora")).toBe(false)
    expect(forge.english(forge.lastChat())).toContain("Only the editors")
end)

test("FR-RL-055 AC-06 a new raid leader is added and the former one stays", function()
    forge.raid({ { name = "Tester" }, { name = "Lead", rank = 1 }, "Bob", { name = "Cara", rank = 2 } })
    forge.fire("PARTY_LEADER_CHANGED")
    forge.advance(1, 0.25)
    expect(listed("Cara")).toBe(true)
    expect(listed("Lead")).toBe(true)
end)

test("FR-RL-055 AC-07 the raid leader cannot be removed", function()
    forge.leader(true)
    forge.raid({ { name = "Bob" }, { name = "Tester", rank = 2 }, "Lead", "Cara", "Dora" })
    forge.advance(1, 0.25)
    expect(listed("Tester")).toBe(true)
    forge.slash("/ledger deny Tester")
    expect(listed("Tester")).toBe(true)
    expect(forge.english(forge.lastChat())).toContain("leads the raid and stays an editor")
    forge.slash("/ledger deny Cara")   -- a former raid leader is removed by hand only
    expect(listed("Cara")).toBe(false)
end)

test("FR-RL-055 AC-03 the master looter is an editor at once, and their awards count", function()
    forge.advance(5, 0.25)   -- what was still to be sent is out
    local before = #forge.addonMessages()
    expect(listed("Bob")).toBe(false)
    masterLootTo()
    expect(listed("Bob")).toBe(true)
    receive(award(3, "Dora", "Bob"), "Bob")
    expect(#db().history).toBe(2)
    expect(RaidLedgerEditorPopup).toBe(nil)   -- nobody is asked any more
    local all = forge.addonMessages()         -- every ledger adds them by itself
    for i = before + 1, #all do expect(string.sub(all[i].message, 1, 2) == "E;").toBe(false) end
end)

test("FR-RL-055 AC-04 the master looter cannot be removed while they have the loot", function()
    forge.slash("/ledger deny Bob")
    expect(listed("Bob")).toBe(true)
    expect(forge.english(forge.lastChat())).toContain("Bob is the master looter and stays an editor.")
    receive("E;" .. (time() + 50) .. ";Lead", "Lead")   -- a shared list without them keeps them
    expect(listed("Lead")).toBe(true)
    expect(listed("Bob")).toBe(true)
end)

test("FR-RL-055 AC-05 a former master looter stays until an editor removes them", function()
    forge.stub("GetLootMethod", function() return "group", nil, nil end)
    forge.fire("PARTY_LOOT_METHOD_CHANGED")
    forge.advance(1, 0.25)
    expect(listed("Bob")).toBe(true)
    forge.slash("/ledger deny Bob")
    expect(listed("Bob")).toBe(false)
    forge.slash("/ledger allow Bob")
end)

test("FR-RL-055 AC-08 editors change the list, a shared list keeps the raid leader, others are refused", function()
    receive("E;" .. (time() + 100) .. ";Bob,Dana", "Bob")
    expect(listed("Dana")).toBe(true)
    expect(listed("Tester")).toBe(true)        -- the raid leader stays on every list
    receive("E;" .. (time() + 200) .. ";Cara", "Cara")
    expect(listed("Cara")).toBe(false)
    expect(listed("Dana")).toBe(true)
end)

test("FR-RL-055 AC-03 a raider who becomes master looter may change the ledger, with or without the raid leader's RaidLedger", function()
    forge.leader(false)
    forge.raid({ { name = "Tester" }, { name = "Mia" }, { name = "Rex", rank = 2 }, "Bob" })
    forge.stub("GetLootMethod", function() return "group", nil, nil end)
    receive("E;" .. (time() + 300) .. ";Rex", "Rex")
    receive("H;2.12.0;1", "Rex")
    forge.advance(1, 0.25)
    expect(listed("Tester")).toBe(false)
    forge.slash("/ledger allow Dora")
    expect(listed("Dora")).toBe(false)
    forge.stub("GetLootMethod", function() return "master", 0, 1 end)   -- the loot comes to you
    forge.fire("PARTY_LOOT_METHOD_CHANGED")
    expect(listed("Tester")).toBe(true)
    forge.slash("/ledger allow Dora")
    expect(listed("Dora")).toBe(true)
end)

test("FR-RL-055 AC-03 an award right after the loot change counts before any loot event", function()
    forge.stub("GetLootMethod", function() return "group", nil, nil end)
    forge.raid({ { name = "Finn" }, { name = "Tester" }, { name = "Rex", rank = 2 }, "Bob" })
    forge.advance(1, 0.25)
    forge.stub("GetLootMethod", function() return "master", nil, 1 end)   -- no event reached this ledger yet
    expect(listed("Finn")).toBe(false)
    local before = #db().history
    receive(award(5, "Bob", "Finn"), "Finn")
    expect(#db().history).toBe(before + 1)
end)

test("FR-RL-055 a change by hand always counts as newer than the list before it", function()
    forge.stub("GetLootMethod", function() return "group", nil, nil end)
    forge.leader(true)
    forge.raid({ { name = "Tester", rank = 2 }, "Rex", "Bob" })
    forge.advance(1, 0.25)
    db().editorsAt = 0
    forge.slash("/ledger allow Rex")
    local ahead = time() + 200   -- Rex's clock is ahead, within what is accepted
    receive("E;" .. ahead .. ";Tester,Rex,Bob", "Rex")
    expect(listed("Bob")).toBe(true)
    forge.slash("/ledger deny Bob")
    expect(listed("Bob")).toBe(false)
    expect(db().editorsAt).toBe(ahead + 1)
    receive("E;" .. ahead .. ";Tester,Rex,Bob", "Rex")   -- the old list again: it does not come back
    expect(listed("Bob")).toBe(false)
    -- A list time an older version saved from the far future does not stay.
    db().editorsAt = 9999999999
    receive("E;" .. (time() + 1) .. ";Tester,Rex,Dora", "Rex")
    expect(listed("Dora")).toBe(true)
end)

test("FR-RL-055 only a character name can be added", function()
    local before = #db().editors
    for _, name in ipairs({ "two words", "B0b", "a|cffb", "a,b", string.rep("x", 25) }) do
        forge.slash("/ledger allow " .. name)
        expect(#db().editors).toBe(before)
        expect(forge.english(forge.lastChat())).toContain("usage: /ledger allow|deny <name>")
    end
    forge.slash("/ledger allow Seelenfänger")
    expect(#db().editors).toBe(before + 1)
end)
