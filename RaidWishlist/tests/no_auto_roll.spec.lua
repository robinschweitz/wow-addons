-- FR-RW-014 (Gondi's note and Robin's decision, 2026-12-17): RaidWishlist rolls only on the
-- player's click. The general auto-roll is switched off, and a roll chosen in advance in OPEN
-- (FR-RW-012) opens the prompt with its range instead of rolling. `ns.autoRollAllowed` brings
-- both back once Rising Gods confirms they are allowed.
local CREST = "|cffa335ee|Hitem:20513:0:0:0:0:0:0:0:80|h[Abyssal Crest]|h|r"
local TOME = "|cffa335ee|Hitem:21281:0:0:0:0:0:0:0:60|h[Grimoire of Shadow Bolt]|h|r"
local SESSION = "Lead-1792131000"

before_load(function()
    forge.item(20513, { name = "Abyssal Crest", link = CREST, quality = 4 })
    forge.item(21281, { name = "Grimoire of Shadow Bolt", link = TOME, quality = 4 })
    -- An earlier version saved auto-roll as on.
    forge.setSaved("RaidWishlistDB", { chars = { Tester = { auto = true, reminderOn = true, items = {
        { itemID = 20513, spec = "ms", priority = 1, note = "" },
        { itemID = 21281, spec = "os", priority = 2, note = "" },
    } } } })
end)

local rolls = {}
local keys = 0

local function receive(message, sender)
    forge.fire("CHAT_MSG_ADDON", "FLLedger", message, "RAID", sender or "Lead")
end

local function rollStart(itemID)
    keys = keys + 1
    receive(table.concat({ "S", SESSION, "Lead", "Lead-" .. keys, itemID, 30, 1, "", "" }, ";"))
    forge.advance(3, 0.25)                                    -- longer than the old 1 s auto-roll delay
end

test("FR-RW-014 AC-01 a roll start opens the prompt and nothing is rolled before the click", function()
    forge.stub("RandomRoll", function(low, high) table.insert(rolls, { low, high }) end)
    forge.stub("GetLootMethod", function() return "master", nil, 1 end)   -- Lead is the master looter
    forge.raid({ "Lead", "Bob", "Tester" })
    rollStart(20513)
    expect(rolls).toEqual({})
    expect("RaidWishlistPrompt").toBeShown()
    expect(forge.english(forge.text("RaidWishlistRoll"))).toBe("ROLL MS 1-100")
    forge.click("RaidWishlistRoll")
    expect(rolls).toEqual({ { 1, 100 } })
end)

test("FR-RW-014 AC-01 a chat reminder opens the prompt and nothing is rolled before the click", function()
    forge.chatEvent("CHAT_MSG_RAID", "roll " .. TOME, "Lead")
    forge.advance(3, 0.25)
    expect(rolls).toEqual({ { 1, 100 } })                     -- only the click of the test before
    expect("RaidWishlistPrompt").toBeShown()
    forge.click("RaidWishlistSkip")
end)

test("FR-RW-014 AC-02 a roll chosen in advance opens the prompt with that range; the click rolls it", function()
    forge.frame("RaidWishlistFrame"):Show()                  -- the roll before already opened it
    forge.click("RaidWishlistTabopen")
    receive("O;" .. SESSION .. ";Lead;20513:o:c:;n")         -- normal mode: main and off spec
    forge.click("RaidWishlistOpen1")
    forge.click("RaidWishlistPreselectOS")
    expect(forge.english(forge.text("RaidWishlistOpen1Auto"))).toBe("PICK OS")
    rollStart(20513)
    expect(rolls).toEqual({ { 1, 100 } })
    expect("RaidWishlistPrompt").toBeShown()
    expect(forge.english(forge.text("RaidWishlistRoll"))).toBe("ROLL OS 1-99")
    forge.click("RaidWishlistRoll")
    expect(rolls).toEqual({ { 1, 100 }, { 1, 99 } })
end)

test("FR-RW-014 AC-03 there is no AUTO-ROLL button, /wish auto on does not switch it on, help does not offer it", function()
    expect("RaidWishlistAuto").toBeHidden()
    forge.slash("/wish auto on")
    expect(forge.english(forge.lastChat())).toContain("auto-roll is switched off: rolls need a click.")
    rollStart(20513)
    expect(#rolls).toBe(2)
    forge.click("RaidWishlistSkip")
    forge.slash("/wish help")
    for _, line in ipairs(forge.chat()) do expect(string.find(line, "/wish auto", 1, true)).toBeNil() end
end)

test("FR-RW-014 AC-04 the button row closes the gap of the AUTO-ROLL button and the window fits", function()
    local color, import = forge.frame("RaidWishlistColor"), forge.frame("RaidWishlistImportOpen")
    expect(math.floor(color:GetRight() + 0.5)).toBe(math.floor(import:GetLeft() + 0.5) - 6)
    forge.sketch("no-auto-roll", forge.frame("RaidWishlistFrame"))
    expect(forge.layoutIssues("RaidWishlistFrame")).toEqual({})
end)
