-- FR-RL-013 / FR-RL-042 (robinschweitz/wow-addons#32, 2026-12-11): rows a list
-- gains when the window grows must work like the first ones. They were made
-- after the click handlers were set, so the lowest award rows of a large
-- window could not be clicked (seen live with the awards grouped by boss).
local CREST = "|cffa335ee|Hitem:20513:0:0:0:0:0:0:0:80|h[Abyssal Crest]|h|r"

before_load(function()
    forge.item(20513, { name = "Abyssal Crest", link = CREST, quality = 4 })
    local history, bosses = {}, { 36612, 36855, 36626 }
    for id = 30, 1, -1 do
        table.insert(history, { id = id, item = CREST, itemID = 20513, recipient = "Spieler" .. id,
            state = "manual", confirmed = true, at = id * 10, time = "21:00", spec = "ms",
            npc = bosses[(id % 3) + 1] })
    end
    forge.setSaved("RaidLedgerDB", { nextID = 31, history = history, groupByBoss = true })
end)

local function count(prefix)
    local n = 0
    while forge.frame(prefix .. (n + 1)) do n = n + 1 end
    return n
end

test("FR-RL-042 in a taller window the lowest award rows of the grouped list can be clicked", function()
    forge.frame("RaidLedgerFrame"):Show()
    forge.click("RaidLedgerTabButtonAwards")
    local before = count("RaidLedgerAwardLine")
    forge.drag("RaidLedgerResize", 0, -60)
    local rows = count("RaidLedgerAwardLine")
    expect(rows > before).toBe(true)
    for _ = 1, 40 do forge.wheel("RaidLedgerHistoryPane", -1) end
    local last = forge.text("RaidLedgerAwardLine" .. rows)
    expect(last).toContain("#")
    forge.click("RaidLedgerAwardLine" .. rows)
    local id = string.match(last, "^#(%d+)")
    expect(forge.findText("#" .. id .. " " .. CREST)).toBeTruthy()
    expect(forge.errors()).toEqual({})
end)

test("FR-RL-013 every row a list gains when the window grows has the first row's handlers", function()
    local lists = { "RaidLedgerAwardLine", "RaidLedgerRoll", "RaidLedgerItemRow", "RaidLedgerRollLine",
        "RaidLedgerTallyRow", "RaidLedgerTallyAward" }
    for _, prefix in ipairs(lists) do
        local first, last = forge.frame(prefix .. "1"), forge.frame(prefix .. count(prefix))
        for _, script in ipairs({ "OnClick", "OnEnter", "OnLeave" }) do
            expect(prefix .. " " .. script .. " " .. tostring(last:GetScript(script) ~= nil))
                .toBe(prefix .. " " .. script .. " " .. tostring(first:GetScript(script) ~= nil))
        end
    end
end)
