AddCSLuaFile()

-- the combine heavies, the strider here, the gunship's in autorun/server/sv_gleeflight.lua
-- the strider holds itself up on three legs, floors, walls and overhangs alike
-- how it walks, start at brutalcombine/strider/sv_striderfootholds.lua, everything else asks it where feet can go, the brain ties it together
-- how it fights, start at hunt.Think in brutalcombine/strider/sv_striderhunt.lua, it tells the brain where to go, and fires the guns
-- what both heavies share, how they're hurt, their spite and rage, and their memory, is brutalcombine/core/
-- brutalcombine/strider/strider_lessons.md has what's been tried, and what's settled
-- tuning it, how it moves and how it fights, brutalcombine/strider/sh_stridercfg.lua

local function clientside( path )
    AddCSLuaFile( path )
    if CLIENT then include( path ) end

end

local function shared( path )
    AddCSLuaFile( path )
    include( path )

end

-- the anims, before the code that plays them, it takes locals to them as it loads
local animFiles = file.Find( "brutalcombine/strider/anims/*.lua", "LUA" )
table.sort( animFiles )
for _, name in ipairs( animFiles ) do
    clientside( "brutalcombine/strider/anims/" .. name )

end

shared( "brutalcombine/strider/sh_stridercfg.lua" ) -- every number to tune it
shared( "brutalcombine/strider/sh_striderlegs.lua" )
shared( "brutalcombine/strider/sh_striderguns.lua" )
shared( "brutalcombine/strider/sh_striderskewer.lua" ) -- needs the legs
clientside( "brutalcombine/strider/cl_strideranims.lua" )
clientside( "brutalcombine/strider/cl_striderscrape.lua" ) -- needs the legs
clientside( "brutalcombine/strider/cl_striderbones.lua" ) -- needs the anims, the legs, the guns and the scrape

if not SERVER then return end

-- the strider's ball gun, airboat damage is what shoots rockets down, rpg_missile and glee_helimissile only take that
game.AddAmmoType( {
    name = "GLEE_STRIDER_BALLGUN",
    dmgtype = bit.bor( DMG_BULLET, DMG_AIRBOAT ),
    tracer = TRACER_NONE,
} )

-- the combine heavies' shared core, the gunship's too, see autorun/server/sv_gleeflight.lua
include( "brutalcombine/core/sv_memory.lua" )
include( "brutalcombine/core/sv_standing.lua" )
include( "brutalcombine/core/sv_rage.lua" )

include( "brutalcombine/strider/sv_stridertiming.lua" ) -- before anything it times
include( "brutalcombine/strider/sv_striderfootholds.lua" )
include( "brutalcombine/strider/sv_stridersupport.lua" ) -- needs the footholds
include( "brutalcombine/strider/sv_striderstance.lua" ) -- needs sh_striderlegs
include( "brutalcombine/strider/sv_striderswing.lua" ) -- needs the stance
include( "brutalcombine/strider/sv_striderlegs.lua" ) -- needs the footholds, support, the stance, and the swing
include( "brutalcombine/strider/sv_striderbody.lua" ) -- needs sh_striderlegs
include( "brutalcombine/strider/sv_striderorientation.lua" ) -- needs the body
include( "brutalcombine/strider/sv_stridersolid.lua" ) -- needs sh_striderlegs
include( "brutalcombine/strider/sv_striderbrain.lua" ) -- needs all of the above
-- what it hunts, and how, it drives the brain
include( "brutalcombine/strider/sv_striderstanding.lua" )
include( "brutalcombine/strider/sv_striderrockets.lua" ) -- needs the standing and the brain
include( "brutalcombine/strider/sv_striderenemies.lua" ) -- needs the standing, and sh_striderguns
include( "brutalcombine/strider/sv_striderguns.lua" ) -- needs the standing and the enemies
include( "brutalcombine/strider/sv_striderorbit.lua" ) -- needs the standing and the brain
include( "brutalcombine/strider/sv_striderhunt.lua" ) -- needs all of the above
