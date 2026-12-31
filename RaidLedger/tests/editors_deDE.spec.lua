-- FR-RL-091: German says "Editor" for who may change the ledger, everywhere.
before_load(function()
    forge.locale("deDE")
    forge.setSaved("RaidLedgerDB", { editors = { "Tester" }, editorsRaid = true })
end)

test("FR-RL-091 AC-05 the settings speak of editors", function()
    forge.raid({ { name = "Alice", rank = 2 }, { name = "Tester" } })
    forge.slash("/ledger settings")
    expect(forge.findText("EDITOREN: DÜRFEN WÜRFELN LASSEN, VERGEBEN, KORRIGIEREN")).toBeTruthy()
    expect(forge.findText("Du bist Editor.")).toBeTruthy()
    forge.slash("/ledger editors")
    expect(forge.chat()[#forge.chat()]).toContain("Editoren: ")
    expect(forge.layoutIssues(RaidLedgerFrame)).toEqual({})
end)

test("FR-RL-091 AC-05 no German text calls an editor anything else", function()
    for english, german in pairs(forge.ns().L) do
        if string.find(string.lower(german), "freigabe", 1, true) or string.find(string.lower(german), "freigegeben", 1, true) then
            error("still says it: " .. english .. " = " .. german)
        end
    end
end)
