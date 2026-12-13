-- FR-RL-063: loot from a chest (no corpse) gets its boss from the chest's name
-- in the mouse-over tooltip (English names built in, others learned), and a
-- player can pick the boss by hand from a boss heading; the pick teaches the
-- chest's name.
local CREST = "|cffa335ee|Hitem:20513:0:0:0:0:0:0:0:80|h[Abyssal Crest]|h|r"
local TOME = "|cffa335ee|Hitem:21281:0:0:0:0:0:0:0:60|h[Grimoire of Shadow Bolt]|h|r"
local VALITHRIA_ROW = "RaidLedgerBossMenu10"   -- Icecrown order: Valithria is the tenth boss
local MARROWGAR_ROW = "RaidLedgerBossMenu1"

before_load(function()
    forge.item(20513, { name = "Abyssal Crest", link = CREST, quality = 4 })
    forge.item(21281, { name = "Grimoire of Shadow Bolt", link = TOME, quality = 4 })
    forge.stub("UNKNOWNOBJECT", "Unknown")
    forge.stub("UnitClassification", function() return "normal" end)
end)

local function db() return forge.saved("RaidLedgerDB") end

-- Opens a chest: no dead target or mouse-over unit, the chest's name in the tooltip.
local function openChest(name, id)
    forge.unit("target", false)
    forge.unit("mouseover", false)
    GameTooltip:SetOwner(UIParent, "ANCHOR_NONE")
    GameTooltip:SetText(name)
    GameTooltip:Show()
    forge.openLoot({ { id = id } })
    forge.advance(0.5, 0.25)
    GameTooltip:Hide()
end

local function sourceOfRow1()
    forge.click("RaidLedgerTabButtonLoot")
    forge.hover("RaidLedgerItemRow1")
    local lines = forge.tooltip()
    forge.hover("RaidLedgerItemRow1", true)
    return lines
end

local function rows()
    local texts = {}
    for i = 1, 12 do
        local row = forge.frame("RaidLedgerItemRow" .. i)
        if row and row:IsShown() then texts[i] = forge.text(row) end
    end
    return texts
end

test("FR-RL-063 a known chest name gives the boss without a boss fight", function()
    forge.frame("RaidLedgerFrame"):Show()   -- the window starts closed (FR-RL-067)
    forge.raid({ "Tester", "Alice", "Bob" })
    forge.masterLoot({ "Tester", "Alice", "Bob" })
    openChest("Gunship Armory", 20513)
    expect(forge.english(sourceOfRow1())).toContain("From: Gunship Battle")
    GiveMasterLoot(1, 2)                          -- Alice
    forge.advance(0.1)
    expect(db().history[1].boss).toBe(36948)
    expect(forge.english(db().history[1].chest)).toBe("Gunship Armory")
    forge.closeLoot()
    forge.slash("/ledger clear")
end)

test("FR-RL-063 an unknown chest is Other; picking the boss by hand teaches its name", function()
    openChest("Unbekannte Truhe", 21281)
    expect(forge.english(sourceOfRow1())).toContain("From: Other")
    forge.slash("/ledger byboss on")
    forge.click("RaidLedgerTabButtonLoot")
    expect(forge.english(rows()[1])).toBe("Other (1)")
    forge.hover("RaidLedgerItemRow1")
    expect(forge.english(forge.tooltip())).toContain("Click: choose the boss of these items")
    forge.hover("RaidLedgerItemRow1", true)
    forge.click("RaidLedgerItemRow1")
    expect("RaidLedgerBossMenu").toBeShown()
    expect(forge.layoutIssues("RaidLedgerBossMenu")).toEqual({})   -- every boss name, also in German (FR-2.11)
    expect(forge.english(forge.text(VALITHRIA_ROW .. "Text"))).toBe("Valithria Dreamwalker")
    forge.click(VALITHRIA_ROW)
    expect("RaidLedgerBossMenu").toBeHidden()
    expect(forge.english(rows()[1])).toBe("Valithria Dreamwalker (1)")
    expect(db().chestNames["Unbekannte Truhe"]).toBe(36789)
    forge.closeLoot()
    forge.slash("/ledger clear")
end)

test("FR-RL-063 the learned chest is recognised next time", function()
    forge.slash("/ledger byboss off")
    openChest("Unbekannte Truhe", 20513)
    expect(forge.english(sourceOfRow1())).toContain("From: Valithria Dreamwalker")
    forge.closeLoot()
    forge.slash("/ledger clear")
end)

test("FR-RL-063 an award's boss is picked in VERGABEN, also back to no boss", function()
    openChest("Irgendeine Kiste", 21281)
    GiveMasterLoot(1, 3)                          -- Bob
    forge.advance(0.1)
    forge.closeLoot()
    forge.slash("/ledger byboss on")
    forge.click("RaidLedgerTabButtonAwards")
    local otherLine
    for i = 1, 6 do
        if forge.english(forge.text("RaidLedgerAwardLine" .. i)) == "|cffffcc52Other (1)|r" then otherLine = i end
    end
    forge.click("RaidLedgerAwardLine" .. otherLine)
    forge.click(MARROWGAR_ROW)
    local bobs
    for _, record in ipairs(db().history) do if record.recipient == "Bob" then bobs = record end end
    expect(bobs.boss).toBe(36612)
    expect(db().chestNames["Irgendeine Kiste"]).toBe(36612)
    -- The last row takes the boss away again.
    for i = 1, 6 do
        if forge.text("RaidLedgerAwardLine" .. i) == "|cffffcc52Lord Marrowgar (1)|r" then otherLine = i end
    end
    forge.click("RaidLedgerAwardLine" .. otherLine)
    forge.click("RaidLedgerBossMenu13")
    expect(bobs.boss).toBeNil()
    -- (no boss) also forgets the chest name it had learned (2026-12-07): the next loot is Other.
    expect(db().chestNames["Irgendeine Kiste"]).toBeNil()
    forge.slash("/ledger byboss off")
    openChest("Irgendeine Kiste", 20513)
    expect(forge.english(sourceOfRow1())).toContain("From: Other")
    forge.closeLoot()
    forge.slash("/ledger clear")
    forge.slash("/ledger byboss on")              -- as the next test expects: grouped, on VERGABEN
    forge.click("RaidLedgerTabButtonAwards")
    expect(forge.errors()).toEqual({})
end)

test("FR-RL-063 only editors pick a boss", function()
    db().editors = { "Bob" }
    -- FR-RL-055: the raid leader and the master looter are always editors, so Bob is both here.
    forge.stub("GetLootMethod", function() return "master", nil, 3 end)
    forge.raid({ "Tester", "Alice", { name = "Bob", rank = 2 } })
    forge.fire("CHAT_MSG_ADDON", "FLLedger", "H;2.12.0;1", "RAID", "Bob")
    local before = {}
    for i, record in ipairs(db().history) do before[i] = record.boss or false end
    for i = 1, 6 do   -- every boss heading: none may change
        local text = forge.text("RaidLedgerAwardLine" .. i) or ""
        if string.find(text, "^|cffffcc52") then
            forge.click("RaidLedgerAwardLine" .. i)
            forge.click(MARROWGAR_ROW)
        end
    end
    local after = {}
    for i, record in ipairs(db().history) do after[i] = record.boss or false end
    expect(after).toEqual(before)
    db().editors = nil
    forge.stub("GetLootMethod", function() return "master", 0, 1 end)
    forge.raid({ "Tester", "Alice", "Bob" })
end)
