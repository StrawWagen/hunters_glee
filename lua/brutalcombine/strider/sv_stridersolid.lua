terminator_Extras = terminator_Extras or {}

-- what makes the strider solid, npc_strider's bone followers
-- a glee_strider_part for its body and each thigh and shin, a physics shadow dragged to where that piece is drawn
-- the server's bones are never posed, the client sets every one, so the pieces can't follow bones
-- they follow the legs as both sides work them out instead, see Knees and the spike in sh_striderlegs.lua
-- each piece's owner is the strider, so a trace that filters the strider skips its pieces too, its guns shoot past its own legs
--   and a blast reaches the strider through them, unowned, a piece that heavy would soak up the whole blast, see RadiusDamage
-- a leg moving through anything hits it, a stab near the tip, along the shin, a club anywhere else, see Contact
--
-- solid.Setup( ent ) from strider.Setup, solid.Think( ent, dt ) at the end of each think
-- solid.Remove( ent ) before it ragdolls, a ragdoll spawned inside its own pieces is flung
local solid = terminator_Extras.glee_StriderSolid or {}
terminator_Extras.glee_StriderSolid = solid
local legs = terminator_Extras.glee_StriderLegs
local strider = terminator_Extras.glee_Strider
local skewer = terminator_Extras.glee_StriderSkewer
local timing = terminator_Extras.glee_StriderTiming
local solidCfg = terminator_Extras.glee_StriderCfg.Solid
local stabCfg = terminator_Extras.glee_StriderCfg.Stab
local huntCfg = terminator_Extras.glee_StriderCfg.Hunt

--[[------------------------------------
    The pieces
    a leg's piece runs along its x, from the hip or the knee, its up is the knee's pole
--------------------------------------]]

-- a box along x, length long, widthFrom across at its start, widthTo at its end
local function taperedBox( length, widthFrom, widthTo )
    local a, b = widthFrom * 0.5, widthTo * 0.5
    return {
        Vector( 0, -a, -a ), Vector( 0, a, -a ), Vector( 0, -a, a ), Vector( 0, a, a ),
        Vector( length, -b, -b ), Vector( length, b, -b ), Vector( length, -b, b ), Vector( length, b, b ),
    }

end

local function bodyShape( ent )
    local mins, maxs = ent:GetCollisionBounds()
    local points = {}
    for _, x in ipairs( { mins.x, maxs.x } ) do
        for _, y in ipairs( { mins.y, maxs.y } ) do
            for _, z in ipairs( { mins.z, maxs.z } ) do
                points[#points + 1] = Vector( x, y, z )

            end
        end
    end
    return points

end

-- every piece, the body, then each leg's thigh and shin
-- widest, the widest it is across, for shoving
local pieces = { { key = "body", shape = bodyShape } }
for i, def in ipairs( legs.Defs ) do
    pieces[#pieces + 1] = {
        key = "thigh" .. i,
        leg = i,
        shape = function() return taperedBox( def.thigh, solidCfg.thighWidthAtHip, solidCfg.thighWidthAtKnee ) end,
        widest = function() return math.max( solidCfg.thighWidthAtHip, solidCfg.thighWidthAtKnee ) end,
    }
    pieces[#pieces + 1] = {
        key = "shin" .. i,
        leg = i,
        shin = true,
        shape = function() return taperedBox( def.shin, solidCfg.shinWidthAtKnee, solidCfg.shinWidthAtFoot ) end,
        widest = function() return math.max( solidCfg.shinWidthAtKnee, solidCfg.shinWidthAtFoot ) end,
    }

end

local function makePiece( ent, piece, pos, ang )
    local part = ents.Create( "glee_strider_part" )
    part:SetPos( pos )
    part:SetAngles( ang )
    part:SetOwner( ent )
    part:Spawn()
    part:Build( piece.shape( ent ) )
    return part

end

-- moves a piece over dt, making it if it's missing, the first think, or something removed it
local function movePiece( ent, piece, pos, ang, dt )
    local made = ent.glee_StriderPieces
    local part = made[piece.key]
    if not IsValid( part ) then
        made[piece.key] = makePiece( ent, piece, pos, ang )
        return

    end
    local phys = part:GetPhysicsObject()
    if IsValid( phys ) then phys:UpdateShadow( pos, ang, dt ) end

end

--[[------------------------------------
    Shoving
    whoever's still standing in a piece after it's hit them, out from under it, never into the floor
--------------------------------------]]

-- anyone that walks, not another strider, its own brain moves it
local function shovable( thing )
    if thing:IsPlayer() then
        return thing:Alive() and thing:GetMoveType() ~= MOVETYPE_NOCLIP and not thing:InVehicle()

    end
    if thing.glee_StriderState then return false end
    return thing:IsNPC() or thing:IsNextBot()

end

local shoveTrResult = {}
local shoveTrData = { output = shoveTrResult }

-- as far as by along dir, short of whatever's there, and a player's flung on out
local function shove( ent, thing, dir, by )
    local pos = thing:GetPos()
    local filter = { thing, ent }
    for _, part in pairs( ent.glee_StriderPieces ) do filter[#filter + 1] = part end

    shoveTrData.start = pos
    shoveTrData.endpos = pos + dir * by
    shoveTrData.mins, shoveTrData.maxs = thing:OBBMins(), thing:OBBMaxs()
    shoveTrData.mask = thing:IsPlayer() and MASK_PLAYERSOLID or MASK_NPCSOLID
    shoveTrData.filter = filter
    util.TraceHull( shoveTrData )
    if not shoveTrResult.StartSolid then thing:SetPos( shoveTrResult.HitPos ) end

    if not thing:IsPlayer() then return end
    -- only what they lack, it shoves every think they're still in it
    local lacking = solidCfg.shoveSpeed - thing:GetVelocity():Dot( dir )
    if lacking > 0 then thing:SetVelocity( dir * lacking ) end

end

--[[------------------------------------
    Contact
    whatever a piece meets, it hits, if it's moving through it fast enough, prop_sharpness's damage
    near a shin's tip, going along it, it stabs, anything else, the body included, clubs
    a stab on someone alive stamps them, dying they're skewered on it, see sh_striderskewer.lua
    a window it shatters, whatever the speed, the legs go through glass, see Glass in sv_striderfootholds.lua
    it doesn't spare anyone, enraged the hunt warns its own off, calm it steps round them, see Underfoot in sv_striderhunt.lua
    no sweep, a leg fast enough can pass between two thinks
--------------------------------------]]

-- a segment, { key, from, to, radius, leg, shin, fromVel, toVel }, key names its piece, leg and shin are nil for the body

-- what it can hit, someone who walks, a window, or a loose prop, nil for anything else
local function hittable( ent, thing )
    if shovable( thing ) then return "walker" end
    local class = thing:GetClass()
    if class == "func_breakable_surf" or class == "func_breakable" and thing:GetMaterialType() == MAT_GLASS then return "glass" end
    if thing:GetMoveType() ~= MOVETYPE_VPHYSICS or thing:IsRagdoll() then return end
    -- its own pieces, and every other strider's
    if thing:GetOwner() == ent or class == "glee_strider_part" then return end
    return "prop"

end

-- its legs killed someone, a while after it taunts, the e2's, one at a time
local function taunt( ent )
    local name = "glee_strider_taunt" .. ent:EntIndex()
    if timer.Exists( name ) then return end
    timer.Create( name, huntCfg.tauntAfterKillSeconds, 1, function()
        if IsValid( ent ) and ent:Health() > 0 then strider.TauntFX( ent ) end

    end )
end

-- seg hits thing at point, onSeg along it, 0 at from, 1 at to
local function hit( ent, seg, thing, point, onSeg, now )
    local hits = ent.glee_StriderHits
    local byThing = hits[thing] or {}
    hits[thing] = byThing
    local last = byThing[seg.key]
    if last and now - last < stabCfg.hitCooldown then return end

    local vel = LerpVector( onSeg, seg.fromVel, seg.toVel ) - thing:GetVelocity()
    local speed = vel:Length()
    if speed < stabCfg.leastSpeed then return end
    byThing[seg.key] = now
    local dir = vel / speed

    local axis = seg.to - seg.from
    local length = axis:Length()
    axis:Div( length )
    local along = ( 1 - onSeg ) * length
    local stabbed = seg.shin and along <= stabCfg.tipLength and dir:Dot( axis ) >= stabCfg.stabCone

    local creature = thing:IsPlayer() or thing:IsNPC() or thing:IsNextBot()
    if stabbed and creature then skewer.Stamp( thing, ent, seg.leg, along ) end
    local wasAlive = creature and thing:Health() > 0

    local damage = ( speed - stabCfg.leastSpeed ) * ( stabbed and stabCfg.stabSharpness or stabCfg.clubSharpness )
    local dmg = DamageInfo()
    dmg:SetAttacker( ent )
    dmg:SetInflictor( ent )
    dmg:SetDamage( damage )
    dmg:SetDamageType( stabbed and DMG_SLASH or DMG_CLUB )
    dmg:SetDamagePosition( point )
    dmg:SetDamageForce( dir * damage * 100 )
    strider.HitFX( ent, thing, point, dir, stabbed )
    thing:TakeDamageInfo( dmg )
    if wasAlive and ( not IsValid( thing ) or thing:Health() <= 0 ) then taunt( ent ) end
    if not IsValid( thing ) then return end

    -- thrown at the leg's speed, a player only what they lack
    local fling = math.min( speed, stabCfg.mostFling )
    if thing:IsPlayer() then
        local lacking = fling - thing:GetVelocity():Dot( dir )
        if lacking > 0 then thing:SetVelocity( dir * lacking ) end

    elseif not shovable( thing ) then
        local phys = thing:GetPhysicsObject()
        if IsValid( phys ) then phys:AddVelocity( dir * fling ) end

    end
end
hit = timing.Wrap( "hit", hit, function( _, seg, thing )
    return seg.key .. " on " .. thing:GetClass() .. " " .. ( thing:GetModel() or "" ) .. " " .. thing:Health() .. "hp"

end )

-- how far along seg pos is, 0 at from, 1 at to
local function fractionAlong( seg, pos )
    local axis = seg.to - seg.from
    local lengthSqr = axis:LengthSqr()
    if lengthSqr < 0.0001 then return 0 end
    return math.Clamp( ( pos - seg.from ):Dot( axis ) / lengthSqr, 0, 1 )

end

-- someone who walks, their hull as a column, round enough, hit by the first segment it overlaps, then shoved out of it
local function touchWalker( ent, segments, thing, now )
    local hullMins, hullMaxs = thing:OBBMins(), thing:OBBMaxs()
    local radius = math.max( hullMaxs.x, hullMaxs.y )
    local middle = ( hullMins.z + hullMaxs.z ) * 0.5
    local pos = thing:GetPos()
    local low = pos + Vector( 0, 0, math.min( hullMins.z + radius, middle ) )
    local high = pos + Vector( 0, 0, math.max( hullMaxs.z - radius, middle ) )

    for _, seg in ipairs( segments ) do
        local onSeg, onThem = legs.ClosestPoints( seg.from, seg.to, low, high )
        local need = seg.radius + radius
        if onSeg:DistToSqr( onThem ) >= need * need then continue end

        hit( ent, seg, thing, onSeg, fractionAlong( seg, onSeg ), now )
        if not IsValid( thing ) or not shovable( thing ) then return end

        local out = onThem - onSeg
        out.z = 0
        local across = out:Length()
        if across < 0.1 then
            out = ent:GetRight()
            across = 0

        else
            out:Div( across )

        end
        shove( ent, thing, out, need - across + 1 )
        return

    end
end

-- the first segment thing's in, by the point of it nearest that segment
-- returns the segment, that point, and the point on the segment, nil when it's in none
local function touching( segments, thing )
    local center = thing:WorldSpaceCenter()
    for _, seg in ipairs( segments ) do
        local onSeg = legs.ClosestPoints( seg.from, seg.to, center, center )
        local nearest = thing:NearestPoint( onSeg )
        onSeg = legs.ClosestPoints( seg.from, seg.to, nearest, nearest )
        if onSeg:DistToSqr( nearest ) < seg.radius * seg.radius then return seg, nearest, onSeg end

    end
end

-- a prop, the shadow pushes it, so it isn't shoved
local function touchProp( ent, segments, thing, now )
    local seg, nearest, onSeg = touching( segments, thing )
    if seg then hit( ent, seg, thing, nearest, fractionAlong( seg, onSeg ), now ) end

end

-- windows already broken, they stay where they were, FindInBox keeps finding them
local shattered = setmetatable( {}, { __mode = "k" } )

-- a window, any piece through it shatters it whole, at any speed, there are no footholds on glass, the legs go straight through, see Glass in sv_striderfootholds.lua
local function touchGlass( segments, thing )
    if shattered[thing] or not touching( segments, thing ) then return end

    shattered[thing] = true
    if thing:GetClass() == "func_breakable_surf" then
        -- x and y across the pane, 0 to 1, then a radius past any pane's size
        thing:Fire( "Shatter", "0.5 0.5 10000" )

    else
        thing:Fire( "Break" )

    end
end

local findInBox = timing.Wrap( "FindInBox", ents.FindInBox )

local function contact( ent, segments, now )
    local mins, maxs = Vector( math.huge, math.huge, math.huge ), Vector( -math.huge, -math.huge, -math.huge )
    local widest = 0
    for _, seg in ipairs( segments ) do
        for _, pos in ipairs( { seg.from, seg.to } ) do
            mins.x, mins.y, mins.z = math.min( mins.x, pos.x ), math.min( mins.y, pos.y ), math.min( mins.z, pos.z )
            maxs.x, maxs.y, maxs.z = math.max( maxs.x, pos.x ), math.max( maxs.y, pos.y ), math.max( maxs.z, pos.z )

        end
        widest = math.max( widest, seg.radius )

    end
    -- room for whoever's centre is outside it but their hull isn't
    local margin = Vector( widest + 64, widest + 64, widest + 64 )
    mins:Sub( margin )
    maxs:Add( margin )

    local found = findInBox( mins, maxs )
    if timing.On then timing.Work( "contact", #found ) end
    for _, thing in ipairs( found ) do
        if not IsValid( thing ) then continue end -- one hit before it, removed
        local kind = hittable( ent, thing )
        if kind == "walker" then
            touchWalker( ent, segments, thing, now )

        elseif kind == "prop" then
            touchProp( ent, segments, thing, now )

        elseif kind == "glass" then
            touchGlass( segments, thing )

        end
    end
end
contact = timing.Wrap( "contact", contact )

--[[------------------------------------
    Each think
--------------------------------------]]

-- how fast each end of each segment is going, from where it was last think, still the first
local function segmentSpeeds( ent, segments, now )
    local last = ent.glee_StriderLastSegments
    local since = last and now - last.time
    for _, seg in ipairs( segments ) do
        local was = last and last[seg.key]
        if was and since > 0 then
            seg.fromVel, seg.toVel = ( seg.from - was.from ) / since, ( seg.to - was.to ) / since

        else
            seg.fromVel, seg.toVel = Vector( 0, 0, 0 ), Vector( 0, 0, 0 )

        end
    end

    local kept = { time = now }
    for _, seg in ipairs( segments ) do kept[seg.key] = { from = seg.from, to = seg.to } end
    ent.glee_StriderLastSegments = kept

end

--[[---
    solid.Think
    @desc Drags every piece to where it's drawn now, over dt, makes any that are missing, and hits whatever they meet, see Contact.
    @param ent Entity
    @param dt number, seconds until the next think, 0 puts them there at once
---]]
function solid.Think( ent, dt )
    local now = CurTime()
    local segments = {}

    local mins, maxs = ent:GetCollisionBounds()
    local bodyRadius = math.min( maxs.y, maxs.z )
    movePiece( ent, pieces[1], ent:GetPos(), ent:GetAngles(), dt )
    segments[1] = {
        key = "body",
        from = ent:LocalToWorld( Vector( mins.x + bodyRadius, 0, 0 ) ),
        to = ent:LocalToWorld( Vector( maxs.x - bodyRadius, 0, 0 ) ),
        radius = bodyRadius,
    }

    for i = 2, #pieces, 2 do
        local thigh, shin = pieces[i], pieces[i + 1]
        local hip, knee, reached = legs.LegNow( ent, thigh.leg, now )
        local pole = legs.KneePole( ent, hip )

        movePiece( ent, thigh, hip, ( knee - hip ):AngleEx( pole ), dt )
        movePiece( ent, shin, knee, ( reached - knee ):AngleEx( pole ), dt )
        segments[#segments + 1] = { key = thigh.key, leg = thigh.leg, from = hip, to = knee, radius = thigh.widest() * 0.5 }
        segments[#segments + 1] = { key = shin.key, leg = shin.leg, shin = true, from = knee, to = reached, radius = shin.widest() * 0.5 }

    end

    segmentSpeeds( ent, segments, now )
    -- placed at once, it was just made, or moved by hand, it didn't swing through anyone
    if dt > 0 then contact( ent, segments, now ) end

end
solid.Think = timing.Wrap( "solid.Think", solid.Think )

--[[---
    solid.Remove
    @desc Removes every piece, the next solid.Think makes them again.
    @param ent Entity
---]]
function solid.Remove( ent )
    local made = ent.glee_StriderPieces
    if not made then return end
    for key, part in pairs( made ) do
        if IsValid( part ) then part:Remove() end
        made[key] = nil

    end
end

--[[---
    solid.Setup
    @desc Gives it its pieces, from strider.Setup, only adds what's missing.
    @param ent Entity
---]]
function solid.Setup( ent )
    ent.glee_StriderPieces = ent.glee_StriderPieces or {}
    ent.glee_StriderHits = ent.glee_StriderHits or setmetatable( {}, { __mode = "k" } ) -- [thing] = { [piece key] = when it last hit them }
    ent:CallOnRemove( "glee_stridersolid", function( removed ) solid.Remove( removed ) end )
    solid.Think( ent, 0 )

end
