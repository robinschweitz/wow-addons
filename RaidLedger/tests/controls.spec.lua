-- FR-RL-091: a control shows what it does: a switch is a check box, a choice is
-- a drop-down with its entries in words, everything else is a plain button.
before_load(function()
    forge.setSaved("RaidLedgerDB", { editors = { "Tester" }, editorsRaid = true })
end)

local function db() return forge.saved("RaidLedgerDB") end
local function text(name) return forge.english(forge.text(name)) end

-- art: the texture files a frame shows.
local function art(name)
    local out = {}
    for _, region in ipairs({ forge.frame(name):GetRegions() }) do
        if region:GetObjectType() == "Texture" and region:IsShown() and region:GetTexture() then out[region:GetTexture()] = true end
    end
    return out
end
local function box(name) return art(name)["Interface\\Buttons\\UI-CheckBox-Up"] or false end
local function ticked(name) return art(name)["Interface\\Buttons\\UI-CheckBox-Check"] or false end
local function arrow(name) return art(name)["Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up"] or false end

local function entries()
    local out = {}
    for i = 1, 12 do
        if forge.frame("RaidLedgerNameMenu" .. i):IsVisible() then table.insert(out, text("RaidLedgerNameMenu" .. i .. "Text")) end
    end
    return out
end
-- marked: the entry with the check mark, the current choice.
local function marked()
    for i = 1, 12 do
        if forge.frame("RaidLedgerNameMenu" .. i):IsVisible() and ticked("RaidLedgerNameMenu" .. i) then return i end
    end
end

test("FR-RL-091 AC-01 every switch is a check box that follows its state", function()
    forge.raid({ "Tester", "Alice" })
    forge.leader(true)
    forge.slash("/ledger settings")
    for _, name in ipairs({ "RaidLedgerMinimapToggle", "RaidLedgerLootButtonOption" }) do
        expect(box(name)).toBe(true)
        expect(ticked(name)).toBe(true)
        expect(text(name)).toContain(": ON")
        forge.click(name)
        expect(ticked(name)).toBe(false)
        expect(text(name)).toContain(": OFF")
        forge.click(name)
        expect(ticked(name)).toBe(true)
    end
    forge.click("RaidLedgerRulesButton")
    for _, name in ipairs({ "RaidLedgerCollectToggle", "RaidLedgerRulesToggle", "RaidLedgerRulesAnnounce" }) do
        expect(box(name)).toBe(true)
        local on = string.find(text(name), ": ON", 1, true) ~= nil
        expect(ticked(name)).toBe(on)
        forge.click(name)
        expect(ticked(name)).toBe(not on)
        expect(text(name)).toContain(on and ": OFF" or ": ON")
        forge.click(name)
    end
    forge.click("RaidLedgerRulesClose")
    forge.click("RaidLedgerTabButtonLoot")
    expect(box("RaidLedgerLootGroupByBoss")).toBe(true)
    expect(ticked("RaidLedgerLootGroupByBoss")).toBe(false)
    forge.click("RaidLedgerLootGroupByBoss")
    expect(ticked("RaidLedgerLootGroupByBoss")).toBe(true)
    forge.click("RaidLedgerTabButtonAwards")
    expect(ticked("RaidLedgerGroupByBoss")).toBe(true)
    forge.click("RaidLedgerGroupByBoss")
    forge.click("RaidLedgerRaidButton")
    expect(box("RaidLedgerBench")).toBe(true)
    expect(ticked("RaidLedgerBench")).toBe(false)
    forge.click("RaidLedgerBench")
    expect(ticked("RaidLedgerBench")).toBe(true)
    expect(text("RaidLedgerBench")).toBe("BENCH: YES")
    expect(forge.errors()).toEqual({})
end)

test("FR-RL-091 AC-02 a choice opens a list in words, the current one marked", function()
    forge.slash("/ledger settings")
    expect(arrow("RaidLedgerRollMode")).toBe(true)
    forge.click("RaidLedgerRollMode")
    expect(entries()).toEqual({ "NORMAL: 100 and 99", "ENHANCED: also 1+X to 100+X", "FOCUS: also 101-200, 2 wins per raid" })
    expect(marked()).toBe(2)
    expect(forge.layoutIssues(RaidLedgerNameMenu)).toEqual({})
    forge.sketch("menu-roll-mode", RaidLedgerNameMenu)
    expect(text("RaidLedgerRollMode")).toBe("ROLLS: ENHANCED")   -- opening it changes nothing
    forge.click("RaidLedgerNameMenu3")
    expect("RaidLedgerNameMenu").toBeHidden()
    expect(text("RaidLedgerRollMode")).toBe("ROLLS: FOCUS")
    forge.click("RaidLedgerRollMode")
    expect(marked()).toBe(3)
    forge.click("RaidLedgerRollMode")                             -- a second click closes it
    expect("RaidLedgerNameMenu").toBeHidden()

    forge.click("RaidLedgerRaidButton")
    expect(arrow("RaidLedgerWhisperInvites")).toBe(true)
    forge.click("RaidLedgerWhisperInvites")
    expect(entries()).toEqual({ "OFF: invite nobody", "LIST: players on the invite list", "ALL: everyone who whispers the word" })
    expect(marked()).toBe(1)
    forge.click("RaidLedgerNameMenu3")
    expect(text("RaidLedgerWhisperInvites")).toBe("WHISPER INVITES: ALL")

    forge.click("RaidLedgerTabButtonLog")
    expect(arrow("RaidLedgerLogFilter")).toBe(true)
    forge.click("RaidLedgerLogFilter")
    expect(entries()).toEqual({ "SHOW: ALL", "SHOW: TRADES", "SHOW: AWARDS", "SHOW: CORRECTIONS", "SHOW: OTHER" })
    forge.click("RaidLedgerNameMenu2")
    expect(text("RaidLedgerLogFilter")).toBe("SHOW: TRADES")
    expect(arrow("RaidLedgerMasterLooter")).toBe(true)
end)

test("FR-RL-091 AC-03 the list closes with its tab", function()
    forge.click("RaidLedgerSettingsButton")
    forge.click("RaidLedgerRollMode")
    expect("RaidLedgerNameMenu").toBeShown()
    forge.click("RaidLedgerTabButtonLoot")
    expect("RaidLedgerNameMenu").toBeHidden()
end)

test("FR-RL-091 AC-03 the names of a group show without a mark after a choice list", function()
    forge.click("RaidLedgerSettingsButton")
    forge.click("RaidLedgerRulesButton")
    forge.click("RaidLedgerCollectNameMenu")
    expect(entries()).toEqual({ "Alice", "Tester" })
    expect(marked()).toBeNil()
    forge.click("RaidLedgerNameMenu1")
    expect(forge.text("RaidLedgerCollectName")).toBe("Alice")
end)

test("FR-RL-091 AC-04 who may not edit cannot open the roll mode's list", function()
    db().editors = { "Alice" }
    forge.leader(false)
    forge.raid({ { name = "Alice", rank = 2 }, { name = "Tester" } })
    forge.click("RaidLedgerSettingsButton")
    forge.click("RaidLedgerRollMode")
    expect("RaidLedgerNameMenu").toBeHidden()
    expect(text("RaidLedgerRollMode")).toBe("ROLLS: FOCUS")
    expect(forge.errors()).toEqual({})
end)
