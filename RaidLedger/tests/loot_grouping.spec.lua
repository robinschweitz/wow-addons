-- FR-RL-043: BEUTE follows the boss grouping of FR-RL-042 (one switch for both
-- lists). Drops and open items get a heading per boss; since FR-RL-078 open
-- copies of a token are one bundle in TOKENS & MATERIALS (FR-RL-016).
local CREST = "|cffa335ee|Hitem:20513:0:0:0:0:0:0:0:80|h[Abyssal Crest]|h|r"
local TOME = "|cffa335ee|Hitem:21281:0:0:0:0:0:0:0:60|h[Grimoire of Shadow Bolt]|h|r"
local BOOTS = "|cffa335ee|Hitem:20514:0:0:0:0:0:0:0:60|h[Abyssal Boots]|h|r"
local RING = "|cffa335ee|Hitem:21282:0:0:0:0:0:0:0:60|h[Abyssal Ring]|h|r"
local TOKEN = "|cffa335ee|Hitem:52025:0:0:0:0:0:0:0:80|h[Weiheabzeichen des Bezwingers]|h|r"
local MARROWGAR = "0xF130008F04000101"   -- 36612
local ROTFACE = "0xF130008F13000102"     -- 36627

before_load(function()
    forge.item(20513, { name = "Abyssal Crest", link = CREST, quality = 4 })
    forge.item(21281, { name = "Grimoire of Shadow Bolt", link = TOME, quality = 4 })
    forge.item(20514, { name = "Abyssal Boots", link = BOOTS, quality = 4 })
    forge.item(21282, { name = "Abyssal Ring", link = RING, quality = 4 })
    forge.item(52025, { name = "Weiheabzeichen des Bezwingers", link = TOKEN, quality = 4 })
    forge.stub("UNKNOWNOBJECT", "Unknown")
    local function open(id, item, itemID, holder, npc, token)
        return { id = id, item = item, itemID = itemID, recipient = holder, state = "parked", confirmed = true,
            at = id * 100, time = "21:00", npc = npc, token = token }
    end
    -- Newest first: a ring from Rotface, two tokens from Marrowgar and Rotface.
    forge.setSaved("RaidLedgerDB", { nextID = 3, history = {
        open(3, RING, 21282, "Alice", 36627),
        open(2, TOKEN, 52025, "Tester", 36627, true),
        open(1, TOKEN, 52025, "Tester", 36612, true),
    } })
end)

-- The visible BEUTE rows' texts, top to bottom.
local function rows()
    local texts = {}
    for i = 1, 20 do
        local row = forge.frame("RaidLedgerItemRow" .. i)
        if row and row:IsShown() then table.insert(texts, forge.text(row)) end
    end
    return texts
end

local function indexOf(list, text)
    for i, value in ipairs(list) do if forge.english(value) == text then return i end end
end

local function loot(guid, name, items)
    forge.unit("mouseover", false)
    forge.unit("target", false)
    forge.unit("target", { name = name, guid = guid, dead = true, isPlayer = false })
    forge.openLoot(items)
    forge.advance(0.5, 0.25)
    forge.closeLoot()
end

test("FR-RL-043 BEUTE is not grouped by default", function()
    forge.frame("RaidLedgerFrame"):Show()   -- the window starts closed (FR-RL-067)
    forge.raid({ "Tester", "Alice", "Bob" })
    forge.masterLoot({ "Tester", "Alice", "Bob" })
    loot(MARROWGAR, "Lord Marrowgar", { { id = 20513 }, { id = 21281 } })
    loot(ROTFACE, "Rotface", { { id = 20514 } })
    forge.click("RaidLedgerTabButtonLoot")
    local texts = rows()
    expect(indexOf(texts, "Lord Marrowgar (2)")).toBeNil()
    expect(indexOf(texts, "OPEN ITEMS (3)")).toBeTruthy()
    expect(forge.english(indexOf(texts, "2x " .. TOKEN))).toBe(indexOf(texts, "OPEN ITEMS (3)") + 1)
end)

test("FR-RL-043 with the grouping on, drops and open items are listed per boss", function()
    forge.slash("/ledger byboss on")
    forge.click("RaidLedgerTabButtonLoot")
    local t = rows()
    local marrowgar, rotface, openHead = indexOf(t, "Lord Marrowgar (2)"), indexOf(t, "Rotface (1)"), indexOf(t, "OPEN ITEMS (3)")
    expect(marrowgar).toBeTruthy()
    expect(rotface).toBeTruthy()
    expect(openHead).toBeGreaterThan(math.max(marrowgar, rotface))
    -- Each boss's drops follow its heading.
    local crest, tome, boots = indexOf(t, CREST), indexOf(t, TOME), indexOf(t, BOOTS)
    expect(math.min(crest, tome)).toBe(marrowgar + 1)
    expect(math.max(crest, tome)).toBe(marrowgar + 2)
    expect(boots).toBe(rotface + 1)
    -- Open items: the ring under its boss; since FR-RL-078 (#40) tokens have no
    -- boss, so both copies are one bundle in TOKENS & MATERIALS, listed last.
    expect(forge.english(t[openHead + 1])).toBe("Rotface (1)")
    expect(t[openHead + 2]).toBe(RING)
    expect(forge.english(t[openHead + 3])).toContain("TOKENS & MATERIALS")
    expect(t[openHead + 4]).toBe("2x " .. TOKEN)
    expect(indexOf(t, "Lord Marrowgar (1)")).toBeNil()
    expect(forge.findText(forge.L("LOOT (3)  |  3 OPEN"))).toBeTruthy()   -- the heading still counts items
end)

test("FR-RL-043 a boss heading is no item; items under it still work", function()
    local t = rows()
    forge.click("RaidLedgerItemRow" .. indexOf(t, "Rotface (1)"))
    forge.hover("RaidLedgerItemRow" .. indexOf(t, "Rotface (1)"))
    forge.hover("RaidLedgerItemRow" .. indexOf(t, "Rotface (1)"), true)
    forge.click("RaidLedgerItemRow" .. indexOf(t, BOOTS))
    expect(forge.text("RaidLedgerItem")).toBe(BOOTS)
    expect(forge.errors()).toEqual({})
end)

test("FR-RL-043 the same switch turns both lists back", function()
    forge.click("RaidLedgerTabButtonAwards")
    forge.click("RaidLedgerGroupByBoss")
    forge.click("RaidLedgerTabButtonLoot")
    expect(indexOf(rows(), "Lord Marrowgar (2)")).toBeNil()
    expect(forge.saved("RaidLedgerDB").groupByBoss).toBeNil()
end)
