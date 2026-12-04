
-- Black lung, from breathing in coal, see shared.lua
-- The longer you hang around coal the worse it gets, walk away and it clears up

if not GAMEMODE.RegisterInfection then return end -- sandbox

local infectionName = "christmas_blacklung"
local coughDamagePerExposure = 10 -- the worst coughs hurt this much with a full meter

GAMEMODE:RegisterInfection( infectionName, {
    kind = "environmental",
    prettyName = "Black Lung",
    radius = 150,
    secondsToCatch = { 5, 10 }, -- to a full meter, right up against it
    fadePerSecond = 0.1, -- a full meter clears up in 10s
    symptoms = function( ent, exposure )
        -- the worse it is the more often they cough, and coughs close together are the ones that hurt
        if math.Rand( 0, 1 ) > exposure then return end
        GAMEMODE:Cough( ent, infectionName, math.ceil( exposure * coughDamagePerExposure ) )

    end,
} )

return infectionName
