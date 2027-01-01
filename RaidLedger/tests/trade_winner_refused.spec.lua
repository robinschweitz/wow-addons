-- FR-RL-066 (live finding 2027-01-01): the client can refuse what RaidLedger puts into the
-- trade window without a word, for example an item split off a stack. RaidLedger must then
-- not claim that the item is in the window.
local CREST = "|cff1eff00|Hitem:20513:0:0:0:0:0:0:0:80|h[Abyssal Crest]|h|r"
local BOOTS = "|cffa335ee|Hitem:20514:0:0:0:0:0:0:0:80|h[Abyssal Boots]|h|r"
local bag, counts, window, cursor, used = {}, {}, {}, nil, {}

before_load(function()
    forge.item(20513, { name = "Abyssal Crest", link = CREST, quality = 2 })
    forge.item(20514, { name = "Abyssal Boots", link = BOOTS, quality = 4 })
    forge.stub("GetContainerItemLink", function(b, slot) return b == 0 and bag[slot] or nil end)
    forge.stub("GetContainerItemInfo", function(b, slot) if b == 0 and bag[slot] then return "icon", counts[slot] end end)
    forge.stub("GetContainerNumSlots", function(b) return b == 0 and 16 or 0 end)
    forge.stub("ClearCursor", function() cursor = nil end)
    forge.stub("PickupContainerItem", function(_, slot) cursor = { link = bag[slot] } end)
    forge.stub("SplitContainerItem", function(_, slot) cursor = { link = bag[slot], split = true } end)
    -- As the client does it: a split stack stays on the cursor, anything else goes into the slot.
    forge.stub("ClickTradeButton", function(slot)
        table.insert(used, slot)
        if cursor and not cursor.split then window[slot], cursor = cursor.link, nil end
    end)
    forge.stub("GetTradePlayerItemLink", function(slot) return window[slot] end)
end)

local function held(id, link, itemID)
    return { id = id, item = link, itemID = itemID, recipient = "Alice", holder = "Tester", state = "given",
             spec = "ms", confirmed = true, at = time(), time = "20:00", rolls = 0 }
end

local status = ""

local function said(text)
    for _, line in ipairs(forge.chat()) do
        if string.find(forge.english(line), text, 1, true) then return true end
    end
    return false
end

test("FR-RL-066 an item the client does not take into the window is named, never claimed as placed", function()
    local ui = forge.ns().ui
    local show = ui.status
    ui.status = function(text) status = text or "" show(text) end
    forge.raid({ "Tester", "Alice" })
    forge.slash("/ledger newraid confirm")
    bag, counts = { CREST, BOOTS }, { 20, 1 }
    table.insert(forge.saved("RaidLedgerDB").history, 1, held(901, CREST, 20513))
    table.insert(forge.saved("RaidLedgerDB").history, 1, held(902, BOOTS, 20514))
    forge.trade("Alice", {}, { cancel = true })
    expect(window).toEqual({ BOOTS })        -- the next item takes the slot that stayed empty
    expect(used).toEqual({ 1, 1 })
    expect(said("1 items for Alice did not go into the trade window: put them in by hand")).toBeTruthy()
    expect(forge.english(status)).toContain("1 won items for Alice are in the trade window")
    expect(#forge.errors()).toBe(0)
end)

test("FR-RL-066 when nothing went in, no line says that items are in the window", function()
    window, used, bag, counts = {}, {}, { CREST }, { 20 }
    table.remove(forge.saved("RaidLedgerDB").history, 1)
    status = ""
    forge.trade("Alice", {}, { cancel = true })
    expect(window).toEqual({})
    expect(status).toBe("")
end)
