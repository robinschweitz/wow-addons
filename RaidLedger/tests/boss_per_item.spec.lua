-- FR-RL-078: one boss per item (robinschweitz/wow-addons#40). A hand pick,
-- then the group TOKENS & MATERIALS for marks, shards and saronite, then the
-- loot table, then the loot window's corpse, items or chest name, else Other.
-- No time-based guess: no last boss fight, no creature that died last.
local function link(id, name) return "|cffa335ee|Hitem:" .. id .. ":0:0:0:0:0:0:0:80|h[" .. name .. "]|h|r" end
local MARROWGAR_ITEM = 49949   -- only Lord Marrowgar
local GUNSHIP_ITEM = 49998     -- only the Gunship Armory
local VALITHRIA_ITEM = 50183   -- only Valithria's cache
local FESTERGUT_ITEM = 50035   -- only Festergut
local CREST = 20513            -- in no table
local CONQ, CONQ_HC, PROT_HC = 52027, 52030, 52029
local SHARD, SARONITE = 50274, 49908
local MARROWGAR = "0xF130008F04000101"   -- 36612
local ROTFACE = "0xF130008F13000102"     -- 36627
local ADD = "0xF130009060000103"         -- 36960, a gunship add
local ICON = {
    [CONQ] = "Interface\\Icons\\Conq", [CONQ_HC] = "Interface\\Icons\\Conq",
    [PROT_HC] = "Interface\\Icons\\Prot", [SHARD] = "Interface\\Icons\\Shard", [SARONITE] = "Interface\\Icons\\Saronite",
}
local NAMES = {
    [CONQ] = "Conqueror's Mark of Sanctification", [CONQ_HC] = "Conqueror's Mark of Sanctification",
    [PROT_HC] = "Protector's Mark of Sanctification", [SHARD] = "Shadowfrost Shard", [SARONITE] = "Primordial Saronite",
}
local function award(id, itemID, extra)
    local record = { id = id, item = link(itemID, NAMES[itemID] or ("Item " .. itemID)), itemID = itemID,
        recipient = "Alice", state = "manual", confirmed = true, at = 100 + id, time = "21:0" .. id, spec = "ms" }
    for k, v in pairs(extra or {}) do record[k] = v end
    return record
end

before_load(function()
    for _, id in ipairs({ MARROWGAR_ITEM, GUNSHIP_ITEM, VALITHRIA_ITEM, FESTERGUT_ITEM, CREST }) do
        forge.item(id, { name = "Item " .. id, link = link(id, "Item " .. id), quality = 4 })
    end
    for id, name in pairs(NAMES) do
        forge.item(id, { name = name, link = link(id, name), quality = 4, texture = ICON[id], cached = id ~= SARONITE })
    end
    forge.stub("UnitClassification", function() return "normal" end)
    forge.stub("UNKNOWNOBJECT", "Unknown")
    -- AC-06: a saved token award with the old guess, and a gunship award after an add died.
    forge.setSaved("RaidLedgerDB", { nextID = 3, history = {
        award(2, GUNSHIP_ITEM, { npc = 36960 }),
        award(1, CONQ, { npc = 36612, boss = 36612 }),
    } })
end)

local function db() return forge.saved("RaidLedgerDB") end
local function noCorpse()
    forge.unit("target", false)
    forge.unit("mouseover", false)
end
local function corpse(guid, name)
    noCorpse()
    forge.unit("target", { name = name, guid = guid, dead = true, isPlayer = false })
end
local function loot(ids)
    local items = {}
    for i, id in ipairs(ids) do items[i] = { id = id } end
    forge.openLoot(items)
    forge.advance(0.5, 0.25)
end
local function tooltipOf(frame)
    forge.hover(frame)
    local lines = forge.english(table.concat(forge.tooltip(), "\n"))
    forge.hover(frame, true)
    return lines
end
local function row(n) return forge.english(forge.text("RaidLedgerItemRow" .. n) or "") end
local function done()
    forge.closeLoot()
    forge.slash("/ledger clear")
end

test("FR-RL-078 AC-01 a chest after an add died: the table names the boss, the token goes to its group", function()
    forge.frame("RaidLedgerFrame"):Show()
    forge.raid({ "Tester", "Alice", "Bob" })
    forge.masterLoot({ "Tester", "Alice", "Bob" })
    forge.fire("COMBAT_LOG_EVENT_UNFILTERED", 0, "UNIT_DIED", "0x0", "", 0, ADD, "Skybreaker Hornblower", 0)
    noCorpse()
    loot({ GUNSHIP_ITEM, CONQ })
    forge.click("RaidLedgerTabButtonLoot")
    local all = tooltipOf("RaidLedgerItemRow1") .. "\n" .. tooltipOf("RaidLedgerItemRow2")
    expect(all).toContain("From: Gunship Battle")
    expect(all).toContain("From: TOKENS & MATERIALS")
    expect(all).toContain("Looted from: Gunship Battle")
    expect(string.find(all, "NPC 36960", 1, true)).toBeNil()
    expect(string.find(all, "Skybreaker Hornblower", 1, true)).toBeNil()
    done()
end)

test("FR-RL-078 AC-02 no time-based guess: a boss fight a minute ago names nothing", function()
    forge.unit("boss1", { name = "Rotface", guid = ROTFACE, isPlayer = false })
    forge.fire("INSTANCE_ENCOUNTER_ENGAGE_UNIT")
    forge.unit("boss1", false)
    forge.advance(60, 5)
    noCorpse()
    loot({ VALITHRIA_ITEM })
    expect(tooltipOf("RaidLedgerItemRow1")).toContain("From: Valithria Dreamwalker")
    done()
    noCorpse()
    loot({ CREST })
    local lines = tooltipOf("RaidLedgerItemRow1")
    expect(lines).toContain("From: Other")
    expect(string.find(lines, "Rotface", 1, true)).toBeNil()
    done()
end)

test("FR-RL-078 AC-03 the group is last, headed like a boss; its tooltip counts each kind", function()
    forge.slash("/ledger byboss on")
    corpse(MARROWGAR, "Lord Marrowgar")
    loot({ MARROWGAR_ITEM, CONQ, CONQ, PROT_HC, SHARD })
    forge.click("RaidLedgerTabButtonLoot")
    expect(row(1)).toBe("Lord Marrowgar (1)")
    expect(row(2)).toContain("Item " .. MARROWGAR_ITEM)
    expect(row(3)).toBe("TOKENS & MATERIALS (4)")
    local tip = tooltipOf("RaidLedgerItemRow3")
    expect(tip).toContain("|T" .. ICON[CONQ] .. ":0|t Conqueror's Mark of Sanctification: 2 (Paladin, Priest, Warlock)")
    expect(tip).toContain("|T" .. ICON[PROT_HC] .. ":0|t Protector's Mark of Sanctification [HC]: 1 (Warrior, Hunter, Shaman)")
    expect(tip).toContain("|T" .. ICON[SHARD] .. ":0|t Shadowfrost Shard: 1")
    expect(string.find(tip, "Saronite", 1, true)).toBeNil()   -- a kind with no item is left out
    -- No hand pick on the group (WEM1, 2026-12-11): a click opens no boss list,
    -- and the tooltip offers none.
    expect(string.find(tip, "Click: choose the boss", 1, true)).toBeNil()
    expect(tip).toContain("TOKENS & MATERIALS")
    forge.click("RaidLedgerItemRow3")
    expect("RaidLedgerBossMenu").toBeHidden()
    expect(forge.errors()).toEqual({})
    done()
end)

test("FR-RL-078 AC-05 a pick against the table wins and the tooltip shows both", function()
    noCorpse()
    loot({ FESTERGUT_ITEM })
    forge.click("RaidLedgerTabButtonLoot")
    expect(row(1)).toBe("Festergut (1)")
    forge.click("RaidLedgerItemRow1")
    -- The boss list stands in front of the RaidLedger window (live run 673670a42706:
    -- both were DIALOG, and the window, raised on click, covered the list).
    expect("RaidLedgerBossMenu").toBeShown()
    expect(forge.frame("RaidLedgerBossMenu"):GetFrameStrata()).toBe("FULLSCREEN_DIALOG")
    forge.click("RaidLedgerBossMenu6")   -- Icecrown order: Rotface is the sixth boss
    expect(row(1)).toBe("Rotface (1)")
    expect(tooltipOf("RaidLedgerItemRow2")).toContain("From: Rotface (picked; table: Festergut)")
    -- Handed out, the award stays under the picked boss (Robin's review of wow-addons#51).
    forge.click("RaidLedgerItemRow2")
    forge.type("RaidLedgerRecipient", "Alice")
    forge.click("RaidLedgerAward")
    forge.fire("CHAT_MSG_LOOT", string.gsub(string.gsub(LOOT_ITEM, "%%s", "Alice", 1), "%%s", link(FESTERGUT_ITEM, "Item " .. FESTERGUT_ITEM), 1), nil)
    local record = db().history[1]
    expect(record.itemID).toBe(FESTERGUT_ITEM)
    expect(record.picked).toBe(true)
    forge.click("RaidLedgerTabButtonAwards")
    local under
    for i = 1, 6 do
        local text = forge.english(forge.text("RaidLedgerAwardLine" .. i) or "")
        if string.find(text, "Rotface (1)", 1, true) then under = i end
        expect(string.find(text, "Festergut (", 1, true)).toBeNil()
    end
    expect(under).toBeTruthy()
    expect(tooltipOf("RaidLedgerAwardLine" .. (under + 1))).toContain("From: Rotface (picked; table: Festergut)")
    -- Rolled again from the open items, it is still Rotface's.
    record.state = "parked"
    forge.click("RaidLedgerTabButtonLoot")
    forge.ns().core.startLaterRoll(record)
    expect(row(1)).toBe("Rotface (1)")
    table.remove(db().history, 1)
    done()
end)

test("FR-RL-078 AC-06 a saved raid shows by the new rules and its records stay as saved", function()
    forge.click("RaidLedgerTabButtonAwards")
    local lines = {}
    for i = 1, 4 do lines[i] = forge.english(forge.text("RaidLedgerAwardLine" .. i) or "") end
    expect(lines[1]).toBe("|cffffcc52Gunship Battle (1)|r")
    expect(lines[2]).toContain("#2")
    expect(lines[3]).toBe("|cffffcc52TOKENS & MATERIALS (1)|r")
    expect(lines[4]).toContain("#1")
    expect(db().history[2].boss).toBe(36612)   -- the token's old guess is still saved
    expect(db().history[2].picked).toBeNil()
    expect(db().history[1].boss).toBeNil()
    expect(db().history[1].npc).toBe(36960)
end)

test("FR-RL-078 AC-04 an uncached kind shows its name without an icon", function()
    db().history[3] = award(3, SARONITE)
    db().nextID = 4
    forge.slash("/ledger byboss off")
    forge.slash("/ledger byboss on")
    forge.click("RaidLedgerTabButtonAwards")
    local found
    for i = 1, 6 do
        local text = forge.english(forge.text("RaidLedgerAwardLine" .. i) or "")
        if string.find(text, "TOKENS & MATERIALS", 1, true) then found = i end
    end
    expect(found).toBeTruthy()
    local tip = tooltipOf("RaidLedgerAwardLine" .. found)
    local name = GetLocale() == "deDE" and "Urtümliches Saronit" or "Primordial Saronite"   -- built in, not cached
    expect(tip).toContain("\n" .. name .. ": 1")
    expect(string.find(tip, ICON[SARONITE], 1, true)).toBeNil()
end)
