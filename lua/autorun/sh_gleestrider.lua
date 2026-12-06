AddCSLuaFile()

-- the strider, a flyer that holds itself up on three legs, floors, walls and overhangs alike
-- start reading at glee_strider/sv_striderfootholds.lua, everything else asks it where feet can go
-- glee_strider/strider_lessons.md has what's been tried, and what's settled

local function clientside( path )
    AddCSLuaFile( path )
    if CLIENT then include( path ) end

end

local function shared( path )
    AddCSLuaFile( path )
    include( path )

end

-- the anims, before the code that plays them, it takes locals to them as it loads
local animFiles = file.Find( "glee_strider/anims/*.lua", "LUA" )
table.sort( animFiles )
for _, name in ipairs( animFiles ) do
    clientside( "glee_strider/anims/" .. name )

end

shared( "glee_strider/sh_striderlegs.lua" )
clientside( "glee_strider/cl_strideranims.lua" )
clientside( "glee_strider/cl_striderbones.lua" ) -- needs the anims and the legs

if not SERVER then return end

include( "glee_strider/sv_striderfootholds.lua" )
include( "glee_strider/sv_stridersupport.lua" ) -- needs the footholds
include( "glee_strider/sv_striderstance.lua" ) -- needs sh_striderlegs
include( "glee_strider/sv_striderlegs.lua" ) -- needs the footholds, support, and the stance
include( "glee_strider/sv_striderbody.lua" ) -- needs sh_striderlegs
include( "glee_strider/sv_striderbrain.lua" ) -- needs all of the above
