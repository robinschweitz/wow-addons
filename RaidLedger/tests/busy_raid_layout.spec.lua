-- A busy raid evening (UI feedback 2026-10-19: "cluttered with a lot of
-- items"): 25 raiders, six drops on one corpse, parked items waiting, a roll
-- with many rollers and a long award list. Saves drawings to review.
local NAMES = {
    "Test", "Schattenherz", "Morgenröte", "Eisenfaust", "Lichtbringer", "Donnerhuf", "Nachtfalke",
    "Feuerherz", "Sturmwind", "Blutmond", "Grimmbart", "Silberpfeil", "Frostbeule", "Dunkelwald",
    "Kriegsschrei", "Heiligenlied", "Steinhaut", "Waldläuferin", "Zornesglut", "Mondsichel",
    "Knochenmann", "Seelenfänger", "Glutfaust", "Runenwächter", "Elfenstaub",
}
local CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "DEATHKNIGHT", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
local ITEMS = {
    [50415] = "Bryntroll, der Knochenarbiter",
    [50416] = "Schulterschutz des unerschütterlichen Wächters",
    [50417] = "Siegelring der verlorenen Hoffnung",
    [50418] = "Gamaschen des Sturmrufers",
    [50419] = "Halskette der gefallenen Sterne",
    [52027] = "Weiheabzeichen des Eroberers",
    [50420] = "Umhang der Unsagbaren",
    [50421] = "Armschienen des Unsagbaren",
}
local function linkOf(id) return "|cffa335ee|Hitem:" .. id .. ":0:0:0:0:0:0:0:80|h[" .. ITEMS[id] .. "]|h|r" end

before_load(function()
    forge.locale("deDE", { RANDOM_ROLL_RESULT = "%1$s würfelt. Ergebnis: %2$d (%3$d-%4$d)" })
    forge.unit("player", { name = "Test" })
    for id, name in pairs(ITEMS) do forge.item(id, { name = name, link = linkOf(id), quality = 4 }) end
end)

test("a busy evening: many items, open awards, a long roll and award list", function()
    forge.frame("RaidLedgerFrame"):Show()   -- the window starts closed (FR-RL-067)
    local members = {}
    for i, name in ipairs(NAMES) do
        members[i] = { name = name, subgroup = math.ceil(i / 5), classToken = CLASSES[(i - 1) % 10 + 1], rank = i == 1 and 2 or 0 }
    end
    forge.raid(members)
    forge.masterLoot(NAMES)
    forge.slash("/ledger newraid confirm")
    -- Earlier bosses: awards, three of them parked with raiders.
    for i, id in ipairs({ 50420, 50421, 50419 }) do
        forge.openLoot({ { id = id } })
        forge.slash("/ledger start")
        forge.roll(NAMES[i + 1], 50 + i)
        forge.advance(31, 0.25)
        forge.click("RaidLedgerAward")
        forge.advance(0.5, 0.25)
        forge.closeLoot()
    end
    for _, id in ipairs({ 50417, 50418 }) do
        forge.openLoot({ { id = id } })
        forge.click("RaidLedgerMasterLootLater")
        forge.click("RaidLedgerMasterLootMember5_2")       -- Seelenfänger
        forge.advance(0.5, 0.25)
        forge.closeLoot()
    end
    -- This boss: six drops, two of them tokens.
    forge.openLoot({ { id = 50415 }, { id = 50416 }, { id = 52027 }, { id = 52027 }, { id = 50418 }, { id = 50419 } })
    forge.slash("/ledger start")
    for i = 2, 10 do forge.roll(NAMES[i], 10 * i - 7, i % 3 == 0 and 1 or nil, i % 3 == 0 and 99 or nil) end
    forge.advance(10, 0.25)
    forge.sketch("busy-rolling", RaidLedgerFrame)
    forge.advance(25, 0.25)
    forge.sketch("busy-decided", RaidLedgerFrame)
    expect(forge.layoutIssues(RaidLedgerFrame)).toEqual({})
    -- The awards and the tally of the same evening.
    forge.click("RaidLedgerTabButtonAwards")
    forge.click("RaidLedgerAwardLine2")
    expect(forge.layoutIssues(RaidLedgerFrame)).toEqual({})
    forge.sketch("busy-awards", RaidLedgerFrame)
    forge.click("RaidLedgerTabButtonTally")
    forge.click("RaidLedgerTallyRow3")
    forge.click("RaidLedgerTallyPlusms")
    expect(forge.layoutIssues(RaidLedgerFrame)).toEqual({})
    forge.sketch("busy-tally", RaidLedgerFrame)
    forge.click("RaidLedgerSettingsButton")
    expect(forge.layoutIssues(RaidLedgerFrame)).toEqual({})
    forge.sketch("busy-settings", RaidLedgerFrame)
    forge.click("RaidLedgerRaidButton")
    expect(forge.layoutIssues(RaidLedgerFrame)).toEqual({})
    forge.sketch("busy-raid", RaidLedgerFrame)
    expect(forge.errors()).toEqual({})
end)

test("FR-RL-033 the add-item dialog fits over a busy BEUTE tab in German", function()
    forge.click("RaidLedgerTabButtonLoot")
    forge.click("RaidLedgerAddItemOpen")
    forge.type("RaidLedgerAddItemLink", linkOf(50416))
    forge.type("RaidLedgerAddItemHolder", "Waldläuferin")
    forge.click("RaidLedgerAddItemAdd")
    expect(forge.findText("offen", true)).toBeTruthy()
    -- The dialog is a DIALOG-strata overlay on the selected-item pane: its own
    -- content must fit, and it must stay inside the ledger window.
    expect(forge.layoutIssues(RaidLedgerAddItem)).toEqual({})
    expect(RaidLedgerAddItem:GetRight() <= RaidLedgerFrame:GetRight()).toBe(true)
    expect(RaidLedgerAddItem:GetBottom() >= RaidLedgerFrame:GetBottom()).toBe(true)
    forge.sketch("busy-add-item", RaidLedgerFrame)
    forge.click("RaidLedgerAddItemClose")
    expect(forge.layoutIssues(RaidLedgerFrame)).toEqual({})
    expect(forge.errors()).toEqual({})
end)


test("FR-RL-075 the PROTOKOLL tab fits a full raid's log with long German names", function()
    local session = forge.saved("RaidLedgerDB").session
    local function receive(message, sender) forge.fire("CHAT_MSG_ADDON", "FLLedger", message, "RAID", sender) end
    -- Trades of the whole raid (FR-RL-032), awards with changes and removals, corrections, disenchanter, editors.
    for i = 2, 25 do
        local receiver = NAMES[(i % 24) + 2]
        receive(string.format("X;%s;%s;%d;%d", session, receiver, 50416, 1760000000 + i), NAMES[i])
        receive(table.concat({ "A", session, NAMES[i], 900 + i, 1, 1760000100 + i, 50416, "", receiver, "given", 1,
            "ms", 50, 1, 100, receiver, 1, "", "21:00" }, ";"), NAMES[i])
        receive(table.concat({ "A", session, NAMES[i], 900 + i, 2, 1760000100 + i, 50416, "", NAMES[i],
            i % 2 == 0 and "deleted" or "parked", 1, "os", 50, 1, 100, receiver, 1, "", "21:00" }, ";"), NAMES[i])
        receive(string.format("T;%s;%s;%d;%d;%d;%d;%d", session, receiver, i % 3, -1, 1, -2, 1760000200 + i), NAMES[i])
    end
    receive("D;" .. session .. ";Waldläuferin", "Runenwächter")
    forge.slash("/ledger allow Seelenfänger")
    forge.click("RaidLedgerTabButtonLog")
    expect(forge.text(RaidLedgerLogPane.heading)).toContain("PROTOKOLL DIESES RAIDS (")
    expect(forge.text(RaidLedgerLogPane.heading)).toContain(", SCROLLEN)")
    expect(forge.text("RaidLedgerTabButtonLog")).toContain("PROTOKOLL (")
    expect(forge.layoutIssues(RaidLedgerFrame)).toEqual({})
    forge.sketch("busy-log", RaidLedgerFrame)
    -- Filtered and searched: the heading counts both numbers.
    forge.click("RaidLedgerLogFilter")
    expect(forge.layoutIssues(RaidLedgerNameMenu)).toEqual({})
    forge.click("RaidLedgerNameMenu4")   -- KORREKTUREN
    expect(forge.text("RaidLedgerLogFilter")).toBe("ZEIGEN: KORREKTUREN")
    forge.type("RaidLedgerLogSearch", "waldläuferin")
    expect(forge.text(RaidLedgerLogPane.heading)).toContain(" VON ")
    expect(forge.layoutIssues(RaidLedgerFrame)).toEqual({})
    forge.sketch("busy-log-filtered", RaidLedgerFrame)
    expect(forge.errors()).toEqual({})
end)
