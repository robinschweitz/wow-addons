-- FR-RL-066 change of 2026-12-07 (owner decisions, review on PR #16): the trade
-- window gets the won copies: a bag item with the award's own link before one
-- that only shares the item ID, and from a stack only as many as are owed,
-- never the player's whole stack. It fills also when the winner opens the trade.
local TOKEN = "|cffa335ee|Hitem:52025:0:0:0:0:0:0:0:80|h[Vanquisher's Mark of Sanctification]|h|r"
-- Two copies of one ring with different random suffixes: same item ID, other links.
local RING_A = "|cffa335ee|Hitem:49949:0:0:0:0:0:-5:0:80|h[Band of the Bone Colossus of the Bear]|h|r"
local RING_B = "|cffa335ee|Hitem:49949:0:0:0:0:0:-7:0:80|h[Band of the Bone Colossus of the Tiger]|h|r"
local bags, counts, picked, split, placed = {}, {}, {}, {}, {}

before_load(function()
    forge.item(52025, { name = "Vanquisher's Mark of Sanctification", link = TOKEN, quality = 4 })
    forge.item(49949, { name = "Band of the Bone Colossus", link = RING_A, quality = 4 })
    -- Slot 1: the player's own stack of 3 tokens (2 of them their own); 2 and 3: the rings.
    bags = { [0] = { TOKEN, RING_A, RING_B } }
    counts = { [0] = { 3, 1, 1 } }
    forge.stub("GetContainerItemLink", function(bag, slot) return bags[bag] and bags[bag][slot] end)
    forge.stub("GetContainerItemInfo", function(bag, slot)
        if bags[bag] and bags[bag][slot] then return "icon", counts[bag][slot] end
    end)
    forge.stub("GetContainerNumSlots", function(bag) return bags[bag] and 16 or 0 end)
    forge.stub("ClearCursor", function() end)
    forge.stub("PickupContainerItem", function(bag, slot) table.insert(picked, bag .. ":" .. slot) end)
    forge.stub("SplitContainerItem", function(bag, slot, count) table.insert(split, bag .. ":" .. slot .. "x" .. count) end)
    -- As in the client, the slot holds the item right after the click.
    local clicked, offered = {}, GetTradePlayerItemLink
    forge.stub("ClickTradeButton", function(slot) table.insert(placed, slot) clicked[slot] = true end)
    forge.stub("GetTradePlayerItemLink", function(slot) return offered(slot) or (clicked[slot] and "item") or nil end)
end)

local function db() return forge.saved("RaidLedgerDB") end

local function held(id, link, itemID)
    return { id = id, item = link, itemID = itemID, recipient = "Alice", holder = "Tester", state = "given",
             spec = "ms", confirmed = true, at = time(), time = "20:00", rolls = 0 }
end

test("FR-RL-066 a won token comes off the stack alone, and the ring with the won link is the one traded", function()
    forge.raid({ "Tester", "Alice" })
    forge.slash("/ledger newraid confirm")
    table.insert(db().history, 1, held(901, TOKEN, 52025))
    table.insert(db().history, 1, held(902, RING_B, 49949))
    -- Alice opens the trade herself: the window is filled all the same.
    forge.trade("Alice", { TOKEN, RING_B }, { cancel = true })
    expect(split).toEqual({ "0:1x1" })              -- one token split off, not the stack of 3
    expect(picked).toEqual({ "0:3" })               -- the ring with the won (Tiger) link, not slot 2
    expect(placed).toEqual({ 1, 2 })
    expect(#forge.errors()).toBe(0)
end)
