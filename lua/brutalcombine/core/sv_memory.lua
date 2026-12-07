terminator_Extras = terminator_Extras or {}

-- what the combine heavies remember of who they're fighting, shared by the gunship and the strider
-- each keeps one sighting, { target, pos, time, ... }, on its state, the last time it saw whoever it was fighting
local combine = terminator_Extras.BrutalCombine or {}
terminator_Extras.BrutalCombine = combine

--[[---
    combine.LastSighting
    @desc The last time it saw target, state.sighting.
        nil if it never has, or it's seen someone else since, so nothing shoots at the wrong person's spot.
    @param state table
    @param target Entity
    @return table or nil
---]]
function combine.LastSighting( state, target )
    local sighting = state.sighting
    if not sighting or sighting.target ~= target then return end
    return sighting

end
