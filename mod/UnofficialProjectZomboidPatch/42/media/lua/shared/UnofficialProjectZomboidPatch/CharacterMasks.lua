-- Unofficial Project Zomboid Patch: doctors and engineers find their mask under "Mask" and not under "Hat" when a player creates them.
--
-- For all other occupations, the game's list has the mask in the right place. This fix has no switch, because a character can be created
-- before the sandbox settings are known.

require("Definitions/ClothingSelectionDefinitions")

---@param clothing table<string, { chance: number?, items: string[] }> the choices by body location
---@param mask string
local function moveMask(clothing, mask)
    local hat = clothing.Hat
    if clothing.Mask or not hat or #hat.items ~= 1 or hat.items[1] ~= mask then return end

    clothing.Mask, clothing.Hat = hat, nil
end

-- The game uses the choices of female characters for the male ones too.
moveMask(ClothingSelectionDefinitions.doctor.Female, "Base.Hat_SurgicalMask")
moveMask(ClothingSelectionDefinitions.engineer.Female, "Base.Hat_DustMask")
