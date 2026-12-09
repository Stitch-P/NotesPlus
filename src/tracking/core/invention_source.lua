-- Invention materials, perks and research blueprints, read from the game's own tables. Nothing here is kept in the plugin.
--
--   INVENT_MATERIAL_TABLE:  2 name, 3 flavour text, 4 what produces it, 5/6 sprite (whichever column is typed SPRITE),
--                           8 rarity (1 junk, 2 parts, 3+ components, 5 ancient components),
--                           11 / 12 / 13 weapon / armour / tool perks as { perk, base, roll } triples.
--                           The material's count lives in the variable named after its row (INVENT_MATERIAL_<NAME>).
--   INVENT_PERK_TABLE:      1 perk number (what the material triples point at), 2 name, 3 sprite.
--   INVENT_BLUEPRINT_TABLE: 1 blueprint number, 2 name, 4 description, 6 sprite, 8 the kind of research.
--                           Unlocked when bit (number % 32) of INVENT_BLUEPRINT_UNLOCKED_<number // 32> is set.

local ConfigReader = require("src/tracking/core/config_reader")

local InventionSource = {}

local MATERIAL_NAME, MATERIAL_FLAVOUR, MATERIAL_SOURCES, MATERIAL_RARITY = 2, 3, 4, 8
local MATERIAL_SPRITE_COLUMNS = { 5, 6 }
local MATERIAL_PERKS = { weapon = 11, armour = 12, tool = 13 }
local RARITY_PARTS_MAX, RARITY_ANCIENT = 2, 5
local PERK_INDEX, PERK_NAME, PERK_SPRITE = 1, 2, 3
local BLUEPRINT_INDEX, BLUEPRINT_NAME, BLUEPRINT_DETAILS, BLUEPRINT_SPRITE, BLUEPRINT_KIND = 1, 2, 4, 6, 8

-- The game's kinds of research (blueprint column 8), in the order the groups are listed.
local RESEARCH_KINDS = { [1] = "Components", [2] = "Devices", [3] = "Machines", [0] = "Upgrades" }
local RESEARCH_GROUPS = { "Devices", "Machines", "Upgrades", "Components" }

local function text(value)
    return type(value) == "string" and value ~= "" and value or nil
end

local function resolvable(varName)
    local ok, Vars = pcall(require, "src/tracking/core/vars")
    if not ok then return true end
    local found, entry = pcall(Vars.resolveVar, varName)
    return found and entry ~= nil
end

-- The first value of whichever of these columns is typed SPRITE.
local function spriteIn(row, columns)
    local wanted = ConfigReader.Field(ValueType, "SPRITE")
    if wanted == nil then return nil end
    for _, index in ipairs(columns) do
        local column = ConfigReader.Column(row, index)
        if column and column.count > 0 and column.types[1] == wanted and type(column.values[1]) == "number"
            and column.values[1] > 0 then
            return column.values[1]
        end
    end
end

-- Perk number -> { name =, sprite = }.
local function perkTable()
    local perks = {}
    for _, entry in ipairs(ConfigReader.TableRows("INVENT_PERK_TABLE")) do
        local index, name = ConfigReader.Value(entry.row, PERK_INDEX), text(ConfigReader.Value(entry.row, PERK_NAME))
        if type(index) == "number" and name then perks[index] = { name = name, sprite = spriteIn(entry.row, { PERK_SPRITE }) } end
    end
    return perks
end

-- { weapon = { names }, armour = ..., tool = ..., ancient = bool, sprites = { name -> sprite id } } for one material row.
local function materialPerks(row, perks, ancient)
    local result, sprites = { ancient = ancient or nil }, {}
    for slot, index in pairs(MATERIAL_PERKS) do
        local column = ConfigReader.Column(row, index)
        local values = column and column.values or {}
        local names, seen = {}, {}
        for position = 1, #values, 3 do
            local perk = perks[values[position]]
            if perk and not seen[perk.name] then
                seen[perk.name] = true
                names[#names + 1] = perk.name
                sprites[perk.name] = perk.sprite
            end
        end
        if #names > 0 then
            table.sort(names)
            result[slot] = names
        end
    end
    result.sprites = sprites
    return result
end

local function loadMaterials(perks)
    local components, parts, perksByMaterial = {}, {}, {}
    for _, entry in ipairs(ConfigReader.TableRows("INVENT_MATERIAL_TABLE")) do
        local varName = entry.name and entry.name:upper()
        local name = text(ConfigReader.Value(entry.row, MATERIAL_NAME))
        if varName and name and resolvable(varName) then
            local rarity = ConfigReader.Value(entry.row, MATERIAL_RARITY)
            local sprite = spriteIn(entry.row, MATERIAL_SPRITE_COLUMNS)
            local item = { name, varName, sprite and ("#" .. sprite) or nil, text(ConfigReader.Value(entry.row, MATERIAL_FLAVOUR)) or "",
                text(ConfigReader.Value(entry.row, MATERIAL_SOURCES)) }
            local list = type(rarity) == "number" and rarity <= RARITY_PARTS_MAX and parts or components
            list[#list + 1] = item
            perksByMaterial[varName] = materialPerks(entry.row, perks, rarity == RARITY_ANCIENT)
        end
    end
    local byName = function(a, b) return a[1]:lower() < b[1]:lower() end
    table.sort(components, byName)
    table.sort(parts, byName)
    return components, parts, perksByMaterial
end

local function loadBlueprints()
    local devices = {}
    for _, entry in ipairs(ConfigReader.TableRows("INVENT_BLUEPRINT_TABLE")) do
        local row = entry.row
        local index, name = ConfigReader.Value(row, BLUEPRINT_INDEX), text(ConfigReader.Value(row, BLUEPRINT_NAME))
        local group = RESEARCH_KINDS[ConfigReader.Value(row, BLUEPRINT_KIND)]
        if type(index) == "number" and name and group then
            devices[group] = devices[group] or {}
            local list = devices[group]
            list[#list + 1] = { name, index, spriteIn(row, { BLUEPRINT_SPRITE }), text(ConfigReader.Value(row, BLUEPRINT_DETAILS)) or "" }
        end
    end
    return devices
end

-- { COMPONENTS, PARTS, DEVICES, RESEARCH_GROUPS, PERKS } or nil while the game's tables can't be read.
--   COMPONENTS / PARTS: { name, variable, sprite ("#id"), flavour, sources }
--   DEVICES[group]:     { name, blueprint number, sprite id, description }
--   PERKS[variable]:    { weapon = { names }, armour = ..., tool = ..., ancient = bool, sprites = { name -> sprite id } }
function InventionSource.Load()
    if not ConfigReader.Available() then return nil end
    local perks = perkTable()
    if next(perks) == nil then return nil end
    local components, parts, perksByMaterial = loadMaterials(perks)
    local devices = loadBlueprints()
    if #components == 0 or next(devices) == nil then return nil end
    return { COMPONENTS = components, PARTS = parts, DEVICES = devices, RESEARCH_GROUPS = RESEARCH_GROUPS,
        PERKS = perksByMaterial }
end

return InventionSource
