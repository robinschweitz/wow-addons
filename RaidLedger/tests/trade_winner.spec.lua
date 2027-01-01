-- FR-RL-066 (raid feedback 2026-12-04, taken over from AutoInvite): HANDELN on
-- an award the player holds for its winner opens a trade with the winner, and
-- the trade window gets every item the player holds for that winner. It only
-- fills the window: the trade log and the awards stay as they were (FR-RL-003).
local CREST = "|cffa335ee|Hitem:20513:0:0:0:0:0:0:0:80|h[Abyssal Crest]|h|r"
local TOME = "|cffa335ee|Hitem:40000:0:0:0:0:0:0:0:80|h[Tome of Testing]|h|r"
local POTION = "|cffffffff|Hitem:33447:0:0:0:0:0:0:0:80|h[Runic Healing Potion]|h|r"
local bags, initiated, picked, placed, distance = {}, {}, {}, {}, 1

before_load(function()
    forge.item(20513, { name = "Abyssal Crest", link = CREST, quality = 4 })
    forge.item(40000, { name = "Tome of Testing", link = TOME, quality = 4 })
    forge.item(33447, { name = "Runic Healing Potion", link = POTION, quality = 1 })
    bags = { [0] = { POTION, CREST, TOME } }
    forge.stub("ContainerFrameItemButton_OnModifiedClick", function() end)
    forge.stub("GetContainerItemLink", function(bag, slot) return bags[bag] and bags[bag][slot] end)
    forge.stub("GetContainerNumSlots", function(bag) return bags[bag] and 16 or 0 end)
    -- Not emulated offline (a real 3.3.5a API, FR-RL-066 reads the stack size): one item per slot.
    forge.stub("GetContainerItemInfo", function(bag, slot) if bags[bag] and bags[bag][slot] then return "icon", 1 end end)
    -- Not emulated offline; the AutoInvite version of this was used live.
    forge.stub("InitiateTrade", function(unit) table.insert(initiated, unit) end)
    forge.stub("CheckInteractDistance", function() return distance end)
    forge.stub("ClearCursor", function() end)
    forge.stub("PickupContainerItem", function(bag, slot) table.insert(picked, bag .. ":" .. slot) end)
    -- As in the client, the slot holds the item right after the click.
    local clicked, offered = {}, GetTradePlayerItemLink
    forge.stub("ClickTradeButton", function(slot) table.insert(placed, slot) clicked[slot] = true end)
    forge.stub("GetTradePlayerItemLink", function(slot) return offered(slot) or (clicked[slot] and "item") or nil end)
end)

local function db() return forge.saved("RaidLedgerDB") end
local function tradeButton() return forge.frame("RaidLedgerAwardTrade") end

test("FR-RL-066 HANDELN trades the winner every item the player holds for them", function()
    forge.frame("RaidLedgerFrame"):Show()   -- the window starts closed (FR-RL-067)
    local names = { "Tester", "Alice", "Bob" }
    forge.raid(names)
    forge.masterLoot(names)
    forge.slash("/ledger newraid confirm")
    forge.slash("/ledger roll 20513")
    forge.roll("Alice", 80)
    forge.advance(31, 0.25)
    forge.slash("/ledger roll 40000")
    forge.roll("Alice", 60)
    forge.advance(31, 0.25)
    expect(forge.english(db().history[1].recipient)).toBe("Alice")
    expect(forge.english(db().history[1].holder)).toBe("Tester")
    expect(forge.english(db().history[2].holder)).toBe("Tester")
    forge.click("RaidLedgerTabButtonAwards")
    forge.click("RaidLedgerAwardLine1")
    expect(forge.english(forge.text("RaidLedgerAwardTrade"))).toBe("TRADE (2)")
    expect(tradeButton():IsEnabled()).toBeTruthy()
    forge.click("RaidLedgerAwardTrade")
    expect(initiated).toEqual({ "raid2" })
    -- The window opens: both items, oldest first, each from its own slot.
    forge.trade("Alice", { CREST, TOME }, { clearOnComplete = true })
    expect(picked).toEqual({ "0:2", "0:3" })
    expect(placed).toEqual({ 1, 2 })
    expect(table.getn(db().trades)).toBe(2)
    expect(forge.english(db().history[1].recipient)).toBe("Alice")
    -- Traded: nothing left for Alice.
    expect(forge.english(forge.text("RaidLedgerAwardTrade"))).toBe("TRADE (0)")
    expect(tradeButton():IsEnabled()).toBeFalsy()
    expect(forge.errors()).toEqual({})
end)

test("FR-RL-066 nothing is put in for a raider the player holds nothing for, or too far away", function()
    picked, placed, initiated = {}, {}, {}
    forge.trade("Bob", {}, { cancel = true })
    expect(picked).toEqual({})
    forge.slash("/ledger trade Bob")
    expect(initiated).toEqual({})
    forge.slash("/ledger roll 20513")
    forge.roll("Bob", 50)
    forge.advance(31, 0.25)
    distance = 0
    forge.slash("/ledger trade Bob")
    expect(initiated).toEqual({})
    distance = 1
    forge.slash("/ledger trade Bob")
    expect(initiated).toEqual({ "raid3" })
    forge.trade("Bob", {}, { cancel = true })
    expect(picked).toEqual({ "0:2" })
    expect(forge.errors()).toEqual({})
end)
