-- Editors and addon users (raid feedback 2026-10-19): a list of names that may
-- change the ledger (start rolls, award, correct), set in the SETTINGS panel or
-- with /ledger allow|deny and shared with the group; everybody else only
-- watches. The panel also shows which raid members run RaidLedger or
-- RaidWishlist. Since 2026-12-11 (FR-RL-055, wow-addons#44) the list is never open in a raid: the
-- raid leader is always on it (more in editor_rights.spec.lua).
local CREST = "|cffa335ee|Hitem:20513:0:0:0:0:0:0:0:80|h[Abyssal Crest]|h|r"
local TOME = "|cffa335ee|Hitem:21281:0:0:0:0:0:0:0:60|h[Grimoire of Shadow Bolt]|h|r"

before_load(function()
    forge.item(20513, { name = "Abyssal Crest", link = CREST, quality = 4 })
    forge.item(21281, { name = "Grimoire of Shadow Bolt", link = TOME, quality = 4 })
end)

local function db() return forge.saved("RaidLedgerDB") end

local function receive(message, sender)
    forge.fire("CHAT_MSG_ADDON", "FLLedger", message, "RAID", sender or "Alice")
end

-- sentSince: addon messages after the n-th, without roll starts and open lists.
local function sentSince(n)
    local out = {}
    local all = forge.addonMessages()
    for i = n + 1, #all do
        local kind = string.sub(all[i].message, 1, 2)
        if kind ~= "S;" and kind ~= "O;" then table.insert(out, all[i].message) end
    end
    return out
end

local function raidSaid(text)
    for _, m in ipairs(forge.sent()) do
        if string.find(forge.english(m.message), text, 1, true) then return true end
    end
    return false
end

local function settings()
    return forge.frame("RaidLedgerSettings")
end

test("after login the ledger says hello and asks who runs the addons", function()
    forge.frame("RaidLedgerFrame"):Show()   -- the window starts closed (FR-RL-067)
    forge.raid({ { name = "Tester", rank = 2 }, { name = "Alice", rank = 1 }, "Bob", "Cara", "Dora" })
    forge.advance(10, 0.25)
    local sent = table.concat(sentSince(0), "\n")
    expect(forge.english(sent)).toContain("HQ;Tester")
    expect(sent).toContain("H;2.12.0;1")
end)

test("a hello query is answered with this ledger's version", function()
    local before = #forge.addonMessages()
    receive("HQ;Alice")
    forge.advance(2, 0.25)
    expect(table.concat(sentSince(before), "\n")).toContain("H;2.12.0;1")
end)

test("the settings list raid members with their addons", function()
    receive("H;2.5.0;1", "Alice")
    receive("HW;1.5.0", "Bob")
    receive("H;2.3.0;0", "Cara")
    if not RaidLedgerFrame:IsShown() then forge.slash("/ledger") end
    forge.click(forge.frame("RaidLedgerSettingsButton"))
    expect(settings():IsShown()).toBe(true)
    expect(forge.findText(forge.L("Alice  2.5.0"))).toBeTruthy()
    expect(forge.findText(forge.L("Bob  WL 1.5.0"))).toBeTruthy()
    expect(forge.findText(forge.L("Cara  2.3.0"))).toBeTruthy()
    expect(forge.findText(forge.L("Dora  -"))).toBeTruthy()
    expect(forge.findText(forge.L("ADDON IN THE GROUP (4/5)"))).toBeTruthy()
    expect(forge.layoutIssues(RaidLedgerFrame)).toEqual({})
end)

test("FR-RL-055 the raid leader (you) is on the list; adding an editor in the settings shares it", function()
    expect(forge.english(db().editors)).toEqual({ "Tester" })
    local before = #forge.addonMessages()
    forge.click("RaidLedgerRulesButton")
    forge.type(forge.frame("RaidLedgerEditorName"), "Alice")
    forge.clickText(forge.L("ADD"))
    expect(forge.english(db().editors)).toEqual({ "Tester", "Alice" })
    forge.advance(1, 0.25)
    local sent = table.concat(sentSince(before), "\n")
    expect(forge.english(sent)).toContain(";Tester,Alice")
    expect(string.sub(sent, 1, 2)).toBe("E;")
    expect(forge.findText(forge.L("Alice"))).toBeTruthy()
    expect(forge.layoutIssues(RaidLedgerFrame)).toEqual({})
end)

test("/ledger deny removes an editor, /ledger allow adds one", function()
    forge.slash("/ledger deny Alice")
    expect(forge.english(db().editors)).toEqual({ "Tester" })
    forge.slash("/ledger allow cara")
    expect(forge.english(db().editors)).toEqual({ "Tester", "Cara" })
    forge.slash("/ledger editors")
    expect(forge.english(forge.lastChat())).toContain("Tester, Cara")
end)

test("FR-RL-055 awards from players who are not on the list are ignored", function()
    forge.slash("/ledger newraid confirm")
    receive("A;Bob-1281059000;Bob;1;1;1281052900;21281;;Bob;given;1;ms;50;1;100;Bob;1;;12:01", "Bob")
    expect(#db().history).toBe(0)
    receive("A;Cara-1281059000;Cara;1;1;1281052900;21281;;Dora;given;1;ms;50;1;100;Dora;1;;12:01", "Cara")
    expect(#db().history).toBe(1)
end)

test("a newer list from an editor replaces this one, keeping the raid leader; one from anybody else does not", function()
    receive("E;" .. (time() + 100) .. ";Bob", "Bob")
    expect(forge.english(db().editors)).toEqual({ "Tester", "Cara" })
    receive("E;" .. (time() + 100) .. ";Cara,Alice", "Cara")
    expect(forge.english(db().editors)).toEqual({ "Cara", "Alice", "Tester" })
end)

test("FR-RL-055 off the list the ledger only watches: no rolls, no awards, no corrections", function()
    forge.click("RaidLedgerTabButtonLoot")   -- from the settings to the loot
    forge.slash("/ledger newraid confirm")
    -- Alice leads the raid now; a newer list from Cara leaves you (the former raid leader) out.
    forge.raid({ { name = "Tester" }, { name = "Alice", rank = 2 }, "Bob", "Cara", "Dora" })
    receive("E;" .. (time() + 150) .. ";Cara,Alice", "Cara")
    expect(forge.english(db().editors)).toEqual({ "Cara", "Alice" })
    local before = #forge.sent()
    forge.openLoot({ { id = 20513 } })
    forge.slash("/ledger start")
    expect(#forge.sent()).toBe(before)
    expect(forge.findText(forge.L("Only the editors"), true)).toBeTruthy()
    forge.type(forge.frame("RaidLedgerRecipient"), "Bob")
    forge.click("RaidLedgerAward")
    expect(#db().history).toBe(0)
    forge.slash("/ledger set 1 Bob")
    expect(#forge.sent()).toBe(before)
    forge.closeLoot()
end)

test("a list without you cannot be changed by you", function()
    forge.slash("/ledger allow Bob")
    expect(forge.english(db().editors)).toEqual({ "Cara", "Alice" })
    expect(forge.english(forge.lastChat())).toContain("Only the editors")
end)

test("FR-RL-055 an emptied list keeps the raid leader: the list is never open again", function()
    receive("E;" .. (time() + 200) .. ";", "Cara")
    expect(forge.english(db().editors)).toEqual({ "Alice" })
    forge.openLoot({ { id = 20513 } })
    forge.slash("/ledger start")
    expect(raidSaid("[Loot] " .. CREST .. " - /rnd now!")).toBe(false)
    expect(forge.english(forge.lastChat())).toContain("Only the editors")
    forge.closeLoot()
end)

