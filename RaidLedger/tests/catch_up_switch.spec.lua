-- FR-RL-080 (wow-addons#39, owner decision 2026-12-13: "immer automatisch
-- wechseln. Plündermeister gewinnt in solchen Pattsituationen"): a ledger with
-- awards of its own goes to the newer raid by itself. Since FR-RL-088
-- (wow-addons#64, 2026-12-30) the tie is one raid lock: only there the master
-- looter's raid wins although it started earlier. Every raid it leaves is kept under HISTORY.
local CREST = "|cffa335ee|Hitem:20513:0:0:0:0:0:0:0:80|h[Abyssal Crest]|h|r"

before_load(function()
    forge.setSaved("RaidLedgerDB", { editors = { "Tester", "Lead", "Alice" }, editorsRaid = true })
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
local function awardFrom(session, id, sender, origin, rev, lock)
    receive(table.concat({ "A", session, origin or "Lead", id, rev or 1, time() - 1000 + id, 20513, "", "Bob", "given", 1,
        "ms", 50, 1, 100, "Bob", 1, "", "21:00", lock and "" or nil, lock }, ";"), sender)
end
local function lootMaster(index) forge.stub("GetLootMethod", function() return "master", nil, index end) end
local start, mine

local function raidOf(session)
    if db().session == session then return db() end
    for _, raid in ipairs(db().raids) do if raid.session == session then return raid end end
end

test("FR-RL-080 a newer raid replaces ours at once, says so, and ours is kept", function()
    forge.raid({ "Tester", { name = "Lead", rank = 2 }, "Alice", "Bob" })
    forge.frame("RaidLedgerFrame"):Show()
    forge.advance(10, 0.25)
    forge.openLoot({ { id = 20513 } })
    forge.type("RaidLedgerRecipient", "Bob")
    forge.click("RaidLedgerAward")
    forge.closeLoot()
    mine, start = db().session, time()
    local popups = #forge.popups()
    awardFrom("Alice-" .. (start + 60), 1, "Alice", "Alice")
    expect(db().session).toBe("Alice-" .. (start + 60))
    expect(#db().history).toBe(1)
    expect(#raidOf(mine).history).toBe(1)
    expect(#forge.popups()).toBe(popups)
    expect(forge.english(forge.chat())).toContain("RaidLedger: now following Alice's raid; yours is kept under HISTORY.")
end)

test("FR-RL-088 the master looter's older raid does not replace the newer one", function()
    lootMaster(2)
    awardFrom("Lead-" .. (start - 500), 1)
    expect(db().session).toBe("Alice-" .. (start + 60))
    expect(#raidOf("Lead-" .. (start - 500)).history).toBe(1)
end)

test("FR-RL-080 FR-RL-088 in one lock the master looter's raid wins, also when it started earlier", function()
    awardFrom("Alice-" .. (start + 60), 3, "Alice", "Alice", 1, "7:123")
    db().instance = "7:123"                                     -- as the first boss kill sets it
    awardFrom("Lead-" .. (start - 120), 1, "Lead", "Lead", 1, "7:123")
    awardFrom("Lead-" .. (start - 120), 2, "Lead", "Lead", 1, "7:123")
    expect(db().session).toBe("Lead-" .. (start - 120))
    expect(#db().history).toBe(2)
    awardFrom("Alice-" .. (start + 60), 2, "Alice", "Alice", 1, "7:123")     -- and Alice's does not take it back
    expect(db().session).toBe("Lead-" .. (start - 120))
    expect(#raidOf("Alice-" .. (start + 60)).history).toBe(3)     -- nothing is lost
end)

test("FR-RL-080 the master looter's NEW RAID is followed and his first raid stays under HISTORY", function()
    awardFrom("Lead-" .. (start + 300), 3)
    expect(db().session).toBe("Lead-" .. (start + 300))
    expect(#raidOf("Lead-" .. (start - 120)).history).toBe(2)
    expect(#raidOf(mine).history).toBe(1)
end)

test("FR-RL-023 after our own NEW RAID the closed raid does not come back, not even from the master looter", function()
    forge.slash("/ledger newraid confirm")
    local ours = db().session                                   -- an editor's NEW RAID starts its key at once (FR-RL-083)
    awardFrom("Lead-" .. (start + 300), 4)
    expect(db().session).toBe(ours)
    expect(#db().history).toBe(0)
    expect(#raidOf("Lead-" .. (start + 300)).history).toBe(2)
end)
