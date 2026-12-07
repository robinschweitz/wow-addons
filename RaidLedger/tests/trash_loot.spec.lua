-- FR-RL-074: only boss loot reaches BEUTE. A trash corpse's items are not
-- listed, rolled or handed out; a boss corpse, a boss's items and items added by
-- hand are (owner decision 2026-12-07).
local CREST = "|cffa335ee|Hitem:20513:0:0:0:0:0:0:0:80|h[Abyssal Crest]|h|r"
local BONE = "|cffa335ee|Hitem:50415:0:0:0:0:0:0:0:80|h[Bryntroll, the Bone Arbiter]|h|r"
local MARK = "|cffa335ee|Hitem:52025:0:0:0:0:0:0:0:80|h[Vanquisher's Mark of Sanctification]|h|r"
local TRASH = "0xF130003B69000101"     -- Crimson Templar (15209)
local MARROWGAR = "0xF130008F04000001" -- Lord Marrowgar (36612)

before_load(function()
    forge.item(20513, { name = "Abyssal Crest", link = CREST, quality = 4 })
    forge.item(50415, { name = "Bryntroll, the Bone Arbiter", link = BONE, quality = 4 })
    forge.item(52025, { name = "Vanquisher's Mark of Sanctification", link = MARK, quality = 4 })
    forge.stub("UnitClassification", function(unit)
        return forge.english(UnitName(unit) or "") == "Forge Test Boss" and "worldboss" or "normal"
    end)
end)

local function db() return forge.saved("RaidLedgerDB") end

local function loot(name, guid, items)
    forge.closeLoot()
    forge.unit("target", { name = name, guid = guid, dead = true, isPlayer = false })
    forge.openLoot(items)
    forge.advance(0.5, 0.25)
end

local function lootCount()
    return tonumber(string.match(forge.english(forge.text("RaidLedgerTabButtonLoot") or ""), "%((%d+)%)"))
end

local function setup()
    forge.raid({ "Tester", "Alice" })
    forge.leader(true)
    forge.masterLoot({ "Tester", "Alice" })
    forge.slash("/ledger newraid confirm")
    if not RaidLedgerTabButtonLoot:IsVisible() then forge.slash("/ledger") end
    forge.click("RaidLedgerTabButtonLoot")
    return lootCount()
end

test("FR-RL-074 a trash corpse's epic item does not reach BEUTE", function()
    local before = setup()
    loot("Crimson Templar", TRASH, { { id = 20513 } })
    expect(lootCount()).toBe(before)
    expect(forge.findText(CREST)).toBeFalsy()
    forge.slash("/ledger start")
    expect(#db().history).toBe(0)
end)

test("FR-RL-074 a boss corpse's item reaches BEUTE", function()
    local before = setup()
    loot("Lord Marrowgar", MARROWGAR, { { id = 50415 } })
    expect(lootCount()).toBe(before + 1)
end)

test("FR-RL-074 a boss's item from another corpse still reaches BEUTE", function()
    local before = setup()
    loot("Crimson Templar", TRASH, { { id = 50415 } })
    expect(lootCount()).toBe(before + 1)
end)

test("FR-RL-074 an item many bosses drop counts by its item ID", function()
    -- A token drops from most bosses, so it names no boss (FR-RL-064), but its
    -- item ID shows it can only come from a boss.
    local before = setup()
    loot("Crimson Templar", TRASH, { { id = 52025 } })
    expect(lootCount()).toBe(before + 1)
end)

test("FR-RL-074 each item of a trash corpse is checked by its own item ID", function()
    local before = setup()
    loot("Crimson Templar", "0xF130003B69000102", { { id = 50415 }, { id = 20513 } })
    expect(lootCount()).toBe(before + 1)
    expect(forge.findText(CREST)).toBeFalsy()
end)

test("FR-RL-074 a corpse the client calls a world boss counts as a boss", function()
    local before = setup()
    loot("Forge Test Boss", "0xF13090F3E1000001", { { id = 20513 } })
    expect(lootCount()).toBe(before + 1)
end)

test("FR-RL-074 a trash item added by hand reaches BEUTE", function()
    setup()
    loot("Crimson Templar", TRASH, { { id = 20513 } })
    forge.closeLoot()
    forge.click("RaidLedgerAddItemOpen")
    forge.type("RaidLedgerAddItemLink", CREST)
    forge.click("RaidLedgerAddItemAdd")
    expect(#db().history).toBe(1)
    expect(db().history[1].itemID).toBe(20513)
end)
