-- FR-RW-015 (wow-addons#47): SETTINGS switches between RaidWishlist's own flat look and
-- CLASSIC, Blizzard's own windows, tabs and red buttons. Every page is checked in both
-- looks with full lists and long names; the drawings are in .forge-runs/sketches.
local FLAT_EDGE = "Interface\\Tooltips\\UI-Tooltip-Border"
local RED = "Interface\\Buttons\\UI-Panel-Button-Up"
local LONG = "Schulterschutz des unerschütterlichen Wächters der Eiskronenzitadelle"
local function linkOf(id) return "|cffa335ee|Hitem:" .. id .. ":0:0:0:0:0:0:0:80|h[" .. LONG .. "]|h|r" end

before_load(function()
    forge.unit("player", { name = "Test" })
    for id = 50001, 50030 do forge.item(id, { name = LONG, link = linkOf(id), quality = 4 }) end
    forge.stub("ColorPickerFrame", { shown = false, Show = function(self) self.shown = true end,
        Hide = function(self) self.shown = false end, SetColorRGB = function() end, SetFrameStrata = function() end })
end)

local function db() return forge.saved("RaidWishlistDB") end
local function text(name) return forge.english(forge.text(name)) end
local function edge(name) return (forge.frame(name):GetBackdrop() or {}).edgeFile end
local function shows(name, file)
    for _, region in ipairs({ forge.frame(name):GetRegions() }) do
        if region:GetObjectType() == "Texture" and region:IsShown() and region:GetTexture() == file then return true end
    end
    return false
end
local function lastChat() return forge.english(forge.chat()[#forge.chat()]) end

-- places: where every visible named frame of the window is.
local function places()
    local out = {}
    local function walk(frame)
        for _, child in ipairs({ frame:GetChildren() }) do
            if child:IsVisible() then
                -- Only the corner's controls move: CLASSIC's border is wider.
                local name = child:GetName()
                if name and name ~= "RaidWishlistResize" and not string.find(name, "^RaidWishlistScale") then
                    out[child:GetName()] = string.format("%.1f %.1f %.1f %.1f", child:GetLeft() or -1,
                        child:GetTop() or -1, child:GetWidth(), child:GetHeight())
                end
                if child.GetChildren then walk(child) end
            end
        end
    end
    walk(RaidWishlistFrame)
    return out
end

test("FR-RW-015 AC-01 without a choice RaidWishlist looks as before", function()
    forge.slash("/wish")
    expect(db().look).toBeNil()
    expect(edge("RaidWishlistFrame")).toBe(FLAT_EDGE)
    expect(edge("RaidWishlistImportOpen")).toBe(FLAT_EDGE)
    expect(shows("RaidWishlistImportOpen", RED)).toBe(false)
    forge.click("RaidWishlistSettingsOpen")
    expect(text("RaidWishlistLook")).toBe("LOOK: FLAT")
    forge.click("RaidWishlistReminderCancel")
end)

test("FR-RW-015 AC-02 SETTINGS switches to Blizzard's textures at once, and back", function()
    forge.click("RaidWishlistSettingsOpen")
    forge.click("RaidWishlistLook")
    expect(db().look).toBe("classic")
    expect(text("RaidWishlistLook")).toBe("LOOK: CLASSIC")
    expect(edge("RaidWishlistFrame")).toBe("Interface\\DialogFrame\\UI-DialogBox-Border")
    expect(shows("RaidWishlistImportOpen", RED)).toBe(true)
    expect(shows("RaidWishlistClose", "Interface\\Buttons\\UI-Panel-MinimizeButton-Up")).toBe(true)
    forge.click("RaidWishlistReminderCancel")      -- CANCEL leaves the look alone
    expect(db().look).toBe("classic")
    expect(shows("RaidWishlistTabwish", "Interface\\OptionsFrame\\UI-OptionsFrame-ActiveTab")).toBe(true)
    expect(shows("RaidWishlistTabraid", "Interface\\OptionsFrame\\UI-OptionsFrame-InActiveTab")).toBe(true)
    expect(shows("RaidWishlistWish1", "Interface\\QuestFrame\\UI-QuestTitleHighlight")).toBe(true)
    forge.slash("/wish look flat")
    expect(db().look).toBeNil()
    expect(edge("RaidWishlistFrame")).toBe(FLAT_EDGE)
    expect(shows("RaidWishlistImportOpen", RED)).toBe(false)
    expect(shows("RaidWishlistWish1", "Interface\\QuestFrame\\UI-QuestTitleHighlight")).toBe(false)
end)

test("FR-RW-015 AC-04 every page fits in both looks with full lists, and nothing moves", function()
    local wl2 = { "WL2;Test;" .. time() .. ";50" }
    for i = 1, 30 do
        table.insert(wl2, (50000 + i) .. ";ms;" .. (i % 2) .. ";" .. i .. ";Ein ziemlich langer Hinweis für Nummer " .. i)
    end
    forge.slash("/wish import")
    RaidWishlistImportText:SetText(table.concat(wl2, "\n"))
    forge.click("RaidWishlistImportButton")
    expect(#db().chars.Test.items).toBe(30)
    local before = {}
    local PAGES = {
        { "wish", function() forge.click("RaidWishlistTabwish") end },
        { "open", function() forge.click("RaidWishlistTabopen") end },
        { "raid", function() forge.click("RaidWishlistTabraid") end },
        { "settings", function() forge.click("RaidWishlistSettingsOpen") end, "RaidWishlistReminderCancel" },
        { "import", function() forge.slash("/wish import") end, "RaidWishlistImportOpen" },
        { "editor", function() forge.slash("/wish edit") end },
    }
    for _, id in ipairs({ "flat", "classic" }) do
        forge.slash("/wish look " .. id)
        for _, page in ipairs(PAGES) do
            page[2]()
            expect({ id, page[1], forge.layoutIssues(RaidWishlistFrame) }).toEqual({ id, page[1], {} })
            local now = places()
            before[page[1]] = before[page[1]] or now
            expect(now).toEqual(before[page[1]])
            forge.sketch("wish-look-" .. id .. "-" .. page[1] .. "-" .. GetLocale(), RaidWishlistFrame)
            if page[3] then forge.click(page[3]) end
        end
        for _, button in ipairs({ RaidWishlistEditorPanel:GetChildren() }) do
            if button:GetObjectType() == "Button" and button:GetText() == forge.L("CANCEL") then forge.click(button) end
        end
    end
    expect(forge.errors()).toEqual({})
end)

test("FR-RW-015 AC-05 the roll prompt is solid in CLASSIC and its texts fit", function()
    forge.slash("/wish look classic")
    forge.raid({ "Lead", "Test" })
    forge.fire("CHAT_MSG_ADDON", "FLLedger", "S;Lead-" .. time() .. ";Lead;Lead-1-4;50001;30;1;", "RAID", "Lead")
    expect("RaidWishlistPrompt").toBeShown()
    local _, _, _, opacity = RaidWishlistPrompt:GetBackdropColor()
    expect(opacity >= 0.95).toBe(true)
    expect(RaidWishlistPrompt:GetBackdrop().bgFile).toBe("Interface\\ChatFrame\\ChatFrameBackground")
    expect(forge.layoutIssues(RaidWishlistPrompt)).toEqual({})
end)

test("FR-RW-015 AC-06 CLASSIC has no window color to pick, and says so", function()
    forge.slash("/wish color")
    expect(ColorPickerFrame.shown).toBe(false)
    expect(lastChat()).toContain("the window color belongs to the FLAT look")
    forge.click("RaidWishlistColor")
    expect(ColorPickerFrame.shown).toBe(false)
    expect(RaidWishlistColor:GetAlpha() < 0.5).toBe(true)
    forge.slash("/wish look pink")
    expect(db().look).toBe("classic")
    expect(lastChat()).toContain("usage: /wish look flat|classic")
end)

test("FR-RW-015 AC-02 the choice is still there after /reload", function()
    forge.reload()
    forge.slash("/wish")
    expect(db().look).toBe("classic")
    expect(edge("RaidWishlistFrame")).toBe("Interface\\DialogFrame\\UI-DialogBox-Border")
    forge.saved("RaidWishlistDB").look = "pink"   -- from a version this one does not know
    forge.reload()
    forge.slash("/wish")
    expect(edge("RaidWishlistFrame")).toBe(FLAT_EDGE)
    expect(forge.errors()).toEqual({})
end)
