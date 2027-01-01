-- Thank you to the developers of https://steamcommunity.com/sharedfiles/filedetails/?id=1682679491 for the annabelle weapon model and sounds!!
--[[
    Model and textures: fozieus
    Sounds: Valve, Buu342
    Animations: Buu342
    Well-needed texture polish pass, and the normal map: wawa ( @l3.33 on discord )
--]]
-- Give 'em awards and follows!

SWEP.PrintName    = "Annabelle"
SWEP.Author       = "fozieus, Buu342, Boomertaters + Straw W Wagen, wawa"
SWEP.Category     = "Hunter's Glee"
SWEP.Instructions = "DO. NOT. MISS."

SWEP.Spawnable    = true
SWEP.AdminOnly    = false
SWEP.UseHands     = true

SWEP.Primary.Damage         = 110
SWEP.Primary.ClipSize       = 6
SWEP.Primary.DefaultClip    = 36
SWEP.Primary.NumShots       = 1
SWEP.Primary.Spread         = 0
SWEP.Primary.Automatic      = false
SWEP.Primary.Ammo           = "GLEE_ANNABELLE_SLUGS"

SWEP.Secondary.ClipSize     = -1
SWEP.Secondary.DefaultClip  = -1
SWEP.Secondary.Automatic    = false
SWEP.Secondary.Ammo         = "none"

SWEP.Weight         = 12
SWEP.AutoSwitchTo   = false
SWEP.AutoSwitchFrom = false
SWEP.Slot           = 3
SWEP.SlotPos        = 1
SWEP.DrawAmmo       = true
SWEP.DrawCrosshair  = true

SWEP.ViewModel = "models/glee/weapons/annabelle/v_glee_annabelle.mdl"
SWEP.WorldModel = "models/glee/weapons/annabelle/w_glee_annabelle.mdl"

SWEP.Range = 10000 -- for term ai

if CLIENT then
    terminator_Extras.glee_CL_SetupSwep( SWEP, "termhunt_annabelle", "materials/vgui/hud/killicon/termhunt_annabelle.png" )

    function SWEP:HintPostStack()
        local owner = self:GetOwner()
        if not IsValid( owner ) then return end

        if self:Clip1() <= 0 and owner:GetAmmoCount( self.Primary.Ammo ) <= 0 then return true, "NO SLUGS LEFT\nBuy another Annabelle in the shop..." end

    end

    language.Add( "GLEE_ANNABELLE_SLUGS_ammo", "Slugs" )

end

function SWEP:SetupDataTables()
    self:NetworkVar( "Bool",  0, "Reloading" )
    self:NetworkVar( "Bool",  1, "Firing" )
    self:NetworkVar( "Bool",  2, "CancellingReload" )
    self:NetworkVar( "Float", 0, "DamageMult" )
    self:NetworkVar( "Float", 1, "SpeedMult" )

end

function SWEP:ResetStats()
    self:SetDamageMult( 1 )
    self:SetSpeedMult( 1 )

end

SWEP.MaxDamageMult = 3.5
SWEP.MaxSpeedMult = 3
SWEP.MinDamageMult = 0.75
SWEP.MinSpeedMult = 0.75

function SWEP:AdjustStats( hitLiving )
    if hitLiving then
        self:SetDamageMult( math.min( self:GetDamageMult() + 0.4, self.MaxDamageMult ) )
        self:SetSpeedMult( math.min( self:GetSpeedMult() + 0.075, self.MaxSpeedMult ) )

    else
        self:SetDamageMult( math.max( self:GetDamageMult() - 1, self.MinDamageMult ) )
        self:SetSpeedMult( math.max( self:GetSpeedMult() - 0.2, self.MinSpeedMult ) )

    end
end


function SWEP:Initialize()
    self:SetHoldType( "shotgun" )

    if SERVER then
        self:ResetStats()
        self:SetReloading( false )
        self:SetFiring( false )
        self:SetCancellingReload( false )

    end
end

function SWEP:Deploy()
    self:SendWeaponAnim( ACT_VM_DRAW )

    if SERVER then
        self:ResetStats()
        self:SetReloading( false )
        self:SetFiring( false )
        self:SetCancellingReload( false )

    end

    return true
end

function SWEP:Holster()
    if SERVER then
        self:SetReloading( false )
        self:SetFiring( false )
        self:SetCancellingReload( false )

    end

    return true
end


function SWEP:PrimaryAttack()
    if self:GetReloading() then return end
    if self:GetFiring() then return end
    if not self:CanPrimaryAttack() then return end

    local owner = self:GetOwner()
    owner:LagCompensation( true )

    local speedMult = self:GetSpeedMult()

    self:SetNextPrimaryFire( CurTime() + 0.85 / speedMult )
    self:TakePrimaryAmmo( 1 )
    self:ShootBullet( owner )

    local punchAng = Angle( -2 * speedMult, math.Rand( -0.3, 0.3 ) * speedMult, 0 )
    owner:ViewPunch( punchAng )

    if SERVER then
        self:SetFiring( true )

        timer.Create( "glee_annabelle_pump" .. self:GetCreationID(), 0.40 / speedMult, 1, function()
            if not IsValid( self ) then return end

            self:EmitSound( "hunters_glee/annabelle/rifle_pump.wav", 82, 100 * self:GetSpeedMult(), 0.75, CHAN_ITEM )
            self:SetFiring( false )

        end )
    end

    owner:LagCompensation( false )

end

function SWEP:SecondaryAttack()
end

function SWEP:Think()
    if not SERVER then return end
    if not self:GetReloading() then return end
    if self:GetCancellingReload() then return end

    local owner = self:GetOwner()
    if not IsValid( owner ) then return end

    if owner:KeyDown( IN_ATTACK ) and self:Clip1() > 0 then
        self:SetCancellingReload( true )

    end
end

function SWEP:ShootBullet( owner )

    self:SendWeaponAnim( ACT_VM_PRIMARYATTACK )
    if IsFirstTimePredicted() then
        owner:MuzzleFlash()
    end
    owner:SetAnimation( PLAYER_ATTACK1 )

    local vm = owner:GetViewModel()
    local speedMult = self:GetSpeedMult()

    if IsValid( vm ) then
        vm:SetPlaybackRate( speedMult )
    end

    self:EmitSound( "hunters_glee/annabelle/rifle_fire.wav", 88, 100 * speedMult, 0.75, CHAN_WEAPON )

    local hitLiving

    owner:FireBullets( {
        Num         = self.Primary.NumShots,
        Src         = owner:GetShootPos(),
        Dir         = owner:GetAimVector(),
        Spread      = Vector( self.Primary.Spread, self.Primary.Spread, 0 ),
        TracerName  = "AirboatGunTracer",
        Tracer      = 1,
        Force       = 5 * self:GetDamageMult(),
        Damage      = self.Primary.Damage * self:GetDamageMult(),
        AmmoType    = "GLEE_ANNABELLE_SLUGS",
        Callback    = function( _, trace, _ )
            if not SERVER then return end

            local ent = trace.Entity

            if not IsValid( ent ) then return end

            local bloodColor = ent:GetBloodColor()

            if not hitLiving then
                local bleeds = bloodColor and bloodColor ~= DONT_BLEED
                -- some addons' creatures aren't npcs or nextbots, but they bleed, or glee spawned them as a hunter
                hitLiving = ent:IsPlayer() or ent:IsNPC() or ent:IsNextBot() or bleeds or ent:GetNW2Bool( "glee_IsHunter" )
                timer.Simple( 0, function()
                    if not IsValid( self ) then return end
                    self:EmitSound( "weapons/shotgun/shotgun_dbl_fire.wav", 88, 100 / ( speedMult * 0.9 ), 0.5, CHAN_STATIC )

                end )
            end

            local pos = trace.HitPos
            local normal = trace.HitNormal

            timer.Simple( 0, function()
                if bloodColor == BLOOD_COLOR_MECH then
                    local effect = EffectData()
                    effect:SetColor( bloodColor )
                    effect:SetScale( 1 )
                    effect:SetMagnitude( 4 )
                    effect:SetOrigin( pos )
                    effect:SetNormal( normal )
                    util.Effect( "Sparks", effect )

                elseif bloodColor and bloodColor ~= DONT_BLEED then
                    local effect = EffectData()
                    effect:SetColor( bloodColor )
                    effect:SetFlags( 3 )
                    effect:SetScale( 12 )
                    effect:SetOrigin( pos )
                    effect:SetNormal( normal )
                    util.Effect( "bloodspray", effect )

                end
            end )
        end
    } )

    self:AdjustStats( hitLiving )

end


function SWEP:Reload()
    if not IsFirstTimePredicted() then return end
    if self:GetReloading() then return end
    if self:GetFiring() then return end
    if self:Clip1() >= self:GetMaxClip1() then return end -- full

    local owner = self:GetOwner()

    if owner:GetAmmoCount( self.Primary.Ammo ) <= 0 then return end

    local speedMult = self:GetSpeedMult()

    self:SendWeaponAnim( ACT_SHOTGUN_RELOAD_START )
    owner:SetAnimation( PLAYER_RELOAD )

    if SERVER then
        self.ReloadSpeedMult = speedMult
        self:SetReloading( true )
        self:SetCancellingReload( false )
        self:SetNextPrimaryFire( CurTime() + 2 / speedMult )

        timer.Simple( 0.45 / speedMult, function()
            if not IsValid( self ) then return end
            self:ReloadLoop()

        end )
    end
end

function SWEP:ReloadLoop()
    if not self:GetReloading() then return end

    local owner = self:GetOwner()
    if not IsValid( owner ) then return end -- was dropped!

    if self:GetCancellingReload() or self:Clip1() >= 6 or owner:GetAmmoCount( self.Primary.Ammo ) <= 0 then
        self:SetCancellingReload( false )
        self:FinishReload()

        return

    end

    local speedMult = self.ReloadSpeedMult or 1

    self:EmitSound( "hunters_glee/annabelle/insert.wav", 75, 100 * speedMult, 1, CHAN_ITEM )
    self:SendWeaponAnim( ACT_VM_RELOAD )
    self:SetNextPrimaryFire( CurTime() + 2 / speedMult )
    owner:RemoveAmmo( 1, self.Primary.Ammo )
    self:SetClip1( self:Clip1() + 1 )

    timer.Create( "glee_annabelle_reloadloop" .. self:GetCreationID(), 0.60 / speedMult, 1, function()
        if not IsValid( self ) then return end
        self:ReloadLoop()

    end )
end

function SWEP:FinishReload()
    if not self:GetReloading() then return end

    local speedMult = self.ReloadSpeedMult or 1

    self:SetReloading( false )

    local untilFireAdd = 0.5 / speedMult

    self:SetNextPrimaryFire( CurTime() + untilFireAdd )
    self:SendWeaponAnim( ACT_SHOTGUN_RELOAD_FINISH )

    timer.Create( "glee_annabelle_finishanim" .. self:GetCreationID(), untilFireAdd, 1, function()
        if not IsValid( self ) then return end
        if self:GetReloading() then return end
        if self:GetFiring() then return end

        self:EmitSound( "weapons/smg1/switch_single.wav", 80, 100 * speedMult, 1, CHAN_ITEM )

        self:SendWeaponAnim( ACT_VM_IDLE )

    end )
end

