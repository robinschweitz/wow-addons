-- NFR-RL-002 (wow-addons#60): the parts split off RaidLedger.lua so it keeps room below
-- Lua 5.1's 200 top-level locals. .github/scripts/check_locals.py counts them in CI; this
-- spec checks that each part loads and that the other files reach it through ns.
local PARTS = {
    saved = { "close", "find", "tallies", "tallyOf", "startNewRaid", "label" },
    sharing = { "publish", "queue", "encodeRecord", "onAddonMessage", "requestSync", "shareOpenItems" },
    looting = { "captureMasterLoot", "onLootMessage" },
    raidRolls = { "sortedRollLog", "rollingEntry", "startSelectedRoll", "finishLaterRoll", "recordRoll", "updateRollTimers" },
}

test("NFR-RL-002 the parts split off RaidLedger.lua load and are reached through ns", function()
    local ledger, missing = forge.ns().ledger, {}
    for part, names in pairs(PARTS) do
        for _, name in ipairs(names) do
            if type(ledger[part][name]) ~= "function" then missing[#missing + 1] = part .. "." .. name end
        end
    end
    expect(missing).toEqual({})
end)

test("NFR-RL-002 what several files change is one table: clearing the rolls reaches all of them", function()
    local ns = forge.ns()
    local entry = ns.testHooks.addItem("|cffa335ee|Hitem:20513:0:0:0:0:0:0:0:80|h[Abyssal Crest]|h|r")
    expect(ns.core.selectedEntry()).toBe(entry)
    expect(ns.core.active()[1]).toBe(entry)
    ns.core.roster.clearActive()
    expect(ns.core.selectedEntry()).toBeNil()
    expect(#ns.work.active).toBe(0)
    expect(ns.core.active()).toBe(ns.work.active)
end)
