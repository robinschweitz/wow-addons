-- FR-RL-088 (wow-addons#64, AC-03): nobody started a new raid and the old one has
-- no ID: the editor is asked before the award counts; YES starts tonight's raid.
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
local function raidOf(session)
    if db().session == session then return db() end
    for _, raid in ipairs(db().raids) do if raid.session == session then return raid end end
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

test("FR-RL-088 the first award asks once, with the raid's date, and is not sent before the answer", function()
    forge.advance(10, 0.25)
    forge.raid({ "Tester", { name = "Lead", rank = 2 }, "Bob", "Cara" })
    lootMaster(1)
    forge.advance(12, 0.25)
    award(21281, "Cara")
    forge.advance(5, 0.25)
    expect(questions()).toBe(1)
    local popup = forge.popups()[#forge.popups()]
    expect(popup.which).toBe("RAIDLEDGER_OLD_RAID")
    local german = GetLocale() == "deDE"
    expect(popup.text1).toBe(forge.ns().lootTime.show(time() - WEEK, german and "%d.%m." or "%m/%d"))
    expect(#sentSince(0, "A;")).toBe(0)
end)

test("FR-RL-088 YES starts a new raid for the group with only that award", function()
    answer("OnAccept")
    forge.advance(3, 0.25)
    expect(db().session == OLD).toBe(false)
    expect(#db().history).toBe(1)
    expect(db().history[1].itemID).toBe(21281)
    expect(#raidOf(OLD).history).toBe(1)
    expect(sentSince(0, "N;")).toEqual({ "N;" .. db().session })
    expect(#sentSince(0, "A;" .. db().session .. ";Tester;")).toBe(1)
    expect(#sentSince(0, "A;" .. OLD)).toBe(0)
    award(20513, "Bob")
    expect(#db().history).toBe(2)
    expect(questions()).toBe(1)                              -- asked once
end)

test("FR-RL-088 the question lies above the RaidLedger window and gives the shared popup back", function()
    local dialog = CreateFrame("Frame", nil, UIParent)       -- a StaticPopup slot, used by every addon
    dialog:SetFrameStrata("DIALOG")
    local button = CreateFrame("Button", nil, dialog)
    button:SetFrameStrata("DIALOG")                          -- it keeps its own strata (live run 60f9ba1727b5)
    local popup = StaticPopupDialogs["RAIDLEDGER_OLD_RAID"]
    popup.OnShow(dialog)
    expect(dialog:GetFrameStrata()).toBe("FULLSCREEN_DIALOG")
    expect(button:GetFrameStrata()).toBe("FULLSCREEN_DIALOG")
    popup.OnHide(dialog)
    expect(dialog:GetFrameStrata()).toBe("DIALOG")
    expect(button:GetFrameStrata()).toBe("DIALOG")
end)
