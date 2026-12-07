-- Token bundles (raid feedback 2026-10-19): identical tokens from one corpse
-- are one row ("3x"), rolled once; the best three win one each. A tie only
-- matters where it decides who gets the last copy. Each award hands out one
-- copy and the next winner follows.
local TOKEN = "|cffa335ee|Hitem:52025:0:0:0:0:0:0:0:80|h[Weiheabzeichen des Bezwingers]|h|r"
local CREST = "|cffa335ee|Hitem:20513:0:0:0:0:0:0:0:80|h[Abyssal Crest]|h|r"

before_load(function()
    forge.item(52025, { name = "Weiheabzeichen des Bezwingers", link = TOKEN, quality = 4 })
    forge.item(20513, { name = "Abyssal Crest", link = CREST, quality = 4 })
end)

local function db() return forge.saved("RaidLedgerDB") end

local function raidSaid(text)
    for _, m in ipairs(forge.sent()) do
        if forge.english(m.message) == text then return true end
    end
    return false
end

local function pick(text)
    for i = 1, 10 do
        local row = forge.frame("RaidLedgerItemRow" .. i)
        if row and row:IsShown() and forge.text(row) == text then return forge.click(row) end
    end
    error("no loot row shows " .. text)
end

local function tokenRoll(copies, rolls)
    forge.slash("/ledger newraid confirm")
    forge.slash("/ledger clear")
    local loot = {}
    for _ = 1, copies do table.insert(loot, { id = 52025 }) end
    table.insert(loot, { id = 20513 })
    forge.openLoot(loot)
    pick(copies .. "x " .. TOKEN)
    forge.slash("/ledger start")
    for _, r in ipairs(rolls) do forge.roll(r[1], r[2], r[3], r[4]) end
    forge.advance(31, 0.25)
end

test("FR-RL-056 identical tokens from one corpse are one row with their count", function()
    forge.frame("RaidLedgerFrame"):Show()   -- the window starts closed (FR-RL-067)
    forge.raid({ "Tester", "Alice", "Bob", "Cara", "Dora" })
    forge.openLoot({ { id = 52025 }, { id = 52025 }, { id = 20513 }, { id = 52025 } })
    expect(forge.findText("3x " .. TOKEN)).toBeTruthy()
    expect(forge.findText(CREST)).toBeTruthy()
    forge.closeLoot()
end)

test("FR-RL-056 one roll: the best three win a token each, announced together", function()
    forge.masterLoot({ "Tester", "Alice", "Bob", "Cara", "Dora" })
    tokenRoll(3, { { "Alice", 90 }, { "Bob", 80 }, { "Cara", 70 }, { "Dora", 60 } })
    expect(raidSaid("[Loot] 3x " .. TOKEN .. " - /rnd now! 30 seconds. /rnd 100 main spec (enhanced: 1+X to 100+X, X up to 50), /rnd 99 off spec.")).toBe(true)
    expect(raidSaid("[Loot] 3x " .. TOKEN .. " won by Alice (90), Bob (80), Cara (70).")).toBe(true)
    expect(forge.english(forge.text(forge.frame("RaidLedgerRecipient")))).toBe("Alice")
    expect(forge.findText(forge.L("WINNERS: Alice, Bob, Cara"), true)).toBeTruthy()
    -- Every winner's roll is marked in the roll list, not only the first.
    expect(forge.findText(forge.L("Bob  MS  - won"))).toBeTruthy()
    expect(forge.findText(forge.L("Cara  MS  - won"))).toBeTruthy()
    expect(forge.findText(forge.L("Dora  MS"))).toBeTruthy()
end)

test("each handout gives one copy; the next winner is picked for the next", function()
    forge.click("RaidLedgerAward")
    forge.advance(0.5, 0.25)
    expect(forge.english(db().history[1].recipient)).toBe("Alice")
    expect(forge.english(db().history[1].spec)).toBe("ms")
    expect(db().history[1].token).toBe(true)
    expect(forge.findText("2x " .. TOKEN)).toBeTruthy()
    expect(forge.english(forge.text(forge.frame("RaidLedgerRecipient")))).toBe("Bob")
    forge.click("RaidLedgerAward")
    forge.advance(0.5, 0.25)
    expect(forge.english(db().history[1].recipient)).toBe("Bob")
    expect(forge.english(forge.text(forge.frame("RaidLedgerRecipient")))).toBe("Cara")
    forge.click("RaidLedgerAward")
    forge.advance(0.5, 0.25)
    expect(forge.english(db().history[1].recipient)).toBe("Cara")
    expect(db().history[1].roll).toBe(70)
    for i = 1, 10 do                                     -- all three handed out
        local row = forge.frame("RaidLedgerItemRow" .. i)
        if row and row:IsShown() then expect(string.find(forge.text(row) or "", TOKEN, 1, true)).toBeNil() end
    end
    expect(forge.english(db().history[1].rollLog[1].name)).toBe("Alice")   -- the log of the decision
    expect(forge.english(db().history[1].rollLog[3].name)).toBe("Cara")
    local given = {}
    for _, award in ipairs(forge.awards()) do table.insert(given, award.slot) end
    expect(given).toEqual({ 1, 2, 3 })
    forge.closeLoot()
end)

test("the token tally counts each winner once", function()
    forge.slash("/ledger tally")
    local text = table.concat(forge.chat(), "\n")
    expect(forge.english(text)).toContain("Alice: 1 main spec, 0 off spec (tokens)")
    expect(forge.english(text)).toContain("Cara: 1 main spec, 0 off spec (tokens)")
end)

test("a tie for the last copy is broken; ties above it do not matter", function()
    tokenRoll(2, { { "Alice", 90 }, { "Bob", 80 }, { "Cara", 80 } })
    expect(raidSaid("[Loot] " .. TOKEN .. " - tie between Bob and Cara (80)! Bob, Cara: /rnd again, 15 seconds.")).toBe(true)
    forge.roll("Cara", 40)
    forge.roll("Bob", 55)
    forge.advance(16, 0.25)
    expect(raidSaid("[Loot] 2x " .. TOKEN .. " won by Alice (90), Bob (55).")).toBe(true)
    forge.closeLoot()
    tokenRoll(3, { { "Alice", 90 }, { "Bob", 90 }, { "Cara", 70 }, { "Dora", 60 } })
    expect(raidSaid("[Loot] 3x " .. TOKEN .. " won by Alice (90), Bob (90), Cara (70).")).toBe(true)
    forge.closeLoot()
end)

-- FR-RL-059 (user feedback 2026-12-02): with fewer rollers than copies the
-- copies go round in the roll order instead of staying without a winner.
local function handOut(expected)
    for _, name in ipairs(expected) do
        expect(forge.english(forge.text(forge.frame("RaidLedgerRecipient")))).toBe(name)
        forge.click("RaidLedgerAward")
        forge.advance(0.5, 0.25)
        expect(forge.english(db().history[1].recipient)).toBe(name)
    end
end

test("FR-RL-059 fewer takers than tokens: the copies go round", function()
    tokenRoll(3, { { "Alice", 90 }, { "Bob", 50, 1, 99 } })
    expect(raidSaid("[Loot] 3x " .. TOKEN .. " won by Alice (90) x2, Bob (50).")).toBe(true)
    for _, m in ipairs(forge.sent()) do
        expect(string.find(forge.english(m.message), "nobody wanted it", 1, true)).toBeNil()
    end
    handOut({ "Alice", "Bob", "Alice" })
    expect(db().history[1].roll).toBe(90)
    expect(db().history[2].spec).toBe("os")
    for i = 1, 10 do                                     -- all three handed out
        local row = forge.frame("RaidLedgerItemRow" .. i)
        if row and row:IsShown() then expect(string.find(forge.text(row) or "", TOKEN, 1, true)).toBeNil() end
    end
    forge.closeLoot()
end)

test("FR-RL-059 one taker gets every copy", function()
    tokenRoll(3, { { "Cara", 42 } })
    expect(raidSaid("[Loot] 3x " .. TOKEN .. " won by Cara (42) x3.")).toBe(true)
    handOut({ "Cara", "Cara", "Cara" })
    forge.closeLoot()
end)

test("FR-RL-059 a tie is broken only where it decides one copy more", function()
    tokenRoll(3, { { "Alice", 80 }, { "Bob", 80 } })
    expect(raidSaid("[Loot] " .. TOKEN .. " - tie between Alice and Bob (80)! Alice, Bob: /rnd again, 15 seconds.")).toBe(true)
    forge.roll("Alice", 40)
    forge.roll("Bob", 55)
    forge.advance(16, 0.25)
    expect(raidSaid("[Loot] 3x " .. TOKEN .. " won by Bob (55) x2, Alice (40).")).toBe(true)
    forge.closeLoot()
    -- Four copies for two tied players: each gets two, nothing to break.
    local before = table.getn(forge.sent())
    tokenRoll(4, { { "Alice", 80 }, { "Bob", 80 } })
    for i = before + 1, table.getn(forge.sent()) do
        expect(string.find(forge.english(forge.sent()[i].message), "tie between", 1, true)).toBeNil()
    end
    forge.closeLoot()
end)

test("a winner's pass gives the copy to the next-best roll", function()
    tokenRoll(2, { { "Alice", 90 }, { "Bob", 80 }, { "Cara", 70 } })
    forge.slash("/ledger pass Bob")
    expect(raidSaid("[Loot] 2x " .. TOKEN .. " won by Alice (90), Cara (70).")).toBe(true)
    forge.closeLoot()
end)

test("FR-RL-016 open copies of one token roll together for the best five", function()
    local names = { "Tester", "Alice", "Bob", "Cara", "Dora", "Erik", "Fiona" }
    forge.raid(names)
    forge.masterLoot(names)
    forge.slash("/ledger newraid confirm")
    forge.slash("/ledger clear")
    for _ = 1, 5 do
        forge.openLoot({ { id = 52025 } })
        forge.click("RaidLedgerMasterLootLater")
        forge.click("RaidLedgerMasterLootMember1_2")
        forge.advance(0.1)
        forge.closeLoot()
    end
    expect(forge.findText("5x " .. TOKEN)).toBeTruthy()
    pick("5x " .. TOKEN)
    expect(forge.frame("RaidLedgerStart"):IsEnabled()).toBeTruthy()
    forge.click("RaidLedgerStart")
    for _, roll in ipairs({ { "Alice", 90 }, { "Bob", 80 }, { "Cara", 70 }, { "Dora", 60 }, { "Erik", 50 }, { "Fiona", 40 } }) do
        forge.roll(roll[1], roll[2])
    end
    forge.advance(31, 0.25)
    expect(raidSaid("[Loot] 5x " .. TOKEN .. " won by Alice (90), Bob (80), Cara (70), Dora (60), Erik (50).")).toBe(true)
    local winners = {}
    for _, record in ipairs(db().history) do
        if record.itemID == 52025 and record.state == "manual" then winners[record.recipient] = true end
    end
    expect(winners).toEqual({ Alice = true, Bob = true, Cara = true, Dora = true, Erik = true })
end)

-- Since the raid feedback of 2026-11-17 (FR-RL-031) a bundle nobody rolled on
-- can be handed out without a roll, one copy per click; it used to be locked
-- (the 2.10.1 fix, which only guarded against a Lua error).
test("FR-RL-016 an open token bundle nobody rolled on goes back to OPEN ITEMS", function()
    local names = { "Tester", "Alice", "Bob" }
    forge.raid(names)
    forge.masterLoot(names)
    forge.slash("/ledger newraid confirm")
    forge.slash("/ledger clear")
    for _ = 1, 2 do
        forge.openLoot({ { id = 52025 } })
        forge.click("RaidLedgerMasterLootLater")
        forge.click("RaidLedgerMasterLootMember1_2")
        forge.advance(0.1)
        forge.closeLoot()
    end
    pick("2x " .. TOKEN)
    forge.click("RaidLedgerStart")
    forge.advance(31, 0.25)
    expect(raidSaid("[Loot] " .. TOKEN .. " - nobody wanted it.")).toBe(true)
    -- The copies are still with their holder, and ROLL can roll them again.
    pick("2x " .. TOKEN)
    expect(forge.frame("RaidLedgerStart"):IsEnabled()).toBeTruthy()
    -- FR-RL-031: DE hands out one copy without a roll; the other stays open.
    expect(forge.frame("RaidLedgerDisenchant"):IsEnabled()).toBeTruthy()
    forge.click("RaidLedgerDisenchant")
    local states = {}
    for _, record in ipairs(db().history) do
        if record.itemID == 52025 then states[record.state] = (states[record.state] or 0) + 1 end
    end
    expect(states).toEqual({ disenchanted = 1, parked = 1 })
    expect(forge.errors()).toEqual({})
end)
