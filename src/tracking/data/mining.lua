-- Ores and bars you can keep in the metal bank (and, for ores, in the ore box).
-- { Obj id, name, ore box varp (nil for bars) }. The ore box has a normal and an UPGRADED varp; both are added up.

local ORES = {
    { id.Obj.COPPER_ORE, "Copper ore", "MINING_OREBOX_COPPER" },
    { id.Obj.TIN_ORE, "Tin ore", "MINING_OREBOX_TIN" },
    { id.Obj.IRON_ORE, "Iron ore", "MINING_OREBOX_IRON" },
    { id.Obj.COAL, "Coal", "MINING_OREBOX_COAL" },
    { id.Obj.SILVER_ORE, "Silver ore", "MINING_OREBOX_SILVER" },
    { id.Obj.GOLD_ORE, "Gold ore", "MINING_OREBOX_GOLD" },
    { id.Obj.MITHRIL_ORE, "Mithril ore", "MINING_OREBOX_MITHRIL" },
    { id.Obj.ADAMANTITE_ORE, "Adamantite ore", "MINING_OREBOX_ADAMANTITE" },
    { id.Obj.RUNITE_ORE, "Runite ore", "MINING_OREBOX_RUNITE" },
    { id.Obj.LUMINITE, "Luminite", "MINING_OREBOX_LUMINITE" },
    { id.Obj.ORICHALCITE_ORE, "Orichalcite ore", "MINING_OREBOX_ORICHALCITE" },
    { id.Obj.DRAKOLITH, "Drakolith", "MINING_OREBOX_DRAKOLITH" },
    { id.Obj.NECRITE_ORE, "Necrite ore", "MINING_OREBOX_NECRITE" },
    { id.Obj.PHASMATITE, "Phasmatite", "MINING_OREBOX_PHASMATITE" },
    { id.Obj.MAH5_BANE_ORE, "Banite ore", "MINING_OREBOX_BANITE" },
    { id.Obj.LIGHT_ANIMICA, "Light animica", "MINING_OREBOX_LIGHT_ANIMICA" },
    { id.Obj.DARK_ANIMICA, "Dark animica", "MINING_OREBOX_DARK_ANIMICA" },
    { id.Obj.PLATINUM_ORE, "Platinum ore", "MINING_OREBOX_PLATINUM" },
    { id.Obj.PRIMAL_NOVITE_ORE, "Primal novite ore", "MINING_OREBOX_PRIMAL_NOVITE" },
    { id.Obj.PRIMAL_BATHUS_ORE, "Primal bathus ore", "MINING_OREBOX_PRIMAL_BATHUS" },
    { id.Obj.PRIMAL_MARMAROS_ORE, "Primal marmaros ore", "MINING_OREBOX_PRIMAL_MARMAROS" },
    { id.Obj.PRIMAL_KRATONIUM_ORE, "Primal kratonium ore", "MINING_OREBOX_PRIMAL_KRATONIUM" },
    { id.Obj.PRIMAL_FRACTITE_ORE, "Primal fractite ore", "MINING_OREBOX_PRIMAL_FRACTITE" },
    { id.Obj.PRIMAL_ZEPHYRIUM_ORE, "Primal zephyrium ore", "MINING_OREBOX_PRIMAL_ZEPHYRIUM" },
    { id.Obj.PRIMAL_ARGONITE_ORE, "Primal argonite ore", "MINING_OREBOX_PRIMAL_ARGONITE" },
    { id.Obj.PRIMAL_KATAGON_ORE, "Primal katagon ore", "MINING_OREBOX_PRIMAL_KATAGON" },
    { id.Obj.PRIMAL_GORGONITE_ORE, "Primal gorgonite ore", "MINING_OREBOX_PRIMAL_GORGONITE" },
    { id.Obj.PRIMAL_PROMETHIUM_ORE, "Primal promethium ore", "MINING_OREBOX_PRIMAL_PROMETHIUM" },
}

local BARS = {
    { id.Obj.BRONZE_BAR, "Bronze bar" },
    { id.Obj.IRON_BAR, "Iron bar" },
    { id.Obj.STEEL_BAR, "Steel bar" },
    { id.Obj.SILVER_BAR, "Silver bar" },
    { id.Obj.GOLD_BAR, "Gold bar" },
    { id.Obj.MITHRIL_BAR, "Mithril bar" },
    { id.Obj.ADAMANTITE_BAR, "Adamantite bar" },
    { id.Obj.RUNITE_BAR, "Runite bar" },
    { id.Obj.BANE_BAR, "Banite bar" },
    { id.Obj.NECRONIUM_BAR, "Necronium bar" },
    { id.Obj.ELDER_RUNE_BAR, "Elder rune bar" },
    { id.Obj.MASTERWORK_BAR_1, "Masterwork bar (tier 1)" },
    { id.Obj.MASTERWORK_BAR_2, "Masterwork bar (tier 2)" },
}

return { ORES = ORES, BARS = BARS }
