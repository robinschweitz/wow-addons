-- FR-RL-073: the roll mode (normal, enhanced, focus) decides which rolls count
-- and how they rank (owner decision 2026-12-07).
local CREST = "|cffa335ee|Hitem:20513:0:0:0:0:0:0:0:80|h[Abyssal Crest]|h|r"

before_load(function()
    forge.setSaved("RaidLedgerDB", { editors = { "Tester" }, editorsRaid = true })   -- this ledger's player is an editor (FR-RL-055)
    forge.item(20513, { name = "Abyssal Crest", link = CREST, quality = 4 })
end)

local function db() return forge.saved("RaidLedgerDB") end

local function sentTo(needle)
    for _, m in ipairs(forge.sent()) do
        if string.find(forge.english(m.message), needle, 1, true) then return true end
    end
    return false
end

-- rollFor opens loot with one crest, runs a roll with `rolls` = { {name, value, low, high}, ... }
-- and records the award for the prefilled winner; returns the award and the roll notes.
local function rollFor(rolls)
    forge.click("RaidLedgerTabButtonLoot")
    forge.slash("/ledger clear")
    forge.openLoot({ { id = 20513 } })
    forge.slash("/ledger start")
    for _, r in ipairs(rolls) do forge.roll(r[1], r[2], r[3], r[4]) end
    forge.advance(31, 0.25)
    forge.click("RaidLedgerAward")
    forge.closeLoot()
    local award = db().history[1]
    local notes = {}
    for _, r in ipairs(award.rollLog or {}) do notes[forge.english(r.name)] = r.note and forge.english(r.note) or "counted" end
    return award, notes
end

test("FR-RL-073 enhanced is the default and an enhanced roll beats a lower main-spec roll", function()
    forge.frame("RaidLedgerFrame"):Show()   -- the window starts closed (FR-RL-067)
    forge.raid({ "Tester", "Alice", "Bob", "Cara" })
    forge.slash("/ledger settings")
    expect(forge.english(forge.text("RaidLedgerRollMode"))).toBe("ROLLS: ENHANCED")
    local award = rollFor({ { "Alice", 120, 21, 120 }, { "Bob", 90 } })
    expect(forge.english(award.recipient)).toBe("Alice")
    expect(award.roll).toBe(120)
    expect(award.low).toBe(21)
    expect(award.high).toBe(120)
end)

test("FR-RL-073 the only main-spec roll counts without its points, which the player keeps", function()
    local award = rollFor({ { "Cara", 130, 31, 130 }, { "Bob", 99, 1, 99 } })
    expect(forge.english(award.recipient)).toBe("Cara")
    expect(award.spec).toBe("ms")
    expect(award.roll).toBe(100)
    expect(award.low).toBe(1)
    expect(award.high).toBe(100)
    expect(sentTo("won by Cara (100) - main spec, 0 MS / 0 OS items so far. Only main-spec roll: Cara keeps the points.")).toBe(true)
end)

test("FR-RL-073 normal mode counts only /rnd 100 and /rnd 99", function()
    forge.slash("/ledger rollmode normal")
    local award, notes = rollFor({ { "Alice", 120, 21, 120 }, { "Bob", 150, 101, 200 }, { "Tester", 40 } })
    expect(forge.english(award.recipient)).toBe("Tester")
    expect(notes).toEqual({ Alice = "21-120", Bob = "101-200", Tester = "counted" })
end)

test("FR-RL-073 a focus roll beats main spec and counts on its own tally", function()
    forge.slash("/ledger newraid confirm")
    expect(forge.english(forge.text("RaidLedgerRollMode"))).toBe("ROLLS: ENHANCED")   -- NEW RAID: back to enhanced
    forge.slash("/ledger rollmode focus")
    expect(forge.english(forge.text("RaidLedgerRollMode"))).toBe("ROLLS: FOCUS")
    local award, notes = rollFor({ { "Alice", 105, 101, 200 }, { "Bob", 100 }, { "Cara", 120, 21, 120 } })
    expect(forge.english(award.recipient)).toBe("Alice")
    expect(award.spec).toBe("fr")
    expect(award.low).toBe(101)
    expect(award.high).toBe(200)
    expect(notes.Cara).toBe("21-120")      -- no enhanced rolls in focus mode
    -- The focus win is not on the main-spec tally: Alice (0 MS items) still beats Bob on the roll.
    award = rollFor({ { "Alice", 50 }, { "Bob", 40 } })
    expect(forge.english(award.recipient)).toBe("Alice")
end)

test("FR-RL-073 among focus rolls the highest roll wins, whatever the tally", function()
    -- Alice has a focus and a main-spec item; Cara none.
    local award = rollFor({ { "Cara", 150, 101, 200 }, { "Alice", 180, 101, 200 } })
    expect(forge.english(award.recipient)).toBe("Alice")
end)

test("FR-RL-073 a lost focus roll is kept; a third won focus roll does not count", function()
    -- Alice has won 2 focus rolls now: her next one is ignored.
    local award, notes = rollFor({ { "Alice", 200, 101, 200 }, { "Bob", 120, 101, 200 } })
    expect(forge.english(award.recipient)).toBe("Bob")
    expect(notes.Alice).toBe("no focus left")
    -- Cara lost a focus roll before: hers still counts.
    award, notes = rollFor({ { "Cara", 110, 101, 200 }, { "Bob", 100 } })
    expect(forge.english(award.recipient)).toBe("Cara")
    expect(notes.Cara).toBe("counted")
end)

test("FR-RL-073 the roll start names the focus roll, and the settings fit in German", function()
    forge.slash("/ledger clear")
    forge.openLoot({ { id = 20513 } })
    forge.slash("/ledger start")
    expect(sentTo("/rnd now! 30 seconds. /rnd 100 main spec, /rnd 99 off spec, /rnd 101-200 focus (2 per raid).")).toBe(true)
    forge.advance(31, 0.25)
    forge.closeLoot()
    forge.slash("/ledger clear")
    forge.slash("/ledger settings")
    forge.click("RaidLedgerRollMode")     -- focus -> normal
    expect(forge.english(forge.text("RaidLedgerRollMode"))).toBe("ROLLS: NORMAL")
    forge.click("RaidLedgerRollMode")     -- normal -> enhanced
    expect(forge.english(forge.text("RaidLedgerRollMode"))).toBe("ROLLS: ENHANCED")
    expect(forge.layoutIssues("RaidLedgerFrame")).toEqual({})
    expect(#forge.errors()).toBe(0)
end)

test("FR-RL-073 the roll start and the open items tell wishlist addons the roll mode", function()
    forge.slash("/ledger rollmode focus")
    forge.slash("/ledger clear")
    forge.click("RaidLedgerTabButtonLoot")
    forge.openLoot({ { id = 20513 } })
    forge.slash("/ledger start")
    forge.advance(3, 0.25)
    local start, open
    for _, m in ipairs(forge.addonMessages()) do
        if string.sub(m.message, 1, 2) == "S;" then start = m.message end
        if string.sub(m.message, 1, 2) == "O;" then open = m.message end
    end
    expect(string.sub(start, -2)).toBe(";f")
    expect(string.sub(open, -2)).toBe(";f")
    forge.advance(31, 0.25)
    forge.closeLoot()
    forge.slash("/ledger rollmode enhanced")
end)

-- The lines a player sees, in English; a focus roll read "MS 101-200" before (2026-12-13).
local function award(index)
    forge.click("RaidLedgerTabButtonAwards")
    local record = db().history[index]
    forge.clickText(string.format("#%d  %s  %s", record.id, record.time, CREST))
    return record
end

test("FR-RL-073 a focus roll is shown as focus, never as main spec", function()
    forge.slash("/ledger newraid confirm")
    forge.slash("/ledger rollmode focus")
    rollFor({ { "Alice", 150, 101, 200 }, { "Bob", 90 } })
    award(1)
    expect(forge.findText("(focus, ", true)).toBeTruthy()
    expect(forge.findText("MS 101-200", true)).toBeNil()
end)

test("FR-RL-073 a focus award counts as NOTHING, and NOTHING brings a focus award back", function()
    local record = award(1)
    local marked = { forge.frame("RaidLedgerSpecnone"):GetBackdropColor() }
    local plain = { forge.frame("RaidLedgerSpecms"):GetBackdropColor() }
    expect(marked[2] > plain[2]).toBe(true)
    forge.click("RaidLedgerSpecms")
    expect(record.spec).toBe("ms")
    forge.click("RaidLedgerSpecnone")
    expect(record.spec).toBe("fr")      -- still one of Alice's 2 focus wins
    forge.slash("/ledger spec " .. record.id .. " ms")
    forge.slash("/ledger spec " .. record.id .. " none")
    expect(record.spec).toBe("fr")
end)

test("FR-RL-073 a focus roll recounted as main spec loses its 100", function()
    local record = award(1)
    forge.slash("/ledger count Alice ms")
    for _, r in ipairs(record.rollLog) do
        if forge.english(r.name) == "Alice" then expect(r.value).toBe(50) expect(r.low).toBe(1) end
    end
    expect(record.recipient).toBe("Bob")     -- 90 beats 50; with 150 Alice kept the item
    expect(record.spec).toBe("ms")
end)
