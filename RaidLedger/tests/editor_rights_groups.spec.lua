-- FR-RL-055 (wow-addons#44, decided 2026-12-11): outside a group a ledger is its own player's; in a
-- party (not a raid) nobody is added automatically and only listed players change the ledger.
local CREST = "|cffa335ee|Hitem:20513:0:0:0:0:0:0:0:80|h[Abyssal Crest]|h|r"

before_load(function()
    forge.item(20513, { name = "Abyssal Crest", link = CREST, quality = 4 })
end)

local function db() return forge.saved("RaidLedgerDB") end

local function raidSaid(text)
    for _, m in ipairs(forge.sent()) do
        if string.find(forge.english(m.message), text, 1, true) then return true end
    end
    return false
end

test("FR-RL-055 solo the ledger is its own: rolls start without any editor", function()
    forge.slash("/ledger newraid confirm")
    forge.openLoot({ { id = 20513 } })
    forge.slash("/ledger start")
    expect(forge.findText(forge.L("Only the editors"), true)).toBeNil()
    forge.slash("/ledger clear")
    forge.closeLoot()
    expect(#(db().editors or {})).toBe(0)
end)

test("FR-RL-055 a party leader is not added, and with an empty list nobody in a party edits", function()
    forge.leader(true)
    forge.party({ "Pat", "Quinn" })
    forge.advance(1, 0.25)
    expect(#(db().editors or {})).toBe(0)
    forge.slash("/ledger allow Pat")
    expect(#(db().editors or {})).toBe(0)
    expect(forge.english(forge.lastChat())).toContain("Only the editors")
    local before = #db().history
    forge.fire("CHAT_MSG_ADDON", "FLLedger",
        "A;Pat-1281052000;Pat;1;1;1281052900;20513;;Quinn;given;1;ms;50;1;100;Quinn;1;;12:01", "PARTY", "Pat")
    expect(#db().history).toBe(before)
end)

test("FR-RL-055 in a party a listed player edits", function()
    forge.party({})
    forge.slash("/ledger allow Pat")           -- solo again: the ledger is its own, and adds you too
    expect(forge.english(db().editors)).toEqual({ "Pat", "Tester" })
    forge.party({ "Pat", "Quinn" })
    forge.openLoot({ { id = 20513 } })
    forge.slash("/ledger start")
    expect(raidSaid("[Loot] " .. CREST .. " - /rnd now!")).toBe(true)
    forge.slash("/ledger clear")
    forge.closeLoot()
end)
