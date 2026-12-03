local _, T = ...

local characterFields = {
    "layout","bars","second","nativeZones","gridShapes","clusterLayout","nativePositions","fourZoneStarter","zoneSelection",
    "zoneRowGap","position","utilityPositions","buttonEdits","mouseGroups","mouseRootFactors","mouseColumns","dynamic",
    "simpleBorders","panelBorder","clusterBorders","borderStyle","activeBorderPalette","restingBorderPalette","fantasyCornerSize",
    "activeZoneBorders","activeZoneBorderWidths","activeZoneBorderGaps","panelTitles","titleGap","titlePosition","typography",
    "hideUnused","showUnplaced","hideNativeMouse","hideNativePrefixes","hideMouseHotkeys","hideMouseMacros","hideMouseDiagramLabels",
    "hideReminderPrefixes","showReminderTitles","linkPanelSizes","snapReminders","dragReminderGroups","snapPanels","snapButtons",
    "snapButtonGrid","dragButtonGroups","stickCircle","circleAtRest","circleColour","circleDialOpacity","circleTheme",
    "hideCircleLabels","hideCircleRays","circleResponse","circleBorder","circleAnimation",
}
local visualFields = {"left","keyLabels","numberOffset","showFingers","showModifierNames","fingers","thumbPanel",
    "separatePadLayers","watches","watchSlots","thumbIcons"}
local inputFields = {"inputs","move","pad","padWays","padLayers"}

local function copy(value)
    if type(value) ~= "table" then return value end
    local result = {}
    for k, v in pairs(value) do result[k] = copy(v) end
    return result
end

local function fields(from, keys)
    local into = {}
    for _, key in ipairs(keys) do into[key] = copy(from[key]) end
    return into
end

local function capture(id, bindings)
    local p = T.db[id]
    local s = {version=1, preset=id, panels=fields(T.char, characterFields), display=fields(p, visualFields)}
    if bindings then
        s.bindings = fields(p, inputFields)
        s.bindings.binds = copy(T.KeyBindings(id, p))
        local snap = T.SpecSnapBindings()
        s.snap = copy(snap and snap[id])
        s.bindings.thumbMenuExtras = copy(T.SpecThumbExtras(id, p))
    end
    return s
end

local function apply(s, preserveActions)
    -- Arrangement undo and open editors refer to the actual working tables.
    -- Keep those references until WoW accepts the new bindings and HUD.
    local changes = {}
    local function replace(target, key, value)
        if target[key] == value then return end
        changes[#changes+1] = {target, key, target[key]}
        target[key] = copy(value)
    end
    local p = T.db[s.preset]
    for _, key in ipairs(characterFields) do replace(T.char, key, s.panels[key]) end
    for _, key in ipairs(visualFields) do replace(p, key, s.display[key]) end
    if s.bindings then
        for _, key in ipairs(inputFields) do
            local value = s.bindings[key]
            if key == "padLayers" and value == nil then value = {} end
            replace(p, key, value)
        end
        if not preserveActions then
            local binds = T.KeyBindings(s.preset, p)
            for _, layer in ipairs(T.layers) do
                replace(binds, layer, s.bindings.binds[layer] or {})
            end
            local snap = T.SpecSnapBindings(s.snap ~= nil)
            if snap then replace(snap, s.preset, s.snap) end
            local extras = T.SpecThumbExtras(s.preset, p, s.bindings.thumbMenuExtras ~= nil)
            if extras then
                local saved = s.bindings.thumbMenuExtras or {}
                for key in pairs(extras) do if saved[key] == nil then replace(extras, key, nil) end end
                for key, command in pairs(saved) do replace(extras, key, command) end
            end
        end
    end
    return function()
        for i = #changes, 1, -1 do
            local change = changes[i]
            change[1][change[2]] = change[3]
        end
    end
end

local function ready()
    if InCombatLockdown() then return nil, "Finish combat before changing layouts." end
    if T.editingBlizzard then return nil, "Save and close WoW Edit Mode first." end
    return true
end

local function library()
    return T.char.savedLayouts or {}
end

function T.SavedLayoutNames()
    local result = {}
    for name in pairs(library()) do
        if type(name) == "string" then result[#result+1] = name end
    end
    table.sort(result)
    return result
end

function T.GetSavedLayout(name)
    local s = library()[name]
    if s == nil then return end
    if type(s) ~= "table" or s.version ~= 1 or not T.profileLabels[s.preset] or type(T.db[s.preset]) ~= "table"
        or type(s.panels) ~= "table" or type(s.display) ~= "table" then
        return nil, "This saved layout is unavailable."
    end
    local b = s.bindings
    if b ~= nil then
        if type(b) ~= "table" or type(b.binds) ~= "table" or type(b.inputs) ~= "table"
            or (b.padLayers ~= nil and type(b.padLayers) ~= "table")
            or (b.thumbMenuExtras ~= nil and type(b.thumbMenuExtras) ~= "table") then
            return nil, "This layout has incomplete binding data."
        end
        for _, layer in ipairs(T.layers) do
            if b.binds[layer] ~= nil and type(b.binds[layer]) ~= "table" then
                return nil, "This layout has incomplete binding data."
            end
        end
    end
    return s
end

local function layoutName(name)
    name = type(name) == "string" and name:match("^%s*(.-)%s*$")
    if not name or name == "" or name:find("[%c|]") or select(2,name:gsub("[^\128-\191]","")) > 60 then
        return nil, "Enter a layout name of up to 60 characters."
    end
    return name
end

function T.SaveNamedLayout(name, includeHUD, bindings, update)
    local ok, err = ready()
    if not ok then return nil, err end
    if bindings and T.SpecBindingEditError then
        err = T.SpecBindingEditError()
        if err then return nil, err end
    end
    local id = T.char.active
    if not T.db[id] then return nil, "Choose a binding preset before saving a layout." end
    name, err = layoutName(name)
    if not name then return nil, err end
    local old = library()[name]
    if (not not update) ~= (old ~= nil) then
        return nil, update and "Select an existing layout to update." or "That name is already in use."
    end
    if update and not T.GetSavedLayout(name) then return nil, "This saved layout is unavailable." end
    if update and old.preset ~= id then
        return nil, "Switch to the layout's binding preset before updating it, or save a new layout."
    end
    local snapshot = capture(id, bindings)
    if includeHUD then
        snapshot.hud, err = T.CaptureSavedHUD()
        if not snapshot.hud then return nil, err end
        if old and old.hud then snapshot.hud.ownedName = old.hud.ownedName end
    end
    T.char.savedLayouts = library()
    T.char.savedLayouts[name] = snapshot
    T.char.currentLayout = name
    return name
end

local function activate(name, s, includeHUD, quiet, duplicate, presetDefault)
    -- Preset defaults restore the physical inputs and layout. A character's
    -- talent-group actions survive switching to another keypad preset and back.
    local preserveActions = presetDefault and T.char.specBindingsEnabled
    if s.bindings and not preserveActions and T.SpecBindingEditError then
        local err = T.SpecBindingEditError()
        if err then return nil, err end
    end
    local restoreHUD
    if includeHUD ~= false and s.hud then
        local planned, err
        planned, restoreHUD, err = pcall(T.PlanSavedHUD, s.hud, duplicate and name or nil)
        if not planned then return nil, tostring(restoreHUD) end
        if not restoreHUD then return nil, err or "WoW could not prepare this HUD layout." end
    end
    local oldPreset, oldAlternate = T.char.active, T.char.alternate
    T.ReleaseNative()
    local rollback = apply(s, preserveActions)
    local ok, err = T.Select(s.preset, quiet or duplicate, true)
    if not ok then
        rollback()
        T.Refresh()
        return nil, err or "Could not apply this binding preset."
    end
    local warning
    if restoreHUD then
        local restored, rawName = pcall(restoreHUD)
        if duplicate and (not restored or type(rawName) ~= "string" or rawName == "") then
            -- No library entry or Synapse request is committed until WoW activates the new HUD.
            T.ReleaseNative()
            rollback()
            local reverted, reason = T.Select(oldPreset, true, true)
            T.char.alternate = oldAlternate
            if not reverted then return nil, reason or "WoW could not restore the previous preset." end
            return nil, not restored and tostring(rawName) or "WoW could not activate the copied HUD."
        end
        if not restored then
            warning = "Deck panels loaded. "..tostring(rawName)
        elseif type(rawName) == "string" and (duplicate or s.hud.ownedName) then
            s.hud.name, s.hud.ownedName = rawName, rawName
            s.hud.layoutType = Enum.EditModeLayoutType.Character
        end
    end
    if duplicate then
        T.char.savedLayouts[name] = s
        if oldPreset ~= s.preset then T.RequestSynapsePreset(s.preset) end
    end
    T.char.autoArrangeUndo, T.char.rowGapUndo, T.char.arrangementUndo = nil, nil, nil
    T.ClearZoneHistory()
    T.char.currentLayout = name
    return name, warning
end

function T.LoadNamedLayout(name, includeHUD, quiet, presetDefault)
    local ok, err = ready()
    if not ok then return nil, err end
    local s, reason = T.GetSavedLayout(name)
    if not s then return nil, reason or "Select a saved layout." end
    return activate(name, s, includeHUD, quiet, false, presetDefault)
end

function T.DuplicateNamedLayout(sourceName, name)
    local ok, err = ready()
    if not ok then return nil, err end
    local source, reason = T.GetSavedLayout(sourceName)
    if not source then return nil, reason or "Select a saved layout." end
    name, err = layoutName(name)
    if not name then return nil, err end
    if library()[name] then return nil, "That name is already in use." end
    local duplicate = copy(source)
    if not duplicate.hud then
        duplicate.hud, err = T.CaptureSavedHUD()
        if not duplicate.hud then return nil, err or "WoW could not capture the current HUD." end
    end
    return activate(name, duplicate, true, true, true)
end

function T.DeleteNamedLayout(name)
    local ok, err = ready()
    if not ok then return nil, err end
    if library()[name] == nil then return nil, "Select a saved layout." end
    for preset, linked in pairs(T.char.presetLayouts or {}) do
        if linked == name then T.char.presetLayouts[preset] = nil end
    end
    if T.char.currentLayout == name then T.char.currentLayout = nil end
    T.char.savedLayouts[name] = nil
    return true
end

function T.TogglePresetLayout(name)
    local ok, err = ready()
    if not ok then return nil, err end
    local saved, reason = T.GetSavedLayout(name)
    if not saved then return nil, reason or "Select a saved layout." end
    local defaults = T.char.presetLayouts or {}
    T.char.presetLayouts = defaults
    defaults[saved.preset] = defaults[saved.preset] ~= name and name or nil
    return true
end

function T.LoadPresetDefault(id, quiet)
    local name = T.char.presetLayouts and T.char.presetLayouts[id]
    if not name or not library()[name] then return end
    local loaded, message = T.LoadNamedLayout(name, true, quiet, true)
    if message then T.Say(message) end
    return loaded ~= nil
end
