-- FR-RW-016 (wow-addons#59): the BIS tab recommends items for the player's spec. The
-- emulator has no talents or equipment, so they are stubbed here.
local points, group, bags, gear = { { 0, 0, 0 }, { 0, 0, 0 } }, 1, {}, {}
local slots
before_load(function()
    forge.unit("player", { name = "Tester", class = "Death Knight", classToken = "DEATHKNIGHT" })
    forge.stub("GetNumTalentTabs", function() return 3 end)
    forge.stub("GetActiveTalentGroup", function() return group end)
    forge.stub("GetTalentTabInfo", function(tree, _, _, set) return "", "", points[set or 1][tree] end)
    forge.stub("GetItemCount", function(id, bank) return bank and bags[id] or 0 end)
    forge.stub("GetInventoryItemLink", function(_, slot)
        return gear[slot] and "|cffa335ee|Hitem:" .. gear[slot] .. ":0:0:0:0:0:0:0:80|h[Worn]|h|r" or nil
    end)
end)

local function text(name) return forge.english(forge.text(name) or "") end
local function row(i, part) return text("RaidWishlistBis" .. i .. (part or "")) end
local function listOf(key, part)
    for _, spec in ipairs(forge.ns().bisLists.DEATHKNIGHT) do
        if spec[1] == key then return spec[part] end
    end
end
-- firstItems: the shown rows' items must be the list's, in its order.
local function expectList(key, part)
    local ids = {}
    for _, items in ipairs(listOf(key, part)) do for _, id in ipairs(items) do ids[#ids + 1] = id end end
    for i = 1, 17 do expect(forge.frame("RaidWishlistBis" .. i).itemID).toBe(ids[i]) end
end
local function char() return forge.saved("RaidWishlistDB").chars.Tester end
local function talents(fn) fn(); forge.fire("PLAYER_TALENT_UPDATE"); forge.advance(0.1, 0.05) end

test("FR-RW-016 AC-04 without talent points the tab asks for a spec and shows no list", function()
    forge.slash("/wish")
    forge.click("RaidWishlistTabbis")
    expect("RaidWishlistBisPane").toBeShown()
    expect("RaidWishlistBis1").toBeHidden()
    expect(text("RaidWishlistBisSpec")).toBe("CHOOSE SPEC")
    expect(forge.findText(forge.L("No talent points found.\nChoose your spec with the button above."))).toBeTruthy()
    forge.click("RaidWishlistBisSpec")
    expect(text("RaidWishlistBisSpec")).toBe("Blood")
    expectList("Blood", "pre25")
    for _ = 1, 3 do forge.click("RaidWishlistBisSpec") end      -- Frost, Unholy, detected again
    expect(text("RaidWishlistBisSpec")).toBe("CHOOSE SPEC")
    expect("RaidWishlistBis1").toBeHidden()
end)

test("FR-RW-016 AC-01 the tab shows the spec of the active talent set, PRE-BIS first", function()
    talents(function() points[1] = { 10, 51, 10 }; points[2] = { 5, 5, 61 } end)
    expect(forge.text("RaidWishlistBisSpec")).toBe(string.format(forge.L("%s (detected)"), forge.L("Frost")))
    expect(text("RaidWishlistBisPart")).toBe("PRE-BIS")
    expectList("Frost", "pre25")
    expect(row(1, "Slot")).toBe("HEAD")
    expect(row(2, "Slot")).toBe("")                 -- the second choice for the head
    expect(row(1, "Source")).toBe("ICC 25")
end)

test("FR-RW-016 AC-03 the tab follows a talent switch", function()
    group = 2
    forge.fire("ACTIVE_TALENT_GROUP_CHANGED", 2, 1)
    forge.advance(0.1, 0.05)
    expectList("Unholy", "pre25")
    group = 1
    forge.fire("ACTIVE_TALENT_GROUP_CHANGED", 1, 2)
    forge.advance(0.1, 0.05)
    expectList("Frost", "pre25")
end)

test("FR-RW-016 AC-02 AC-03 a chosen spec, part and size stay, also after a talent switch and /reload", function()
    forge.click("RaidWishlistBisSpec")
    forge.click("RaidWishlistBisPart")
    forge.click("RaidWishlistBisSize")
    expectList("Blood", "bis10")
    expect(row(1, "Source")).toBe("ICC 10 HC")
    group = 2
    forge.fire("ACTIVE_TALENT_GROUP_CHANGED", 2, 1)
    forge.advance(0.1, 0.05)
    expectList("Blood", "bis10")
    forge.reload()
    forge.slash("/wish")
    expect("RaidWishlistBisPane").toBeShown()
    expect(text("RaidWishlistBisSpec")).toBe("Blood")
    expectList("Blood", "bis10")
    forge.click("RaidWishlistBisSize")
    for _ = 1, 3 do forge.click("RaidWishlistBisSpec") end
    expectList("Unholy", "bis25")                   -- detected again
    group = 1
end)

test("FR-RW-016 a Ruby Sanctum item says so", function()
    talents(function() end)
    local found
    for _ = 1, 20 do
        for i = 1, 17 do
            local frame = forge.frame("RaidWishlistBis" .. i)
            if frame:IsShown() and row(i, "Source") == "RS 25 HC" then found = frame.itemID end
        end
        forge.wheel("RaidWishlistBisPane", -1)
    end
    expect(found).toBeTruthy()
    forge.wheel("RaidWishlistBisPane", 1)
    for _ = 1, 20 do forge.wheel("RaidWishlistBisPane", 1) end
    forge.click("RaidWishlistBisPart")
end)

test("FR-RW-016 AC-05 worn and owned items say so, and stop when they are gone", function()
    local first, second = forge.frame("RaidWishlistBis1").itemID, forge.frame("RaidWishlistBis2").itemID
    expect(row(1, "Status")).toBe("")
    gear[1], bags[second] = first, 1
    forge.fire("PLAYER_EQUIPMENT_CHANGED", 1, true)
    forge.fire("BAG_UPDATE", 0)
    forge.advance(0.1, 0.05)
    expect(row(1, "Status")).toBe("WORN")
    expect(row(2, "Status")).toBe("OWNED")
    expect("RaidWishlistBis1Add").toBeHidden()
    gear[1], bags[second] = nil, nil
    forge.fire("BAG_UPDATE", 0)
    forge.advance(0.1, 0.05)
    expect(row(1, "Status")).toBe("")
    expect(row(2, "Status")).toBe("")
    expect("RaidWishlistBis1Add").toBeShown()
end)

test("FR-RW-016 AC-08 an item the client has not seen shows its name in the client's language", function()
    local id = forge.frame("RaidWishlistBis2").itemID
    for _, entry in ipairs(forge.ns().catalogue) do
        if entry[1] == id then
            expect(forge.text("RaidWishlistBis2")).toBe("|cffa335ee["
                .. (GetLocale() == "deDE" and entry[4] or entry[3]) .. "]|r")
        end
    end
end)

local function rollStart(itemID, key)
    forge.fire("CHAT_MSG_ADDON", "FLLedger",
        table.concat({ "S", "Lead-" .. (time() - 600), "Lead", key, itemID, 30, 1, "" }, ";"), "RAID", "Lead")
    forge.advance(0.5, 0.1)
end
local function chatRoll(itemID)
    forge.fire("CHAT_MSG_RAID_WARNING", "roll |cffa335ee|Hitem:" .. itemID .. ":0:0:0:0:0:0:0:80|h[X]|h|r", "Lead")
    forge.advance(0.5, 0.1)
end

test("FR-RW-016 AC-07 an item that is only recommended opens no prompt", function()
    forge.raid({ "Lead", "Tester" })
    char().reminderOn, char().reminderAll = true, true
    local id = forge.frame("RaidWishlistBis2").itemID
    rollStart(id, "Lead-1-1")
    expect("RaidWishlistPrompt").toBeHidden()
    chatRoll(id)
    expect("RaidWishlistPrompt").toBeHidden()
end)

test("FR-RW-016 AC-06 ADD puts it on the wishlist as main spec", function()
    local id = forge.frame("RaidWishlistBis2").itemID
    expect(#char().items).toBe(0)
    forge.click("RaidWishlistBis2Add")
    expect(#char().items).toBe(1)
    expect(char().items[1].itemID).toBe(id)
    expect(char().items[1].spec).toBe("ms")
    expect(char().items[1].enhanced).toBeNil()
    expect(char().items[1].priority).toBe(1)
    expect(row(2, "Status")).toBe("ON LIST")
    expect("RaidWishlistBis2Add").toBeHidden()
    expect("RaidWishlistBisPane").toBeShown()       -- the player stays on the tab
end)

test("FR-RW-016 AC-07 once added, a roll start and a roll in chat open the prompt", function()
    local id = forge.frame("RaidWishlistBis2").itemID
    rollStart(id, "Lead-2-1")
    expect("RaidWishlistPrompt").toBeShown()
    forge.click("RaidWishlistSkip")
    expect("RaidWishlistPrompt").toBeHidden()
    chatRoll(id)
    expect("RaidWishlistPrompt").toBeShown()
end)
