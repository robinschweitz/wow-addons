-- RaidWishlist's files (NFR-RW-002, #60): the parts split off RaidWishlist.lua so it
-- keeps room below Lua 5.1's 200 top-level locals. The count itself is checked by
-- .github/scripts/check_locals.py in CI (a spec cannot read the addon's files); this
-- spec checks that each part loads and the core and Preselect.lua reach it through ns.

test("NFR-RW-002 the parts split off RaidWishlist.lua load and are reached through ns", function()
    local ns = forge.ns()
    local parts = {
        awards = { "sessionTime", "awardOwner", "isOpenAward", "sortedAwards", "myTally", "refreshReceived",
                   "followSession", "applyOpenItems", "applyAward", "openItems" },
        minimap = { "placeMinimapButton", "toggleWindow", "setMinimapButton" },
        rollRange = { "currentBalance", "enhancedPoints", "rollRange", "rangeLabel" },
    }
    for part, names in pairs(parts) do
        expect(type(ns[part])).toBe("table")
        for _, name in ipairs(names) do expect(type(ns[part][name])).toBe("function") end
    end
    expect(ns.minimap.MinimapButton).toBe(_G.RaidWishlistMinimapButton)
    expect("RaidWishlistMinimapButton").toBeShown()
end)

test("NFR-RW-002 the core uses the split parts: /wish toggles the window, /wish minimap hides the button", function()
    forge.slash("/wish")
    expect("RaidWishlistFrame").toBeShown()
    forge.slash("/wish minimap off")
    expect("RaidWishlistMinimapButton").toBeHidden()
    forge.slash("/wish minimap on")
    expect("RaidWishlistMinimapButton").toBeShown()
    forge.click("RaidWishlistMinimapButton")
    expect("RaidWishlistFrame").toBeHidden()
end)
