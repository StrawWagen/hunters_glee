
AddCSLuaFile( "cl_init.lua" )
AddCSLuaFile( "shared.lua" )
AddCSLuaFile()

include( "shared.lua" )

/*---------------------------------------------------------
   Name: Initialize
   Desc: First function called. Use to set up your entity
---------------------------------------------------------*/
function ENT:Initialize()

    self:SetUseType( CONTINUOUS_USE )

    self:SetModel( "models/crossbow_bolt.mdl" )
    self.DoNotDuplicate = true

end

function ENT:Attach( pos, ang, ent1, bone1, ent2, theConstraint )
    self:SetPos( pos )
    self:SetAngles( ang )
    self:SetParentPhysNum( bone1 )
    self:SetParent( ent1 )

    self.realConstraint = theConstraint
    self.mainEnt = ent1
    self.secondEnt = ent2

    local constraintsNails = theConstraint.huntersGLEE_NAILS or {}
    table.insert( constraintsNails, self )
    theConstraint.huntersGLEE_NAILS = constraintsNails

    theConstraint:CallOnRemove( "constraint_removeallmynails", function()
        if not theConstraint.huntersGLEE_NAILS then return end
        for _, currNail in ipairs( theConstraint.huntersGLEE_NAILS ) do
            if not IsValid( currNail ) then continue end
            currNail:Break()

        end
    end )
end

local invis = Color( 255, 255, 255, 0 )

function ENT:UpdateConstraints()
    local ent = self.mainEnt
    if not IsValid( ent ) then return end

    local phys = ent:GetPhysicsObject()

    if not phys then return end
    if not phys:IsValid() then return end

    local frozen = not phys:IsMotionEnabled()
    local aSolidAnchor = nil

    -- find world nails
    if ent.huntersglee_breakablenails then
        for _, nail in pairs( ent.huntersglee_breakablenails ) do
            if nail.secondEnt:IsWorld() then
                aSolidAnchor = true

            end
        end
    end
    if aSolidAnchor and not frozen then
        phys:EnableMotion( false )

    elseif not aSolidAnchor and frozen then
        phys:EnableMotion( true )

    end
end

function ENT:Detach()
    local fake = ents.Create( "prop_physics" )
    fake:SetModel( "models/Items/CrossbowRounds.mdl" )
    fake:SetPos( self:GetPos() )
    fake:SetAngles( self:GetAngles() )
    fake:SetCollisionGroup( COLLISION_GROUP_DEBRIS )
    fake:Spawn()

    fake:SetRenderMode( RENDERMODE_TRANSCOLOR )
    fake:SetColor( invis )

    local obj = fake:GetPhysicsObject()
    obj:ApplyForceCenter( self:GetForward() * -1000 )
    obj:SetMaterial( "Metal" )

    self:SetParent( fake )
    self:DeleteOnRemove( fake )

    self:UpdateConstraints()
    SafeRemoveEntityDelayed( self, 10 )

end

function ENT:Strain()
    self:EmitSound( "physics/metal/metal_box_strain" .. math.random( 1, 4 ) .. ".wav", 80, 100, 1, CHAN_STATIC )

end

function ENT:Break()

    self.glee_Broken = true -- it's out, nothing left to pull

    SafeRemoveEntity( self.realConstraint )

    local Sparks = EffectData()
    Sparks:SetOrigin( self:GetPos() )
    Sparks:SetMagnitude( 2 )
    Sparks:SetScale( 1 )
    Sparks:SetRadius( 6 )
    util.Effect( "Sparks", Sparks )

    self:EmitSound( "physics/metal/metal_box_strain" .. math.random( 1, 4 ) .. ".wav", 80, 200, 1, CHAN_STATIC )

    if IsValid( self.mainEnt ) then
        self:unregister( self.mainEnt )
        self:EmitSound( "physics/metal/metal_box_impact_hard" .. math.random( 1, 3 ) .. ".wav", 80, math.random( 70, 90 ), 1, CHAN_STATIC )
        util.ScreenShake( self:GetPos(), 10, 20, 0.1, 700, true )

    end
    if IsValid( self.secondEnt ) then
        self:unregister( self.secondEnt )
        self:EmitSound( "physics/metal/metal_box_impact_hard" .. math.random( 1, 3 ) .. ".wav", 80, math.random( 70, 90 ), 1, CHAN_STATIC )
        util.ScreenShake( self:GetPos(), 10, 20, 0.1, 700, true )

    end

    self:Detach()

end

-- terminators bust a door by hiding it and everything on it, then dropping a physics copy
function ENT:MoveToBustedDoor( busted )
    local weld = self.realConstraint
    if weld and not self.glee_Broken then -- nothing left to hold shut
        if IsValid( weld ) and weld.huntersGLEE_NAILS then
            table.RemoveByValue( weld.huntersGLEE_NAILS, self ) -- or removing it breaks us

        end
        SafeRemoveEntity( weld )
        if IsValid( self.mainEnt ) then self:unregister( self.mainEnt ) end
        if IsValid( self.secondEnt ) then self:unregister( self.secondEnt ) end
        self.realConstraint, self.mainEnt, self.secondEnt = nil, nil, nil

    end
    self.glee_Stuck = true -- just stuck in it now, can still be pulled
    self.terminator_busteddoor = nil
    self:SetNoDraw( false )
    self:SetNotSolid( false )
    self:SetParent( nil )
    self:SetParentPhysNum( 0 )
    self:SetParent( busted )

    -- runs before the engine deletes a removed entity's children, so we get off in time
    busted:CallOnRemove( "glee_dropnail" .. self:GetCreationID(), function()
        if IsValid( self ) then self:Break() end

    end )
end

-- there's no hook for a door being busted, so wrap the function that does it
local function watchForBustedDoors()
    local dehinge = terminator_Extras.glee_OriginalDehingeDoor or terminator_Extras.DehingeDoor
    if not dehinge then return end
    terminator_Extras.glee_OriginalDehingeDoor = dehinge

    terminator_Extras.DehingeDoor = function( attacker, door, noCollided )
        local busted = dehinge( attacker, door, noCollided )
        if IsValid( busted ) then
            for _, child in ipairs( door:GetChildren() ) do
                if child.MoveToBustedDoor then child:MoveToBustedDoor( busted ) end

            end
        end
        return busted

    end
end
hook.Add( "InitPostEntity", "glee_nails_busteddoors", watchForBustedDoors )
watchForBustedDoors() -- for autorefresh

local dmgAbsorb
local dmgAbsorbDefault = 0.9
local dmgAbsorbCvar = CreateConVar( "huntersglee_nail_damageabsorbratio", -1, { FCVAR_ARCHIVE, FCVAR_NOTIFY }, "How much damage should nails absorb? -1 for default, " .. tostring( dmgAbsorbDefault ), -1, 1 )
local function handleDmgAbsorb()
    if dmgAbsorbCvar:GetInt() < 0 then
        dmgAbsorb = dmgAbsorbDefault

        return

    end
    dmgAbsorb = dmgAbsorbCvar:GetFloat()

end
handleDmgAbsorb()
cvars.AddChangeCallback( "huntersglee_nail_damageabsorbratio", handleDmgAbsorb, "updatecvar" )

local maxDamageToBreak
local maxDamageToBreakDefault = 190
local maxDamageToBreakCvar = CreateConVar( "huntersglee_nail_maxdamagetobreak", -1, { FCVAR_ARCHIVE, FCVAR_NOTIFY }, "Damage events above this threshold will always break a nail. -1 for default," .. tostring( maxDamageToBreakDefault ), -1, 1000 )
local function handleMaxDamageToBreak()
    if maxDamageToBreakCvar:GetInt() < 0 then
        maxDamageToBreak = maxDamageToBreakDefault

        return

    end
    maxDamageToBreak = maxDamageToBreakCvar:GetInt()

end
handleMaxDamageToBreak()
cvars.AddChangeCallback( "huntersglee_nail_maxdamagetobreak", handleMaxDamageToBreak, "updatecvar" )


-- tough nails hold through some of the hits that would break a normal one
-- counted in hits, a hunter's hit beats any bigger roll
local function nailGivesWay( nail )
    if not nail.glee_NailStrength then return true end

    -- 2.5 is 2 or 3 hits
    nail.glee_HitsLeft = ( nail.glee_HitsLeft or math.floor( nail.glee_NailStrength + math.random() ) ) - 1
    return nail.glee_HitsLeft <= 0

end

hook.Add( "EntityTakeDamage", "nail_break_when_nailed_damaged", function( target, dmg )
    if not target.huntersglee_breakablenails then return end

    -- stupid bug, bot crushes off all nails at once
    if dmg:IsDamageType( DMG_CRUSH ) and IsValid( dmg:GetAttacker() ) and dmg:GetAttacker().isTerminatorHunterBased and IsValid( dmg:GetInflictor() ) and dmg:GetInflictor().isTerminatorHunterBased then return end

    -- randomly break nails, if lots of damage then break reliably
    local damage = dmg:GetDamage()

    if dmg:IsExplosionDamage() then
        damage = damage * 2

    end
    if dmg:IsDamageType( DMG_DISSOLVE ) then
        damage = damage / 8

    end

    local done = 0

    -- go thru all nails until all damage is absorbed
    while damage > 0 and done < 1000 do
        done = done + 1
        -- nail's health, breaks if this roll is less than damage
        local bite = math.random( 1, maxDamageToBreak )
        tempDamage = damage - bite
        if not target.huntersglee_breakablenails then
            break

        end
        local randNail, nailsKey = table.Random( target.huntersglee_breakablenails )
        if IsValid( randNail ) then
            if tempDamage > 0 and nailGivesWay( randNail ) then
                randNail:Break()
                local amountPropAbsorbs = 1 - dmgAbsorb
                dmg:ScaleDamage( amountPropAbsorbs ) -- nails absorb damage!
                damage = tempDamage
                if GAMEMODE.PanicSource then
                    GAMEMODE:PanicSource( randNail:GetPos(), 10, 100 ) -- its scary to be next to breaking nails!

                end
            else
                randNail:Strain()
                dmg:ScaleDamage( 0 )
                break

            end
        else
            if table.Count( target.huntersglee_breakablenails ) > 0 then
                target.huntersglee_breakablenails[nailsKey] = nil

            else
                target.huntersglee_breakablenails = nil
                target:SetNW2Bool( "glee_Nailed", false )
                break

            end
        end
    end
end )

-- doesn't seem to work
function ENT:Use( user )
    if not user:IsPlayer() then return end

    self:Break()

end