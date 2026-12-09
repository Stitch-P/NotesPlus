local SafeValues = {}

function SafeValues.Field(source, ...)
    if source == nil then return nil end
    for index = 1, select("#", ...) do
        local key = select(index, ...)
        local ok, value = pcall(function() return source[key] end)
        if ok and value ~= nil then return value end
    end
    return nil
end

function SafeValues.Number(value, fallback)
    if type(value) == "number" then return value end
    if type(value) == "string" then return tonumber(value) or fallback end
    return fallback
end

local function inlineSpriteTag(body)
    local name = body:match("^%s*([A-Za-z]+)%s*=") or body:match("^%s*/%s*([A-Za-z]+)%s*$")
    name = name and name:lower()
    return name == "img" or name == "sprite"
end

function SafeValues.StripInlineSprites(value)
    if type(value) ~= "string" or not value:find("<", 1, true) then return value end
    local stripped = value:gsub("<([^<>]*)>", function(body)
        if inlineSpriteTag(body) then return "" end
    end)
    return (stripped:gsub("<([^<>]*)", function(body)
        if inlineSpriteTag(body) then return "[" .. body end
    end))
end

function SafeValues.DeepCopy(value, seen)
    if type(value) ~= "table" then return value end
    seen = seen or {}
    if seen[value] ~= nil then return seen[value] end
    local copied = {}
    seen[value] = copied
    for key, entry in pairs(value) do
        copied[SafeValues.DeepCopy(key, seen)] = SafeValues.DeepCopy(entry, seen)
    end
    return copied
end

return SafeValues
