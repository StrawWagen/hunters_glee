local GAMEMODE = GAMEMODE or GM

local math_Clamp = math.Clamp
local CurTime    = CurTime

-- draw heart synced with beats

local paddingFromEdge    = terminator_Extras.defaultHudPaddingFromEdge
local screenHeight       = ScrH()
local paddingAboveHealth = terminator_Extras.defaultHudPaddingAboveHealth

local hl2 = terminator_Extras.glee_Style( "hl2" )

local materialSize = math.Clamp( glee_sizeScaled( nil, 55 ), 0, hl2:Settings().iconMaxSize )

local heartTexture = Material( "vgui/hud/heartbeat.png", "smooth" )

-- the box's role colour with the beat's alpha, refilled every frame
local heartColor = Color( 0, 0, 0, 0 )

local notBeatingTime = 0
local imageAlpha     = 0

local function createBpmBox()
    if IsValid( terminator_Extras.gleeHud_BpmBox ) then terminator_Extras.gleeHud_BpmBox:Remove() end

    local box = vgui.Create( "glee_hudbox", GetAutoHidingHUDPanel() )
    terminator_Extras.gleeHud_BpmBox = box

    box:SetIconSize( materialSize )
    box:SetPaddingRatio( 0.6 )
    box:SetMaterial( heartTexture )
    box:SetFlashDuration( 0.08 )

    local bgSize       = box:GetWide()
    local innerPadding = paddingFromEdge / 2
    local boxPosX      = paddingFromEdge + innerPadding
    local boxPosY      = screenHeight - bgSize - paddingAboveHealth
    box:SetPos( boxPosX, boxPosY )

    function box:AdditionalThink()
        if LocalPlayer():Health() <= 0 then
            self:SetState( self.STATE_HIDDEN )
            return

        end
    end

end

hook.Add( "OnGamemodeLoaded", "glee_bpm_create", createBpmBox )
if terminator_Extras.gleeHud_BpmBox then createBpmBox() end


hook.Add( "glee_cl_aliveplyhud", "glee_drawbpmcooler", function( ply, cur )
    local bpmBox = terminator_Extras.gleeHud_BpmBox
    if not IsValid( bpmBox ) then return end

    if hook.Run( "glee_cl_hudshoulddraw", "heartbeat" ) == false then
        bpmBox:SetState( bpmBox.STATE_HIDDEN )
        return

    end

    local noHeartBeats = notBeatingTime < cur

    -- Icon alpha is beat-driven and managed here; state alpha scales it further.
    local colorRole
    if noHeartBeats then -- HEART ATTACK: icon fades in to full red
        imageAlpha = math_Clamp( imageAlpha + 1, 0, 255 )
        colorRole  = "flash"
        bpmBox:SetState( bpmBox.STATE_URGENT )

    else -- healthy: icon fades out between beats
        local decrease = imageAlpha < 100 and 0.5 or 4
        imageAlpha = math_Clamp( imageAlpha - decrease, 0, 255 )
        colorRole  = "happy"
        bpmBox:SetState( bpmBox.STATE_NORMAL )

    end

    local roleColor = bpmBox:Style():Color( colorRole )
    heartColor.r = roleColor.r
    heartColor.g = roleColor.g
    heartColor.b = roleColor.b
    heartColor.a = imageAlpha
    bpmBox:SetContentColor( heartColor )
end )


-- beat just happened, pulse the heart
hook.Add( "glee_cl_heartbeat", "glee_updatebeatindicator", function( ply )
    if ply:GetNWInt( "termHuntPlyBPM" ) <= 0 then
        notBeatingTime = CurTime()
        return

    end

    imageAlpha     = 255
    notBeatingTime = CurTime() + 1

    local bpmBox = terminator_Extras.gleeHud_BpmBox
    if IsValid( bpmBox ) then
        bpmBox:SetState( bpmBox.STATE_FLASH )

    end
end )
