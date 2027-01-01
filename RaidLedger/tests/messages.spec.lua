-- Every addon message kind and import format RaidLedger accepts (RaidLedger-requirements.md MSG-RL-*,
-- Addon Forge SECURITY.md SC-019, REQUIREMENTS.md FR-14.6) is dropped when it is malformed or comes from
-- a sender the ledger does not trust: nothing saved changes, nothing is sent back, and no error occurs.
-- The trusted sender is Alice (a group member on the editors list); the untrusted ones are Stranger
-- (outside the group) and, for what only editors may change, Bob (in the group, not an editor).
local CREST = "|cffa335ee|Hitem:20513:0:0:0:0:0:0:0:80|h[Abyssal Crest]|h|r"

before_load(function()
    forge.setSaved("RaidLedgerDB", { editors = { "Tester" }, editorsRaid = true })   -- this ledger's player is an editor (FR-RL-055)
    forge.item(20513, { name = "Abyssal Crest", link = CREST, quality = 4 })
end)

local function db() return forge.saved("RaidLedgerDB") end

-- A stable text of a value: tables with sorted keys, so two dumps compare equal only when nothing changed.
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

-- The messages change nothing: saved data, messages sent and errors stay as they were.
local function unchanged(...)
    local messages = { ... }
    forge.advance(7, 0.25)   -- a hello about an earlier test's raid change goes out first (FR-RL-085)
    local before, sent, errors = dump(db()), #forge.addonMessages(), #forge.errors()
    for _, each in ipairs(messages) do receive(each[1], each[2], each[3]) end
    forge.advance(3, 0.25)
    expect(dump(db())).toBe(before)
    expect(#forge.addonMessages()).toBe(sent)
    expect(#forge.errors()).toBe(errors)
end

-- A raid key like the master looter's; an empty ledger follows the first raid it hears of.
local SESSION = "Alice-1281059000"
local function award(n, recipient)
    return "A;" .. SESSION .. ";Alice;" .. n .. ";1;1281052900;20513;;" .. recipient .. ";given;1;ms;50;1;100;" .. recipient .. ";1;;12:01"
end

test("the group: Alice is an editor, Bob is not, Stranger is outside", function()
    forge.raid({ "Alice", "Bob" })
    forge.slash("/ledger newraid confirm")
    forge.slash("/ledger allow Alice")
    forge.advance(20, 0.5)                   -- hellos and the editor list go out first
    receive(award(1, "Bob"), "Alice")
    forge.advance(1, 0.25)
    expect(#db().history).toBe(1)
end)

test("MSG-RL-1 malformed award lines are dropped", function()
    unchanged({ "A;" .. SESSION .. ";Alice;x;1;;;", "Alice" }, { "A", "Alice" }, { "A;" .. SESSION, "Alice" },
        -- fields 6 and 22, the award's and the loot time (FR-RL-087): whole numbers with at most 10 digits
        { award(10, "Bob") .. ";;;soon", "Alice" }, { award(11, "Bob") .. ";;;12345678901", "Alice" },
        { award(12, "Bob") .. ";;;-5", "Alice" }, { award(13, "Bob") .. ";;;1.5", "Alice" },
        { (string.gsub(award(14, "Bob"), ";1281052900;", ";1e300;")), "Alice" },
        { "A;" .. SESSION .. ";Alice;2;1;notatime;abc;;Bob;given;1;ms;50;1;100;Bob;1;;12:01", "Alice" },
        -- field 21, the raid instance's ID (FR-RL-077): digits:digits, each at most 10 digits
        { award(6, "Bob") .. ";;x:1", "Alice" }, { award(7, "Bob") .. ";;12345678901:1", "Alice" },
        { award(8, "Bob") .. ";;1:2:3", "Alice" }, { award(9, "Bob") .. ";;" .. string.rep("9", 300), "Alice" })
end)

test("MSG-RL-1 unauthorized award lines are dropped", function()
    unchanged({ award(3, "Bob"), "Stranger" }, { award(4, "Bob"), "Bob" }, { award(5, "Bob"), "Alice", "WHISPER" })
end)

test("MSG-RL-2 malformed roll-log lines are dropped", function()
    unchanged({ "L;" .. SESSION .. ";Alice;1;x;y;garbage", "Alice" }, { "L", "Alice" }, { "L;;;;;;", "Alice" })
end)

test("MSG-RL-2 unauthorized roll-log lines are dropped", function()
    unchanged({ "L;" .. SESSION .. ";Alice;1;1;1;Bob:50:ms:1:100", "Stranger" },
        { "L;" .. SESSION .. ";Alice;1;1;1;Bob:50:ms:1:100", "Bob" })
end)

test("MSG-RL-3 malformed sync requests get no answer", function()
    unchanged({ "Q", "Alice" }, { "Q;" .. SESSION, "Alice" }, { "Q;" .. SESSION .. ";Bob", "Alice" })
end)

test("MSG-RL-3 unauthorized sync requests get no answer", function()
    unchanged({ "Q;" .. SESSION .. ";Stranger", "Stranger" })
end)

test("MSG-RL-4 malformed wishlists are dropped", function()
    unchanged({ "W;notatime;x;y;zzz", "Alice" }, { "W", "Alice" }, { "W;1792130000;1;1;abc:q:z:1", "Alice" })
end)

test("MSG-RL-4 unauthorized wishlists are dropped", function()
    unchanged({ "W;1792130000;1;1;20513:m:0:1", "Stranger" })
end)

test("MSG-RL-5 malformed tally corrections are dropped", function()
    unchanged({ "T;" .. SESSION .. ";Bob;x;y;z;w;1", "Alice" }, { "T", "Alice" }, { "T;" .. SESSION, "Alice" })
end)

test("MSG-RL-5 unauthorized tally corrections are dropped", function()
    unchanged({ "T;" .. SESSION .. ";Bob;3;0;0;0;1281053000", "Stranger" },
        { "T;" .. SESSION .. ";Bob;3;0;0;0;1281053000", "Bob" })
end)

test("MSG-RL-6 malformed disenchanter lines are dropped", function()
    unchanged({ "D", "Alice" }, { "D;" .. SESSION, "Alice" }, { "D;" .. SESSION .. ";", "Alice" })
end)

test("MSG-RL-6 unauthorized disenchanter lines are dropped", function()
    unchanged({ "D;" .. SESSION .. ";Bob", "Stranger" }, { "D;" .. SESSION .. ";Bob", "Bob" })
end)

test("MSG-RL-7 malformed trade lines are dropped", function()
    unchanged({ "X;" .. SESSION .. ";Bob;abc;xyz", "Alice" }, { "X", "Alice" }, { "X;" .. SESSION .. ";;;", "Alice" })
end)

test("MSG-RL-7 unauthorized trade lines are dropped", function()
    unchanged({ "X;" .. SESSION .. ";Bob;20513;1281053000", "Stranger" })
end)

test("MSG-RL-8 malformed hello queries get no answer", function()
    unchanged({ "HQ", "Alice" }, { "HQ;", "Alice" })
end)

test("MSG-RL-8 unauthorized hello queries get no answer", function()
    unchanged({ "HQ;Stranger", "Stranger" })
end)

-- What a hello carries shows in SETTINGS (who runs which version): an unchecked one would show there.
local function settingsShow(text)
    forge.frame("RaidLedgerFrame"):Show()   -- the window starts closed (FR-RL-067)
    forge.click("RaidLedgerSettingsButton")
    local found = forge.findText(text, true)
    forge.click("RaidLedgerTabButtonLoot")
    return found
end

test("MSG-RL-9 malformed ledger hellos are dropped", function()
    unchanged({ "H", "Alice" }, { "H;;", "Alice" }, { "H;" .. string.rep("9", 80) .. ";x", "Alice" },
        { "H;2.|cffff0000XQZ|r;1", "Alice" })
    expect(settingsShow(string.rep("9", 80))).toBeFalsy()
    expect(settingsShow("XQZ")).toBeFalsy()
end)

test("MSG-RL-9 unauthorized ledger hellos are dropped", function()
    unchanged({ "H;9.9.9;1", "Stranger" })
end)

test("MSG-RL-10 malformed wishlist hellos are dropped", function()
    unchanged({ "HW", "Alice" }, { "HW;", "Alice" }, { "HW;" .. string.rep("1", 80), "Alice" })
    expect(settingsShow(string.rep("1", 80))).toBeFalsy()
end)

test("MSG-RL-10 unauthorized wishlist hellos are dropped", function()
    unchanged({ "HW;9.9.9", "Stranger" })
end)

test("MSG-RL-11 malformed editor lists are dropped", function()
    unchanged({ "E", "Alice" }, { "E;notanumber;Alice", "Alice" }, { "E;1;" .. string.rep(",", 40), "Alice" })
    -- Names are checked: letters only, at most 24 bytes, at most 40 of them (Robin's review of wow-addons#51).
    local at = "E;" .. (time() + 60) .. ";"
    local many = {}
    for i = 1, 41 do many[i] = "Name" .. string.char(97 + i % 26) .. string.char(97 + math.floor(i / 26)) end
    unchanged({ at .. "Alice,|cffff0000Bob|r", "Alice" }, { at .. "Alice,|TInterface\\Icons\\x:99|t", "Alice" },
        { at .. string.rep("a", 25), "Alice" }, { at .. "Alice,two words", "Alice" }, { at .. "Alice,B0b", "Alice" },
        { at .. "Alice,,Bob", "Alice" }, { at .. "Alice,", "Alice" }, { at .. "Alice,Bob\nCara", "Alice" },
        { at .. table.concat(many, ","), "Alice" }, { "E;nan;Alice", "Alice" }, { "E;1e99;Alice", "Alice" },
        { "E;-5;Alice", "Alice" })
end)

test("MSG-RL-11 malformed: a list from the far future is dropped and cannot freeze the list", function()
    unchanged({ "E;9999999999;Alice", "Alice" }, { "E;" .. (time() + 3600) .. ";Alice", "Alice" })
end)

test("MSG-RL-11 unauthorized editor lists are dropped", function()
    unchanged({ "E;1999999999;Stranger", "Stranger" }, { "E;1999999999;Bob", "Bob" })
end)

test("MSG-RL-13 malformed overviews are dropped", function()
    receive("E;" .. (time() + 100) .. ";Tester,Alice", "Alice")
    forge.advance(3, 0.25)
    unchanged({ "V", "Alice" }, { "V;" .. SESSION .. ";Alice;;", "Alice" }, { "V;" .. SESSION .. ";Alice;;2:1", "Alice" },
        { "V;" .. SESSION .. ";Alice;;2:1:0,x:1:0", "Alice" }, { "V;" .. SESSION .. ";Alice;x;2:1:0", "Alice" },
        { "V;" .. SESSION .. ";|cffff0000A;;2:1:0", "Alice" }, { "V;" .. SESSION .. ";Alice;;2:1:0;more", "Alice" })
end)

test("MSG-RL-13 unauthorized overviews are dropped", function()
    unchanged({ "V;" .. SESSION .. ";Alice;;2:1:0", "Stranger" }, { "V;" .. SESSION .. ";Alice;;2:1:0", "Bob" })
end)

test("MSG-RL-14 malformed requests for awards get no answer", function()
    unchanged({ "M", "Alice" }, { "M;" .. SESSION .. ";Alice;Tester;", "Alice" },
        { "M;" .. SESSION .. ";Alice;Tester;1:2", "Alice" }, { "M;Other-" .. (time() - 600) .. ";Alice;Tester;1", "Alice" },
        { "M;" .. SESSION .. ";Alice;Tester;1;2", "Alice" })
end)

test("MSG-RL-14 unauthorized requests for awards get no answer", function()
    unchanged({ "M;" .. SESSION .. ";Alice;Tester;1", "Stranger" }, { "M;" .. SESSION .. ";Alice;Tester;1", "Bob", "WHISPER" })
end)

test("MSG-RL-13 MSG-RL-14 the same lines work when they are valid", function()
    local sent = #forge.addonMessages()
    receive("V;" .. SESSION .. ";Alice;;2:1:0", "Alice")
    receive("M;" .. SESSION .. ";Alice;Tester;1", "Bob")
    forge.advance(3, 0.25)
    local kinds = {}
    for i = sent + 1, #forge.addonMessages() do
        kinds[string.sub(forge.addonMessages()[i].message, 1, 2)] = true
    end
    expect(kinds["M;"]).toBe(true)
    expect(kinds["A;"]).toBe(true)
end)

test("MSG-RL-15 malformed rule sets are dropped", function()
    local at = "G;" .. (time() + 60) .. ";"
    unchanged({ "G", "Alice" }, { "G;notanumber;100;;Tank;", "Alice" }, { "G;" .. (time() + 3600) .. ";100;;Tank;", "Alice" },
        { "G;9999999999;100;;Tank;", "Alice" }, { "G;-5;100;;Tank;", "Alice" }, { "G;1e9;100;;Tank;", "Alice" },
        { at .. "10;;Tank;", "Alice" }, { at .. "1002;;Tank;", "Alice" }, { at .. "abc;;Tank;", "Alice" },
        { at .. "100;;|cffff0000Tank|r;", "Alice" }, { at .. "100;;Tank,Bob;", "Alice" }, { at .. "100;;" .. string.rep("a", 25) .. ";", "Alice" },
        { at .. "100;B0b;Tank;", "Alice" }, { at .. "100;;Tank;two words", "Alice" }, { at .. "100;;Tank", "Alice" },
        { at .. "100;;Tank;;more", "Alice" })
end)

test("MSG-RL-15 unauthorized rule sets are dropped", function()
    unchanged({ "G;" .. (time() + 60) .. ";100;;Tank;", "Stranger" }, { "G;" .. (time() + 60) .. ";100;;Tank;", "Bob" })
end)

test("MSG-RL-16 malformed new-raid messages are dropped", function()
    local now = time()
    unchanged({ "N", "Alice" }, { "N;", "Alice" }, { "N;Alice", "Alice" }, { "N;Bob-" .. now, "Alice" },
        { "N;Alice-" .. (now + 3600), "Alice" }, { "N;Alice-abc", "Alice" }, { "N;Alice-" .. now .. ";x", "Alice" },
        { "N;Alice-" .. (now - 7200), "Alice" }, { "N;Alice-1e9", "Alice" }, { "N;|cffff0000Alice|r-" .. now, "Alice" },
        { "N;Alice-" .. now .. "-1", "Alice" })
end)

test("MSG-RL-16 unauthorized new-raid messages are dropped", function()
    local now = time()
    unchanged({ "N;Stranger-" .. now, "Stranger" }, { "N;Bob-" .. now, "Bob" })
end)

test("MSG-RL-18 malformed master-looter choices are dropped", function()
    local at = "ML;" .. (time() + 60) .. ";"
    unchanged({ "ML", "Alice" }, { at .. "Stranger", "Alice" }, { at, "Alice" }, { "ML;" .. (time() + 60), "Alice" },
        { at .. "Bob;x", "Alice" }, { at .. "|cffff0000Bob|r", "Alice" }, { at .. "Bob,Alice", "Alice" },
        { "ML;soon;Bob", "Alice" }, { "ML;-5;Bob", "Alice" }, { "ML;1e9;Bob", "Alice" }, { "ML;;Bob", "Alice" },
        { "ML;" .. (time() + 3600) .. ";Bob", "Alice" }, { "ML;12345678901;Bob", "Alice" })
end)

test("MSG-RL-18 unauthorized (FR-RL-086 AC-07) master-looter choices are dropped", function()
    local at = "ML;" .. (time() + 60) .. ";"
    unchanged({ at .. "Bob", "Bob" }, { at .. "Bob", "Stranger" }, { at .. "Bob", "Alice", "WHISPER" })
end)

test("MSG-RL-18 the same choice works when it is valid", function()
    receive("ML;" .. (time() + 60) .. ";Bob", "Alice")
    expect(db().looter.name).toBe("Bob")
end)

-- MSG-RL-19 asks the group leader, this ledger, for another loot method.
local switched
local function asks(...)
    switched = {}
    local set, get = SetLootMethod, GetLootMethod
    forge.stub("SetLootMethod", function(...) table.insert(switched, { ... }) end)
    forge.stub("GetLootMethod", function() return "group" end)
    unchanged(...)
    forge.stub("SetLootMethod", set)
    forge.stub("GetLootMethod", get)
    return switched
end

test("MSG-RL-19 malformed loot method requests are dropped", function()
    forge.raid({ { name = "Tester", rank = 2 }, "Alice", "Bob" })
    forge.leader(true)
    forge.fire("RAID_ROSTER_UPDATE")
    forge.advance(12, 0.25)
    expect(asks({ "LM", "Alice" }, { "LM;", "Alice" }, { "LM;freeforall", "Alice" }, { "LM;roundrobin", "Alice" },
        { "LM;needbeforegreed", "Alice" }, { "LM;MASTER", "Alice" }, { "LM;master;Alice", "Alice" }, { "LM;master;", "Alice" },
        { "LM;|cffff0000master|r", "Alice" })).toEqual({})
end)

test("MSG-RL-19 unauthorized loot method requests are dropped", function()
    expect(asks({ "LM;master", "Bob" }, { "LM;master", "Stranger" }, { "LM;master", "Alice", "WHISPER" })).toEqual({})
end)
