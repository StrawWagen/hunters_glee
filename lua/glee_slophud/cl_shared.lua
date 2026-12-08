
-- What every piece of the Slop HUD bargain relies on, sh_slophud.lua loads this first
-- the helpers are for anything, then at the bottom is slop, the table each piece is handed
--
-- Slop HUD, https://steamcommunity.com/sharedfiles/filedetails/?id=3701867447
-- by https://steamcommunity.com/profiles/76561198836492014

terminator_Extras.glee_SlopShared = terminator_Extras.glee_SlopShared or {}
local shared = terminator_Extras.glee_SlopShared


-- Files
-- patterns are relative to slop's own folders, drop more files in and they turn up

local slopFolder = "hunters_glee/slop/"

local function findFiles( root, pattern )
    local folder = slopFolder .. string.GetPathFromFilename( pattern )
    local paths = {}
    for _, name in ipairs( file.Find( root .. slopFolder .. pattern, "GAME" ) ) do
        paths[#paths + 1] = folder .. name

    end

    return paths

end

function shared.FindPictures( pattern )
    return findFiles( "materials/", pattern )

end

function shared.FindSounds( pattern )
    return findFiles( "sound/", pattern )

end

-- the pictures as materials, flags are Material's own, eg "smooth"
function shared.LoadPictures( pattern, flags )
    local mats = {}
    for _, path in ipairs( shared.FindPictures( pattern ) ) do
        mats[#mats + 1] = Material( path, flags )

    end

    return mats

end

-- mp3s and wavs both, the pattern leaves off the extension, eg "tv/doggo/*"
-- an mp3 needs a constant bitrate if anything times itself by it, SoundDuration can't read a variable one
function shared.FindAnySounds( pattern )
    local paths = shared.FindSounds( pattern .. ".mp3" )
    table.Add( paths, shared.FindSounds( pattern .. ".wav" ) )

    return paths

end

-- the folders in a folder, names only
function shared.FindFolders( folder )
    local _, folders = file.Find( "materials/" .. slopFolder .. folder .. "/*", "GAME" )
    return folders

end

-- a folder's name as a name on screen, underscores are spaces, "mossball_cam" is "Mossball Cam"
-- every path in a workshop addon is lowercased, so the capitals come back here
function shared.NameFromFolder( folderName )
    local spaced = string.Replace( folderName, "_", " " )
    return ( spaced:gsub( "(%a)(%w*)", function( first, rest ) return string.upper( first ) .. rest end ) )

end


-- Videos
-- a video is a folder of frames, and its sounds are in the matching folder under sound/
--   materials/hunters_glee/slop/tv/video_doggo/frame_000.png
--   sound/hunters_glee/slop/tv/video_doggo/bark.mp3
-- the number in a frame's name is the tick it appears on, there are videoFps ticks a second
-- a tick with no frame keeps showing the one before it, so a slow video only has the frames it needs
--   frame_000.png, frame_005.png, frame_010.png is 2 pictures a second
--   frame_000.png, frame_001.png, frame_002.png is 10 a second
-- a video lasts until its last frame's tick, and then loops

shared.videoFps = 10
shared.videoPrefix = "video_"

local stutterFrames = 2 -- before it starts it twitches between this many of its first frames
local stutterSeconds = { 0.05, 0.4 } -- how long it holds each twitch

-- folder is under slop's, eg "tv/video_doggo". fps is for the ones that aren't broadcasts, like the cams
-- returns
--   frames: every picture, in order
--   byTick: the picture for each tick, byTick[1] is the first tick
--   seconds: how long it lasts
function shared.LoadVideo( folder, fps )
    fps = fps or shared.videoFps

    local numbered = {}
    for _, path in ipairs( shared.FindPictures( folder .. "/*.png" ) ) do
        local tick = tonumber( string.match( path, "(%d+)%.png$" ) )
        if tick then
            numbered[#numbered + 1] = { tick = tick, mat = Material( path, "smooth" ) }

        else
            ErrorNoHalt( "Slop HUD: " .. path .. " needs its tick in its name, like frame_005.png\n" )

        end
    end

    table.sort( numbered, function( a, b ) return a.tick < b.tick end )

    local frames = {}
    local byTick = {}
    local lastTick = #numbered > 0 and numbered[#numbered].tick or -1
    local current = 1
    for tick = 0, lastTick do
        while numbered[current + 1] and numbered[current + 1].tick <= tick do current = current + 1 end

        byTick[tick + 1] = numbered[current].mat

    end

    for i, frame in ipairs( numbered ) do frames[i] = frame.mat end

    return {
        frames = frames,
        byTick = byTick,
        sounds = shared.FindAnySounds( folder .. "/*" ),
        fps = fps,
        seconds = ( lastTick + 1 ) / fps,
    }
end

-- one showing of a video, it stutters on its first frames until startsAt, then plays from the top, looping
function shared.StartVideo( video, startsAt )
    return { video = video, startsAt = startsAt, stutterFrame = 1, nextStutter = 0 }

end

-- the frame to draw right now
function shared.VideoFrame( showing )
    local video = showing.video
    local now = CurTime()

    if now >= showing.startsAt then
        return video.byTick[math.floor( ( now - showing.startsAt ) * video.fps ) % #video.byTick + 1]

    end

    -- the stutter flickers, so without flashing lights it holds still
    if not terminator_Extras.glee_FlashingLightsOn() then return video.frames[1] end

    if now >= showing.nextStutter then
        showing.stutterFrame = math.random( math.min( stutterFrames, #video.frames ) )
        showing.nextStutter = now + math.Rand( stutterSeconds[1], stutterSeconds[2] )

    end

    return video.frames[showing.stutterFrame]

end


-- Pictures and fonts more than one piece uses

shared.memePaths = shared.FindPictures( "memes/*.png" )
shared.workshopPaths = shared.FindPictures( "workshop/*.png" )
shared.staticMats = shared.LoadPictures( "tv/static/*.png" )

-- the skull, it only comes with dying and guilt
local skullPath = slopFolder .. "flash/flash_4.png"
shared.skullMat = Material( skullPath, "smooth" )

-- everything else in flash/
shared.flashPaths = shared.FindPictures( "flash/*.png" )
table.RemoveByValue( shared.flashPaths, skullPath )

shared.font = "glee_slop"
surface.CreateFont( shared.font, { font = "Papyrus", size = ScrW() / 40, antialias = false, outline = true } )


-- Picking and drawing

function shared.RandomSign()
    return math.random( 2 ) == 1 and 1 or -1

end

-- one of the list, each has a weight. nil if it's empty
function shared.PickWeighted( list )
    local totalWeight = 0
    for _, entry in ipairs( list ) do
        totalWeight = totalWeight + entry.weight

    end

    local pick = math.Rand( 0, totalWeight )
    for _, entry in ipairs( list ) do
        pick = pick - entry.weight
        if pick <= 0 then return entry end

    end
end

-- cropped to fill the box, not stretched
function shared.DrawFilling( mat, x, y, w, h )
    local fill = math.max( w / mat:Width(), h / mat:Height() )
    local shownU = w / ( mat:Width() * fill )
    local shownV = h / ( mat:Height() * fill )

    surface.SetMaterial( mat )
    surface.DrawTexturedRectUV( x, y, w, h, ( 1 - shownU ) / 2, ( 1 - shownV ) / 2, ( 1 + shownU ) / 2, ( 1 + shownV ) / 2 )

end


-- The startup
-- the hud arrives one piece at a time after the purchase, from slop's startup

local clankSound = "hunters_glee/slop/startup_clank.mp3"
local bubbleSound = "hunters_glee/slop/startup_bubble.mp3"

-- seconds after buying each piece shows up, and the sound that goes with it
local reveals = {
    face = { at = 2, sound = clankSound },
    health = { at = 2.75, sound = clankSound },
    ammo = { at = 3.5, sound = clankSound },
    banner = { at = 3.75, sound = clankSound },
    lincoln = { at = 4, sound = clankSound },
    cortisol = { at = 5, sound = bubbleSound },
    testosterone = { at = 5.5, sound = bubbleSound },
    estrogen = { at = 6, sound = bubbleSound },
}
local firstRevealSeconds = reveals.face.at
local startupSeconds = 10 -- then comes the tv, the events, the scanner, everything that isn't the hud


-- slop
-- one is made each time you get the bargain. The pieces are on it too, as slop.<name>, see sh_slophud.lua

local slopMeta = {}
slopMeta.__index = slopMeta

function shared.NewSlop( effect, owner )
    return setmetatable( {
        effect = effect, -- the status effect, its hooks and timers go when the bargain does
        owner = owner, -- always the local player
        startTime = CurTime(),
        revealed = {},
        testosterone = 50, -- 0 to 100, estrogen is only ever what this isn't
        cortisolOffset = 0, -- on top of how scared glee thinks you are
    }, slopMeta )

end

function slopMeta:IsAlive()
    return IsValid( self.owner ) and self.owner:Health() > 0

end

-- call it every frame, it plays the piece's sound when it's first time to draw it
function slopMeta:Reveal( piece )
    local reveal = reveals[piece]
    if CurTime() - self.startTime < reveal.at then return false end

    if not self.revealed[piece] then
        self.revealed[piece] = true
        surface.PlaySound( reveal.sound )

    end

    return true

end

-- 0 to 1, how closed in the view is, it's all the way in when the first piece appears
function slopMeta:ViewSqueeze()
    return math.Clamp( ( CurTime() - self.startTime ) / firstRevealSeconds, 0, 1 )

end

-- the startup has the screen until it's over, nothing that takes the mouse comes before it
function slopMeta:IsStartupOver()
    return CurTime() - self.startTime >= startupSeconds

end

-- how scared you are, 0 to 100
function slopMeta:GetCortisol()
    return math.Clamp( self.owner:GetNWFloat( "huntersglee_panic", 0 ) + self.cortisolOffset, 0, 100 )

end

function slopMeta:AddCortisol( amount )
    self.cortisolOffset = math.Clamp( self.cortisolOffset + amount, -100, 100 )

end

function slopMeta:AddTestosterone( amount )
    self.testosterone = math.Clamp( self.testosterone + amount, 0, 100 )

end

-- seconds the round has been active, 0 when it isn't
function slopMeta:GetRoundTime()
    if GAMEMODE:RoundState() ~= GAMEMODE.ROUND_ACTIVE then return 0 end

    return CurTime() - GetGlobalInt( "huntersglee_round_begin_active", 0 )

end

-- runs func when one of your networked numbers goes up
-- it has to be an NW2 one, the engine's hook never runs for NW
function slopMeta:OnIncrease( varName, func )
    local owner = self.owner
    local last = owner:GetNW2Var( varName, 0 )

    self.effect:Hook( "EntityNetworkedVarChanged", varName, function( ent, name, _old, new )
        if ent ~= owner or name ~= varName then return end

        local before = last
        last = new or 0
        if last <= before then return end

        -- a full update sends every var again, and can set the bargain up again before they've all arrived
        if CurTime() - self.startTime < 1 then return end

        func()

    end )
end
