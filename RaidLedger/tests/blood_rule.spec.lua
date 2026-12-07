-- FR-RL-068 the blood rule (examples/RaidLedger-requirements.md): Festergut's
-- and Rotface's Acidic Blood for the Shadowmourne quest go to a preset player
-- like the Shadowfrost Shard (FR-RL-038); empty box: the shard player.
local SHARD = "|cffa335ee|Hitem:50274:0:0:0:0:0:0:0:80|h[Shadowfrost Shard]|h|r"
local FESTER = "|cffa335ee|Hitem:50226:0:0:0:0:0:0:0:80|h[Festergut's Acidic Blood]|h|r"
local ROT = "|cffa335ee|Hitem:50231:0:0:0:0:0:0:0:80|h[Rotface's Acidic Blood]|h|r"
local CREST = "|cffa335ee|Hitem:20513:0:0:0:0:0:0:0:80|h[Abyssal Crest]|h|r"
local corpses = 0

before_load(function()
    forge.item(50274, { name = "Shadowfrost Shard", link = SHARD, quality = 4 })
    forge.item(50226, { name = "Festergut's Acidic Blood", link = FESTER, quality = 4 })
    forge.item(50231, { name = "Rotface's Acidic Blood", link = ROT, quality = 4 })
    forge.item(20513, { name = "Abyssal Crest", link = CREST, quality = 4 })
    forge.stub("UNKNOWNOBJECT", "Unknown")
    forge.stub("UnitClassification", function() return "worldboss" end)   -- the corpses are bosses
end)

local function db() return forge.saved("RaidLedgerDB") end

local function lootCorpse(name, items)
    corpses = corpses + 1
    forge.unit("mouseover", false)
    forge.unit("target", false)
    forge.unit("target", { name = name, guid = string.format("0xF130008F05%06X", corpses), dead = true,
        isPlayer = false })
    forge.openLoot(items)
    forge.advance(0.1)
end

local function done()
    forge.closeLoot()
    forge.slash("/ledger clear")
end

test("FR-RL-068 without a blood player the blood goes to the shard player", function()
    forge.frame("RaidLedgerFrame"):Show()
    forge.raid({ "Tester", "Tank", "Heiler" })
    forge.masterLoot({ "Tester", "Tank", "Heiler" })
    forge.slash("/ledger rule add 50274 Tank")
    forge.slash("/ledger rule on")
    lootCorpse("Festergut", { { id = 50226 }, { id = 20513 } })
    expect(#forge.awards()).toBe(1)
    expect(forge.awards()[1].candidate).toBe("Tank")
    local record = db().history[1]
    expect(record.itemID).toBe(50226)
    expect(record.state).toBe("given")
    expect(record.spec).toBeNil()
    expect(record.rule).toBe(true)
    expect(forge.findText(CREST)).toBeTruthy()
    done()
end)

test("FR-RL-068 a blood player of its own gets Rotface's blood, the shard still goes to the shard player", function()
    forge.slash("/ledger rule add 50231 Heiler")
    expect(db().rules.blood).toBe("Heiler")
    lootCorpse("Rotface", { { id = 50231 }, { id = 50274 } })
    forge.advance(4, 0.25)                      -- one hand-out at a time
    local byID = {}
    for _, record in ipairs(db().history) do byID[record.itemID] = record end
    expect(byID[50231].recipient).toBe("Heiler")
    expect(byID[50274].recipient).toBe("Tank")
    done()
end)

test("FR-RL-068 BEUTE shows REGEL for the blood and offers no roll while the rule is on", function()
    forge.masterLoot({ "Tester", "Tank" })      -- Heiler out of range: the blood stays
    lootCorpse("Rotface", { { id = 50231 } })
    expect(forge.findText("RULE -> Heiler")).toBeTruthy()
    forge.click("RaidLedgerTabButtonLoot")
    forge.click("RaidLedgerItemRow1")
    expect(forge.findText("Goes to Heiler by the blood rule (SHARDS: OFF to hand it out yourself).")).toBeTruthy()
    expect(forge.frame("RaidLedgerStart"):IsEnabled()).toBeFalsy()
    forge.slash("/ledger rule off")
    expect(forge.findText("RULE -> Heiler")).toBeFalsy()
    forge.slash("/ledger rule on")
    done()
end)

test("FR-RL-068 the window has a blood box; del removes the blood player", function()
    forge.slash("/ledger rules")
    expect(forge.chat()).toContain("  " .. FESTER .. " -> Heiler")
    forge.slash("/ledger settings")
    forge.click("RaidLedgerRulesButton")
    expect(forge.text("RaidLedgerRuleBlood")).toBe("Heiler")
    expect(forge.layoutIssues("RaidLedgerRulesWindow")).toEqual({})
    forge.slash("/ledger rule del 50226")
    expect(db().rules.blood).toBeNil()
    expect(forge.text("RaidLedgerRuleBlood")).toBe("")
    expect(#forge.errors()).toBe(0)
end)

test("FR-RL-068 the bloods are counted for the raid", function()
    forge.slash("/ledger counted")
    expect(forge.chat()).toContain(FESTER .. ": 1 (Tank 1)")
    expect(forge.chat()).toContain(ROT .. ": 1 (Heiler 1)")
end)
