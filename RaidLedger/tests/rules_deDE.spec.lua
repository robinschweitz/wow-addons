-- FR-RL-038 on a German client: the ITEM RULES window and its SETTINGS button
-- fit with German labels, six rules and long names.
local NAMES = { "Schattenherzwächter", "Morgenröte", "Eisenfaustkrieger", "Lichtbringerin", "Donnerhufschamane", "Nachtfalke" }

before_load(function()
    forge.locale("deDE", {})
    for i = 1, 6 do
        forge.item(50270 + i, { name = "Ein sehr langer deutscher Itemname " .. i,
            link = string.format("|cffa335ee|Hitem:%d:0:0:0:0:0:0:0:80|h[Ein sehr langer deutscher Itemname %d]|h|r", 50270 + i, i),
            quality = 4 })
    end
end)

test("FR-RL-038 the German rules window fits six rules with long names", function()
    forge.slash("/ledger settings")
    expect(forge.text("RaidLedgerRulesButton")).toBe("BEUTEREGELN")
    expect(forge.layoutIssues("RaidLedgerFrame")).toEqual({})
    forge.click("RaidLedgerRulesButton")
    for i, name in ipairs(NAMES) do forge.slash("/ledger rule add " .. (50270 + i) .. " " .. name) end
    expect(forge.text("RaidLedgerRulesToggle")).toBe("REGELN: AUS")
    expect(forge.frame("RaidLedgerRule6"):IsVisible()).toBe(true)
    forge.sketch("rules-window-de", "RaidLedgerRulesWindow")
    expect(forge.layoutIssues("RaidLedgerRulesWindow")).toEqual({})
    expect(#forge.errors()).toBe(0)
end)
