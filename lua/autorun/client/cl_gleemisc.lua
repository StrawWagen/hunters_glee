
terminator_Extras = terminator_Extras or {}

local input_IsKeyDown = input.IsKeyDown
local input_IsMouseDown = input.IsMouseDown

list.Set( "ContentCategoryIcons", "Hunter's Glee", "icon24/glee_icon24.png" )

local flashingLightsVar = CreateClientConVar( "cl_huntersglee_flashinglights", "1", true, false, "Allow flashing lights?", 0, 1 )

-- check it before drawing anything that flashes or strobes
function terminator_Extras.glee_FlashingLightsOn()
    return flashingLightsVar:GetBool()

end

local justTabbedIn = false

local function ShutDownPanel( pnl )
    if pnl.glee_easyCloseFirst then
        pnl.glee_easyCloseFirst()

    end
    if not IsValid( pnl ) then return end
    pnl:Close()

end

-- make a panel thats super easy to close
-- just click off it, or press use or menu key
-- arg1, the panel to make easy to close
-- arg2, optional function called right before the panel closes
function terminator_Extras.easyClosePanel( pnl, callFirst )
    if pnl.glee_EasyClosing then error( "easyClosePanel called twice on one panel!" ) return end
    pnl.glee_EasyClosing = true

    pnl.keyWasDown = {}

    local clientsMenuKey = input.LookupBinding( "+menu" )
    if clientsMenuKey then
        clientsMenuKey = input.GetKeyCode( clientsMenuKey )
        pnl.keyWasDown[clientsMenuKey] = true
    end

    local clientsUseKey = input.LookupBinding( "+use" )
    if clientsUseKey then
        clientsUseKey = input.GetKeyCode( clientsUseKey )
        pnl.keyWasDown[clientsUseKey] = true
    end

    -- a click that opened it, like a weapon's primary fire, isn't a click off it
    pnl.glee_mouseHeldAtOpen = input_IsMouseDown( MOUSE_LEFT ) or input_IsMouseDown( MOUSE_RIGHT )

    pnl.gleeOld_Think = pnl.Think

    pnl.glee_easyCloseFirst = callFirst

    function pnl:Think()

        -- catch people tabbing in
        -- super annoying if you click on the window to tab back in, and the menu closes
        if not system.HasFocus() then
            justTabbedIn = true
            self:gleeOld_Think()
            return

        end

        -- bail if they press escape
        if input_IsKeyDown( KEY_ESCAPE ) then ShutDownPanel( self ) return end

        -- a letter typed into a text box isn't a keybind
        local focus = vgui.GetKeyboardFocus()
        local typing = IsValid( focus ) and focus:GetClassName() == "TextEntry"

        -- bail if they open any menu, or press use
        if clientsUseKey then
            if input_IsKeyDown( clientsUseKey ) then
                if not pnl.keyWasDown[clientsUseKey] and not typing then
                    ShutDownPanel( self )
                    return

                else
                    pnl.keyWasDown[clientsUseKey] = true

                end
            else
                pnl.keyWasDown[clientsUseKey] = nil

            end
        end

        if clientsMenuKey then
            if input_IsKeyDown( clientsMenuKey ) then
                if not pnl.keyWasDown[clientsMenuKey] and not typing then
                    ShutDownPanel( self )
                    return

                else
                    pnl.keyWasDown[clientsMenuKey] = true

                end
            else
                pnl.keyWasDown[clientsMenuKey] = nil

            end
        end

        if not input_IsMouseDown( MOUSE_LEFT ) and not input_IsMouseDown( MOUSE_RIGHT ) then
            self:gleeOld_Think()
            justTabbedIn = nil
            self.__startedClickingInside = nil
            self.glee_mouseHeldAtOpen = nil
            return

        end

        if self.glee_mouseHeldAtOpen then
            self:gleeOld_Think()
            return

        end

        if justTabbedIn then return end

        -- close when clicking off menu
        local myX, myY = self:GetPos()
        local myWidth, myHeight = self:GetSize()
        local mouseX, mouseY = input.GetCursorPos()
        local startedClickingInside = self.__startedClickingInside

        if not startedClickingInside then
            if mouseX < myX or mouseX > myX + myWidth then ShutDownPanel( self ) return end
            if mouseY < myY or mouseY > myY + myHeight then ShutDownPanel( self ) return end

        end

        self.__startedClickingInside = true
        self:gleeOld_Think()

    end
end


-- override baseclass DrawWeaponSelection to accept actual materials instead of texids, so it can handle pngs with no bs
local function drawTexOverride( self, x, y, wide, tall, alpha )

    -- Set us up the texture
    surface.SetDrawColor( 255, 255, 255, alpha )
    surface.SetMaterial( self.glee_WepSelectIcon )

    -- Lets get a sin wave to make it bounce
    local fsin = 0

    if ( self.BounceWeaponIcon == true ) then
        fsin = math.sin( CurTime() * 10 ) * 5
    end

    -- Borders
    y = y + 10
    x = x + 10
    wide = wide - 20

    -- Draw that mother
    surface.DrawTexturedRect( x + fsin, y - fsin,  wide - fsin * 2 , ( wide / 2 ) + fsin )

    -- Draw weapon info box
    self:PrintWeaponInfo( x + wide + 20, y + tall * 0.95, alpha )

end

local white = Color( 255, 255, 255 )

-- Material hands back the cached one, still holding the old picture, until it's reloaded from disk
local function loadFreshMaterial( texture, flags )
    local mat = Material( texture, flags )
    if mat:IsError() then return mat end

    -- a vmt with no $basetexture loads fine and draws as nothing, so it's loud, but the weapon still loads
    local baseTexture = mat:GetTexture( "$basetexture" )
    if not baseTexture then
        ErrorNoHaltWithStack( "GLEE: icon '" .. texture .. "' has no $basetexture, its an ERRRROROOOR\n" )
        return mat

    end

    baseTexture:Download()
    return mat

end

local function addKillicon( class, texture )
    loadFreshMaterial( texture ) -- killicon.Add loads it without flags, that's cached apart from the "smooth" one
    killicon.Add( class, texture, white )

end

--[[---------------------------------------------------------
    terminator_Extras.glee_CL_SetupSwep
    Gives a SWEP its name, killicon and weapon select icon, all from one picture.
    Edited the picture? Autorefresh the SWEP's file to see it.
    Set PrintName first. See the README, "Icons".
    @param SWEP: The SWEP table being defined.
    @param class: The weapon's class.
    @param texture: Path to the picture, eg "materials/entities/my_gun.png".
    @return: None
--]]---------------------------------------------------------
function terminator_Extras.glee_CL_SetupSwep( SWEP, class, texture )
    language.Add( class, SWEP.PrintName )
    addKillicon( class, texture )

    local mat = loadFreshMaterial( texture, "smooth" )
    if not mat:IsError() then
        SWEP.glee_WepSelectIcon = mat
        SWEP.DrawWeaponSelection = drawTexOverride

    --else
        --ErrorNoHaltWithStack( "Error loading weapon icon texture for " .. class .. "\n" .. mat:GetName() .. "\n" .. texture )

    end
end

--[[---------------------------------------------------------
    terminator_Extras.glee_CL_SetupSent
    glee_CL_SetupSwep for entities, a name and a killicon.
    Set PrintName first.
    @param ENT: The ENT table being defined.
    @param class: The entity's class.
    @param texture: Path to the picture, often the SWEP's that places or carries it.
    @return: None
--]]---------------------------------------------------------
function terminator_Extras.glee_CL_SetupSent( ENT, class, texture )
    language.Add( class, ENT.PrintName )
    addKillicon( class, texture )

end
