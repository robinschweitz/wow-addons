-- Every addon message kind and import format RaidWishlist accepts (RaidWishlist-requirements.md MSG-RW-*,
-- Addon Forge SECURITY.md SC-019, REQUIREMENTS.md FR-14.6) is dropped when it is malformed or comes from
-- a sender it does not trust: nothing saved changes, nothing is sent back, no prompt or popup opens, and no
-- error occurs. The trusted sender is Lead (the raid's master looter, running RaidLedger); the untrusted
-- one is Stranger, outside the group. The wishlist import is the player's own paste: there an export
-- for another character is the untrusted input.
local CREST = "|cffa335ee|Hitem:20513:0:0:0:0:0:0:0:80|h[Abyssal Crest]|h|r"
local SESSION = "Lead-1792131000"

before_load(function()
    forge.item(20513, { name = "Abyssal Crest", link = CREST, quality = 4 })
end)

local function db() return forge.saved("RaidWishlistDB") end

local function dump(value, depth)
    depth = depth or 0
    if type(value) ~= "table" then return type(value) .. ":" .. tostring(value) end
    if depth > 12 then return "<deep>" end
    local keys = {}
    for k in pairs(value) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    local parts = {}
    for _, k in ipairs(keys) do parts[#parts + 1] = tostring(k) .. "=" .. dump(value[k], depth + 1) end
    return "{" .. table.concat(parts, ",") .. "}"
end

local function receive(message, sender, channel)
    forge.fire("CHAT_MSG_ADDON", "FLLedger", message, channel or "RAID", sender)
end

local function shownPopups()
    local shown = 0
    for i = 1, 4 do
        local frame = _G["StaticPopup" .. i]
        if frame and frame:IsShown() then shown = shown + 1 end
    end
    return shown
end

-- The messages change nothing: saved data, messages sent, the roll prompt, popups and errors stay.
local function unchanged(...)
    local messages = { ... }
    local before, sent, errors, popups = dump(db()), #forge.addonMessages(), #forge.errors(), shownPopups()
    for _, each in ipairs(messages) do receive(each[1], each[2], each[3]) end
    forge.advance(6, 0.25)
    expect(dump(db())).toBe(before)
    expect(#forge.addonMessages()).toBe(sent)
    expect(RaidWishlistPrompt:IsShown()).toBeFalsy()
    expect(shownPopups()).toBe(popups)
    expect(#forge.errors()).toBe(errors)
end

test("the group: Lead runs the ledger, Stranger is outside; the Crest is wished", function()
    forge.raid({ "Lead", "Alice" })
    forge.slash("/wish")                      -- the window starts hidden
    forge.click("RaidWishlistImportOpen")
    forge.type("RaidWishlistImportText", "WL2;Tester;1792130000;0\n20513;ms;0;1;")
    forge.click("RaidWishlistImportButton")
    expect(#db().chars.Tester.items).toBe(1)
    forge.click("RaidWishlistImportOpen")
    forge.advance(20, 0.5)                    -- the list is shared once after the import
end)

test("MSG-RW-1 malformed roll starts are dropped", function()
    unchanged({ "S", "Lead" }, { "S;" .. SESSION .. ";Lead;;abc;xyz;1;", "Lead" },
        { "S;" .. SESSION .. ";Lead;Lead-1-1;20513;-5;1;", "Lead" }, { "S;;;;;;;", "Lead" })
end)

test("MSG-RW-1 unauthorized roll starts are dropped", function()
    unchanged({ "S;" .. SESSION .. ";Stranger;Stranger-1-1;20513;30;1;", "Stranger" },
        { "S;" .. SESSION .. ";Lead;Lead-1-2;20513;30;1;", "Lead", "WHISPER" })
end)

test("MSG-RW-2 malformed award lines are dropped", function()
    unchanged({ "A", "Lead" }, { "A;" .. SESSION .. ";Lead;x;1;;;", "Lead" },
        { "A;" .. SESSION .. ";Lead;1;1;notatime;abc;;Tester;given;1;ms;50;1;100;Tester;1;;21:01", "Lead" })
end)

test("MSG-RW-2 unauthorized award lines are dropped", function()
    unchanged({ "A;" .. SESSION .. ";Stranger;1;1;1792131001;20513;;Tester;given;1;ms;50;1;100;Tester;1;;21:01", "Stranger" })
end)

test("MSG-RW-3 malformed open-item lists are dropped", function()
    unchanged({ "O", "Lead" }, { "O;" .. SESSION .. ";Lead;abc:q:z:,,::", "Lead" })
end)

test("MSG-RW-3 unauthorized open-item lists are dropped", function()
    unchanged({ "O;" .. SESSION .. ";Stranger;20513:o:c:", "Stranger" })
end)

test("MSG-RW-4 malformed raid offers are dropped", function()
    unchanged({ "R", "Lead" }, { "R;;", "Lead" }, { "R;" .. string.rep("x", 90) .. ";Lead", "Lead" })
end)

test("MSG-RW-4 unauthorized raid offers are dropped", function()
    unchanged({ "R;Stranger-1792000000;Stranger", "Stranger" })
end)

test("MSG-RW-5 malformed wishlist requests get no answer", function()
    unchanged({ "WQ", "Lead" }, { "WQ;", "Lead" }, { "WQ;Somebody", "Lead" })
end)

test("MSG-RW-5 unauthorized wishlist requests get no answer", function()
    unchanged({ "WQ;Stranger", "Stranger" })
end)

test("MSG-RW-6 malformed hello queries get no answer", function()
    unchanged({ "HQ", "Lead" }, { "HQ;", "Lead" }, { "HQ;Somebody", "Lead" })
end)

test("MSG-RW-6 unauthorized hello queries get no answer", function()
    unchanged({ "HQ;Stranger", "Stranger" })
end)

local function importChanges(text)
    local before = dump(db())
    if not RaidWishlistImportOpen:IsVisible() then forge.slash("/wish") end
    if not RaidWishlistImportPanel:IsShown() then forge.click("RaidWishlistImportOpen") end
    forge.type("RaidWishlistImportText", text)
    forge.click("RaidWishlistImportButton")
    local changed = dump(db()) ~= before
    if RaidWishlistImportPanel:IsShown() then forge.click("RaidWishlistImportOpen") end
    return changed
end

test("MSG-RW-7 malformed wishlist imports change nothing", function()
    expect(importChanges("RS2;LOOT;1;x;1;1")).toBeFalsy()
    -- A broken header (another item than the list holds, so an accepted import would show).
    expect(importChanges("WL2;Tester;notanumber;0\n21281;os;0;1;")).toBeFalsy()
    expect(importChanges("WL2;Tester;1792130000;many\n21281;os;0;1;")).toBeFalsy()
    expect(importChanges("WL2;;1792130000;0\n21281;os;0;1;")).toBeFalsy()
    -- Broken item lines are skipped (FR-RW-001); a note never keeps an escape code.
    importChanges("WL2;Tester;1792130000;0\nabc;zz;q;w;\n20513;ms;0;1;|cffff0000x")
    expect(string.find(db().chars.Tester.items[1].note or "", "|", 1, true)).toBeFalsy()
    expect(#forge.errors()).toBe(0)
end)

test("MSG-RW-7 unauthorized wishlist import (another character's) changes nothing", function()
    expect(importChanges("WL2;Alice;1792130000;0\n20513;ms;0;1;")).toBeFalsy()
end)

test("MSG-RW-8 the group: Lead leads the raid", function()
    forge.raid({ { name = "Lead", rank = 2 }, "Alice" })     -- Lead leads the raid (FR-RW-013)
    forge.advance(10, 0.25)
end)

test("MSG-RW-8 malformed new-raid messages are dropped", function()
    local now = time()
    unchanged({ "N", "Lead" }, { "N;", "Lead" }, { "N;Lead", "Lead" }, { "N;Alice-" .. now, "Lead" },
        { "N;Lead-" .. (now + 3600), "Lead" }, { "N;Lead-abc", "Lead" }, { "N;Lead-" .. now .. ";x", "Lead" },
        { "N;Lead-" .. (now - 7200), "Lead" })
end)

test("MSG-RW-8 unauthorized new-raid messages are dropped", function()
    local now = time()
    unchanged({ "N;Stranger-" .. now, "Stranger" }, { "N;Alice-" .. now, "Alice" })
end)
