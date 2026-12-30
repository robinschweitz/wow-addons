-- FR-RL-088 (wow-addons#64): an item from the bags (/ledger roll) is an open award
-- that waits with its roll; it keeps its row in LOOT when the raid changes, so
-- the roll starts after the answer or the switch (live run 3bbef88ddbc2: no roll after YES).
local CREST = "|cffa335ee|Hitem:20513:0:0:0:0:0:0:0:80|h[Abyssal Crest]|h|r"
local TOME = "|cffa335ee|Hitem:21281:0:0:0:0:0:0:0:60|h[Grimoire of Shadow Bolt]|h|r"
local WEEK = 7 * 86400
local OLD

before_load(function()
    forge.stub("GetContainerNumSlots", function(bag) return bag == 0 and 1 or 0 end)
    forge.stub("GetContainerItemLink", function(bag, slot) return bag == 0 and slot == 1 and TOME or nil end)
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
local function questions()
    local n = 0
    for _, popup in ipairs(forge.popups()) do if popup.which == "RAIDLEDGER_OLD_RAID" then n = n + 1 end end
    return n
end
local function answer(button, reason)
    local popup = forge.popups()[#forge.popups()]
    StaticPopupDialogs[popup.which][button](nil, popup.data, reason)
end

test("FR-RL-088 a bag item's roll starts after the switch to the group's raid", function()
    forge.advance(10, 0.25)
    forge.raid({ "Tester", { name = "Lead", rank = 2 }, "Bob", "Cara" })
    lootMaster(1)
    forge.advance(1, 0.25)
    forge.slash("/ledger roll 21281")                        -- the group was just asked
    expect(questions()).toBe(0)
    local key = "Lead-" .. (time() - 600)
    forge.fire("CHAT_MSG_ADDON", "FLLedger", "H;2.13.0;1;" .. key .. ";;1;", "RAID", "Lead")
    forge.advance(2, 0.25)
    expect(db().session).toBe(key)
    expect(questions()).toBe(0)
    expect(#sentSince(0, "S;" .. key .. ";")).toBe(1)
    forge.roll("Cara", 30)
    forge.advance(31, 0.25)
    expect(forge.english(forge.sent()[#forge.sent()].message)).toContain("goes to Cara - main spec")
    expect(#db().history).toBe(1)
end)
