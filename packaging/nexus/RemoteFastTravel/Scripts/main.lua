local MOD_NAME = "RemoteFastTravel"
local WORLD_MAP_PARAMETER_CLASS = "PalHUDDispatchParameter_WorldMap"
local SHOW_COMMON_UI = "/Script/Pal.PalHUDService:ShowCommonUI"
local PAL_UTILITY = "/Script/Pal.Default__PalUtility"
local UNREAL_UNITS_PER_METER = 100

local DEFAULT_SETTINGS = {
    EnableDistanceLimit = false,
    MaxActivationDistanceMeters = 100,
}

local worldReady = false

local function log(message)
    print(string.format("[%s] %s\n", MOD_NAME, message))
end

local function scriptDirectory()
    local source = debug.getinfo(1, "S").source
    if string.sub(source, 1, 1) == "@" then
        source = string.sub(source, 2)
    end
    return string.match(source, "^(.*[\\/])") or ".\\"
end

local function defaultSettings()
    return {
        EnableDistanceLimit = DEFAULT_SETTINGS.EnableDistanceLimit,
        MaxActivationDistanceMeters = DEFAULT_SETTINGS.MaxActivationDistanceMeters,
    }
end

local function parseConfig(content)
    local settings = defaultSettings()
    if type(content) ~= "string" then
        return settings
    end

    content = string.gsub(content, "^\239\187\191", "")
    local compact = string.gsub(content, "%s+", "")
    if string.sub(compact, 1, 1) ~= "{" or string.sub(compact, -1) ~= "}" then
        return nil
    end

    local body = string.sub(compact, 2, -2)
    if body == "" then
        return settings
    end
    if string.sub(body, 1, 1) == "," or string.sub(body, -1) == "," or
        string.find(body, ",,", 1, true) then
        return nil
    end

    local seen = {}
    for member in string.gmatch(body .. ",", "(.-),") do
        local key, value = string.match(member, '^"([^"]+)":(.+)$')
        if key == nil or seen[key] then
            return nil
        end
        seen[key] = true

        if key == "EnableDistanceLimit" then
            if value == "true" then
                settings.EnableDistanceLimit = true
            elseif value == "false" then
                settings.EnableDistanceLimit = false
            else
                return nil
            end
        elseif key == "MaxActivationDistanceMeters" then
            if not string.match(value, "^[%+%-%d%.eE]+$") then
                return nil
            end
            local number = tonumber(value)
            if number == nil or number ~= number or number == math.huge or
                number == -math.huge or number < 0 then
                return nil
            end
            settings.MaxActivationDistanceMeters = number
        else
            return nil
        end
    end

    return settings
end

local function loadSettings(path)
    local file = io.open(path, "rb")
    if file == nil then
        return defaultSettings()
    end

    local content = file:read("*a")
    file:close()
    local settings = parseConfig(content)
    if settings == nil then
        log("Invalid config.json; distance limit remains disabled")
        return defaultSettings()
    end
    return settings
end

local settings = loadSettings(scriptDirectory() .. "config.json")

local function unwrap(value)
    for _ = 1, 4 do
        if value == nil then
            return nil
        end
        local valueType = type(value)
        if valueType ~= "userdata" and valueType ~= "table" then
            return value
        end
        if value.get == nil then
            return value
        end
        local ok, result = pcall(function()
            return value:get()
        end)
        if not ok or result == nil or result == value then
            return value
        end
        value = result
    end
    return value
end

local function isValid(value)
    value = unwrap(value)
    if value == nil or value.IsValid == nil then
        return false
    end
    local ok, result = pcall(function()
        return value:IsValid()
    end)
    return ok and result
end

local function getPlayerAndLocation(worldContext)
    if type(StaticFindObject) == "function" then
        local okUtility, utility = pcall(StaticFindObject, PAL_UTILITY)
        if okUtility and isValid(utility) then
            local okPlayer, player = pcall(function()
                return utility:GetPlayerCharacter(worldContext)
            end)
            player = unwrap(player)
            if okPlayer and isValid(player) then
                local okLocation, location = pcall(function()
                    return player:GetActorLocation()
                end)
                if okLocation then
                    return player, location
                end
            end
        end
    end

    if type(FindAllOf) ~= "function" then
        return nil
    end
    local okControllers, controllers = pcall(FindAllOf, "PalPlayerController")
    if not okControllers then
        return nil
    end
    for _, controller in ipairs(controllers or {}) do
        controller = unwrap(controller)
        if isValid(controller) then
            local pawn = unwrap(controller.Pawn)
            if isValid(pawn) then
                local okLocation, location = pcall(function()
                    return pawn:GetActorLocation()
                end)
                if okLocation then
                    return pawn, location
                end
            end
        end
    end
    return nil, nil
end

local function isInsideBaseCamp(player)
    local okComponent, component = pcall(function()
        return player.InsideBaseCampCheckComponent
    end)
    component = unwrap(component)
    if not okComponent or not isValid(component) then
        return false
    end

    local okInside, inside = pcall(function()
        return component:IsInsideBaseCamp()
    end)
    return okInside and inside
end

local function isNearFastTravelPoint(worldContext)
    local player, playerLocation = getPlayerAndLocation(worldContext)
    if playerLocation == nil or type(FindAllOf) ~= "function" then
        return false
    end
    if isInsideBaseCamp(player) then
        return true
    end

    local okPoints, points = pcall(FindAllOf, "PalLocationPoint")
    if not okPoints then
        return false
    end

    local maxDistance = settings.MaxActivationDistanceMeters * UNREAL_UNITS_PER_METER
    local maxDistanceSquared = maxDistance * maxDistance
    for _, point in ipairs(points or {}) do
        point = unwrap(point)
        if isValid(point) then
            local okEnabled, enabled = pcall(function()
                return point:IsEnableFastTravel()
            end)
            if okEnabled and enabled then
                local okLocation, pointLocation = pcall(function()
                    return point:GetLocation()
                end)
                if okLocation and pointLocation ~= nil then
                    local dx = pointLocation.X - playerLocation.X
                    local dy = pointLocation.Y - playerLocation.Y
                    local dz = pointLocation.Z - playerLocation.Z
                    local okDistanceXY, distanceXY = pcall(function()
                        return point:IsDistanceXY()
                    end)
                    if okDistanceXY and distanceXY then
                        dz = 0
                    end
                    local distanceSquared = dx * dx + dy * dy + dz * dz
                    if distanceSquared <= maxDistanceSquared then
                        return true
                    end
                end
            end
        end
    end
    return false
end

local function enableRemoteFastTravel(_, _, parameter)
    -- Hook parameters may outlive their UObject while a map is unloading.
    if not worldReady or parameter == nil then
        return
    end

    local worldMapParameter = parameter:get()
    if worldMapParameter == nil or not worldMapParameter:IsValid() then
        return
    end

    local fullName = worldMapParameter:GetFullName()
    if string.find(fullName, WORLD_MAP_PARAMETER_CLASS, 1, true) == nil then
        return
    end

    -- Do not alter the death-respawn map.
    if worldMapParameter.ForRespawn then
        return
    end

    -- Destination unlock checks and the actual teleport remain game-native.
    if settings.EnableDistanceLimit then
        worldMapParameter.CanFastTravel = isNearFastTravelPoint(worldMapParameter)
    else
        worldMapParameter.CanFastTravel = true
    end
end

local function onLoadMapPre()
    worldReady = false
end

local function onLoadMapPost()
    worldReady = true
end

RegisterLoadMapPreHook(onLoadMapPre)
RegisterLoadMapPostHook(onLoadMapPost)
RegisterHook(SHOW_COMMON_UI, enableRemoteFastTravel)
if settings.EnableDistanceLimit then
    log(string.format(
        "Loaded; distance limit enabled at %.2f meters",
        settings.MaxActivationDistanceMeters))
else
    log("Loaded; distance limit disabled")
end
