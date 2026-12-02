-- FR-RL-060 (user feedback 2026-12-02): "damit es auch einfach ist das addon zu
-- erweitern". Parts of RaidLedger register through RaidLedger:RegisterModule;
-- a clash is an error that names the part, never a silent overwrite.
local function receive(message, sender)
    forge.fire("CHAT_MSG_ADDON", "FLLedger", message, "RAID", sender)
end

test("FR-RL-060 the built-in parts are registered modules", function()
    local names = table.concat(RaidLedger:Modules(), ",")
    for _, name in ipairs({ "Trades", "Bosses", "TestMode", "RaidSetup", "Minimap" }) do
        expect(string.find(names, name, 1, true) ~= nil).toBe(true)
    end
    expect(RaidLedger.API).toBe(1)
end)

test("FR-RL-060 test mode puts a part's data aside and brings it back", function()
    -- Before any group: test mode runs only outside one (FR-RL-041).
    RaidLedger:RegisterModule("Keeper", {})
    RaidLedger:ModuleDB("Keeper").count = 7
    forge.slash("/ledger test on")
    expect(RaidLedger:ModuleDB("Keeper").count).toBeNil()
    RaidLedger:ModuleDB("Keeper").count = 99
    forge.slash("/ledger test off")
    expect(RaidLedger:ModuleDB("Keeper").count).toBe(7)
    local ok, err = pcall(function() return RaidLedger:ModuleDB("Nobody") end)
    expect(ok).toBe(false)
    expect(err).toMatch("no module Nobody")
end)

test("FR-RL-060 a part adds a command, a help line and a message kind", function()
    forge.raid({ "Tester", "Alice" })
    local heard, ran, loadedWith = nil, nil, nil
    RaidLedger:RegisterModule("Hello", {
        commands = { hello = function(rest) ran = rest end },
        help = { "/ledger hello - says hello" },
        messages = { ZZ = function(fields, sender) heard = { fields[2], sender } end },
        onLoad = function(api) loadedWith = api end,
    })
    -- Registered after the saved data was loaded: onLoad runs at once.
    expect(type(loadedWith)).toBe("table")
    expect(type(loadedWith.trusts)).toBe("function")
    forge.slash("/ledger hello there")
    expect(ran).toBe("there")
    forge.slash("/ledger help")
    expect(forge.english(forge.chat())).toContain("/ledger hello - says hello")
    receive("ZZ;1", "Alice")
    expect(heard[1]).toBe("1")
    expect(heard[2]).toBe("Alice")
end)

test("FR-RL-060 a clash is an error that names the part", function()
    local ok, err = pcall(function()
        RaidLedger:RegisterModule("Again", { commands = { test = function() end } })
    end)
    expect(ok).toBe(false)
    expect(err).toMatch("Again")
    expect(err).toMatch("command test is taken")
    ok, err = pcall(function() RaidLedger:RegisterModule("Award", { messages = { A = function() end } }) end)
    expect(ok).toBe(false)
    expect(err).toMatch("message kind A is taken")
    ok, err = pcall(function() RaidLedger:RegisterModule("Trades", {}) end)
    expect(ok).toBe(false)
    expect(err).toMatch("registered already")
    ok, err = pcall(function() RaidLedger:RegisterModule("Future", { api = 2 }) end)
    expect(ok).toBe(false)
    expect(err).toMatch("needs RaidLedger API 2")
    ok, err = pcall(function() RaidLedger:RegisterModule("Typo", { command = {} }) end)
    expect(ok).toBe(false)
    expect(err).toMatch("unknown field command")
    -- A refused part leaves no trace.
    local names = table.concat(RaidLedger:Modules(), ",")
    expect(string.find(names, "Again", 1, true)).toBeNil()
    expect(string.find(names, "Award", 1, true)).toBeNil()
end)
