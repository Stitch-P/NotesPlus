-- Archaeology collections and materials, read from the game's own data rather than kept in the plugin.
--
--   Collector rows (the table COLLECTOR_SORAN belongs to): 1 order, 2 name, 6 where they are, 8 their collection log row.
--   Collection log rows: 8 the collection rows that collector takes.
--   Collection rows (table COLLECTION): 5 name, 8 reward lines, 14 the artefacts.
--   COLLECTION_ARCH_RESTORATION_<FACTION> rows (also table COLLECTION): 1 order, 5 faction name, 14 its artefacts.
--   Enum ARCH_MATERIAL_LIST: every material object.
--
-- Each artefact has one variable per collection, COLLECTION_<collection>_<artefact object>, set while it is in that
-- collection, and each collection has COLLECTION_<collection>_COMPLETE. A collection whose artefacts all belong to one
-- faction is filed under that faction; the mixed ones are filed under the game's Miscellaneous faction.

local ConfigReader = require("src/tracking/core/config_reader")
local Vars = require("src/tracking/core/vars")

local ArchaeologySource = {}

local COLLECTOR_SAMPLE = "COLLECTOR_SORAN"
local COLLECTOR_NAME, COLLECTOR_LOCATION, COLLECTOR_LOG = 2, 6, 8
local LOG_COLLECTIONS = 8
local COLLECTION_NAME, COLLECTION_REWARDS, COLLECTION_ITEMS = 5, 8, 14
local FACTION_PREFIX, FACTION_ORDER, FACTION_NAME = "COLLECTION_ARCH_RESTORATION_", 1, 5
local MISCELLANEOUS = "COLLECTION_ARCH_RESTORATION_MISCELLANEOUS"
local MATERIAL_ENUM = "ARCH_MATERIAL_LIST"

local function idOf(value)
    if type(value) == "number" then return value end
    local found = ConfigReader.Field(value, "id")
    return type(found) == "number" and found or nil
end

-- A row from a DBROW column value (the row itself, or its id).
local function rowOf(value)
    if type(value) == "number" then return ConfigReader.Row(value) end
    return value
end

local function upperName(object)
    local name = ConfigReader.Field(object, "configName")
    return type(name) == "string" and name ~= "" and name:upper() or nil
end

local function values(row, column)
    local found = ConfigReader.Column(row, column)
    return found and type(found.values) == "table" and found.values or {}
end

local function text(value)
    return type(value) == "string" and value ~= "" and value or nil
end

-- Artefact object id -> faction name, and the factions in the game's order.
local function factions()
    local byObject, list, misc = {}, {}, nil
    for _, entry in ipairs(ConfigReader.TableRows("COLLECTION")) do
        local rowName = type(entry.name) == "string" and entry.name:upper() or ""
        if rowName:sub(1, #FACTION_PREFIX) == FACTION_PREFIX then
            local name = text(ConfigReader.Value(entry.row, FACTION_NAME))
            if name then
                local order = ConfigReader.Value(entry.row, FACTION_ORDER)
                list[#list + 1] = { name = name, order = type(order) == "number" and order or #list, misc = rowName == MISCELLANEOUS }
                if rowName == MISCELLANEOUS then misc = name end
                for _, object in ipairs(values(entry.row, COLLECTION_ITEMS)) do
                    local objId = idOf(object)
                    if objId then byObject[objId] = name end
                end
            end
        end
    end
    table.sort(list, function(a, b) return a.order < b.order end)
    return byObject, list, misc or "Miscellaneous"
end

local function collectorName(row)
    local name = text(ConfigReader.Value(row, COLLECTOR_NAME)) or ""
    -- "Soran (Emissary of Zaros)" is listed as Soran.
    return (name:gsub("%s*%b()%s*$", ""))
end

local function variableExists(name)
    return Vars.resolveVar(name) ~= nil
end

-- { factions = { { name =, collections = { collection } } } } or nil when the game's data can't be read.
-- collection = { id =, collector =, location =, name =, rewards = { text }, complete = variable,
--                items = { { obj = id, var = variable } } }
function ArchaeologySource.Collections()
    if not ConfigReader.Available() then return nil end
    local sample = ConfigReader.Row(COLLECTOR_SAMPLE)
    local owner = sample and ConfigReader.Field(sample, "ownerDBTable")
    local tableName = owner and upperName(owner)
    if not tableName then return nil end
    local byObject, order, misc = factions()
    if #order == 0 then return nil end

    local collectors = ConfigReader.TableRows(tableName)
    table.sort(collectors, function(a, b)
        local x, y = ConfigReader.Value(a.row, 1), ConfigReader.Value(b.row, 1)
        if type(x) == "number" and type(y) == "number" and x ~= y then return x < y end
        return a.id < b.id
    end)

    local byFaction = {}
    for _, collector in ipairs(collectors) do
        local log = rowOf(ConfigReader.Value(collector.row, COLLECTOR_LOG))
        local who, location = collectorName(collector.row), text(ConfigReader.Value(collector.row, COLLECTOR_LOCATION)) or ""
        for _, value in ipairs(log and values(log, LOG_COLLECTIONS) or {}) do
            local row = rowOf(value)
            local rowName = row and upperName(row)
            local name = row and text(ConfigReader.Value(row, COLLECTION_NAME))
            if rowName and name then
                local collection = { id = (rowName:lower():gsub("^collection_", "")), collector = who, location = location,
                    name = name, rewards = {}, complete = rowName .. "_COMPLETE", items = {} }
                for _, reward in ipairs(values(row, COLLECTION_REWARDS)) do
                    if text(reward) then collection.rewards[#collection.rewards + 1] = reward end
                end
                local faction
                for _, object in ipairs(values(row, COLLECTION_ITEMS)) do
                    local objId = idOf(object)
                    local objName = upperName(object) or (objId and upperName(ConfigReader.Config("Obj", objId)))
                    local variable = objName and (rowName .. "_" .. objName)
                    if objId and variable and variableExists(variable) then
                        collection.items[#collection.items + 1] = { obj = objId, var = variable }
                        local of = byObject[objId] or misc
                        if faction == nil then faction = of elseif faction ~= of then faction = misc end
                    end
                end
                if #collection.items > 0 then
                    faction = faction or misc
                    byFaction[faction] = byFaction[faction] or {}
                    local list = byFaction[faction]
                    list[#list + 1] = collection
                end
            end
        end
    end

    local result = {}
    for _, faction in ipairs(order) do
        if byFaction[faction.name] then result[#result + 1] = { name = faction.name, collections = byFaction[faction.name] } end
    end
    if #result == 0 then return nil end
    return { factions = result }
end

-- Every Archaeology material object id, in the game's order, or nil.
function ArchaeologySource.Materials()
    if not ConfigReader.Available() then return nil end
    local list = {}
    for _, pair in ipairs(ConfigReader.EnumPairs(MATERIAL_ENUM)) do
        local objId = idOf(pair[2])
        if objId and objId >= 0 then list[#list + 1] = objId end
    end
    return #list > 0 and list or nil
end

return ArchaeologySource
