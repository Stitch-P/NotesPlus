-- Treasure Trails data. The reward items themselves are read from the game's clue scroll collection pages
-- (core/clue_source.lua), one section per clue tier, so they aren't listed here.

-- Sections that aren't clue tiers.
local GROUP_COUNTERS = "Clue counters"
local GROUP_GLOBETROTTER = "Reward shop"

-- Sections the reward items used to be sorted into before they were split by clue tier. Notes saved under one of
-- these still open: their items are found by key.
local LEGACY_GROUPS = {
    ["Weapons, jewellery & misc"] = true, ["Trimmed & gold armour"] = true, ["Holy book pages"] = true,
    ["God armour & staves"] = true, ["Heraldic armour"] = true, ["Clothing & costumes"] = true, ["Dyes"] = true,
    ["Second & Third age"] = true, ["Heads"] = true, ["Glasses"] = true, ["Tokens, scrolls & kits"] = true,
}

-- Tuxedo gloves: the item log variable is named after a different object than the one on the collection page.
local ITEM_OBJECT_OVERRIDES = {
    TRAIL17_TUXEDO_GLOVES = "TRAIL17_TUXEDO_HANDS",
}
 
-- Globetrotter outfit pieces, bought with treasure trail points. Once a piece
-- is owned its *_OWNED variable takes over.
local CURRENCY_VAR = "TRAIL17_REWARD_CURRENCY"
local GLOBETROTTER = {
    { name = "Globetrotter jacket", obj = id.Obj.TRAIL17_TORSO_TIER0, cost = 1500, owned = "TRAIL_OUTFIT_TORSO_OWNED" },
    { name = "Globetrotter shorts", obj = id.Obj.TRAIL17_LEGS_TIER0, cost = 1000, owned = "TRAIL_OUTFIT_LEGS_OWNED" },
    { name = "Globetrotter boots", obj = id.Obj.TRAIL17_BOOTS_TIER0, cost = 500, owned = "TRAIL_OUTFIT_BOOTS_OWNED" },
    { name = "Globetrotter arm guards", obj = id.Obj.TRAIL17_GLOVES_TIER0, cost = 750, owned = "TRAIL_OUTFIT_GLOVES_OWNED" },
    { name = "Globetrotter backpack", obj = id.Obj.TRAIL17_CAPE_TIER0, cost = 1200, owned = "TRAIL_OUTFIT_CAPE_OWNED" },
}
 
-- Other reward shop unlocks. For this we need to read the Variable of the Shop from the StructData (trail17_reward_shop_struct)
local SHOP_UNLOCKS = {
    { name = "Blue, the clue dog", obj = id.Obj.TRAIL17_PET, owned = "TRAIL17_COSMETIC_PET_UNLOCKED", structs = { "TRAIL17_COSMETIC_PET_SHOP" } },
    { name = "Title scroll 1", obj = id.Obj.ECWF_TITLE_SCROLL, owned = "TRAIL17_TITLE_1_OWNED" },
    { name = "Title scroll 2", obj = id.Obj.ECWF_TITLE_SCROLL, owned = "TRAIL17_TITLE_2_OWNED" },
    { name = "Title scroll 3", obj = id.Obj.ECWF_TITLE_SCROLL, owned = "TRAIL17_TITLE_3_OWNED" },
    { name = "Clue capacity removal", obj = id.Obj.TRAIL_CLUE_EASY_EMOTE001, owned = "TRAIL17_INCREASE_SOFT_CAP_TIER_1" },
    { name = "Edgeville Dungeon key skip", obj = id.Obj.EDGEVILLEDUNGEONKEY, owned = "TRAIL17_MEDIUM_KEY_SKIP_OWNED" },
}

-- Clue tiers: completed-count variables and the icon objects.
local CLUE_TIERS = {
    { name = "Easy", var = "TRAIL_EASY_CLUES_COMPLETED", obj = id.Obj.TRAIL17_TRAIL_START_EASY },
    { name = "Medium", var = "TRAIL_MEDIUM_CLUES_COMPLETED", obj = id.Obj.TRAIL17_TRAIL_START_MEDIUM },
    { name = "Hard", var = "TRAIL_HARD_CLUES_COMPLETED", obj = id.Obj.TRAIL17_TRAIL_START_HARD },
    { name = "Elite", var = "TRAIL_ELITE_CLUES_COMPLETED", obj = id.Obj.TRAIL17_TRAIL_START_ELITE },
    { name = "Master", var = "TRAIL_MASTER_CLUES_COMPLETED", obj = id.Obj.TRAIL17_TRAIL_START_MASTER },
}
 
return {
    ITEM_OBJECT_OVERRIDES = ITEM_OBJECT_OVERRIDES,
    CURRENCY_VAR = CURRENCY_VAR,
    GLOBETROTTER = GLOBETROTTER,
    SHOP_UNLOCKS = SHOP_UNLOCKS,
    CLUE_TIERS = CLUE_TIERS,
    GROUP_COUNTERS = GROUP_COUNTERS,
    GROUP_GLOBETROTTER = GROUP_GLOBETROTTER,
    LEGACY_GROUPS = LEGACY_GROUPS,
}
