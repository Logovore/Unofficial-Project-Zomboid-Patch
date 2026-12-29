-- Test tool only, never part of the mod.
-- Loads the game's own loot tables.

-- In this order, like the game
for _, name in pairs({ "Distribution_BagsAndContainers", "Distribution_BinJunk", "Distribution_ClosetJunk", "Distribution_CounterJunk", "Distribution_DeskJunk",
        "Distribution_ShelfJunk", "Distribution_SideTableJunk", "Distributions", "ProceduralDistributions", "SuburbsDistributions" }) do
    require("Items/" .. name)
end
require("Vehicles/VehicleDistributions")
