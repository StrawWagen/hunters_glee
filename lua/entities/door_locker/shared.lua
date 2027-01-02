AddCSLuaFile()

ENT.Type = "anim"
ENT.Base = "player_swapper"

ENT.Category    = "Other"
ENT.PrintName   = "Door Locker"
ENT.Author      = "StrawWagen"
ENT.Purpose     = "Locks doors"
ENT.Spawnable    = true
ENT.AdminOnly    = game.IsDedicated()
ENT.Category = "Hunter's Glee"
ENT.Model = "models/Items/item_item_crate.mdl"

ENT.CanInstantlyProfit = false
ENT.CanProfitLater = true

if CLIENT then
    function ENT:DoHudStuff()
    end

end

if not SERVER then return end

ENT.HullCheckSize = Vector( 20, 20, 10 )
ENT.PosOffset = Vector( 0, 0, 10 )

local doorClasses = {
    "prop_door_rotating",
    "func_door",
}

local maxDoorDistance = 2048

-- runs every think while the ghost is out
function ENT:GetNearestTarget()
    local nearestDoor = nil
    local nearestDistance = maxDoorDistance
    local myPos = self:GetPos()

    for _, class in ipairs( doorClasses ) do
        for _, door in ipairs( ents.FindByClass( class ) ) do
            if not terminator_Extras.CanBashDoor( door ) then continue end
            if not door:IsSolid() then continue end
            local distance = myPos:Distance( door:NearestPoint( myPos ) )
            if distance < nearestDistance then
                nearestDoor = door
                nearestDistance = distance

            end
        end
    end

    return nearestDoor

end

function ENT:UpdateGivenScore()
    self:SetGivenScore( "-10" )

end

function ENT:CalculateCanPlace()
    local door = self:GetCurrTarget()
    if not IsValid( door ) then return false, "You need to aim at a door." end
    if door:GetInternalVariable( "m_bLocked" ) == true then return false, "That door is already locked." end

    return true

end

-- lock a prop_door_rotating
-- then run a function when the door is used by something
-- returns true if the door was open beforehand

function LockDoorAndRunAFunctionWhenTheDoorIsUsed( door, playerAttaching, functionToRun )
    local class = door:GetClass()
    local wasOpen = false

    if class == "prop_door_rotating" then
        wasOpen = door:GetInternalVariable( "m_eDoorState" ) == 2
        if wasOpen then door:Fire( "Close" ) end

    elseif class == "func_door" then
        wasOpen = not util.IsInWorld( door:WorldSpaceCenter() ) -- Naive, will fail on doors that never leave the world
        if wasOpen then door:Fire( "Toggle" ) end -- Sometimes func_door states are inverse

    end

    -- fire the "lock" input to lock the door
    door:Fire( "Lock" )
    door:EmitSound( "doors/door_locked2.wav", 80 )

    door.doorPlayers = door.doorPlayers or {}
    local alreadyInTable = false
    for _, ply in ipairs( door.doorPlayers ) do
        if ply == playerAttaching then
            alreadyInTable = true
            break

        end
    end
    if not alreadyInTable then
        table.insert( door.doorPlayers, playerAttaching )

    end

    local hookName = "CheckUsedEntity_DoorLocker_" .. door:GetCreationID()

    local function UsedCheckIfIsDoor( thingUsingTheDoor, entity )
        if not IsValid( door ) then
            hook.Remove( "PlayerUse", hookName )
            hook.Remove( "TerminatorBlockUse", hookName )
            return

        end
        -- check if the used entity is the door
        -- the used entity is the door, so check if it is locked
        if entity == door and door:GetSaveTable().m_bLocked then
            -- not necessary since doors now cant be locked twice, good to keep it tho
            for _, currentlyProcessingPlayer in ipairs( door.doorPlayers ) do
                if not IsValid( currentlyProcessingPlayer ) then continue end

                -- the door is locked, so run the function
                functionToRun( door, thingUsingTheDoor, currentlyProcessingPlayer )

            end
            hook.Remove( "PlayerUse", hookName )
            hook.Remove( "TerminatorBlockUse", hookName )

            -- clear the table
            door.doorPlayers = {}

        end
    end

    -- add a hook to run when a player uses an entity
    hook.Add( "PlayerUse", hookName, UsedCheckIfIsDoor )
    hook.Add( "TerminatorBlockUse", hookName, UsedCheckIfIsDoor )

    return wasOpen

end

-- this is ran once on a door, when it's first used by something
-- if it's used by a player then it give currentlyProcessingPlayer some score via player:GivePlayerScore( score )
-- if it's used by a nextbot then give currentlyProcessingPlayer a bit less score
-- if it's used by a player with a specific value, give currentlyProcessingPlayer a bunch of score

local function DoorOnUsedInitial( door, thingUsingTheDoor, currentlyProcessingPlayer )
    if not currentlyProcessingPlayer.GivePlayerScore then return end

    local msg = GAMEMODE:GetNameOfBot( thingUsingTheDoor ) .. " used one of your locked doors."
    local score = 0
    local inTheFeed -- the small fry, the rest keeps the middle of the screen

    -- check if the thing using the door is a player
    if thingUsingTheDoor:IsPlayer() then
        if thingUsingTheDoor == currentlyProcessingPlayer then
            score = -50
            msg = "You locked this door, -50 score."

        -- check if the player has a specific value
        elseif IsValid( thingUsingTheDoor.huntersGleeHunterThatIsTargetingPly ) then
            -- give the player a bunch of score
            score = 250
            msg = "A fleeing player used one of your locked doors, you gain 250 score!"

        else
            -- give the player some score
            score = 150
            msg = "A player used one of your locked doors, you gain 150 score!"

        end
    -- check if the thing using the door is a nextbot
    elseif thingUsingTheDoor:IsNextBot() then
        -- give the player a bit less score
        score = 80
        inTheFeed = {
            text = GAMEMODE:GetNameOfBot( thingUsingTheDoor ) .. " used one of your locked doors.",
            description = "You gain 80 score!",
            kind = "good",
            time = 6,
            style = "soulthought",
        }

    end

    if score ~= 0 then
        currentlyProcessingPlayer:GivePlayerScore( score )
        GAMEMODE:SendPlacableScorePopup( currentlyProcessingPlayer, door, score )

    end

    if inTheFeed then
        huntersGlee_Notify( { currentlyProcessingPlayer }, inTheFeed )

    else
        huntersGlee_Announce( { currentlyProcessingPlayer }, 5, 6, msg )

    end

end

function ENT:Place()
    if not SERVER then return end

    -- GetCanPlace is cached on a timer, the door may have broken/been aimed away from since
    local canPlace, reason = self:CalculateCanPlace()
    if not canPlace then
        if reason then huntersGlee_Notify( { self.player }, { text = reason, kind = "bad", time = 5 } ) end
        return

    end

    local door = self:GetCurrTarget()
    local wasOpen = LockDoorAndRunAFunctionWhenTheDoorIsUsed( door, self.player, DoorOnUsedInitial )
    door:EmitSound( "doors/door_locked2.wav", 80 )

    local score = self:GetGivenScore()

    if self.player.GivePlayerScore and score then
        if wasOpen then
            score = score * 2

        end

        self.player:GivePlayerScore( score )
        GAMEMODE:sendPurchaseConfirm( self.player, score )

    end

    GAMEMODE:AddMischievousness( self.player, 1, "locked a door" )
    terminator_Extras.DoPFXFromEnt( "glee_ghostly_ectoplasm_subtle", door )

    self:TellPlyToClearHighlighter()

    SafeRemoveEntity( self )

end