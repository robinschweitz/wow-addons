-- FR-RL-038 the shard rule and FR-RL-039 counted items (examples/RaidLedger-requirements.md).
-- The rule hands the Shadowfrost Shard to a fixed player by master loot when the corpse opens;
-- the award is `given` without a spec, so it counts for nobody. Shadowfrost
-- Shards and rule items are counted per raid.
local SHARD = "|cffa335ee|Hitem:50274:0:0:0:0:0:0:0:80|h[Shadowfrost Shard]|h|r"
local CREST = "|cffa335ee|Hitem:20513:0:0:0:0:0:0:0:80|h[Abyssal Crest]|h|r"
local corpses = 0

before_load(function()
    forge.setSaved("RaidLedgerDB", { editors = { "Tester" }, editorsRaid = true })   -- this ledger's player is an editor (FR-RL-055)
    forge.item(50274, { name = "Shadowfrost Shard", link = SHARD, quality = 4 })
    forge.item(20513, { name = "Abyssal Crest", link = CREST, quality = 4 })
    forge.stub("UNKNOWNOBJECT", "Unknown")
end)

local function db() return forge.saved("RaidLedgerDB") end

-- A new corpse each time (its own GUID), with the given items.
local function lootCorpse(items)
    corpses = corpses + 1
    forge.unit("mouseover", false)
    forge.unit("target", false)
    forge.unit("target", { name = "Lord Marrowgar", guid = string.format("0xF130008F04%06X", corpses), dead = true,
        isPlayer = false })
    forge.openLoot(items)
    forge.advance(0.1)
end

local function done()
    forge.closeLoot()
    forge.slash("/ledger clear")
end

test("FR-RL-038 with rules off nothing is handed out", function()
    forge.frame("RaidLedgerFrame"):Show()   -- the window starts closed (FR-RL-067)
    forge.raid({ "Tester", "Tank", "Heiler" })
    forge.masterLoot({ "Tester", "Tank", "Heiler" })
    forge.slash("/ledger rule add 50274 Tank")
    expect(forge.english(db().rules.items[50274].name)).toBe("Tank")
    lootCorpse({ { id = 50274 } })
    expect(forge.awards()).toEqual({})
    expect(forge.findText(forge.L("RULE -> Tank"))).toBeFalsy()
    done()
end)

test("FR-RL-038 with rules on the master looter's corpse hands the shard to its player", function()
    forge.slash("/ledger rule on")
    expect(db().rules.enabled).toBe(true)
    lootCorpse({ { id = 50274 }, { id = 20513 } })
    expect(#forge.awards()).toBe(1)
    expect(forge.awards()[1].slot).toBe(1)
    expect(forge.english(forge.awards()[1].candidate)).toBe("Tank")
    local record = db().history[1]
    expect(forge.english(record.recipient)).toBe("Tank")
    expect(record.itemID).toBe(50274)
    expect(forge.english(record.state)).toBe("given")
    expect(record.spec).toBeNil()
    expect(record.confirmed).toBe(true)
    expect(record.rule).toBe(true)
    expect(forge.findText(CREST)).toBeTruthy()      -- the crest has no rule: it stays for a roll
    done()
end)

test("FR-RL-038 the award counts for nobody and exports as given without a spec", function()
    forge.slash("/ledger raid 42")
    forge.slash("/ledger export")
    expect(forge.english(forge.text("RaidLedgerExportText"))).toContain(";50274;Tank;given;-;-;-;-")
    forge.slash("/ledger tally")
    expect(forge.english(forge.chat())).toContain("no items counted this raid yet.")
    forge.click("RaidLedgerTabButtonLoot")
end)

test("FR-RL-038 a player who is no master-loot candidate does not get it; it stays in BEUTE", function()
    local before = #forge.awards()
    forge.masterLoot({ "Tester", "Heiler" })
    lootCorpse({ { id = 50274 } })
    expect(#forge.awards()).toBe(before)
    expect(forge.findText(forge.L("RULE -> Tank"))).toBeTruthy()
    expect(forge.english(forge.chat())).toContain("Rule: Tank cannot receive " .. SHARD .. " (not a master-loot candidate); it stays in BEUTE.")
end)

test("FR-RL-038 BEUTE offers no roll or hand-out for a shard the rule hands out (feedback 2026-12-04)", function()
    if not RaidLedgerFrame:IsShown() then forge.slash("/ledger") end
    forge.click("RaidLedgerTabButtonLoot")
    forge.click("RaidLedgerItemRow1")
    expect(forge.findText("Goes to Tank by the shard rule (SHARDS: OFF to hand it out yourself).")).toBeTruthy()
    expect(forge.frame("RaidLedgerStart"):IsEnabled()).toBeFalsy()
    expect(forge.frame("RaidLedgerAward"):IsEnabled()).toBeFalsy()
    expect(forge.frame("RaidLedgerDisenchant"):IsEnabled()).toBeFalsy()
end)

test("FR-RL-038 an item that is being rolled is left alone", function()
    local before = #forge.awards()
    forge.slash("/ledger start")                    -- the shard from the last test is selected
    forge.closeLoot()
    forge.masterLoot({ "Tester", "Tank", "Heiler" })
    forge.openLoot({ { id = 50274 } })              -- the same corpse again, Tank in range now
    forge.advance(0.1)
    expect(#forge.awards()).toBe(before)
    forge.advance(31, 0.25)
    done()
end)

test("FR-RL-038 only an editor's ledger hands out by rule", function()
    local before = #forge.awards()
    db().editors = { "Bob" }
    -- FR-RL-055: the master looter counts as an editor only while the raid leader runs no
    -- RaidLedger, so here Heiler leads the raid and its RaidLedger has said hello.
    forge.raid({ "Tester", "Tank", { name = "Heiler", rank = 2 } })
    forge.fire("CHAT_MSG_ADDON", "FLLedger", "H;2.12.0;1", "RAID", "Heiler")
    lootCorpse({ { id = 50274 } })
    expect(#forge.awards()).toBe(before)
    db().editors = nil
    forge.raid({ "Tester", "Tank", "Heiler" })
    done()
end)

test("FR-RL-038 a rule for the master looter himself gives the award, not an open item", function()
    forge.slash("/ledger rule add 50274 Tester")
    expect(forge.english(db().rules.items[50274].name)).toBe("Tester")
    lootCorpse({ { id = 50274 } })
    forge.advance(0.1)
    local record = db().history[1]
    expect(forge.english(record.recipient)).toBe("Tester")
    expect(forge.english(record.state)).toBe("given")
    expect(record.rule).toBe(true)
    expect(forge.findText(forge.L("OPEN ITEMS"), true)).toBeFalsy()
    done()
end)

test("FR-RL-039 SPIELER and /ledger counted show the shards of this raid", function()
    forge.click("RaidLedgerTabButtonTally")
    expect(forge.findText(forge.L("TALLY THIS RAID  |  2x ") .. SHARD)).toBeTruthy()
    forge.slash("/ledger counted")
    expect(forge.english(forge.chat())).toContain(SHARD .. ": 2 (Tank 1, Tester 1)")
end)

test("FR-RL-039 a removed award is no longer counted", function()
    local tankAward
    for _, record in ipairs(db().history) do
        if record.recipient == "Tank" then tankAward = record end
    end
    forge.slash("/ledger del " .. tankAward.id)
    forge.click("RaidLedgerTabButtonTally")
    expect(forge.findText(forge.L("TALLY THIS RAID  |  1x ") .. SHARD)).toBeTruthy()
end)

test("FR-RL-039 a saved raid shows its own count in VERLAUF", function()
    forge.slash("/ledger newraid confirm")
    forge.click("RaidLedgerTabButtonTally")
    expect(forge.findText(forge.L("TALLY THIS RAID"))).toBeTruthy()   -- the new raid has none
    forge.click("RaidLedgerTabButtonHistory")
    forge.click("RaidLedgerRaidRow1")
    expect(forge.findText("x " .. SHARD, true)).toBeTruthy()
end)

test("FR-RL-038 a rule exists only for the Shadowfrost Shard", function()
    forge.slash("/ledger rule add 20513 Heiler")
    expect(db().rules.items[20513]).toBeNil()
    expect(forge.english(forge.chat())).toContain("RaidLedger: only Shadowfrost Shards and the Acidic Bloods have a rule; the collector takes everything else.")
end)

test("FR-RL-038 the ITEM RULES window sets the shard player and switches the rule", function()
    forge.slash("/ledger rule on")          -- the NEW RAID above reset the item rules (FR-RL-069)
    forge.slash("/ledger settings")
    forge.click("RaidLedgerRulesButton")
    expect("RaidLedgerRulesWindow").toBeShown()
    expect(forge.english(forge.text("RaidLedgerRulesToggle"))).toBe("SHARDS: ON")
    forge.type("RaidLedgerRuleName", "Heiler")
    expect(forge.english(db().rules.items[50274].name)).toBe("Heiler")
    forge.type("RaidLedgerRuleName", "")
    expect(db().rules.items[50274]).toBeNil()
    forge.click("RaidLedgerRulesToggle")
    expect(db().rules.enabled).toBeNil()
    expect(forge.english(forge.text("RaidLedgerRulesToggle"))).toBe("SHARDS: OFF")
    forge.click("RaidLedgerRulesAnnounce")
    expect(db().rules.quiet).toBe(true)
    expect(forge.layoutIssues("RaidLedgerRulesWindow")).toEqual({})
    expect(#forge.errors()).toBe(0)
end)
