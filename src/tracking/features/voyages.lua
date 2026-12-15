local Config = require("src/tracking/core/config_reader")
local Clock = require("src/tracking/core/game_clock")
local Vars = require("src/tracking/core/vars")

local Voyages = {GROUP = "Voyages", IDLE_MINUTES = 5, options = {}}
Voyages.HINT = "Enable notifications for returns and a reminder after " .. Voyages.IDLE_MINUTES .. " idle minutes."
local ASYNCH_EPOCH_MINUTES = 22000000
local byKey, details = {}, {}

for slot = 0, 4 do
    local option = {
        key = slot == 0 and "ports-fleet" or "ports-ship-" .. slot,
        label = slot == 0 and "All ships" or "Ship " .. slot,
        varName = slot == 0 and "POP_VOYAGES_ASYNCH" or "POP_VOYAGE_" .. slot .. "_ID",
        kind = "voyage", rank = slot + 1, slot = slot, defaultTarget = 1, dynamicTarget = true,
        spriteName = "AIF_POP_ANCHOR_ICON_0",
    }
    Voyages.options[#Voyages.options + 1], byKey[option.key] = option, option
end

function Voyages.info(key)
    return byKey[key]
end

local function text(value)
    if type(value) == "string" and value ~= "" and value ~= "null" then return value end
end

local nonQuantity = {
    ["Experience tome"] = true, ["Story progress"] = true, ["Clue progress"] = true,
    ["Island discovery"] = true, ["Trait removal"] = true,
}

local function rewards(struct, configName)
    local labels, rows = {}, {}
    for index = 1, 3 do
        local prefix = "POP_VOYAGE_REWARD" .. index
        local kind = Config.StructParam(struct, prefix .. "TYPE")
        if kind then
            local name = text(Config.EnumValue("POP_VOYAGE_REWARD_NAMES", kind))
            local amount = Config.StructParam(struct, prefix .. "VALUE")
            if index == 1 and configName:match("^POP_VOYAGE_ZONE%d+_TRAIT_") then
                local trait = amount and Config.EnumValue("POP_TRAIT_LIST", amount)
                local traitName = trait and text(Config.StructParam(trait, "POP_CREW_TRAIT_NAME"))
                name, amount = traitName and "Captain trait · " .. traitName or "Captain trait", nil
            end
            if name then
                local quantity = not nonQuantity[name] and type(amount) == "number" and amount > 0 and Vars.withCommas(amount) or nil
                local icon = Config.EnumValue("POP_VOYAGE_REWARD_ICONS", kind)
                if type(icon) ~= "number" then icon = Config.Field(icon, "id") end
                local at = name == "Chimes" and 1 or #rows + 1
                table.insert(labels, at, quantity and quantity .. " " .. name or name)
                table.insert(rows, at, {name = name, quantity = quantity, sprite = icon and icon >= 0 and icon or nil})
            end
        end
    end
    if #rows > 0 then return table.concat(labels, " · "), rows end
end

local function voyage(value)
    if details[value] then return details[value] end
    local struct = Config.EnumValue("POP_VOYAGE_LIST", value)
    if type(struct) == "number" then struct = Config.Struct(struct) end
    if not struct or Config.StructParam(struct, "POP_VOYAGE_ID") ~= value then return {} end
    local configName = Config.Field(struct, "configName") or ""
    local info = {
        name = text(Config.StructParam(struct, "POP_VOYAGE_NAME")),
        repair = configName:match("^POP_VOYAGE_REPAIRS") ~= nil,
    }
    info.rewards, info.rewardRows = rewards(struct, configName)
    details[value] = info
    return info
end

local function shipCount(read)
    local dock = read("POP_PORT_HOTSPOT_4_ID")
    if dock and dock > 2 then return 4 end
    if dock and dock > 1 then return 3 end
    local tutorial = read("POP_TUTORIAL_PROGRESS")
    if tutorial == 63 then return 2 end
    local owned = read("POP_OWNED")
    if owned == 1 then return 1 end
    if owned == 0 and dock and tutorial then return 0 end
end

function Voyages.shipName(slot, read)
    local parts = {}
    for _, part in ipairs({"PREFIX", "NAME1", "NAME2"}) do
        local value = read("POP_SHIP_" .. slot .. "_" .. part)
        local name = value and Config.EnumValue("POP_SHIP_" .. part, value)
        if type(name) ~= "string" or name == "null" then return nil end
        parts[#parts + 1] = name
    end
    local name = Vars.trim(table.concat(parts))
    if name ~= "Ship" then return text(name) end
end

local function countdown(timer, read)
    if not timer or timer < 1 or timer > 8 then return nil end
    local ending = read("ASYNCH_TASK_" .. timer .. "_END_TIME")
    local now = Clock.Minutes()
    if not ending or ending <= 0 or not now then return nil end
    local left = ASYNCH_EPOCH_MINUTES + ending - now
    if left <= 0 then return "Due soon" end
    return string.format("%dh %02dm", math.floor(left / 60), left % 60)
end

local function shipStatus(slot, read)
    local prefix = "POP_VOYAGE_" .. slot
    local value, done, timer = read(prefix .. "_ID"), read(prefix .. "_DONE"), read(prefix .. "_ASYNCH")
    local ship = {slot = slot, label = "Ship " .. slot, status = "Waiting for ship data"}
    if not value or value < 0 or (done ~= 0 and done ~= 1) then return ship end
    if value == 0 then
        if done ~= 0 or timer ~= 0 then return ship end
        ship.state, ship.status = "ready", "Ready to sail"
        return ship
    end
    local info = voyage(value)
    ship.voyage, ship.rewards, ship.repair = info.name, info.rewards, info.repair
    ship.rewardRows = info.rewardRows
    if done == 1 then
        ship.state, ship.status = "returned", info.repair and "Repaired" or "Returned"
    else
        ship.state = info.repair and "repairing" or "sailing"
        local remaining = countdown(timer, read)
        ship.status = remaining or (info.repair and "Repairing" or "Sailing")
        if info.repair and remaining then ship.status = "Repairs · " .. remaining end
    end
    if info.name and not info.repair then ship.status = info.name .. " · " .. ship.status end
    return ship
end

function Voyages.progress(key, read)
    local option, count = byKey[key], shipCount(read)
    local result = {target = 1, fraction = 0, complete = false, owned = false, statusOnly = true,
        ships = {}, text = "Waiting for Ports data"}
    if not option or not count then return result end
    if count == 0 then result.text = "Player-owned Port not unlocked"; return result end
    if option.slot > count then result.text = "Ship " .. option.slot .. " is locked"; return result end
    local fleet = option.slot == 0
    local lines, counts = {}, {}
    for slot = fleet and 1 or option.slot, fleet and count or option.slot do
        local ship = shipStatus(slot, read)
        result.ships[#result.ships + 1] = ship
        local state = ship.state or "unknown"
        counts[state] = (counts[state] or 0) + 1
        local name = fleet and ship.label or Voyages.shipName(slot, read)
        ship.line = (name and name .. " · " or "") .. ship.status
        lines[#lines + 1] = ship.line
        if ship.rewards then lines[#lines + 1] = ship.rewards end
    end
    if fleet then
        local parts = {}
        for _, state in ipairs({"returned", "ready", "sailing", "repairing", "unknown"}) do
            if counts[state] then parts[#parts + 1] = counts[state] .. " " .. state end
        end
        result.summary = table.concat(parts, " · ")
    end
    result.text = table.concat(lines, "<br>")
    return result
end

function Voyages.clear()
    details = {}
end

return Voyages
