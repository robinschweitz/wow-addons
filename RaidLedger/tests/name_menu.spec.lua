-- FR-RL-061: a drop-down list of the group's members for every name box
-- (BEUTE recipient, VERGABEN recipient, the holder of an added item, an item
-- rule's player). A click writes the name; typing still works.
before_load(function()
    forge.stub("UNKNOWNOBJECT", "Unknown")
end)

local function menuNames()
    local list = {}
    for i = 1, 12 do
        local row = forge.frame("RaidLedgerNameMenu" .. i)
        if row and row:IsShown() then table.insert(list, forge.text("RaidLedgerNameMenu" .. i .. "Text")) end
    end
    return list
end

test("FR-RL-061 the BEUTE recipient box lists the raid, sorted, and a click fills it", function()
    forge.frame("RaidLedgerFrame"):Show()   -- the window starts closed (FR-RL-067)
    forge.raid({ "Tester", "Zoe", "Alice", "Bob" })
    forge.click("RaidLedgerTabButtonLoot")
    forge.click("RaidLedgerRecipientMenu")
    expect("RaidLedgerNameMenu").toBeShown()
    expect(menuNames()).toEqual({ "Alice", "Bob", "Tester", "Zoe" })
    forge.click("RaidLedgerNameMenu2")
    expect(forge.text("RaidLedgerRecipient")).toBe("Bob")
    expect("RaidLedgerNameMenu").toBeHidden()
    expect(forge.layoutIssues("RaidLedgerFrame")).toEqual({})
end)

test("FR-RL-061 typing still works, and the button closes the list again", function()
    forge.type("RaidLedgerRecipient", "Fremder")
    expect(forge.text("RaidLedgerRecipient")).toBe("Fremder")
    forge.click("RaidLedgerRecipientMenu")
    expect("RaidLedgerNameMenu").toBeShown()
    forge.click("RaidLedgerRecipientMenu")
    expect("RaidLedgerNameMenu").toBeHidden()
    expect(forge.text("RaidLedgerRecipient")).toBe("Fremder")
end)

test("FR-RL-061 a full raid scrolls in the list", function()
    local names = { "Tester" }
    for i = 2, 40 do names[i] = string.format("Raider%02d", i) end
    forge.raid(names)
    forge.click("RaidLedgerRecipientMenu")
    local first = menuNames()
    expect(#first).toBe(12)
    expect(first[1]).toBe("Raider02")
    forge.wheel("RaidLedgerNameMenu", -1)
    expect(menuNames()[1]).toBe("Raider03")
    forge.click("RaidLedgerRecipientMenu")
end)

test("FR-RL-061 VERGABEN, the added item's holder and an item rule use the same list", function()
    forge.raid({ "Tester", "Alice", "Bob" })
    forge.click("RaidLedgerTabButtonAwards")
    forge.click("RaidLedgerAwardRecipientMenu")
    forge.click("RaidLedgerNameMenu1")
    expect(forge.text("RaidLedgerAwardRecipient")).toBe("Alice")

    forge.click("RaidLedgerTabButtonLoot")
    forge.click("RaidLedgerAddItemOpen")
    forge.click("RaidLedgerAddItemHolderMenu")
    forge.click("RaidLedgerNameMenu2")
    expect(forge.text("RaidLedgerAddItemHolder")).toBe("Bob")

    forge.slash("/ledger settings")
    forge.click("RaidLedgerRulesButton")
    forge.click("RaidLedgerRuleNameMenu")
    forge.click("RaidLedgerNameMenu3")
    expect(forge.text("RaidLedgerRuleName")).toBe("Tester")
    expect(#forge.errors()).toBe(0)
end)

-- FR-RL-062: the whole raid by group, like ALLE and WÄHLEN in BEUTE, for the
-- boxes outside BEUTE (a second button beside the ▼).
test("FR-RL-062 the raid picker shows one column per group that has members", function()
    forge.raid({ { name = "Tester", subgroup = 1 }, { name = "Alice", subgroup = 1 },
        { name = "Bob", subgroup = 3 }, { name = "Cara", subgroup = 8 } })
    forge.click("RaidLedgerTabButtonAwards")
    forge.click("RaidLedgerAwardRecipientRaid")
    expect("RaidLedgerRaidPicker").toBeShown()
    expect("RaidLedgerNameMenu").toBeHidden()
    expect(forge.text("RaidLedgerRaidPicker1_1Text")).toBe("Tester")
    expect(forge.text("RaidLedgerRaidPicker1_2Text")).toBe("Alice")
    expect(forge.text("RaidLedgerRaidPicker3_1Text")).toBe("Bob")
    expect(forge.text("RaidLedgerRaidPicker8_1Text")).toBe("Cara")
    expect("RaidLedgerRaidPickerGroup2").toBeHidden()
    expect("RaidLedgerRaidPickerGroup3").toBeShown()
    forge.click("RaidLedgerRaidPicker3_1")
    expect(forge.text("RaidLedgerAwardRecipient")).toBe("Bob")
    expect("RaidLedgerRaidPicker").toBeHidden()
end)

test("FR-RL-062 picker and drop-down replace each other; the button closes the picker", function()
    forge.click("RaidLedgerAwardRecipientRaid")
    forge.click("RaidLedgerAwardRecipientMenu")
    expect("RaidLedgerRaidPicker").toBeHidden()
    expect("RaidLedgerNameMenu").toBeShown()
    forge.click("RaidLedgerAwardRecipientRaid")
    expect("RaidLedgerNameMenu").toBeHidden()
    expect("RaidLedgerRaidPicker").toBeShown()
    forge.click("RaidLedgerAwardRecipientRaid")
    expect("RaidLedgerRaidPicker").toBeHidden()
end)

test("FR-RL-062 a 40-player raid fills eight groups; the add-item and rule boxes use it too", function()
    local names = {}
    for i = 1, 40 do names[i] = { name = i == 1 and "Tester" or string.format("Raider%02d", i), subgroup = math.floor((i - 1) / 5) + 1 } end
    forge.raid(names)
    forge.click("RaidLedgerTabButtonLoot")
    -- An earlier test left both windows open; their buttons toggle them.
    if not forge.frame("RaidLedgerAddItem"):IsShown() then forge.click("RaidLedgerAddItemOpen") end
    forge.click("RaidLedgerAddItemHolderRaid")
    expect(forge.text("RaidLedgerRaidPicker8_5Text")).toBe("Raider40")
    forge.click("RaidLedgerRaidPicker2_1")
    expect(forge.text("RaidLedgerAddItemHolder")).toBe("Raider06")

    forge.slash("/ledger settings")
    if not forge.frame("RaidLedgerRulesWindow"):IsShown() then forge.click("RaidLedgerRulesButton") end
    forge.click("RaidLedgerRuleNameRaid")
    forge.click("RaidLedgerRaidPicker1_1")
    expect(forge.text("RaidLedgerRuleName")).toBe("Tester")
    expect(forge.layoutIssues("RaidLedgerRulesWindow")).toEqual({})
    expect(#forge.errors()).toBe(0)
end)

-- DESIGN.md / Forge FR-2.11: both pickers with full data (40 raiders, names
-- of the client's maximum length, 12 letters) fit without overlap or overflow.
test("FR-RL-061 FR-RL-062 both pickers fit 40 raiders with 12-letter names", function()
    local names = {}
    for i = 1, 40 do names[i] = { name = i == 1 and "Tester" or string.format("Langername%02d", i), subgroup = math.floor((i - 1) / 5) + 1 } end
    forge.raid(names)
    forge.click("RaidLedgerTabButtonAwards")
    forge.click("RaidLedgerAwardRecipientMenu")
    expect("RaidLedgerNameMenu").toBeShown()
    expect(forge.layoutIssues("RaidLedgerNameMenu")).toEqual({})
    forge.click("RaidLedgerAwardRecipientRaid")
    expect("RaidLedgerRaidPicker").toBeShown()
    expect(forge.text("RaidLedgerRaidPicker8_5Text")).toBe("Langername40")
    expect(forge.layoutIssues("RaidLedgerRaidPicker")).toEqual({})
    forge.click("RaidLedgerAwardRecipientRaid")
    expect(#forge.errors()).toBe(0)
end)
