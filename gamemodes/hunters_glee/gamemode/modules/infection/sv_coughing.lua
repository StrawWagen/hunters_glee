
-- Coughing, what every infection does to you
--   local coughs, hurt = GAMEMODE:Cough( ply, "supercovid", damage )
--
-- Each infection decides when to cough, this decides how bad it comes out
-- Coughs close together come out worse, and the worst ones hurt
-- What comes up is the infection's cough field, see sv_infection.lua

local GM = GAMEMODE or GM

local sequentialCoughDecay = 4 -- seconds until a cough stops making the next one worse

-- weakest to worst, a cough past the end of this is silent
local coughSounds = {
    "ambient/voices/cough3.wav",
    "ambient/voices/cough4.wav",
    "ambient/voices/cough2.wav",
    "ambient/voices/cough1.wav",
}

local upward = Vector( 0, 0, 1 )

local sequentialCoughs = {} -- [ent] = { [name] = coughs in a row }

local function aimOf( ent )
    if ent:IsPlayer() then return ent:GetAimVector() end
    return ent:GetForward()

end

local function spray( ent, infection, coughs, mouthPos, aim )
    local look = infection.cough
    local feetPos = ent:GetPos()

    for _ = 1, coughs do
        local effect = EffectData()
        effect:SetOrigin( mouthPos )
        effect:SetNormal( aim )
        effect:SetScale( 8 )
        effect:SetColor( look.sprayColor )
        effect:SetFlags( 3 )
        util.Effect( "bloodspray", effect )

        local decalEnd = feetPos + ( upward * -100 ) + ( aim * 100 ) + ( VectorRand() * 75 )
        util.Decal( look.decal, mouthPos, decalEnd, ent )

    end
end

--[[---------------------------------------------------------
    GM:Cough
    @desc Coughs, worse the more they've coughed lately. The worst coughs hurt, as the infection.
    @param ent: Who's coughing.
    @param name: The infection making them cough.
    @param worstDamage: What the worst coughs deal.
    @return: How many coughs in a row this was, nil if they're past coughing out loud. Then true if it hurt.
--]]---------------------------------------------------------
function GM:Cough( ent, name, worstDamage )
    local infection = self.RegisteredInfections[name]

    local entsCoughs = sequentialCoughs[ent]
    if not entsCoughs then
        entsCoughs = {}
        sequentialCoughs[ent] = entsCoughs

    end

    local coughs = ( entsCoughs[name] or 0 ) + 1
    entsCoughs[name] = coughs

    timer.Simple( sequentialCoughDecay, function()
        local stillCoughing = sequentialCoughs[ent]
        if not stillCoughing or not stillCoughing[name] then return end
        stillCoughing[name] = math.max( stillCoughing[name] - 1, 0 )

    end )

    local coughSound = coughSounds[coughs]
    if not coughSound then return end

    if coughs > 1 then
        spray( ent, infection, coughs, ent:EyePos(), aimOf( ent ) )

    end

    local level = 60 + math.Clamp( coughs * 6, 0, 20 )
    local pitch = math.Clamp( math.random( 90, 120 ) - coughs * 6, 70, 110 )
    ent:EmitSound( coughSound, level, pitch, 1, CHAN_STATIC )

    if ent:IsPlayer() then
        local punchMax = coughs * 10
        ent:ViewPunch( Angle( math.random( -punchMax, punchMax ), math.random( -punchMax, punchMax ), math.random( -punchMax, punchMax ) ) )

    end

    -- last, it can kill them
    local hurt = coughs >= #coughSounds
    if hurt then
        self:DealInfectionDamage( ent, name, worstDamage )

    end

    return coughs, hurt

end

-- a fresh life coughs fresh
hook.Add( "PlayerSpawn", "glee_coughing_reset", function( ply )
    sequentialCoughs[ply] = nil

end )

hook.Add( "EntityRemoved", "glee_coughing_cleanup", function( ent )
    sequentialCoughs[ent] = nil

end )
