
AddCSLuaFile( "glee_rescueheli/cl_rescuehelispotlight.lua" )

-- the heli steers with terminator's bigfliers navigator, and asks its big vehicle base about ai_disabled
-- autorun/!terminator_bigfliers.lua and autorun/!terminator_bigvehicle.lua, every addon's autorun/ runs before autorun/server/
-- after sv_glee_vehicles, by name, the heli needs gleeVehicles
include( "glee_rescueheli/sv_rescueheli.lua" )
include( "glee_rescueheli/sv_rescuehelistanding.lua" )
include( "glee_rescueheli/sv_rescuehelispawn.lua" )
include( "glee_rescueheli/sv_rescuehelibrain.lua" )
include( "glee_rescueheli/sv_rescuehelicall.lua" )
