-- Combat achievements: names, difficulty tiers and descriptions.

local constants_m = require("src/tracking/constants")
local categoryIndex = constants_m.categoryIndex
local objects_m = require("src/tracking/core/objects")
local findObjectID = objects_m.findObjectID
local sprites_m = require("src/tracking/core/sprites")
local spriteByName = sprites_m.spriteByName
local vars_m = require("src/tracking/core/vars")
local resolveVar, trim = vars_m.resolveVar, vars_m.trim
local bosses_m = require("src/tracking/data/bosses")
local BOSSES = bosses_m.BOSSES
local combat_achievements_m = require("src/tracking/data/combat_achievements")
local COMBAT_ACHIEVEMENTS = combat_achievements_m.COMBAT_ACHIEVEMENTS
local SPEED_TIMES = require("src/tracking/data/speed_kill_times")
local ConfigReader = require("src/tracking/core/config_reader")
local CombatSource = require("src/tracking/core/combat_source")

-- Combat: the game's own achievement name (config.Achievement).
local Combat = { cache = {}, type = categoryIndex("Combat"), bosses = {} }
function Combat.achievementName(configName)
    local cached = Combat.cache[configName]
    if cached then return cached end
    local ok, name = pcall(function() return config.Achievement[configName].name end)
    if not ok or type(name) ~= "string" or trim(name) == "" then
        local words = {}
        local rest = configName:gsub("^CHEEVO_", "")
        for word in rest:gmatch("[^_]+") do words[#words + 1] = word:sub(1, 1) .. word:sub(2):lower() end
        name = table.concat(words, " ")
    else
        name = trim(name)
    end
    Combat.cache[configName] = name
    return name
end

local petByBoss = {}
for _, boss in ipairs(BOSSES) do petByBoss[boss.name] = boss.pet end

local function buildBosses(groups)
    local list = {}
    for _, group in ipairs(groups) do
        list[#list + 1] = { name = group.boss, pet = petByBoss[group.boss], achievements = group, fromGame = group.isNew or nil }
    end
    table.sort(list, function(a, b) return a.name:lower() < b.name:lower() end)
    return list
end
Combat.bosses = buildBosses(COMBAT_ACHIEVEMENTS)

local loaded, sourceName, report = false, "snapshot", nil

-- The boss list, extended with whatever the game lists that the snapshot doesn't. Read once, on first use.
function Combat.groups()
    if loaded then return Combat.bosses end
    loaded = true
    local ok, result = pcall(function()
        local tiers = {}
        for sprite in pairs(Combat.SPRITE_TIERS) do tiers[sprite] = true end
        return require("src/tracking/core/combat_source").Load(COMBAT_ACHIEVEMENTS, tiers)
    end)
    if ok and result then
        Combat.bosses = buildBosses(result.groups)
        sourceName, report = "game", result.report
    end
    return Combat.bosses
end

function Combat.source()
    Combat.groups()
    return sourceName, report
end

function Combat.loadedGroups()
    return loaded and Combat.bosses or nil
end

-- The bracketed tags the game puts in challenge names: "(HM)" / "(EM)" are the mode, the rest say how it's done.
local MODE_TAGS = { hm = "Hard mode", em = "Enrage mode" }
local STYLE_TAGS = { perfect = true, unorthodox = true, solo = true, duo = true, trio = true }

local function capitalise(text) return (text:gsub("^%l", string.upper)) end

-- "(HM) (duo)" -> "Hard mode Duo", "(EM) Elite Speed Killer" -> "Enrage mode Elite Speed Killer", "(perfect)" -> "Perfect".
-- nil when the text holds anything but those tags (an achievement whose own name has brackets is left alone).
local function tidyTags(text, leadingWords)
    local mode, styles, rest = nil, {}, text
    while true do
        local tag, after = rest:match("^%s*%(([^()]+)%)(.*)$")
        if not tag then break end
        local lower = tag:lower()
        if MODE_TAGS[lower] then mode = MODE_TAGS[lower]
        elseif STYLE_TAGS[lower] then styles[#styles + 1] = capitalise(lower)
        else return nil end
        rest = after
    end
    rest = rest:gsub("^%s+", ""):gsub("%s+$", "")
    if rest ~= "" and not (leadingWords and #styles == 0) then return nil end
    local words = {}
    if mode then words[#words + 1] = mode end
    for _, style in ipairs(styles) do words[#words + 1] = style end
    if rest ~= "" then words[#words + 1] = rest end
    if #words == 0 then return nil end
    return capitalise(table.concat(words, " "))
end

-- Labels sit under their boss, so the boss's name is taken off the front: "Raksha, the Shadow Colossus (Perfect)" ->
-- "Perfect", "Vorago (HM) (duo)" -> "Hard mode Duo", "Ghrazi Blood Knights (EM) Elite Speed Killer" ->
-- "Enrage mode Elite Speed Killer". The game writes some boss names differently from the group ("Nex, Angel of Death",
-- no leading "The", "Barrows: Rise of the Six"), so those spellings are tried too.
function Combat.stripBoss(label, bossName)
    local names, seen = {}, {}
    local function add(name)
        if name and name ~= "" and not seen[name:lower()] then seen[name:lower()] = true; names[#names + 1] = name end
    end
    for _, name in ipairs({ bossName, (bossName:gsub(":", ",")) }) do
        add(name)
        add((name:gsub("^[Tt]he%s+", "")))
    end
    add(bossName:match("^([^,:]+)[,:]"))
    table.sort(names, function(a, b) return #a > #b end)
    local text = label:gsub("^[%w%s']+:%s+", function(prefix)
        -- "Barrows: Rise of the Six ..." -> "Rise of the Six ...", only when the boss's name follows.
        for _, name in ipairs(names) do
            if label:lower():sub(#prefix + 1, #prefix + #name) == name:lower() then return "" end
        end
        return prefix
    end)
    for _, name in ipairs(names) do
        if text:lower():sub(1, #name) == name:lower() then
            local rest = text:sub(#name + 1)
            rest = rest:gsub("^'s%f[%A]", "")
            if not rest:match("^%a") then
                -- ", the Shadow Colossus (perfect)", ", the Devourer (EM) Elite Speed Killer": the boss's title goes too.
                local afterTitle = rest:match("^,[^()]-(%s*%(.*)$")
                if afterTitle and tidyTags(afterTitle, true) then rest = afterTitle end
                local tidy = tidyTags(rest, true)
                if tidy then return tidy end
                rest = rest:gsub("^,%s*[Tt]he%s+%a+%s+", ""):gsub("^[%s:,%-]+", "")
                if rest ~= "" then return capitalise(rest) end
            end
        end
    end
    -- The boss isn't at the front (a group of several bosses): just tidy the tags on the end.
    local base, tags = label:match("^(.-[^%s])(%s*%(.*)$")
    local tidy = tags and tidyTags(tags)
    if tidy then return base .. ": " .. tidy end
    return label
end

--We have to identify the tier of the Combat Achievement then assign the right sprite.
Combat.TIERS = {
    { "GRANDMASTER", 6 }, { "MASTER", 5 }, { "ELITE", 4 }, { "HARD", 3 }, { "MEDIUM", 2 }, { "EASY", 1 },
}

Combat.TIER_SPRITES = {
    "ACHIEVEMENT_ICON_COMBAT_MASTERY_T1", "ACHIEVEMENT_ICON_COMBAT_MASTERY_T2",
    "ACHIEVEMENT_ICON_COMBAT_MASTERY_T3", "ACHIEVEMENT_ICON_COMBAT_MASTERY_T4",
    "ACHIEVEMENT_ICON_COMBAT_MASTERY_T5", "ACHIEVEMENT_ICON_COMBAT_MASTERY_T6",
}

Combat.SPRITE_TIERS = {}
for tier, name in ipairs(Combat.TIER_SPRITES) do
    local sprite = spriteByName(name)
    if sprite then Combat.SPRITE_TIERS[sprite] = tier end
end
function Combat.hasTierSprite(configName)
    local ok, spriteId = pcall(function() return config.Achievement[configName].spriteID end)
    if not ok or type(spriteId) ~= "number" then return true end
    return Combat.SPRITE_TIERS[spriteId] ~= nil
end

function Combat.tier(configName, displayName)
    local okSprite, spriteId = pcall(function() return config.Achievement[configName].spriteID end)
    if okSprite and Combat.SPRITE_TIERS[spriteId] then return Combat.SPRITE_TIERS[spriteId] end
    local upper = configName:upper():gsub("HARD_MODE", "HM")
    for _, pair in ipairs(Combat.TIERS) do
        if ("_" .. upper .. "_"):find("_" .. pair[1] .. "_", 1, true) then return pair[2] end
    end
    local shown = " " .. tostring(displayName):upper():gsub("[^%a]+", " ") .. " "
    for _, pair in ipairs(Combat.TIERS) do
        if shown:find(" " .. pair[1] .. " ", 1, true) then return pair[2] end
    end
    return nil
end

-- A kill count achievement's requirement, read live from the game: { vars = { kill count variables }, total = kills
-- needed }, or nil for any other achievement (or when it can't be read). The achievement tests that the kill count
-- variables add up to the total (an AchievementTestVarTotal); the biggest such test is the kill count.
local killCache = {}
function Combat.killRequirement(configName)
    if type(configName) ~= "string" or not CombatSource.isKillCount(configName) then return nil end
    local cached = killCache[configName]
    if cached ~= nil then return cached or nil end
    local requirements = ConfigReader.Field(ConfigReader.Achievement(configName), "requirements")
    local tests = requirements and ConfigReader.Field(requirements, "varTotals")
    local best
    for _, test in ipairs(type(tests) == "table" and tests or {}) do
        local total = ConfigReader.Field(test, "totalValue")
        local vars = {}
        local list = ConfigReader.Field(test, "vars")
        for _, variable in ipairs(type(list) == "table" and list or {}) do
            local name = ConfigReader.Field(variable, "configName")
            if type(name) == "string" and name ~= "" then vars[#vars + 1] = name:upper() end
        end
        if type(total) == "number" and total > 0 and #vars > 0 and (not best or total > best.total) then
            best = { vars = vars, total = total }
        end
    end
    killCache[configName] = best or false
    return best
end

-- Whether a Combat option's achievement is finished: the game's own completion first, then its variables.
function Combat.isComplete(option)
    local configName = option and (option.achievement or option.key or option.varName)
    local achievement = type(configName) == "string" and ConfigReader.Achievement(configName)
    if achievement then
        local complete = type(AchievementProgressType) == "table" and AchievementProgressType.COMPLETE or nil
        local progress = ConfigReader.Field(achievement, "progress")
        if complete ~= nil and progress ~= nil then return progress == complete end
        local flag = ConfigReader.Field(achievement, "isComplete")
        if type(flag) == "boolean" then return flag end
    end
    if option and option.taskVars or option and option.achievement then
        local total = 0
        for _, name in ipairs(option.taskVars or { option.varName }) do
            local value = vars_m.readEntry(resolveVar(name))
            if type(value) ~= "number" then return false end
            total = total + value
        end
        return total >= (option.defaultTarget or 1)
    end
    local value = option and vars_m.readEntry(resolveVar(option.varName))
    return type(value) == "number" and value > 0
end

-- The time a Speed Killer achievement must be beaten in ("01:15"), or nil for any other achievement.
function Combat.speedTime(configName)
    local entry = SPEED_TIMES[configName]
    return entry and entry.time or nil
end

-- The achievement's description text (on mouseover). Speed Killer achievements get the full requirement, time limit
-- included, since the game's own text only says which boss to defeat.
function Combat.description(configName)
    local speed = SPEED_TIMES[configName]
    if speed then return speed.rule end
    local kills = Combat.killRequirement(configName)
    local ok, text = pcall(function()
        local list = config.Achievement[configName].descriptions
        local first
        for _, entry in pairs(list) do
            local body = entry.text or entry[2]
            if type(body) == "string" and trim(body) ~= "" then
                first = first or body
                if tostring(entry.type or entry[1]):upper():find("DEFAULT", 1, true) then return body end
            end
        end
        return first
    end)
    if not ok or type(text) ~= "string" then return nil end
    text = text:gsub("<br>", " "):gsub("<[^>]*>", ""):gsub("%s+", " ")
    text = trim(text)
    if kills then text = text .. (text ~= "" and " " or "") .. "(" .. vars_m.withCommas(kills.total) .. " kills)" end
    return text ~= "" and text or nil
end

-- Splits text into lines of at most `width` characters (at most `maxLines`).
function Combat.wrap(text, width, maxLines)
    local lines, current = {}, ""
    for word in text:gmatch("%S+") do
        if current ~= "" and #current + 1 + #word > width then
            lines[#lines + 1] = current
            current = word
        else
            current = (current == "") and word or (current .. " " .. word)
        end
    end
    if current ~= "" then lines[#lines + 1] = current end
    if #lines > maxLines then
        lines[maxLines] = lines[maxLines]:sub(1, math.max(1, width - 3)):gsub("%s+$", "") .. "..."
        for i = #lines, maxLines + 1, -1 do lines[i] = nil end
    end
    return lines
end

-- A kill count achievement: tracked as the boss's kill count against the kills it needs.
local function killOption(boss, configName, petId)
    local kills = Combat.killRequirement(configName)
    if not kills then return nil end
    for _, name in ipairs(kills.vars) do
        if not resolveVar(name) then return nil end
    end
    local label = Combat.stripBoss(Combat.achievementName(configName), boss.name)
    local option = {
        label = label .. " (" .. vars_m.withCommas(kills.total) .. " kills)",
        kind = "item", key = configName, achievement = configName, varName = kills.vars[1],
        taskVars = #kills.vars > 1 and kills.vars or nil, defaultTarget = kills.total, objId = petId,
    }
    local sprite = ConfigReader.Field(ConfigReader.Achievement(configName), "spriteID")
    if type(sprite) == "number" and sprite > 0 then
        option.icon, option.spriteName, option.objId = { sprite = sprite }, "#" .. sprite, nil
    end
    return option
end

local function achievementOption(boss, configName, petId)
    if CombatSource.isKillCount(configName) then return killOption(boss, configName, petId) end
    local varName = configName == "CHEEVO_DUNGEONS_DRAGONFORT_FIRES" and "DUNGEON_DRAGONFORT_CHEEVO_BOSS3_FIRE" or configName
    if not resolveVar(varName) or not Combat.hasTierSprite(configName) then return nil end
    local fullName = Combat.achievementName(configName)
    local label = Combat.stripBoss(fullName, boss.name)
    local time = Combat.speedTime(configName)
    if time then label = label .. " (" .. time .. ")" end
    local option = {
        label = label,
        kind = "item", key = configName, varName = varName,
        objId = petId, target = 1,
    }
    local tier = Combat.tier(configName, fullName)
    if tier then
        local spriteId = spriteByName(Combat.TIER_SPRITES[tier])
        if spriteId then
            option.icon = { sprite = spriteId }
            option.spriteName = Combat.TIER_SPRITES[tier]
            option.objId = nil
        end
    end
    return option
end

function Combat.options(boss)
    local options = {}
    local petId = boss.pet and findObjectID(boss.pet) or nil
    for _, configName in ipairs(boss.achievements or {}) do
        local option = achievementOption(boss, configName, petId)
        if option then options[#options + 1] = option end
    end
    return options
end

function Combat.randomCandidate(boss, configName)
    local option = achievementOption(boss, configName, boss.pet and findObjectID(boss.pet) or nil)
    if not option or Combat.isComplete(option) then return nil end
    option.key = option.key or configName
    return option
end

return {
    Combat = Combat,
}
