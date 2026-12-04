
-- Slop HUD, a bargain that swaps your HUD for the worst one imaginable
-- it's an information buff that looks and sounds terrible, that's what you're paid for
--
-- this file puts it together, each piece is its own file in lua/glee_slophud/, see pieces below
-- what they all rely on is in cl_shared.lua, start there
-- the look of glee's own panels is the "slop" style, glee_hud/styles/cl_slop.lua, hardcoded bits are slop's own
--
-- Slop HUD, https://steamcommunity.com/sharedfiles/filedetails/?id=3701867447
-- by https://steamcommunity.com/profiles/76561198836492014

local shopHelpers = GAMEMODE.shopHelpers

local effectName = "slop_hud"

if SERVER then
    for _, fileName in ipairs( file.Find( "glee_slophud/*.lua", "LUA" ) ) do
        AddCSLuaFile( "glee_slophud/" .. fileName )

    end

    -- strangers who call, one file each
    for _, fileName in ipairs( file.Find( "glee_slophud/callers/*.lua", "LUA" ) ) do
        AddCSLuaFile( "glee_slophud/callers/" .. fileName )

    end

    GAMEMODE:RegisterStatusEffect( effectName,
        function() end -- the client does all the work, the server only has to hold it
    )
end

if CLIENT then
    include( "glee_slophud/cl_shared.lua" ) -- every piece uses it, so it's first
    local shared = terminator_Extras.glee_SlopShared

    -- each file returns a function that takes slop, anything it returns ends up on slop under its name
    -- a piece with a Draw is drawn by being in drawOrder
    -- a piece's hooks need its name as their id, or it replaces someone else's, slop.effect:Hook( "Think", "barney", ... )
    local pieces = {
        { name = "tv", setup = include( "glee_slophud/cl_tv.lua" ) },
        { name = "phone", setup = include( "glee_slophud/cl_phone.lua" ) },
        { name = "overlays", setup = include( "glee_slophud/cl_overlays.lua" ) },
        { name = "calls", setup = include( "glee_slophud/cl_calls.lua" ) },
        { name = "unwelcome", setup = include( "glee_slophud/cl_unwelcome.lua" ) },
        { name = "popups", setup = include( "glee_slophud/cl_popups.lua" ) },

        { name = "vitals", setup = include( "glee_slophud/cl_vitals.lua" ) },
        { name = "news", setup = include( "glee_slophud/cl_news.lua" ) },
        { name = "scanner", setup = include( "glee_slophud/cl_scanner.lua" ) },
        { name = "crosshair", setup = include( "glee_slophud/cl_crosshair.lua" ) },

        { name = "blackBox", setup = include( "glee_slophud/cl_blackbox.lua" ) },
        { name = "barney", setup = include( "glee_slophud/cl_barney.lua" ) },
        { name = "events", setup = include( "glee_slophud/cl_events.lua" ) },
        { name = "egoDeath", setup = include( "glee_slophud/cl_egodeath.lua" ) },
        { name = "spectators", setup = include( "glee_slophud/cl_spectators.lua" ) },
        { name = "bubbles", setup = include( "glee_slophud/cl_bubbles.lua" ) },
        { name = "whisper", setup = include( "glee_slophud/cl_whisper.lua" ) },
        { name = "noAmmo", setup = include( "glee_slophud/cl_noammo.lua" ) },
    }

    -- later ones are on top
    local drawOrder = {
        "blackBox", "vitals", "news", -- these are there from the start, the rest wait for the startup
        "barney", -- before the events, so the mossball cam is over him
        "scanner", "tv", "events", "egoDeath", "overlays", "crosshair", "bubbles", "whisper", "noAmmo",
    }
    local drawnInStartup = { blackBox = true, vitals = true, news = true }

    -- the engine's, slop draws its own
    local hiddenEngineHud = {
        CHudHealth = true,
        CHudBattery = true,
        CHudAmmo = true,
        CHudSecondaryAmmo = true,
        CHudCrosshair = true,
    }

    -- glee's, slop says the same things its own way, but only while you're alive
    local hiddenGleeHud = {
        score = true, -- the money in the news
        killfeed = true, -- the news, and the phone
        battery = true, -- the shield
        heartbeat = true, -- the kick drum
    }

    local beatSound = "hunters_glee/slop/beat.mp3"
    local fovMultiplier = 0.8 -- of whatever fov they'd have had, once the startup is over

    -- burning has a sound, it repeats for as long as you are
    -- a wav is only a loop to the engine if it says so, so this starts it again when it's over
    local fireSound = "hunters_glee/slop/fire.wav"

    local function setupBurning( slop )
        local fireLength = SoundDuration( fireSound )
        local burning = CreateSound( slop.owner, fireSound )
        local burningUntil = 0

        slop.effect:Timer( "slop_fire", 0.1, 0, function()
            if slop:IsAlive() and slop.owner:IsOnFire() then
                if CurTime() >= burningUntil then
                    burning:Stop()
                    burning:Play()
                    burningUntil = CurTime() + math.max( fireLength, 0.1 )

                end

            elseif burningUntil > 0 then
                burning:Stop()
                burningUntil = 0

            end
        end )

        slop.effect:AddTeardown( function() burning:Stop() end )

    end

    -- a narrower view
    -- returning a view from CalcView skips GM:CalcView, which is the taunt cam and weapons' own views,
    -- so this asks everything else for the view it would have given, and only squeezes its fov
    local function hookView( slop )
        local askingForView = false

        slop.effect:Hook( "CalcView", function( ply, pos, ang, fov, znear, zfar )
            if askingForView or not slop:IsAlive() then return end

            askingForView = true
            local ok, view = pcall( hook.Run, "CalcView", ply, pos, ang, fov, znear, zfar )
            askingForView = false

            if not ok or not istable( view ) then return end

            view.fov = ( view.fov or fov ) * Lerp( slop:ViewSqueeze(), 1, fovMultiplier )
            return view

        end )
    end

    -- everything of glee's and the engine's that slop swaps out
    local function hookHud( slop )
        -- the whole hud, and glee's panels with it, are drawn in the slop style
        slop.effect:Hook( "glee_cl_genericstyle", function() return "slop" end )

        slop.effect:Hook( "HUDShouldDraw", function( name )
            if hiddenEngineHud[name] then return false end

        end )

        slop.effect:Hook( "glee_cl_hudshoulddraw", function( name )
            if hiddenGleeHud[name] and slop:IsAlive() then return false end

        end )

        -- the heartbeat is a kick drum
        slop.effect:Hook( "glee_cl_playheartbeat", function( ply, pitch, volume )
            ply:EmitSound( beatSound, 100, pitch, volume )
            return true

        end )

        slop.effect:Hook( "glee_cl_aliveplyhud", function()
            local scrw = ScrW()
            local scrh = ScrH()
            local startupOver = slop:IsStartupOver()

            for _, name in ipairs( drawOrder ) do
                if startupOver or drawnInStartup[name] then slop[name].Draw( scrw, scrh ) end

            end
        end )
    end

    GAMEMODE:RegisterStatusEffect( effectName,
        function( self, owner ) -- setup func
            if LocalPlayer() ~= owner then return end

            local slop = shared.NewSlop( self, owner )

            shared.active = slop -- for the debug commands
            self:AddTeardown( function() shared.active = nil end )

            for _, piece in ipairs( pieces ) do
                slop[piece.name] = piece.setup( slop )

            end

            setupBurning( slop )
            hookView( slop )
            hookHud( slop )

        end
    )
end

-- new players don't see this yet, it's not for them
-- a day of guilt or a bank account means they've been around, either does it
-- canPurchase checks that it's shown first, so this is the purchase check too
local guiltDaysNeeded = 1

local function beenAroundACheck( purchaser )
    if purchaser:BankHasAccount() then return true end
    if GAMEMODE:GetPersistentGuilt( purchaser ) >= guiltDaysNeeded then return true end

    return false, "Only for people who've been here a while."

end

local items = {
    ["slop_hud"] = {
        name = "GLEE HUD V2.57.",
        desc = "ALL INFORMATION ALL THE TIME\nYOU WILL NEVER BE WITHOUT INFORMATION\nA MUCH IMPROVED EXPERIENCE.\nTHE TRUE GLEE EXPERIENCE" .. GAMEMODE.glee_BargainDescrip,
        shCost = -800,
        markup = 0.2,
        cooldown = math.huge,
        tags = { "MUTATIONS", "Debuff", "RareBargain", "Bargain" },
        purchaseTimes = {
            GAMEMODE.ROUND_INACTIVE,
            GAMEMODE.ROUND_ACTIVE,
        },
        weight = -90,
        shCanShowInShop = { beenAroundACheck },
        shPurchaseCheck = { shopHelpers.aliveCheck, },
        svOnPurchaseFunc = function( purchaser )
            purchaser:GiveStatusEffect( effectName )

        end,
    },
}

GAMEMODE:GobbleShopItems( items )
