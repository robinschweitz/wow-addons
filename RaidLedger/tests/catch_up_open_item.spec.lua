-- FR-RL-080, found live on 2026-12-13 (run 0c6d3f4b6b8a): after the switch to
-- the master looter's raid, an open item of our old raid stayed in BEUTE and
-- was shared with the new raid's wishlists.
local CREST = "|cffa335ee|Hitem:20513:0:0:0:0:0:0:0:80|h[Abyssal Crest]|h|r"

before_load(function() forge.item(20513, { name = "Abyssal Crest", link = CREST, quality = 4 }) end)

local function db() return forge.saved("RaidLedgerDB") end

test("FR-RL-080 an open item of the raid we leave goes to HISTORY with it", function()
    forge.slash("/ledger timer 3")
    forge.slash("/ledger roll " .. CREST)            -- alone: our own raid with an open item
    forge.advance(5, 0.25)
    expect(forge.findText(forge.L("LOOT (%d)"):format(1))).toBeTruthy()
    forge.raid({ "Tester", { name = "Lead", rank = 2 }, "Bob" })
    forge.advance(1, 0.25)
    local before = #forge.addonMessages()
    forge.fire("CHAT_MSG_ADDON", "FLLedger", table.concat({ "A", "Lead-" .. (time() + 60), "Lead", 1, 1, time(), 20513, "",
        "Bob", "given", 1, "ms", 50, 1, 100, "Bob", 1, "", "21:00" }, ";"), "RAID", "Lead")
    forge.advance(5, 0.25)
    expect(#db().history).toBe(1)
    expect(db().raids[1].history[1].state).toBe("held")
    expect(forge.findText(forge.L("LOOT (%d)"):format(0))).toBeTruthy()
    for i = before + 1, #forge.addonMessages() do
        expect(string.find(forge.addonMessages()[i].message, "20513:o:a", 1, true)).toBeNil()
    end
end)
