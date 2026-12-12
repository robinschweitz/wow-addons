-- FR-RL-055 (wow-addons#44, decided 2026-12-11): in a raid only editors change the ledger. The raid
-- leader is always an editor, nobody is removed automatically, editors change the list, a master looter
-- off the list counts for nothing (unless the raid leader runs no RaidLedger), and the editors are asked
-- to add such a master looter. Solo and party: editor_rights_groups.spec.lua; layout: _deDE.
local CREST = "|cffa335ee|Hitem:20513:0:0:0:0:0:0:0:80|h[Abyssal Crest]|h|r"

before_load(function()
    forge.item(20513, { name = "Abyssal Crest", link = CREST, quality = 4 })
end)

local function db() return forge.saved("RaidLedgerDB") end

local function receive(message, sender)
    forge.fire("CHAT_MSG_ADDON", "FLLedger", message, "RAID", sender)
end

local SESSION = "Lead-1281052000"
local function award(n, recipient, by)
    return "A;" .. SESSION .. ";" .. (by or "Lead") .. ";" .. n .. ";1;1281052900;20513;;" .. recipient
        .. ";given;1;ms;50;1;100;" .. recipient .. ";1;;12:01"
end

local function listed(name)
    for _, editor in ipairs(db().editors or {}) do
        if editor == name then return true end
    end
    return false
end

local function chatSays(text)
    for _, line in ipairs(forge.chat()) do
        if string.find(forge.english(line.message or line.text or tostring(line)), text, 1, true) then return true end
    end
    return false
end

local function popup() return forge.frame("RaidLedgerEditorPopup") end

local function masterLootTo()   -- raid1 is the master looter (forge.masterLoot)
    forge.masterLoot({})
    forge.fire("PARTY_LOOT_METHOD_CHANGED")
    forge.advance(1, 0.25)
end

test("FR-RL-055 AC-01 in a raid the raid leader is an editor, and their awards count", function()
    forge.raid({ { name = "Tester" }, { name = "Lead", rank = 2 }, "Bob", "Cara" })
    forge.advance(1, 0.25)
    expect(listed("Lead")).toBe(true)
    receive(award(1, "Bob"), "Lead")
    expect(#db().history).toBe(1)
end)

test("FR-RL-055 AC-02 the list is never open: a raider off the list changes nothing", function()
    receive(award(2, "Cara", "Bob"), "Bob")
    expect(#db().history).toBe(1)
    forge.slash("/ledger allow Dora")
    expect(listed("Dora")).toBe(false)
    expect(forge.english(forge.lastChat())).toContain("Only the editors")
end)

test("FR-RL-055 AC-06 a new raid leader is added and the former one stays", function()
    forge.raid({ { name = "Tester" }, { name = "Lead", rank = 1 }, "Bob", { name = "Cara", rank = 2 } })
    forge.fire("PARTY_LEADER_CHANGED")
    forge.advance(1, 0.25)
    expect(listed("Cara")).toBe(true)
    expect(listed("Lead")).toBe(true)
end)

test("FR-RL-055 AC-07 the raid leader cannot be removed", function()
    forge.leader(true)
    forge.raid({ { name = "Bob" }, { name = "Tester", rank = 2 }, "Lead", "Cara", "Dora" })
    forge.advance(1, 0.25)
    expect(listed("Tester")).toBe(true)
    forge.slash("/ledger deny Tester")
    expect(listed("Tester")).toBe(true)
    expect(forge.english(forge.lastChat())).toContain("leads the raid and stays an editor")
    forge.slash("/ledger deny Cara")   -- a former raid leader is removed by hand only
    expect(listed("Cara")).toBe(false)
end)

test("FR-RL-055 AC-03 a master looter off the list counts for nothing, and the editors are asked", function()
    masterLootTo()
    receive(award(3, "Dora", "Bob"), "Bob")
    expect(#db().history).toBe(1)
    expect(chatSays("Bob is master looter but not an editor")).toBe(true)
    expect(chatSays("/ledger allow Bob")).toBe(true)
    expect(popup():IsShown()).toBe(true)
    expect(forge.findText("Bob", true)).toBeTruthy()
end)

test("FR-RL-055 AC-04 the popup adds the master looter, and their awards count", function()
    local before = #forge.addonMessages()
    forge.click("RaidLedgerEditorPopupAdd")
    expect(listed("Bob")).toBe(true)
    expect(popup():IsShown()).toBe(false)
    forge.advance(1, 0.25)
    local shared = false
    local all = forge.addonMessages()
    for i = before + 1, #all do
        if string.sub(all[i].message, 1, 2) == "E;" and string.find(all[i].message, "Bob", 1, true) then shared = true end
    end
    expect(shared).toBe(true)
    receive(award(4, "Dora", "Bob"), "Bob")
    expect(#db().history).toBe(2)
end)

test("FR-RL-055 AC-05 an added master looter stays, and no popup shows again", function()
    forge.stub("GetLootMethod", function() return "group", nil, nil end)
    forge.fire("PARTY_LOOT_METHOD_CHANGED")
    forge.advance(1, 0.25)
    forge.stub("GetLootMethod", function() return "master", 0, 1 end)
    forge.fire("PARTY_LOOT_METHOD_CHANGED")
    forge.advance(1, 0.25)
    expect(listed("Bob")).toBe(true)
    expect(popup():IsShown()).toBe(false)
end)

test("FR-RL-055 AC-08 editors change the list, a shared list keeps the raid leader, others are refused", function()
    receive("E;" .. (time() + 100) .. ";Bob,Dana", "Bob")
    expect(listed("Dana")).toBe(true)
    expect(listed("Tester")).toBe(true)        -- the raid leader stays on every list
    receive("E;" .. (time() + 200) .. ";Cara", "Cara")
    expect(listed("Cara")).toBe(false)
    expect(listed("Dana")).toBe(true)
end)

test("FR-RL-055 Ignore closes the popup and changes nothing", function()
    forge.raid({ { name = "Finn" }, { name = "Tester", rank = 2 }, "Bob", "Dana" })
    masterLootTo()
    expect(popup():IsShown()).toBe(true)
    forge.click("RaidLedgerEditorPopupIgnore")
    expect(popup():IsShown()).toBe(false)
    expect(listed("Finn")).toBe(false)
end)

test("FR-RL-055 the master looter counts while the raid leader runs no RaidLedger, not after its hello", function()
    forge.leader(false)
    forge.raid({ { name = "Mia" }, { name = "Tester" }, { name = "Rex", rank = 2 }, "Bob" })
    masterLootTo()
    local before = #db().history
    receive(award(5, "Bob", "Mia"), "Mia")
    expect(#db().history).toBe(before + 1)
    receive("H;2.12.0;1", "Rex")
    receive(award(6, "Bob", "Mia"), "Mia")
    expect(#db().history).toBe(before + 1)
    expect(listed("Mia")).toBe(false)
end)
