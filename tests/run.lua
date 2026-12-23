local function assert_equal(actual, expected, message)
    assert(actual == expected, string.format(
        "%s: expected %s, got %s", message, tostring(expected), tostring(actual)))
end

local function make_world_map_parameter(overrides)
    local param = {
        CanFastTravel = false,
        ForRespawn = false,
        IsValid = function() return true end,
        GetFullName = function()
            return "PalHUDDispatchParameter_WorldMap /Engine/Transient.WorldMap"
        end,
    }
    if overrides ~= nil then
        for k, v in pairs(overrides) do
            param[k] = v
        end
    end
    return param
end

local function wrap_param(value)
    return {
        get = function()
            return value
        end,
    }
end

local function reset_runtime_state()
    _G.__RemoteFastTravelHookState = nil
end

local test_file = debug.getinfo(1, "S").source:sub(2)
local test_directory = assert(test_file:match("^(.*)[/\\][^/\\]+$"))
local main_script = test_directory .. "/../Scripts/main.lua"

local PAL_UTILITY_CDO = "/Script/Pal.Default__PalUtility"

local function make_player_state(overrides)
    local ps = {
        IsValid = function() return true end,
        IsInStage = function() return false end,
        IsInPlayerMatching = function() return false end,
    }
    if overrides ~= nil then
        for k, v in pairs(overrides) do
            ps[k] = v
        end
    end
    return ps
end

local function make_pal_utility(get_player_state)
    return {
        IsValid = function() return true end,
        GetLocalPlayerState = function(_, world_context)
            if type(get_player_state) == "function" then
                return get_player_state(world_context)
            end
            return get_player_state
        end,
    }
end

-- Mod must never read config.json, call FindAllOf, or query StaticFindObject outside Default__PalUtility.
-- Increment counters before raising errors so even pcall-caught calls are detected.
local original_io_open = io.open
local config_open_calls = 0
local find_all_of_calls = 0
local static_find_object_calls = 0
local unexpected_static_find_object_calls = 0
local static_find_object_handler = nil

local function install_static_find_object(handler)
    static_find_object_handler = handler
    _G.StaticFindObject = function(path)
        static_find_object_calls = static_find_object_calls + 1
        if path ~= PAL_UTILITY_CDO then
            unexpected_static_find_object_calls = unexpected_static_find_object_calls + 1
            error("unexpected StaticFindObject path: " .. tostring(path))
        end
        if static_find_object_handler ~= nil then
            return static_find_object_handler(path)
        end
        return nil
    end
end

local default_overworld_utility = make_pal_utility(make_player_state())

io.open = function(path, mode)
    if type(path) == "string" and path:match("config%.json$") then
        config_open_calls = config_open_calls + 1
        error("minimal mod must not read config.json")
    end
    return original_io_open(path, mode)
end
_G.FindAllOf = function()
    find_all_of_calls = find_all_of_calls + 1
    error("minimal mod must not call FindAllOf")
end
install_static_find_object(function()
    return default_overworld_utility
end)

-- Scenario 1: Normal startup, hook registration order, and duplicate-load guard.
reset_runtime_state()
local show_common_ui_pre = nil
local load_map_pre = nil
local load_map_post = nil
local show_hook_registrations = 0
local load_map_pre_registrations = 0
local load_map_post_registrations = 0
local map_hook_order = {}

_G.RegisterHook = function(path, pre_callback)
    assert_equal(path, "/Script/Pal.PalHUDService:ShowCommonUI",
        "RemoteFastTravel hooks only ShowCommonUI")
    show_hook_registrations = show_hook_registrations + 1
    show_common_ui_pre = pre_callback
end
_G.RegisterLoadMapPreHook = function(callback)
    load_map_pre_registrations = load_map_pre_registrations + 1
    map_hook_order[#map_hook_order + 1] = "pre"
    load_map_pre = callback
end
_G.RegisterLoadMapPostHook = function(callback)
    load_map_post_registrations = load_map_post_registrations + 1
    map_hook_order[#map_hook_order + 1] = "post"
    load_map_post = callback
end

dofile(main_script)

assert_equal(type(show_common_ui_pre), "function", "ShowCommonUI pre-hook is registered")
assert_equal(type(load_map_pre), "function", "LoadMapPre hook is registered")
assert_equal(type(load_map_post), "function", "LoadMapPost hook is registered")
assert_equal(show_hook_registrations, 1, "ShowCommonUI hook is registered once")
assert_equal(load_map_pre_registrations, 1, "LoadMapPre hook is registered once")
assert_equal(load_map_post_registrations, 1, "LoadMapPost hook is registered once")
assert_equal(map_hook_order[1], "post", "LoadMapPost is registered before LoadMapPre")
assert_equal(map_hook_order[2], "pre", "LoadMapPre is registered after LoadMapPost")

-- Re-executing the script in the same runtime does not duplicate hook registrations.
dofile(main_script)
assert_equal(show_hook_registrations, 1, "duplicate load does not re-register ShowCommonUI")
assert_equal(load_map_pre_registrations, 1, "duplicate load does not re-register LoadMapPre")
assert_equal(load_map_post_registrations, 1, "duplicate load does not re-register LoadMapPost")

-- Cold start before any LoadMapPost fires (covers Workshop 1.1.1 late-start bug).
local cold_start_map = make_world_map_parameter()
show_common_ui_pre(nil, nil, wrap_param(cold_start_map))
assert_equal(cold_start_map.CanFastTravel, true,
    "ordinary world map works on cold start without prior LoadMapPost")

-- Bare class name without object path is also recognized.
local bare_class_map = make_world_map_parameter({
    GetFullName = function()
        return "PalHUDDispatchParameter_WorldMap"
    end,
})
show_common_ui_pre(nil, nil, wrap_param(bare_class_map))
assert_equal(bare_class_map.CanFastTravel, true,
    "bare WorldMap class name enables CanFastTravel")

-- Scenario 2: LoadMapPre closes the gate without touching stale parameters; LoadMapPost re-opens it.
local stale_parameter_reads = 0
local stale_parameter = {
    get = function()
        stale_parameter_reads = stale_parameter_reads + 1
        error("transition-time UI parameters must not be dereferenced")
    end,
}
load_map_pre()
local static_calls_before_pre = static_find_object_calls
show_common_ui_pre(nil, nil, stale_parameter)
assert_equal(stale_parameter_reads, 0,
    "LoadMapPre closes the gate before touching stale UI parameters")
assert_equal(static_find_object_calls, static_calls_before_pre,
    "LoadMapPre never calls StaticFindObject on stale UI parameters")

local transition_map = make_world_map_parameter()
show_common_ui_pre(nil, nil, wrap_param(transition_map))
assert_equal(transition_map.CanFastTravel, false,
    "ordinary world map is safely skipped during LoadMapPre")
assert_equal(static_find_object_calls, static_calls_before_pre,
    "LoadMapPre never calls StaticFindObject on world map parameters")

-- Repeated LoadMapPre followed by a single LoadMapPost restores readiness.
load_map_pre()
load_map_post()
local post_transition_map = make_world_map_parameter()
show_common_ui_pre(nil, nil, wrap_param(post_transition_map))
assert_equal(post_transition_map.CanFastTravel, true,
    "LoadMapPost restores ordinary world map fast travel")

-- Scenario 3: Exact class matching and strict ForRespawn == false guard.
local static_calls_before_non_overworld = static_find_object_calls
local respawn_map = make_world_map_parameter({
    ForRespawn = true,
    GetFullName = function()
        return "PalHUDDispatchParameter_WorldMap /Engine/Transient.RespawnMap"
    end,
})
show_common_ui_pre(nil, nil, wrap_param(respawn_map))
assert_equal(respawn_map.CanFastTravel, false,
    "death-respawn map remains unchanged")

local missing_respawn_map = {
    CanFastTravel = false,
    IsValid = function() return true end,
    GetFullName = function()
        return "PalHUDDispatchParameter_WorldMap /Engine/Transient.MissingForRespawn"
    end,
}
show_common_ui_pre(nil, nil, wrap_param(missing_respawn_map))
assert_equal(missing_respawn_map.CanFastTravel, false,
    "world map with ForRespawn == nil remains unchanged")

local non_boolean_respawn_map = make_world_map_parameter({
    ForRespawn = 0,
})
show_common_ui_pre(nil, nil, wrap_param(non_boolean_respawn_map))
assert_equal(non_boolean_respawn_map.CanFastTravel, false,
    "world map with non-boolean ForRespawn remains unchanged")

local other_ui = make_world_map_parameter({
    GetFullName = function()
        return "PalHUDDispatchParameter_Inventory /Engine/Transient.Inventory"
    end,
})
show_common_ui_pre(nil, nil, wrap_param(other_ui))
assert_equal(other_ui.CanFastTravel, false,
    "non-world-map UI parameters remain unchanged")

local world_map_in_path_ui = make_world_map_parameter({
    GetFullName = function()
        return "PalHUDDispatchParameter_Inventory /Engine/Transient.PalHUDDispatchParameter_WorldMap_0.Inventory"
    end,
})
show_common_ui_pre(nil, nil, wrap_param(world_map_in_path_ui))
assert_equal(world_map_in_path_ui.CanFastTravel, false,
    "non-world-map UI whose path contains WorldMap class name remains unchanged")

local preview_class_ui = make_world_map_parameter({
    GetFullName = function()
        return "PalHUDDispatchParameter_WorldMapPreview /Engine/Transient.Preview"
    end,
})
show_common_ui_pre(nil, nil, wrap_param(preview_class_ui))
assert_equal(preview_class_ui.CanFastTravel, false,
    "similarly prefixed class name PalHUDDispatchParameter_WorldMapPreview remains unchanged")
assert_equal(static_find_object_calls, static_calls_before_non_overworld,
    "respawn maps, missing/non-boolean ForRespawn, and non-world-map UIs never call StaticFindObject")

-- Scenario 4: Repeated ordinary map opens remain stable without extra hook registrations.
for i = 1, 5 do
    local repeated_map = make_world_map_parameter({
        CanFastTravel = (i % 2 == 0),
    })
    show_common_ui_pre(nil, nil, wrap_param(repeated_map))
    assert_equal(repeated_map.CanFastTravel, true,
        "repeated ordinary world map open #" .. tostring(i) .. " enables CanFastTravel")
end
assert_equal(show_hook_registrations, 1,
    "repeated map opens never trigger duplicate hook registration")

-- Scenario 5: Invalid parameters, invalid UObjects, and throwing property/method accesses never error.
local static_calls_before_invalid = static_find_object_calls
show_common_ui_pre(nil, nil, nil)
show_common_ui_pre(nil, nil, 42)
show_common_ui_pre(nil, nil, "unexpected")
show_common_ui_pre(nil, nil, wrap_param(nil))

local throwing_get_lookup = setmetatable({}, {
    __index = function()
        error("broken parameter metatable")
    end,
})
show_common_ui_pre(nil, nil, throwing_get_lookup)

local throwing_get_call = {
    get = function()
        error("parameter:get() failed")
    end,
}
show_common_ui_pre(nil, nil, throwing_get_call)

local invalid_object = make_world_map_parameter({
    IsValid = function() return false end,
})
show_common_ui_pre(nil, nil, wrap_param(invalid_object))
assert_equal(invalid_object.CanFastTravel, false,
    "invalid UObject is skipped safely")

local throwing_is_valid = make_world_map_parameter({
    IsValid = function() error("IsValid failed") end,
})
show_common_ui_pre(nil, nil, wrap_param(throwing_is_valid))
assert_equal(throwing_is_valid.CanFastTravel, false,
    "throwing IsValid is skipped safely")

local throwing_full_name = make_world_map_parameter({
    GetFullName = function() error("GetFullName failed") end,
})
show_common_ui_pre(nil, nil, wrap_param(throwing_full_name))
assert_equal(throwing_full_name.CanFastTravel, false,
    "throwing GetFullName is skipped safely")

local nil_full_name = make_world_map_parameter({
    GetFullName = function() return nil end,
})
show_common_ui_pre(nil, nil, wrap_param(nil_full_name))
assert_equal(nil_full_name.CanFastTravel, false,
    "nil GetFullName is skipped safely")

local throwing_respawn_backing = { CanFastTravel = false }
local throwing_respawn = setmetatable({}, {
    __index = function(_, key)
        if key == "IsValid" then
            return function() return true end
        elseif key == "GetFullName" then
            return function()
                return "PalHUDDispatchParameter_WorldMap /Engine/Transient.ThrowingRespawn"
            end
        elseif key == "ForRespawn" then
            error("ForRespawn read failed")
        end
        return throwing_respawn_backing[key]
    end,
    __newindex = function(_, key, value)
        throwing_respawn_backing[key] = value
    end,
})
show_common_ui_pre(nil, nil, wrap_param(throwing_respawn))
assert_equal(throwing_respawn_backing.CanFastTravel, false,
    "throwing ForRespawn read fails safe without enabling CanFastTravel")
assert_equal(static_find_object_calls, static_calls_before_invalid,
    "invalid parameters and failed parameter checks never call StaticFindObject")

local throwing_write = setmetatable({
    ForRespawn = false,
    IsValid = function() return true end,
    GetFullName = function()
        return "PalHUDDispatchParameter_WorldMap /Engine/Transient.ThrowingWrite"
    end,
}, {
    __newindex = function()
        error("CanFastTravel write failed")
    end,
})
show_common_ui_pre(nil, nil, wrap_param(throwing_write))

-- Scenario 6: Same Lua state late-available LoadMapPost shares gate and never duplicates UI hook.
reset_runtime_state()
local shared_ui_callbacks = {}
local shared_pre_callbacks = {}
local shared_post_callbacks = {}

_G.RegisterHook = function(path, pre_callback)
    assert_equal(path, "/Script/Pal.PalHUDService:ShowCommonUI",
        "shared-state test hooks only ShowCommonUI")
    shared_ui_callbacks[#shared_ui_callbacks + 1] = pre_callback
end
_G.RegisterLoadMapPreHook = function(callback)
    shared_pre_callbacks[#shared_pre_callbacks + 1] = callback
end
_G.RegisterLoadMapPostHook = nil

dofile(main_script)
assert_equal(#shared_ui_callbacks, 1,
    "first load registers UI callback once when LoadMapPost is missing")
assert_equal(#shared_pre_callbacks, 0,
    "first load does not register LoadMapPre when LoadMapPost is missing")
assert_equal(#shared_post_callbacks, 0,
    "first load has zero LoadMapPost callbacks when API is missing")

-- Supply LoadMapPostHook in the same Lua state and re-run main.lua.
_G.RegisterLoadMapPostHook = function(callback)
    shared_post_callbacks[#shared_post_callbacks + 1] = callback
end

dofile(main_script)
assert_equal(#shared_ui_callbacks, 1,
    "second load does not duplicate ShowCommonUI callback")
assert_equal(#shared_post_callbacks, 1,
    "second load registers missing LoadMapPost callback once")
assert_equal(#shared_pre_callbacks, 1,
    "second load registers missing LoadMapPre callback once")

-- Third load in the same state does not duplicate any hook.
dofile(main_script)
assert_equal(#shared_ui_callbacks, 1,
    "third load keeps ShowCommonUI callback count at 1")
assert_equal(#shared_post_callbacks, 1,
    "third load keeps LoadMapPost callback count at 1")
assert_equal(#shared_pre_callbacks, 1,
    "third load keeps LoadMapPre callback count at 1")

local shared_get_reads = 0
local shared_can_fast_travel_writes = 0
local shared_backing = {
    CanFastTravel = false,
    ForRespawn = false,
    IsValid = function() return true end,
    GetFullName = function()
        return "PalHUDDispatchParameter_WorldMap /Engine/Transient.SharedGate"
    end,
}
local shared_world_map = setmetatable({}, {
    __index = shared_backing,
    __newindex = function(_, key, value)
        if key == "CanFastTravel" then
            shared_can_fast_travel_writes = shared_can_fast_travel_writes + 1
        end
        shared_backing[key] = value
    end,
})
local shared_wrapped_param = {
    get = function()
        shared_get_reads = shared_get_reads + 1
        return shared_world_map
    end,
}

-- Trigger Pre and invoke all historically registered UI callbacks.
local static_calls_before_shared_pre = static_find_object_calls
for _, pre_cb in ipairs(shared_pre_callbacks) do
    pre_cb()
end
for _, ui_cb in ipairs(shared_ui_callbacks) do
    ui_cb(nil, nil, shared_wrapped_param)
end
assert_equal(shared_get_reads, 0,
    "supplemental LoadMapPre blocks all registered UI callbacks from reading parameter")
assert_equal(shared_can_fast_travel_writes, 0,
    "supplemental LoadMapPre blocks all registered UI callbacks from writing CanFastTravel")
assert_equal(shared_backing.CanFastTravel, false,
    "CanFastTravel remains false while gated by supplemental LoadMapPre")
assert_equal(static_find_object_calls, static_calls_before_shared_pre,
    "supplemental LoadMapPre never calls StaticFindObject")

-- Trigger Post and invoke all historically registered UI callbacks.
for _, post_cb in ipairs(shared_post_callbacks) do
    post_cb()
end
for _, ui_cb in ipairs(shared_ui_callbacks) do
    ui_cb(nil, nil, shared_wrapped_param)
end
assert_equal(shared_get_reads, 1,
    "supplemental LoadMapPost allows exactly 1 parameter read")
assert_equal(shared_can_fast_travel_writes, 1,
    "supplemental LoadMapPost allows exactly 1 CanFastTravel write")
assert_equal(shared_backing.CanFastTravel, true,
    "supplemental LoadMapPost restores CanFastTravel = true")

-- Scenario 7: If LoadMapPost succeeded and LoadMapPre failed on load 1, load 2 only retries LoadMapPre.
reset_runtime_state()
local retry_ui_callbacks = {}
local retry_post_callbacks = {}
local retry_pre_callbacks = {}
local fail_pre_once = true

_G.RegisterHook = function(_, pre_callback)
    retry_ui_callbacks[#retry_ui_callbacks + 1] = pre_callback
end
_G.RegisterLoadMapPostHook = function(callback)
    retry_post_callbacks[#retry_post_callbacks + 1] = callback
end
_G.RegisterLoadMapPreHook = function(callback)
    if fail_pre_once then
        fail_pre_once = false
        error("transient LoadMapPre registration failure")
    end
    retry_pre_callbacks[#retry_pre_callbacks + 1] = callback
end

dofile(main_script)
assert_equal(#retry_ui_callbacks, 1, "retry scenario registers UI once")
assert_equal(#retry_post_callbacks, 1, "retry scenario registers Post once")
assert_equal(#retry_pre_callbacks, 0, "retry scenario records failed Pre")

dofile(main_script)
assert_equal(#retry_ui_callbacks, 1, "retry load does not duplicate UI hook")
assert_equal(#retry_post_callbacks, 1, "retry load does not duplicate Post hook")
assert_equal(#retry_pre_callbacks, 1, "retry load registers missing Pre hook once")

retry_pre_callbacks[1]()
local retry_gated_map = make_world_map_parameter()
retry_ui_callbacks[1](nil, nil, wrap_param(retry_gated_map))
assert_equal(retry_gated_map.CanFastTravel, false,
    "retried LoadMapPre gates existing UI callback")
retry_post_callbacks[1]()
retry_ui_callbacks[1](nil, nil, wrap_param(retry_gated_map))
assert_equal(retry_gated_map.CanFastTravel, true,
    "existing LoadMapPost re-opens gate after retried LoadMapPre")

-- Scenario 8: Forwarding wrapper around RegisterHook with late-available LoadMapPost
-- in the same _G must not duplicate hooks or break the shared gate.
reset_runtime_state()
local wrapped_ui_callbacks = {}
local wrapped_pre_callbacks = {}
local wrapped_post_callbacks = {}

_G.RegisterHook = function(path, pre_callback)
    assert_equal(path, "/Script/Pal.PalHUDService:ShowCommonUI",
        "forwarding wrapper test hooks only ShowCommonUI")
    wrapped_ui_callbacks[#wrapped_ui_callbacks + 1] = pre_callback
end
_G.RegisterLoadMapPreHook = function(callback)
    wrapped_pre_callbacks[#wrapped_pre_callbacks + 1] = callback
end
_G.RegisterLoadMapPostHook = nil

dofile(main_script)
assert_equal(#wrapped_ui_callbacks, 1, "case A first load registers UI once")
assert_equal(#wrapped_pre_callbacks, 0, "case A first load skips Pre without Post")
assert_equal(#wrapped_post_callbacks, 0, "case A first load has zero Post callbacks")

local old_register_hook_a = _G.RegisterHook
_G.RegisterHook = function(...)
    return old_register_hook_a(...)
end
_G.RegisterLoadMapPostHook = function(callback)
    wrapped_post_callbacks[#wrapped_post_callbacks + 1] = callback
end

dofile(main_script)
assert_equal(#wrapped_ui_callbacks, 1,
    "case A wrapped RegisterHook reload does not duplicate UI hook")
assert_equal(#wrapped_pre_callbacks, 1,
    "case A wrapped RegisterHook reload registers missing Pre hook once")
assert_equal(#wrapped_post_callbacks, 1,
    "case A wrapped RegisterHook reload registers missing Post hook once")

local case_a_reads = 0
local case_a_writes = 0
local case_a_backing = {
    CanFastTravel = false,
    ForRespawn = false,
    IsValid = function() return true end,
    GetFullName = function()
        return "PalHUDDispatchParameter_WorldMap /Engine/Transient.CaseA"
    end,
}
local case_a_map = setmetatable({}, {
    __index = case_a_backing,
    __newindex = function(_, key, value)
        if key == "CanFastTravel" then
            case_a_writes = case_a_writes + 1
        end
        case_a_backing[key] = value
    end,
})
local case_a_param = {
    get = function()
        case_a_reads = case_a_reads + 1
        return case_a_map
    end,
}

local static_calls_before_case_a_pre = static_find_object_calls
for _, pre_cb in ipairs(wrapped_pre_callbacks) do
    pre_cb()
end
for _, ui_cb in ipairs(wrapped_ui_callbacks) do
    ui_cb(nil, nil, case_a_param)
end
assert_equal(case_a_reads, 0, "case A Pre blocks all UI parameter reads")
assert_equal(case_a_writes, 0, "case A Pre blocks all CanFastTravel writes")
assert_equal(case_a_backing.CanFastTravel, false,
    "case A CanFastTravel remains false during Pre")
assert_equal(static_find_object_calls, static_calls_before_case_a_pre,
    "case A Pre never calls StaticFindObject")

for _, post_cb in ipairs(wrapped_post_callbacks) do
    post_cb()
end
for _, ui_cb in ipairs(wrapped_ui_callbacks) do
    ui_cb(nil, nil, case_a_param)
end
assert_equal(case_a_reads, 1, "case A Post permits exactly 1 parameter read")
assert_equal(case_a_writes, 1, "case A Post permits exactly 1 CanFastTravel write")
assert_equal(case_a_backing.CanFastTravel, true,
    "case A Post restores CanFastTravel = true")

-- Scenario 9: Reloading after wrapping hook APIs during an active LoadMapPre must not
-- reset worldReady to true or duplicate any hook registrations.
reset_runtime_state()
local mid_ui_callbacks = {}
local mid_pre_callbacks = {}
local mid_post_callbacks = {}

_G.RegisterHook = function(path, pre_callback)
    assert_equal(path, "/Script/Pal.PalHUDService:ShowCommonUI",
        "mid-transition reload test hooks only ShowCommonUI")
    mid_ui_callbacks[#mid_ui_callbacks + 1] = pre_callback
end
_G.RegisterLoadMapPreHook = function(callback)
    mid_pre_callbacks[#mid_pre_callbacks + 1] = callback
end
_G.RegisterLoadMapPostHook = function(callback)
    mid_post_callbacks[#mid_post_callbacks + 1] = callback
end

dofile(main_script)
assert_equal(#mid_ui_callbacks, 1, "case B initial load registers UI once")
assert_equal(#mid_pre_callbacks, 1, "case B initial load registers Pre once")
assert_equal(#mid_post_callbacks, 1, "case B initial load registers Post once")

for _, pre_cb in ipairs(mid_pre_callbacks) do
    pre_cb()
end

local old_register_hook_b = _G.RegisterHook
local old_register_pre_b = _G.RegisterLoadMapPreHook
local old_register_post_b = _G.RegisterLoadMapPostHook
_G.RegisterHook = function(...)
    return old_register_hook_b(...)
end
_G.RegisterLoadMapPreHook = function(...)
    return old_register_pre_b(...)
end
_G.RegisterLoadMapPostHook = function(...)
    return old_register_post_b(...)
end

dofile(main_script)
assert_equal(#mid_ui_callbacks, 1,
    "case B mid-transition wrapped reload keeps UI count at 1")
assert_equal(#mid_pre_callbacks, 1,
    "case B mid-transition wrapped reload keeps Pre count at 1")
assert_equal(#mid_post_callbacks, 1,
    "case B mid-transition wrapped reload keeps Post count at 1")

local case_b_reads = 0
local case_b_writes = 0
local case_b_backing = {
    CanFastTravel = false,
    ForRespawn = false,
    IsValid = function() return true end,
    GetFullName = function()
        return "PalHUDDispatchParameter_WorldMap /Engine/Transient.CaseB"
    end,
}
local case_b_map = setmetatable({}, {
    __index = case_b_backing,
    __newindex = function(_, key, value)
        if key == "CanFastTravel" then
            case_b_writes = case_b_writes + 1
        end
        case_b_backing[key] = value
    end,
})
local case_b_param = {
    get = function()
        case_b_reads = case_b_reads + 1
        return case_b_map
    end,
}

local static_calls_before_case_b_pre = static_find_object_calls
for _, ui_cb in ipairs(mid_ui_callbacks) do
    ui_cb(nil, nil, case_b_param)
end
assert_equal(case_b_reads, 0,
    "case B mid-transition wrapped reload keeps gate closed before Post (0 reads)")
assert_equal(case_b_writes, 0,
    "case B mid-transition wrapped reload keeps gate closed before Post (0 writes)")
assert_equal(case_b_backing.CanFastTravel, false,
    "case B CanFastTravel remains false before Post")
assert_equal(static_find_object_calls, static_calls_before_case_b_pre,
    "case B mid-transition wrapped reload never calls StaticFindObject before Post")

for _, post_cb in ipairs(mid_post_callbacks) do
    post_cb()
end
for _, ui_cb in ipairs(mid_ui_callbacks) do
    ui_cb(nil, nil, case_b_param)
end
assert_equal(case_b_reads, 1, "case B Post permits exactly 1 parameter read")
assert_equal(case_b_writes, 1, "case B Post permits exactly 1 CanFastTravel write")
assert_equal(case_b_backing.CanFastTravel, true,
    "case B Post restores CanFastTravel = true")

-- Scenario 10: Paired LoadMap hook safety in isolated environments.
reset_runtime_state()
local failed_post_show_hook = nil
local failed_post_pre_calls = 0
_G.RegisterHook = function(_, pre_callback)
    failed_post_show_hook = pre_callback
end
_G.RegisterLoadMapPostHook = function()
    error("RegisterLoadMapPostHook failed")
end
_G.RegisterLoadMapPreHook = function()
    failed_post_pre_calls = failed_post_pre_calls + 1
end

dofile(main_script)
assert_equal(failed_post_pre_calls, 0,
    "LoadMapPre is not registered when LoadMapPost registration fails")
local fallback_map_1 = make_world_map_parameter()
failed_post_show_hook(nil, nil, wrap_param(fallback_map_1))
assert_equal(fallback_map_1.CanFastTravel, true,
    "ordinary world map still works when LoadMapPost registration fails")

reset_runtime_state()
local missing_post_show_hook = nil
local missing_post_pre_calls = 0
_G.RegisterHook = function(_, pre_callback)
    missing_post_show_hook = pre_callback
end
_G.RegisterLoadMapPostHook = nil
_G.RegisterLoadMapPreHook = function()
    missing_post_pre_calls = missing_post_pre_calls + 1
end

dofile(main_script)
assert_equal(missing_post_pre_calls, 0,
    "LoadMapPre is not registered when LoadMapPost API is unavailable")
local fallback_map_2 = make_world_map_parameter()
missing_post_show_hook(nil, nil, wrap_param(fallback_map_2))
assert_equal(fallback_map_2.CanFastTravel, true,
    "ordinary world map still works when LoadMapPost API is unavailable")

-- Scenario 11: Native stage and player-matching gate, hudService fallback, independent isolation, and recovery.
reset_runtime_state()
local gate_show_hook = nil
_G.RegisterHook = function(path, pre_callback)
    assert_equal(path, "/Script/Pal.PalHUDService:ShowCommonUI",
        "native gate test hooks only ShowCommonUI")
    gate_show_hook = pre_callback
end
_G.RegisterLoadMapPostHook = function() end
_G.RegisterLoadMapPreHook = function() end

dofile(main_script)
assert_equal(type(gate_show_hook), "function", "native gate scenario registered ShowCommonUI")

-- 11.1 Overworld normal: IsInStage() == false and IsInPlayerMatching() == false -> CanFastTravel = true.
local overworld_ps = make_player_state({
    IsInStage = function() return false end,
    IsInPlayerMatching = function() return false end,
})
install_static_find_object(function()
    return make_pal_utility(overworld_ps)
end)
local overworld_map = make_world_map_parameter()
local calls_before_overworld = static_find_object_calls
gate_show_hook(nil, nil, wrap_param(overworld_map))
assert_equal(overworld_map.CanFastTravel, true,
    "overworld player (not in stage, not matching) enables CanFastTravel")
assert_equal(static_find_object_calls, calls_before_overworld + 1,
    "opening ordinary world map queries Default__PalUtility once")

-- 11.2 In stage (boss/dungeon/arena): IsInStage() == true, IsInPlayerMatching() == false -> CanFastTravel stays false.
local in_stage_ps = make_player_state({
    IsInStage = function() return true end,
    IsInPlayerMatching = function() return false end,
})
install_static_find_object(function()
    return make_pal_utility(in_stage_ps)
end)
local stage_map = make_world_map_parameter()
gate_show_hook(nil, nil, wrap_param(stage_map))
assert_equal(stage_map.CanFastTravel, false,
    "player inside a stage keeps CanFastTravel false")

-- 11.3 In player matching queue: IsInStage() == false, IsInPlayerMatching() == true -> CanFastTravel stays false.
local matching_ps = make_player_state({
    IsInStage = function() return false end,
    IsInPlayerMatching = function() return true end,
})
install_static_find_object(function()
    return make_pal_utility(matching_ps)
end)
local matching_map = make_world_map_parameter()
gate_show_hook(nil, nil, wrap_param(matching_map))
assert_equal(matching_map.CanFastTravel, false,
    "player in player-matching queue keeps CanFastTravel false")

-- 11.4 Both IsInStage() == true and IsInPlayerMatching() == true -> CanFastTravel stays false.
local both_ps = make_player_state({
    IsInStage = function() return true end,
    IsInPlayerMatching = function() return true end,
})
install_static_find_object(function()
    return make_pal_utility(both_ps)
end)
local both_map = make_world_map_parameter()
gate_show_hook(nil, nil, wrap_param(both_map))
assert_equal(both_map.CanFastTravel, false,
    "player both in stage and matching keeps CanFastTravel false")

-- 11.5 Fallback to hudService (wrapped and direct) when GetLocalPlayerState(param) returns invalid or throws.
local wrapped_hud_service = { IsValid = function() return true end }
local fallback_queries = {}
install_static_find_object(function()
    return make_pal_utility(function(world_context)
        fallback_queries[#fallback_queries + 1] = world_context
        if world_context == wrapped_hud_service then
            return in_stage_ps
        end
        return { IsValid = function() return false end }
    end)
end)
local fallback_wrapped_map = make_world_map_parameter()
gate_show_hook(wrap_param(wrapped_hud_service), nil, wrap_param(fallback_wrapped_map))
assert_equal(fallback_wrapped_map.CanFastTravel, false,
    "fallback to wrapped hudService detects IsInStage() == true and keeps CanFastTravel false")
assert_equal(#fallback_queries, 2,
    "fallback tries param first then wrapped hudService")
assert_equal(fallback_queries[1], fallback_wrapped_map,
    "first GetLocalPlayerState query uses world map param")
assert_equal(fallback_queries[2], wrapped_hud_service,
    "second GetLocalPlayerState query falls back to unwrapped hudService")

local direct_hud_service = { IsValid = function() return true end }
local direct_fallback_queries = {}
install_static_find_object(function()
    return make_pal_utility(function(world_context)
        direct_fallback_queries[#direct_fallback_queries + 1] = world_context
        if world_context == direct_hud_service then
            return in_stage_ps
        end
        error("GetLocalPlayerState(param) failed")
    end)
end)
local fallback_direct_map = make_world_map_parameter()
gate_show_hook(direct_hud_service, nil, wrap_param(fallback_direct_map))
assert_equal(fallback_direct_map.CanFastTravel, false,
    "fallback to direct hudService after param error detects IsInStage() == true")
assert_equal(#direct_fallback_queries, 2,
    "direct fallback tries param first then direct hudService")
assert_equal(direct_fallback_queries[2], direct_hud_service,
    "second GetLocalPlayerState query receives direct hudService")

-- 11.6 Independent fault isolation between IsInStage and IsInPlayerMatching.
install_static_find_object(function()
    return make_pal_utility(make_player_state({
        IsInStage = function() error("IsInStage unavailable") end,
        IsInPlayerMatching = function() return true end,
    }))
end)
local iso_map_1 = make_world_map_parameter()
gate_show_hook(nil, nil, wrap_param(iso_map_1))
assert_equal(iso_map_1.CanFastTravel, false,
    "throwing IsInStage still blocks when IsInPlayerMatching() == true")

install_static_find_object(function()
    return make_pal_utility(make_player_state({
        IsInStage = function() return true end,
        IsInPlayerMatching = function() error("IsInPlayerMatching unavailable") end,
    }))
end)
local iso_map_2 = make_world_map_parameter()
gate_show_hook(nil, nil, wrap_param(iso_map_2))
assert_equal(iso_map_2.CanFastTravel, false,
    "throwing IsInPlayerMatching still blocks when IsInStage() == true")

install_static_find_object(function()
    return make_pal_utility({
        IsValid = function() return true end,
        IsInPlayerMatching = function() return true end,
    })
end)
local iso_map_3 = make_world_map_parameter()
gate_show_hook(nil, nil, wrap_param(iso_map_3))
assert_equal(iso_map_3.CanFastTravel, false,
    "missing IsInStage still blocks when IsInPlayerMatching() == true")

install_static_find_object(function()
    return make_pal_utility({
        IsValid = function() return true end,
        IsInStage = function() return true end,
    })
end)
local iso_map_4 = make_world_map_parameter()
gate_show_hook(nil, nil, wrap_param(iso_map_4))
assert_equal(iso_map_4.CanFastTravel, false,
    "missing IsInPlayerMatching still blocks when IsInStage() == true")

-- 11.7 Leaving a stage or matching queue in the same session immediately restores CanFastTravel = true (no stale CDO cache).
local session_in_stage = true
local session_in_matching = false
local session_cdo_lookups = 0
local session_ps = make_player_state({
    IsInStage = function() return session_in_stage end,
    IsInPlayerMatching = function() return session_in_matching end,
})
install_static_find_object(function()
    session_cdo_lookups = session_cdo_lookups + 1
    return make_pal_utility(session_ps)
end)
local session_stage_map = make_world_map_parameter()
gate_show_hook(nil, nil, wrap_param(session_stage_map))
assert_equal(session_stage_map.CanFastTravel, false,
    "while inside stage, CanFastTravel remains false")
assert_equal(session_cdo_lookups, 1,
    "first ordinary world map open queries CDO once")

session_in_stage = false
local session_overworld_map = make_world_map_parameter()
gate_show_hook(nil, nil, wrap_param(session_overworld_map))
assert_equal(session_overworld_map.CanFastTravel, true,
    "after exiting stage in the same session, CanFastTravel immediately restores to true")
assert_equal(session_cdo_lookups, 2,
    "subsequent ordinary world map open performs fresh CDO lookup without stale caching")

session_in_matching = true
local session_matching_map = make_world_map_parameter()
gate_show_hook(nil, nil, wrap_param(session_matching_map))
assert_equal(session_matching_map.CanFastTravel, false,
    "entering player-matching queue in the same session blocks CanFastTravel")

session_in_matching = false
local session_post_matching_map = make_world_map_parameter()
gate_show_hook(nil, nil, wrap_param(session_post_matching_map))
assert_equal(session_post_matching_map.CanFastTravel, true,
    "leaving player-matching queue in the same session immediately restores CanFastTravel = true")
assert_equal(session_cdo_lookups, 4,
    "each ordinary world map open performs one fresh CDO lookup")

-- Scenario 12: Complete fail-open degradation matrix (never errors and falls back to CanFastTravel = true).
local function assert_fail_open(label, setup_fn, context)
    setup_fn()
    local map = make_world_map_parameter()
    gate_show_hook(context, nil, wrap_param(map))
    assert_equal(map.CanFastTravel, true, "fail-open: " .. label)
end

-- 12.1 StaticFindObject missing.
assert_fail_open("StaticFindObject missing", function()
    _G.StaticFindObject = nil
end)

-- 12.2 StaticFindObject throws.
assert_fail_open("StaticFindObject throws", function()
    install_static_find_object(function()
        error("StaticFindObject failed")
    end)
end)

-- 12.3 StaticFindObject returns nil.
assert_fail_open("StaticFindObject returns nil", function()
    install_static_find_object(function()
        return nil
    end)
end)

-- 12.4 StaticFindObject returns invalid object (IsValid() == false).
assert_fail_open("StaticFindObject returns invalid object", function()
    install_static_find_object(function()
        return { IsValid = function() return false end }
    end)
end)

-- 12.5 StaticFindObject returns object whose IsValid throws.
assert_fail_open("StaticFindObject returns object with throwing IsValid", function()
    install_static_find_object(function()
        return { IsValid = function() error("PalUtility IsValid failed") end }
    end)
end)

-- 12.6 GetLocalPlayerState throws.
assert_fail_open("GetLocalPlayerState throws", function()
    install_static_find_object(function()
        return make_pal_utility(function()
            error("GetLocalPlayerState failed")
        end)
    end)
end)

-- 12.7 GetLocalPlayerState returns nil.
assert_fail_open("GetLocalPlayerState returns nil", function()
    install_static_find_object(function()
        return make_pal_utility(function()
            return nil
        end)
    end)
end)

-- 12.8 GetLocalPlayerState returns invalid object (IsValid() == false).
assert_fail_open("GetLocalPlayerState returns invalid object", function()
    install_static_find_object(function()
        return make_pal_utility(function()
            return { IsValid = function() return false end }
        end)
    end)
end)

-- 12.9 PlayerState missing both IsInStage and IsInPlayerMatching.
assert_fail_open("IsInStage and IsInPlayerMatching missing", function()
    install_static_find_object(function()
        return make_pal_utility({
            IsValid = function() return true end,
        })
    end)
end)

-- 12.10 Both IsInStage and IsInPlayerMatching throw.
assert_fail_open("IsInStage and IsInPlayerMatching both throw", function()
    install_static_find_object(function()
        return make_pal_utility(make_player_state({
            IsInStage = function() error("IsInStage error") end,
            IsInPlayerMatching = function() error("IsInPlayerMatching error") end,
        }))
    end)
end)

-- 12.11 IsInStage and IsInPlayerMatching return non-boolean truthy/nil values (1, "true", nil, 0).
assert_fail_open("IsInStage returns 1 and IsInPlayerMatching returns \"true\"", function()
    install_static_find_object(function()
        return make_pal_utility(make_player_state({
            IsInStage = function() return 1 end,
            IsInPlayerMatching = function() return "true" end,
        }))
    end)
end)

assert_fail_open("IsInStage returns nil and IsInPlayerMatching returns 0", function()
    install_static_find_object(function()
        return make_pal_utility(make_player_state({
            IsInStage = function() return nil end,
            IsInPlayerMatching = function() return 0 end,
        }))
    end)
end)

-- 12.12 Throwing context when falling back to hudService still fails open safely.
assert_fail_open("throwing hudService context fallback fails open", function()
    install_static_find_object(function()
        return make_pal_utility(function()
            return nil
        end)
    end)
end, {
    get = function()
        error("hudService:get() failed")
    end,
})

-- Scenario 13: Each kind of failure is logged once, while healthy opens and respawn maps stay silent.
reset_runtime_state()
local original_print = print
local log_lines = {}
print = function(message)
    log_lines[#log_lines + 1] = tostring(message)
end
local function count_logs(text)
    local count = 0
    for _, line in ipairs(log_lines) do
        if line:find(text, 1, true) then
            count = count + 1
        end
    end
    return count
end
local function open_map_twice(make_map)
    for _ = 1, 2 do
        gate_show_hook(nil, nil, wrap_param(make_map()))
    end
end

local healthy_utility = make_pal_utility(make_player_state())
local current_utility = healthy_utility
install_static_find_object(function() return current_utility end)
dofile(main_script)
local script_version = assert(original_io_open(main_script, "rb")):read("*a"):match('VERSION = "([^"]+)"')
assert_equal(count_logs("[RemoteFastTravel] Loaded v" .. script_version), 1, "startup log includes the version")

open_map_twice(make_world_map_parameter)
open_map_twice(function() return make_world_map_parameter({ ForRespawn = true }) end)
assert_equal(count_logs("Warning"), 0, "healthy opens and respawn maps never warn")

open_map_twice(function() return make_world_map_parameter({ ForRespawn = 0 }) end)
assert_equal(count_logs("ForRespawn is not readable"), 1, "unreadable ForRespawn warns once")

open_map_twice(function() return throwing_write end)
assert_equal(count_logs("world map check failed"), 1, "throwing map check warns once")

open_map_twice(function()
    return setmetatable({
        ForRespawn = false,
        IsValid = function() return true end,
        GetFullName = function() return "PalHUDDispatchParameter_WorldMap /Engine/Transient.IgnoredWrite" end,
    }, { __newindex = function() end })
end)
assert_equal(count_logs("CanFastTravel did not take effect"), 1, "ignored write warns once")

current_utility = nil
open_map_twice(make_world_map_parameter)
assert_equal(count_logs("PalUtility unavailable"), 1, "missing PalUtility warns once")

current_utility = make_pal_utility(nil)
open_map_twice(make_world_map_parameter)
assert_equal(count_logs("local player state unavailable"), 1, "missing player state warns once")

current_utility = make_pal_utility({ IsValid = function() return true end })
open_map_twice(make_world_map_parameter)
assert_equal(count_logs("IsInStage check unavailable"), 1, "missing IsInStage warns once")
assert_equal(count_logs("IsInPlayerMatching check unavailable"), 1, "missing IsInPlayerMatching warns once")
assert_equal(count_logs("Warning"), 7, "every problem is reported exactly once")
print = original_print

-- End-of-suite cumulative assertions proving zero config/FindAllOf and strict StaticFindObject scope.
assert_equal(config_open_calls, 0, "entire suite never reads config.json")
assert_equal(find_all_of_calls, 0, "entire suite never calls FindAllOf")
assert_equal(unexpected_static_find_object_calls, 0,
    "entire suite never queries StaticFindObject outside Default__PalUtility")
assert(static_find_object_calls > 0,
    "entire suite exercised StaticFindObject against Default__PalUtility")

io.open = original_io_open
reset_runtime_state()

print("RemoteFastTravel lifecycle tests passed")
