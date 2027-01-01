-- FR-RW-016 AC-10: the BIS tab fits, in both looks, with the longest spec name and list
-- (one-hand, off hand and long names) and every kind of status; drawings in
-- .forge-runs/sketches.
local LONG = "Schulterschutz des unerschütterlichen Wächters der Eiskronenzitadelle"
before_load(function()
    forge.unit("player", { name = "Tester", class = "Druid", classToken = "DRUID" })
    forge.stub("GetNumTalentTabs", function() return 3 end)
    forge.stub("GetActiveTalentGroup", function() return 1 end)
    forge.stub("GetTalentTabInfo", function(tree) return "", "", tree == 2 and 51 or 10 end)
    forge.stub("GetItemCount", function(id) return id % 7 == 0 and 1 or 0 end)
    forge.stub("GetInventoryItemLink", function(_, slot) return slot == 1 and "|Hitem:52025:0|h[x]|h" or nil end)
    for _, id in ipairs({ 50067, 50413, 49950, 50019, 50333, 52025 }) do
        forge.item(id, { name = LONG, quality = 4, link = "|cffa335ee|Hitem:" .. id .. ":0:0:0:0:0:0:0:80|h[" .. LONG .. "]|h|r" })
    end
end)

test("FR-RW-016 AC-10 the tab and its switches fit in both looks", function()
    forge.slash("/wish")
    local _, char = forge.ns().wl.ensureDatabase()
    for i = 1, 30 do char.items[i] = { itemID = 50100 + i, spec = "ms", priority = i, note = "" } end
    forge.ns().wl.refresh()
    forge.click("RaidWishlistTabbis")
    for i = 1, 17 do                                -- one recommended item is already a wish
        if forge.frame("RaidWishlistBis" .. i .. "Add"):IsVisible() then
            forge.click("RaidWishlistBis" .. i .. "Add")
            break
        end
    end
    for _, look in ipairs({ "flat", "classic" }) do
        forge.slash("/wish look " .. look)
        for choice = 1, 5 do
            for _ = 1, 2 do
                expect(forge.layoutIssues("RaidWishlistFrame")).toEqual({})
                forge.click("RaidWishlistBisPart")
                expect(forge.layoutIssues("RaidWishlistFrame")).toEqual({})
                forge.click("RaidWishlistBisSize")
            end
            if choice == 1 then forge.sketch("bis-" .. look .. "-" .. GetLocale(), "RaidWishlistFrame") end
            forge.click("RaidWishlistBisSpec")
        end
        for _ = 1, 15 do forge.wheel("RaidWishlistBisPane", -1) end
        expect(forge.layoutIssues("RaidWishlistFrame")).toEqual({})
        for _ = 1, 15 do forge.wheel("RaidWishlistBisPane", 1) end
    end
end)
