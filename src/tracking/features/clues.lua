-- The Clues type: outfit pieces and completion counters.
local constants_m = require("src/tracking/constants")
local categoryIndex = constants_m.categoryIndex
local objects_m = require("src/tracking/core/objects")
local objectDisplayName = objects_m.objectDisplayName
local vars_m = require("src/tracking/core/vars")
local readEntry, resolveVar = vars_m.readEntry, vars_m.resolveVar
local data_m = require("src/tracking/data/clues")
local ITEM_OBJECT_OVERRIDES = data_m.ITEM_OBJECT_OVERRIDES
local CURRENCY_VAR, GLOBETROTTER, CLUE_TIERS = data_m.CURRENCY_VAR, data_m.GLOBETROTTER, data_m.CLUE_TIERS
local SHOP_UNLOCKS = data_m.SHOP_UNLOCKS
local GROUP_COUNTERS, GROUP_GLOBETROTTER = data_m.GROUP_COUNTERS, data_m.GROUP_GLOBETROTTER
local LEGACY_GROUPS = data_m.LEGACY_GROUPS
local ClueSource = require("src/tracking/core/clue_source")

-- The Clues type
local Clues = {
    type = categoryIndex("Clues"),
    currencyVar = CURRENCY_VAR,
    selected = 1,
    pieces = GLOBETROTTER,
    tiers = CLUE_TIERS,
}

-- Clue reward items, read from the game's clue scroll collection pages: one section per clue tier (General, Easy,
-- Medium, Hard, Elite, Master), named as the game names the page. An item that more than one tier can give is listed
-- in each of them. Only items with an item log counter (ITEMLOG_ITEM_<object>) are offered. Empty until the game's
-- data can be read; the next call tries again.
local itemCache, pageNames, isPage
function Clues.items()
    if itemCache then return itemCache end
    local ok, pages = pcall(ClueSource.RewardPages)
    if not ok or not pages then return {} end
    local reverse = {}
    for name, objName in pairs(ITEM_OBJECT_OVERRIDES) do reverse[objName] = name end
    local items, byName, names, pageSet = {}, {}, {}, {}
    for _, page in ipairs(pages) do
        names[#names + 1], pageSet[page.name] = page.name, true
        for _, entry in ipairs(page.items) do
            local name = reverse[entry.name] or entry.name
            local item = byName[name]
            if not item then
                local var = "ITEMLOG_ITEM_" .. name
                if resolveVar(var) then
                    local label = objectDisplayName(entry.obj)
                    if not label then
                        label = name:gsub("^TRAIL%d*_", ""):gsub("_", " "):lower()
                        label = label:sub(1, 1):upper() .. label:sub(2)
                    end
                    item = { name = name, obj = entry.obj, label = label, var = var, groups = {} }
                    byName[name], items[#items + 1] = item, item
                end
            end
            if item and item.groups[#item.groups] ~= page.name then item.groups[#item.groups + 1] = page.name end
        end
    end
    if #items == 0 then return {} end
    -- The first tier listed is the item's home section, used when the section isn't known.
    for _, item in ipairs(items) do item.group = item.groups[1] end
    Clues.itemsFromGame = true
    itemCache, pageNames, isPage = items, names, pageSet
    return items
end

-- Reward shop details come from the shop struct
local function shopParam(struct, paramName)
    local ok, value = pcall(function()
        local param = config.Param[paramName]
        if not param then return nil end
        if struct.HasParam and not struct:HasParam(param) then return nil end
        return struct:GetParamValue(param)
    end)
    if ok then return value end
    return nil
end

local function shopStruct(unlock)
    local base = unlock.owned:gsub("_OWNED$", ""):gsub("_UNLOCKED$", "")
    local tries = { base .. "_SHOP" }
    for _, name in ipairs(unlock.structs or {}) do tries[#tries + 1] = name end
    for _, name in ipairs(tries) do
        local ok, struct = pcall(function() return config.Struct[name] end)
        if ok and struct then
            do
                local label = shopParam(struct, "REWARDSHOP_ITEM_NAME")
                local cost = shopParam(struct, "REWARDSHOP_COST")
                if type(label) ~= "string" or label == "" then label = nil end
                if type(cost) ~= "number" or cost <= 0 then cost = nil end
                local sold = shopParam(struct, "REWARDSHOP_OBJ")
                if type(sold) ~= "number" or sold < 0 then sold = nil end
                if label or cost then return { label = label, cost = cost, obj = sold } end
            end
        end
    end
    return nil
end

local shopCache
function Clues.shopUnlocks()
    if shopCache then return shopCache end
    local list = {}
    local byOwned = {}
    for _, unlock in ipairs(SHOP_UNLOCKS) do
        local found = shopStruct(unlock)
        local row = {
            name = found and found.label or unlock.name,
            obj = found and found.obj or unlock.obj, owned = unlock.owned, cost = found and found.cost,
            fromStruct = found and found.label ~= nil,
        }
        list[#list + 1] = row
        byOwned[unlock.owned] = row
    end
    -- The game's own shop list: refresh the Globetrotter prices and add one-off unlocks we don't know yet.
    local okShop, entries = pcall(function() return require("src/tracking/core/clue_source").ShopEntries() end)
    if okShop and entries then
        local knownOwned, knownObj, titleObj = {}, {}, {}
        for _, piece in ipairs(Clues.pieces) do knownOwned[piece.owned] = true; if piece.obj then knownObj[piece.obj] = piece end end
        for _, unlock in ipairs(SHOP_UNLOCKS) do knownOwned[unlock.owned] = true; if unlock.obj then titleObj[unlock.obj] = true end end
        local names = {}
        for _, row in ipairs(list) do names[row.name:lower()] = true end
        for _, piece in ipairs(Clues.pieces) do names[(piece.name or ""):lower()] = true end
        for _, entry in ipairs(entries) do
            local charge = entry.struct:find("CHARGE", 1, true) ~= nil
            local piece = entry.obj and knownObj[entry.obj]
            if piece and not charge and not entry.multi then
                piece.cost = entry.cost
            elseif entry.struct ~= "TRAIL17_PET_SHOP" then
                local base = entry.struct:gsub("_SHOP$", "")
                local owned
                if not entry.multi and not charge then
                    for _, candidate in ipairs({ base .. "_OWNED", base .. "_UNLOCKED", base }) do
                        if knownOwned[candidate] then
                            -- Already listed: the game's shop struct is the source of its name and price.
                            local row = byOwned[candidate]
                            if row then
                                row.name = entry.label
                                row.cost = entry.cost
                                row.obj = entry.obj or row.obj
                            end
                            owned = false
                            break
                        end
                        if not owned and resolveVar(candidate) then owned = candidate end
                    end
                end
                if owned then
                    knownOwned[owned] = true
                    list[#list + 1] = { name = entry.label, obj = entry.obj, sprite = entry.sprite, owned = owned, cost = entry.cost, fromGame = true }
                    byOwned[owned] = list[#list]
                    names[entry.label:lower()] = true
                    Clues.newShopUnlocks = (Clues.newShopUnlocks or 0) + 1
                elseif owned == nil and not names[entry.label:lower()] then
                    -- Charges, clue scrolls, skip tickets, rerolls and anything else you can buy again: tracked as points towards the price.
                    names[entry.label:lower()] = true
                    list[#list + 1] = { name = entry.label, obj = entry.obj, sprite = entry.sprite, key = "shop:" .. entry.struct, cost = entry.cost, fromGame = true }
                    Clues.newShopUnlocks = (Clues.newShopUnlocks or 0) + 1
                end
            end
        end
        Clues.shopFromGame = true
    end
    shopCache = list
    return list
end

-- Where the lists came from, and how much the game added: for the probe log.
function Clues.source()
    Clues.items()
    Clues.shopUnlocks()
    return (Clues.itemsFromGame and "game" or "unavailable"), (Clues.shopFromGame and "game" or "snapshot"),
        #Clues.items(), Clues.newShopUnlocks or 0
end

-- Section names for the dropdown that sits above the Track list: the counters, then the reward items by clue tier.
-- The reward shop lives under Unlocks (Clues > Reward Shop), so it isn't a section here.
function Clues.groups()
    Clues.items()
    local list = { { name = GROUP_COUNTERS } }
    for _, name in ipairs(pageNames or {}) do list[#list + 1] = { name = name } end
    return list
end

-- Where the reward shop is offered: the Unlocks type, category "Clues", section "Reward Shop".
Clues.SHOP_CATEGORY = "Clues"
Clues.SHOP_SECTION = "Reward Shop"
Clues.SHOP_GROUP = GROUP_GLOBETROTTER

-- True when a saved note was made for the reward shop back when it was a section of the Clues type.
function Clues.isShopNote(saved)
    if type(saved) ~= "table" or saved.category ~= "Clues" then return false end
    if saved.group == GROUP_GLOBETROTTER then return true end
    local first = type(saved.items) == "table" and saved.items[1] or saved
    if type(first) ~= "table" or saved.group ~= nil and first ~= saved then return false end
    local key = first.key or first.ownedVar
    local option = type(key) == "string" and Clues.collectionOption(nil, key)
    return option ~= nil and option ~= false and option.kind == "piece"
end

-- The header picture of a clue reward page: its tier's sealed clue scroll ("Master clue rewards"), "general" for the
-- General page (which wears the Clues icon), or nil for anything else.
function Clues.pageIcon(group)
    local name = type(group) == "table" and group.name or group
    local tier = type(name) == "string" and name:lower():match("^(%a+) clue rewards$")
    if tier == "general" then return "general" end
    for _, entry in ipairs(CLUE_TIERS) do
        if tier and entry.name:lower() == tier and type(entry.obj) == "number" and entry.obj >= 0 then return entry.obj end
    end
    return nil
end

function Clues.isCollectionGroup(group)
    local name = type(group) == "table" and group.name or group
    if name == nil or name == GROUP_COUNTERS then return false end
    if name == GROUP_GLOBETROTTER or LEGACY_GROUPS[name] then return true end
    Clues.items()
    return isPage ~= nil and isPage[name] == true
end

function Clues.sorted()
    local list = {}
    Clues.shopUnlocks()
    for _, item in ipairs(Clues.items()) do
        for index, group in ipairs(item.groups) do
            list[#list + 1] = { kind = "item", item = item, obj = item.obj, var = item.var, label = item.label, group = group,
                duplicate = index > 1 or nil }
        end
    end
    for _, piece in ipairs(Clues.pieces) do
        list[#list + 1] = { kind = "piece", piece = piece, label = objectDisplayName(piece.obj) or piece.name, group = GROUP_GLOBETROTTER }
    end
    for _, unlock in ipairs(Clues.shopUnlocks()) do
        list[#list + 1] = { kind = "piece", piece = unlock, label = unlock.name, group = GROUP_GLOBETROTTER }
    end
    local allVars = {}
    for _, tier in ipairs(Clues.tiers) do allVars[#allVars + 1] = tier.var end
    local function addCounter(name, vars, obj, totalOnly, noun)
        noun = noun or " clues"
        if not totalOnly then
            list[#list + 1] = { kind = "clues", mode = "individual", vars = vars, obj = obj, group = GROUP_COUNTERS,
                label = name .. noun .. ": Individual completions" }
        end
        list[#list + 1] = { kind = "clues", mode = "total", vars = vars, obj = obj, group = GROUP_COUNTERS,
            label = name .. noun .. ": Total completions" }
    end
    for _, tier in ipairs(Clues.tiers) do addCounter(tier.name, { tier.var }, tier.obj) end
    addCounter("All", allVars, nil, true)
    -- Tetracompasses restored through Archaeology count like a tier, but are not part of the "All" total.
    addCounter("Tetracompass", { "ARCH_RESTORATION_TETRACOMPASS" }, id.Obj.ARCH_TETRACOMPASS_POWERED, false, "")
    table.sort(list, function(a, b)
        local x, y = a.label:lower(), b.label:lower()
        if x ~= y then return x < y end
        return false
    end)
    return list
end

local collectionOptions, collectionOptionsByKey
function Clues.collectionOption(group, key)
    local name = type(group) == "table" and group.name or group
    if type(key) ~= "string" or name ~= nil and not Clues.isCollectionGroup(name) then return nil end
    if not collectionOptions then
        if #Clues.items() == 0 then return nil end
        collectionOptions, collectionOptionsByKey = {}, {}
        for _, option in ipairs(Clues.sorted()) do
            if option.kind == "item" or option.kind == "piece" then
                local options = collectionOptions[option.group]
                if not options then options = {}; collectionOptions[option.group] = options end
                local optionKey = option.piece and (option.piece.owned or option.piece.key) or option.var
                options[optionKey] = option
                collectionOptionsByKey[optionKey] = collectionOptionsByKey[optionKey] or option
            end
        end
    end
    -- Notes saved before the items were split by clue tier name one of the old sections: find their items by key.
    if name == nil or LEGACY_GROUPS[name] then return collectionOptionsByKey[key] end
    return collectionOptions[name] and collectionOptions[name][key]
end

-- Sum of the given variables, or nil when any can't be read (yet).
function Clues.sumVars(names, cache)
    local total = 0
    for _, name in ipairs(names) do
        local entry = cache and cache[name]
        if not entry then
            entry = resolveVar(name)
            if cache then cache[name] = entry end
        end
        local value = readEntry(entry)
        if not value then return nil end
        total = total + value
    end
    return total
end

return {
    Clues = Clues,
}