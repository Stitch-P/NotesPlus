-- Combat achievements, read from the game's own achievements: the boss achievement categories, the ones carrying a
-- Combat Mastery tier icon and a mechanical, speed or fun challenge name, plus every boss's kill count achievements
-- (..._KILLS_I to VI, and CHEEVO_HM_..._KILLS_ for hard mode), grouped by the boss (sub category) they belong to. The baked list in data/combat_achievements.lua stays the base; challenges the game has added since turn up
-- as extra entries, and a boss the plugin doesn't know yet gets a group of its own.

local ConfigReader = require("src/tracking/core/config_reader")

local CombatSource = {}

local KINDS = { "_MECHANICAL_", "_SPEED_", "_FUN_" }
local MIN_PER_CATEGORY = 5

local function isChallenge(name)
    local padded = "_" .. name .. "_"
    for _, kind in ipairs(KINDS) do
        if padded:find(kind, 1, true) then return true end
    end
    return false
end

-- CHEEVO_BLOOD_KNIGHT_BOSS_KILLS_V, CHEEVO_HM_BLOOD_KNIGHT_BOSS_KILLS_V.
local function isKillCount(name)
    return name:match("^CHEEVO_.+_KILLS_[IVX]+$") ~= nil
end
CombatSource.isKillCount = isKillCount

local function categoryName(value)
    if type(value) ~= "number" or value < 0 then return nil end
    local ok, name = pcall(function() return id.Category.FromID(value) end)
    if ok and type(name) == "string" then return name end
    if ok and name ~= nil then
        local configName = ConfigReader.Field(name, "configName")
        if type(configName) == "string" then return configName end
    end
end

local function prettify(text)
    return (text:lower():gsub("_", " "):gsub("(%a)(%w*)", function(a, b) return a:upper() .. b end))
end

-- baked: COMBAT_ACHIEVEMENTS ({ boss =, "CHEEVO_..." ... }); tierSprites: set of the Combat Mastery tier sprite ids.
-- Returns { groups, newBosses, newAchievements } or nil.
function CombatSource.Load(baked, tierSprites)
    if not ConfigReader.Available() or next(tierSprites or {}) == nil then return nil end
    local list = ConfigReader.AchievementList()
    if #list < 500 then return nil end
    local byName = {}
    for _, entry in ipairs(list) do
        if type(entry.name) == "string" then byName[entry.name:upper()] = entry end
    end

    -- Which categories hold the combat achievements, and which boss each sub category is, from what we already list.
    local categoryCounts, bossOfName, subVotes = {}, {}, {}
    for _, group in ipairs(baked) do
        for _, configName in ipairs(group) do
            bossOfName[configName] = group.boss
            local entry = byName[configName]
            if entry then
                local category = ConfigReader.Field(entry.achievement, "category")
                categoryCounts[category] = (categoryCounts[category] or 0) + 1
                local sub = ConfigReader.Field(entry.achievement, "subCategory")
                subVotes[sub] = subVotes[sub] or {}
                subVotes[sub][group.boss] = (subVotes[sub][group.boss] or 0) + 1
            end
        end
    end
    local categories, found = {}, 0
    for category, count in pairs(categoryCounts) do
        if count >= MIN_PER_CATEGORY then categories[category] = true; found = found + 1 end
    end
    if found == 0 then return nil end
    local bossOfSub = {}
    for sub, votes in pairs(subVotes) do
        local best, bestCount
        for boss, count in pairs(votes) do
            if not bestCount or count > bestCount then best, bestCount = boss, count end
        end
        bossOfSub[sub] = best
    end

    local groups, byBoss = {}, {}
    for _, group in ipairs(baked) do
        local copy = { boss = group.boss }
        for index, configName in ipairs(group) do copy[index] = configName end
        groups[#groups + 1] = copy
        byBoss[group.boss] = copy
    end
    local have = {}
    for configName in pairs(bossOfName) do have[configName] = true end

    -- A boss's own name, from its boss slayer achievement in the same sub category (BSLAY_EGWD_BIK_BOSS = "Croesus").
    local bossSlayerName = {}
    for _, entry in ipairs(list) do
        local configName = type(entry.name) == "string" and entry.name:upper()
        if configName and configName:sub(1, 6) == "BSLAY_" then
            local name = ConfigReader.Field(entry.achievement, "name")
            local sub = ConfigReader.Field(entry.achievement, "subCategory")
            if type(name) == "string" and name ~= "" and sub ~= nil then bossSlayerName[sub] = bossSlayerName[sub] or name end
        end
    end

    local report = { newBosses = {}, newAchievements = {}, killCounts = 0 }
    for _, entry in ipairs(list) do
        local configName = type(entry.name) == "string" and entry.name:upper()
        local kills = configName and isKillCount(configName)
        if configName and not have[configName] and (kills or isChallenge(configName)) then
            local achievement = entry.achievement
            local sprite = ConfigReader.Field(achievement, "spriteID")
            local category = ConfigReader.Field(achievement, "category")
            local sub = ConfigReader.Field(achievement, "subCategory")
            -- Kill counts carry no Combat Mastery icon. They are only taken for a boss: one we list, or one the game
            -- has a boss slayer achievement for, skilling bosses (Croesus, the Gate of Elidinis) included. That leaves
            -- out "Who's the Boss?", a total across every boss.
            local wanted
            if kills then wanted = bossOfSub[sub] or bossSlayerName[sub]
            else wanted = categories[category] and tierSprites[sprite] end
            if wanted then
                local boss = bossOfSub[sub]
                if not boss and kills then
                    boss = bossSlayerName[sub]
                    bossOfSub[sub] = boss
                end
                if not boss then
                    local label = categoryName(sub)
                    boss = label and prettify((label:gsub("^SUB_", ""))) or ("Boss " .. tostring(sub))
                    bossOfSub[sub] = boss
                end
                local group = byBoss[boss]
                if not group then
                    group = { boss = boss, isNew = true }
                    groups[#groups + 1] = group
                    byBoss[boss] = group
                    report.newBosses[#report.newBosses + 1] = boss
                end
                group[#group + 1] = configName
                have[configName] = true
                if kills then report.killCounts = report.killCounts + 1
                else report.newAchievements[#report.newAchievements + 1] = configName end
            end
        end
    end
    return { groups = groups, report = report }
end

return CombatSource
