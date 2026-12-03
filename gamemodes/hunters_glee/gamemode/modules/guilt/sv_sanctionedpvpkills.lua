
-- Some kills are sanctioned, they never cost guilt
--   if GAMEMODE:IsSanctionedPvpKill( victim, attacker ) then return end
--
-- No slights, no persistent guilt, full pvp damage, no homicidal glee for hurting them, see sv_guilt.lua
-- Guilt tiers still punish the attacker, eg infernal spawns. Those are about who they are, not who they hit
-- Make a status effect's owner fair game with sanctionedVictim = true in its data, see GM:RegisterStatusEffect
-- Anything else answers through the glee_issanctionedpvpkill hook

--[[---------------------------------------------------------
    GM:IsSanctionedPvpKill
    @desc Is the attacker free to hurt or kill this victim, at no cost to their guilt?
    @param victim: The player getting hurt or killed.
    @param attacker: The player doing it.
    @return: true if it's sanctioned.
--]]---------------------------------------------------------
function GM:IsSanctionedPvpKill( victim, attacker )
    -- hooks return true or nothing, a false would stop the hooks after it from getting asked
    return hook.Run( "glee_issanctionedpvpkill", victim, attacker ) == true

end

hook.Add( "glee_issanctionedpvpkill", "glee_sanctionedstatuseffects", function( victim )
    local effects = victim.glee_StatusEffects
    if not effects then return end

    for name in pairs( effects ) do
        local registered = GAMEMODE:GetRegisteredStatusEffect( name )
        if registered and registered.data.sanctionedVictim then return true end

    end
end )

hook.Add( "glee_issanctionedpvpkill", "glee_pvpmiseries", function()
    if GAMEMODE:IsPVPMisery() then return true end

end )
