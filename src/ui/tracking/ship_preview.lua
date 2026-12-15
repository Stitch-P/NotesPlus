local Config = require("src/tracking/core/config_reader")
local Components = require("src/ui/shared/components")

local Preview = {}
local SCALE = 1 / 16
local PARTS_PER_TICK = 2
local hull = {5120, -1792, 1792, -4096}
local helm = {3840, -1792, 2304, -4608}
local figurehead = {5376, -4608}
local cannonSlots = {{512, 3328}, {-512, 3328}, {1024, 256}, {-1024, 256}}
local cargoSlots = {{0, 3072}, {512, 1280}, {-512, 1280}, {512, -1792}}

local function upgrade(group, value)
    if value == nil then return end
    local struct = Config.EnumValue(group, value)
    if Config.StructParam(struct, "POP_SHIP_UPGRADE_ID") == value then return struct end
end

local function deck(value)
    local item = upgrade("POP_SHIP_DECKS", value)
    if not item then return end
    return {
        mast = Config.StructParam(item, "POP_SHIP_UPGRADE_LOC1"),
        priority = Config.StructParam(item, "POP_SHIP_MAST_PRIORITY") or 0,
        goods = Config.StructParam(item, "POP_SHIP_UPGRADE_GOODS") or 0,
        cannons = Config.StructParam(item, "POP_SHIP_UPGRADE_CANNONS") or 0,
    }
end

local function collect(parts, gear)
    local function add(loc, x, y, z)
        if type(loc) == "number" or type(loc) == "string" then loc = Config.Config("Loc", loc) end
        if not loc then return false end
        local ids = loc:GetModelIDs(LocShapeType.CENTREPIECE_STRAIGHT)
        if not ids or not next(ids) then return false end
        for _, modelID in pairs(ids) do
            if modelID < 0 then return false end
            parts[#parts + 1] = {id = modelID, x = x, y = y, z = z}
        end
        return true
    end
    local function section(group, value, offsets)
        local item = upgrade(group, value)
        if not item then return false end
        for index, z in ipairs(offsets) do
            if not add(Config.StructParam(item, "POP_SHIP_UPGRADE_LOC" .. index), 0, 0, z) then return false end
        end
        return true
    end
    local first, second = deck(gear.DECK1), deck(gear.DECK2)
    if not first or not second then return false end
    if second.priority > first.priority or second.priority == first.priority and gear.DECK2 > gear.DECK1 then
        first, second = second, first
    end
    if not section("POP_SHIP_HULLS", gear.HULL, hull)
        or not section("POP_SHIP_RUDDERS", gear.RUDDER, helm)
        or not section("POP_SHIP_RAMS", gear.RAM, figurehead)
        or not add(first.mast, 0, 736, 0) or not add("POP_MAST_RIGGING", 0, 736, 0) then return false end

    local function fittings(suffix, slots, count)
        for index, letter in ipairs({"A", "B", "C", "D"}) do
            if index > count then break end
            local position = slots[index]
            if not add("POP_SHIP_DECK_" .. letter .. "_" .. suffix, position[1], 0, position[2]) then return false end
        end
        return true
    end
    local cannons = math.max(first.cannons, second.cannons)
    local goods = math.max(first.goods, second.goods)
    if cannons > 0 then
        local count = cannons == 1 and 1 or cannons <= 3 and 2 or cannons == 4 and 3 or 4
        if not fittings("CANNON", cannonSlots, count) then return false end
    end
    if goods > 0 then
        local cargo = goods <= 2 and "FOOD" or goods <= 4 and "RICHES" or "EXOTIC"
        local small = goods == 1 or goods == 3 or goods == 5
        if not fittings("CARGO_" .. cargo, cargoSlots, small and 2 or 4) then return false end
    end
    return true
end

function Preview.Queue(state, gear)
    local key = table.concat({gear.HULL or "-", gear.DECK1 or "-", gear.DECK2 or "-",
        gear.RUDDER or "-", gear.RAM or "-"}, ":")
    if state.key == key then return false end
    if state.panel then state.panel:Destroy() end
    state.key, state.panel, state.side, state.y = key, nil, nil, nil
    state.pending = {gear = gear, parts = {}, index = 1}
    return true
end

local function advance(state, parent)
    local job = state.pending
    if not state.panel then
        if not collect(job.parts, job.gear) then return false end
        state.panel = Components.New(ui.ModelGroup, parent)
        state.panel.hidden, state.panel.clickthrough = true, true
        state.panel:SetSize(160, 160)
    end
    local panel = state.panel
    for i = job.index, math.min(#job.parts, job.index + PARTS_PER_TICK - 1) do
        local part = job.parts[i]
        local model = Components.New(ui.Model, panel)
        model:SetSize(0, 0, 1, 1)
        model.clickthrough, model.animID = true, -1
        model:SetModel(ui.ModelType.MODEL, part.id)
        if model.modelID1 ~= part.id or model.modelType ~= ui.ModelType.MODEL then return false end
        model:SetTransform(Vector3.new(part.x * SCALE, part.y * SCALE, part.z * SCALE),
            Vector3.new(0, 0, 0), Vector3.new(SCALE, SCALE, SCALE), 0)
        job.index = i + 1
    end
    if job.index <= #job.parts then return end
    local camera = (ui.ModelCamera or ui.ModelCameraInfo).new()
    camera.clearColour = Vector4.new(0, 0, 0, 0)
    camera.useLookAt = true
    camera:SetLookAt(Vector3.new(-138, 325, 25), 0)
    camera:SetPosition(Vector3.new(1631, 1009, 926), 0)
    camera:SetFOV(math.deg(2 * math.atan(1160 / 4200)), 0)
    camera:SetClipPlanes(1200, 3000)
    return panel:SwitchCamera(panel:AddCamera(camera), ui.ModelCameraTransition.NONE, -1, 0) == true
end

function Preview.Pump(state, parent)
    local ok, ready = pcall(advance, state, parent)
    if ok and ready == nil then return end
    state.pending = nil
    if not ok or not ready then
        if state.panel then state.panel:Destroy() end
        state.panel = nil
    end
    return true
end

function Preview.Place(state, side, x, y)
    if state.pending or not state.panel then return end
    if state.side ~= side then
        state.panel:SetSize(side, side)
        state.side = side
    end
    if state.x ~= x or state.y ~= y then
        state.panel:SetPos(x, y)
        state.x, state.y = x, y
    end
    if state.panel.hidden then state.panel.hidden = false end
end

return Preview
