
AddCSLuaFile( "glee_rescueheli/cl_rescuehelispotlight.lua" )

-- its class is entities/terminator_gleerescueheli.lua, on terminator's big flier base, what's here is its brain, and calling it
-- autorun/!terminator_bigfliers.lua and autorun/!terminator_bigvehicle.lua, every addon's autorun/ runs before autorun/server/
-- after sv_glee_vehicles, by name, the heli needs gleeVehicles
include( "glee_rescueheli/sv_rescueheli.lua" )
include( "glee_rescueheli/sv_rescuehelistanding.lua" )
include( "glee_rescueheli/sv_rescuehelicrash.lua" )
include( "glee_rescueheli/sv_rescuehelispawn.lua" )
include( "glee_rescueheli/sv_rescuehelibrain.lua" )
include( "glee_rescueheli/sv_rescuehelicall.lua" )
