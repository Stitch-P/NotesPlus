local Components = require("src/ui/shared/components")

local Lines = {}

local function height(font, text, width)
    local _, count = font:GetStringHeightAndLineCount(text, width, font.baseline, false, false, false)
    return math.max(1, count) * font.baseline
end

function Lines.New()
    return {labels = {}, icons = {}, bottoms = {}}
end

function Lines.Add(plan, font, x, y, width, text, rewards)
    local baseline = font.baseline
    local function measure(value)
        return math.ceil(font:GetStringWidth(value, true)) + 1
    end
    local function label(value, left, top, available)
        local h = height(font, value, available)
        plan.labels[#plan.labels + 1] = {text = value, x = x + left, y = top, width = available, height = h + 2}
        return h
    end
    y = y + label(text, 0, y, width)
    if not rewards then return y end

    local cursor, lineHeight = 0, baseline
    local size = math.min(20, baseline, math.floor(width / 4))
    local gap = measure(" · ")
    for _, reward in ipairs(rewards) do
        local amount = reward.quantity
        local amountWidth = amount and measure(amount) + 3 or 0
        local iconWidth = reward.sprite and size + 3 or 0
        local name = reward.name
        if amountWidth + iconWidth + measure(name) > width and amount then
            name, amount, amountWidth = amount .. " " .. name, nil, 0
        end
        if cursor > 0 then
            if cursor + gap + amountWidth + iconWidth + measure(name) > width then
                cursor, y, lineHeight = 0, y + lineHeight, baseline
            else
                label(" · ", cursor, y, gap)
                cursor = cursor + gap
            end
        end
        if amount then
            label(amount, cursor, y, amountWidth)
            cursor = cursor + amountWidth
        end
        if reward.sprite and size > 0 and cursor + iconWidth < width then
            plan.icons[#plan.icons + 1] = {sprite = reward.sprite, x = x + cursor,
                y = y + math.floor((baseline - size) / 2) + 1, size = size}
            cursor = cursor + iconWidth
        end
        local available = math.max(1, math.min(width - cursor, measure(name)))
        lineHeight = math.max(lineHeight, label(name, cursor, y, available))
        cursor = cursor + available
    end
    return y + lineHeight
end

function Lines.Note(ships, font, width)
    local plan, y = Lines.New(), 0
    for i, ship in ipairs(ships) do
        y = Lines.Add(plan, font, 0, y, width, ship.line, ship.rewardRows)
        plan.bottoms[i] = y
    end
    plan.height = y + 2
    return plan
end

function Lines.Paint(owner, parent, plan, x, y, font)
    local state = owner.voyageLines
    if not plan then
        if state then state.root.hidden = true end
        return
    end
    if not state then
        state = {root = Components.Host(parent), labels = {}, icons = {}}
        state.root.clickthrough = true
        owner.voyageLines = state
    end
    if state.root.hidden then state.root.hidden = false end
    if state.x ~= x or state.y ~= y then
        state.root:SetPos(x, y)
        state.root:SetSize(-x, -y, 1, 1)
        state.x, state.y = x, y
    end
    local previous = state.plan
    if previous == plan and state.font == font then return end
    for i, part in ipairs(plan.labels) do
        local label = state.labels[i]
        local old = previous and previous.labels[i]
        if not label then
            label = prettyui.Text.new(state.root, Components.Options({text = "", font = font, colour = 0xE7D7B0FF,
                width = 1, height = 1, maxLines = 0, shadowed = true}))
            label.clickthrough = true
            state.labels[i] = label
        elseif not old or state.font ~= font then
            label.font = font
        end
        if not old then label.hidden = false end
        if not old or old.text ~= part.text then label.content = part.text end
        if not old or old.x ~= part.x or old.y ~= part.y then label:SetPos(part.x, part.y) end
        if not old or old.width ~= part.width or old.height ~= part.height then label:SetSize(part.width, part.height) end
    end
    for i = #plan.labels + 1, previous and #previous.labels or 0 do state.labels[i].hidden = true end
    for i, part in ipairs(plan.icons) do
        local icon = state.icons[i]
        local old = previous and previous.icons[i]
        if not icon then
            icon = Components.New(ui.Sprite, state.root)
            icon.clickthrough = true
            state.icons[i] = icon
        end
        if not old then icon.hidden = false end
        if not old or old.sprite ~= part.sprite then icon.spriteID = part.sprite end
        if not old or old.x ~= part.x or old.y ~= part.y then icon:SetPos(part.x, part.y) end
        if not old or old.size ~= part.size then icon:SetSize(part.size, part.size) end
    end
    for i = #plan.icons + 1, previous and #previous.icons or 0 do state.icons[i].hidden = true end
    state.plan, state.font = plan, font
end

return Lines
