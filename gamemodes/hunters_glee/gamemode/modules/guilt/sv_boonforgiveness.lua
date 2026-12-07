
-- A boon forgives every escaper some guilt
-- The more people escaped, the harder the boon, the more it forgives

-- days of guilt each escaper adds to the forgiveness
local smallBoonEscapers = 3 -- fewer than this is a small boon, barely forgives, easy to farm alone
local daysPerSmallBoonEscaper = 0.01
local daysPerEscaper = 0.05
local bigBoonEscapers = 6 -- this many or more, and every escaper counts for more, not just the ones past it
local daysPerBigBoonEscaper = 0.1

local function boonForgivenessDays( escapedCount )
    if escapedCount < smallBoonEscapers then
        return escapedCount * daysPerSmallBoonEscaper

    end

    if escapedCount < bigBoonEscapers then
        return escapedCount * daysPerEscaper

    end

    return escapedCount * daysPerBigBoonEscaper

end

-- astrally projected players can make a boon without escaping, they don't count, and aren't forgiven
hook.Add( "huntersglee_everyone_escaped", "glee_boonforgivesguilt", function()
    if not GAMEMODE:PersistentGuiltIsEnabled() then return end

    local escapers = {}
    for _, ply in player.Iterator() do
        if ply:HasEscaped() then
            table.insert( escapers, ply )

        end
    end

    local days = boonForgivenessDays( #escapers )

    for _, ply in ipairs( escapers ) do
        GAMEMODE:IncrementPersistentGuilt( ply, -days, "BOON WAS ACHIEVED...\nYou feel some of your guilt fade." )

    end
end )
