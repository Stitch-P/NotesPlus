local Components = require("src/ui/shared/components")
local Tracking = require("src/tracking/model")
local Preview = require("src/ui/tracking/ship_preview")

local ShipRow = {}
ShipRow.__index = ShipRow

function ShipRow.new(parent)
    local root = Components.New(ui.Layer, parent)
    root.clickthrough, root.hidden = true, true
    return setmetatable({root = root, models = {}}, ShipRow)
end

local function newCell(parent)
    local icon = Components.New(ui.Sprite, parent)
    icon.spriteID, icon.clickthrough = id.Sprite.AIF_POP_ANCHOR_ICON_0, true
    local label = prettyui.Text.new(parent, Components.Options({text = "", width = 1, height = 20,
        font = id.Font.MUSEO_SANS_13PT_REGULAR, colour = 0xE7D7B0FF,
        shadowed = true, alignHorizontal = ui.AlignMode.CENTRE}))
    label.clickthrough = true
    return {icon = icon, label = label}
end

function ShipRow:Apply(ships, fleet)
    local changed = not self.ships or #ships ~= #self.ships or self.fleet ~= fleet
    for index, ship in ipairs(ships) do
        local cell = self.models[ship.slot]
        if not cell then
            cell = newCell(self.root)
            self.models[ship.slot] = cell
        end
        if cell.index ~= index or cell.available ~= (ship.state ~= nil) then changed = true end
        cell.index, cell.available = index, ship.state ~= nil
        if cell.available then
            local _, gear = Tracking.ShipDetails(ship.slot)
            if Preview.Queue(cell, gear) then changed = true end
        end
    end
    self.ships, self.fleet = ships, fleet
    if not changed then return false end
    for slot, cell in pairs(self.models) do
        local ship = ships[cell.index]
        if not ship or ship.slot ~= slot then
            cell.index = nil
            cell.icon.hidden, cell.label.hidden = true, true
            if cell.panel then cell.panel.hidden = true end
        end
    end
    self.loading = true
    return true
end

local function showCell(cell, side)
    local ready = cell.available and cell.panel and not cell.pending
    cell.icon.hidden = ready == true
    if ready then Preview.Place(cell, side, cell.left, 0)
    elseif cell.panel then cell.panel.hidden = true end
end

function ShipRow:SetBounds(x, y, width)
    local count = #self.ships
    local gap = math.min(16, math.floor(width / (count * 8)))
    local side = math.min(self.fleet and 140 or 160, math.max(1, math.floor((width - gap * (count - 1)) / count)))
    local height = side + (self.fleet and 20 or 0)
    self.side, self.y = side, y
    self.root:SetPos(x, y)
    self.root:SetSize(width, height)
    for i, ship in ipairs(self.ships) do
        local cell = self.models[ship.slot]
        cell.left = (i - 1) * (side + gap)
        local size = math.min(side, 32)
        local inset = math.floor((side - size) / 2)
        cell.icon:SetPos(cell.left + inset, inset)
        cell.icon:SetSize(size, size)
        cell.label.hidden = not self.fleet
        if self.fleet then
            cell.label.content = side >= 56 and ship.label or tostring(ship.slot)
            cell.label:SetPos(cell.left, side)
            cell.label:SetSize(side, 20)
        end
        showCell(cell, side)
    end
    self.root.hidden = false
    return height
end

function ShipRow:Clip(offset, height)
    local top = self.y + offset
    self.root.hidden = top + self.side <= 0 or top >= height
end

function ShipRow:Tick()
    if not self.loading or self.root.hidden then return end
    for _, ship in ipairs(self.ships) do
        local cell = self.models[ship.slot]
        if cell.available and cell.pending then
            if Preview.Pump(cell, self.root) then showCell(cell, self.side) end
            return
        end
    end
    self.loading = false
end

function ShipRow:Destroy(detached)
    if not detached then self.root:Destroy() end
    self.root, self.models, self.ships = nil, nil, nil
end

return ShipRow
