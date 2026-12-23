local VERSION = "1.2.0"
local WORLD_MAP_CLASS = "PalHUDDispatchParameter_WorldMap"
local SHOW_COMMON_UI = "/Script/Pal.PalHUDService:ShowCommonUI"
local PAL_UTILITY_CDO = "/Script/Pal.Default__PalUtility"

local function log(message)
    print("[RemoteFastTravel] " .. message .. "\n")
end

-- Log each problem once per session so a game update is diagnosable without spamming every map open.
local warned = {}
local function warnOnce(key, message)
    if not warned[key] then
        warned[key] = true
        log("Warning (v" .. VERSION .. "): " .. message)
    end
end

local function isObject(value)
    return type(value) == "userdata" or type(value) == "table"
end

local function pcallValid(fn)
    local ok, obj = pcall(function()
        local target = fn()
        return isObject(target) and target:IsValid() == true and target or nil
    end)
    return ok and obj or nil
end

local function unwrapValid(value)
    return isObject(value) and pcallValid(function()
        if value.get ~= nil then
            return value:get()
        end
        return value
    end) or nil
end

local function readStateFlag(playerState, name)
    local ok, value = pcall(function() return playerState[name](playerState) end)
    if not ok or type(value) ~= "boolean" then
        warnOnce(name, name .. " check unavailable; native restriction may not apply: " .. tostring(value))
        return false
    end
    return value
end

local function isBlockedByNativeState(context, param)
    local palUtility = type(StaticFindObject) == "function"
        and pcallValid(function() return StaticFindObject(PAL_UTILITY_CDO) end)
    if not palUtility then
        warnOnce("PalUtility", "PalUtility unavailable; dungeon and matchmaking checks skipped")
        return false
    end
    local ps = pcallValid(function() return palUtility:GetLocalPlayerState(param) end)
    if not ps then
        local hudService = unwrapValid(context)
        ps = hudService and pcallValid(function() return palUtility:GetLocalPlayerState(hudService) end)
    end
    if not ps then
        warnOnce("PlayerState", "local player state unavailable; dungeon and matchmaking checks skipped")
        return false
    end
    return readStateFlag(ps, "IsInStage") or readStateFlag(ps, "IsInPlayerMatching")
end

local state = _G.__RemoteFastTravelHookState
if type(state) ~= "table" then
    -- Start open for late-started UE4SS mods; only close during LoadMap transitions.
    state = { worldReady = true, uiRegistered = false, postHookRegistered = false, preHookRegistered = false }
    _G.__RemoteFastTravelHookState = state
end

local function onShowCommonUI(context, _, parameter)
    local param = state.worldReady and unwrapValid(parameter)
    if not param then
        return
    end
    local ok, err = pcall(function()
        local fullName = param:GetFullName()
        if type(fullName) ~= "string" or string.match(fullName, "^%s*(%S+)") ~= WORLD_MAP_CLASS then
            return
        end
        local forRespawn = param.ForRespawn
        if type(forRespawn) ~= "boolean" then
            warnOnce("ForRespawn", "ForRespawn is not readable; remote fast travel not enabled")
            return
        end
        if forRespawn or isBlockedByNativeState(context, param) then
            return
        end
        param.CanFastTravel = true
        if param.CanFastTravel ~= true then
            warnOnce("CanFastTravel", "CanFastTravel did not take effect; remote fast travel may not work")
        end
    end)
    if not ok then
        warnOnce("ShowCommonUI", "world map check failed: " .. tostring(err))
    end
end

local function registerOnce(label, flag, fn, ...)
    if state[flag] then
        return false
    end
    local ok, err = pcall(fn, ...)
    if not ok then
        log("Failed to register " .. label .. " hook: " .. tostring(err))
        return false
    end
    state[flag] = true
    return true
end

local uiAdded = false
if not state.uiRegistered then
    if type(RegisterHook) ~= "function" then
        log("RegisterHook unavailable; mod not activated")
        return
    end
    uiAdded = registerOnce("ShowCommonUI", "uiRegistered", RegisterHook, SHOW_COMMON_UI, onShowCommonUI)
    if not uiAdded then
        return
    end
end

local mapAdded = false
if not (state.postHookRegistered and state.preHookRegistered) then
    if type(RegisterLoadMapPreHook) ~= "function" or type(RegisterLoadMapPostHook) ~= "function" then
        log("LoadMap hooks unavailable; transition gate skipped")
    else
        -- Register Post before Pre so an unpaired Pre hook can never lock worldReady=false.
        local postAdded = registerOnce("LoadMapPost", "postHookRegistered",
            RegisterLoadMapPostHook, function() state.worldReady = true end)
        local preAdded = state.postHookRegistered and registerOnce("LoadMapPre", "preHookRegistered",
            RegisterLoadMapPreHook, function() state.worldReady = false end)
        mapAdded = postAdded or preAdded
    end
end

log(uiAdded and "Loaded v" .. VERSION
    or mapAdded and "LoadMap hooks registered"
    or "Hooks already registered; skipping duplicate registration")
