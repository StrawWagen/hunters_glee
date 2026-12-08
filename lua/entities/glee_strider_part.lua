-- one solid piece of a strider, its body, a thigh or a shin, the strider drags it along, see brutalcombine/strider/sv_stridersolid.lua
-- npc_strider's bone followers, an invisible physics shadow where the piece is drawn
-- props bounce off it, players bump into it, bullets hit it, and what hurts it hurts the strider, a blast only throws it
-- server only, it's never sent, there's nothing to draw
ENT.Type = "anim"
ENT.Base = "base_anim"

ENT.PrintName = "Strider"
ENT.Spawnable = false
ENT.DisableDuplicator = true
ENT.DoNotDuplicate = true
ENT.PhysgunDisabled = true
ENT.m_tblToolsAllowed = {}

if CLIENT then return end

function ENT:UpdateTransmitState()
    return TRANSMIT_NEVER

end

--[[---
    ENT:Build
    @desc Gives it its shape, once, after it's spawned where it starts.
    @param points table, of Vectors, local, a convex hull
---]]
function ENT:Build( points )
    self:PhysicsInitConvex( points, "metal" )
    self:SetSolid( SOLID_VPHYSICS )
    -- its position follows the shadow's
    self:SetMoveType( MOVETYPE_VPHYSICS )
    self:EnableCustomCollisions( true )
    self:MakePhysicsObjectAShadow( false, false )

    local phys = self:GetPhysicsObject()
    phys:EnableGravity( false )
    -- too heavy to pick up
    phys:SetMass( 50000 )
    phys:Wake()

end

-- sight sees through it, as it sees through the strider itself
-- an npc's sight stops at the first thing it hits, and this isn't the strider, it'd think it hidden behind its own legs
-- the masks that move, shoot and bump all have CONTENTS_MONSTER, the ones that only look don't
function ENT:TestCollision( _, _, _, _, mask )
    if bit.band( mask, CONTENTS_MONSTER ) == 0 then return end
    return true

end

function ENT:OnTakeDamage( dmg )
    local owner = self:GetOwner()
    if not IsValid( owner ) then return end
    -- a blast reaches every piece it can see, here it only throws the strider, it takes its damage through its own body
    if dmg:IsExplosionDamage() then
        terminator_Extras.glee_StriderHunt.Blasted( owner, dmg, self )
        return

    end
    owner:TakeDamageInfo( dmg )

end

function ENT:GravGunPickupAllowed()
    return false

end

function ENT:GravGunPunt()
    return false

end
