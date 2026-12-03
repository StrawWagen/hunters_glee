terminator_Extras = terminator_Extras or {}

local up = Vector( 0, 0, 1 )
local down = Vector( 0, 0, -1 )

function terminator_Extras.GleeFancySplode( pos, damage, radius, attacker, inflictor, nofx )

    util.BlastDamage( inflictor, attacker, pos, radius, damage )
    util.Decal( "FadingScorch", pos + up, pos + down * radius / 4, attacker )

    if nofx then return end

    local contents = util.PointContents( pos )

    local explSound = "BaseExplosionEffect.Sound"
    if bit.band( contents, CONTENTS_WATER ) ~= 0 then
        explSound = "WaterExplosionEffect.Sound"

    end

    sound.Play( explSound, pos, 88, math.random( 95, 105 ) )

    local splode = EffectData()
        splode:SetOrigin( pos )
        splode:SetMagnitude( damage )
        splode:SetScale( radius )
    util.Effect( "Explosion", splode, nil, true )

end

local maxPlayerIgniteTime = 6 -- seconds, lightning's powa * 5 burn is a death sentence for players

--[[---
terminator_Extras.glee_IgniteThingSafe
@desc Ignites a thing, credited to the attacker. Skips non solids, the attacker itself, and weapons held by players.
@param thing Entity to burn.
@param time Burn length in seconds, players are capped at maxPlayerIgniteTime.
@param attacker Entity that gets the credit, and never burns from this.
@param inflictor Optional, the attacker's weapon or projectile.
@return true if it was set on fire.
---]]
function terminator_Extras.glee_IgniteThingSafe( thing, time, attacker, inflictor )
    if thing == attacker then return end
    if not thing:IsSolid() then return end
    if thing:IsWeapon() and IsValid( thing:GetOwner() ) and thing:GetOwner():IsPlayer() then return end

    if thing:IsPlayer() then
        time = math.min( time, maxPlayerIgniteTime )

    end

    thing:Ignite( time, 0, attacker, inflictor )
    return true

end

-- for single use weapons, call once it's used up
-- switches the holder to shove, then removes it
-- removing it straight away auto-switches to their next gun while attack's still held, and fires it
function terminator_Extras.glee_RemoveSpentWeapon( wep )
    local owner = wep:GetOwner()
    if IsValid( owner ) and owner:IsPlayer() then
        timer.Simple( 1, function()
            if not IsValid( wep ) then return end
            if not IsValid( owner ) then return end
            if owner:GetActiveWeapon() ~= wep then return end
            owner:SelectWeapon( "termhunt_hands" )

        end )
    end

    SafeRemoveEntityDelayed( wep, 2 )

end

-- Creates a prop_physics parented to `parent`, positioned/angled via local-space offsets.
-- On parent removal, the detail unparents, falls to the world, then is cleaned up.
function terminator_Extras.AttachParentedDetail( parent, toSpawn, localPos, localAng )
    local detail
    if isstring( toSpawn ) then
        detail = ents.Create( "prop_physics" )
        if not IsValid( detail ) then return end

        detail:SetModel( toSpawn )

    elseif IsValid( toSpawn ) then
        detail = toSpawn

    else
        return

    end

    detail:SetPos( parent:LocalToWorld( localPos ) )
    detail:SetAngles( parent:LocalToWorldAngles( localAng ) )
    detail:SetCollisionGroup( COLLISION_GROUP_WEAPON )
    detail:Spawn()
    detail:SetParent( parent )

    detail.glee_isGleeDetail = true
    detail.glee_gleeDetailParent = parent

    parent:CallOnRemove( "glee_detailFallOff_" .. detail:GetCreationID(), function( _, det )
        if not IsValid( det ) then return end
        if parent:Health() > 0 then SafeRemoveEntity( det ) return end  -- if parent is removed while still alive, delete it
        terminator_Extras.ParentedDetailFallOff( parent, det )

    end, detail )

    return detail

end

-- redirect uses to the parent
hook.Add( "PlayerUse", "glee_parentedDetailUseRedirect", function( ply, used )
    if not IsValid( used ) then return end

    local detailParent = used.glee_gleeDetailParent
    if not IsValid( detailParent ) then return end

    local parent = used:GetParent()
    if not IsValid( parent ) then return end

    detailParent:Use( ply, detailParent )

end )

hook.Add( "glee_presser_redirecttarget", "glee_parentedDetailUseRedirect", function( used )
    if not IsValid( used ) then return end

    local detailParent = used.glee_gleeDetailParent
    if not detailParent then return end
    if not IsValid( detailParent ) then return end

    local parent = used:GetParent()
    if not IsValid( parent ) then return end

    return detailParent

end )

-- lifetime is how long the fallen detail lasts, 35 seconds if nil, false keeps it
function terminator_Extras.ParentedDetailFallOff( parent, detail, lifetime )
    if not IsValid( parent ) or not IsValid( detail ) then return end
    local thePos = detail:GetPos()
    detail:SetParent()
    parent:RemoveCallOnRemove( "glee_detailFallOff_" .. detail:GetCreationID() )
    detail:SetPos( thePos )
    if lifetime ~= false then
        SafeRemoveEntityDelayed( detail, lifetime or 35 )

    end
    terminator_Extras.SmartSleepEntity( detail, 5 )

    detail.glee_isGleeDetail = nil
    detail.glee_gleeDetailParent = nil

    local detailsObj = detail:GetPhysicsObject()
    if not IsValid( detailsObj ) then return end
    detailsObj:Wake()

end