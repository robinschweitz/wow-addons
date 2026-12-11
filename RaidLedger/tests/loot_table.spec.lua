-- FR-RL-064: the boss from the loot table. Each item of LootTable.lua names
-- the bosses that drop it; loot from no boss corpse (chest, trash or an
-- untargeted corpse) belongs to the one boss all its listed items share.
local function link(id, name) return "|cffa335ee|Hitem:" .. id .. ":0:0:0:0:0:0:0:80|h[" .. name .. "]|h|r" end
local MARROWGAR_ITEM = 49949   -- only Lord Marrowgar
local GUNSHIP_ITEM = 49998     -- only the Gunship Armory
local VALITHRIA_ITEM = 50183   -- only Valithria's cache
local ANUBARAK_ITEM = 47054    -- only Anub'arak (Trial of the Crusader)
local PATCHWERK_ITEM = 39261   -- Patchwerk and Gluth
local THADDIUS_ITEM = 39291    -- Thaddius and Gluth
local TOKEN = 52025            -- several bosses: in no list
local ROTFACE = "0xF130008F13000102"     -- 36627
local TEMPLAR = "0xF130003B6900182E"     -- 15209, trash

before_load(function()
    for _, id in ipairs({ MARROWGAR_ITEM, GUNSHIP_ITEM, VALITHRIA_ITEM, ANUBARAK_ITEM, PATCHWERK_ITEM,
        THADDIUS_ITEM, TOKEN }) do
        forge.item(id, { name = "Item " .. id, link = link(id, "Item " .. id), quality = 4 })
    end
    forge.stub("UnitClassification", function() return "normal" end)
    forge.stub("UNKNOWNOBJECT", "Unknown")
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

local function sourceOfRow(n)
    forge.click("RaidLedgerTabButtonLoot")
    forge.hover("RaidLedgerItemRow" .. (n or 1))
    local lines = forge.tooltip()
    forge.hover("RaidLedgerItemRow" .. (n or 1), true)
    return lines
end

local function done()
    forge.closeLoot()
    forge.slash("/ledger clear")
end

test("FR-RL-064 a chest without boss fight or name gets its boss from its items", function()
    forge.frame("RaidLedgerFrame"):Show()   -- the window starts closed (FR-RL-067)
    forge.raid({ "Tester", "Alice", "Bob" })
    forge.masterLoot({ "Tester", "Alice", "Bob" })
    noCorpse()
    loot({ GUNSHIP_ITEM, TOKEN })
    -- FR-RL-078: the token goes to TOKENS & MATERIALS and says where it was looted.
    local both = forge.english(table.concat(sourceOfRow(1), "\n") .. "\n" .. table.concat(sourceOfRow(2), "\n"))
    expect(both).toContain("From: Gunship Battle")
    expect(both).toContain("From: TOKENS & MATERIALS")
    expect(both).toContain("Looted from: Gunship Battle")   -- the token follows the window
    GiveMasterLoot(1, 2)                          -- Alice
    forge.advance(0.1)
    expect(db().history[1].boss).toBe(36948)
    expect(db().history[1].npc).toBeNil()         -- the export's source stays as it was
    done()
end)

test("FR-RL-064 the items win over a boss fight that just ended", function()
    forge.unit("boss1", { name = "Rotface", guid = ROTFACE, isPlayer = false })
    forge.fire("INSTANCE_ENCOUNTER_ENGAGE_UNIT")
    forge.unit("boss1", false)
    forge.advance(60, 5)
    noCorpse()
    loot({ VALITHRIA_ITEM })
    expect(forge.english(sourceOfRow(1))).toContain("From: Valithria Dreamwalker")
    done()
    forge.advance(600, 30)                        -- the fight no longer counts for the next tests
end)

test("FR-RL-064 boss loot on a trash corpse names the boss; the export keeps the corpse", function()
    corpse(TEMPLAR, "Crimson Templar")
    loot({ MARROWGAR_ITEM })
    expect(forge.english(sourceOfRow(1))).toContain("From: Lord Marrowgar")
    GiveMasterLoot(1, 3)                          -- Bob
    forge.advance(0.1)
    expect(db().history[1].boss).toBe(36612)
    expect(db().history[1].npc).toBe(15209)
    done()
end)

-- FR-RL-078 (#40): the table decides before the corpse (before, Rotface won).
test("FR-RL-078 the table names the boss even on another boss's corpse", function()
    corpse(ROTFACE, "Rotface")
    loot({ MARROWGAR_ITEM })
    expect(forge.english(sourceOfRow(1))).toContain("From: Lord Marrowgar")
    done()
end)

-- FR-RL-078 (#40): per item, each keeps its own table boss; a token alone
-- names no boss and goes to TOKENS & MATERIALS with no "Looted from".
test("FR-RL-078 items of two bosses keep their own boss; a token alone names none", function()
    noCorpse()
    loot({ MARROWGAR_ITEM, GUNSHIP_ITEM })
    local both = forge.english(table.concat(sourceOfRow(1), "\n") .. "\n" .. table.concat(sourceOfRow(2), "\n"))
    expect(both).toContain("From: Lord Marrowgar")
    expect(both).toContain("From: Gunship Battle")
    done()
    noCorpse()
    loot({ TOKEN })
    local lines = forge.english(table.concat(sourceOfRow(1), "\n"))
    expect(lines).toContain("From: TOKENS & MATERIALS")
    expect(string.find(lines, "Looted from", 1, true)).toBeNil()
    done()
end)

test("FR-RL-064 bosses of the other raids are named from the table", function()
    noCorpse()
    loot({ ANUBARAK_ITEM })
    expect(forge.english(sourceOfRow(1))).toContain("From: Anub'arak")
    done()
end)

test("FR-RL-064 an item two bosses drop narrows the boss down (Gluth drops other bosses' loot)", function()
    noCorpse()
    loot({ PATCHWERK_ITEM })
    expect(forge.english(sourceOfRow(1))).toContain("From: Other")   -- Patchwerk or Gluth
    done()
    noCorpse()
    loot({ PATCHWERK_ITEM, THADDIUS_ITEM })
    expect(forge.english(sourceOfRow(1))).toContain("From: Gluth")
    done()
end)

test("FR-RL-064 the German chest names of the table are built in", function()
    noCorpse()
    GameTooltip:SetOwner(UIParent, "ANCHOR_NONE")
    GameTooltip:SetText("Truhe des Kanonenboots")
    GameTooltip:Show()
    loot({ TOKEN })
    GameTooltip:Hide()
    expect(forge.english(sourceOfRow(1))).toContain("Looted from: Gunship Battle")   -- FR-RL-078: the token's group says where
    done()
end)
