-- Reads the game's chat for the message a Porter sends when it moves gathered items to your bank
-- ("You transport to your bank: 1 x Raw trout."), so they can be counted for Gathering notes: they never pass through the
-- backpack, ore box or metal bank, which are the places the counting watches.
-- Needs the chatAccess permission (without it the client sends no chat events).

local PorterChat = {}
local EVENT = "notes_plus_chat"
local MAX_PENDING = 200

local pending = {}
local banked = {}
local PERK_DESTINATIONS = {
    ["bank"] = "bank",
    ["material storage"] = "material",
    ["archaeology material storage"] = "material",
    ["metal bank"] = "metal",
}

-- "You transport to your bank: 1 x Raw trout." -> { { name = "raw trout", count = 1 } }
function PorterChat.Parse(text)
    local list = {}
    if type(text) ~= "string" then return list end
    text = text:gsub("<[^>]*>", "")
    local body = text:match("[Tt]ransport to your bank:%s*(.+)$")
    if not body then return list end
    for count, name in body:gmatch("(%d[%d,]*)%s*x%s*([^,]+)") do
        name = name:gsub("%.%s*$", ""):gsub("^%s+", ""):gsub("%s+$", "")
        local amount = tonumber((count:gsub(",", "")))
        if amount and amount > 0 and name ~= "" then list[#list + 1] = { name = name:lower(), count = amount } end
    end
    return list
end

-- Any message saying something was sent to the bank ("Your artificer's measure has manufactured an extra item: Decorated
-- smithing urn (unfired). It was sent straight to your bank."). Kept whole; each note then looks for its own item's name.
function PorterChat.ParseBanked(text)
    if type(text) ~= "string" then return nil end
    text = text:gsub("<[^>]*>", ""):lower()
    local place, body = text:match("^your imp[ %-]souled perk transports your items to your ([^:]+):%s*(.+)$")
    if not place then
        local perk
        perk, place, body = text:match("^your (.-) has doubled the following item and sent it to your ([^:]+):%s*(.+)$")
        if perk ~= "fortune perk" and perk ~= "boon of crondis" then place = nil end
    end
    local destination = PERK_DESTINATIONS[place]
    if destination then
        local quantity, name = body:match("^(%d[%d,]*)%s*x%s+(.+)$")
        name = (name or body):gsub("%.?%s*$", "")
        local count = quantity and tonumber((quantity:gsub(",", ""))) or 1
        if name ~= "" and count > 0 then return { name = name, count = count, destination = destination } end
        return nil
    end
    if not (text:find("sent straight to your bank", 1, true) or text:find("sent to your bank", 1, true)
        or text:find("to your material storage", 1, true)) then return nil end
    local digits = (text:match("(%d[%d,]*)%s*x%s") or ""):gsub(",", "")
    local count = tonumber(digits) or 1
    return { text = text, count = count > 0 and count or 1 }
end

-- How many of an item (by its in-game name) the bank messages since the last Take say were sent, in total.
function PorterChat.BankedCount(list, name)
    if not list or type(name) ~= "string" or name == "" then return 0 end
    local needle, total = name:lower(), 0
    local deliveries
    for _, entry in ipairs(list) do
        if entry.destination then
            if entry.name == needle then
                deliveries = deliveries or {}
                local destination = entry.destination
                deliveries[destination] = (deliveries[destination] or 0) + entry.count
            end
        else
            local start, finish = entry.text:find(needle, 1, true)
            if start then
                local before, after = entry.text:sub(start - 1, start - 1), entry.text:sub(finish + 1, finish + 1)
                if not before:match("[%w]") and not after:match("[%w]") then total = total + entry.count end
            end
        end
    end
    return total, deliveries
end

-- The bank messages since the last call.
function PorterChat.TakeBanked()
    if #banked == 0 then return nil end
    local list = banked
    banked = {}
    return list
end

-- The same chat line can reach us twice (one event per chat channel it is shown in), and Porter lines come seconds
-- apart, so an identical line arriving again within a fraction of a second is the same message.
local DUPLICATE_SECONDS = 0.35
local lastText, lastAt
local function isDuplicate(text)
    -- The plugin sandbox doesn't always offer os; without a clock lines are simply not de-duplicated.
    local now = type(os) == "table" and (os.clock and os.clock() or os.time and os.time()) or nil
    if not now then lastText, lastAt = text, nil; return false end
    local duplicate = text == lastText and lastAt ~= nil and now - lastAt < DUPLICATE_SECONDS
    lastText, lastAt = text, now
    return duplicate
end

local function record(text)
    if isDuplicate(text) then return end
    local bank = PorterChat.ParseBanked(text)
    if bank then
        if #banked >= MAX_PENDING then table.remove(banked, 1) end
        banked[#banked + 1] = bank
    end
    for _, delivery in ipairs(PorterChat.Parse(text)) do
        if #pending >= MAX_PENDING then table.remove(pending, 1) end
        pending[#pending + 1] = delivery
    end
end

-- What has been transported since the last call: { [lower-case item name] = total }.
function PorterChat.Take()
    if #pending == 0 then return nil end
    local totals = {}
    for _, delivery in ipairs(pending) do totals[delivery.name] = (totals[delivery.name] or 0) + delivery.count end
    pending = {}
    return totals
end

-- An interesting find from a public test, if you typed a message that replicated the Porter one, it'd increment the note.
-- To fix this we need to ensure only the game's own messages count.
-- Where no player is named as the sender. Anything a player can type (public, private,
-- friends, clan, group, quick chat...) is ignored.
local SENDER_FIELDS = { "senderNameUnfiltered", "senderNameFiltered", "senderNameSimple" }

function PorterChat.IsGameMessage(event)
    if event == nil or event.chatType == nil or ChatType == nil then return false end
    for _, field in ipairs(SENDER_FIELDS) do
        local okField, value = pcall(function() return event[field] end)
        if okField and type(value) == "string" and value ~= "" then return false end
    end
    local ok, number = pcall(tonumber, event.chatType)
    local kind = ok and number or event.chatType
    return kind == ChatType.GENERAL or kind == ChatType.ENGINE or kind == ChatType.SPAM
end

function PorterChat.Start()
    local ok, allowed = pcall(function() return Plugin.HasPermission(PluginPermissions.chatAccess) end)
    if not ok or not allowed then return false end
    return pcall(function()
        Event.ChatMessage.Subscribe(EVENT, function(event)
            if PorterChat.IsGameMessage(event) and type(event.chatMessage) == "string" then record(event.chatMessage) end
        end)
    end)
end

function PorterChat.Stop()
    pcall(function() Event.ChatMessage.Unsubscribe(EVENT) end)
    pending, banked = {}, {}
end

return PorterChat
