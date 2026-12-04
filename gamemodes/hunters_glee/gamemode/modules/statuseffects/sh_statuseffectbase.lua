local statusEffect = {
    _teardownTasks = {},
    _printName = "NULL",
    _owner = NULL,
    _setup = nil,
    _teardown = nil,

}

function statusEffect:SetPrintName( name )
    self._printName = name

end
function statusEffect:GetPrintName()
    return self._printName

end


function statusEffect:SetOwner( ent )
    self._owner = ent

end
function statusEffect:GetOwner()
    return self._owner

end


if SERVER then
    -- players respawn, so their effects persist through death unless this is set. Npcs and nextbots always lose theirs
    function statusEffect:SetPlyRemoveOnDeath( shouldRemove )
        self._plyRemoveOnDeath = shouldRemove

    end
end


function statusEffect:SetSetupFunc( func )
    self._setup = func

end
function statusEffect:SetTeardownFunc( func )
    self._teardown = func

end

--[[---------------------------------------------------------
    statusEffect:Apply
    @desc Applies a status effect object to some entity.
    @param ent: The entity to apply the effect to.
    @return: None
--]]---------------------------------------------------------
function statusEffect:Apply( ent )
    if self._setup then
        ProtectedCall( self._setup, self, ent )

    end
end

--[[---------------------------------------------------------
    statusEffect:InternalTeardown
    @desc Prepares a status effect object for removal, shutting down all hooks and timers.
    @param ent: The entity to remove the effect from.
    @return: None
--]]---------------------------------------------------------
function statusEffect:InternalTeardown( ent )
    if self._teardown then
        ProtectedCall( self._teardown, self, ent )

    end
    for _, func in ipairs( self._teardownTasks ) do
        ProtectedCall( func, ent )

    end
end


--[[---------------------------------------------------------
    statusEffect:Hook
    @desc Adds a hook that is tied to this status effect. When the effect is torn down, the hook is removed.

    self:Hook( "PlayerSay", function( ply, text ) end )
    self:Hook( "PlayerSay", "secondOne", function( ply, text ) end )

    One hook per hookName, a second replaces the first.
    Give each extra one its own id to keep both.
    @return: The hook's identifier.
--]]---------------------------------------------------------
function statusEffect:Hook( hookName, id, func )
    if func == nil then
        func = id
        id = ""

    end
    if not isfunction( func ) then
        error( "GLEE: statusEffect:Hook takes ( hookName, func ), or ( hookName, id, func )", 2 )

    end
    local fullHookIdentifier = "glee_statuseffect_" .. self:GetPrintName() .. "_" .. hookName .. "_" .. id .. "_" .. tostring( self )
    table.insert( self._teardownTasks, function()
        hook.Remove( hookName, fullHookIdentifier )

    end )

    hook.Add( hookName, fullHookIdentifier, func )

    return fullHookIdentifier

end

--[[---------------------------------------------------------
    statusEffect:HookOnce
    @desc Adds a hook that is tied to a registered status effect, multiple of these hooks will not be added.
          When the last effect is torn down, the hook is removed.
          For stuff like adding visual effects without creating a billion hooks.
    @param hookName: What should we hook into?
    @param func: The function to insert into the hook.
    @return: None
--]]---------------------------------------------------------

GAMEMODE.activeEffectsCount = GAMEMODE.activeEffectsCount or {}

local developerVar = GetConVar( "developer" )

-- only the first effect's func is ever hooked, so its owner and self are the first effect's, not the hooked entity's
-- developer only, walking upvalues on every give isn't free
local function errorIfCapturesFirstEffect( effect, func )
    local owner = effect:GetOwner()

    local index = 1
    while true do
        local name, value = debug.getupvalue( func, index )
        if name == nil then return end

        if rawequal( value, effect ) or rawequal( value, owner ) then
            error( "GLEE: statusEffect:HookOnce's func uses '" .. name .. "', that's whoever got " .. effect:GetPrintName() .. " first. Use ply:GetStatusEffect() on the hook's own args", 3 )

        end
        index = index + 1

    end
end

function statusEffect:HookOnce( hookName, func )
    if isstring( func ) then
        error( "GLEE: statusEffect:HookOnce doesn't need a hook name!" )

    end
    if developerVar:GetInt() >= 1 then
        errorIfCapturesFirstEffect( self, func )

    end

    local activeEffectsCount = GAMEMODE.activeEffectsCount
    local myName = self:GetPrintName()

    local fullHookIdentifier = "glee_statuseffect_" .. myName .. "_" .. hookName

    local count = activeEffectsCount[fullHookIdentifier] or 0
    table.insert( self._teardownTasks, function()
        local countRemove = activeEffectsCount[fullHookIdentifier]
        countRemove = countRemove - 1
        activeEffectsCount[fullHookIdentifier] = countRemove

        if countRemove <= 0 then
            hook.Remove( hookName, fullHookIdentifier )

        end
    end )
    if count <= 0 then
        hook.Add( hookName, fullHookIdentifier, func )

    end
    activeEffectsCount[fullHookIdentifier] = count + 1

    return fullHookIdentifier

end

--[[---------------------------------------------------------
    statusEffect:Timer
    @desc Adds a timer that is tied to this status effect. When the effect is torn down, the timer is removed.
    @param timerName: A unique name for the timer.
    @param delay: The delay between timer calls.
    @param reps: How many times to repeat the timer. Use 0 for infinite.
    @param func: The function to call when the timer triggers.
    @return: None
--]]---------------------------------------------------------
function statusEffect:Timer( timerName, delay, reps, func )
    local fullTimerName = "glee_statuseffect_" .. self:GetPrintName() .. "_" .. timerName .. "_" .. tostring( self )

    table.insert( self._teardownTasks, function()
        timer.Remove( fullTimerName )

    end )

    timer.Create( fullTimerName, delay, reps, func )

    return fullTimerName

end

--[[---------------------------------------------------------
    statusEffect:TimerRemove
    @desc Removes a timer that is tied to this status effect.
    @param timerName: The unique name for the timer to remove.
    @return: None
--]]---------------------------------------------------------
function statusEffect:TimerRemove( timerName )
    local fullTimerName = "glee_statuseffect_" .. self:GetPrintName() .. "_" .. timerName .. "_" .. tostring( self )
    timer.Remove( fullTimerName )

end

--[[---------------------------------------------------------
    statusEffect:AddTeardown
    @desc Runs func when the effect is torn down, for undoing what hooks and timers can't.
    Teardown runs in the order things were added, so the hooks and timers made before this are already gone.
    @param func: The function to call on teardown. Gets the entity that had the effect.
    @return: None
--]]---------------------------------------------------------
function statusEffect:AddTeardown( func )
    table.insert( self._teardownTasks, func )

end

if CLIENT then
    --[[---------------------------------------------------------
        statusEffect:AddExtraModel
        @desc Sticks a clientside model onto the owner's model. When the effect is torn down, the model is removed.
              Call it from the effect's clientside setup.
              Doesn't pick up autorefresh, setup doesn't run again. For models that don't depend on the owner,
              data.extraModels in the client RegisterStatusEffect does.
        @param entry: One MyExtraModels entry, see terminator_cl_extramodels.lua in the terminator addon.
        @return: None
    --]]---------------------------------------------------------
    function statusEffect:AddExtraModel( entry )
        local owner = self:GetOwner()
        local key = "glee_statuseffect_" .. self:GetPrintName()

        local extras = self._extraModels
        if not extras then
            extras = {}
            self._extraModels = extras

            table.insert( self._teardownTasks, function()
                terminator_Extras.RemoveMyExtraModels( owner, key )

            end )
        end

        extras[#extras + 1] = entry
        terminator_Extras.AttachMyExtraModels( owner, extras, key )

    end
end

return statusEffect
