local _, T = ...

local owner, appliedGroup
local groupNames = {"Primary", "Secondary"}
local waiting = "Waiting for WoW to report your active talent group."

local function currentGroup()
    local read = C_SpecializationInfo and C_SpecializationInfo.GetActiveSpecGroup
    if read then
        local ok, group = pcall(read)
        if ok and (group == 1 or group == 2) then return group end
    end
end

local function copy(value)
    if type(value) ~= "table" then return value end
    local result = {}
    for key, entry in pairs(value) do result[key] = copy(entry) end
    return result
end

-- Seed both talent groups from the same shared setup before either can be edited.
-- The character owns these copies; hardware inputs remain in the account preset.
local function initGroups()
    local ch = T.char
    ch.specBindings = ch.specBindings or {}
    for group = 1, 2 do
        local store = ch.specBindings[group] or {}
        ch.specBindings[group] = store
        store.keys = store.keys or {}
        store.thumbExtras = store.thumbExtras or {}
        for _, id in ipairs(T.profiles) do
            if not store.keys[id] then
                store.keys[id] = copy(T.db[id].binds)
                store.thumbExtras[id] = copy(T.db[id].thumbMenuExtras)
            end
        end
        if not store.snapFlex then store.snapFlex = copy(ch.snapFlex or {}) end
    end
end

function T.ActiveSpecBindingStore()
    if owner == T.char and appliedGroup and T.char.specBindingsEnabled then
        return T.char.specBindings[appliedGroup]
    end
end

function T.SpecBindingLabel()
    if T.ActiveSpecBindingStore() then return groupNames[appliedGroup] end
end

-- Shared bindings are a safe display fallback during login, but saving through
-- that fallback would leak a character edit into the account's shared preset.
function T.SpecBindingEditError()
    if not T.char or not T.char.specBindingsEnabled then return end
    local group = currentGroup()
    if not group then return waiting end
    if not T.ActiveSpecBindingStore() or group ~= appliedGroup then
        return "Wait for Tartarus Deck to apply your current talent group's bindings before editing."
    end
end

local function switchGroup(group, initializing)
    local previousGroup = appliedGroup
    appliedGroup = group
    if not initializing then
        local ok, err = T.SyncBindingOverrides()
        if not ok then
            appliedGroup = previousGroup
            return nil, err
        end
        T.Refresh()
    end
    return true, true
end

-- Called after the login preset is parked at "off" and whenever talents change.
-- During combat the installed secure binding buttons must keep the same source.
-- PLAYER_REGEN_ENABLED queries WoW again, so rapid switches resolve to the last group.
function T.SyncSpecBindings(initializing)
    if owner ~= T.char then owner, appliedGroup = T.char, nil end
    if not T.char or not T.char.specBindingsEnabled or InCombatLockdown() then return true, false end
    local group = currentGroup()
    if not group then return nil, waiting end
    if group == appliedGroup then return true, false end
    initGroups()
    return switchGroup(group, initializing)
end

function T.SetSpecBindingsEnabled(on)
    if InCombatLockdown() then return nil, "Change talent-group bindings after combat." end
    local ch = T.char
    if owner ~= ch then owner, appliedGroup = ch, nil end
    if on and ch.specBindingsEnabled then return T.SyncSpecBindings() end
    if not on and not ch.specBindingsEnabled then return true end
    local group
    local oldStores = ch.specBindings
    if on then
        group = currentGroup()
        if not group then return nil, waiting end
        initGroups()
    end
    local oldMode = ch.specBindingsEnabled
    ch.specBindingsEnabled = on or nil
    local ok, err = switchGroup(group)
    if not ok then ch.specBindingsEnabled, ch.specBindings = oldMode, oldStores end
    return ok, err
end
