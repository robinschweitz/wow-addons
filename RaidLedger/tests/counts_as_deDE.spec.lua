-- FR-RL-079: the German buttons and the focus column fit, with a full raid.
local NAMES = {
    "Test", "Schattenherz", "Morgenröte", "Eisenfaust", "Lichtbringer", "Donnerhuf", "Nachtfalke",
    "Feuerherz", "Sturmwind", "Blutmond", "Grimmbart", "Silberpfeil", "Frostbeule", "Dunkelwald",
    "Kriegsschrei", "Heiligenlied", "Steinhaut", "Waldläuferin", "Zornesglut", "Mondsichel",
    "Knochenmann", "Seelenfänger", "Glutfaust", "Runenwächter", "Elfenstaub",
}
local CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "DEATHKNIGHT", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
local CREST = "|cffa335ee|Hitem:20513:0:0:0:0:0:0:0:80|h[Schulterschutz des unerschütterlichen Wächters]|h|r"

before_load(function()
    forge.locale("deDE", { RANDOM_ROLL_RESULT = "%1$s würfelt. Ergebnis: %2$d (%3$d-%4$d)" })
    forge.setSaved("RaidLedgerDB", { editors = { "Test", "Schattenherz" }, editorsRaid = true })
    forge.unit("player", { name = "Test" })
    forge.item(20513, { name = "Schulterschutz des unerschütterlichen Wächters", link = CREST, quality = 4 })
end)

local function fits(sketch)
    expect(forge.layoutIssues(RaidLedgerFrame)).toEqual({})
    forge.sketch(sketch, RaidLedgerFrame)
end

test("FR-RL-079 the German COUNTS AS buttons fit with four and five kinds", function()
    forge.frame("RaidLedgerFrame"):Show()
    local members = {}
    for i, name in ipairs(NAMES) do
        members[i] = { name = name, subgroup = math.ceil(i / 5), classToken = CLASSES[(i - 1) % 10 + 1], rank = i == 1 and 2 or 0 }
    end
    forge.raid(members)
    forge.slash("/ledger rollmode focus")
    local db = forge.saved("RaidLedgerDB")
    -- One rolled award makes the session; the others come from another editor's ledger.
    forge.openLoot({ { id = 20513 } })
    forge.slash("/ledger start")
    forge.roll(NAMES[2], 150, 101, 200)
    forge.advance(31, 1)
    forge.click("RaidLedgerAward")
    forge.closeLoot()
    for i = 3, 25 do
        forge.fire("CHAT_MSG_ADDON", "FLLedger", table.concat({ "A", db.session, NAMES[2], 900 + i, 1, time() + i, 20513,
            "", NAMES[i], "given", 1, "fr", 100 + i, 101, 200, NAMES[i], 1, "", "21:00" }, ";"), "RAID", NAMES[2])
    end
    expect(table.getn(db.history)).toBe(24)
    forge.click("RaidLedgerTabButtonAwards")
    forge.click("RaidLedgerAwardLine2")
    expect(forge.text("RaidLedgerSpecfr")).toBe("FOKUS")
    fits("counts-as-focus")
    -- Five buttons: an enhanced award in a focus raid.
    forge.ns().core.roster.setSpec(forge.ns().core.editing(), "enh", 50)
    expect(forge.frame("RaidLedgerSpecenh"):IsVisible()).toBeTruthy()
    fits("counts-as-five")
end)

test("FR-RL-079 the German focus column and its correction row fit", function()
    forge.click("RaidLedgerTabButtonTally")
    forge.click("RaidLedgerTallyRow3")
    for _ = 1, 12 do forge.click("RaidLedgerTallyPlusfr") end
    fits("tally-focus")
end)

test("FR-RL-079 the German VERLAUF shows focus wins; SPIELER without focus has no gap", function()
    forge.slash("/ledger rollmode normal")
    forge.slash("/ledger newraid confirm")
    fits("tally-no-focus")
    forge.click("RaidLedgerTabButtonHistory")
    forge.click("RaidLedgerRaidRow1")
    expect(forge.findText("FR 1")).toBeTruthy()
    for i = 1, 8 do      -- the names are not cut
        local text = _G["RaidLedgerRaidTally" .. i].text
        expect(text:GetRight() - text:GetLeft() > 70).toBe(true)
    end
    fits("history-focus")
end)
