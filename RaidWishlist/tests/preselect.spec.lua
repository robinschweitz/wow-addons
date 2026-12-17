-- FR-RW-012: a roll chosen in advance for an item in OPEN is rolled when the
-- master looter's ledger starts its roll (robinschweitz/wow-addons#18).
local CREST = "|cffa335ee|Hitem:20513:0:0:0:0:0:0:0:80|h[Abyssal Crest]|h|r"
local TOME = "|cffa335ee|Hitem:21281:0:0:0:0:0:0:0:60|h[Grimoire of Shadow Bolt]|h|r"
local SESSION = "Lead-1792131000"

before_load(function()
    forge.item(20513, { name = "Abyssal Crest", link = CREST, quality = 4 })
    forge.item(21281, { name = "Grimoire of Shadow Bolt", link = TOME, quality = 4 })
    forge.setSaved("RaidWishlistDB", { chars = { Tester = { items = {
        { itemID = 21281, spec = "os", priority = 1, note = "" },
    }, balance = 70 } } })
end)

local rolls = {}
local keys = 0

local function receive(message, sender)
    forge.fire("CHAT_MSG_ADDON", "FLLedger", message, "RAID", sender or "Lead")
end

local function openItems(list, mode, session)
    receive("O;" .. (session or SESSION) .. ";Lead;" .. list .. (mode and (";" .. mode) or ""))
end

-- rollStart starts a new roll (a new key) on `itemID`; returns what was rolled.
local function rollStart(itemID, mode, round, tied, session)
    keys = keys + 1
    local before = #rolls
    receive(table.concat({ "S", session or SESSION, "Lead", "Lead-" .. keys, itemID, 30, round or 1, tied or "",
        mode or "" }, ";"))
    forge.advance(2, 0.25)
    local made = {}
    for i = before + 1, #rolls do made[#made + 1] = rolls[i] end
    return made
end

local function auto(i) return forge.english(forge.text("RaidWishlistOpen" .. (i or 1) .. "Auto") or "") end

local function choose(button, i)
    forge.click("RaidWishlistOpen" .. (i or 1))
    forge.click("RaidWishlistPreselect" .. button)
end

local function focusAward(id)
    receive(table.concat({ "A", SESSION, "Lead", id, 1, 1792131000 + id, 20513, "", "Tester", "given", 1,
        "fr", 150, 101, 200, "Tester", 1, "", "21:0" .. id }, ";"))
end

test("FR-RW-012 a main-spec choice rolls 1-100 when the roll starts, with auto-roll off", function()
    forge.ns().autoRollAllowed = true   -- these specs keep auto-roll working for when it comes back (FR-RW-014 AC-05)
    forge.stub("RandomRoll", function(low, high) table.insert(rolls, { low, high }) end)
    forge.raid({ "Lead", "Bob", "Tester" })
    forge.slash("/wish")
    forge.click("RaidWishlistTabopen")
    openItems("20513:o:c:,21281:o:c:")              -- an older ledger: no mode means enhanced
    expect(auto()).toBe("")
    forge.click("RaidWishlistOpen1")
    expect("RaidWishlistPreselect").toBeShown()
    expect("RaidWishlistPreselectMS").toBeShown()
    expect("RaidWishlistPreselectOS").toBeShown()
    expect("RaidWishlistPreselectEnhanced").toBeShown()
    expect("RaidWishlistPreselectFocus").toBeHidden()
    expect(forge.layoutIssues("RaidWishlistFrame")).toEqual({})
    expect(forge.layoutIssues("RaidWishlistPreselect")).toEqual({})
    forge.click("RaidWishlistPreselectMS")
    expect("RaidWishlistPreselect").toBeHidden()
    expect(auto()).toBe("AUTO MS")
    expect(rollStart(20513)).toEqual({ { 1, 100 } })
end)

test("FR-RW-012 the choice goes before the wishlist entry and holds for the next copy", function()
    choose("MS", 2)                                 -- the tome is wished off spec
    expect(auto(2)).toBe("AUTO MS")
    expect(rollStart(21281)).toEqual({ { 1, 100 } })
    expect(rollStart(21281)).toEqual({ { 1, 100 } })  -- a second copy, same raid
end)

test("FR-RW-012 enhanced asks for the points, prefilled with the balance at most 50", function()
    forge.click("RaidWishlistOpen1")
    forge.click("RaidWishlistPreselectEnhanced")
    expect("RaidWishlistPreselectPoints").toBeShown()
    expect(forge.text("RaidWishlistPreselectPoints")).toBe("50")
    forge.type("RaidWishlistPreselectPoints", "20")
    forge.click("RaidWishlistPreselectSet")
    expect(auto()).toBe("AUTO MS 21-120")
    expect(rollStart(20513, "e")).toEqual({ { 21, 120 } })
end)

test("FR-RW-012 points outside 1-50 are refused", function()
    forge.click("RaidWishlistOpen1")
    forge.click("RaidWishlistPreselectEnhanced")
    forge.type("RaidWishlistPreselectPoints", "60")
    forge.click("RaidWishlistPreselectSet")
    expect(auto()).toBe("AUTO MS 21-120")            -- unchanged
    expect("RaidWishlistPreselect").toBeShown()
    forge.click("RaidWishlistPreselectNone")
    expect(auto()).toBe("")
    expect(rollStart(20513, "e")).toEqual({})
end)

test("FR-RW-012 normal mode offers neither enhanced nor focus and does not roll an enhanced choice", function()
    choose("Enhanced")
    forge.type("RaidWishlistPreselectPoints", "10")
    forge.click("RaidWishlistPreselectSet")
    openItems("20513:o:c:,21281:o:c:", "n")
    forge.click("RaidWishlistOpen1")
    expect("RaidWishlistPreselectEnhanced").toBeHidden()
    expect("RaidWishlistPreselectFocus").toBeHidden()
    forge.click("RaidWishlistOpen1")                -- closes the menu again
    expect("RaidWishlistPreselect").toBeHidden()
    expect(rollStart(20513, "n")).toEqual({})
    expect(forge.findText(forge.L("Your choice for this item does not count in this raid's roll mode."))).toBeTruthy()
end)

test("FR-RW-012 focus mode offers focus until two focus wins", function()
    openItems("20513:o:c:,21281:o:c:", "f")
    choose("Focus")
    expect(auto()).toBe("AUTO FOCUS")
    expect(rollStart(20513, "f")).toEqual({ { 101, 200 } })
    focusAward(1)
    focusAward(2)
    forge.click("RaidWishlistOpen1")
    expect("RaidWishlistPreselectFocus").toBeHidden()
    forge.click("RaidWishlistOpen1")
    expect(rollStart(20513, "f")).toEqual({})
end)

test("FR-RW-012 a tie-break rolls only when the player is tied", function()
    choose("OS", 2)
    expect(rollStart(21281, "f", 2, "Bob,Lead")).toEqual({})
    expect(rollStart(21281, "f", 2, "Bob,Tester")).toEqual({ { 1, 99 } })
end)

test("FR-RW-012 a new raid starts without choices", function()
    openItems("20513:o:c:,21281:o:c:", "e", "Lead-1792139999")
    expect(auto(1)).toBe("")
    expect(auto(2)).toBe("")
end)

test("MSG-RW-1 malformed: a roll start with an unknown roll mode is dropped", function()
    choose("MS")
    expect(rollStart(20513, "x", nil, nil, "Lead-1792139999")).toEqual({})
end)

test("MSG-RW-3 malformed: open items with an unknown roll mode are dropped", function()
    openItems("20514:o:c:", "x", "Lead-1792139999")
    expect(forge.findText(forge.L("OPEN ITEMS (2)"))).toBeTruthy()
end)

test("FR-RW-012 the menu and the list fit in German with many items", function()
    local list = {}
    for i = 1, 20 do list[i] = (i % 2 == 0 and "20513" or "21281") .. ":o:c:" end
    openItems(table.concat(list, ","), "f", "Lead-1792139999")
    choose("Focus", 3)
    forge.click("RaidWishlistOpen1")
    expect(forge.layoutIssues("RaidWishlistFrame")).toEqual({})
    expect(forge.layoutIssues("RaidWishlistPreselect")).toEqual({})
    forge.sketch("preselect", "RaidWishlistPreselect")
    forge.click("RaidWishlistOpen1")
    expect(#forge.errors()).toBe(0)
end)
