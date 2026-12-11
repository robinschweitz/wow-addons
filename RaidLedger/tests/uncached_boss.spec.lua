-- FR-RL-064 with items the client has not cached yet: such an item comes
-- into the loot window without a link and gets it a moment later. Live
-- (2026-12-02) the first gunship chest of a new client showed only the last
-- killed add ("NPC 37035"), as the boss was decided from the cached items alone.
local function link(id, name) return "|cffa335ee|Hitem:" .. id .. ":0:0:0:0:0:0:0:80|h[" .. name .. "]|h|r" end
local GUNSHIP_ITEM = 49998     -- only the Gunship Armory
local SARONITE = 49908         -- Primordial Saronite: in no list
local ADD = "0xF1300090AB000123"        -- 37035, a gunship add

before_load(function()
    forge.item(GUNSHIP_ITEM, { name = "Item " .. GUNSHIP_ITEM, link = link(GUNSHIP_ITEM, "Item " .. GUNSHIP_ITEM), quality = 4 })
    forge.item(SARONITE, { name = "Primordial Saronite", link = link(SARONITE, "Primordial Saronite"), quality = 4 })
    forge.stub("UnitClassification", function() return "normal" end)
    forge.stub("UNKNOWNOBJECT", "Unknown")
end)

local function db() return forge.saved("RaidLedgerDB") end

local function chest(items)
    forge.unit("target", false)
    forge.unit("mouseover", false)
    forge.openLoot(items)
    forge.advance(0.5, 0.25)
end

local function sourceOfRow(n)
    forge.click("RaidLedgerTabButtonLoot")
    forge.hover("RaidLedgerItemRow" .. n)
    local lines = forge.tooltip()
    forge.hover("RaidLedgerItemRow" .. n, true)
    return lines
end

test("FR-RL-064 an item that gets its link later still names the chest's boss", function()
    forge.frame("RaidLedgerFrame"):Show()   -- the window starts closed (FR-RL-067)
    forge.raid({ "Tester", "Alice", "Bob" })
    forge.masterLoot({ "Tester", "Alice", "Bob" })
    -- An add dies during the fight; its kill is the window's last kill.
    forge.fire("COMBAT_LOG_EVENT_UNFILTERED", 0, "UNIT_DIED", "0x0", "", 0, ADD, "Skybreaker Hornblower", 0)
    chest({ { id = SARONITE }, { name = "Uncached" } })
    -- FR-RL-078: saronite is in TOKENS & MATERIALS, and the add names nothing.
    local first = forge.english(table.concat(sourceOfRow(1), "\n"))
    expect(first).toContain("From: TOKENS & MATERIALS")
    expect(string.find(first, "Skybreaker Hornblower", 1, true)).toBeNil()
    expect(string.find(first, "NPC 37035", 1, true)).toBeNil()
    chest({ { id = SARONITE }, { id = GUNSHIP_ITEM } })   -- the client now has the second link
    local both = forge.english(table.concat(sourceOfRow(1), "\n") .. "\n" .. table.concat(sourceOfRow(2), "\n"))
    expect(both).toContain("From: Gunship Battle")
    expect(both).toContain("Looted from: Gunship Battle")   -- the saronite listed before
    forge.closeLoot()
    forge.slash("/ledger clear")
end)

test("FR-RL-064 an item handed out before the boss was known gets it too", function()
    forge.slash("/ledger collect on")
    chest({ { id = SARONITE }, { name = "Uncached" } })
    local saronite = db().history[1]
    expect(saronite.itemID).toBe(SARONITE)
    expect(forge.english(saronite.state)).toBe("parked")
    chest({ { name = "Gone" }, { id = GUNSHIP_ITEM } })
    expect(saronite.boss).toBe(36948)
    expect(#forge.errors()).toBe(0)
    forge.closeLoot()
end)
