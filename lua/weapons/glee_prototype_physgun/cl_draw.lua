local className = "glee_prototype_physgun"

terminator_Extras.glee_CL_SetupSwep( SWEP, className, "vgui/hud/killicon/" .. className .. ".png" )
language.Add( "GLEE_STRONG_NAILS_ammo", "Heavy Nails" )

function SWEP:CustomAmmoDisplay()
    local owner = self:GetOwner()
    if not IsValid( owner ) then return end

    return {
        Draw = true,
        PrimaryClip = self:NailCount()
    }
end

function SWEP:HintPostStack()
    local owner = self:GetOwner()
    if not IsValid( owner ) then return end

    if self:NailCount() <= 0 then return true, "OUT OF NAILS\nRELOAD while looking at one you fired to rip it back.\nOr buy more in the shop..." end
    if not owner:GetNW2Bool( "glee_protophys_fired", false ) then return true, "SECONDARY ATTACK to fire a nail.\nHold it to rev up a barrage." end
    if not owner:GetNW2Bool( "glee_protophys_lifted", false ) then return true, "Hold PRIMARY ATTACK to lift light things.\nNothing alive..." end
    if IsValid( self:GetHeldEnt() ) and not owner:GetNW2Bool( "glee_protophys_turned", false ) then return true, "Hold USE and move the mouse to turn it." end
    if not owner:GetNW2Bool( "glee_protophys_ripped", false ) then return true, "RELOAD while looking at your nail to rip it back out." end

end

-- The model -------------------------------------------------------------

-- both models show these, so they move on once a frame, whichever is drawn
function SWEP:AnimateModel()
    if self.glee_animFrame == FrameNumber() then return end
    self.glee_animFrame = FrameNumber()

    local frameTime = FrameTime()
    local beaming = self:GetBeamActive() or IsValid( self:GetRipNail() )
    local revFraction = self:RevFraction()
    local revving = self:GetRevving()

    self.glee_claws = math.Approach( self.glee_claws or 0, beaming and 1 or 0, frameTime * 7 )

    local idleSpeed = IsValid( self:GetOwner() ) and 0.1 or 0 -- lies still when dropped
    local rotorSpeed = beaming and 1 or idleSpeed
    if revving then
        rotorSpeed = Lerp( revFraction, 1, 4 )

    end
    -- winds down rather than dropping straight to the slower speed
    rotorSpeed = math.max( rotorSpeed, ( self.glee_rotorSpeed or 0 ) - frameTime * 1.8 )
    self.glee_rotorSpeed = rotorSpeed
    self.glee_rotor = ( ( self.glee_rotor or 0 ) + frameTime * rotorSpeed ) % 1

    local gaugeTarget = beaming and 0.45 or 0
    if revving then
        gaugeTarget = 1

    end
    self.glee_gauge = math.Approach( self.glee_gauge or 0, gaugeTarget, frameTime * 1.5 )

end

function SWEP:PreDrawViewModel( vm )
    self:AnimateModel()

    vm:SetPoseParameter( "active", self.glee_claws )
    vm:SetPoseParameter( "rotor", self.glee_rotor )
    vm:SetPoseParameter( "gauge", self.glee_gauge )
    vm:InvalidateBoneCache()

end

-- the world model has no rotor pose, its bone gets turned instead
function SWEP:DrawWorldModel( flags )
    self:AnimateModel()

    local bone = self:LookupBone( "Physgun_Rotator" )
    if bone then
        local yaw = self.glee_rotor * 360
        if yaw > 180 then -- 180, then round to -179
            yaw = yaw - 360

        end
        self:ManipulateBoneAngles( bone, Angle( 0, yaw, 0 ) )

    end
    self:DrawModel( flags )

end

-- The beam --------------------------------------------------------------

local beamMaterial = Material( "models/glee/physgun_beta/physbeam" )
local beamSegments = 16
local beamWidth = 8

-- where the beam leaves the gun, true when that's on the viewmodel
local function beamStart( wep, owner )
    if owner == LocalPlayer() and not owner:ShouldDrawLocalPlayer() then
        local vm = owner:GetViewModel()
        local att = IsValid( vm ) and vm:GetAttachment( 1 )
        if att then return att.Pos, true end

    end

    local att = wep:GetAttachment( wep:LookupAttachment( "core" ) )
    if att then return att.Pos, false end

    return owner:GetShootPos(), false

end

local function beamEnd( wep, owner )
    local nail = wep:GetRipNail()
    if IsValid( nail ) then return nail:GetPos() end

    local held = wep:GetHeldEnt()
    if IsValid( held ) then return held:LocalToWorld( wep:GetHeldOffset() ) end

    local start = owner:GetShootPos()
    return util.TraceLine( {
        start = start,
        endpos = start + owner:GetAimVector() * wep.GrabRange,
        filter = owner,
        mask = MASK_SHOT,
    } ).HitPos

end

local function drawBeam( wep, owner )
    local from, onViewModel = beamStart( wep, owner )
    local to = beamEnd( wep, owner )
    -- bends from where they're aiming to where it's caught
    local bend = from + owner:GetAimVector() * ( from:Distance( to ) * 0.5 )
    local scroll = CurTime() % 1

    if onViewModel then cam.IgnoreZ( true ) end

    render.SetMaterial( beamMaterial )
    render.StartBeam( beamSegments + 1 )
    for i = 0, beamSegments do
        local t = i / beamSegments
        local omt = 1 - t
        local pos = from * ( omt * omt ) + bend * ( 2 * t * omt ) + to * ( t * t )
        render.AddBeam( pos, beamWidth, scroll - t, color_white )

    end
    render.EndBeam()

    if onViewModel then cam.IgnoreZ( false ) end

end

hook.Add( "PostDrawTranslucentRenderables", "glee_prototype_physgun_beam", function( drawingDepth, _, drawingSkybox3D )
    if drawingDepth or drawingSkybox3D then return end

    for _, ply in player.Iterator() do
        local wep = ply:GetActiveWeapon()
        if not IsValid( wep ) or wep:GetClass() ~= className or wep:IsDormant() then continue end
        if not wep:GetBeamActive() and not IsValid( wep:GetRipNail() ) then continue end

        drawBeam( wep, ply )

    end
end )

-- Loops -----------------------------------------------------------------
-- every tick, work out what should be playing and make it so

local scanningLoop = "hunters_glee/physgun_beta/physgun_loop2.wav"
local lockedLoop = "hunters_glee/physgun_beta/physgun_loop1.wav"
local motorLoop = "vehicles/airboat/fan_motor_fullthrottle_loop1.wav"

function SWEP:StopBeamLoop()
    if self.glee_beamLoop then
        self.glee_beamLoop:Stop()

    end
    self.glee_beamLoop = nil
    self.glee_beamLoopPath = nil

end

function SWEP:StopMotorLoop()
    if self.glee_motorLoop then
        self.glee_motorLoop:Stop()

    end
    self.glee_motorLoop = nil
    self.glee_motorPitch = nil

end

function SWEP:StopLoopSounds()
    self:StopBeamLoop()
    self:StopMotorLoop()

end

function SWEP:UpdateLoopSounds()
    local beamPath
    if IsValid( self:GetRipNail() ) or IsValid( self:GetHeldEnt() ) then
        beamPath = lockedLoop

    elseif self:GetBeamActive() then
        beamPath = scanningLoop

    end

    if not beamPath then
        self:StopBeamLoop()

    elseif beamPath ~= self.glee_beamLoopPath or not self.glee_beamLoop:IsPlaying() then
        self:StopBeamLoop()
        self.glee_beamLoop = CreateSound( self, beamPath )
        self.glee_beamLoop:SetSoundLevel( 70 )
        self.glee_beamLoop:PlayEx( 0.5, 100 )
        self.glee_beamLoopPath = beamPath

    end

    if not self:GetRevving() then
        self:StopMotorLoop()
        return

    end

    if not self.glee_motorLoop or not self.glee_motorLoop:IsPlaying() then
        self:StopMotorLoop()
        self.glee_motorLoop = CreateSound( self, motorLoop )
        self.glee_motorLoop:SetSoundLevel( 95 ) -- loud, everyone should know
        self.glee_motorLoop:PlayEx( 0.3, 60 )

    end

    local revFraction = self:RevFraction()
    local pitch = math.Round( Lerp( revFraction, 60, 150 ) )
    if pitch == self.glee_motorPitch then return end

    self.glee_motorPitch = pitch
    self.glee_motorLoop:ChangePitch( pitch, 0 )
    self.glee_motorLoop:ChangeVolume( Lerp( revFraction, 0.3, 1 ), 0 )

end

-- only held guns get checked, so any that stop being held are stopped here
local soundingGuns = {}
local heldGuns = {}
local nextLoopCheck = 0

hook.Add( "Think", "glee_prototype_physgun_loopsounds", function()
    if nextLoopCheck > CurTime() then return end
    nextLoopCheck = CurTime() + 0.05

    table.Empty( heldGuns )
    for _, ply in player.Iterator() do
        local wep = ply:GetActiveWeapon()
        if not IsValid( wep ) or wep:GetClass() ~= className or wep:IsDormant() then continue end

        wep:UpdateLoopSounds()
        heldGuns[wep] = true
        soundingGuns[wep] = ( wep.glee_beamLoop or wep.glee_motorLoop ) and true or nil

    end

    for wep in pairs( soundingGuns ) do
        if heldGuns[wep] then continue end

        soundingGuns[wep] = nil
        if IsValid( wep ) then
            wep:StopLoopSounds()

        end
    end
end )

-- Scroll wheel pushes and pulls what's held -----------------------------

local function isHoldingSomething()
    local wep = LocalPlayer():GetActiveWeapon()
    return IsValid( wep ) and wep:GetClass() == className and IsValid( wep:GetHeldEnt() )

end

hook.Add( "CreateMove", "glee_prototype_physgun_scroll", function( cmd )
    local wheel = cmd:GetMouseWheel()
    if wheel == 0 then return end
    if not isHoldingSomething() then return end

    cmd:AddKey( wheel > 0 and IN_WEAPON1 or IN_WEAPON2 )

end )

hook.Add( "PlayerBindPress", "glee_prototype_physgun_scroll", function( _, bind )
    if not string.find( bind, "invnext", 1, true ) and not string.find( bind, "invprev", 1, true ) then return end
    if isHoldingSomething() then return true end

end )

-- Holding use turns what's held -----------------------------------------

hook.Add( "InputMouseApply", "glee_prototype_physgun_turn", function( cmd, x, y )
    if not isHoldingSomething() or not LocalPlayer():KeyDown( IN_USE ) then return end

    -- the server turns the prop with these
    cmd:SetMouseX( x )
    cmd:SetMouseY( y )
    return true -- the view stays put

end )
