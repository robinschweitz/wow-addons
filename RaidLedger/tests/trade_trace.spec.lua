-- FR-RL-076 (raid of 2026-12-10): the master looter's trades were not logged
-- in a real client, while the live plan passes on the browser client. The
-- trade trace prints each trade event and why a trade was or was not logged,
-- so one test trade on a real client shows the step that fails.
local CREST = "|cffa335ee|Hitem:20513:0:0:0:0:0:0:0:80|h[Abyssal Crest]|h|r"
local POTION = "|cffffffff|Hitem:33447:0:0:0:0:0:0:0:80|h[Runic Healing Potion]|h|r"
local bags = {}

before_load(function()
    forge.item(20513, { name = "Abyssal Crest", link = CREST, quality = 4 })
    forge.item(33447, { name = "Runic Healing Potion", link = POTION, quality = 1 })
    bags = { [0] = { CREST, POTION } }
    forge.stub("ContainerFrameItemButton_OnModifiedClick", function() end)
    forge.stub("GetContainerItemLink", function(bag, slot) return bags[bag] and bags[bag][slot] end)
    forge.stub("GetContainerNumSlots", function(bag) return bags[bag] and 16 or 0 end)
    -- Not emulated offline (a real 3.3.5a API, FR-RL-066 reads the stack size): one item per slot.
    forge.stub("GetContainerItemInfo", function(bag, slot) if bags[bag] and bags[bag][slot] then return "icon", 1 end end)
    -- Not emulated offline: HANDELN fills the window (FR-RL-066, trade_winner.spec.lua).
    forge.stub("ClearCursor", function() end)
    forge.stub("PickupContainerItem", function() end)
    forge.stub("ClickTradeButton", function() end)
end)

local function db() return forge.saved("RaidLedgerDB") end

-- traceLines: the trace lines printed since chat line `since`.
local function traceLines(since)
    local lines = {}
    local chat = forge.chat()
    for i = (since or 0) + 1, #chat do
        if string.find(chat[i], "RaidLedger trade:", 1, true) then table.insert(lines, chat[i]) end
    end
    return lines
end

local function has(lines, text)
    for _, line in ipairs(lines) do
        if string.find(line, text, 1, true) then return true end
    end
    return false
end

-- dump: a stable text of a table, to compare saved data before and after.
local function dump(value)
    if type(value) ~= "table" then return tostring(value) end
    local keys = {}
    for k in pairs(value) do table.insert(keys, tostring(k)) end
    table.sort(keys)
    local parts = {}
    for _, k in ipairs(keys) do
        local v = value[k]
        if v == nil then v = value[tonumber(k)] end
        table.insert(parts, k .. "=" .. dump(v))
    end
    return "{" .. table.concat(parts, ",") .. "}"
end

local function setUp()
    forge.frame("RaidLedgerFrame"):Show()
    local names = { "Tester", "Alice", "Bob", "Cara" }
    forge.raid(names)
    forge.masterLoot(names)
    forge.slash("/ledger newraid confirm")
    forge.slash("/ledger roll 20513")         -- the crest from the bags, Alice wins it
    forge.roll("Alice", 80)
    forge.advance(31, 0.25)
end

test("FR-RL-076 the trace is off by default and prints nothing", function()
    setUp()
    local since = #forge.chat()
    forge.trade("Alice", { CREST }, { clearOnComplete = true })
    expect(#(db().trades or {})).toBe(1)
    expect(#traceLines(since)).toBe(0)
end)

test("FR-RL-076 the trace shows the trade events, the message and the decision", function()
    local since = #forge.chat()
    forge.slash("/ledger tracetrades")
    expect(has(forge.chat(), "trade trace on")).toBe(true)
    forge.trade("Bob", { CREST }, { clearOnComplete = true })
    local lines = traceLines(since)
    expect(has(lines, "TRADE_SHOW partner=Bob")).toBe(true)
    expect(has(lines, "in group=yes")).toBe(true)
    expect(has(lines, "TRADE_PLAYER_ITEM_CHANGED 1 items=20513")).toBe(true)
    expect(has(lines, "AcceptTrade items=20513")).toBe(true)
    expect(has(lines, "TRADE_CLOSED")).toBe(true)
    expect(has(lines, "complete=yes")).toBe(true)
    expect(has(lines, "20513: logged")).toBe(true)
end)

test("FR-RL-076 the trace says why a trade was not logged", function()
    local since = #forge.chat()
    forge.trade("Alice", { POTION }, { clearOnComplete = true })
    expect(has(traceLines(since), "33447: not raid loot")).toBe(true)
    since = #forge.chat()
    forge.trade("Fremder", { CREST }, { clearOnComplete = true })
    expect(has(traceLines(since), "not logged: Fremder is not in the group")).toBe(true)
    since = #forge.chat()
    forge.trade("Bob", { CREST }, { cancel = true })
    expect(has(traceLines(since), "cancelled=yes")).toBe(true)
    -- "Trade complete." with no trade window behind it: the trace says so.
    since = #forge.chat()
    forge.fire("UI_INFO_MESSAGE", forge.frame("ERR_TRADE_COMPLETE"))   -- the client's own text
    expect(has(traceLines(since), "complete=yes")).toBe(true)
    expect(has(traceLines(since), "not logged: no open trade")).toBe(true)
    -- Other client messages outside a trade are not traced.
    since = #forge.chat()
    forge.fire("UI_INFO_MESSAGE", "Something else.")
    expect(#traceLines(since)).toBe(0)
end)

test("FR-RL-076 switching the trace changes no data and sends no message", function()
    local before, sent = dump(db()), #forge.addonMessages()
    forge.slash("/ledger tracetrades")
    expect(has(forge.chat(), "trade trace off")).toBe(true)
    forge.slash("/ledger tracetrades")
    forge.slash("/ledger tracetrades")
    expect(dump(db())).toBe(before)
    expect(#forge.addonMessages()).toBe(sent)
    local since = #forge.chat()
    forge.trade("Cara", { CREST }, { clearOnComplete = true })
    expect(#traceLines(since)).toBe(0)
end)
