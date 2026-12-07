-- Items nobody wants go to the disenchanter or the guild bank: they are handed
-- out like any award, count in nobody's tally and stay in the export.
local CREST = "|cffa335ee|Hitem:20513:0:0:0:0:0:0:0:80|h[Abyssal Crest]|h|r"
local TOME = "|cffa335ee|Hitem:21281:0:0:0:0:0:0:0:60|h[Grimoire of Shadow Bolt]|h|r"
local BOOTS = "|cffa335ee|Hitem:20514:0:0:0:0:0:0:0:60|h[Abyssal Boots]|h|r"

before_load(function()
    forge.item(20513, { name = "Abyssal Crest", link = CREST, quality = 4 })
    forge.item(21281, { name = "Grimoire of Shadow Bolt", link = TOME, quality = 4 })
    forge.item(20514, { name = "Abyssal Boots", link = BOOTS, quality = 4 })
end)

local function db() return forge.saved("RaidLedgerDB") end

local function raidSaid(text)
    for _, m in ipairs(forge.sent()) do
        if forge.english(m.message) == text then return true end
    end
    return false
end

test("DE hands the item to the enchanter named in the box; it counts for nobody", function()
    forge.frame("RaidLedgerFrame"):Show()   -- the window starts closed (FR-RL-067)
    forge.raid({ "Tester", "Alice", "Bob" })
    forge.masterLoot({ "Tester", "Alice", "Bob" })
    forge.openLoot({ { id = 20513 }, { id = 21281 }, { id = 20514 } })
    forge.slash("/ledger start")
    forge.roll("Alice", 40)             -- someone rolled, but the raid lead disenchants it
    forge.advance(31, 0.25)
    forge.type("RaidLedgerRecipient", "Bob")
    forge.click("RaidLedgerDisenchant")
    expect(forge.english(forge.awards()[1].candidate)).toBe("Bob")
    forge.advance(0.1)
    local record = db().history[1]
    expect(forge.english(record.state)).toBe("disenchanted")
    expect(forge.english(record.recipient)).toBe("Bob")
    expect(record.spec).toBeNil()
    expect(record.confirmed).toBe(true)
    expect(raidSaid("[Loot] " .. CREST .. " will be disenchanted (Bob).")).toBe(true)
    forge.click("RaidLedgerTabButtonAwards")
    expect(forge.findText(forge.L("DISENCHANT"))).toBeTruthy()
    forge.click("RaidLedgerTabButtonLoot")
end)

test("BANK without a name keeps the item with the master looter for the guild bank", function()
    forge.click("RaidLedgerItemRow1")
    forge.click("RaidLedgerBank")
    forge.advance(0.1)
    local record = db().history[1]
    expect(forge.english(record.state)).toBe("bank")           -- not "held": the item is not waiting for a trade
    expect(forge.english(record.recipient)).toBe("Tester")
    expect(record.item).toBe(BOOTS)
    expect(raidSaid("[Loot] " .. BOOTS .. " goes to the guild bank (Tester).")).toBe(true)
end)

test("neither counts in a tally; a normal award still does", function()
    forge.click("RaidLedgerItemRow1")
    forge.slash("/ledger start")
    forge.roll("Bob", 70)
    forge.advance(31, 0.25)
    forge.click("RaidLedgerAward")
    forge.advance(0.1)
    forge.closeLoot()
    forge.slash("/ledger tally")
    local chat = forge.chat()
    expect(forge.english(chat)).toContain("RaidLedger: Bob: 1 main spec, 0 off spec")
    for _, line in ipairs(chat) do
        expect(string.find(line, "Tester:", 1, true)).toBeNil()
    end
end)

test("an existing award goes back to BEUTE and is disenchanted there; the export keeps the state", function()
    forge.click("RaidLedgerTabButtonAwards")
    forge.click(forge.findText("#3  ", true))          -- Bob's tome
    forge.click("RaidLedgerAwardPark")                 -- ZURÜCK IN BEUTE (FR-RL-009)
    expect(forge.findText(forge.L("OPEN ITEMS (1)"))).toBeTruthy()
    forge.click(forge.findText(TOME))
    forge.click("RaidLedgerDisenchant")                -- Bob still holds it: he disenchants it
    local record = db().history[1]
    expect(forge.english(record.recipient)).toBe("Bob")
    expect(forge.english(record.state)).toBe("disenchanted")
    expect(record.spec).toBeNil()
    forge.slash("/ledger raid 7")
    forge.slash("/ledger export")
    local text = forge.text("RaidLedgerExportText")
    expect(forge.english(text)).toContain(";20513;Bob;disenchanted;-;-;-;-")
    expect(forge.english(text)).toContain(";20514;Tester;bank;-;-;-;-")
    expect(forge.english(text)).toContain(";21281;Bob;disenchanted;-;-;-;-")
    forge.slash("/ledger tally")
    expect(forge.english(forge.chat())).toContain("RaidLedger: no items counted this raid yet.")
end)

test("the shared ledger carries both states to other ledgers", function()
    local found = {}
    for _, m in ipairs(forge.addonMessages()) do
        local state = string.match(forge.english(m.message), "^A;[^;]*;Tester;%d+;%d+;%d+;%d*;[^;]*;[^;]*;([a-z]+);")
        if state then found[state] = true end
    end
    expect(found.disenchanted).toBe(true)
    expect(found.bank).toBe(true)
    expect(#forge.errors()).toBe(0)
end)
