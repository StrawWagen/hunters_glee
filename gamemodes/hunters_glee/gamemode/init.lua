-- ADDCS
AddCSLuaFile( "shared.lua" )
AddCSLuaFile( "cl_init.lua" )
AddCSLuaFile( "modules/cl_winscreen.lua" )
AddCSLuaFile( "modules/cl_scoreboard.lua" )
AddCSLuaFile( "modules/cl_obfuscation.lua" )
AddCSLuaFile( "modules/cl_fallingwind.lua" )
AddCSLuaFile( "modules/killfeed/cl_killfeedoverride.lua" )

AddCSLuaFile( "modules/modelscale/cl_modelscale.lua" )

AddCSLuaFile( "modules/deadplayerfx/cl_souls.lua" )
AddCSLuaFile( "modules/deadplayerfx/cl_deaddesaturation.lua" )
AddCSLuaFile( "modules/deadpositions/cl_deadpositions.lua" )

AddCSLuaFile( "modules/spectatewatching/cl_watchscorer.lua" )
AddCSLuaFile( "modules/spectatewatching/cl_watchcamera.lua" )

AddCSLuaFile( "modules/bonemaniphandler/cl_bonemanip.lua" )

AddCSLuaFile( "modules/escaping/cl_escaping.lua" )
AddCSLuaFile( "modules/escaping/cl_escapecounts.lua" )

AddCSLuaFile( "modules/documents/cl_documents.lua" )

AddCSLuaFile( "modules/banking/cl_banking.lua" )
AddCSLuaFile( "modules/banking/cl_bankconsent.lua" )

AddCSLuaFile( "modules/statuseffects/cl_statuseffects.lua" )
AddCSLuaFile( "modules/statuseffects/sh_statuseffectbase.lua" )

AddCSLuaFile( "modules/clientsets/cl_clientsets.lua" )
AddCSLuaFile( "modules/lessons/cl_lessons.lua" )

AddCSLuaFile( "modules/clhud/cl_topleftinfo.lua" )
AddCSLuaFile( "modules/clhud/cl_bpm.lua" )
AddCSLuaFile( "modules/clhud/cl_battery.lua" )
AddCSLuaFile( "modules/clhud/cl_backslot.lua" )
AddCSLuaFile( "modules/orbitcamera/cl_orbitcamera.lua" )
AddCSLuaFile( "modules/clhud/cl_plynames.lua" )
AddCSLuaFile( "modules/clhud/cl_bosshealthbar.lua" )
AddCSLuaFile( "modules/voice/cl_voicefeed.lua" )
AddCSLuaFile( "modules/clhud/cl_noticefeed.lua" )
AddCSLuaFile( "modules/voice/cl_voicedebug.lua" )
AddCSLuaFile( "modules/pickupnotices/sh_pickupnotices.lua" )
AddCSLuaFile( "modules/pickupnotices/cl_pickupnotices.lua" )
AddCSLuaFile( "modules/cl_spectateflashlight.lua" )
AddCSLuaFile( "modules/music/cl_music.lua" )
AddCSLuaFile( "modules/thirdpersonflashlight/cl_flashlight.lua" )
AddCSLuaFile( "modules/thirdpersonflashlight/sh_flashlight.lua" )
AddCSLuaFile( "modules/decrees/cl_decrees.lua" )
AddCSLuaFile( "modules/firsttimeplayers/cl_firsttimeplayers.lua" )
AddCSLuaFile( "modules/firsttimeplayers/cl_spawnprotection.lua" )
AddCSLuaFile( "modules/firsttimeplayers/cl_gleetings.lua" )
AddCSLuaFile( "modules/firsttimeplayers/sh_firsttimeplayers.lua" )

AddCSLuaFile( "modules/contextmenu_widgets/cl_desktopwindowgate.lua" )
AddCSLuaFile( "modules/contextmenu_widgets/cl_banktop.lua" )
AddCSLuaFile( "modules/contextmenu_widgets/cl_tauntmenu.lua" )
AddCSLuaFile( "modules/contextmenu_widgets/cl_settingsmenu.lua" )
AddCSLuaFile( "modules/contextmenu_widgets/cl_guiltchecker.lua" )
AddCSLuaFile( "modules/contextmenu_widgets/cl_miserynominations.lua" )
AddCSLuaFile( "modules/contextmenu_widgets/cl_desktopiconbackdrops.lua" )

AddCSLuaFile( "modules/shop/cl_shopstandards.lua" )
AddCSLuaFile( "modules/shop/cl_shoppinggui.lua" )
AddCSLuaFile( "modules/shop/sh_shopshared.lua" )
AddCSLuaFile( "modules/shop/sh_globalcooldowns.lua" )

AddCSLuaFile( "lib/sh_gleehelpers.lua" )
AddCSLuaFile( "sh_player.lua" )

-- SHARED INCLUDES
AddCSLuaFile( "modules/playergender/sh_playergender.lua" )
AddCSLuaFile( "modules/panic/sh_panic.lua" )
AddCSLuaFile( "modules/panic/cl_tunnelvision.lua" )
AddCSLuaFile( "modules/panic/cl_heartattacktunnel.lua" )
AddCSLuaFile( "modules/banking/sh_banking.lua" )
AddCSLuaFile( "modules/escaping/sh_escaperewards.lua" )
AddCSLuaFile( "modules/banking/sh_envoy.lua" )
AddCSLuaFile( "modules/sh_deathsounds.lua" )
AddCSLuaFile( "modules/sh_slowmopitch.lua" )
AddCSLuaFile( "modules/sh_danceslowdown.lua" )
AddCSLuaFile( "modules/sh_playerdrowning.lua" )
AddCSLuaFile( "modules/sh_compathacks.lua" )
AddCSLuaFile( "modules/sh_detecthunterkills.lua" )
AddCSLuaFile( "modules/voice/sh_voicestats.lua" )
AddCSLuaFile( "modules/spectatewatching/sh_spectatewatching.lua" )

AddCSLuaFile( "modules/shopitems/cl_shopgobbler.lua" )
AddCSLuaFile( "modules/shopitems/sh_shophelpers.lua" )
AddCSLuaFile( "modules/shopitems/sh_shoptags.lua" )
AddCSLuaFile( "modules/shopitems/sh_shopslots.lua" )
AddCSLuaFile( "modules/shop/sh_shopcategories.lua" )
AddCSLuaFile( "modules/shopitems/sh_itemverification.lua" )

AddCSLuaFile( "modules/guilt/sh_guilt.lua" )
AddCSLuaFile( "modules/guilt/sh_innocenthalo.lua" )
AddCSLuaFile( "modules/battery/sh_battery.lua" )
AddCSLuaFile( "modules/spawnset/vote/cl_spawnsetvote.lua" )
AddCSLuaFile( "modules/spawnset/core/cl_spawnsetloader.lua" )
AddCSLuaFile( "modules/spawnset/seen/cl_seenmiseries.lua" )
AddCSLuaFile( "modules/spawnset/core/sh_spawnsetlifecyclebase.lua" )
AddCSLuaFile( "modules/spawnset/core/sh_spawnsetregistry.lua" )
AddCSLuaFile( "modules/spawnset/core/sh_spawnsetcommands.lua" )
AddCSLuaFile( "modules/spawnset/vote/sh_spawnsetvote.lua" )
AddCSLuaFile( "modules/spawnset/nominate/sh_spawnsetnominate.lua" )
AddCSLuaFile( "modules/spawnset/nominate/cl_spawnsetnominate.lua" )
AddCSLuaFile( "modules/spawnset/runtime/sh_spawnpoolutil.lua" )
AddCSLuaFile( "modules/spawnset/runtime/sh_sethelpers.lua" )
AddCSLuaFile( "modules/spawnset/bosses/sh_bosshandler.lua" )
AddCSLuaFile( "modules/unsandboxing/sh_unsandboxing.lua" )
AddCSLuaFile( "modules/signalstrength/cl_signalstrength.lua" )
AddCSLuaFile( "modules/stickyslams/sh_stickyslams.lua" )
AddCSLuaFile( "modules/glee_christmas/cl_glee_christmas_snow.lua" )

-- SV
include( "lib/sv_gleehelpers.lua" )
include( "lib/sv_expiringpdata.lua" )

include( "shared.lua" )
include( "sv_player.lua" )
include( "sv_playercommunication.lua" )

include( "modules/banking/sv_bankfiles.lua" )
include( "modules/banking/sv_banking.lua" )
include( "modules/banking/sv_bankbackups.lua" )
include( "modules/banking/sv_envoy.lua" )

include( "modules/shop/sv_shophandler.lua" )
include( "modules/shop/sv_placetest.lua" )

include( "modules/clientsets/sv_clientsets.lua" )
include( "modules/lessons/sv_lessons.lua" )

include( "modules/sv_modelspeaking.lua" )
include( "modules/sv_fullload.lua" )
include( "modules/deadpositions/sv_deadpositions.lua" )

include( "modules/statuseffects/sv_statuseffects.lua" )
include( "modules/infection/sv_infection.lua" ) -- after the status effects
include( "modules/infection/sv_coughing.lua" )

include( "modules/sv_unstucker.lua" )
include( "modules/sv_wallkick.lua" )
include( "modules/sv_speedhandler.lua" )
include( "modules/maxhealth/sv_maxhealth.lua" )
include( "modules/bonemaniphandler/sv_bonemanip.lua" )
include( "modules/navmesh/sv_navmeshgroups.lua" )
include( "modules/navmesh/sv_navpatcher.lua" )
include( "modules/navmesh/sv_navmeshcategorizer.lua" )
include( "modules/navmesh/sv_garagefinder.lua" ) -- after the categorizer, it needs the flags enum
include( "modules/sv_doorbash.lua" )
include( "modules/sv_maphacks.lua" )
include( "modules/sv_mapvote.lua" )
include( "modules/sv_gasmanager.lua" )
include( "modules/sv_skullmanager.lua" )
include( "modules/pickupnotices/sv_pickupnotices.lua" )
include( "modules/killfeed/sv_killfeednames.lua" )
include( "modules/sv_hunterspawner.lua" )
include( "modules/stale/sv_battlememory.lua" )
include( "modules/stale/sv_stalehunters.lua" ) -- after the spawner, they share its debug convar
include( "modules/stale/sv_stillhunters.lua" )
include( "modules/stale/sv_wrongnavgroup.lua" )
include( "modules/sv_scoredropping.lua" )
include( "modules/sv_rejoinpersist.lua" )
include( "modules/sv_firstfallgrace.lua" )
include( "modules/sv_ambientregen.lua" )
include( "modules/spawnset/core/sv_spawnsetloader.lua" )
include( "modules/spawnset/core/sv_spawnset.lua" )
include( "modules/spawnset/fields/sv_spawnsetbaker.lua" )
include( "modules/spawnset/core/sv_spawnsetregistry.lua" )
include( "modules/spawnset/fields/sv_spawnsetroller.lua" )
include( "modules/spawnset/core/sv_spawnsetmapcheck.lua" )
include( "modules/blame/sv_blamehelpers.lua" )
include( "modules/blame/sv_blamedfalldamage.lua" )
include( "modules/blame/sv_blamedfire.lua" )
include( "modules/sv_seeding_rewarder.lua" )
include( "modules/music/sv_music.lua" )
include( "modules/music/sv_musicgobbler.lua" )
include( "modules/modelscale/sv_modelscale.lua" )
include( "modules/music/sv_tracktriggering.lua" )
include( "modules/spawnset/vote/sv_spawnsetvote.lua" )
include( "modules/spawnset/seen/sv_seenmiseries.lua" )
include( "modules/spawnset/nominate/sv_spawnsetnominate.lua" )
include( "modules/spawnset/bosses/sv_bosshandler.lua" )
include( "modules/spawnset/runtime/sv_breathingroom.lua" )
include( "modules/spawnset/runtime/sv_spawnweapons.lua" )
include( "modules/spawnset/runtime/sv_spawnsetcontent.lua" )
include( "modules/spawnset/roles/sv_rolegobbler.lua" )
include( "modules/spawnset/roles/sv_roles.lua" )
include( "modules/sv_falldamage_andgoomba.lua" )
include( "modules/firsttimeplayers/sv_firsttimeplayers.lua" )

include( "modules/guilt/sv_sanctionedpvpkills.lua" )
include( "modules/guilt/sv_guilt.lua" )
include( "modules/guilt/sh_innocenthalo.lua" ) -- after the status effects and IsFirstTimePlayer

include( "modules/escaping/sv_escapecounts.lua" )
include( "modules/escaping/sv_escapecountcmds.lua" )
include( "modules/escaping/sv_escaping.lua" )

include( "modules/battery/sv_battery.lua" )
include( "modules/thirdpersonflashlight/sv_flashlight.lua" )

include( "modules/proceduralspawner/sv_proceduralspawner.lua" )
include( "modules/proceduralspawner/sv_genericspawner.lua" )
include( "modules/proceduralspawner/sv_cratespawner.lua" )
include( "modules/proceduralspawner/sv_beartrapspawner.lua" )
include( "modules/proceduralspawner/sv_jeepspawner.lua" )
include( "modules/proceduralspawner/sv_glidevehiclespawning.lua" )
include( "modules/proceduralspawner/sv_raregenericspawns.lua" )
include( "modules/proceduralspawner/sv_rescueflarespawner.lua" )

include( "modules/weapondropper/sv_weapondropper.lua" )
include( "modules/crateloot/sv_crateloot.lua" )
include( "modules/stickyslams/sv_stickyslams.lua" )
include( "modules/signalstrength/sv_signalstrength.lua" )

include( "modules/glee_christmas/sv_glee_christmas.lua" )

util.AddNetworkString( "glee_resetplayershopcooldowns" )
util.AddNetworkString( "glee_sendshopcooldowntoplayer" )
util.AddNetworkString( "glee_invalidateshopcooldown" )
util.AddNetworkString( "glee_confirmpurchase" )
util.AddNetworkString( "glee_followedsomething" )
util.AddNetworkString( "glee_followednexthing" )
util.AddNetworkString( "glee_switchedspectatemodes" )
util.AddNetworkString( "glee_stoppedspectating" )
util.AddNetworkString( "glee_starteddriving" )
util.AddNetworkString( "glee_stoppeddriving" )
util.AddNetworkString( "glee_dropcurrentweapon" )
util.AddNetworkString( "glee_fakeinzoom" )
util.AddNetworkString( "glee_closetheshop" )
util.AddNetworkString( "glee_loadingtheshop" )
util.AddNetworkString( "glee_roundstate" )
util.AddNetworkString( "glee_sendtruesoullocations" )
util.AddNetworkString( "glee_requestallbankaccounts" )

resource.AddWorkshop( "2848253104" ) -- gamemode
resource.AddWorkshop( "2944078031" ) -- bot/model

local GM = GM or GAMEMODE

GM.SpawnTypes = {
    "info_player_deathmatch",
    "info_player_combine",
    "info_player_rebel",
    "info_player_counterterrorist",
    "info_player_terrorist",
    "info_player_axis",
    "info_player_allies",
    "gmod_player_start",
    "info_player_start",
    "info_player_teamspawn",
    "info_player_human",
    "info_player_undead",
    "info_player_zombie",
}

GM.roundStartAfterNavCheck      = 75
GM.roundStartNormal             = 30
GM.roundStartNormalAllEscaped   = 60
GM.roundStartEasy               = 100
GM.roundStartEasyAllEscaped     = 130

local CurTime = CurTime

-- gamemode starts up, starts 5 second countdown to navmesh check.
-- runs in Initialize,
-- also ran after hard map cleanup, ( gmod_admin_cleanup ) for debugging
function GM:TermHuntSetup()
    self.waitingOnNavoptimizerGen       = nil
    self.HuntersGleeDoneTheGreedyPatch  = self.HuntersGleeDoneTheGreedyPatch or nil -- do greedy patch once per session and play nice with autorefresh
    self.playerIsWaitingForPatch        = nil
    self.ValidNavarea                   = self.ValidNavarea or NULL

    self.termHunt_roundStartTime        = math.huge
    self.termHunt_roundStartOffset      = math.huge
    self.termHunt_roundBegunTime        = math.huge
    self.termHunt_navmeshCheckTime      = math.huge
    self.termHunt_NextThink             = CurTime()

    self.doNotUseMapSpawns              = nil -- used in sv_players
    self.hasNavmesh                     = nil
    self.blockPvp                       = nil
    self.autoRespawn                    = nil
    self.canScore                       = nil
    self.doProxChat                     = nil -- used in playercomms
    self.glee_Hunters                   = {}
    self.glee_OtherScaryThings          = {} -- not hunters, but raise bpm like one, eg grigori
    self.deadPlayers                    = {}
    self.roundHeartbeats                = {}
    self.roundExtraData                 = {} -- helper tbl that is reset on round end

    self.lastSpawnWave                  = 0
    self.roundDiffBump                  = 0
    self.roundEarliestEnd               = 0
    self.nextStateTransmit              = 0
    self.finishedRoundCount             = 0
    self.currWaveDifficulty             = 0

    -- what navareas players stick to this session, terminator tracks it, see terminator_playerpopularareas.lua
    terminator_Extras.PopularAreas.WantForSession()
    terminator_Extras.PopularAreas.Clear()

    self.CurrSpawnSetName = ""
    self.CurrSpawnSet = nil

    -- this is increased when the round is won, all hunters are killed, or are being forced to spawn in front of players
    -- basically it makes the spawner get more aggressive the longer you stay on cheesable maps
    self.sessionDiffBump = 0
    SetGlobal2Float( "bumpedSessionDifficulty", self.sessionDiffBump )

    -- just in case!
    hook.Remove( "Think", "glee_DoGreedyPatchThinkHook" )
    SetGlobalBool( "glee_DisplayWinners", false )
    game.SetTimeScale( 1 )

    for _, ply in ipairs( player.GetAll() ) do
        ply:ResetScore()

    end

    permaPrint( "GLEE: init" )
    self:SetRoundState( self.ROUND_SETUP )
    self.termHunt_navmeshCheckTime = CurTime() + 5

    hook.Run( "huntersglee_round_beginsetup" )

end


function GM:RoundStateRepeat() -- make sure this doesnt get too out of sync
    if self.nextStateTransmit > CurTime() then return end
    local currState = self:RoundState() or GM.ROUND_INVALID
    self:SetRoundState( currState )
    self.nextStateTransmit = CurTime() + 0.25

end

function GM:SetRoundState( state )
    SetGlobalInt( "glee_roundstate", state )

    net.Start( "glee_roundstate", false )
        net.WriteInt( state, 8 )
    net.Send( player.GetAll() )

end

function GM:RoundState()
    return GetGlobalInt( "glee_roundstate", 0 )

end

-- gamemode brains

function GM:Think()
    local cur = CurTime()
    self:managePlayerSpectating()
    self:manageServersideCountOfBeats()

    local nextThink = self.termHunt_NextThink or 0
    if nextThink > cur then return end
    self.termHunt_NextThink = cur + 0.1

    local currState = self:RoundState()

    local players = player.GetAll()
    if self:handleEmptyServer( players ) == true then return end

    if self:handleGenerating( currState ) == true then return end

    -- see sv_player
    -- see navmesh/sv_navpatcher
    -- see sv_playerdrowning
    -- see player_termrunner
    -- see sv_zproceduralspawner
    -- see battery/sv_battery
    hook.Run( "glee_sv_validgmthink", players, currState, cur )

    local displayTime = nil
    local displayName = nil
    if currState == self.ROUND_INVALID then

        if not self.invalidStart then
            self.invalidStart = SysTime()

        end

        local dedi = game.IsDedicated()

        if not dedi and NAVOPTIMIZER_tbl and superIncrementalGeneration then
            local cheats = GetConVar( "sv_cheats" ):GetBool()
            if cheats then
                -- this runs every think, a notice sent each time would never stop flashing
                -- it stays up until generation's next step replaces it, see GenerateANavmeshPls
                self.glee_NavgenNotified = self.glee_NavgenNotified or {}
                local unnotified = {}
                for _, ply in ipairs( players ) do
                    if self.glee_NavgenNotified[ply] then continue end
                    self.glee_NavgenNotified[ply] = true
                    unnotified[#unnotified + 1] = ply

                end
                if #unnotified > 0 then
                    huntersGlee_Notify( unnotified, {
                        text = "Incrementally generating navmesh via Navmesh Optimizer...",
                        time = math.huge,
                        replaceKey = "navgen",
                    } )

                end

            else
                huntersGlee_Announce( player.GetAll(), 100, 1, "NO NAVMESH.\nNavmesh Optimizer detected, run console command 'SV_CHEATS 1' for automatic navmesh generation." )

            end

            if cheats and not self.waitingOnNavoptimizerGen then
                self:GenerateANavmeshPls()

            end
        elseif not dedi then
            huntersGlee_Announce( player.GetAll(), 1000, 1, "NO NAVMESH!\nInstall or generate yourself a navmesh!" )

        end

        displayName = "You have spent this long without a navmesh... "
        displayTime = self:getRemaining( SysTime(), self.invalidStart )

    end
    if currState == self.ROUND_SETUP then -- wait like 5 seconds before the game session starts, so navmesh is loaded
        if self.termHunt_navmeshCheckTime < cur then
            self:setupFinish()

        else
            displayName = "--- "
            displayTime = 0
            self.blockPvp       = true
            self.doProxChat     = false
            self.autoRespawn    = true
            self.canScore       = false

        end
    elseif currState == self.ROUND_INACTIVE then -- round is waiting to begin, discounts on shopitems
        -- new players get the tutorial as they load, not after sitting through the countdown
        self:TutorializeNewPlayers( players )

        local doPatchingText = nil

        -- the navpatcher doesn't run in singleplayer, so a round never starts
        -- stay in this state for good, so people can still test things
        local singleplayer = game.SinglePlayer()
        if singleplayer then
            self:NotifySingleplayer( players )
            self.singleplayerWaitStart = self.singleplayerWaitStart or cur

        end

        -- make the countdown wait if everyone has spawn protection
        -- a proper wait, resets the entire countdown
        -- doesn't replay the ten seconds hook if it already ran, that's fine
        local readyToStart = false
        for _, ply in ipairs( players ) do
            if ply:HasStatusEffect( "spawn_protection" ) then continue end
            readyToStart = true

        end
        if singleplayer or not readyToStart then
            self.termHunt_roundStartTime = cur + self.termHunt_roundStartOffset

        end

        -- letting go of a hold moves the start time, so untilStart comes after
        local held, heldName, heldTime = self:RoundStartHeld( cur )
        local untilStart = self.termHunt_roundStartTime - cur

        if untilStart < 0 and not held then
            if self.HuntersGleeDoneTheGreedyPatch then
                self:roundStart() --

            else
                -- let the patcher be a bit more laggy
                self.playerIsWaitingForPatch = true
                doPatchingText = true

            end
        else
            self.blockPvp       = true
            self.doProxChat     = false
            self.autoRespawn    = true
            self.canScore       = false

            hook.Run( "glee_sv_validgmthink_inactive", players, currState, cur )
            hook.Run( "glee_sv_validgmthink_not_over", players, currState, cur )

            if untilStart <= 10 and not singleplayer and not held and not self.roundExtraData.calledTenSecondsHook then
                self.roundExtraData.calledTenSecondsHook = true
                hook.Run( "huntersglee_round_tenseconds_before_active" )

            end
        end
        if singleplayer then
            displayName = "Restart with 2+ player slots. You have been waiting in SINGLEPLAYER for... "
            displayTime = self:getRemaining( self.singleplayerWaitStart, cur )

        elseif held and untilStart < 0 then
            displayName = heldName or "Round held... "
            displayTime = heldTime or 0

        elseif doPatchingText then
            displayName = "Please wait, navmesh is being patched... "
            displayTime = self:getRemaining( self.termHunt_roundStartTime, cur )

        else
            displayName = "Preparing "
            displayTime = self:getRemaining( self.termHunt_roundStartTime, cur )

        end
    elseif currState == self.ROUND_LIMBO then -- look at what happened during the round
        if self.limboEnd < cur then
            hook.Run( "huntersglee_round_leave_limbo" )
            self:beginSetup()

        else
            self.blockPvp       = true
            self.doProxChat     = false
            self.autoRespawn    = false
            self.canScore       = false

        end
        displayName = "--- "
        displayTime = 0

    elseif currState == self.ROUND_ACTIVE then -- THE HUNT
        local aliveCount = self:countHuntablePlayers()

        self:TutorializeNewPlayers( players )
        local tutorialHolding = self:TutorialIsHoldingTheRound( players )

        if tutorialHolding then
            self.roundEarliestEnd = cur + 2.5

        end

        local specificallyWaiting = ( self.roundEarliestEnd or 0 ) > cur

        nobodyAlive = aliveCount == 0

        -- sheltered players aren't huntable, so a lobby full of them reads as nobody alive.
        -- the tutorial has to block the win outright or the round ends under them
        local win = nobodyAlive and not tutorialHolding
        win = win or GAMEMODE.roundExtraData.forcedRoundEnd
        win = win and not specificallyWaiting

        if win then
            self:roundEnd()

        elseif not tutorialHolding then -- dont spawn hunters if everyones still in the tutorial!
            self.blockPvp       = false
            self.doProxChat     = true
            self.autoRespawn    = false
            self.canScore       = true

            hook.Run( "glee_sv_validgmthink_active", players, currState, cur )
            hook.Run( "glee_sv_validgmthink_not_over", players, currState, cur )

        end
        displayName = "Hunting... "
        displayTime = self:getRemaining( self.termHunt_roundBegunTime, cur )

    elseif currState == self.ROUND_TESTSTATE then
        displayName = "gmod_admin_cleanup to escape teststate. "
        displayTime = 0

    end

    local newState = self:RoundState()
    if newState ~= currState then
        hook.Run( "glee_roundstatechanged", currState, newState )

    end

    self:calculateBPM( cur, players )
    self:RoundStateRepeat()

    if displayTime then
        SetGlobalInt( "TERMHUNT_PLAYERTIMEVALUE", displayTime )

    end
    -- this often desyncs, not really a big problem tho
    if displayName then
        SetGlobalString( "TERMHUNT_PLAYERVALUENAME", displayName )

    end
end

function GM:alivePlayersOrAll( plys )
    local plyFinal = {}
    if self:countAlive( plys ) > 0 then
        for _, ply in pairs( plys ) do
            if ply:Health() > 0 then
                table.insert( plyFinal, ply )

            end
        end
    else
        plyFinal = plys

    end
    return plyFinalroundScore

end

function GM:plysRoundHeartbeats( ply )
    return self.roundHeartbeats[ply:GetCreationID()] or 0

end

function GM:calculateTotalHeartbeats()
    local plyFinal = player.GetAll()
    local totalHeartbeats = 0
    for _, ply in ipairs( plyFinal ) do
        totalHeartbeats = totalHeartbeats + self:plysRoundHeartbeats( ply )

    end
    return totalHeartbeats

end

function GM:calculateWinner()
    local players = player.GetAll()

    local playersWithSkullCounts = {}

    for _, ply in ipairs( players ) do
        local skulls = ply:GetSkulls()
        local plysAtCount = playersWithSkullCounts[skulls] or {}

        table.insert( plysAtCount, ply )

        playersWithSkullCounts[skulls] = plysAtCount

    end

    local biggestCount = table.maxn( playersWithSkullCounts )
    local bestPlayers = playersWithSkullCounts[biggestCount]
    local bestPlayer
    local tieBroken = false
    -- break ties with score count
    if #bestPlayers > 1 then
        local bestScore = -math.huge
        tieBroken = true
        for _, ply in ipairs( bestPlayers ) do
            local currPlysScore = ply:GetScore()
            if currPlysScore > bestScore then
                bestPlayer = ply
                bestScore = currPlysScore

            end
        end
    else
        bestPlayer = bestPlayers[1]

    end

    local winner = bestPlayer
    return winner, tieBroken

end

-- get navarea nearby a spawnpoint
function GM:navmeshCheck()
    local out = NULL
    for _, spawnClass in ipairs( self.SpawnTypes ) do
        spawns = ents.FindByClass( spawnClass )
        for _, spawnEnt in ipairs( spawns ) do
            local result = self:getNearestPosOnNav( spawnEnt:GetPos() )
            if result.area and result.area:IsValid() then
                out = result.area
                break

            end
        end
        if out ~= NULL then
            break

        end
    end

    if out == NULL then
        local result = self:getNearestPosOnNav( vector_origin, 20000 )
        if result.area and result.area:IsValid() then
            out = result.area

        end
    end

    return out

end

function GM:initDependenciesCheck()
    self.ValidNavarea = self:navmeshCheck()

    SetGlobalBool( "glee_DisplayWinners", false )
    self.hasNavmesh = self.ValidNavarea:IsValid() and navmesh.IsLoaded()
    return self.hasNavmesh

end

GM.HuntersGleeNeedsRepatching = true

-- do the navmesh patching
-- involves adding areas under doors, windows, and then finding sections of navmesh that are separate from the biggest section, then linking them back up to it.
function GM:SetupTheLargestGroupsNStuff()

    -- navmesh groups need to be at least 40% the size of the largest one to be considered "playable"
    self.biggestGroupsRatio = 0.4
    self.GreedyPatchCouroutine = nil

    if self.HuntersGleeNeedsRepatching then
        self.HuntersGleeDoneTheGreedyPatch = nil
        self.HuntersGleeNeedsRepatching = nil

    end

    hook.Add( "Think", "glee_DoGreedyPatchThinkHook", function()
        local patchResult = nil
        if not self.HuntersGleeDoneTheGreedyPatch and not game.SinglePlayer() then

            if not self.GreedyPatchCouroutine then
                self:SpeakAsHuntersGlee( "Beginning greedy navpatcher process..." )

            end

            self.GreedyPatchCouroutine = self.GreedyPatchCouroutine or coroutine.create( self.DoGreedyPatch )

            local maxTime = 0.01
            -- dedi server can eat the perf
            if game.IsDedicated() then
                maxTime = 0.04

            elseif self.playerIsWaitingForPatch then
                maxTime = 0.02

            end

            local oldTime = SysTime()
            while math.abs( oldTime - SysTime() ) < maxTime and self.GreedyPatchCouroutine and coroutine.status( self.GreedyPatchCouroutine ) ~= "dead" do
                patchResult, curError = coroutine.resume( self.GreedyPatchCouroutine, self )

                if curError and curError ~= "done" then
                    local stack = debug.traceback( self.GreedyPatchCouroutine )
                    ErrorNoHalt( "GREEDY PATCH ERROR: " .. tostring( self ) .. "\n" .. curError .. "\n" .. stack .. "\n" )
                    GAMEMODE:SpeakAsHuntersGlee( "!!!!!!!GREEDY PATCHER ERROR!!!!!!!! " .. curError )
                    break

                end
            end
        end

        -- if patch result does not equal nil, then wait
        if ( self.GreedyPatchCouroutine and patchResult ~= nil ) then return end

        local _, navAreas

        self.navmeshGroupsBuiltAt = SysTime()
        self.navmeshGroups, _, navAreas = self:GetConnectedNavAreaGroups( navmesh.GetAllNavAreas() )
        self.biggestNavmeshGroups = self:FilterNavareaGroupsForGreaterThanPercent( self.navmeshGroups, self.biggestGroupsRatio )
        self:BuildNavAreaReverseMap( self.biggestNavmeshGroups )

        -- fix maps with separate spawn rooms w/ teleporters
        self:TeleportRoomCheck()

        hook.Run( "glee_navpatcher_finish", navAreas )

        hook.Remove( "Think", "glee_DoGreedyPatchThinkHook" )

    end )
end

-- when the last player leaves, runs huntersglee_emptyserver once, then cleans up the map, which puts the gamemode back into setup and removes all the hunters
-- returns true while empty, so the gamemode doesn't think
function GM:handleEmptyServer( players )
    if #players > 0 then
        self.serverHadPlayers = true
        return nil

    end

    if self.waitingOnNavoptimizerGen then return nil end

    if game.IsDedicated() and navmesh.GetNavAreaCount() <= 0 and NAVOPTIMIZER_tbl and GetConVar( "sv_cheats" ):GetBool() then
        permaPrint( "GLEE: Automatically generating navmesh & optimizing with Navmesh Optimizer" )
        self:GenerateANavmeshPls()
        return nil

    end

    if self.serverHadPlayers then
        self.serverHadPlayers = nil
        permaPrint( "GLEE: Server just became empty, hard cleaning up map" )
        hook.Run( "huntersglee_emptyserver" )
        RunConsoleCommand( "gmod_admin_cleanup" )

    end

    return true

end

-- nukes all the hunters if navmesh is generating
local navmesh_IsGenerating = navmesh.IsGenerating
local navmeshMightBeGeneratingUntil = nil

function GM:handleGenerating( currState )

    local generating = self.waitingOnNavoptimizerGen or navmesh_IsGenerating()

    -- give the generator a bit of leeway
    if not generating and navmeshMightBeGeneratingUntil and navmeshMightBeGeneratingUntil > CurTime() then
        return true

    elseif generating and ( currState == self.ROUND_ACTIVE or currState == self.ROUND_LIMBO ) then
        permaPrint( "Navmesh generation detected, rebuilding." )
        self:roundEnd()
        self:beginSetup()
        self.biggestNavmeshGroups = nil
        return true

    elseif generating then
        navmeshMightBeGeneratingUntil = CurTime() + 10
        return true

    end

    -- got past, probably done
    if navmeshMightBeGeneratingUntil then
        navmeshMightBeGeneratingUntil = nil
        self.HuntersGleeNeedsRepatching = true
        RunConsoleCommand( "gmod_admin_cleanup" )

    end
    return nil

end

function GM:GenerateANavmeshPls()
    self.waitingOnNavoptimizerGen = true
    timer.Simple( 1, function()
        superIncrementalGeneration( nil, true, true )

    end )

    -- when generation is done
    hook.Add( "navoptimizer_done_gencheapexpanded", "glee_detectrealnavgenfinish", function()
        huntersGlee_Notify( player.GetAll(), {
            text = "Navmesh generation complete!",
            description = "Removing any stray skybox areas...",
            kind = "good",
            time = 5,
            replaceKey = "navgen",
        } )
        timer.Simple( 1, function()
            -- the skybox is NOT A PLAYABLE AREA!
            RunConsoleCommand( "navmesh_delete_skyboxareas" )

        end )
        hook.Remove( "navoptimizer_done_gencheapexpanded", "glee_detectrealnavgenfinish" )

    end )

    hook.Add( "navoptimizer_done_removingskyboxareas", "glee_detectskyboxcleanupfinish", function()
        huntersGlee_Notify( player.GetAll(), {
            text = "Skybox areas handled, now optimizing...",
            time = 5,
            replaceKey = "navgen",
        } )
        timer.Simple( 1, function()
            RunConsoleCommand( "navmesh_globalmerge_auto" )

        end )
        hook.Remove( "navoptimizer_done_removingskyboxareas", "glee_detectskyboxcleanupfinish" )

    end )

    -- when optimizing is done
    hook.Add( "navoptimizer_done_globalmerge", "glee_detectrealnavgenfinish", function()
        hook.Remove( "navoptimizer_done_globalmerge", "glee_detectrealnavgenfinish" )
        if game.IsDedicated() then
            navmesh.Save()
            permaPrint( "GLEE: Saved navmesh." )

        end
    end )
end

--[[---------------------------------------------------------
    GM:NotifySingleplayer
    Tells each player once how to get out of singleplayer.
    The round info hud says it too, this is the how-to, so it can go away.
    @param players: A table of players.
    @return: None
--]]---------------------------------------------------------
function GM:NotifySingleplayer( players )
    self.glee_SingleplayerNotified = self.glee_SingleplayerNotified or {}
    local unnotified = {}
    for _, ply in ipairs( players ) do
        if self.glee_SingleplayerNotified[ply] then continue end
        self.glee_SingleplayerNotified[ply] = true
        unnotified[#unnotified + 1] = ply

    end
    if #unnotified <= 0 then return end

    huntersGlee_Notify( unnotified, {
        text = "Rounds don't start in singleplayer.",
        description = "Go to the main menu, Start New Game, click the green \"Single Player\" button and pick 2 or more players.\nYou don't need a second person!",
        time = 60,
    } )

end

-- the ten seconds hook's start sting has to fit in this, so it plays again after a hold
local countdownAfterHold = 10

--[[---------------------------------------------------------
    GM:RoundStartHeld
    Whether something is holding the round at the end of the countdown, eg the mapvote.
    Asks glee_sv_canroundstart, return false from it to hold, plus the hud's text and number.
    Return nothing to let it start, a true would silence everyone else's hold.
    The countdown still runs out first, then glee_sv_roundstartheld runs once.
    Letting go gives a fresh countdown, so the round never starts with no warning.
    @param cur: CurTime().
    @return: true while held, then the hud's text and number, either can be nil.
--]]---------------------------------------------------------
function GM:RoundStartHeld( cur )
    local untilStart = self.termHunt_roundStartTime - cur
    local wasHeld = self.roundExtraData.roundStartHeld

    -- nothing to hold this far out
    if untilStart > countdownAfterHold and not wasHeld then return false end

    local canStart, heldName, heldTime = hook.Run( "glee_sv_canroundstart" )
    local held = canStart == false

    if held and untilStart < 0 and not wasHeld then
        self.roundExtraData.roundStartHeld = true
        hook.Run( "glee_sv_roundstartheld" )

    elseif not held and wasHeld then
        self.roundExtraData.roundStartHeld = nil
        self.roundExtraData.calledTenSecondsHook = nil
        self.termHunt_roundStartTime = cur + countdownAfterHold

    end

    return held, heldName, heldTime

end

function GM:RemoveHunters()
    if self.glee_Hunters then
        for _, hunter in ipairs( self.glee_Hunters ) do
            SafeRemoveEntity( hunter )
        end
        self.glee_Hunters = {}

    end
end

function GM:DelayRoundEndingUntil( time )
    self.roundEarliestEnd = math.max( self.roundEarliestEnd, time )

end

function GM:ForceRoundEnd()
    GAMEMODE.roundExtraData.forcedRoundEnd = true

end

-- reset on initial setup, after we wait for navmesh to load
-- and is the final thing to go when the gamemode stops displaying winners
function GM:ResetExtraData()
    self.roundExtraData = nil
    self.roundExtraData = {}

end

function GM:GetCurrWaveDifficulty()
    return self.currWaveDifficulty

end

-- from where people can buy stuff with discounts, to the hunt
function GM:roundStart()
    hook.Run( "huntersglee_round_pre_into_active" )

    self.termHunt_roundStartTime = math.huge
    self.termHunt_roundBegunTime = CurTime()
    self:SetRoundState( self.ROUND_ACTIVE )
    self.roundHeartbeats = {}
    self.roundDiffBump = 0
    self.lastSpawnWave = CurTime() -- might cause bugs

    SetGlobalEntity( "glee_Winner", NULL )
    SetGlobalInt( "glee_WinnerSkulls", 0 )

    SetGlobalInt( "glee_EscapedCount", 0 )
    SetGlobalInt( "glee_RemainedCount", 0 )

    for _, ply in ipairs( player.GetAll() ) do
        ply:SetDeaths( 0 )
        hook.Run( "huntersglee_player_into_active", ply )

    end

    hook.Run( "huntersglee_round_into_active" )

    SetGlobalInt( "huntersglee_round_begin_active", math.Round( CurTime() ) )

end

-- from hunting into displaying score
function GM:roundEnd()
    local plyCount = #player.GetAll()
    local timeAdd = math.Clamp( plyCount * 0.7, 1, 15 ) -- give time for discussion
    self.limboEnd = CurTime() + 18 + timeAdd
    self.finishedRoundCount = self.finishedRoundCount + 1

    GAMEMODE.roundExtraData.roundDuration = CurTime() - self.termHunt_roundBegunTime

    GAMEMODE.roundExtraData.everyoneEscaped = self:IsBoonable()
    GAMEMODE.roundExtraData.someoneEscaped = false
    for _, ply in player.Iterator() do
        if ply:HasEscaped() then
            GAMEMODE.roundExtraData.someoneEscaped = true
            break

        end
    end

    SetGlobalBool( "glee_EveryoneEscapedLastRound", GAMEMODE.roundExtraData.everyoneEscaped )

    if GAMEMODE.roundExtraData.everyoneEscaped then
        hook.Run( "huntersglee_everyone_escaped" )

    elseif GAMEMODE.roundExtraData.someoneEscaped then
        hook.Run( "huntersglee_someone_escaped" )

    elseif not GAMEMODE.roundExtraData.someoneEscaped then
        hook.Run( "huntersglee_no_one_escaped" )

    end


    self.deadPlayers = {}
    self:QueueDeadPlayersSync() -- so tissue reclaimers stop pointing at last round's deaths
    self:SetRoundState( self.ROUND_LIMBO )
    timer.Simple( 0, function()
        if plyCount <= 0 then return end

        local winner = self:calculateWinner()
        local totalHeartbeats = self:calculateTotalHeartbeats()

        SetGlobalBool( "glee_DisplayWinners", true )
        SetGlobalInt( "glee_TotalHeartbeats", totalHeartbeats )

        local escapedCount = 0
        local remainedCount = 0
        for _, ply in player.Iterator() do
            if ply:HasEscaped() then
                escapedCount = escapedCount + 1
            elseif not ply:HasStatusEffect( "spawn_protection" ) then -- new or still loading in, they didn't stay behind
                remainedCount = remainedCount + 1
            end
        end
        SetGlobalInt( "glee_EscapedCount", escapedCount )
        SetGlobalInt( "glee_RemainedCount", remainedCount )

        hook.Run( "huntersglee_round_into_limbo_after" )

        if winner:GetSkulls() <= 0 then
            SetGlobalEntity( "glee_Winner", NULL )
            SetGlobalInt( "glee_WinnerSkulls", 0 )
            return

        end

        SetGlobalEntity( "glee_Winner", winner )
        SetGlobalInt( "glee_WinnerSkulls", winner:GetSkulls() )

    end )

    hook.Run( "huntersglee_round_into_limbo" )

end

-- from the part where finest prey & total score is displayed, into setup where people can buy stuff with discounts
-- also happens once on first startup/after gmod_admin_cleanup refresh
function GM:beginSetup()
    hook.Run( "huntersglee_round_postroundend" )
    hook.Run( "huntersglee_round_pre_into_inactive" )

    for _, ply in player.Iterator() do
        if not ply:HasEscaped() then continue end

        local escapeCount = ply:GetEscapeCount()
        ply:SetNWInt( "glee_escape_count", escapeCount + 1 )

        self:GiveEscapeRewardTo( ply )

    end

    self:UpdateEscapeCounts()

    self:RemoveHunters()
    self.glee_OtherScaryThings = {}

    for _, ply in player.Iterator() do
        hook.Run( "huntersglee_player_pre_reset", ply )

        ply.glee_newRoundSpawn = true -- wipe all shop attributes
        ply.shopItemCooldowns = {} -- reset wep cooldowns
        ply.isTerminatorHunterKiller = nil -- dont have this persist thru rounds
        ply:ResetSkulls()
        hook.Run( "huntersglee_player_reset", ply )

    end

    self.blockCleanupSetup = true -- no infinite loops please!
    game.CleanUpMap( false, { "env_fire", "entityflame", "_firesmoke" } )
    self.blockCleanupSetup = nil

    -- glee's spectators are always dead, alive and observing means an addon left them stuck, eg the evil crawler's victims
    -- killing them hands them to PlayerDeathThink, which respawns them fresh for setup
    for _, ply in player.Iterator() do
        if ply:Alive() and ply:GetObserverMode() ~= OBS_MODE_NONE then
            ply:KillSilent()

        end
    end

    SetGlobalBool( "glee_DisplayWinners", false )
    SetGlobalBool( "glee_EveryoneEscapedLastRound", false )

    local isEasy = self:IsSpawnsetEasy()
    local time
    if self.roundExtraData.everyoneEscaped then
        if isEasy then
            time = self.roundStartEasyAllEscaped

        else
            time = self.roundStartNormalAllEscaped

        end
    else
        if isEasy then
            time = self.roundStartEasy

        else
            time = self.roundStartNormal

        end
    end
    local var = GetConVar( "sv_cheats" )
    if var:GetBool() == true then
        time = time / 8

    end
    time = math.max( time, 10 )

    self.termHunt_roundStartTime = CurTime() + time
    self.termHunt_roundStartOffset = time

    self:SetRoundState( self.ROUND_INACTIVE )
    timer.Simple( 2, function()
        self:TeleportRoomCheck()

    end )

    self:ResetExtraData() -- reset GAMEMODE.roundExtraData

    hook.Run( "huntersglee_round_into_inactive" )

end

-- navmesh is not loaded at initialize so we wait
-- from the 5 second countdown to the first buying period
function GM:setupFinish()
    self:ResetExtraData()

    self.termHunt_navmeshCheckTime = math.huge
    local HasNav = self:initDependenciesCheck()
    if HasNav ~= true then
        self:SetRoundState( self.ROUND_INVALID )

    else
        self:SetupTheLargestGroupsNStuff()
        self:ApplyMapHacks()
        self:SetRoundState( self.ROUND_INACTIVE )

        local var = GetConVar( "sv_cheats" )
        local time = self.roundStartAfterNavCheck
        if var:GetBool() == true then
            time = time / 10

        end
        time = math.max( time, 10 )

        self.termHunt_roundStartTime = CurTime() + time
        self.termHunt_roundStartOffset = time

    end

    -- gobble and parse all potential misery roles
    self:RolesInitialThink()

    -- gobble and parse all miseries
    self:SpawnSetInitialThink()

    hook.Run( "huntersglee_round_into_inactive" )
    hook.Run( "huntersglee_round_firstsetup" )

    for _, ply in player.Iterator() do -- autorefresh
        hook.Run( "huntersglee_player_reset", ply )

    end
end

-- in case people left these on accidentally
function GM:concmdSetup()
    RunConsoleCommand( "ai_disabled", "0" )
    RunConsoleCommand( "ai_ignoreplayers", "0" )

end

function GM:IsLagging()
    local idealTickrate = 1 / FrameTime()
    local currTickrate = 1 / engine.AbsoluteFrameTime()
    local threshold = math.max( 2.5, idealTickrate * 0.65 )
    local lagging = currTickrate <= threshold

    return lagging, currTickrate, threshold

end

-- test command for setting to GAMEMODE.ROUND_TESTSTATE
concommand.Add( "glee_test_roundstatetest", function()
    GAMEMODE:SetRoundState( GAMEMODE.ROUND_TESTSTATE )
    permaPrint( "GLEE: set to test state, gmod_admin_cleanup to restore" )

end, nil, "Disables hunter spawner, everything.", FCVAR_CHEAT )
