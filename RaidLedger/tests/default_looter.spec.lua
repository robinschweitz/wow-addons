-- FR-RL-086 (wow-addons#58): the master looter of the raid. The loot method button
-- gives master loot to the default an editor chose, else to the raid's last master
-- looter, else to the leader who clicks. This ledger's player is Tester.
local calls, method, masterIndex

before_load(function()
    calls, method, masterIndex = {}, "group", nil
    forge.stub("SetLootMethod", function(...) table.insert(calls, { ... }) end)
    forge.stub("GetLootMethod", function() return method, nil, masterIndex end)
end)

local function db() return forge.saved("RaidLedgerDB") end
local function report(newMethod, index)
    method, masterIndex = newMethod, index
    forge.fire("PARTY_LOOT_METHOD_CHANGED")
end
local function click()
    calls = {}
    forge.click("RaidLedgerLootMethod")
    return calls
end
local function receive(message, sender) forge.fire("CHAT_MSG_ADDON", "FLLedger", message, "RAID", sender) end
local function said(text)
    for _, line in ipairs(forge.chat()) do
        if string.find(forge.english(line.message or line.text or tostring(line)), text, 1, true) then return true end
    end
    return false
end
local function line() return forge.english(forge.text("RaidLedgerMasterLooter")) end
local function sent(kind, from)
    local out = {}
    for i, m in ipairs(forge.addonMessages()) do
        if i > (from or 0) and string.find(m.message, "^" .. kind .. ";") then table.insert(out, m.message) end
    end
    return out
end
local function raid(bob, carl)
    forge.raid({ { name = "Tester", rank = 2 }, { name = "Bob", online = bob }, { name = "Carl", online = carl }, "Dave" })
    forge.leader(true)
    forge.fire("RAID_ROSTER_UPDATE")
    forge.advance(1, 0.25)
end

test("FR-RL-086 AC-03 a raid that never had master loot: the leader becomes master looter", function()
    raid()
    forge.advance(12, 0.25)
    forge.slash("/ledger lootbutton show")
    expect(click()).toEqual({ { "master", "Tester" } })
end)

test("FR-RL-086 AC-01 the last master looter comes back after group loot", function()
    report("master", 2)
    expect(click()).toEqual({ { "group" } })
    report("group")
    expect(click()).toEqual({ { "master", "Bob" } })
end)

test("FR-RL-086 AC-04 a missing last master looter: no switch, and the leader is told", function()
    raid(false)
    expect(click()).toEqual({})
    expect(said("loot method not changed: Bob is not in the raid or offline")).toBe(true)
    raid()
end)

test("FR-RL-086 AC-06 AC-02 an editor's default wins over the last master looter and is shared", function()
    local before = #forge.addonMessages()
    expect(line()).toBe("MASTER LOOTER: (automatic)")
    forge.slash("/ledger looter carl")
    expect(line()).toBe("MASTER LOOTER: Carl")
    expect(click()).toEqual({ { "master", "Carl" } })
    forge.advance(2, 0.25)
    expect(sent("ML", before)).toEqual({ "ML;" .. db().looter.at .. ";Carl" })
end)

test("FR-RL-086 AC-04 a missing default: no switch, and no fall back to the last one", function()
    raid(true, false)
    expect(click()).toEqual({})
    expect(said("loot method not changed: Carl is not in the raid or offline")).toBe(true)
    forge.raid({ { name = "Tester", rank = 2 }, "Bob", "Dave" })
    forge.leader(true)
    expect(click()).toEqual({})
    raid()
end)

test("FR-RL-086 AC-06 the menu in ITEM RULES sets the default and (automatic)", function()
    forge.frame("RaidLedgerFrame"):Show()
    forge.slash("/ledger settings")
    forge.click("RaidLedgerRulesButton")
    forge.click("RaidLedgerMasterLooter")
    expect(forge.english(forge.text("RaidLedgerNameMenu1Text"))).toBe("(automatic)")
    expect(forge.text("RaidLedgerNameMenu2Text")).toBe("Bob")
    forge.click("RaidLedgerNameMenu2")
    expect(line()).toBe("MASTER LOOTER: Bob")
    expect(forge.shown("RaidLedgerNameMenu")).toBe(false)
    forge.click("RaidLedgerMasterLooter")
    forge.click("RaidLedgerNameMenu1")
    expect(line()).toBe("MASTER LOOTER: (automatic)")
    forge.slash("/ledger looter Carl")
    forge.slash("/ledger looter auto")
    expect(db().looter.name).toBeNil()
    forge.slash("/ledger looter Nobody")
    expect(said("Nobody is not in the raid.")).toBe(true)
    expect(db().looter.name).toBeNil()
    -- the menu is only borrowed: a name box still gets its name below the box
    forge.click("RaidLedgerMasterLooter")
    forge.click("RaidLedgerTabButtonLoot")
    expect(forge.shown("RaidLedgerNameMenu")).toBe(false)
end)

test("FR-RL-086 AC-06 another editor's choice arrives, the newest wins", function()
    forge.slash("/ledger allow Dave")
    local at = db().looter.at
    receive("ML;" .. (at + 5) .. ";Bob", "Dave")
    expect(line()).toBe("MASTER LOOTER: Bob")
    expect(said("Dave set the raid's master looter: Bob.")).toBe(true)
    receive("ML;" .. (at + 4) .. ";Carl", "Dave")
    expect(line()).toBe("MASTER LOOTER: Bob")
    receive("ML;" .. (at + 6) .. ";-", "Dave")
    expect(line()).toBe("MASTER LOOTER: (automatic)")
end)

test("FR-RL-086 AC-10 a ledger that asks gets the choice", function()
    forge.slash("/ledger looter Carl")
    forge.advance(5, 0.25)
    local before = #forge.addonMessages()
    receive("HQ;Bob", "Bob")
    forge.advance(5, 0.25)
    expect(sent("ML", before)).toEqual({ "ML;" .. db().looter.at .. ";Carl" })
end)

test("FR-RL-086 AC-09 a reload keeps the default and the last master looter", function()
    forge.reload()
    raid()
    forge.advance(12, 0.25)
    expect(line()).toBe("MASTER LOOTER: Carl")
    forge.slash("/ledger looter auto")
    forge.slash("/ledger lootbutton show")
    expect(click()).toEqual({ { "master", "Bob" } })
    forge.slash("/ledger looter Carl")
end)

test("FR-RL-086 AC-09 NEW RAID goes back to (automatic) and the leader; an older choice stays away", function()
    local old = db().looter.at
    forge.advance(5, 0.25)
    forge.slash("/ledger newraid confirm")
    expect(line()).toBe("MASTER LOOTER: (automatic)")
    expect(click()).toEqual({ { "master", "Tester" } })
    forge.slash("/ledger allow Dave")
    receive("ML;" .. old .. ";Carl", "Dave")
    expect(line()).toBe("MASTER LOOTER: (automatic)")
end)

test("FR-RL-086 NEW RAID under master loot: the master looter of now is the new raid's", function()
    report("master", 2)
    forge.advance(2, 0.25)
    forge.slash("/ledger newraid confirm")
    report("group")
    expect(click()).toEqual({ { "master", "Bob" } })
end)

test("FR-RL-086 another editor's NEW RAID clears the choice here too", function()
    forge.slash("/ledger looter Carl")
    forge.advance(5, 0.25)
    receive("N;Dave-" .. time(), "Dave")
    expect(line()).toBe("MASTER LOOTER: (automatic)")
end)

test("FR-RL-086 a choice made before the first loot survives following the group's raid", function()
    forge.slash("/ledger looter Carl")
    forge.advance(5, 0.25)
    receive("A;Dave-" .. time() .. ";Dave;1;1;" .. time() .. ";20513;;Bob;given;1;ms;50;1;100;Bob;1;;12:01", "Dave")
    expect(string.sub(db().session, 1, 5)).toBe("Dave-")
    expect(line()).toBe("MASTER LOOTER: Carl")
end)

test("FR-RL-086 a new group does not take over the last group's choice", function()
    forge.raid({})
    forge.fire("RAID_ROSTER_UPDATE")
    forge.advance(70, 0.5)
    raid()
    expect(line()).toBe("MASTER LOOTER: (automatic)")
    expect(click()).toEqual({ { "master", "Tester" } })
end)

test("FR-RL-086 AC-07 a raider who is no editor is refused, outside a raid nobody chooses", function()
    forge.raid({ "Tester", { name = "Lead", rank = 2 }, "Bob", "Carl" })
    forge.leader(false)
    forge.fire("RAID_ROSTER_UPDATE")
    forge.slash("/ledger deny Tester")
    db().editors = { "Lead" }
    local before = db().looter
    forge.slash("/ledger looter Bob")
    expect(forge.english(forge.lastChat())).toContain("Only the editors")
    expect(db().looter == before).toBe(true)
    forge.raid({})
    forge.slash("/ledger looter Bob")
    expect(said("the master looter can only be chosen in a raid.")).toBe(true)
    expect(#forge.errors()).toBe(0)
end)

test("FR-RL-086 CONTINUE THIS RAID brings the saved raid's master looter back", function()
    forge.raid({ { name = "Tester", rank = 2 }, "Bob", "Carl", "Dave" })
    forge.leader(true)
    forge.fire("RAID_ROSTER_UPDATE")
    forge.advance(12, 0.25)
    forge.slash("/ledger allow Dave")
    receive("A;Dave-" .. time() .. ";Dave;1;1;" .. time() .. ";20513;;Bob;given;1;ms;50;1;100;Bob;1;;12:01", "Dave")
    forge.slash("/ledger looter Bob")
    forge.advance(5, 0.25)
    forge.slash("/ledger newraid confirm")
    expect(db().raids[1].looter.name).toBe("Bob")
    expect(line()).toBe("MASTER LOOTER: (automatic)")
    forge.advance(5, 0.25)
    local before = #forge.addonMessages()
    StaticPopupDialogs["RAIDLEDGER_REOPEN_RAID"].OnAccept(nil, db().raids[1])
    expect(line()).toBe("MASTER LOOTER: Bob")
    forge.advance(3, 0.25)
    expect(sent("ML", before)).toEqual({ "ML;" .. db().looter.at .. ";Bob" })
    expect(#forge.errors()).toBe(0)
end)
