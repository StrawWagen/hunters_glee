
-- The news crawl across the top of the Slop HUD bargain, and your money at the start of it
-- npc deaths are the news, they crawl past in red. A player's is a notification
-- money falls down the screen when your score changes
--
-- Slop HUD, https://steamcommunity.com/sharedfiles/filedetails/?id=3701867447
-- by https://steamcommunity.com/profiles/76561198836492014

local shared = terminator_Extras.glee_SlopShared
local bannerTexts = include( "glee_slophud/banner_texts.lua" )

-- OpenSFX, https://github.com/OpenTTD/OpenSFX/blob/master/src/wav/osfx_22.wav
-- the collection is CC BY-SA 3.0, https://creativecommons.org/licenses/by-sa/3.0/
local bannerSound = "hunters_glee/slop/osfx_22.wav"

local maxQueuedDeaths = 5 -- a burst of deaths doesn't make the crawl fall behind forever

-- the +$ and -$ that fall when your money changes
local floaterFont = "glee_slop_floater"
surface.CreateFont( floaterFont, { font = "Papyrus", size = ScrW() / 9, antialias = false, outline = true } )

local gainColor = Color( 0, 255, 0 )
local lossColor = Color( 255, 0, 0 )

local gainSound = "hunters_glee/209578_zott820_cash-register-purchase.wav"
local lossSound = "hunters_glee/slop/coins_drop.mp3"
local bigScoreChange = 10 -- smaller gains make no sound
local floaterLifetime = 2
local maxFloaters = 12

local moneyMat = Material( "hunters_glee/slop/money.png", "smooth" )
local moneySize = ScrW() / 8 -- a pile of it falls with every +$
local maxPiles = 6

-- a death notice's names are strings, "#class" for most npcs but not all of them, so a player is anyone whose name it is
local function isPlayerName( name )
    if not name then return false end

    for _, ply in player.Iterator() do
        if ply:Nick() == name then return true end

    end

    return false

end

local function readableName( name )
    if not name then return "someone" end
    if string.sub( name, 1, 1 ) == "#" then return language.GetPhrase( string.sub( name, 2 ) ) end

    return name

end

return function( slop )
    local news = {}

    -- The falling money

    local floaters = {}
    local piles = {}

    local function addFloater( change )
        if #floaters >= maxFloaters then table.remove( floaters, 1 ) end

        local gained = change > 0
        floaters[#floaters + 1] = {
            text = ( gained and "+$" or "-$" ) .. math.abs( change ),
            color = gained and gainColor or lossColor,
            x = math.random( 8, ScrW() / 4 ),
            born = CurTime(),
        }

        -- every loss, spending too, drops coins, a gain only sounds off when it's a big one
        if not gained then
            surface.PlaySound( lossSound )
            return

        end

        if #piles >= maxPiles then table.remove( piles, 1 ) end
        piles[#piles + 1] = { x = math.random( 8, ScrW() / 3 ), born = CurTime() }

        if change >= bigScoreChange then surface.PlaySound( gainSound ) end

    end

    -- draws each, and drops the ones that have been falling long enough
    local function drawFalling( list, drawOne )
        for index = #list, 1, -1 do
            local falling = list[index]
            local age = CurTime() - falling.born
            if age > floaterLifetime then
                table.remove( list, index )
                continue

            end

            drawOne( falling, ScrW() / 40 + age * ScrH() / 8, 255 * ( 1 - age / floaterLifetime ) )

        end
    end

    local function drawPile( pile, y, alpha )
        surface.SetDrawColor( 255, 255, 255, alpha )
        surface.DrawTexturedRect( pile.x, y, moneySize, moneySize )

    end

    local function drawFloater( floater, y, alpha )
        local color = floater.color
        surface.SetTextColor( color.r, color.g, color.b, alpha )
        surface.SetTextPos( floater.x, y )
        surface.DrawText( floater.text )

    end

    -- The crawl

    local deathQueue = {}
    local bannerText = nil
    local bannerIsDeath = false
    local bannerPos = 0
    local lastScore = nil

    -- a death in the queue goes first, else one of slop's own lines
    local function pickBannerText( scrw )
        local death = table.remove( deathQueue, 1 )
        bannerIsDeath = death ~= nil
        bannerText = death or bannerTexts[math.random( #bannerTexts )]
        bannerPos = scrw

        surface.PlaySound( bannerSound )

    end

    local function drawBanner( scrw )
        if not bannerText then pickBannerText( scrw ) end

        surface.SetDrawColor( 150, 150, 150 )
        surface.DrawRect( 0, 0, scrw, scrw / 40 )

        surface.SetFont( shared.font )
        if bannerIsDeath then
            surface.SetTextColor( 255, 0, 0 )

        else
            surface.SetTextColor( 255, 255, 255 )

        end
        surface.SetTextPos( bannerPos, 4 )
        surface.DrawText( bannerText )

        bannerPos = bannerPos - scrw / 8 * FrameTime()
        if bannerPos + surface.GetTextSize( bannerText ) < 0 then
            pickBannerText( scrw )

        end

        local score = slop.owner:GetScore()
        if lastScore and score ~= lastScore then
            addFloater( score - lastScore )

        end
        lastScore = score

        surface.SetTextColor( score > 0 and gainColor or lossColor )
        surface.SetTextPos( 8, 4 )
        surface.DrawText( "$" .. score )

    end

    -- glee's own killfeed is back while you're dead, see hiddenGleeHud in sh_slophud.lua
    slop.effect:Hook( "glee_cl_deathnoticeadded", "news", function( attacker, _inflictor, victim )
        if not slop:IsAlive() then return end
        if not victim then return end -- a skull pickup or an escape, nobody died

        local facts = readableName( victim ) .. " died"
        if attacker then facts = readableName( attacker ) .. " killed " .. readableName( victim ) end

        if isPlayerName( victim ) then
            huntersGlee_Notify( nil, { text = facts, kind = "info", time = 6 } )
            return

        end

        if #deathQueue >= maxQueuedDeaths then table.remove( deathQueue, 1 ) end
        deathQueue[#deathQueue + 1] = facts

        -- cut in now, unless a death is already crawling
        if not bannerIsDeath then bannerText = nil end

    end )

    function news.Draw( scrw )
        if slop:Reveal( "banner" ) then drawBanner( scrw ) end

        surface.SetMaterial( moneyMat )
        drawFalling( piles, drawPile )

        surface.SetFont( floaterFont )
        drawFalling( floaters, drawFloater )

    end

    return news

end
