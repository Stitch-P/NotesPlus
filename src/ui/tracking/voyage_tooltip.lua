local Tracking = require("src/tracking/model")
local Components = require("src/ui/shared/components")
local Lines = require("src/ui/tracking/voyage_lines")
local Preview = require("src/ui/tracking/ship_preview")

local Tooltip = {}

local function hovered(row, y)
    if #row.progress.ships == 1 then return 1 end
    local plan = row.contentPlan
    if not plan or not plan.voyages or y < plan.progressY then return end
    for index, bottom in ipairs(plan.voyages.bottoms) do
        if y < plan.progressY + bottom then return index end
    end
end

function Tooltip.Prepare(tooltip, row)
    local state = tooltip.voyageParts
    if state and row.previewProgress == row.progress then return state end
    if not state then
        if not tooltip.root then return end
        state = {root = Components.Host(tooltip.root), models = {}}
        state.root.clickthrough, state.root.hidden = true, true
        tooltip.voyageParts = state
    end
    for _, ship in ipairs(row.progress.ships) do
        local model = state.models[ship.slot] or {}
        state.models[ship.slot] = model
        if ship.state then
            local name, gear = Tracking.ShipDetails(ship.slot)
            if Preview.Queue(model, gear) then
                state.loading, state.plans = true, nil
            elseif model.name ~= name then
                state.plans = nil
            end
            model.name = name
        end
    end
    row.previewProgress = row.progress
    return state
end

function Tooltip.Pump(state)
    if not state.loading then return end
    local plan = state.current
    local slot = plan and plan.slot
    if not slot or not state.models[slot].pending then
        slot = nil
        for index, model in pairs(state.models) do
            if model.pending then slot = index break end
        end
    end
    if not slot then state.loading = false return end
    local model = state.models[slot]
    if not Preview.Pump(model, state.root) then return end
    if not model.panel then
        state.plans = nil
    elseif plan and plan.positions[slot] then
        Preview.Place(model, plan.side, 10, plan.positions[slot])
    end
end

local function layout(state, row, selected, width)
    local ships = row.progress.ships
    local font = config.Font.MUSEO_SANS_13PT_REGULAR
    local plan, semantic, top = Lines.New(), {}, 8
    local side = math.min(selected and 160 or 88, math.floor(width * 0.43))
    plan.side, plan.positions = side, {}
    plan.slot = selected and ships[selected].slot
    for i, ship in ipairs(ships) do
        if not selected or i == selected then
            local model = state.models[ship.slot]
            local title = ship.label .. (model.name and " · " .. model.name or "")
            local body = "<col=FFD27F>" .. title .. "</col><br>" .. ship.status
            semantic[#semantic + 1] = body
            if ship.rewards then semantic[#semantic + 1] = ship.rewards end
            local shown = ship.state and (model.pending or model.panel)
            local left = shown and side + 18 or 10
            local startLabel, startIcon = #plan.labels, #plan.icons
            local bottom = Lines.Add(plan, font, left, top, width - left - 10, body, ship.rewardRows)
            local height = bottom - top
            if shown then
                plan.positions[ship.slot] = top + math.max(0, math.floor((height - side) / 2))
                if height < side then
                    local offset = math.floor((side - height) / 2)
                    for j = startLabel + 1, #plan.labels do plan.labels[j].y = plan.labels[j].y + offset end
                    for j = startIcon + 1, #plan.icons do plan.icons[j].y = plan.icons[j].y + offset end
                    bottom = top + side
                end
            end
            top = bottom + 8
        end
    end
    if row.note.text ~= "" then
        local subject = row.note.text:gsub("\r\n", "<br>"):gsub("[\r\n]", "<br>")
        top = Lines.Add(plan, font, 10, top, width - 20, subject) + 8
        semantic[#semantic + 1] = subject
    end
    plan.text, plan.height = table.concat(semantic, "<br>"), top
    return plan
end

function Tooltip.Clear(tooltip)
    local state = tooltip and tooltip.voyageParts
    if not state or state.root.hidden then return end
    state.root.hidden, state.current = true, nil
    tooltip.label.hidden = false
    tooltip.options.text = ""
end

function Tooltip.Set(tooltip, row, y)
    local width = math.min(380, tooltip.parent.width - 12)
    if #row.progress.ships == 0 or width < 160 then return false end
    local state = Tooltip.Prepare(tooltip, row)
    if not state then return false end
    local selected = hovered(row, y)
    if not state.plans or state.note ~= row.note or state.text ~= row.progress.text
        or state.subject ~= row.note.text or state.width ~= width then
        state.plans, state.note, state.text = {}, row.note, row.progress.text
        state.subject, state.width = row.note.text, width
    end
    local plan = state.plans[selected or 0]
    if not plan then
        plan = layout(state, row, selected, width)
        state.plans[selected or 0] = plan
    end
    if state.current == plan then return true end
    for slot, model in pairs(state.models) do
        local top = plan.positions[slot]
        if top then Preview.Place(model, plan.side, 10, top)
        elseif model.panel and not model.panel.hidden then model.panel.hidden = true end
    end
    tooltip.label.hidden = true
    tooltip.options.text = plan.text
    if not state.current or tooltip.width ~= width or tooltip.height ~= plan.height then
        tooltip.width, tooltip.height = width, plan.height
        tooltip.root:SetSize(width, plan.height)
        state.root:SetSize(width, plan.height)
    end
    Lines.Paint(state, state.root, plan, 0, 0, id.Font.MUSEO_SANS_13PT_REGULAR)
    state.current, state.selected = plan, selected
    state.root.hidden = false
    return true
end

return Tooltip
