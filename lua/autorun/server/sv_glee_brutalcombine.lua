-- what Brutal Combine Units' strider and gunship do to a Hunter's Glee round
-- nothing here runs without it, its events just never come

-- standing where a cannon's charging at builds panic, the blast's radius is about 1100
local chargePanic = 20
local chargePanicRadius = 1000
-- the shot itself, everyone near it
local blastPanic = 75
local blastPanicRadius = 1800
-- standing where a gunship missile's going to land, the blast's radius is 500
local missilePanic = 15
local missilePanicRadius = 650

hook.Add( "brutalcombine_cannon_charging", "glee_cannonchargingpanic", function( _, aimPos )
    if not GAMEMODE.PanicSource then return end
    GAMEMODE:PanicSource( aimPos, chargePanic, chargePanicRadius )

end )

hook.Add( "brutalcombine_cannon_blastat", "glee_cannonblastpanic", function( _, impactPos )
    if not GAMEMODE.PanicSource then return end
    GAMEMODE:PanicSource( impactPos, blastPanic, blastPanicRadius )

end )

hook.Add( "brutalcombine_gunshipmissile_willland", "glee_gunshipmissilepanic", function( _, landPos )
    if not GAMEMODE.PanicSource then return end
    GAMEMODE:PanicSource( landPos, missilePanic, missilePanicRadius )

end )

-- the rescue heli's missiles blind fire, so they almost never land square on a gunship, when one does it's a kill
hook.Add( "brutalcombine_gunship_hitkills", "glee_helimissilekills", function( _, dmg )
    local inflictor = dmg:GetInflictor()
    if not IsValid( inflictor ) or inflictor:GetClass() ~= "glee_helimissile" then return end
    if not dmg:IsDamageType( DMG_DIRECT ) then return end
    return true

end )

-- a fully charged tau cannon halves a gunship
hook.Add( "glee_taucannon_overchargehit", "glee_gunshiphalving", function( hitEnt )
    local gunship = terminator_Extras.bc_Gunship
    if not gunship then return end
    gunship.HalveHealth( hitEnt )

end )
