-- FR-RL-088 (wow-addons#64, AC-03): NO keeps the loaded raid: it is the group's now.
local CREST = "|cffa335ee|Hitem:20513:0:0:0:0:0:0:0:80|h[Abyssal Crest]|h|r"
local TOME = "|cffa335ee|Hitem:21281:0:0:0:0:0:0:0:60|h[Grimoire of Shadow Bolt]|h|r"
local WEEK = 7 * 86400
local OLD

before_load(function()
    forge.item(20513, { name = "Abyssal Crest", link = CREST, quality = 4 })
    forge.item(21281, { name = "Grimoire of Shadow Bolt", link = TOME, quality = 4 })
    local at = time() - WEEK
    OLD = "Tester-" .. at
    forge.setSaved("RaidLedgerDB", { session = OLD, startedAt = at, nextID = 1, raids = {},
        history = { { id = 1, rev = 1, origin = "Tester", itemID = 20513, item = CREST, recipient = "Bob", state = "given",
            confirmed = true, spec = "ms", roll = 50, low = 1, high = 100, winner = "Bob", at = at, time = "20:15" } } })
end)

local function db() return forge.saved("RaidLedgerDB") end
local function sentSince(before, start)
    local out = {}
    for i, m in ipairs(forge.addonMessages()) do
        if i > before and string.sub(m.message, 1, string.len(start)) == start then table.insert(out, m.message) end
    end
    return out
end
local function lootMaster(index) forge.stub("GetLootMethod", function() return "master", nil, index end) end
local function award(item, name)
    forge.frame("RaidLedgerFrame"):Show()
    forge.click("RaidLedgerTabButtonLoot")
    forge.masterLoot({ "Tester", "Bob", "Cara" })
    forge.openLoot({ { id = item } })
    forge.type("RaidLedgerRecipient", name)
    forge.click("RaidLedgerAward")
    forge.advance(0.5, 0.25)                                 -- the client's loot line confirms it
    forge.closeLoot()
end
local function questions()
    local n = 0
    for _, popup in ipairs(forge.popups()) do if popup.which == "RAIDLEDGER_OLD_RAID" then n = n + 1 end end
    return n
end
local function answer(button, reason)
    local popup = forge.popups()[#forge.popups()]
    StaticPopupDialogs[popup.which][button](nil, popup.data, reason)
end
local function chat(text) return string.find(table.concat(forge.english(forge.chat()), "\n"), text, 1, true) ~= nil end

test("FR-RL-088 NO adds the award to the loaded raid and shares that raid", function()
    forge.advance(10, 0.25)
    forge.raid({ "Tester", { name = "Lead", rank = 2 }, "Bob", "Cara" })
    lootMaster(1)
    forge.advance(12, 0.25)
    award(21281, "Cara")
    answer("OnCancel", "clicked")
    forge.advance(4, 0.25)
    expect(db().session).toBe(OLD)
    expect(#db().history).toBe(2)
    expect(#sentSince(0, "N;")).toBe(0)
    expect(#sentSince(0, "A;" .. OLD .. ";Tester;1;")).toBe(1)
    expect(#sentSince(0, "A;" .. OLD .. ";Tester;2;") > 0).toBe(true)
    award(20513, "Bob")
    expect(questions()).toBe(1)
end)
