
-- What covers the right of the screen, one at a time
-- slop's three hormone gadgets are things that happen to you, each moves your hormones while it's up
-- a receipt and a poking hand after you buy something, a weight after you kill a hunter,
-- a dog on the phone, hugely, once your panic has been coming down
-- unwelcome messages and calls borrow the big phone from here too
--
-- Slop HUD, https://steamcommunity.com/sharedfiles/filedetails/?id=3701867447
-- by https://steamcommunity.com/profiles/76561198836492014

local shared = terminator_Extras.glee_SlopShared

local receiptMat = Material( "hunters_glee/slop/overlays/receipt.png" )
local pokingMat = Material( "hunters_glee/slop/overlays/poking.png" )
local weightMat = Material( "hunters_glee/slop/overlays/weight.png" )
local dogs = shared.LoadPictures( "overlays/dog*.png" )

local dogSound = "hunters_glee/slop/phone_music.mp3"

-- how long each stays, the dog is the length of its music. The rest are as long as whoever starts them says
local seconds = {
    receipt = 10,
    weight = 10,
    dog = 15.7,
}

-- the ones that are on the big phone
local onBigPhone = { dog = true, unwelcome = true, call = true }

-- per second, while it's up
local testosteroneLostWithReceipt = 3
local testosteroneGainedWithWeight = 3
local cortisolLostWithDog = 5

local weightCooldown = 30 -- seconds after one ends before another kill can bring it back

-- the dog phone comes out when your panic has been falling, a fight you got out of
local dogMinDrop = 15 -- panic has to come down this far from its peak
local dogCooldown = 45
local dogNotHurtFor = 5 -- never while it's still hurting
local dogsChangePerSecond = 2
local receiptShiftLeft = 0.2 -- of the screen's width, so the receipt and the hand reaching for it aren't under the notification phone
local handSlideSeconds = 1 -- the hand takes this long to come in, and to leave

return function( slop )
    local overlays = {}

    local current = nil -- "receipt", "weight", "dog", "unwelcome", "call" or nil
    local options = nil -- what it was started with
    local left = 0
    local elapsed = 0
    local lastWeightEnded = -math.huge

    --[[---------------------------------------------------------
        overlays.Start
        @desc Puts one up, if nothing else is.
        @param name: "receipt", "weight", "dog", "unwelcome" or "call".
        @param startOptions: A table, only "unwelcome" and "call" need one.
            screen, what's on the phone's screen, see phone.DrawBig.
            secondsUp, how long it stays, math.huge for until it's stopped.
            shaking, optional, true for a phone that rattles.
        @return: true if it's up, false if something else is, or you're dead.
    --]]---------------------------------------------------------
    function overlays.Start( name, startOptions )
        if current or not slop:IsAlive() then return false end
        if name == "dog" and #dogs <= 0 then return false end
        if name == "weight" and CurTime() - lastWeightEnded < weightCooldown then return false end

        current = name
        options = startOptions
        left = options and options.secondsUp or seconds[name]
        elapsed = 0

        if onBigPhone[name] then slop.phone.BigOut() end
        if name == "dog" then surface.PlaySound( dogSound ) end

        return true

    end

    -- takes it away, if it's the one that's up
    function overlays.Stop( name )
        if current ~= name then return end

        if name == "weight" then lastWeightEnded = CurTime() end
        if onBigPhone[name] then slop.phone.BigAway() end
        current = nil

    end

    -- buying anything
    slop.effect:Hook( "glee_cl_confirmedpurchase", "overlays", function()
        overlays.Start( "receipt" )

    end )

    slop:OnIncrease( "glee_hunterkills", function()
        overlays.Start( "weight" )

    end )

    -- panic is the real one, the cortisol offset is what the dog itself changes
    local peak = 0
    local lastPanic = 0
    local lastHealth = nil
    local hurtAt = -math.huge
    local lastDog = -math.huge

    slop.effect:Timer( "slop_dogwatch", 1, 0, function()
        local ply = slop.owner
        local panic = ply:GetNWFloat( "huntersglee_panic", 0 )
        local health = ply:Health()

        if lastHealth and health < lastHealth then hurtAt = CurTime() end
        lastHealth = health

        if panic >= peak then peak = panic end

        local falling = panic < lastPanic
        lastPanic = panic

        if not falling then return end
        if peak - panic < dogMinDrop then return end
        if CurTime() - hurtAt < dogNotHurtFor then return end
        if CurTime() - lastDog < dogCooldown then return end
        if not overlays.Start( "dog" ) then return end

        lastDog = CurTime()
        peak = panic

    end )

    local function drawReceipt( scrw, scrh, dt )
        local top = scrh - scrh / 2.25

        surface.SetDrawColor( 255, 255, 255 )
        surface.SetMaterial( receiptMat )
        surface.DrawTexturedRect( scrw / 1.26 - scrw * receiptShiftLeft, top, scrw / 6, scrh / 2.25 )

        -- the hand comes in from the left, stays, and leaves before the receipt does
        local handIn = math.Clamp( math.min( elapsed, left ) / handSlideSeconds, 0, 1 )
        local handX = Lerp( handIn, -scrw / 1.1, -scrw / 20 ) - scrw * receiptShiftLeft
        surface.SetMaterial( pokingMat )
        surface.DrawTexturedRect( handX, top, scrw / 1.1, scrh / 3 )

        slop:AddTestosterone( -testosteroneLostWithReceipt * dt )

    end

    local function drawWeight( scrw, scrh, dt )
        local high = scrh - scrh / 2.25
        local low = scrh / 1.5

        -- up and down, a whole lift every 4 seconds
        local lift = math.abs( math.sin( elapsed * math.pi / 4 ) )

        surface.SetDrawColor( 255, 255, 255 )
        surface.SetMaterial( weightMat )
        surface.DrawTexturedRect( scrw / 1.4, Lerp( lift, low, high ), scrw / 4, scrh / 2.25 )

        slop:AddTestosterone( testosteroneGainedWithWeight * dt )

    end

    local function drawDog( scrw, scrh, dt )
        slop.phone.DrawBig( scrw, scrh, dogs[math.floor( elapsed * dogsChangePerSecond ) % #dogs + 1] )
        slop:AddCortisol( -cortisolLostWithDog * dt )

    end

    local function drawOnPhone( scrw, scrh )
        slop.phone.DrawBig( scrw, scrh, options.screen, options.shaking )

    end

    local drawers = {
        receipt = drawReceipt,
        weight = drawWeight,
        dog = drawDog,
        unwelcome = drawOnPhone,
        call = drawOnPhone,
    }

    function overlays.Draw( scrw, scrh )
        if not current then
            slop.phone.DrawLeaving( scrw, scrh )
            return

        end

        local dt = FrameTime()
        elapsed = elapsed + dt
        left = left - dt

        if left <= 0 then
            overlays.Stop( current )
            slop.phone.DrawLeaving( scrw, scrh )
            return

        end

        slop.tv.GiveWay()

        -- a phone that's still on its way down is drawn under whatever came up
        if not onBigPhone[current] then slop.phone.DrawLeaving( scrw, scrh ) end

        drawers[current]( scrw, scrh, dt )

    end

    return overlays

end
