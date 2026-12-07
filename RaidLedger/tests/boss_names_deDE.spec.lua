-- FR-RL-040 on a German client: the table's names are German, the grouped
-- bosses keep their table name over a learned one, and nothing overlaps.
local CREST = "|cffa335ee|Hitem:20513:0:0:0:0:0:0:0:80|h[Abyssisches Wappen]|h|r"
local VALANAR = "0xF130009452000103"     -- 37970, Blood Prince Council
local ROTFACE = "0xF130008F13000102"     -- 36627

before_load(function()
    forge.locale("deDE")
    forge.item(20513, { name = "Abyssisches Wappen", link = CREST, quality = 4 })
    forge.stub("UnitClassification", function() return "normal" end)
    forge.stub("UNKNOWNOBJECT", "Unknown")
end)

local function lootFrom(guid, name)
    forge.unit("mouseover", false)
    forge.unit("target", false)
    forge.unit("target", { name = name, guid = guid, dead = true, isPlayer = false })
    forge.openLoot({ { id = 20513 } })
    forge.advance(0.5, 0.25)
    forge.click("RaidLedgerTabButtonLoot")
    forge.hover("RaidLedgerItemRow1")
    local lines = forge.tooltip()
    forge.hover("RaidLedgerItemRow1", true)
    forge.closeLoot()
    forge.slash("/ledger clear")
    return lines
end

test("FR-RL-040 German clients show German table names", function()
    forge.frame("RaidLedgerFrame"):Show()   -- the window starts closed (FR-RL-067)
    forge.raid({ "Tester", "Alice", "Bob" })
    forge.masterLoot({ "Tester", "Alice", "Bob" })
    expect(lootFrom(VALANAR, "Prinz Valanar")).toContain("Von: Blutprinzenrat")
    expect(lootFrom(ROTFACE, nil)).toContain("Von: Modermiene")
    expect(forge.layoutIssues("RaidLedgerFrame")).toEqual({})
end)

test("FR-RL-040 a learned German name wins over the table for single bosses", function()
    expect(lootFrom(ROTFACE, "Modermiene der Echte")).toContain("Von: Modermiene der Echte")
end)
