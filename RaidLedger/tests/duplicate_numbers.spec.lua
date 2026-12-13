-- FR-RL-081: every ledger numbers its own awards, so two awards of one raid may carry the same number
-- (the master looter changed, or another editor recorded one). A correction changes exactly the one meant.
local CREST = "|cffa335ee|Hitem:20513:0:0:0:0:0:0:0:80|h[Abyssal Crest]|h|r"
local TOME = "|cffa335ee|Hitem:21281:0:0:0:0:0:0:0:60|h[Grimoire of Shadow Bolt]|h|r"

before_load(function()
    forge.item(20513, { name = "Abyssal Crest", link = CREST, quality = 4 })
    forge.item(21281, { name = "Grimoire of Shadow Bolt", link = TOME, quality = 4 })
end)

local function db() return forge.saved("RaidLedgerDB") end

local function receive(message, sender)
    forge.fire("CHAT_MSG_ADDON", "FLLedger", message, "RAID", sender)
end

-- by: the award `name` recorded under this number.
local function by(name, id)
    for _, record in ipairs(db().history) do
        if record.id == (id or 1) and forge.english(record.origin or "Tester") == name then return record end
    end
end

local function award(origin, itemID, recipient, id)
    receive("A;Anna-1281052000;" .. origin .. ";" .. (id or 1) .. ";1;1281052900;" .. itemID .. ";;" .. recipient
        .. ";given;1;ms;50;1;100;" .. recipient .. ";1;;12:01", origin)
end

test("FR-RL-081 the master looter changes: both recorded an award #1", function()
    forge.frame("RaidLedgerFrame"):Show()
    forge.raid({ { name = "Tester", rank = 2 }, "Anna", "Ben", "Cara", "Dora", "Emil" })
    forge.stub("GetLootMethod", function() return "master", nil, 2 end)
    forge.fire("PARTY_LOOT_METHOD_CHANGED")
    award("Anna", 20513, "Cara")
    forge.stub("GetLootMethod", function() return "master", nil, 3 end)
    forge.fire("PARTY_LOOT_METHOD_CHANGED")
    award("Ben", 21281, "Dora")
    award("Ben", 21281, "Dora", 2)
    expect(#db().history).toBe(3)
    expect(by("Anna").recipient).toBe("Cara")
    expect(by("Ben").recipient).toBe("Dora")
end)

test("FR-RL-081 a command with a number used twice changes nothing and lists both", function()
    for _, command in ipairs({ "set 1 Emil", "del 1", "spec 1 os" }) do
        forge.slash("/ledger " .. command)
        for _, name in ipairs({ "Anna", "Ben" }) do
            expect(by(name).state).toBe("given")
            expect(by(name).spec).toBe("ms")
            expect(by(name).rev or 1).toBe(1)
        end
    end
    local said = forge.english(forge.chat())
    expect(said).toContain("award #1 exists 2 times. Write which one you mean:")
    expect(said).toContain("1@Anna")
    expect(said).toContain("1@Ben")
end)

test("FR-RL-081 number@recorder names exactly one award", function()
    forge.slash("/ledger set 1@anna Emil")
    expect(by("Anna").recipient).toBe("Emil")
    expect(by("Ben").recipient).toBe("Dora")
    forge.slash("/ledger spec 1@Anna os")
    expect(by("Anna").spec).toBe("os")
    expect(by("Ben").spec).toBe("ms")
    forge.slash("/ledger del #1@Anna")
    expect(by("Anna").state).toBe("deleted")
    expect(by("Ben").state).toBe("given")
    forge.slash("/ledger set 1@Nobody Emil")
    expect(forge.english(forge.lastChat())).toContain("no award #1@Nobody.")
    expect(by("Ben").recipient).toBe("Dora")
end)

test("FR-RL-081 a number used once needs no recorder", function()
    forge.slash("/ledger set 2 Cara")
    expect(by("Ben", 2).recipient).toBe("Cara")
end)

test("FR-RL-081 the window changes the award that was clicked, for both awards with the number", function()
    forge.click("RaidLedgerTabButtonAwards")
    for _, case in ipairs({ { "Anna", "Crest", "Cara" }, { "Ben", "Grimoire", "Emil" } }) do
        local line
        for i = 1, 6 do
            local text = forge.text("RaidLedgerAwardLine" .. i) or ""
            if string.find(text, "#1 ", 1, true) and string.find(text, case[2], 1, true) then line = i end
        end
        expect(line).toBeTruthy()
        forge.click("RaidLedgerAwardLine" .. line)
        expect(forge.frame("RaidLedgerChangeRecipient"):IsShown()).toBe(true)
        forge.type("RaidLedgerAwardRecipient", case[3])
        forge.click("RaidLedgerChangeRecipient")
        expect(by(case[1]).recipient).toBe(case[3])
    end
    expect(by("Anna").recipient).toBe("Cara")
    forge.click("RaidLedgerRemove")      -- Ben's is still selected
    local popups = forge.popups()
    StaticPopupDialogs["RAIDLEDGER_REMOVE_AWARD"].OnAccept(nil, popups[#popups].data)
    expect(by("Ben").state).toBe("deleted")
    expect(by("Anna").state).toBe("manual")
end)
