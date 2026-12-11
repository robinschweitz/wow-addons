-- FR-RL-043 (robinschweitz/wow-addons#32, owner 2026-12-07): BEUTE has its own
-- BOSS switch (RaidLedgerLootGroupByBoss) at the right end of the rules line (owner 2026-12-11: the header has no room). It is the same
-- setting as VERGABEN's switch (RaidLedgerDB.groupByBoss): both are lit while
-- the grouping is on, and switching one switches the other.
local CREST = "|cffa335ee|Hitem:20513:0:0:0:0:0:0:0:80|h[Abyssal Crest]|h|r"
local TOKEN = "|cffa335ee|Hitem:52025:0:0:0:0:0:0:0:80|h[Weiheabzeichen des Bezwingers]|h|r"
local NAMES = { "Sternenfeuer", "Schattenklinge", "Donnerfaust", "Morgenröte", "Eisenwille" }

before_load(function()
    forge.item(20513, { name = "Abyssal Crest", link = CREST, quality = 4 })
    forge.item(52025, { name = "Weiheabzeichen des Bezwingers", link = TOKEN, quality = 4 })
    forge.stub("UNKNOWNOBJECT", "Unknown")
    -- A full raid evening: 25 awards, 12 of them still open, across three bosses.
    local history, bosses = {}, { 36612, 36855, 36626 }
    for id = 25, 1, -1 do
        table.insert(history, { id = id, item = id % 2 == 0 and TOKEN or CREST, itemID = id % 2 == 0 and 52025 or 20513,
            recipient = NAMES[(id % 5) + 1], state = id <= 12 and "parked" or "manual", confirmed = true,
            at = id * 100, time = "21:00", spec = "ms", npc = bosses[(id % 3) + 1], token = id % 2 == 0 or nil })
    end
    forge.setSaved("RaidLedgerDB", { nextID = 26, history = history })
end)

-- Lit: the switch shows the primary look while the grouping is on (white text
-- on green with a gold border; otherwise light blue text, ns.setPrimary).
local function lit(name)
    local r = forge.frame(name):GetFontString():GetTextColor()
    return r > 0.9
end

-- Whether a visible row of the list is the heading of `boss`: "<boss> (<n>)".
local function hasHeading(prefix, boss)
    for i = 1, 30 do
        local row = forge.frame(prefix .. i)
        if row and row:IsShown() and string.find(forge.english(forge.text(row)), boss .. " (", 1, true) then return true end
    end
    return false
end

test("FR-RL-043 AC-01 BEUTE's BOSS switch groups the list and is lit", function()
    forge.frame("RaidLedgerFrame"):Show()
    forge.click("RaidLedgerTabButtonLoot")
    expect(forge.english(forge.text("RaidLedgerLootGroupByBoss"))).toBe("BOSS")
    expect(lit("RaidLedgerLootGroupByBoss")).toBe(false)
    forge.click("RaidLedgerLootGroupByBoss")
    expect(forge.saved("RaidLedgerDB").groupByBoss).toBe(true)
    expect(lit("RaidLedgerLootGroupByBoss")).toBe(true)
    expect(hasHeading("RaidLedgerItemRow", "Lord Marrowgar")).toBe(true)
    forge.sketch("loot-boss-switch-on", "RaidLedgerFrame")
    expect(forge.errors()).toEqual({})
end)

test("FR-RL-043 AC-02 one setting: VERGABEN follows BEUTE's switch and back", function()
    forge.click("RaidLedgerTabButtonAwards")
    expect(lit("RaidLedgerGroupByBoss")).toBe(true)
    expect(hasHeading("RaidLedgerAwardLine", "Lord Marrowgar")).toBe(true)
    forge.click("RaidLedgerGroupByBoss")
    forge.click("RaidLedgerTabButtonLoot")
    expect(lit("RaidLedgerLootGroupByBoss")).toBe(false)
    expect(hasHeading("RaidLedgerItemRow", "Lord Marrowgar")).toBe(false)
end)

test("FR-RL-043 AC-03 BOSS fits at the end of the rules line, + and LEEREN stay in the header", function()
    expect(forge.frame("RaidLedgerAddItemOpen"):IsVisible()).toBe(true)
    expect(forge.frame("RaidLedgerLootGroupByBoss"):IsVisible()).toBe(true)
    expect(forge.findText(forge.L("EMPTY"))).toBeTruthy()
    expect(forge.layoutIssues("RaidLedgerFrame")).toEqual({})
    forge.click("RaidLedgerLootGroupByBoss")
    expect(forge.layoutIssues("RaidLedgerFrame")).toEqual({})
    forge.sketch("loot-boss-switch-header", "RaidLedgerRollPane")
end)

test("FR-RL-043 AC-04 /ledger byboss off turns both switches off", function()
    forge.slash("/ledger byboss off")
    expect(lit("RaidLedgerLootGroupByBoss")).toBe(false)
    forge.click("RaidLedgerTabButtonAwards")
    expect(lit("RaidLedgerGroupByBoss")).toBe(false)
    forge.slash("/ledger byboss on")
    expect(lit("RaidLedgerGroupByBoss")).toBe(true)
    forge.click("RaidLedgerTabButtonLoot")
    expect(lit("RaidLedgerLootGroupByBoss")).toBe(true)
end)
