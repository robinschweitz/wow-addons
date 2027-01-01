-- RaidWishlist in a German client: texts are German and still fit.
local CREST = "|cffa335ee|Hitem:20513:0:0:0:0:0:0:0:80|h[Abyssisches Wappen]|h|r"

before_load(function()
    forge.locale("deDE")
    forge.item(20513, { name = "Abyssisches Wappen", link = CREST, quality = 4 })
end)

local function receive(message)
    forge.fire("CHAT_MSG_ADDON", "FLLedger", message, "RAID", "Lead")
end

test("the window and the import are German and fit", function()
    forge.slash("/wish")
    expect(forge.findText("RaidWishlist")).toBeTruthy()   -- the name, like RaidLedger
    expect(forge.findText("Noch keine Wunschliste.\nExport auf der Gildenwebseite kopieren, dann IMPORT.")).toBeTruthy()
    expect(forge.findText("AUTO-WURF: AUS")).toBeFalsy()      -- auto-roll is switched off (FR-RW-014)
    expect(forge.layoutIssues("RaidWishlistFrame")).toEqual({})
    forge.click("RaidWishlistImportOpen")
    expect(forge.layoutIssues("RaidWishlistImportPanel")).toEqual({})
    forge.type("RaidWishlistImportText", "WL1;Tester;1")
    forge.click("RaidWishlistImportButton")
    expect(forge.findText("Das ist kein Wunschlisten-Export (er beginnt mit WL2;). Bitte auf der Webseite neu exportieren.")).toBeTruthy()
    forge.type("RaidWishlistImportText", "WL2;Tester;1792130000;30\n20513;ms;1;1;BiS")
    forge.click("RaidWishlistImportButton")
    expect(forge.chat()).toContain("RaidWishlist: 1 Wünsche importiert.")
    expect(forge.findText("MEINE WUNSCHLISTE (1)")).toBeTruthy()
    expect(forge.layoutIssues("RaidWishlistFrame")).toEqual({})
end)

test("the roll prompt is German and fits", function()
    forge.raid({ "Lead", "Anna" })
    receive("S;Lead-1792131000;Lead;Lead-1-1;20513;30;1;")
    expect("RaidWishlistPrompt").toBeShown()
    expect(forge.findText("AUF DEINER WUNSCHLISTE")).toBeTruthy()
    expect(forge.findText("WÜRFELN MS 31-130")).toBeTruthy()
    expect(forge.findText("Priorität 1, MS 31-130  -  BiS")).toBeTruthy()
    expect(forge.layoutIssues("RaidWishlistPrompt")).toEqual({})
    forge.slash("/wish help")
    for _, line in ipairs(forge.chat()) do expect(string.find(line, "/wish auto", 1, true)).toBeNil() end
end)

test("NFR-RW-001 every German editor and settings button fits its panel", function()
    forge.slash("/wish edit")
    expect(forge.layoutIssues("RaidWishlistEditorPanel")).toEqual({})
    expect("RaidWishlistEditorPoints").toBeHidden()
    expect("RaidWishlistReminderKeywords").toBeHidden()
    forge.sketch("german-editor-buttons", RaidWishlistEditorPanel)
    forge.click("RaidWishlistSettingsFromEditor")
    expect("RaidWishlistEditorPoints").toBeShown()
    expect("RaidWishlistReminderKeywords").toBeShown()
    expect(forge.layoutIssues("RaidWishlistSettingsPanel")).toEqual({})
    forge.sketch("german-settings-buttons", RaidWishlistSettingsPanel)
end)

test("FR-RW-014 AC-05 with auto-roll allowed again, its button and help are German", function()
    forge.ns().autoRollAllowed = true
    forge.slash("/wish")
    forge.slash("/wish")
    expect(forge.findText("AUTO-WURF: AUS")).toBeTruthy()
    expect(forge.layoutIssues("RaidWishlistFrame")).toEqual({})
    forge.slash("/wish help")
    expect(forge.chat()).toContain("RaidWishlist: /wish auto on|off - automatisch auf Wünsche würfeln (z. B. wenn du kurz weg bist)")
end)
