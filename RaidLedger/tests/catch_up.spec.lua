-- FR-RL-080 (wow-addons#39, raid of 2026-12-10: "bei mir ist nicht immer alles
-- in VERGABEN gelandet, was beim Plündermeister im Ledger drin war"), seen from
-- a raider's ledger: it notices what it lacks and asks for it.
local CREST = "|cffa335ee|Hitem:20513:0:0:0:0:0:0:0:80|h[Abyssal Crest]|h|r"

before_load(function()
    forge.setSaved("RaidLedgerDB", { editors = { "Lead" }, editorsRaid = true })
    forge.item(20513, { name = "Abyssal Crest", link = CREST, quality = 4 })
end)

local function db() return forge.saved("RaidLedgerDB") end
local function receive(message, sender) forge.fire("CHAT_MSG_ADDON", "FLLedger", message, "RAID", sender or "Lead") end
local function mark() return #forge.addonMessages() end
local function sentSince(before, start)
    local out = {}
    for i, m in ipairs(forge.addonMessages()) do
        if i > before and string.sub(m.message, 1, string.len(start)) == start then table.insert(out, m.message) end
    end
    return out
end
local function awardFrom(session, id, sender, origin, rev)
    receive(table.concat({ "A", session, origin or "Lead", id, rev or 1, time() - 1000 + id, 20513, "", "Bob", "given", 1,
        "ms", 50, 1, 100, "Bob", 1, "", "21:00" }, ";"), sender)
end
local function lootMaster(index) forge.stub("GetLootMethod", function() return "master", nil, index end) end
local RAID = { "Tester", { name = "Lead", rank = 2 }, "Bob", "Loot" }
local TONIGHT

test("FR-RL-080 invited long after the login, the ledger asks for the raid's awards", function()
    forge.advance(30, 0.25)
    local before = mark()
    forge.raid(RAID)
    lootMaster(2)
    forge.advance(20, 0.25)
    expect(sentSince(before, "Q;")).toEqual({ "Q;-;Tester" })
end)

test("FR-RL-080 a master looter's overview shows the gaps, and exactly those are asked for", function()
    TONIGHT = "Lead-" .. (time() - 600)
    awardFrom(TONIGHT, 1)
    awardFrom(TONIGHT, 2)
    awardFrom(TONIGHT, 4)
    expect(#db().history).toBe(3)
    local before = mark()
    -- 1 is complete, 2 was corrected, 3 is lost, 4 lacks its two rolls.
    receive("V;" .. TONIGHT .. ";Lead;;1:1:0,2:2:0,3:1:0,4:1:2")
    forge.advance(2, 0.25)
    expect(sentSince(before, "M;")).toEqual({ "M;" .. TONIGHT .. ";Lead;Lead;2,3,4" })
    awardFrom(TONIGHT, 3)
    awardFrom(TONIGHT, 2, "Lead", "Lead", 2)
    receive("L;" .. TONIGHT .. ";Lead;4;1;1;Bob,50,1,100,1,,0/Loot,20,1,100,1,,0")
    expect(#db().history).toBe(4)
    before = mark()
    receive("V;" .. TONIGHT .. ";Lead;;1:1:0,2:2:0,3:1:0,4:1:2")
    forge.advance(2, 0.25)
    expect(#sentSince(before, "M;")).toBe(0)      -- nothing is missing now
end)

test("FR-RL-080 an award that never comes is asked for three times only", function()
    local before = mark()
    for _ = 1, 6 do
        receive("V;" .. TONIGHT .. ";Lead;;9:1:0")
        forge.advance(60, 0.5)
    end
    expect(#sentSince(before, "M;")).toBe(3)
end)

test("FR-RL-080 a raider sends no overview and answers no request", function()
    local before = mark()
    receive("M;" .. TONIGHT .. ";Lead;Tester;1", "Bob")
    forge.advance(130, 0.5)
    expect(#sentSince(before, "V;")).toBe(0)
    expect(#sentSince(before, "A;")).toBe(0)
end)

test("FR-RL-080 an overview of an older raid brings nothing back", function()
    forge.stub("GetLootMethod", function() return "group" end)
    local before = mark()
    receive("V;Lead-" .. (time() - 90000) .. ";Lead;;1:1:0")
    forge.advance(2, 0.25)
    expect(#sentSince(before, "M;")).toBe(0)
    expect(db().session).toBe(TONIGHT)
    expect(#db().raids).toBe(0)
    lootMaster(2)
end)

test("FR-RL-080 awards refused because the sender was no editor are asked for once they are one", function()
    awardFrom(TONIGHT, 1, "Loot", "Loot")
    receive("H;2.12.0;1")                            -- the raid leader runs RaidLedger
    expect(#db().history).toBe(4)
    forge.advance(3, 0.25)
    local before = mark()
    expect(#sentSince(before, "Q;")).toBe(0)
    receive("E;" .. (time() + 5) .. ";Lead,Loot")
    forge.advance(5, 0.25)
    expect(#sentSince(before, "Q;")).toBe(1)
end)
