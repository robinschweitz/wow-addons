-- FR-RL-065 the collector (examples/RaidLedger-requirements.md): with it on,
-- the master looter's ledger hands every item in BEUTE (but a shard with the
-- shard rule) to one player, the master looter unless a name is set, as a
-- parked (open) item that is rolled later; one at a time.
local SHARD = "|cffa335ee|Hitem:50274:0:0:0:0:0:0:0:80|h[Shadowfrost Shard]|h|r"
local CREST = "|cffa335ee|Hitem:20513:0:0:0:0:0:0:0:80|h[Abyssal Crest]|h|r"
local SWORD = "|cffa335ee|Hitem:49949:0:0:0:0:0:0:0:80|h[Band of the Bone Colossus]|h|r"
local BLUE = "|cff0070dd|Hitem:40000:0:0:0:0:0:0:0:80|h[Blue Thing]|h|r"
local TOKEN = "|cffa335ee|Hitem:52025:0:0:0:0:0:0:0:80|h[Weiheabzeichen des Bezwingers]|h|r"
local corpses = 0

before_load(function()
    forge.item(50274, { name = "Shadowfrost Shard", link = SHARD, quality = 4 })
    forge.item(20513, { name = "Abyssal Crest", link = CREST, quality = 4 })
    forge.item(49949, { name = "Band of the Bone Colossus", link = SWORD, quality = 4 })
    forge.item(40000, { name = "Blue Thing", link = BLUE, quality = 3 })
    forge.item(52025, { name = "Weiheabzeichen des Bezwingers", link = TOKEN, quality = 4 })
    forge.stub("UNKNOWNOBJECT", "Unknown")
end)

local function db() return forge.saved("RaidLedgerDB") end

local function lootCorpse(items)
    corpses = corpses + 1
    forge.unit("mouseover", false)
    forge.unit("target", false)
    forge.unit("target", { name = "Lord Marrowgar", guid = string.format("0xF130008F04%06X", corpses), dead = true,
        isPlayer = false })
    forge.openLoot(items)
    forge.advance(2, 0.25)
end

local function done()
    forge.closeLoot()
    forge.slash("/ledger clear")
end

test("FR-RL-065 the collector is off by default and hands out nothing", function()
    forge.frame("RaidLedgerFrame"):Show()   -- the window starts closed (FR-RL-067)
    forge.raid({ "Tester", "Tank", "Heiler" })
    forge.masterLoot({ "Tester", "Tank", "Heiler" })
    lootCorpse({ { id = 20513 }, { id = 49949 } })
    expect(forge.awards()).toEqual({})
    expect(db().rules and db().rules.collect).toBeFalsy()
    done()
end)

test("FR-RL-065 with the collector on every item in BEUTE is parked with the master looter", function()
    forge.slash("/ledger collect on")
    expect(db().rules.collect).toBe(true)
    expect(forge.english(forge.chat())).toContain("RaidLedger: collector is on: loot goes to Tester.")
    lootCorpse({ { id = 20513 }, { id = 40000 }, { id = 49949 } })
    expect(#forge.awards()).toBe(3)
    for _, award in ipairs(forge.awards()) do expect(forge.english(award.candidate)).toBe("Tester") end
    expect(forge.awards()[1].slot).toBe(1)             -- one at a time, in slot order
    expect(forge.awards()[3].slot).toBe(3)
    local items = {}
    for i = 1, 3 do
        local record = db().history[i]
        expect(forge.english(record.recipient)).toBe("Tester")
        expect(forge.english(record.state)).toBe("parked")
        expect(record.spec).toBeNil()
        expect(record.confirmed).toBe(true)
        items[record.itemID] = true
    end
    expect(items[20513] and items[40000] and items[49949]).toBe(true)   -- the rare item too
    local announced = false   -- raid chat, not the local chat frame
    for _, m in ipairs(forge.sent()) do
        if string.find(m.message, "Abyssal Crest", 1, true) and string.find(forge.english(m.message), "is parked with Tester until it is rolled.", 1, true) then
            announced = true
        end
    end
    expect(announced).toBe(true)
    expect(forge.findText("OPEN ITEMS", true)).toBeTruthy()
    done()
end)

test("FR-RL-065 the shard rule comes first; the rest goes to the collector", function()
    local before = #forge.awards()
    forge.slash("/ledger rule add 50274 Tank")
    forge.slash("/ledger rule on")
    lootCorpse({ { id = 50274 }, { id = 20513 } })
    expect(#forge.awards()).toBe(before + 2)
    local byItem = {}
    for i = 1, 2 do byItem[db().history[i].itemID] = db().history[i] end
    expect(forge.english(byItem[50274].recipient)).toBe("Tank")
    expect(forge.english(byItem[50274].state)).toBe("given")
    expect(byItem[50274].rule).toBe(true)
    expect(forge.english(byItem[20513].recipient)).toBe("Tester")
    expect(forge.english(byItem[20513].state)).toBe("parked")
    forge.slash("/ledger rule off")
    done()
end)

test("FR-RL-065 every copy of a token bundle is collected", function()
    local before = #forge.awards()
    lootCorpse({ { id = 52025 }, { id = 52025 } })
    expect(#forge.awards()).toBe(before + 2)
    expect(db().history[1].itemID).toBe(52025)
    expect(db().history[2].itemID).toBe(52025)
    expect(forge.english(db().history[1].state)).toBe("parked")
    expect(forge.english(db().history[2].state)).toBe("parked")
    done()
end)

test("FR-RL-065 a named collector gets the items; one out of reach leaves them in BEUTE", function()
    local before = #forge.awards()
    forge.slash("/ledger collect Heiler")
    expect(forge.english(db().rules.collector)).toBe("Heiler")
    lootCorpse({ { id = 49949 } })
    expect(#forge.awards()).toBe(before + 1)
    expect(forge.english(forge.awards()[before + 1].candidate)).toBe("Heiler")
    expect(forge.english(db().history[1].recipient)).toBe("Heiler")
    expect(forge.english(db().history[1].state)).toBe("parked")
    done()
    before = #forge.awards()
    forge.masterLoot({ "Tester", "Tank" })
    lootCorpse({ { id = 49949 } })
    expect(#forge.awards()).toBe(before)
    expect(forge.english(forge.chat())).toContain("Collector: Heiler cannot receive " .. SWORD .. " (not a master-loot candidate); it stays in BEUTE.")
    expect(forge.findText(SWORD)).toBeTruthy()
    done()
    forge.masterLoot({ "Tester", "Tank", "Heiler" })
    forge.slash("/ledger collect me")
    expect(db().rules.collector).toBeNil()
end)

test("FR-RL-065 the items go out once the server has sent the candidates", function()
    forge.masterLoot({})                            -- the window opens before the candidate list
    local before, lines = #forge.awards(), #forge.chat()
    lootCorpse({ { id = 49949 } })
    expect(#forge.awards()).toBe(before)
    for i = lines + 1, #forge.chat() do expect(string.find(forge.chat()[i], "cannot receive", 1, true)).toBeNil() end
    forge.masterLoot({ "Tester", "Tank", "Heiler" })
    forge.advance(0.5, 0.25)
    expect(#forge.awards()).toBe(before + 1)
    expect(forge.english(db().history[1].state)).toBe("parked")
    done()
end)

test("FR-RL-065 an item that is being rolled is left alone", function()
    forge.slash("/ledger collect off")
    lootCorpse({ { id = 49949 } })
    forge.slash("/ledger start")
    forge.closeLoot()
    forge.slash("/ledger collect on")
    local before = #forge.awards()
    forge.openLoot({ { id = 49949 } })              -- the same corpse again
    forge.advance(0.1)
    expect(#forge.awards()).toBe(before)
    forge.advance(31, 0.25)
    done()
end)

test("FR-RL-065 only an editor's ledger collects", function()
    local before = #forge.awards()
    db().editors = { "Bob" }
    -- FR-RL-055: the master looter counts as an editor only while the raid leader runs no
    -- RaidLedger, so here Heiler leads the raid and its RaidLedger has said hello.
    forge.raid({ "Tester", "Tank", { name = "Heiler", rank = 2 } })
    forge.fire("CHAT_MSG_ADDON", "FLLedger", "H;2.12.0;1", "RAID", "Heiler")
    lootCorpse({ { id = 49949 } })
    expect(#forge.awards()).toBe(before)
    forge.slash("/ledger collect off")
    expect(db().rules.collect).toBe(true)          -- refused
    db().editors = nil
    forge.raid({ "Tester", "Tank", "Heiler" })
    done()
end)

test("FR-RL-065 the ITEM RULES window switches the collector and sets its name", function()
    forge.slash("/ledger settings")
    forge.click("RaidLedgerRulesButton")
    expect("RaidLedgerRulesWindow").toBeShown()
    expect(forge.english(forge.text("RaidLedgerCollectToggle"))).toBe("COLLECT: ON")
    forge.click("RaidLedgerCollectToggle")
    expect(db().rules.collect).toBeNil()
    expect(forge.english(forge.text("RaidLedgerCollectToggle"))).toBe("COLLECT: OFF")
    forge.type("RaidLedgerCollectName", "Tank")
    expect(forge.english(db().rules.collector)).toBe("Tank")
    forge.type("RaidLedgerCollectName", "")
    expect(db().rules.collector).toBeNil()
    expect(forge.layoutIssues("RaidLedgerRulesWindow")).toEqual({})
    expect(#forge.errors()).toBe(0)
end)
