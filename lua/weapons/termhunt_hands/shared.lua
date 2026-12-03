SWEP.Author         = "Straw W Wagen.\nViewmodel by Reshed\nBased off of pac3 hands."
SWEP.Contact         = ""
SWEP.Purpose         = "To shove"
SWEP.Instructions   = "Left click to shove"
SWEP.PrintName      = "Hands"
SWEP.DrawAmmo       = false
SWEP.DrawCrosshair    = true
SWEP.DrawWeaponInfoBox = false

SWEP.SlotPos          = 1
SWEP.Slot             = 0

SWEP.Spawnable        = true
SWEP.AdminSpawnable    = false
SWEP.Category = "Hunter's Glee"

SWEP.AutoSwitchTo    = false
SWEP.AutoSwitchFrom    = true
SWEP.Weight         = 1

SWEP.HoldType = "normal"

SWEP.Primary.ClipSize      = -1
SWEP.Primary.DefaultClip   = -1
SWEP.Primary.Automatic     = true
SWEP.Primary.Ammo          = "none"

SWEP.Secondary.ClipSize    = -1
SWEP.Secondary.DefaultClip = -1
SWEP.Secondary.Automatic   = true
SWEP.Secondary.Ammo        = "none"

SWEP.ViewModel = "models/glee/weapons/hands/glee_stronwagen_hands.mdl"
SWEP.ViewModelFOV = 80
SWEP.UseHands = true

if CLIENT then
    function SWEP:HintPostStack()
        local owner = self:GetOwner()

        if not owner.glee_DefinitelySprinted then
            return true, "Keep running straight forward to build up momentum!"

        elseif not GAMEMODE:HasLearnedLesson( "Shoved" ) then
            local nwBool = owner:GetNW2Bool( "gleeshove_primaryattacked", false )
            if not nwBool then
                return true, "Primary attack something to shove it!"

            elseif nwBool then
                GAMEMODE:LearnLesson( "Shoved" )

            end
        end
    end
else
    resource.AddFile( "materials/entities/termhunt_hands.png" )

end

function SWEP:DrawHUD()             end
function SWEP:PrintWeaponInfo()     end

function SWEP:DrawWeaponSelection( x, y, w, _, a )
    draw.SimpleText( "C", "creditslogo", x + w / 2, y, Color( 255, 220, 0, a ), TEXT_ALIGN_CENTER )

end

function SWEP:DrawWorldModel()                          end
function SWEP:DrawWorldModelTranslucent()              end
function SWEP:Reload()                    return false end
function SWEP:Holster()                    return true  end
function SWEP:ShouldDropOnDie()            return false end

SWEP.ShoveSounds1 = {
    "physics/body/body_medium_impact_hard1.wav",
    "physics/body/body_medium_impact_hard2.wav",
    "physics/body/body_medium_impact_hard3.wav",
    "physics/body/body_medium_impact_hard4.wav",
    "physics/body/body_medium_impact_hard5.wav",
    "physics/body/body_medium_impact_hard6.wav",
}
SWEP.ShoveSounds2 = {
    "physics/cardboard/cardboard_box_impact_hard6.wav",
    "weapons/slam/throw.wav",
}


function SWEP:ShoveSound( PitMod )
    PitMod = PitMod or 0
    local Sound1 = table.Random( self.ShoveSounds1 )
    local Sound2 = table.Random( self.ShoveSounds2 )
    local owner = self:GetOwner()
    owner:EmitSound( Sound1, 66, math.random( 100, 120 ) + PitMod, 1, CHAN_STATIC )
    owner:EmitSound( Sound2, 70, math.random( 60, 80 ) + PitMod, 1, CHAN_STATIC )

end

function SWEP:Initialize()
    self:SetHoldType( self.HoldType )

    self:DrawShadow( false )
end

function SWEP:Deploy()
    self:SetNextPrimaryFire( CurTime() + 0.5 )
    self.Thinking = true
    return true
end

function SWEP:Think()
end

function SWEP:CanPrimaryAttack()
    if self:GetNextPrimaryFire() > CurTime() then return false end
    return true
end

function SWEP:SecondaryAttack()
    if not self:CanPrimaryAttack() then return end
    self:PrimaryAttack( 0.25 )

end

function SWEP:ShoveAnim()
    timer.Simple( 0, function()
        if not IsValid( self ) then return end
        local owner = self:GetOwner()
        if not IsValid( owner ) then return end
        owner:DoAnimationEvent( ACT_GMOD_GESTURE_MELEE_SHOVE_2HAND )

    end )
end

function SWEP:MissAnim()
    timer.Simple( 0, function()
        if not IsValid( self ) then return end
        local owner = self:GetOwner()
        if not IsValid( owner ) then return end
        owner:DoAnimationEvent( ACT_FLINCH )

    end )
end

local vecZero = Vector( 0, 0, 0 )
local angZero = Angle( 0, 0, 0 )
local maxBounceSpeed = 800 -- running into a wall and shoving bounces you back at your run-in speed, up to this

function SWEP:PrimaryAttack( firstMul )
    if not SERVER then return end
    if not self:CanPrimaryAttack() then return end

    local owner = self:GetOwner()
    if IsValid( owner ) and owner:InVehicle() then return end

    firstMul = firstMul or 1

    local pitchAdded = math.abs( firstMul - 1 ) * 5

    local NoHit = nil
    local AimVector = owner:GetAimVector()
    local ShootPos = owner:GetShootPos()
    local Filter = owner:GetChildren()
    Filter[#Filter + 1] = owner

    local TraceDat = {
        filter = Filter,
        start = ShootPos,
        endpos = ShootPos + AimVector * 50,
        mins = -Vector( 10, 10, 10 ),
        maxs = Vector( 10, 10, 10 ),
    }
    local Trace = util.TraceHull( TraceDat )
    local Hit = Trace.Entity

    local forceDir = ( AimVector * 0.5 ) + ( Trace.Normal * 0.5 )

    if IsValid( Hit ) then
        self:SendWeaponAnim( ACT_VM_PRIMARYATTACK_1 )

        local parent = Hit:GetParent()
        if IsValid( parent ) and IsValid( parent:GetPhysicsObject() ) then
            Hit = parent

        end
        hook.Run( "glee_shover_preshove", Hit, owner )
        local Phys = Hit:GetPhysicsObject()
        if Phys and IsValid( Phys ) then
            local Force = Vector( forceDir.x, forceDir.y, forceDir.z )
            Force.z = math.Clamp( forceDir.z, 0.5, 1 )
            self:ShoveSound( pitchAdded )
            if Hit:IsPlayer() then
                Force = Force * 500
                if not Hit:InVehicle() then
                    Hit:SetVelocity( ( Hit:GetVelocity() * 0.5 ) + Force * firstMul )

                end
                owner:SetVelocity( owner:GetVelocity() + -( Force * 0.25 ) * firstMul )
                self:SetNextPrimaryFire( CurTime() + 1 )
                if GAMEMODE.BlameForFallDamage then
                    GAMEMODE:BlameForFallDamage( Hit, owner, self )

                end
            else
                local PlyForce = -Force * 125
                Force = Force * math.Clamp( Phys:GetMass() / 400, 0.25, 1 )
                Force = Force * 40000
                Phys:ApplyForceOffset( Force * firstMul, Trace.HitPos )
                owner:SetVelocity( owner:GetVelocity() + PlyForce * firstMul )

                self:SetNextPrimaryFire( CurTime() + 0.8 )

                if Hit:IsPlayerHolding() then
                    Hit:ForcePlayerDrop()

                end
            end
            owner:ViewPunch( Angle( -15, 0, 0 ) * firstMul )
            self:ShoveAnim()

        else
            NoHit = true

        end
        hook.Run( "glee_shover_shove", Hit, owner )

    elseif Hit:IsWorld() and not Trace.HitSky and owner:GetEyeTrace().HitWorld then -- check eyetrace too, make sure we dont do the 5 sec cooldown when they just barely missed an entity
        local mul = -150
        mul = mul * ( owner.parkourForce or 0.3 )
        local Force = forceDir * mul * firstMul

        self:SetNextPrimaryFire( CurTime() + 2.2 )
        self:ShoveSound( -15 + pitchAdded )
        owner:ViewPunch( Angle( -20, 0, 0 ) * firstMul )
        self:ShoveAnim()

        local ownersVel = owner:GetVelocity()

        -- z dropped, so jumping or falling with no sideways motion still pushes straight back
        local flatVel = Vector( ownersVel.x, ownersVel.y, 0 )
        local movementDir = flatVel:GetNormalized()
        local product = movementDir:Dot( forceDir )
        local towardsWall = product > 0.9 -- forceDir is the aim, so positive is into the wall
        if product > 0.35 or product < -0.9 or flatVel:Length() <= 50 then
            self:SendWeaponAnim( ACT_VM_HITCENTER )

        else
            -- x is forward, y is left
            local localVel = WorldToLocal( ownersVel, angZero, vecZero, owner:EyeAngles() )
            local isLeft = localVel.y > 0
            if isLeft then
                self:SendWeaponAnim( ACT_VM_HITLEFT )

            else
                self:SendWeaponAnim( ACT_VM_HITRIGHT )

            end
        end

        -- SetVelocity adds on players, so -flatVel cancels the run-in, then the bounce is added on top
        -- flatVel keeps z out of it, falling at a wall shouldn't launch you up
        local finalVel
        if towardsWall then
            local bounceSpeed = math.min( flatVel:Length(), maxBounceSpeed )
            finalVel = -flatVel + ( -movementDir * bounceSpeed ) + Force

        else
            finalVel = ( ownersVel * 0.4 ) + Force

        end
        owner:SetVelocity( finalVel )
        timer.Simple( 0, function()
            print( owner:GetVelocity() )

        end )

    else
        NoHit = true

    end
    if NoHit then
        self:SetNextPrimaryFire( CurTime() + 0.5 )
        owner:ViewPunch( Angle( -1, 0, 0 ) )
        owner:EmitSound( "weapons/slam/throw.wav", 66, 120 )
        self:MissAnim()

    else
        if firstMul >= 1 then
            owner:SetNW2Bool( "gleeshove_primaryattacked", true )

        else
            owner:SetNW2Bool( "gleeshove_secondaryattacked", true )

        end
    end
end

function SWEP:OnDrop()
    if SERVER then
        self:Remove()
    end
end

-- Sprinting on hands
-- hold sprint and run straight, and speed ramps up to 200 past run speed
-- turning, strafing, crouching or hitting a wall drops you back to run speed
--
-- means the fastest way for a default player to move is with carefully steered foreward momentum
-- breaks the stupid looking boring jump spam muscle memory of gmod sandbox players
-- bhopping still wins, it just needs upgrades
-- no weapon out while you do it, high risk, high reward
do
    local CurTime = CurTime
    local IsValid = IsValid
    local entMeta = FindMetaTable( "Entity" )
    local sprintingUntil = {}
    local earnedSpeed = {}
    local newSpeeds = {}
    local lastYaw = {}

    local isGlee = GAMEMODE.IsReallyHuntersGlee

    local allowedTurnRate = 10
    local fullSprintSpeedAdd = 200 -- doesn't buff quite up to this, probably the engine trying to slow down the player
    local startPlayingFastRun = fullSprintSpeedAdd / 4
    local sprintRamp = 1.22 -- speed multiplies by this every second, about 3 seconds to full sprint
    local sprintRampPerTick = sprintRamp ^ engine.TickInterval()

    if isGlee then
        function GAMEMODE:GetFullBoostedSprint( ply )
            local boost = earnedSpeed[ply]
            return boost

        end
    end

    function SWEP:TranslateActivity( act )
        local fastRunning
        if act == ACT_MP_RUN then
            local owner = entMeta.GetOwner( self )
            if IsValid( owner ) and entMeta.OnGround( owner ) and ( not isGlee or not owner:IsPlayingTaunt2() ) then
                local add = 0.1 + owner:Ping() / 100
                sprintingUntil[owner] = CurTime() + add
                local speedLengthSqr = owner:GetVelocity():LengthSqr()
                local thresholdSqr = ( owner:GetRunSpeed() + startPlayingFastRun ) ^ 2
                fastRunning = speedLengthSqr > thresholdSqr
                if CLIENT and fastRunning then
                    owner.glee_DefinitelySprinted = true

                end
            end
        end
        if fastRunning then
            return ACT_HL2MP_RUN_FAST

        end
        return act

    end

    local function cleanup( ply )
        sprintingUntil[ply] = nil
        earnedSpeed[ply] = nil
        newSpeeds[ply] = nil
        lastYaw[ply] = nil

    end

    hook.Add( "Move", "glee_hands_sprint", function( ply, mv )
        if not sprintingUntil[ply] then return end
        if sprintingUntil[ply] < CurTime() then
            if earnedSpeed[ply] then
                newSpeeds[ply] = 0
                lastYaw[ply] = nil

            end
            return

        end
        if not mv:KeyDown( IN_SPEED ) then
            newSpeeds[ply] = 0
            return

        end

        local curYaw = mv:GetAngles().y

        -- turning camera breaks boost
        if lastYaw[ply] and math.abs( math.AngleDifference( curYaw, lastYaw[ply] ) ) > allowedTurnRate then
            newSpeeds[ply] = 0
            lastYaw[ply] = curYaw
            return

        end
        lastYaw[ply] = curYaw

        local onGround = entMeta.OnGround( ply )
        -- dont mess with movement if they're in air
        if not onGround then return end

        -- if on ground and not going forward anymore, remove speedboost
        if
            onGround and (
                not mv:KeyDown( IN_FORWARD )
                or mv:KeyDown( IN_BACK )
                or mv:KeyDown( IN_MOVELEFT )
                or mv:KeyDown( IN_MOVERIGHT )
                or mv:KeyDown( IN_DUCK )
            )
        then
            newSpeeds[ply] = 0
            return

        end

        local runSpeed = ply:GetRunSpeed()
        local fullSprintSpeed = runSpeed + fullSprintSpeedAdd

        local vel = mv:GetVelocity()
        local actualSpeed = vel:Length()
        if actualSpeed < runSpeed * 0.9 then -- hit a wall or smth
            newSpeeds[ply] = 0
            return

        end

        local oldSpeed = earnedSpeed[ply] or runSpeed
        local newSpeed = math.Clamp( oldSpeed * sprintRampPerTick, 0, fullSprintSpeed )

        newSpeeds[ply] = newSpeed


        local fwd
        if onGround then
            fwd = mv:GetAngles():Forward()
            fwd.z = 0
            fwd:Normalize()

        else
            fwd = vel:GetNormalized()

        end

        vel.x = fwd.x * newSpeed
        vel.y = fwd.y * newSpeed
        mv:SetVelocity( vel )

    end )

    hook.Add( "FinishMove", "glee_hands_sprint_finishmove", function( ply )
        if not newSpeeds[ply] then return end
        if not IsFirstTimePredicted() then return end
        local newVal = newSpeeds[ply]
        if newVal <= 0 then
            newVal = nil

        end
        earnedSpeed[ply] = newVal
        newSpeeds[ply] = nil

    end )

    local baseStepTime = 400
    local baseSpeed    = 250
    hook.Add( "PlayerStepSoundTime", "glee_hands_sprintsteps", function( ply )
        local speed = earnedSpeed[ply]
        if not speed then return end

        local time = baseStepTime * ( baseSpeed / speed )

        return time

    end )

    if SERVER then
        hook.Add( "PlayerFootstep", "glee_hands_sprintstepshake", function( ply, _, foot )
            local speed = earnedSpeed[ply]
            if not speed then return end

            local boost = speed - ply:GetRunSpeed()

            local pitch = -boost / 750
            local yaw = pitch / 2
            if foot == 0 then -- left
                yaw = -yaw

            end

            ply:ViewPunch( Angle( pitch, yaw ) )

        end )
        hook.Add( "PlayerDisconnected", "glee_hands_sprint_cleanup", function( ply )
            cleanup( ply )

        end )
    elseif CLIENT then
        function SWEP:CalcView( ply, _pos, _ang, fov )
            local speed = earnedSpeed[ply]
            if speed then
                local boost = speed - ply:GetRunSpeed()
                local fovDivisorBite = ply:GetFOV() / 2 -- bigger bite if players have wider default fov
                local fovBite = boost / ( 200 - fovDivisorBite )
                fov = fov - fovBite

            end
            return _pos, _ang, fov

        end
    end
end