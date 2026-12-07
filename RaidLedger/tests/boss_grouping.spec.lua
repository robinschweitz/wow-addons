-- FR-RL-042: VERGABEN can group the awards by boss. Off by default, so the
-- list reads as before (newest first); on, a heading per boss in the order the
-- bosses were looted, each followed by its awards, oldest first.
local CREST = "|cffa335ee|Hitem:20513:0:0:0:0:0:0:0:80|h[Abyssal Crest]|h|r"
local TOME = "|cffa335ee|Hitem:21281:0:0:0:0:0:0:0:60|h[Grimoire of Shadow Bolt]|h|r"

before_load(function()
    forge.item(20513, { name = "Abyssal Crest", link = CREST, quality = 4 })
    forge.item(21281, { name = "Grimoire of Shadow Bolt", link = TOME, quality = 4 })
    forge.stub("UNKNOWNOBJECT", "Unknown")
    local function award(id, item, itemID, who, at, npc)
        return { id = id, item = item, itemID = itemID, recipient = who, state = "manual", confirmed = true,
            at = at, time = string.format("21:%02d", id * 10), spec = "ms", npc = npc }
    end
    forge.setSaved("RaidLedgerDB", { nextID = 4, history = {
        award(4, CREST, 20513, "Dora", 400, nil),       -- no source: Other
        award(3, TOME, 21281, "Cara", 300, 36627),      -- Rotface
        award(2, CREST, 20513, "Bob", 200, 36612),      -- Lord Marrowgar
        award(1, TOME, 21281, "Alice", 100, 36612),     -- Lord Marrowgar
    } })
end)

local function db() return forge.saved("RaidLedgerDB") end
local function line(i) return forge.text("RaidLedgerAwardLine" .. i) end

test("FR-RL-042 the award list is newest first by default", function()
    forge.frame("RaidLedgerFrame"):Show()   -- the window starts closed (FR-RL-067)
    forge.click("RaidLedgerTabButtonAwards")
    expect(line(1)).toBe("#4  21:40  " .. CREST)
    expect(line(4)).toBe("#1  21:10  " .. TOME)
    expect(forge.english(forge.text("RaidLedgerGroupByBoss"))).toBe("BOSS")
    expect(db().groupByBoss).toBeNil()
end)

test("FR-RL-042 BOSS groups the awards under a heading per boss, in loot order", function()
    forge.click("RaidLedgerGroupByBoss")
    expect(db().groupByBoss).toBe(true)
    expect(forge.english(line(1))).toBe("|cffffcc52Lord Marrowgar (2)|r")
    expect(line(2)).toBe("#1  21:10  " .. TOME)
    expect(line(3)).toBe("#2  21:20  " .. CREST)
    expect(forge.english(line(4))).toBe("|cffffcc52Rotface (1)|r")
    expect(line(5)).toBe("#3  21:30  " .. TOME)
    expect(forge.english(line(6))).toBe("|cffffcc52Other (1)|r")
    expect(line(7)).toBe("#4  21:40  " .. CREST)
    expect(forge.findText(forge.L("AWARDS (4)"))).toBeTruthy()   -- the count is the awards, not the lines
end)

test("FR-RL-042 a heading is no award: clicking or hovering it changes nothing", function()
    forge.click("RaidLedgerAwardLine1")
    expect(forge.findText(forge.L("Select an award on the left"))).toBeTruthy()
    forge.hover("RaidLedgerAwardLine1")
    forge.hover("RaidLedgerAwardLine1", true)
    forge.click("RaidLedgerAwardLine2")
    expect(forge.findText("#1 " .. TOME)).toBeTruthy()
    expect(forge.errors()).toEqual({})
end)

test("FR-RL-042 the grouping is saved; /ledger byboss switches it", function()
    forge.reload()
    forge.click("RaidLedgerTabButtonAwards")
    expect(forge.english(line(1))).toBe("|cffffcc52Lord Marrowgar (2)|r")
    forge.slash("/ledger byboss off")
    expect(line(1)).toBe("#4  21:40  " .. CREST)
    expect(db().groupByBoss).toBeNil()
    forge.slash("/ledger byboss on")
    expect(forge.english(line(1))).toBe("|cffffcc52Lord Marrowgar (2)|r")
    forge.slash("/ledger byboss maybe")
    expect(forge.english(forge.chat())).toContain("RaidLedger: usage: /ledger byboss [on|off]")
end)
