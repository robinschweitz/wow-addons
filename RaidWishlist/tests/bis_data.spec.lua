-- FR-RW-016 AC-09: every class and spec has its lists, and a list holds only what drops
-- in its raid, size and mode. Which mode an item drops in is not in the catalogue, so
-- what can be told apart here is the version: normal and heroic items of one name have
-- different IDs, and the same size never lists one ID in both parts.
before_load(function() forge.locale("enUS") end)
local SPECS = { DEATHKNIGHT = 3, DRUID = 4, HUNTER = 3, MAGE = 3, PALADIN = 3, PRIEST = 3, ROGUE = 3, SHAMAN = 3,
    WARLOCK = 3, WARRIOR = 3 }
local PARTS = { "pre10", "pre25", "bis10", "bis25" }
local function lists(fn)
    for class, specs in pairs(forge.ns().bisLists) do
        for _, spec in ipairs(specs) do
            for _, part in ipairs(PARTS) do fn(class .. " " .. spec[1] .. " " .. part, spec[part], spec, part) end
        end
    end
end

test("FR-RW-016 AC-09 every class has a list for each of its specs, in both parts and sizes", function()
    local count = {}
    for class, specs in pairs(forge.ns().bisLists) do
        count[class] = #specs
        local trees = {}
        for _, spec in ipairs(specs) do trees[spec.tree] = true end
        expect({ class, trees }).toEqual({ class, { true, true, true } })
    end
    expect(count).toEqual(SPECS)
    local problems = {}
    lists(function(name, list)
        local filled = 0
        for _, items in ipairs(list or {}) do if #items > 0 then filled = filled + 1 end end
        if filled < 10 or #list > #forge.ns().bisSlots then problems[#problems + 1] = name .. " " .. filled end
    end)
    expect(problems).toEqual({})
end)

test("FR-RW-016 AC-09 every item is an epic of ICC, or of RS in the heroic part, and named once per slot", function()
    local records, problems = {}, {}
    for _, entry in ipairs(forge.ns().catalogue) do records[entry[1]] = entry end
    lists(function(name, list, _, part)
        for slot, items in ipairs(list) do
            local seen = {}
            for _, id in ipairs(items) do
                local entry = records[id]
                local raid = entry and entry[2] or ""
                local fits = string.find(raid, "ICC", 1, true)
                    or string.sub(part, 1, 3) == "bis" and string.find(raid, "RS", 1, true)
                if not fits or entry[5] ~= 4 or seen[id] then problems[#problems + 1] = name .. " " .. slot .. ":" .. id end
                seen[id] = true
            end
        end
    end)
    expect(problems).toEqual({})
end)

test("FR-RW-016 AC-09 normal and heroic lists of one size share no item", function()
    local normal, shared = { [10] = {}, [25] = {} }, {}
    local function each(part, fn)
        lists(function(_, list, _, name)
            if name == part then for _, items in ipairs(list) do for _, id in ipairs(items) do fn(id) end end end
        end)
    end
    for _, size in ipairs({ 10, 25 }) do
        each("pre" .. size, function(id) normal[size][id] = true end)
        each("bis" .. size, function(id) if normal[size][id] then shared[#shared + 1] = id end end)
    end
    expect(shared).toEqual({})
end)
