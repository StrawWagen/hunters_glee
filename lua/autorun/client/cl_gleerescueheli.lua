
include( "glee_rescueheli/cl_rescuehelispotlight.lua" )

-- right clicking its spawn menu icon, for one that doesn't rescue
local noRescueClass = "terminator_gleerescueheli_norescue"

hook.Add( "SpawnmenuIconMenuOpen", "glee_rescueheli", function( menu, icon, iconType )
    if iconType ~= "npc" or icon:GetSpawnName() ~= "terminator_gleerescueheli" then return end

    local row = menu:AddOption( "Spawn one that doesn't rescue", function()
        RunConsoleCommand( "gmod_spawnnpc", noRescueClass )
        surface.PlaySound( "ui/buttonclickrelease.wav" )

    end )
    row:SetIcon( "icon16/gun.png" )

    row:AddSubMenu():AddOption( "Using Tool Gun", function()
        RunConsoleCommand( "gmod_tool", "creator" )
        RunConsoleCommand( "creator_type", "2" ) -- npcs
        RunConsoleCommand( "creator_name", noRescueClass )
        RunConsoleCommand( "creator_override", "" )

    end ):SetIcon( "icon16/brick_add.png" )

end )
