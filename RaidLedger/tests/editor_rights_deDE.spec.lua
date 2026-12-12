-- FR-RL-055 AC-10 (wow-addons#44): the popup that asks the editors to add a master looter fits a German
-- client with a 12-letter name.
before_load(function()
    forge.locale("deDE")
end)

local function popup() return forge.frame("RaidLedgerEditorPopup") end

test("FR-RL-055 AC-10 the master-looter popup fits in German with a long name", function()
    forge.leader(true)
    forge.raid({ { name = "Kriegsbanner" }, { name = "Tester", rank = 2 }, "Bob", "Cara" })
    forge.masterLoot({})
    forge.fire("PARTY_LOOT_METHOD_CHANGED")
    forge.advance(1, 0.25)
    expect(popup():IsShown()).toBe(true)
    expect(forge.findText("Kriegsbanner", true)).toBeTruthy()
    expect(forge.layoutIssues("RaidLedgerEditorPopup")).toEqual({})
    expect(forge.layoutIssues(UIParent)).toEqual({})
    forge.sketch("editor-popup-de", "RaidLedgerEditorPopup")
end)
