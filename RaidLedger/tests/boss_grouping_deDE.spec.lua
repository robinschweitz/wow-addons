-- FR-RL-042 on a German client: the BOSS button fits beside NEUER RAID and
-- EXPORT with a full, scrolling award list, grouped and not grouped.
local CREST = "|cffa335ee|Hitem:20513:0:0:0:0:0:0:0:80|h[Abyssisches Wappen]|h|r"
local BOSSES = { 36612, 36855, 37813, 36626, 36627, 36678, 37970, 37955, 36853, 36597 }

before_load(function()
    forge.locale("deDE", {})
    forge.item(20513, { name = "Abyssisches Wappen", link = CREST, quality = 4 })
    forge.stub("UNKNOWNOBJECT", "Unbekannt")
    local history = {}
    for id = 30, 1, -1 do
        table.insert(history, { id = id, item = CREST, itemID = 20513, recipient = "Schattenherzwächter" .. id,
            state = "manual", confirmed = true, at = id * 60, time = "21:00", spec = "ms",
            npc = BOSSES[math.floor((id - 1) / 3) + 1] })
    end
    forge.setSaved("RaidLedgerDB", { nextID = 30, history = history })
end)

test("FR-RL-042 the German BOSS button fits with 30 awards, grouped and not", function()
    forge.frame("RaidLedgerFrame"):Show()   -- the window starts closed (FR-RL-067)
    forge.click("RaidLedgerTabButtonAwards")
    expect(forge.findText("VERGABEN (30, SCROLLEN)")).toBeTruthy()
    expect(forge.layoutIssues("RaidLedgerFrame")).toEqual({})
    forge.click("RaidLedgerGroupByBoss")
    expect(forge.text("RaidLedgerAwardLine1")).toBe("|cffffcc52Lord Mark'gar (3)|r")
    forge.sketch("awards-by-boss-de", "RaidLedgerFrame")
    expect(forge.layoutIssues("RaidLedgerFrame")).toEqual({})
    expect(#forge.errors()).toBe(0)
end)
