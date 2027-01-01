-- FR-RL-080 (wow-addons#39), seen from the master looter's ledger: it keeps what
-- waits while the group is gone for a moment, sends overviews and fills gaps.
local CREST = "|cffa335ee|Hitem:20513:0:0:0:0:0:0:0:80|h[Abyssal Crest]|h|r"

before_load(function()
    forge.setSaved("RaidLedgerDB", { editors = { "Tester", "Alice" }, editorsRaid = true })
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
local RAID = { { name = "Tester", rank = 2 }, "Alice", "Bob" }

local function award(n)
    for _ = 1, n do
        forge.openLoot({ { id = 20513 } })
        forge.type("RaidLedgerRecipient", "Bob")
        forge.click("RaidLedgerAward")
        forge.closeLoot()
    end
end

test("FR-RL-080 awards that wait while the group is gone for a moment are sent afterwards", function()
    forge.frame("RaidLedgerFrame"):Show()
    forge.leader(true)
    forge.raid(RAID)
    forge.advance(30, 0.25)
    local before = mark()
    award(3)
    expect(#db().history).toBe(3)
    forge.raid({})
    forge.advance(5, 0.25)
    award(1)                                         -- recorded meanwhile
    expect(#sentSince(before, "A;")).toBe(0)
    forge.raid(RAID)
    forge.advance(20, 0.25)
    local seen = {}
    for _, m in ipairs(sentSince(before, "A;")) do seen[string.match(m, "^A;[^;]*;Tester;(%d+);")] = true end
    expect(seen).toEqual({ ["1"] = true, ["2"] = true, ["3"] = true, ["4"] = true })
end)

test("FR-RL-080 once a minute the group gets an overview of our awards", function()
    lootMaster(1)
    local before = mark()
    forge.advance(125, 0.25)
    local sent = sentSince(before, "V;")
    expect(#sent).toBe(2)
    expect(sent[1]).toBe("V;" .. db().session .. ";Tester;;4:1:0,3:1:0,2:1:0,1:1:0")
end)

test("FR-RL-080 a raider's request is answered with exactly those awards, once for everyone", function()
    local before = mark()
    receive("M;" .. db().session .. ";Tester;Tester;2,4,77", "Bob")
    receive("M;" .. db().session .. ";Tester;Tester;2,4", "Alice")
    receive("M;" .. db().session .. ";Tester;Alice;1", "Bob")      -- Alice is asked, not we
    forge.advance(5, 0.25)
    local ids = {}
    for _, m in ipairs(sentSince(before, "A;")) do table.insert(ids, string.match(m, "^A;[^;]*;Tester;(%d+);")) end
    expect(ids).toEqual({ "2", "4" })
end)

test("FR-RL-080 an editor who missed a correction gets it from us", function()
    forge.slash("/ledger allow Alice")               -- the raid came back: its editor list started again (FR-RL-055)
    forge.advance(5, 0.25)
    awardFrom(db().session, 1, "Alice", "Alice", 3)
    local before = mark()
    receive("V;" .. db().session .. ";Alice;;1:2:0", "Alice")
    forge.advance(2, 0.25)
    expect(#sentSince(before, "A;" .. db().session .. ";Alice;1;3;")).toBe(1)
end)

test("FR-RL-080 the master looter's overview also lists awards of a recorder who left", function()
    forge.raid({ { name = "Tester", rank = 2 }, "Bob" })
    local before = mark()
    forge.advance(65, 0.25)
    expect(#sentSince(before, "V;" .. db().session .. ";Alice;;1:3:0")).toBe(1)
    forge.raid(RAID)
end)

test("FR-RL-080 a long overview is split and every message fits", function()
    for i = 1, 60 do awardFrom(db().session, 1000 + i, "Alice", "Gone") end
    local before = mark()
    forge.advance(70, 0.25)
    local sent, count = sentSince(before, "V;" .. db().session .. ";Gone;"), 0
    expect(#sent > 1).toBe(true)
    for _, m in ipairs(sent) do
        expect(string.len(m) <= 240).toBe(true)
        for _ in string.gmatch(m, "%d+:%d+:%d+") do count = count + 1 end
    end
    expect(count).toBe(60)
end)

test("FR-RL-088 an editor's older raid does not replace the master looter's; it is under HISTORY", function()
    local mine, count = db().session, #db().history
    awardFrom("Alice-" .. (tonumber(string.match(mine, "%d+$")) - 500), 1, "Alice", "Alice")
    expect(db().session).toBe(mine)
    expect(#db().history).toBe(count)
    expect(#db().raids).toBe(1)
    expect(#db().raids[1].history).toBe(1)
end)

test("FR-RL-088 an editor's newer raid replaces the master looter's own too, and nothing is lost", function()
    local mine, count, newer = db().session, #db().history, "Alice-" .. (time() + 60)
    awardFrom(newer, 1, "Alice", "Alice")
    expect(db().session).toBe(newer)
    local kept
    for _, raid in ipairs(db().raids) do if raid.session == mine then kept = raid end end
    expect(#kept.history).toBe(count)
end)
