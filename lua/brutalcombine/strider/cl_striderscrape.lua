terminator_Extras = terminator_Extras or {}

-- its legs carving through the world, as they're drawn, the legs don't stop for walls, so they tear through them
-- each frame, each shin is traced both ways, where it goes into a surface and where it comes out
-- not the thighs, they clip through telephone poles and the like, carving them only pointed it out
-- as each of those moves, it's cutting, a shower of debris and dust every scrapeCfg.carveEvery, bigger the faster
-- a gouge every scrapeCfg.holeEvery, further apart, each eats into the map's decals
-- a leg breaking into a surface punches through, the biggest shower
-- not where a foot plants or lifts, that's the footstep's, see strider.FootstepFX
-- but where it lands gets a gouge here too, bigger for an impale, see strider.FootprintFX
-- the world's only, brushes, displacements, static props, a loose prop is the server's contact pass
-- and badly hurt, its hips spark as its feet lift and land, see Failing hips
--
-- scrape.Track( ent, state ) once a frame from the bones, after they're posed, see cl_striderbones.lua
local scrape = terminator_Extras.glee_StriderScrape or {}
terminator_Extras.glee_StriderScrape = scrape
local legs = terminator_Extras.glee_StriderLegs
local strider = terminator_Extras.glee_Strider
local scrapeCfg = terminator_Extras.glee_StriderCfg.Scrape

--[[------------------------------------
    Carving
    each shin traced both ways, a cut per way that's in a surface
--------------------------------------]]

local trResult = {}
local trData = { mask = MASK_SOLID_BRUSHONLY, output = trResult }
local surfaceHit = {}

-- where going from a to b first goes into a surface, { pos, normal out toward a, mat, displacement }
-- nil if it doesn't, or a's already inside, or it's the sky
-- the same table every call, refilled
local function pierce( a, b )
    trData.start, trData.endpos = a, b
    util.TraceLine( trData )
    if not trResult.Hit or trResult.StartSolid or trResult.HitSky then return end
    surfaceHit.pos, surfaceHit.normal = trResult.HitPos, trResult.HitNormal
    surfaceHit.mat, surfaceHit.displacement = trResult.MatType, trResult.DispFlags ~= 0
    return surfaceHit

end

-- where leg i's step left from, and where it lands, that's the footstep's
local function footOwns( ent, i, pos )
    local within = scrapeCfg.footOwnsWithin * scrapeCfg.footOwnsWithin
    if pos:DistToSqr( legs.StepTarget( ent, i ) ) < within then return true end
    return pos:DistToSqr( legs.StepFrom( ent, i ) ) < within

end

local function newCut( pos )
    return { pos = pos, owed = 0, sinceHole = 0 }

end

-- one place a leg's going through a surface, by key, surface from pierce, nil when it isn't any more
local function cut( ent, cuts, key, surface, dt )
    local was = cuts[key]
    if not surface then
        cuts[key] = nil
        return

    end
    local pos, normal, mat, displacement = surface.pos, surface.normal, surface.mat, surface.displacement
    if not was then
        cuts[key] = newCut( pos )
        strider.ScrapeFX( ent, { pos = pos, normal = normal, mat = mat, displacement = displacement, hard = 1, holed = true, starts = true } )
        return

    end

    local moved = pos:Distance( was.pos )
    local speed = moved / dt
    if speed < scrapeCfg.leastCarveSpeed then
        was.owed = 0

    else
        local hard = math.Clamp( ( speed - scrapeCfg.leastCarveSpeed ) / ( scrapeCfg.fastestCarve - scrapeCfg.leastCarveSpeed ), 0, 1 )
        was.owed = was.owed + moved
        local showers = 0
        while was.owed >= scrapeCfg.carveEvery and showers < scrapeCfg.mostPerFrame do
            was.owed = was.owed - scrapeCfg.carveEvery
            showers = showers + 1
            was.sinceHole = was.sinceHole + scrapeCfg.carveEvery
            local holed = was.sinceHole >= scrapeCfg.holeEvery
            if holed then was.sinceHole = 0 end
            strider.ScrapeFX( ent, {
                pos = LerpVector( was.owed / moved, pos, was.pos ),
                normal = normal,
                mat = mat,
                displacement = displacement,
                hard = hard,
                holed = holed,
            } )

        end
        was.owed = math.min( was.owed, scrapeCfg.carveEvery )

    end
    was.pos = pos

end

--[[------------------------------------
    Footprints
    where each foot lands, a gouge, the server's footstep can't scale one
--------------------------------------]]

local printLateSeconds = 0.5 -- a step that landed longer ago than this when first seen, it was out of view, no footprint

local function footprints( ent, state, now )
    local printed = state.printed
    for i in ipairs( legs.Defs ) do
        local start = legs.StepStart( ent, i )
        if printed[i] ~= start and not legs.IsStepping( ent, i, now ) and not legs.IsDangling( ent, i ) then
            printed[i] = start
            if now - ( start + legs.StepDurationOf( ent, i ) ) < printLateSeconds then
                strider.FootprintFX( legs.StepTarget( ent, i ), legs.FootNormal( ent, i ), legs.IsImpaleStep( ent, i ) and 1 or 0 )

            end
        end
    end
end

--[[------------------------------------
    Failing hips
    badly hurt, a hip sparks as its foot lifts, and as it lands, the server says how likely, see the hunt's hurtCues
    weakened, its body sags onto that hip as it does, see strider.SetWeak
--------------------------------------]]

local function hipSparks( ent, state, now )
    local chance = ent:GetSparkChance()
    local lifted, landed = state.sparkLifted, state.sparkLanded
    for i, def in ipairs( legs.Defs ) do
        if legs.IsDangling( ent, i ) then continue end

        local start = legs.StepStart( ent, i )
        local moved = false
        if legs.IsStepping( ent, i, now ) then
            moved = lifted[i] ~= start
            lifted[i] = start

        else
            moved = landed[i] ~= start
            landed[i] = start

        end
        if moved and math.random() < chance then
            strider.HurtSparksFX( state.world[def.hipBone]:GetTranslation() )

        end
    end
end

--[[---
    scrape.Track
    @desc One frame of its legs carving through the world, where they land, and its hips sparking, see the top of this file.
    @param ent Entity
    @param state table, the bones', world, dt, sinceLast, cuts, printed, sparkLifted, sparkLanded
---]]
function scrape.Track( ent, state )
    local dt = state.dt
    if dt <= 0 then return end
    local cuts = state.cuts
    -- bones aren't built while it's out of view, its cuts are where it was then
    -- coming back, they start over where the legs are now, without a shower for the jump
    local stale = state.sinceLast > dt

    local world = state.world
    for i, def in ipairs( legs.Defs ) do
        local a = world[def.kneeBone]:GetTranslation()
        local b = world[def.footBone]:GetTranslation()
        -- one cut per leg going in, one coming out
        for side = 1, 2 do
            local key = ( i - 1 ) * 2 + side
            local surface = pierce( a, b )
            if surface and footOwns( ent, i, surface.pos ) then surface = nil end
            if stale then
                cuts[key] = surface and newCut( surface.pos ) or nil

            else
                cut( ent, cuts, key, surface, dt )

            end
            a, b = b, a

        end
    end
    local now = CurTime()
    footprints( ent, state, now )
    hipSparks( ent, state, now )

end
