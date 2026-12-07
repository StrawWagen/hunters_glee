-- who the gunship rages at, its spite and rage are the combine heavies', see lua/brutalcombine/core/sv_rage.lua
-- a horde with rockets keeps its enemy a rocket, so it never acquires anyone to bomb
-- banked spite, and who it's owed by, lets it hit back anyway
local gunship = terminator_Extras.glee_Gunship

-- see combine.ManageRage
gunship.Rage = {
    cfg = gunship.SpiteCfg,
    EyePos = function( npc ) return npc:GetPos() end,
    -- lining up a belly cannon shot, switching would lose its sighting, and call the shot off
    Committed = function( state ) return state.bellyCannon and state.bellyCannon.target end,
}
