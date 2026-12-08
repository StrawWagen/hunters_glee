
-- The fake download in the XP window, it never finishes
-- it climbs in bursts, stalls, sticks at 99% with the bar full, then falls back to 0% and starts again, forever
-- the longer the window stays open the more it resets, the cruder the drops, and the stranger it talks
-- the download is only the numbers, cl_popups.lua gives it a window to show them in
--
-- Slop HUD, https://steamcommunity.com/sharedfiles/filedetails/?id=3701867447
-- by https://steamcommunity.com/profiles/76561198836492014

local shared = terminator_Extras.glee_SlopShared

local maxFraction = 0.99 -- the number gets stuck here, the bar is full
local maxSeverityAfterSeconds = 45 -- the window's been open this long, and it's as bad as it gets
local statusSeconds = { 4, 1.2 } -- before it says something else, at severity 0 and at 1
local detailSeconds = 2.5

local climbSpeed = { 0.08, 0.4 } -- fraction a second, while it's moving
local burstSeconds = { 0.3, 1.2 }
local stallSeconds = { 0.4, 1.8 }

local stuckSeconds = { 1.5, 5 } -- for an average stubborn one
local restartSeconds = { 0.6, 1.8 }

local totalMegabytes = { 20, 900 } -- the size it claims, rolled once

-- and now and then it's far bigger
-- one roll per download, a chance each, they're all unlikely so the first one that's hit wins
local sizeMultipliers = {
    { times = 2, chance = 0.06 },
    { times = 4, chance = 0.03 },
    { times = 6, chance = 0.015 },
    { times = 10, chance = 0.005 },
}

local maxShownKbps = 99999 -- the window is sized for 5 digits, a big download's speed would clip

-- the bar dips and comes back, now and then
local glitchMinSeverity = 0.4
local glitchPerSecond = 0.4 -- at severity 1
local glitchSeconds = { 0.3, 0.6 }
local glitchDepth = { 0.02, 0.05 } -- of the bar

local function rollMegabytes()
    local megabytes = math.random( totalMegabytes[1], totalMegabytes[2] )

    local roll = math.random()
    for _, tier in ipairs( sizeMultipliers ) do
        roll = roll - tier.chance
        if roll < 0 then return megabytes * tier.times end

    end

    return megabytes

end

-- each download rolls these, 0 to 1
--   flakiness: how often a climb gives up halfway instead of getting to the top
--   stubbornness: how long it sits stuck at 99%
local traitRanges = {
    flakiness = { 0.2, 0.7 },
    stubbornness = { 0, 1 },
}
local flakinessScale = { 0.5, 1.5 } -- at severity 0 and at 1

local absurdEtaSeverity = 0.7
local absurdEtas = { "3 years", "a while", "yesterday", "unknown", "never" }

local titles = {
    downloading = "Steam — Downloading",
    stuck = "Steam — Downloading (Not Responding)",
}

-- what it says, a pool for what it's doing
-- an entry is
--   text: {name} the mod, {pct}, {attempt}, {mb} and {size} in megabytes, {kbps}, {eta}
--   minSeverity: not said before this, 0 if left out
--   weight: how likely against the others, 1 if left out
local statusStrings = {
    climb = {
        { text = "Downloading {name}..." },
        { text = "Downloading mod... {pct}%", weight = 3 },
        { text = "Verifying files..." },
        { text = "Unpacking assets...", minSeverity = 0.1 },
        { text = "Compiling shaders...", minSeverity = 0.2 },
        { text = "Downloading more RAM...", minSeverity = 0.5 },
        { text = "Why are you still here", minSeverity = 0.7 },
    },
    stalled = {
        { text = "Waiting for server..." },
        { text = "Still waiting..." },
        { text = "Hold on...", minSeverity = 0.1 },
        { text = "Downloading mod... {pct}%" },
    },
    stuck = {
        { text = "Almost done..." },
        { text = "Finalizing..." },
        { text = "Finalizing... (really)", minSeverity = 0.2 },
        { text = "Any second now", minSeverity = 0.3 },
        { text = "this is the {attempt}th time", minSeverity = 0.6 },
    },
    drop = {
        { text = "Checksum mismatch" },
        { text = "Connection reset" },
        { text = "Download corrupted, restarting" },
        { text = "Lost {mb} MB", minSeverity = 0.2 },
        { text = "{name} did not want to be downloaded", minSeverity = 0.6 },
    },
    restart = {
        { text = "Retrying (attempt {attempt})..." },
        { text = "Connecting..." },
        { text = "Reconnecting..." },
    },
}

local detailStrings = {
    { text = "{mb} MB of {size} MB  —  {kbps} KB/s", weight = 3 },
    { text = "Time remaining: {eta}", weight = 2 },
    { text = "Attempt {attempt}", minSeverity = 0.1 },
    { text = "{kbps} KB/s", minSeverity = 0.3 },
}

local function fillDefaults( pool )
    for _, entry in ipairs( pool ) do
        entry.minSeverity = entry.minSeverity or 0
        entry.weight = entry.weight or 1

    end
end

for _, pool in pairs( statusStrings ) do fillDefaults( pool ) end
fillDefaults( detailStrings )

local function fill( text, tokens )
    return ( string.gsub( text, "{(%w+)}", function( key ) return tokens[key] end ) )

end

-- one of the pool that's allowed this severity, and not the same as last time if there's another
local function pickString( pool, severity, last )
    local allowed = {}
    for _, entry in ipairs( pool ) do
        if entry.minSeverity <= severity and entry.text ~= last then
            allowed[#allowed + 1] = entry

        end
    end

    if #allowed <= 0 then return pool[1].text end

    return shared.PickWeighted( allowed ).text

end

-- how the climb gets where it's going, the phases below use it
-- a climb that aborts gives up at target and drops, one that doesn't just ends there
local function rollTarget( dl, data )
    data.aborts = math.random() < dl.flakiness * Lerp( dl.c.severity, flakinessScale[1], flakinessScale[2] )
    data.target = maxFraction

    if not data.aborts then return end

    local giveUpAt = Lerp( math.Rand( 0.15, 0.95 ), 0, maxFraction )
    if giveUpAt > dl.fraction + 0.05 then
        data.target = giveUpAt

    else
        data.aborts = false -- nothing left to give up on

    end
end

-- phases, each is one thing the download is doing
-- a phase is
--   role: climb, stuck, drop or restart, decides what comes after it
--   minSeverity: not picked before this
--   weight: how likely, against the others of its role
--   flashes: it's left out when the player has flashing lights off
--   roll( dl, c ): sets it up, dl.phaseData is its own scratch table
--   step( dl, c ): runs every frame, returns true when it's over
-- c is this frame, see Update
-- a climb runs from where the bar is, to data.target

local climbs = {
    {
        -- bursts, then stalls, as it always has
        role = "climb", minSeverity = 0, weight = 3,
        roll = function( dl, _c )
            local data = dl.phaseData
            rollTarget( dl, data )
            data.speed = 0
            data.stalledUntil = 0
            data.burstEndsAt = 0

        end,
        step = function( dl, c )
            local data = dl.phaseData
            if c.now >= data.stalledUntil then
                if c.now >= data.burstEndsAt then
                    data.stalledUntil = c.now + math.Rand( stallSeconds[1], stallSeconds[2] )
                    data.burstEndsAt = data.stalledUntil + math.Rand( burstSeconds[1], burstSeconds[2] )
                    data.speed = math.Rand( climbSpeed[1], climbSpeed[2] )

                else
                    dl.rate = data.speed
                    dl.fraction = math.min( dl.fraction + c.dt * data.speed, data.target )

                end
            end

            dl.stalled = c.now < data.stalledUntil
            return dl.fraction >= data.target

        end,
    },
    {
        -- barely moves, and gives up being slow after a while
        role = "climb", minSeverity = 0, weight = 1,
        roll = function( dl, c )
            local data = dl.phaseData
            rollTarget( dl, data )
            data.speed = math.Rand( 0.01, 0.04 )
            data.endsAt = c.now + math.Rand( 4, 10 )

        end,
        step = function( dl, c )
            local data = dl.phaseData
            dl.rate = data.speed
            dl.fraction = math.min( dl.fraction + c.dt * data.speed, data.target )

            if c.now >= data.endsAt then
                data.aborts = false
                return true

            end

            return dl.fraction >= data.target

        end,
    },
    {
        -- a quick hop up, and then whatever's next
        role = "climb", minSeverity = 0.1, weight = 1,
        roll = function( dl, _c )
            local data = dl.phaseData
            rollTarget( dl, data )
            data.speed = math.Rand( 0.5, 1.2 )

            local hopTo = dl.fraction + math.Rand( 0.3, 0.6 )
            if hopTo < data.target then
                data.target = hopTo
                data.aborts = false

            end
        end,
        step = function( dl, c )
            local data = dl.phaseData
            dl.rate = data.speed
            dl.fraction = math.min( dl.fraction + c.dt * data.speed, data.target )

            return dl.fraction >= data.target

        end,
    },
}

local stuck = {
    role = "stuck",
    roll = function( dl, c )
        local data = dl.phaseData
        dl.fraction = maxFraction

        local hold = math.Rand( stuckSeconds[1], stuckSeconds[2] )
        data.endsAt = c.now + hold * Lerp( dl.stubbornness, 0.5, 1.5 )

    end,
    step = function( dl, c )
        return c.now >= dl.phaseData.endsAt

    end,
}

local drops = {
    {
        minSeverity = 0.15, weight = 2,
        role = "drop",
        roll = function( dl, _c )
            dl.fraction = 0

        end,
        step = function() return true end,
    },
    {
        -- the bar rewinds
        role = "drop", minSeverity = 0.15, weight = 2,
        roll = function( dl, _c )
            dl.phaseData.rate = math.Rand( 0.4, 0.8 )

        end,
        step = function( dl, c )
            dl.fraction = math.max( dl.fraction - dl.phaseData.rate * c.dt, 0 )
            return dl.fraction <= 0

        end,
    },
    {
        -- it sags, so you watch it go
        role = "drop", minSeverity = 0.3, weight = 1,
        roll = function( dl, _c )
            dl.phaseData.rate = math.Rand( 0.08, 0.2 )

        end,
        step = function( dl, c )
            dl.fraction = math.max( dl.fraction - dl.phaseData.rate * c.dt, 0 )
            return dl.fraction <= 0

        end,
    },
}

-- a beat at 0% before it tries again
local restart = {
    role = "restart",
    roll = function( dl, c )
        dl.attempt = dl.attempt + 1
        dl.fraction = 0
        dl.phaseData.endsAt = c.now + math.Rand( restartSeconds[1], restartSeconds[2] )

    end,
    step = function( dl, c )
        return c.now >= dl.phaseData.endsAt

    end,
}

local function pickPhase( pool, c )
    local allowed = {}
    for _, phase in ipairs( pool ) do
        local blocked = phase.minSeverity > c.severity
        blocked = blocked or ( phase.flashes and not terminator_Extras.glee_FlashingLightsOn() )

        if not blocked then allowed[#allowed + 1] = phase end
    end

    return shared.PickWeighted( allowed ) or pool[1]

end

local download = {}
download.__index = download

local function setPhase( dl, phase, c )
    dl.phase = phase
    dl.phaseData = {}
    dl.stalled = false
    dl.rate = 0
    phase.roll( dl, c )

    if phase.role == "drop" then dl.onDrop() end

end

-- what comes after the phase that just ended
local function nextPhase( dl, c )
    local role = dl.phase.role

    if role == "climb" then
        if dl.phaseData.aborts then
            setPhase( dl, pickPhase( drops, c ), c )

        elseif dl.fraction >= maxFraction - 0.001 then
            setPhase( dl, stuck, c )

        else
            setPhase( dl, pickPhase( climbs, c ), c )

        end

    elseif role == "stuck" then
        setPhase( dl, pickPhase( drops, c ), c )

    elseif role == "drop" then
        setPhase( dl, restart, c )

    else
        setPhase( dl, pickPhase( climbs, c ), c )

    end
end

-- fields:
--   name: the mod, as it's said on screen
--   severity: where it starts, 0 to 1, it climbs from here as the window stays open
--   onDrop: function(), it just fell back, and the window may want to say so
function download.New( fields )
    local now = CurTime()

    local dl = setmetatable( {
        name = fields.name,
        startSeverity = fields.severity or 0,
        onDrop = fields.onDrop,
        startedAt = now,
        fraction = 0, -- the download's own, 0 to maxFraction
        attempt = 1,
        stalled = false,
        rate = 0, -- fraction a second right now
        megabytes = rollMegabytes(),
        flakiness = math.Rand( traitRanges.flakiness[1], traitRanges.flakiness[2] ),
        stubbornness = math.Rand( traitRanges.stubbornness[1], traitRanges.stubbornness[2] ),
        glitchStart = -math.huge,
        glitchLength = 1,
        glitchAmount = 0,
        glitchOffset = 0,
        status = "",
        statusKey = "",
        nextStatus = 0,
        detail = "",
        nextDetail = 0,
        eta = "a while",
        lastFrame = -1,
    }, download )

    -- c is this frame, one table, kept
    dl.c = { now = now, dt = 0, severity = dl.startSeverity }

    setPhase( dl, pickPhase( climbs, dl.c ), dl.c )

    return dl

end

local function rollEta( dl, severity )
    if severity >= absurdEtaSeverity and math.random( 2 ) == 1 then
        return absurdEtas[math.random( #absurdEtas )]

    end

    local seconds = math.max( 1, ( 1 - dl.fraction ) * 400 * math.Rand( 0.5, 2 ) * dl.attempt )
    if seconds >= 90 then return math.floor( seconds / 60 ) .. " minutes" end

    return math.floor( seconds ) .. " seconds"

end

-- what's said right now, a new thing when what it's doing changes, and every so often anyway
local function currentStatusKey( dl )
    local role = dl.phase.role
    if role == "stuck" or role == "drop" or role == "restart" then return role end
    if dl.stalled then return "stalled" end

    return "climb"

end

-- call it every frame, it runs once a frame whoever asks
function download:Update()
    local frame = FrameNumber()
    if frame == self.lastFrame then return end
    self.lastFrame = frame

    local c = self.c
    c.now = CurTime()
    c.dt = FrameTime()
    c.severity = math.Clamp( self.startSeverity + ( c.now - self.startedAt ) / maxSeverityAfterSeconds, 0, 1 )

    self.rate = 0
    if self.phase.step( self, c ) then nextPhase( self, c ) end

    -- the bar dips and comes back
    local glitching = c.now - self.glitchStart < self.glitchLength
    if not glitching and self.fraction > 0.1
        and c.severity >= glitchMinSeverity and terminator_Extras.glee_FlashingLightsOn()
        and math.random() < c.dt * glitchPerSecond * c.severity then

        self.glitchStart = c.now
        self.glitchLength = math.Rand( glitchSeconds[1], glitchSeconds[2] )
        self.glitchAmount = math.Rand( glitchDepth[1], glitchDepth[2] )
        glitching = true

    end

    self.glitchOffset = 0
    if glitching then
        self.glitchOffset = self.glitchAmount * math.sin( math.pi * ( c.now - self.glitchStart ) / self.glitchLength )

    end

    local key = currentStatusKey( self )
    if key ~= self.statusKey or c.now >= self.nextStatus then
        self.status = pickString( statusStrings[key], c.severity, self.status )
        self.statusKey = key
        self.nextStatus = c.now + Lerp( c.severity, statusSeconds[1], statusSeconds[2] ) * math.Rand( 0.7, 1.3 )

    end

    if c.now >= self.nextDetail then
        self.detail = pickString( detailStrings, c.severity, self.detail )
        self.eta = rollEta( self, c.severity )
        self.nextDetail = c.now + detailSeconds

    end
end

-- what the bar and the number show, a glitch pulls them both down
function download:GetFraction()
    return math.max( self.fraction - self.glitchOffset, 0 )

end

-- 0 to 1, full when the number gets stuck
function download:GetBar()
    return self:GetFraction() / maxFraction

end

function download:GetPercent()
    return math.floor( self:GetFraction() * 100 )

end

function download:Tokens()
    local fraction = self:GetFraction()

    return {
        name = self.name,
        pct = tostring( self:GetPercent() ),
        attempt = tostring( self.attempt ),
        mb = tostring( math.floor( fraction * self.megabytes ) ),
        size = tostring( self.megabytes ),
        kbps = tostring( math.min( math.floor( self.rate * self.megabytes * 1024 ), maxShownKbps ) ),
        eta = self.eta,
    }
end

function download:GetStatus()
    return fill( self.status, self:Tokens() )

end

function download:GetDetail()
    return fill( self.detail, self:Tokens() )

end

function download:GetTitle()
    if self.phase.role == "stuck" then return titles.stuck end

    return titles.downloading

end

-- every title, and every line it could say at its widest, for the window to size itself by
function download:GetSamples()
    local widest = {
        name = self.name,
        pct = "100",
        attempt = "99",
        mb = "9999",
        size = "9999",
        kbps = "99999",
        eta = "99 minutes",
    }

    local statuses = {}
    for _, pool in pairs( statusStrings ) do
        for _, entry in ipairs( pool ) do
            statuses[#statuses + 1] = fill( entry.text, widest )

        end
    end

    local details = {}
    for _, entry in ipairs( detailStrings ) do
        details[#details + 1] = fill( entry.text, widest )

    end

    return {
        titles = table.ClearKeys( titles ),
        statuses = statuses,
        details = details,
    }
end

return download.New
