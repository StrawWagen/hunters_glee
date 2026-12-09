AddCSLuaFile()

ENT.Base = "terminator_nextbot"
DEFINE_BASECLASS( ENT.Base )
ENT.PrintName = "Infernal Heckler"
ENT.Spawnable = false

ENT.TERM_FISTS = "weapon_infernalskeleton_fists"
ENT.FistAttackAnim = ACT_GMOD_GESTURE_RANGE_ZOMBIE
ENT.PlayerColorVec = Vector( 1, 0, 0 ) -- used for player color

ENT.SubCategory = "Hunter's Glee"

ENT.IsFodder = true
ENT.IgniteOnHit = true
ENT.InfernalSkeletonDeathPcf = "glee_infernal_skeleton_death" -- shared, eff_huntersglee_skeletondeath plays it
ENT.IsGleeInfernalSkeleton = true

terminator_Extras.RegisterNPC( "terminator_nextbot_infernalskeleton", ENT, {
    Weapons = { "weapon_infernalskeleton_fists" },

} )

local vecMeta = FindMetaTable( "Vector" )
local entMeta = FindMetaTable( "Entity" )
local CurTime = CurTime
local math = math

if CLIENT then
    local offsetVec = Vector( 0, 0, 5 )
    -- one is picked at random
    -- glee's own particles go in as { effect = "name", isGlee = true }, so they get precached off the glee gamemode
    function ENT:GetFireEffects()
        return {
            "fire_small_01",
            "fire_small_02",
            "fire_small_03",
        }

    end
    ENT.FireParticleChance = 25

    function ENT:AdditionalClientInitialize()
        if math.random( 1, 100 ) > self.FireParticleChance then return end

        local fireEffects = self:GetFireEffects()
        local fire = fireEffects[math.random( 1, #fireEffects )]
        if istable( fire ) then
            if fire.isGlee then
                terminator_Extras.PrecacheGleePFX()

            end
            fire = fire.effect

        end
        -- put out by eff_huntersglee_skeletondeath
        self.glee_skeleFire = CreateParticleSystem( self, fire, PATTACH_ABSORIGIN_FOLLOW, 0, offsetVec )

    end

    local emptool_Glow = Material( "models/alyx/emptool_glow" )

    local render_MaterialOverride = render.MaterialOverride
    local render_SetColorModulation = render.SetColorModulation
    local cam_PushModelMatrix = cam.PushModelMatrix
    local cam_PopModelMatrix = cam.PopModelMatrix
    local math_Rand = math.Rand

    -- after a hit, set by eff_huntersglee_skeletonhurt, the glow shakes and flashes brighter
    local hurtJitterTime = 0.15
    local hurtJitterSize = 2 -- units, shrinks to nothing over hurtJitterTime
    local jitterMatrix = Matrix()
    local jitterOffset = Vector()

    function ENT:Draw()
        entMeta.DrawModel( self ) -- saves an _index call vs self:DrawModel()

        -- set by eff_huntersglee_skeletondeath, the glow cutting out is the kill confirm
        if self.glee_skeleDead then return end

        render_MaterialOverride( emptool_Glow )

        local sinceHurt = CurTime() - ( self.glee_lastSkeleHurt or 0 )
        if sinceHurt < hurtJitterTime then
            local size = hurtJitterSize * ( 1 - sinceHurt / hurtJitterTime )
            jitterOffset:SetUnpacked( math_Rand( -size, size ), math_Rand( -size, size ), math_Rand( -size, size ) )
            jitterMatrix:SetTranslation( jitterOffset )

            render_SetColorModulation( 1, 1, 0.6 )
            cam_PushModelMatrix( jitterMatrix )
            entMeta.DrawModel( self )
            cam_PopModelMatrix()

        else
            render_SetColorModulation( 1, 0.5, 0 )
            entMeta.DrawModel( self )

        end

        render_MaterialOverride( nil )
        render_SetColorModulation( 1, 1, 1 )

    end

    return

end

ENT.CoroutineThresh = terminator_Extras.baseCoroutineThresh / 75
ENT.ThreshMulIfDueling = 4 -- thresh is multiplied by this amount if we're closer than DuelEnemyDist
ENT.ThreshMulIfClose = 2 -- if we're closer than DuelEnemyDist * 2
ENT.MaxPathingIterations = 2500

ENT.JumpHeight = 150
ENT.Term_Leaps = true
ENT.DefaultStepHeight = 18
ENT.StandingStepHeight = ENT.DefaultStepHeight * 1 -- used in crouch toggle in motionoverrides
ENT.CrouchingStepHeight = ENT.DefaultStepHeight * 0.9
ENT.StepHeight = ENT.StandingStepHeight
ENT.PathGoalToleranceFinal = 50
ENT.SpawnHealth = 50
ENT.AimSpeed = 300

ENT.CanUseStuff = false

ENT.FistDamageMul = 0.15
ENT.CloseEnemyDistance = 500

ENT.TERM_WEAPON_PROFICIENCY = WEAPON_PROFICIENCY_POOR

ENT.term_DMG_ImmunityMask = bit.bor( DMG_BURN, DMG_RADIATION, DMG_POISON )
ENT.DoMetallicDamage = false -- metallic fx like bullet ricochet sounds
ENT.Term_BloodColor = DONT_BLEED
ENT.FriendlyFireMul = 0.1
ENT.isTerminatorHunterChummy = "infernal_powers"
ENT.MetallicMoveSounds = false
ENT.ReallyStrong = false
ENT.ReallyHeavy = false
ENT.DontDropPrimary = true
ENT.CanSwim = false
ENT.BreathesAir = false

ENT.LookAheadOnlyWhenBlocked = nil
ENT.alwaysManiac = nil -- always create feuds between us and other terms/supercops, when they damage us
ENT.HasFists = true

ENT.IsFodder = true
ENT.IsStupid = true
ENT.CanSpeak = true -- enable speaking thinker
ENT.HasBrains = false -- default to no brains

ENT.FriendlyFireMul = 0.01

ENT.Models = { "models/player/skeleton.mdl" }
ENT.TERM_MODELSCALE = function() return math.Rand( 0.95, 1.15 ) end
ENT.MyPhysicsMass = 50

ENT.FootstepClomping = false
ENT.Term_FootstepMode = "custom" -- make it use the sounds defined below, as opposed to picking right sound for the material its standing on
ENT.Term_FootstepSoundWalking = {
    {
        path = "npc/stalker/stalker_footstep_right1.wav",
        lvl = 68,
        pitch = { 180, 200 },
    },
    {
        path = "npc/stalker/stalker_footstep_right2.wav",
        lvl = 68,
        pitch = { 180, 200 },
    },
}
ENT.Term_FootstepSound = { -- running sounds
    {
        path = "physics/wood/wood_plank_impact_soft2.wav",
        lvl = 82,
        pitch = { 150, 170 },
    },
    {
        path = "physics/wood/wood_plank_impact_soft3.wav",
        lvl = 82,
        pitch = { 150, 170 },
    },
}

local IdleActivity = ACT_HL2MP_IDLE_ZOMBIE
ENT.IdleActivity = IdleActivity
ENT.IdleActivityTranslations = {
    [ACT_MP_STAND_IDLE]                 = IdleActivity,
    [ACT_MP_WALK]                       = ACT_HL2MP_WALK_ZOMBIE_06,
    [ACT_MP_RUN]                        = ACT_HL2MP_RUN_ZOMBIE_FAST,
    [ACT_MP_CROUCH_IDLE]                = ACT_HL2MP_IDLE_CROUCH,
    [ACT_MP_CROUCHWALK]                 = ACT_HL2MP_WALK_CROUCH,
    [ACT_MP_ATTACK_STAND_PRIMARYFIRE]   = IdleActivity + 5,
    [ACT_MP_ATTACK_CROUCH_PRIMARYFIRE]  = IdleActivity + 5,
    [ACT_MP_RELOAD_STAND]               = IdleActivity + 6,
    [ACT_MP_RELOAD_CROUCH]              = IdleActivity + 7,
    [ACT_MP_JUMP]                       = ACT_HL2MP_JUMP_FIST,
    [ACT_MP_SWIM]                       = ACT_HL2MP_SWIM,
    [ACT_LAND]                          = ACT_LAND,
}

ENT.FistRangeMul = 0.9

function ENT:PostHitObject( object, damage )
    if not self.IgniteOnHit then return end

    local time = damage * 0.25

    if GAMEMODE.GivePanic and object:IsPlayer() then
        GAMEMODE:GivePanic( object, 50 )
        if object:HasStatusEffect( "infernalintervention_rawendofthedeal" ) then
            time = time * 4

        end
    end

    time = math.Clamp( time, 0, 15 )

    object:Ignite( time )

end

ENT.AccelerationSpeed = 1200

function ENT:SetupSkeletonMoveSpeeds()
    self.WalkSpeed = math.random( 80, 100 )
    self.MoveSpeed = math.random( 200, 240 )
    self.RunSpeed = math.random( 320, 380 )
    self.DuelEnemyDist = math.random( 500, 1500 )
    self.term_SoundPitchShift = math.random( -10, 10 )

end

ENT.AlwaysPlayLooping = true
ENT.IdleLoopingSounds = { "ambient/levels/citadel/datatransmalevx01.wav", "ambient/levels/citadel/datatransmalevx02.wav" }
ENT.AngryLoopingSounds = { "ambient/levels/citadel/datatransmission04_loop.wav" }

ENT.infernSkele_IdleSounds = {
    "ambient/levels/citadel/strange_talk1.wav",
    "ambient/levels/citadel/strange_talk3.wav",
    "ambient/levels/citadel/strange_talk4.wav",
    "ambient/levels/citadel/strange_talk5.wav",
    "ambient/levels/citadel/strange_talk6.wav",
    "ambient/levels/citadel/strange_talk7.wav",
    "ambient/levels/citadel/strange_talk8.wav",
    "ambient/levels/citadel/strange_talk9.wav",
    "npc/stalker/breathing3.wav",
    "ambient/levels/citadel/datatransrandom02.wav",
    "ambient/levels/citadel/datatransrandom03.wav",
}

function ENT:SkeletonJumpFX()
    self:Term_SpeakSoundNow( "npc/stalker/stalker_alert3b.wav", math.random( 20, 50 ) )

end

function ENT:SkeletonDeathFX()
    self:Term_SpeakSoundNow( "npc/stalker/stalker_scream1.wav", math.random( 30, 60 ) )

end

-- kept apart from the death scream, that one is the kill confirm
function ENT:SkeletonSpotFX()
    self:Term_SpeakSoundNow( "npc/stalker/stalker_alert" .. math.random( 1, 2 ) .. "b.wav", math.random( 10, 30 ), 10 )

end

ENT.SkeleSpotScreamCooldown = 20 -- so losing sight for a moment doesn't scream again

function ENT:SkeletonChargeFX()
    self:Term_SpeakSoundNow( "npc/stalker/stalker_scream" .. math.random( 2, 3 ) .. ".wav", math.random( 10, 30 ), 10 )

end

ENT.SkeleChargeScreamCooldown = 6 -- so stopping and starting mid chase doesn't scream again

hook.Add( "glee_skullontermdeath", "glee_infernalskeletonskull_onfireeee", function( skull, died )
    if not died.IsGleeInfernalSkeleton then return end
    skull:SetAttachedEffect( "glee_infernal_skeleton_skull" )

end )

-- how long they keep running after their enemy stops sprinting, so tapping shift doesn't flicker their speed
local sprintMemory = 5

local skins = {
    0,
    2,
    3,
}

local wakeUpGestures = {
    ACT_HL2MP_ZOMBIE_SLUMP_RISE,
    ACT_HL2MP_ZOMBIE_SLUMP_ALT_RISE_FAST,
}

ENT.SpawnHeadlessChance = 75

ENT.SkeleDeathAnim = ACT_GMOD_DEATH
ENT.SkeleDeathAnimRate = 2


-- runs the moment they die, before the death anim or ragdoll, so every kill crumbles
function ENT:AdditionalOnKilled()
    local fx = EffectData()
    fx:SetOrigin( self:WorldSpaceCenter() )
    fx:SetEntity( self )
    util.Effect( "eff_huntersglee_skeletondeath", fx )

end

ENT.MyClassTask = {
    OnCreated = function( self, data )
        self:SetupSkeletonMoveSpeeds()

        self:SetSkin( skins[math.random( 1, #skins )] )

        local isHeadless
        local wantsHeadless = math.random( 0, 100 ) < self.SpawnHeadlessChance
        if wantsHeadless then
            local headBone = self:LookupBone( "ValveBiped.Bip01_Head1" )
            if headBone then
                self:ManipulateBoneScale( headBone, Vector( 0.01, 0.01, 0.01 ) )
                self:ManipulateBonePosition( headBone, Vector( -5, 0, 0 ) )
                isHeadless = true
                self.glee_NeverDropSkull = true

            end
        end
        if not isHeadless then
            self.glee_AlwaysDropSkull = true

        end

        local wakeUpGesture = wakeUpGestures[math.random( 1, #wakeUpGestures )]
        self:DoGesture( wakeUpGesture, 1.25, true, { blendIn = 0 } )
        data.HasSetup = true

    end,
    OnKilled = function( self, data ) -- happens at start of death anim
        if not self.glee_AlwaysDropSkull then
            self:Term_SpeakSoundNow( "npc/stalker/stalker_pain" .. math.random( 1, 3 ) .. ".wav", math.random( 20, 50 ) )

        end

        local headBone = self:LookupBone( "ValveBiped.Bip01_Head1" )
        if headBone then
            self:ManipulateBoneScale( headBone, Vector( 0.01, 0.01, 0.01 ) )
            self:ManipulateBonePosition( headBone, Vector( -5, 0, 0 ) )

        end
    end,
    GetDeathAnim = function( self, data ) -- fixes some jank with skull dropping / bone manipulation
        if not self.glee_AlwaysDropSkull then return end

        self:SkeletonDeathFX()

        return {
            act = self.SkeleDeathAnim,
            rate = self.SkeleDeathAnimRate,
        }
    end,
    OnDamaged = function( self, _data, dmg )
        local hitPos = dmg:GetDamagePosition()
        if hitPos:IsZero() then -- melee and blasts often leave it unset
            hitPos = self:WorldSpaceCenter()

        end

        local fx = EffectData()
        fx:SetOrigin( hitPos )
        fx:SetEntity( self )
        fx:SetScale( math.Clamp( dmg:GetDamage() / 20, 0.25, 3 ) )
        util.Effect( "eff_huntersglee_skeletonhurt", fx )

    end,
    NewWaterLevelWhileFalling = function( self, data, waterLevel )
        if waterLevel < 3 then return end
        self:TakeDamage( self:Health(), game.GetWorld(), game.GetWorld() )

    end,
    Think = function( self, data )
        if self:IsSpeaking() then return end
        local idleSound = self.infernSkele_IdleSounds[math.random( 1, #self.infernSkele_IdleSounds )]
        self:Term_SpeakSound( idleSound )

    end,
    TranslateActivity = function( self, data, act )
        if data.HasSetup then return end

        if act == ACT_MP_STAND_IDLE then
            return ACT_HL2MP_ZOMBIE_SLUMP_IDLE

        end

    end,
    OnJump = function( self, data, height )
        self:SkeletonJumpFX( height )

    end,
    EnemyFound = function( self, data )
        if self:Health() <= 0 then return end -- death anims keep thinking, this would cut off the death scream

        local cur = CurTime()
        if ( data.nextSpotScream or 0 ) > cur then return end

        data.nextSpotScream = cur + self.SkeleSpotScreamCooldown
        self:SkeletonSpotFX()

    end,
    -- rubberbanding for players who haven't found the sprint key yet
    ShouldRun = function( self, data )
        if not self.SkeleRunsAfterEnemySprints then return end

        local cur = CurTime()
        local enemy = self:GetEnemy()
        if IsValid( enemy ) and enemy:IsPlayer() and enemy:IsSprinting() then
            data.enemySprintedAt = cur

        end

        local sprintedRecently = data.enemySprintedAt and cur - data.enemySprintedAt < sprintMemory
        if not sprintedRecently then return false end

    end,
    -- watches the final speed, ShouldRun alone doesn't know what the movement tasks decided
    ModifyMovementSpeed = function( self, data, speed )
        if self:Health() <= 0 then return end -- same as EnemyFound, the killing hit angers them into running

        if self:GetCurrentSpeed() <= self.MoveSpeed then return end -- hasn't started getting up to speed

        local running = speed >= self.RunSpeed
        local startedRunning = running and not data.wasRunning
        data.wasRunning = running
        if not startedRunning then return end
        if not IsValid( self:GetEnemy() ) then return end

        local cur = CurTime()
        if ( data.nextChargeScream or 0 ) > cur then return end

        data.nextChargeScream = cur + self.SkeleChargeScreamCooldown
        self:SkeletonChargeFX()

    end,
}

local coroutine_yield = coroutine.yield

local huntRadius = 1000 -- how far from where they vanished we'll search
local trailHeight = 72 -- standing under them on an overpass isn't getting to where they vanished

-- have we run out of ways to chase an enemy we can't see?
-- true when we got to where they vanished, or we're stuck on the way there
local function lostTheTrail( self, myTbl, data, gotoPos )
    if myTbl.IsSeeEnemy then
        data.ClosestToTrail = nil
        return false

    end
    -- EnemyLastPos follows them for a moment after they leave our sight, let it settle
    if myTbl.TimeSinceEnemySpotted( self, myTbl ) < 2 then return false end

    local myPos = entMeta.GetPos( self )
    local lastPos = myTbl.EnemyLastPos
    if myPos:Distance2D( lastPos ) < 75 and math.abs( myPos.z - lastPos.z ) < trailHeight then return true end

    -- a route can lead away from them before it leads to them, so on one, measure along it
    -- the two measures don't compare, a route's always the longer, so switching starts over
    local dist = myTbl.SimplePathDistanceLeft( self, myTbl )
    local onRoute = dist ~= nil
    if not onRoute then
        dist = myPos:Distance2D( gotoPos )

    end
    if data.TrailOnRoute ~= onRoute then
        data.TrailOnRoute = onRoute
        data.ClosestToTrail = nil

    end

    local cur = CurTime()
    local closest = data.ClosestToTrail
    if not closest or dist < closest - 25 then
        data.ClosestToTrail = dist
        data.GiveUpTime = cur + math.Rand( 5, 8 ) -- long enough to bash a door down
        return false

    end
    return cur > data.GiveUpTime

end

-- can we walk straight there?
local function canWanderTo( self, myTbl, area, canStandRn )
    if canStandRn then
        return myTbl.CanStandAtPos( self, myTbl, entMeta.GetPos( self ), area:GetCenter() )

    end
    return area:IsPartiallyVisible( self:WorldSpaceCenter(), self )

end

-- how dueling runs at the enemy, the sentinel overrides this to run around pits
function ENT:SkeleChaseTo( myTbl, pos )
    myTbl.GotoPosSimple( self, myTbl, pos, 35, true )

end

local leapCooldown = { 4, 8 } -- seconds, after a leap at the enemy
local leapRecheck = 0.5 -- seconds, after a leap we couldn't make

function ENT:DoCustomTasks( defaultTasks )
    self.TaskList = {
        ["shooting_handler"] = defaultTasks["shooting_handler"],
        ["enemy_handler"] = defaultTasks["enemy_handler"],

        ["movement_handler"] = {
            StartsOnInitialize = true,

            BehaveUpdateMotion = function( self, data )
                local myTbl = entMeta.GetTable( self )
                local myNav = myTbl.GetCurrentNavArea( self, myTbl )
                if not IsValid( myNav ) then
                    local goDir = myTbl.loco:GetVelocity()
                    local speed = goDir:Length()
                    if speed < 10 then
                        goDir = VectorRand()

                    else
                        goDir.x = goDir.x / speed
                        goDir.y = goDir.y / speed
                        goDir.z = goDir.z / speed

                    end

                    local goPos = self:GetPos() + goDir * 100

                    myTbl.GotoPosSimple( self, myTbl, goPos, 35, true )

                elseif self.IsSeeEnemy then
                    self:TaskComplete( "movement_handler" )
                    self:StartTask( "movement_duelenemy", "i found an enemy" )

                else
                    self:TaskComplete( "movement_handler" )
                    self:StartTask( "movement_wander", "i dont see an enemy" )

                end
            end,
        },
        ["movement_duelenemy"] = {
            BehaveUpdateMotion = function( self, data )
                local myTbl = entMeta.GetTable( self )

                if myTbl.term_Dead then return end

                local enemy = myTbl.GetEnemy( self )

                if IsValid( enemy ) and enemy:Alive() then
                    local gotoPos
                    local fodder = myTbl.IsFodder
                    if myTbl.NothingOrBreakableBetweenEnemy then
                        gotoPos = entMeta.GetPos( enemy )
                        data.LastPosSeenEnemy = gotoPos
                        if not fodder then
                            local enemVelFlattened = enemy:GetVelocity()
                            enemVelFlattened.z = 0
                            gotoPos = gotoPos + enemVelFlattened / ( myTbl.DistToEnemy * 0.008 )

                        end
                    elseif data.LastPosSeenEnemy then
                        gotoPos = data.LastPosSeenEnemy
                        if vecMeta.DistToSqr( entMeta.GetPos( self ), gotoPos ) < 150^2 then
                            data.LastPosSeenEnemy = nil
                            data.ClosestToTrail = nil -- headed somewhere new

                        end
                    else
                        gotoPos = myTbl.EnemyLastPos

                    end

                    if lostTheTrail( self, myTbl, data, gotoPos ) then
                        self:TaskComplete( "movement_duelenemy" )
                        self:StartTask( "movement_wander", { HuntPos = myTbl.EnemyLastPos, HuntUntil = CurTime() + math.Rand( 20, 40 ) }, "they got away, searching" )
                        return

                    end

                    myTbl.SkeleChaseTo( self, myTbl, gotoPos )
                    if myTbl.Term_Leaps and not fodder and not myTbl.Term_LeapMinimizesHeight and self:IsOnGround() and myTbl.DistToEnemy < myTbl.DuelEnemyDist then
                        self:Anger( 5 )
                        local cur = CurTime()
                        if ( data.NextLeap or 0 ) < cur and self:GetVelocity():Length() <= myTbl.MoveSpeed then
                            local leapt = myTbl.JumpToPos( self, enemy:GetPos() ) -- jump directly to enemy's pos
                            if leapt then
                                data.NextLeap = cur + math.Rand( leapCooldown[1], leapCooldown[2] )

                            else
                                data.NextLeap = cur + leapRecheck

                            end
                        end
                    end
                elseif myTbl.TimeSinceEnemySpotted( self, myTbl ) > math.Rand( 3, 4 ) then
                    self:TaskComplete( "movement_duelenemy" )
                    self:StartTask( "movement_handler", "lost enemy for too long" )

                end
            end,
            ShouldRun = function( self, data )
                return self:IsAngry()

            end,
        },
        ["movement_wander"] = {
            OnStart = function( self, data )
                data.WanderPos = nil
                data.LastWanderPos = nil
                data.NextWanderChooseTime = 0
                data.LookAtVec = Vector( 0, 0, 0 )
                data.NextLookAt = 0

            end,
            BehaveUpdateMotion = function( self, data )
                local myTbl = self:GetTable()

                if myTbl.IsSeeEnemy then
                    self:TaskComplete( "movement_wander" )
                    self:StartTask( "movement_handler", "i see an enemy" )
                    return

                end

                -- find a random nearby pos on navmesh to wander to
                -- avoid returning to LastWanderArea > 75% of the time

                coroutine_yield()

                local needsNewPathGoal = not data.CurrentTaskGoalPos
                needsNewPathGoal = needsNewPathGoal or entMeta.GetPos( self ):Distance2D( data.CurrentTaskGoalPos ) < 35
                needsNewPathGoal = needsNewPathGoal or ( myTbl.GetCurrentSpeed( self ) < 10 and CurTime() > data.NextWanderChooseTime )

                coroutine_yield()

                if needsNewPathGoal then
                    local myPos = self:GetPos()
                    local chosenPos
                    local chosenArea

                    local allies = myTbl.GetNearbyAllies( self )

                    coroutine_yield()

                    for _, ally in ipairs( allies ) do
                        coroutine_yield()
                        if not IsValid( ally ) then continue end
                        if not ally.IsSeeEnemy then continue end

                        local alliesPos = ally:GetPos()
                        if alliesPos:DistToSqr( myPos ) < 150^2 then continue end -- already with them, keep moving
                        if not self:ClearOrBreakable( myPos, alliesPos ) then continue end

                        chosenPos = alliesPos
                        chosenArea = ally:GetCurrentNavArea()
                        break

                    end

                    if not chosenPos then

                        coroutine_yield()
                        local myNav = myTbl.GetCurrentNavArea( self, myTbl )
                        if not IsValid( myNav ) then
                            self:TaskComplete( "movement_wander" )
                            self:StartTask( "movement_handler", "i ended up somewhere wrong!" )
                            return

                        end
                        local finalAreasToCheck = myTbl.GetSimpleGoalAreas( myNav )
                        coroutine_yield()

                        local lastArea = data.LastWanderArea
                        local currsDistToLast
                        if IsValid( lastArea ) then
                            currsDistToLast = myNav:GetCenter():Distance( lastArea:GetCenter() )

                        end
                        local hunting = data.HuntPos and data.HuntUntil > CurTime()
                        local myDistToHunt = hunting and myPos:Distance( data.HuntPos )

                        local canStandRn = myTbl.CanStandUp( self, myTbl )
                        for _ = 1, 20 do
                            if #finalAreasToCheck <= 0 then break end -- math.random( 1, 0 ) errors
                            coroutine_yield()

                            local area = table.remove( finalAreasToCheck, math.random( 1, #finalAreasToCheck ) )
                            if not IsValid( area ) then continue end
                            if currsDistToLast then
                                local distToLast = area:GetCenter():Distance( lastArea:GetCenter() )
                                if distToLast < currsDistToLast * math.Rand( 0.9, 1 ) then continue end

                            end

                            local areasCenter = area:GetCenter()
                            if hunting then
                                local distToHunt = areasCenter:Distance( data.HuntPos )
                                if distToHunt > huntRadius and distToHunt > myDistToHunt then continue end

                            end

                            if not canWanderTo( self, myTbl, area, canStandRn ) then continue end

                            chosenPos = areasCenter
                            chosenArea = area
                            --debugoverlay.Line( self:WorldSpaceCenter(), chosenPos, 5, Color( 0, 255, 0 ), true )
                            break

                        end

                        -- boxed in, any neighbor beats standing here
                        if not chosenPos and IsValid( myNav ) then
                            for _, area in RandomPairs( myNav:GetAdjacentAreas() ) do
                                coroutine_yield()
                                if not IsValid( area ) then continue end
                                if not canWanderTo( self, myTbl, area, canStandRn ) then continue end

                                chosenPos = area:GetCenter()
                                chosenArea = area
                                break

                            end
                        end
                    end

                    if chosenPos then
                        data.NextWanderChooseTime = CurTime() + math.Rand( 2, 5 )
                        data.CurrentTaskGoalPos = chosenPos
                        data.LastWanderArea = chosenArea

                    end
                end

                if data.CurrentTaskGoalPos then
                    -- measured from our hull, so it has to be well under the 35 above or we stop before we "arrive"
                    myTbl.GotoPosSimple( self, myTbl, data.CurrentTaskGoalPos, 5, true )

                    if data.NextLookAt > CurTime() then return end
                    data.NextLookAt = CurTime() + math.Rand( 0.05, 0.2 )

                    local lookJitterScale = 25
                    if self:IsReallyAngry() then
                        lookJitterScale = 75

                    elseif self:IsAngry() then
                        lookJitterScale = 50

                    end

                    data.LookAtVec:SetUnpacked(
                        data.CurrentTaskGoalPos.x + math.random( -lookJitterScale, lookJitterScale ),
                        data.CurrentTaskGoalPos.y + math.random( -lookJitterScale, lookJitterScale ),
                        data.CurrentTaskGoalPos.z + math.random( -lookJitterScale, lookJitterScale )
                    )
                    self:justLookAt( data.LookAtVec )
                    myTbl.lastShootingType = "infernalskeleton_wander"

                end

            end,
            ShouldRun = function( self, data )
                return self:IsReallyAngry()

            end,
            ShouldWalk = function( self, data )
                return not self:IsAngry()

            end
        },
    }
end