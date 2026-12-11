-- English names on purpose (FR-4.12): boss_names_deDE.spec.lua tests the German ones.
before_load(function() forge.locale("enUS") end)
-- FR-RL-040: boss names for corpses and awards (examples/RaidLedger-requirements.md).
-- The name comes from the client (the dead unit), from the built-in Icecrown
-- Citadel table, or is the creature ID; chests belong to a boss fight that
-- ended at most 5 minutes before. The export is unchanged.
local CREST = "|cffa335ee|Hitem:20513:0:0:0:0:0:0:0:80|h[Abyssal Crest]|h|r"
local TOME = "|cffa335ee|Hitem:21281:0:0:0:0:0:0:0:60|h[Grimoire of Shadow Bolt]|h|r"
-- 3.3.5a creature GUIDs: the ID is characters 9-12 in hex.
local MARROWGAR = "0xF130008F04000101"   -- 36612
local ROTFACE = "0xF130008F13000102"     -- 36627
local VALANAR = "0xF130009452000103"     -- 37970, Blood Prince Council
local VALITHRIA = "0xF130008FB5000104"   -- 36789
local TEMPLAR = "0xF130003B6900182E"     -- 15209, in no table

before_load(function()
    forge.item(20513, { name = "Abyssal Crest", link = CREST, quality = 4 })
    forge.item(21281, { name = "Grimoire of Shadow Bolt", link = TOME, quality = 4 })
    forge.stub("UnitClassification", function() return "normal" end)
    forge.stub("UNKNOWNOBJECT", "Unknown")
end)

local function db() return forge.saved("RaidLedgerDB") end

local function corpse(guid, name)
    forge.unit("mouseover", false)
    forge.unit("target", false)                   -- forget the last corpse's fields
    forge.unit("target", { name = name, guid = guid, dead = true, isPlayer = false })
end

local function chest()
    forge.unit("target", false)
    forge.unit("mouseover", false)
end

local function loot(id)
    forge.openLoot({ { id = id } })
    forge.advance(0.5, 0.25)
end

local function lootTooltip()
    forge.click("RaidLedgerTabButtonLoot")
    forge.hover("RaidLedgerItemRow1")
    local lines = forge.tooltip()
    forge.hover("RaidLedgerItemRow1", true)
    return lines
end

local function done()
    forge.closeLoot()
    forge.slash("/ledger clear")
end

test("FR-RL-040 a corpse shows the name the client gave it, and keeps it", function()
    forge.frame("RaidLedgerFrame"):Show()   -- the window starts closed (FR-RL-067)
    forge.raid({ "Tester", "Alice", "Bob" })
    forge.masterLoot({ "Tester", "Alice", "Bob" })
    corpse(MARROWGAR, "Lord Mark'gar")
    loot(20513)
    expect(forge.english(lootTooltip())).toContain("From: Lord Mark'gar")
    expect(forge.english(db().npcNames[36612])).toBe("Lord Mark'gar")
    done()
end)

test("FR-RL-040 an award shows its boss in VERGABEN, and the export keeps the creature ID only", function()
    corpse(MARROWGAR, "Lord Mark'gar")
    loot(21281)
    GiveMasterLoot(1, 2)                          -- Alice
    forge.advance(0.1)
    local record = db().history[1]
    expect(forge.english(record.recipient)).toBe("Alice")
    expect(record.npc).toBe(36612)
    forge.click("RaidLedgerTabButtonAwards")
    forge.hover("RaidLedgerAwardLine1")
    expect(forge.english(forge.tooltip())).toContain("From: Lord Mark'gar")
    forge.hover("RaidLedgerAwardLine1", true)
    forge.slash("/ledger raid 42")
    forge.slash("/ledger export")
    local export = forge.text("RaidLedgerExportText")
    expect(forge.english(export)).toContain(";36612;21281;Alice;")
    expect(string.find(export, "Mark'gar", 1, true)).toBeNil()
    done()
end)

test("FR-RL-040 without a learned name the table's name shows", function()
    corpse(ROTFACE, nil)
    loot(20513)
    expect(forge.english(lootTooltip())).toContain("From: Rotface")
    done()
end)

test("FR-RL-040 a boss in no table and without a name shows its ID", function()
    -- A boss RaidLedger's tables do not know counts by the client's world-boss
    -- classification (FR-RL-074); its loot shows the creature ID.
    forge.stub("UnitClassification", function() return "worldboss" end)
    corpse(TEMPLAR, nil)
    loot(20513)
    forge.stub("UnitClassification", function() return "normal" end)
    expect(forge.english(lootTooltip())).toContain("From: NPC 15209")
    done()
end)

test("FR-RL-040 a creature ID above 65535 is read whole from the GUID", function()
    -- 3.3.5a GUIDs carry the creature ID in six hex digits (0xF130 + ID + counter):
    -- Forge's loot boss 9500002 is 0x90F562 (FR-10.22 in addon-forge).
    forge.stub("UnitClassification", function() return "worldboss" end)
    corpse("0xF13090F562000001", nil)
    loot(20513)
    forge.stub("UnitClassification", function() return "normal" end)
    expect(forge.english(lootTooltip())).toContain("From: NPC 9500002")
    done()
end)

test("FR-RL-074 a trash creature in no table leaves BEUTE alone", function()
    corpse(TEMPLAR, "Crimson Templar")
    loot(20513)
    local count = string.match(forge.english(forge.text("RaidLedgerTabButtonLoot") or ""), "%((%d+)%)")
    expect(count).toBe("0")
    done()
end)

test("FR-RL-040 the Blood Prince Council is one boss, whatever prince is looted", function()
    corpse(VALANAR, "Prince Valanar")
    loot(20513)
    expect(forge.english(lootTooltip())).toContain("From: Blood Prince Council")
    done()
end)

-- FR-RL-078 (#40): no time-based guess. Before, this chest belonged to the
-- boss fight of 2 minutes ago (Valithria); now an item no table names is Other.
test("FR-RL-078 a chest opened 2 minutes after a boss fight is Other", function()
    forge.unit("boss1", { name = "Valithria Dreamwalker", guid = VALITHRIA, isPlayer = false })
    forge.fire("INSTANCE_ENCOUNTER_ENGAGE_UNIT")
    forge.unit("boss1", false)
    forge.advance(120, 5)                         -- coarse steps: only time matters here
    chest()
    loot(20513)
    expect(forge.english(lootTooltip())).toContain("From: Other")
    GiveMasterLoot(1, 3)                          -- Bob
    forge.advance(0.1)
    expect(forge.english(db().history[1].recipient)).toBe("Bob")
    expect(db().history[1].boss).toBeNil()
    expect(db().history[1].npc).toBeNil()         -- the export's source stays as it was
    done()
end)

test("FR-RL-040 a chest opened 10 minutes after the fight is Other", function()
    forge.advance(600, 30)
    chest()
    loot(21281)
    expect(forge.english(lootTooltip())).toContain("From: Other")
    done()
end)

test("FR-RL-040 a dead boss targeted for its loot starts no boss fight", function()
    forge.unit("boss1", false)
    corpse(MARROWGAR, "Lord Mark'gar")            -- the corpse is targeted long after the kill
    forge.fire("PLAYER_TARGET_CHANGED")
    chest()
    loot(20513)
    expect(forge.english(lootTooltip())).toContain("From: Other")
    done()
end)

test("FR-RL-040 /ledger bosses lists the shown raid's awards per boss", function()
    forge.slash("/ledger bosses")
    expect(forge.english(forge.chat())).toContain("Lord Mark'gar: 1 item(s)")
    expect(forge.english(forge.chat())).toContain("Other: 1 item(s)")   -- the chest of FR-RL-078's test
end)
