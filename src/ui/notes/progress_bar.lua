local VERTICAL_WIDTH, HORIZONTAL_HEIGHT, SEGMENTS = 8, 8, 10
local ProgressBar = {VERTICAL_INSET = VERTICAL_WIDTH + 6}
local FRAME_LIGHT, FRAME_DARK, GROOVE = 0xAE874DFF, 0x675031FF, 0x21170FFF
local RING_TRACK, RING_GOLD = 0x3B373100, 0xF2C66D00
local RING_STROKE_RATIO = 0.076
local RING_BLEND_STEPS = 15
local FULL_TURN = 2 * math.pi
local ringMasks = {}
local ringColours = {}

for step = 0, RING_BLEND_STEPS do
    local mix = step / RING_BLEND_STEPS
    local colour = 0
    for shift = 8, 24, 8 do
        local track = (RING_TRACK >> shift) & 0xFF
        local gold = (RING_GOLD >> shift) & 0xFF
        colour = colour | (math.floor(track + (gold - track) * mix + 0.5) << shift)
    end
    ringColours[step] = colour
end

local function ringMask(size)
    if ringMasks[size] then return ringMasks[size] end
    local rows = {}
    local outer, inner = size / 2, size * (0.5 - RING_STROKE_RATIO)
    for y = 0, size - 1 do
        local row = {}
        local dy = outer - y - 0.5
        for x = 0, size - 1 do
            local dx = x + 0.5 - outer
            local radius = math.sqrt(dx * dx + dy * dy)
            local coverage = math.min(1, outer - radius + 0.5, radius - inner + 0.5)
            local alpha = math.floor(coverage * RING_BLEND_STEPS + 0.5) * 17
            if alpha > 0 then
                local angle = math.atan(dx, dy) % FULL_TURN
                row[#row + 1] = {x = x, radius = radius, coverage = coverage, alpha = alpha, angle = angle,
                    startEdge = (angle - FULL_TURN) * radius + 0.5}
            end
        end
        rows[y + 1] = row
    end
    ringMasks[size] = rows
    return rows
end

local function drawRing(ring, size, percent)
    local solidColour = percent == 0 and RING_TRACK or percent == 100 and RING_GOLD or nil
    local endAngle = FULL_TURN * percent / 100
    for y, pixels in ipairs(ringMask(size)) do
        local start, right, colour = 0, 0, nil
        for _, pixel in ipairs(pixels) do
            local pixelColour = solidColour
            if not pixelColour then
                local endEdge = (endAngle - pixel.angle) * pixel.radius + 0.5
                local fill = math.max(0, math.min(1, math.max(endEdge, pixel.startEdge) / pixel.coverage))
                pixelColour = ringColours[math.floor(fill * RING_BLEND_STEPS + 0.5)]
            end
            pixelColour = pixelColour | pixel.alpha
            if pixelColour ~= colour or pixel.x ~= right then
                if colour then ring:AddRectangle(start, y - 1, right - start, 1, colour) end
                start, colour = pixel.x, pixelColour
            end
            right = pixel.x + 1
        end
        if colour then ring:AddRectangle(start, y - 1, right - start, 1, colour) end
    end
end

local function drawHorizontal(bar, style, width, height, value)
    local segmented = style == "Segmented"
    local innerWidth, innerHeight = width - 2, height - 2
    local fillWidth = segmented and math.floor(innerWidth * value / SEGMENTS) or value
    bar:AddGradientV(0, 0, width, height, FRAME_LIGHT, FRAME_DARK)
    bar:AddRectangle(1, 1, innerWidth, innerHeight, GROOVE)
    if fillWidth > 0 then
        local top, bottom, highlight = 0xF5CB5AFF, segmented and 0xD3922DFF or 0xAD7523FF, 0xF8DE8EFF
        if segmented and value == SEGMENTS then top, bottom, highlight = 0x64AD56FF, 0x468B39FF, 0x9AD686FF end
        bar:AddGradientV(1, 1, fillWidth, innerHeight, top, bottom)
        bar:AddRectangle(1, 1, fillWidth, 1, highlight)
    end
    if segmented and innerWidth >= 2 * SEGMENTS then
        for segment = 1, SEGMENTS - 1 do
            local x = math.floor(innerWidth * segment / SEGMENTS)
            bar:AddRectangle(x, 1, 1, innerHeight, 0x4C341FFF)
        end
    end
end

local function drawVertical(bar, width, height, fillHeight)
    local innerWidth, innerHeight = width - 2, height - 2
    bar:AddGradientH(0, 0, width, height, FRAME_LIGHT, FRAME_DARK)
    bar:AddRectangle(1, 1, innerWidth, innerHeight, GROOVE)
    if fillHeight > 0 then
        local y = 1 + innerHeight - fillHeight
        bar:AddGradientV(1, y, innerWidth, fillHeight, 0xF5CB5AFF, 0xD3922DFF)
        bar:AddRectangle(1, y, innerWidth, 1, 0xF8DE8EFF)
    end
end

function ProgressBar.Paint(row)
    local bar, slot, style = row.progressBar, row.slot, row.progressBarStyle
    if not style then
        if not bar.hidden then bar.hidden = true end
        return
    end

    local progress = row.progress
    local fraction = progress.complete == true and 1 or math.max(0, math.min(1, progress.fraction or 0))
    local width, height, y, value
    if style == "Ring" then
        width, height, y = row.progressRingSize, row.progressRingSize, 6
        value = math.floor(fraction * 100)
    elseif style == "Vertical" then
        width, height, y = VERTICAL_WIDTH, row.bodyHeight - 12, 6
        value = math.floor((height - 2) * fraction)
    else
        local plan = row.contentPlan
        width, height, y = math.floor(row.textX + plan.textWidth - 8), HORIZONTAL_HEIGHT, row.height - plan.footerHeight - 12
        value = math.floor((style == "Segmented" and SEGMENTS or width - 2) * fraction)
    end

    local hidden = width <= 2 or height <= 2
    if bar.hidden ~= hidden then bar.hidden = hidden end
    if hidden then return end
    local resized = bar.width ~= width or bar.height ~= height
    if bar.x ~= 8 or bar.y ~= y then bar:SetPos(8, y) end
    if resized then bar:SetSize(width, height) end
    if not resized and slot.progressPaintStyle == style and slot.progressPaintValue == value then return end

    bar:Clear()
    if style == "Ring" then drawRing(bar, width, value)
    elseif style == "Vertical" then drawVertical(bar, width, height, value)
    else drawHorizontal(bar, style, width, height, value) end
    slot.progressPaintStyle, slot.progressPaintValue = style, value
end

return ProgressBar
