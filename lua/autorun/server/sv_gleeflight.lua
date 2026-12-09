
AddCSLuaFile( "glee_flight/rescueheli/cl_rescuehelispotlight.lua" )

-- the heli steers with terminator's bigfliers navigator, its autorun/terminator_bigfliers.lua, every addon's autorun/ runs before autorun/server/
-- after sv_glee_vehicles, by name, the heli needs gleeVehicles
include( "glee_flight/rescueheli/sv_rescueheli.lua" )
include( "glee_flight/rescueheli/sv_rescuehelistanding.lua" )
include( "glee_flight/rescueheli/sv_rescuehelispawn.lua" )
include( "glee_flight/rescueheli/sv_rescuehelibrain.lua" )
include( "glee_flight/rescueheli/sv_rescuehelicall.lua" )
