-- FR-RL-078 AC-07 on a German client: MARKEN & MATERIAL with all eight kinds
-- fits in VERGABEN and in BEUTE, and its tooltip counts each kind.
local function link(id, name) return "|cffa335ee|Hitem:" .. id .. ":0:0:0:0:0:0:0:80|h[" .. name .. "]|h|r" end
local CREST = link(20513, "Abyssisches Wappen")
local KINDS = {
    { 52027, "Weiheabzeichen des Eroberers", "Interface\\Icons\\INV_Misc_Token_Conqueror" },
    { 52030, "Weiheabzeichen des Eroberers", "Interface\\Icons\\INV_Misc_Token_Conqueror" },
    { 52026, "Weiheabzeichen des Beschützers", "Interface\\Icons\\INV_Misc_Token_Protector" },
    { 52029, "Weiheabzeichen des Beschützers", "Interface\\Icons\\INV_Misc_Token_Protector" },
    { 52025, "Weiheabzeichen des Bezwingers", "Interface\\Icons\\INV_Misc_Token_Vanquisher" },
    { 52028, "Weiheabzeichen des Bezwingers", "Interface\\Icons\\INV_Misc_Token_Vanquisher" },
    { 50274, "Schattenfrostsplitter", "Interface\\Icons\\INV_Misc_Ammo_Gunpowder_01" },
    { 49908, "Urtümliches Saronit", "Interface\\Icons\\INV_Misc_Primordial_Saronite" },
}
local MARROWGAR = "0xF130008F04000101"   -- 36612

before_load(function()
    forge.locale("deDE", {})
    forge.item(20513, { name = "Abyssisches Wappen", link = CREST, quality = 4 })
    for _, kind in ipairs(KINDS) do
        forge.item(kind[1], { name = kind[2], link = link(kind[1], kind[2]), quality = 4, texture = kind[3] })
    end
    forge.stub("UNKNOWNOBJECT", "Unbekannt")
    forge.stub("UnitClassification", function() return "normal" end)
    local history, id = {}, 0
    local function add(item, itemID, npc)
        id = id + 1
        table.insert(history, 1, { id = id, item = item, itemID = itemID, recipient = "Schattenherzwächter" .. id,
            state = "manual", confirmed = true, at = id * 60, time = "21:00", spec = "ms", npc = npc })
    end
    add(CREST, 20513, 36612)
    add(CREST, 20513, 36612)
    for _, kind in ipairs(KINDS) do
        add(link(kind[1], kind[2]), kind[1], 36612)
        add(link(kind[1], kind[2]), kind[1], 36612)   -- two of each: every count is shown
    end
    forge.setSaved("RaidLedgerDB", { nextID = id + 1, history = history, groupByBoss = true })
end)

test("FR-RL-078 AC-07 MARKEN & MATERIAL with every kind fits in VERGABEN", function()
    forge.frame("RaidLedgerFrame"):Show()   -- the window starts closed (FR-RL-067)
    forge.click("RaidLedgerTabButtonAwards")
    expect(forge.text("RaidLedgerAwardLine1")).toBe("|cffffcc52Lord Mark'gar (2)|r")
    expect(forge.text("RaidLedgerAwardLine4")).toBe("|cffffcc52MARKEN & MATERIAL (16)|r")
    forge.sketch("awards-tokens-materials-de", "RaidLedgerFrame")
    expect(forge.layoutIssues("RaidLedgerFrame")).toEqual({})
    forge.hover("RaidLedgerAwardLine4")
    local tip = table.concat(forge.tooltip(), "\n")
    expect(tip).toContain("|TInterface\\Icons\\INV_Misc_Token_Conqueror:0|t Weiheabzeichen des Eroberers [HC]: 2 (Paladin, Priester, Hexenmeister)")
    expect(tip).toContain("Urtümliches Saronit: 2")
    expect(tip).toContain("Weiheabzeichen des Bezwingers: 2 (Schurke, Todesritter, Magier, Druide)")
    forge.hover("RaidLedgerAwardLine4", true)
    expect(#forge.errors()).toBe(0)
end)

test("FR-RL-078 AC-07 MARKEN & MATERIAL with every kind fits in BEUTE", function()
    forge.raid({ "Tester", "Alice", "Bob" })
    forge.masterLoot({ "Tester", "Alice", "Bob" })
    forge.unit("mouseover", false)
    forge.unit("target", { name = "Lord Mark'gar", guid = MARROWGAR, dead = true, isPlayer = false })
    local items = {}
    for _, kind in ipairs(KINDS) do table.insert(items, { id = kind[1] }) end
    forge.openLoot(items)
    forge.advance(0.5, 0.25)
    forge.click("RaidLedgerTabButtonLoot")
    expect(forge.text("RaidLedgerItemRow1")).toBe("MARKEN & MATERIAL (8)")
    forge.sketch("loot-tokens-materials-de", "RaidLedgerFrame")
    expect(forge.layoutIssues("RaidLedgerFrame")).toEqual({})
    expect(#forge.errors()).toBe(0)
    forge.closeLoot()
end)
