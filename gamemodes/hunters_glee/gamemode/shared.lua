
DeriveGamemode( "sandbox" )

-- GLOBALS!
GM.ROUND_INVALID    = -1 -- tell people to install a navmesh
GM.ROUND_SETUP      = 0 -- wait until the navmesh has definitely spawned
GM.ROUND_ACTIVE     = 1 -- death has consequences and score can accumulate
GM.ROUND_INACTIVE   = 2 -- let players run around, get discounts, and prevent death
GM.ROUND_LIMBO      = 3 -- just display winners
GM.ROUND_TESTSTATE  = 4 -- do nothing, no hunters, just exists for testing and development

GM.TEAM_PLAYING = 1 -- alive
GM.TEAM_SPECTATE = 2 -- spectating, as a ghost
GM.TEAM_ESCAPED = 3 -- spectating, but you can't respawn, get cooler items in the shop and free bot controlling

GM.IsReallyHuntersGlee = true

GM.Name = "Hunter's Glee"
GM.Author = "StrawWagen"
GM.Email = "strawwagen1@gmail.com"
GM.Website = "N/A"

GM.TheTutorialMisery = "infernal_glee_easy"

GM.DataFileDirectory = "hunters_glee"

CreateConVar( "glee_discord_url", "", FCVAR_ARCHIVE + FCVAR_REPLICATED, "Adds a discord join link for your server in the glee scoreboard." )

include( "lib/sh_gleehelpers.lua" )

include( "player_class/player_termrunner.lua" )
include( "sh_player.lua" )

include( "modules/playergender/sh_playergender.lua" )
include( "modules/panic/sh_panic.lua" )
include( "modules/banking/sh_banking.lua" )
include( "modules/escaping/sh_escaperewards.lua" )
include( "modules/banking/sh_envoy.lua" ) -- uses sh_escaperewards' CreateDefaultingConVar
include( "modules/sh_deathsounds.lua" )
include( "modules/sh_slowmopitch.lua" )
include( "modules/sh_danceslowdown.lua" )
include( "modules/sh_playerdrowning.lua" )
include( "modules/sh_compathacks.lua" )

include( "modules/guilt/sh_guilt.lua" )
include( "modules/battery/sh_battery.lua" )
include( "modules/thirdpersonflashlight/sh_flashlight.lua" )
include( "modules/sh_detecthunterkills.lua" )
include( "modules/voicestats/sh_voicestats.lua" )
include( "modules/spectatewatching/sh_spectatewatching.lua" )
include( "modules/shopitems/sh_shophelpers.lua" )
include( "modules/spawnset/core/sh_spawnsetregistry.lua" )
include( "modules/spawnset/core/sh_spawnsetcommands.lua" )
include( "modules/spawnset/vote/sh_spawnsetvote.lua" )
include( "modules/spawnset/nominate/sh_spawnsetnominate.lua" )
include( "modules/spawnset/runtime/sh_spawnpoolutil.lua" )
include( "modules/spawnset/runtime/sh_sethelpers.lua" )
include( "modules/spawnset/bosses/sh_bosshandler.lua" )
include( "modules/unsandboxing/sh_unsandboxing.lua" )
include( "modules/stickyslams/sh_stickyslams.lua" )
include( "modules/pickupnotices/sh_pickupnotices.lua" )

include( "modules/shop/sh_shopshared.lua" )
include( "modules/shop/sh_globalcooldowns.lua" )
include( "modules/firsttimeplayers/sh_firsttimeplayers.lua" )

include( "modules/shopitems/sh_shoptags.lua" )
include( "modules/shopitems/sh_shopslots.lua" )
include( "modules/shop/sh_shopcategories.lua" )
include( "modules/shopitems/sh_itemverification.lua" )

-- does not include sh_statuseffectbase, that one is used to return a status effect table

if SERVER then -- load order has to be right :(
    include( "modules/shopitems/sv_shopgobbler.lua" )

end

function GM:SharedSetup()
    GAMEMODE:ResetShopItemCooldowns()
    GAMEMODE:ShopInitialThink()

end

local function postCleanupMap()

    GAMEMODE:SharedSetup()

    if SERVER then
        GAMEMODE:ApplyMapHacks()

        hook.Run( "glee_post_cleanupmap" )

        if GAMEMODE.blockCleanupSetup then return end

        hook.Run( "glee_post_realcleanupmap" )

        GAMEMODE:StopAllMusic()

        for _, ply in ipairs( player.GetAll() ) do
            ply.isSetup = nil
            ply:ResetSkulls()

        end

        GAMEMODE:TermHuntSetup()

    end
end

-- round reset, status effect cleanup, and player setup all live in here, any addon's PostCleanupMap hook returning a value would skip GM:PostCleanupMap
-- with ULib, HOOK_MONITOR_HIGH runs this before every other hook, so none of them can skip it
hook.Add( "PostCleanupMap", "glee_postcleanupmap", postCleanupMap, HOOK_MONITOR_HIGH )

function GM:InitPostEntity()
    GAMEMODE:SharedSetup()

end

function GM:Initialize()
    if SERVER then
        GAMEMODE:TermHuntSetup()
        GAMEMODE:concmdSetup()

    end
end

function GM:ResetShopItemCooldowns()
    if SERVER then
        net.Start( "glee_resetplayershopcooldowns" )
        net.Broadcast()

        for _, currentPlayer in ipairs( player.GetAll() ) do
            currentPlayer.shopItemCooldowns = {}

        end
    else
        LocalPlayer().shopItemCooldowns = {}
    end
end

function GM:GetSpawnSetName()
    local name = GetGlobalString( "GLEE_SpawnSetName", "N/A" )
    local registered = self:GetRegisteredSpawnSet( name )
    if not registered then return name, "N/A" end

    return name, registered.prettyName

end

function GM:GetSpawnSetDescription()
    local name = self:GetSpawnSetName()
    local registered = self:GetRegisteredSpawnSet( name )
    if not registered then return "" end

    return registered.description

end


GM.IsUnderSky_Distance = 12000

local vec12kZ = Vector( 0, 0, GM.IsUnderSky_Distance )

function GM:IsUnderSky( pos )
    -- get the sky
    local skyTraceDat = {
        start = pos,
        endpos = pos + vec12kZ,
        mask = CONTENTS_SOLID,
    }
    local skyTraceResult = util.TraceLine( skyTraceDat )

    if skyTraceResult.HitSky then
        return true, skyTraceResult.HitPos, skyTraceResult

    elseif not skyTraceResult.Hit then
        return true, skyTraceResult.HitPos, skyTraceResult

    else
        return nil, skyTraceResult.HitPos, skyTraceResult

    end
end