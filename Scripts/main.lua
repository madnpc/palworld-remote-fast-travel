local MOD_NAME = "RemoteFastTravel"
local WORLD_MAP_PARAMETER_CLASS = "PalHUDDispatchParameter_WorldMap"
local SHOW_COMMON_UI = "/Script/Pal.PalHUDService:ShowCommonUI"

local function log(message)
    print(string.format("[%s] %s\n", MOD_NAME, message))
end

local function enableRemoteFastTravel(_, _, parameter)
    local worldMapParameter = parameter:get()
    if worldMapParameter == nil or not worldMapParameter:IsValid() then
        return
    end

    local fullName = worldMapParameter:GetFullName()
    if string.find(fullName, WORLD_MAP_PARAMETER_CLASS, 1, true) == nil then
        return
    end

    if worldMapParameter.ForRespawn then
        return
    end

    worldMapParameter.CanFastTravel = true
end

RegisterHook(SHOW_COMMON_UI, enableRemoteFastTravel)
log("Loaded")
