-- FR-RL-072 (owner decision 2026-12-07): VERGABEN shows beside each recipient
-- whether that player has the item: a check mark when nobody else holds it for
-- them (or the holder's trade to them is in the trade log), an hourglass while
-- another player still holds it. The tooltip says the same in words.
local CREST = "|cffa335ee|Hitem:20513:0:0:0:0:0:0:0:80|h[Abyssal Crest]|h|r"
local RING = "|cffa335ee|Hitem:21282:0:0:0:0:0:0:0:60|h[Abyssal Ring]|h|r"
local READY = "Interface\\RaidFrame\\ReadyCheck-Ready"
local WAITING = "Interface\\RaidFrame\\ReadyCheck-Waiting"
local bags = {}

before_load(function()
    forge.item(20513, { name = "Abyssal Crest", link = CREST, quality = 4 })
    forge.item(21282, { name = "Abyssal Ring", link = RING, quality = 4 })
    bags = { [0] = { CREST, CREST } }
    forge.stub("GetContainerItemLink", function(bag, slot) return bags[bag] and bags[bag][slot] end)
    forge.stub("GetContainerNumSlots", function(bag) return bags[bag] and 16 or 0 end)
    -- Not emulated offline (a real 3.3.5a API, FR-RL-066 reads the stack size): one item per slot.
    forge.stub("GetContainerItemInfo", function(bag, slot) if bags[bag] and bags[bag][slot] then return "icon", 1 end end)
    -- Not emulated offline: HANDELN fills the window (FR-RL-066, trade_winner.spec.lua).
    forge.stub("ClearCursor", function() end)
    forge.stub("PickupContainerItem", function() end)
    forge.stub("ClickTradeButton", function() end)
    local function award(id, item, itemID, who, state, holder)
        return { id = id, item = item, itemID = itemID, recipient = who, holder = holder, state = state,
            spec = "ms", confirmed = true, at = id * 100, time = "21:00", rolls = 0 }
    end
    -- Newest first, as RaidLedger keeps them.
    forge.setSaved("RaidLedgerDB", { nextID = 5, session = "S1", history = {
        award(4, RING, 21282, "Alice", "bank"),                 -- guild bank: no mark
        award(3, CREST, 20513, "Alice", "manual", "Tester"),    -- Tester holds it for Alice
        award(2, CREST, 20513, "Alice", "manual", "Tester"),    -- the older one of the two
        award(1, CREST, 20513, "Alice", "given"),               -- master loot to Alice
    } })
end)

local function joined(lines)
    local out = {}
    for _, l in ipairs(lines) do table.insert(out, type(l) == "table" and (l.text or l[1] or "") or tostring(l)) end
    return table.concat(out, "\n")
end

-- markOf: the mark beside award `id` (nil: none) and its tooltip.
local function markOf(id)
    for i = 1, 20 do
        local row = forge.frame("RaidLedgerAwardLine" .. i)
        if row and row:IsShown() and string.find(forge.text(row) or "", "#" .. id .. " ", 1, true) then
            local mark = forge.frame("RaidLedgerAwardLine" .. i .. "Received")
            forge.hover("RaidLedgerAwardLine" .. i)
            local tip = forge.english(joined(forge.tooltip()))
            forge.hover("RaidLedgerAwardLine" .. i, true)
            return mark:IsShown() and mark:GetTexture() or nil, tip
        end
    end
    error("award #" .. id .. " is not listed")
end

test("FR-RL-072 the recipient's row says whether they have the item", function()
    forge.frame("RaidLedgerFrame"):Show()   -- the window starts closed (FR-RL-067)
    forge.raid({ "Tester", "Alice", "Bob" })
    forge.click("RaidLedgerTabButtonAwards")
    local mark, tip = markOf(1)
    expect(mark).toBe(READY)
    expect(tip).toContain("Alice has the item.")
    for _, id in ipairs({ 2, 3 }) do
        mark, tip = markOf(id)
        expect(mark).toBe(WAITING)
        expect(tip).toContain("Tester still holds it for Alice.")
    end
    mark, tip = markOf(4)
    expect(mark).toBeNil()
    expect(string.find(tip, "has the item", 1, true)).toBeNil()
    expect(string.find(tip, "still holds it", 1, true)).toBeNil()
end)

test("FR-RL-072 a logged trade from the holder answers the oldest award first", function()
    forge.trade("Alice", { CREST }, { clearOnComplete = true })
    expect(table.getn(forge.saved("RaidLedgerDB").trades)).toBe(1)
    forge.click("RaidLedgerTabButtonAwards")
    local mark, tip = markOf(2)
    expect(mark).toBe(READY)
    expect(tip).toContain("Alice has the item.")
    mark, tip = markOf(3)
    expect(mark).toBe(WAITING)
    expect(tip).toContain("Tester still holds it for Alice.")
    -- Only shown: the awards are as they were (FR-RL-003).
    local db = forge.saved("RaidLedgerDB")
    expect(forge.english(db.history[2].holder)).toBe("Tester")
    expect(forge.english(db.history[3].holder)).toBe("Tester")
    expect(forge.errors()).toEqual({})
end)

test("FR-RL-072 marks and long German names fit a full raid", function()
    local names = { "Tester" }
    for i = 1, 24 do table.insert(names, "Langername" .. string.char(96 + i, 96 + i)) end
    forge.raid(names)
    local db = forge.saved("RaidLedgerDB")
    for i = 2, 25 do
        table.insert(db.history, 1, { id = 3 + i, item = CREST, itemID = 20513, recipient = names[i],
            holder = (i % 2 == 0) and "Tester" or nil, state = "manual", spec = "ms", confirmed = true,
            at = 1000 + i, time = "22:00", rolls = 0 })
    end
    db.nextID = 30
    forge.click("RaidLedgerTabButtonLoot")
    forge.click("RaidLedgerTabButtonAwards")
    expect(forge.layoutIssues(RaidLedgerFrame)).toEqual({})
    forge.sketch("received-marks", RaidLedgerFrame)
end)
