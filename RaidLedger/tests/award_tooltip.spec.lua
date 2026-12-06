-- The VERGABEN tooltip of an award shows that award and the recipient's tally
-- line, not every item the recipient got or holds (live, 2026-12-02: with the
-- collector, the master looter's list of held items hid the hovered award).
-- Elsewhere the player's item list leaves out open items (FR-RL-065).
local CREST = "|cffa335ee|Hitem:20513:0:0:0:0:0:0:0:80|h[Abyssal Crest]|h|r"
local RING = "|cffa335ee|Hitem:21282:0:0:0:0:0:0:0:60|h[Abyssal Ring]|h|r"
local BOOTS = "|cffa335ee|Hitem:20514:0:0:0:0:0:0:0:60|h[Abyssal Boots]|h|r"

before_load(function()
    forge.item(20513, { name = "Abyssal Crest", link = CREST, quality = 4 })
    forge.item(21282, { name = "Abyssal Ring", link = RING, quality = 4 })
    forge.item(20514, { name = "Abyssal Boots", link = BOOTS, quality = 4 })
    local function award(id, item, itemID, who, state, spec)
        return { id = id, item = item, itemID = itemID, recipient = who, state = state, spec = spec, confirmed = true,
            at = id * 100, time = "21:00", rolls = 0 }
    end
    forge.setSaved("RaidLedgerDB", { nextID = 3, history = {
        award(3, BOOTS, 20514, "Alice", "parked"),        -- held by Alice, still to be rolled
        award(2, RING, 21282, "Alice", "given", "ms"),
        award(1, CREST, 20513, "Alice", "given", "ms"),
    } })
end)

local function joined(lines)
    local out = {}
    for _, l in ipairs(lines) do table.insert(out, type(l) == "table" and (l.text or l[1] or "") or tostring(l)) end
    return table.concat(out, "\n")
end

test("the award tooltip shows the award and the tally line, not the other items", function()
    forge.frame("RaidLedgerFrame"):Show()   -- the window starts closed (FR-RL-067)
    forge.click("RaidLedgerTabButtonAwards")
    local names = { "Abyssal Crest", "Abyssal Ring", "Abyssal Boots" }   -- by award ID
    for row = 1, 2 do
        forge.hover("RaidLedgerAwardLine" .. row)
        local text = forge.english(joined(forge.tooltip()))
        forge.hover("RaidLedgerAwardLine" .. row, true)
        local id = tonumber(string.match(text, "Award #(%d+): Alice"))
        expect(id).toBeTruthy()
        expect(forge.english(text)).toContain("Alice this raid: items 2 MS / 0 OS")
        for other, name in ipairs(names) do
            if other ~= id then expect(string.find(text, name, 1, true)).toBeNil() end
        end
    end
    expect(#forge.errors()).toBe(0)
end)
