-- charged tau cannon beam, width scales with the charge passed in as Scale
-- the engine's gauss tracer can't be told a width, hence this
-- mirrors the HL2 jeep's gauss beam, three layers:
--   a spark tracer streaking down the middle
--   a yellow shaft, wide at the hit and pinched to nothing at the muzzle
--   a jagged electric bolt along the shaft

local sparkMat = Material( "effects/spark" )
-- sprites/laserbeam's own vmt is a Sprite shader, drawn through render beams it ignores the colour and isn't additive
local beamMat = CreateMaterial( "glee_taubeam", "UnlitGeneric", {
    ["$basetexture"] = "sprites/laserbeam",
    ["$additive"] = "1",
    ["$vertexcolor"] = "1",
    ["$vertexalpha"] = "1",
} )

local tracerVelocity = 15000
local beamLife = 0.1 -- shaft and bolt, the tracer lives as long as its run takes

local boltSegmentLength = 48
local boltNoise = 6 -- how far the bolt's kinks stray from the line

function EFFECT:Init( data )
    local startPos = self:GetTracerShootPos( data:GetStart(), data:GetEntity(), data:GetAttachment() )
    local endPos = data:GetOrigin()
    local chargeLevel = data:GetScale()

    local shotDir = endPos - startPos
    self.TotalDist = shotDir:Length()
    shotDir:Normalize()

    self.StartPos = startPos
    self.EndPos = endPos
    self.ShotDir = shotDir

    self.TracerLength = math.Rand( 250, 500 )
    self.TracerWidth = math.Rand( 20, 30 )

    self.ShaftWidth = 4.4 + chargeLevel * 0.6
    self.ShaftColor = Color( 255, 235 + math.random( -16, 16 ), 40 )

    local boltBrightness = math.random( 64, 255 ) / 255
    self.BoltColor = Color( 255 * boltBrightness, 255 * boltBrightness, ( 150 + math.random( 0, 64 ) ) * boltBrightness )

    -- the tracer's tail has to finish its run too
    local tracerLife = ( self.TotalDist + self.TracerLength ) / tracerVelocity
    self.SpawnTime = CurTime()
    self.BeamDieTime = CurTime() + beamLife
    self.DieTime = CurTime() + math.max( tracerLife, beamLife )

    local mins, maxs = Vector( startPos ), Vector( endPos )
    OrderVectors( mins, maxs )
    self:SetRenderBoundsWS( mins, maxs, Vector( boltNoise, boltNoise, boltNoise ) )

end

function EFFECT:Think()
    return CurTime() < self.DieTime

end

function EFFECT:RenderTracer()
    local traveled = ( CurTime() - self.SpawnTime ) * tracerVelocity
    local headDist = math.min( traveled, self.TotalDist )
    local tailDist = math.Clamp( traveled - self.TracerLength, 0, self.TotalDist )
    if headDist <= tailDist then return end

    local head = self.StartPos + self.ShotDir * headDist
    local tail = self.StartPos + self.ShotDir * tailDist

    render.SetMaterial( sparkMat )
    render.DrawBeam( tail, head, self.TracerWidth, 0, 1, color_white )

end

function EFFECT:RenderShaft()
    render.SetMaterial( beamMat )
    render.StartBeam( 2 )
    render.AddBeam( self.EndPos, self.ShaftWidth, 0, self.ShaftColor )
    render.AddBeam( self.StartPos, 0.05, 1, self.ShaftColor )
    render.EndBeam()

end

-- kinks are rerolled every frame, so the bolt crackles
function EFFECT:RenderBolt()
    local segments = math.Clamp( math.ceil( self.TotalDist / boltSegmentLength ), 2, 64 )
    local right = self.ShotDir:Angle():Right()
    local up = self.ShotDir:Angle():Up()

    render.SetMaterial( beamMat )
    render.StartBeam( segments + 1 )
    for i = 0, segments do
        local frac = i / segments
        local pos = LerpVector( frac, self.EndPos, self.StartPos )

        -- the ends stay pinned to the hit and the muzzle
        if i > 0 and i < segments then
            pos = pos + right * math.Rand( -boltNoise, boltNoise ) + up * math.Rand( -boltNoise, boltNoise )

        end

        local width = Lerp( frac, 3, 0.1 )
        render.AddBeam( pos, width, frac, self.BoltColor )

    end
    render.EndBeam()

end

function EFFECT:Render()
    self:RenderTracer()

    if CurTime() < self.BeamDieTime then
        self:RenderShaft()
        self:RenderBolt()

    end
end
