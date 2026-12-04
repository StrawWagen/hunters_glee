-- Picks between male and female voices, breathing, and so on.
-- Goes by the playermodel, unless the player chose for themselves with cl_huntersglee_gender

local choiceVarName = "cl_huntersglee_gender"
local choiceNWName = "glee_GenderChoice"

local CHOICE_AUTO = 0
local CHOICE_FEMALE = 2 -- 1 is male

if CLIENT then
    CreateClientConVar( choiceVarName, "0", true, true, "Which voice your character has. 0 goes by your playermodel, 1 is male, 2 is female.", 0, 2 )

else
    -- nothing tells the server when a client's convar changes
    timer.Create( "glee_playergender_readchoices", 2, 0, function()
        for _, ply in player.Iterator() do
            ply:SetNWInt( choiceNWName, ply:GetInfoNum( choiceVarName, CHOICE_AUTO ) )

        end
    end )
end


local femaleModels = {}

local function isModelFemale( ent )
    local model = ent:GetModel()
    if not model then return false end

    local cached = femaleModels[model]
    if cached ~= nil then return cached end

    -- workshop models can be female on the male animations, their path is the next best clue
    local isFemale = string.find( string.lower( model ), "fem", 1, true ) ~= nil

    for _, subModel in ipairs( ent:GetSubModels() or {} ) do
        if string.EndsWith( string.lower( subModel.name ), "/f_anm.mdl" ) then
            isFemale = true
            break

        end
    end

    femaleModels[model] = isFemale
    return isFemale

end

--[[---------------------------------------------------------
    GM:IsFemale
    Whether something should sound, and be described, as female.
    @param ent: A player, or anything with a model.
    @return: true or false.
---]]---------------------------------------------------------
function GM:IsFemale( ent )
    local chooser = ent

    -- a doppelganger goes by the choice of who it's wearing, or it'd give itself away
    if not ent:IsPlayer() then
        local wearing = ent:GetNWEntity( "disguisedterminatorsmimictarget" )
        if IsValid( wearing ) then chooser = wearing end

    end

    local choice = chooser:GetNWInt( choiceNWName, CHOICE_AUTO )
    if choice ~= CHOICE_AUTO then return choice == CHOICE_FEMALE end

    return isModelFemale( ent )

end
