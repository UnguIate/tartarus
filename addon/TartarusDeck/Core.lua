local _, T = ...

BINDING_HEADER_TARTARUSDECK = "Tartarus Deck"
BINDING_NAME_TARTARUSDECK_OPEN = "Open the Tartarus editor"
BINDING_NAME_TARTARUSDECK_SWAP = "Switch between the analog and last keyboard preset"
BINDING_NAME_TARTARUSDECK_WOW = "Select the analog preset"
BINDING_NAME_TARTARUSDECK_SWEETIE = "Select the ESDF preset"
BINDING_NAME_TARTARUSDECK_DPAD = "Select the WASD preset"
BINDING_NAME_TARTARUSDECK_OFF = "Use regular WoW bindings"

function T.Refresh()
    T.StopTraining()
    T.SyncStickProfile()
    if not InCombatLockdown() then
        T.BeginButtonLayout()
        T.PrepareCombatProfiles()
        local visible = T.char.bars and T.char.active ~= "off"
        local native = false
        if T.editingBlizzard or not visible then T.ReleaseNative() end
        if T.editingBlizzard then visible = T.PrepareEditPreviews(visible) end
        if visible then
            native = T.LayoutNative(T.editingBlizzard)
            if not native then T.BeginButtonLayout() end
            -- Start a fresh preview pass if native rendering stopped partway.
            if T.editingBlizzard and not native then T.PrepareEditPreviews(true) end
        end
        T.LayoutBars(visible and not native, T.editingBlizzard)
        T.LayoutThumbPanel(visible, T.editingBlizzard)
        T.LayoutWatches(visible and native and T.char.layout == "dynamic", T.editingBlizzard)
        T.LayoutDirectionCircle(visible)
        T.RefreshButtonVisibility()
        if T.editingBlizzard and visible then T.FinishEditPreviews() end
        T.LayoutActiveZone(visible and native, T.editingBlizzard)
        T.SyncArrangement()
    end
    T.UpdateProfileIndicator()
    T.UpdateEditor()
end

function T.ToggleBars()
    if InCombatLockdown() then T.Say("Change the action bars after combat."); return end
    T.char.bars = not T.char.bars
    T.Refresh()
end

function T.SetLayout(layout)
    if InCombatLockdown() then T.Say("Change the bar layout after combat."); return end
    if layout == "compact" then
        T.char.dynamic.mode, T.char.dynamic.static = "split", T.char.second or "Shift"
        layout = "dynamic"
    elseif layout == "dynamic" or layout == "focus" then layout = "dynamic"
    elseif layout ~= "native" and layout ~= "blizzard" then return end
    if layout == "blizzard" then
        T.char.bars = false
    else
        T.char.layout, T.char.bars = layout, true
    end
    T.Refresh()
end

function TartarusDeck_Command(message)
    if not T.char then return end
    local cmd = (message or ""):lower():match("^%s*(.-)%s*$")
    if cmd == "" or cmd == "open" then T.ToggleEditor()
    elseif cmd == "panels" or cmd == "zones" then T.OpenPanels()
    elseif cmd == "layouts" then
        if not InCombatLockdown() then T.char.editorTab = "Layouts"; T.OpenEditor(); T.UpdateEditor() end
    elseif cmd == "train" or cmd == "training" or cmd == "train hard" or cmd == "training hard"
        or cmd == "train panels" or cmd == "training panels" then
        -- Let the slash command's chat box release keyboard focus.
        local mode=cmd:match(" (%a+)$")
        C_Timer.After(0,function() T.StartTraining(mode) end)
    elseif cmd == "compass" then T.OpenCompass("display")
    elseif cmd == "stick" then T.OpenStickAngle()
    elseif cmd == "pair" then T.Say(T.StickAngle.Pair())
    elseif cmd == "unpair" then T.Say(T.StickAngle.Unpair())
    elseif cmd == "sync apply" then
        local sent, route = T.StickAngle.RequestProfile(T.char.active)
        if sent then
            T.Say(route == "saved" and "Live link unavailable. Close the AddOns window and check the three profile-link folders. A UI reload will send the saved request." or "Requested the selected Synapse profile.")
        elseif route == "failed" then
            T.Say("WoW could not save the profile request. Close the AddOns window and try again.")
        end
    elseif cmd == "sync" or cmd == "sync on" or cmd == "sync off" then
        if cmd ~= "sync" then T.StickAngle.Follow(cmd == "sync on") end
        T.Say(T.StickAngle.SyncStatus())
    elseif cmd == "swap" then
        local active = T.pending or T.char.active
        T.Select(active == "wow" and T.char.alternate or "wow")
    elseif cmd == "analog" or cmd == "analogue" then T.Select("wow")
    elseif cmd == "esdf" then T.Select("sweetie")
    elseif cmd == "wasd" or cmd == "dragon-default" then T.Select("dpad")
    elseif T.names[cmd] then T.Select(cmd)
    elseif cmd == "clean" or cmd == "clean on" or cmd == "clean off" then
        local enable = cmd == "clean on" or (cmd == "clean" and not T.char.cleanMode)
        if T.SetCleanMode(enable) then
            T.Say(enable and (TartarusDeckHD_Icon and "Clean Mode on with HD icons." or "Clean Mode on with game icons.") or "Clean Mode off.")
        end
    elseif cmd == "bars" then T.ToggleBars()
    elseif cmd == "move" then T.ToggleArrangement()
    elseif cmd == "native" or cmd == "compact" or cmd == "dynamic" or cmd == "focus" or cmd == "blizzard" then T.SetLayout(cmd)
    else T.Say("/tartarus train for guided practice, /tartarus train panels for highlights only, /tartarus train hard for delayed hints. /tartarus clean toggles Clean Mode. /tartarus panels opens the builder. /tartarus move arranges the bars. /tartarus compass opens compass styles. /tartarus stick opens calibration. Choose a preset with /tartarus analog, esdf, wasd or off.") end
end

SLASH_TARTARUSDECK1 = "/tartarus"
SLASH_TARTARUSDECK2 = "/tdeck"
SlashCmdList.TARTARUSDECK = TartarusDeck_Command

local events = CreateFrame("Frame")
local paintPending, layoutPending, bindingsPending
local stateEvents = {
    SPELL_UPDATE_USABLE="usability", ACTIONBAR_UPDATE_USABLE="usability", PET_BAR_UPDATE_USABLE="usability",
    ACTIONBAR_UPDATE_COOLDOWN="timers", SPELL_UPDATE_COOLDOWN="timers", PET_BAR_UPDATE_COOLDOWN="timers",
    SPELL_UPDATE_USES="timers", SPELL_UPDATE_CHARGES="timers",
}
local startAfterCombat, specPending, lastSpecError
local function syncSpec(initializing)
    if not T.char.specBindingsEnabled then lastSpecError = nil; return false end
    local ok, result = T.SyncSpecBindings(initializing)
    if not ok and result ~= lastSpecError then T.Say(result) end
    lastSpecError = not ok and result or nil
    return ok and result
end

local function schedule(reconfigure, mode)
    if reconfigure then layoutPending = true end
    mode = mode or "content"
    if paintPending then
        -- Content includes timers and usability; timers also refresh usability.
        if mode=="content" or paintPending=="usability" then paintPending=mode end
        return
    end
    paintPending=mode
    C_Timer.After(0, function()
        local paint=paintPending
        paintPending=nil
        if (layoutPending or specPending) and not InCombatLockdown() then
            local reconfigure, reconcileBindings = layoutPending, bindingsPending
            layoutPending, bindingsPending = false, false
            local refreshed
            if specPending then
                specPending = false
                refreshed = syncSpec()
            end
            -- A successful talent-group switch already installed bindings and
            -- rebuilt the panels. An unchanged group needs no protected work.
            if refreshed then return end
            if reconcileBindings then
                local ok, err = T.SyncBindingOverrides()
                if not ok then T.Say(err) end
            end
            if reconfigure then T.Refresh(); return end
        end
        local stateOnly=paint~="content" and paint
        T.PaintBars(stateOnly)
        T.PaintWatches(stateOnly)
        if paint=="content" then T.UpdateEditor() end
    end)
end

local function login()
    local freshAccount = not TartarusDeckDB or not next(TartarusDeckDB)
    TartarusDeckDB = TartarusDeckDB or {}
    TartarusDeckCharacter = TartarusDeckCharacter or {}
    T.db, T.char = TartarusDeckDB, TartarusDeckCharacter
    if freshAccount then T.db.followSynapse = false end
    T.InitProfiles(T.db)
    T.RefreshMenuCatalog()
    T.InitZones(T.char)
    if not T.names[T.char.active] then T.char.active = "off" end
    if T.char.alternate ~= "dpad" then T.char.alternate = "sweetie" end
    if not T.accent[T.char.second] or T.char.second == "Base" then T.char.second = "Shift" end
    if T.char.bars == nil then T.char.bars = true end
    T.InitPanelModes(T.char)
    if T.char.mouseColumns ~= 2 and T.char.mouseColumns ~= 3 and T.char.mouseColumns ~= 6 then T.char.mouseColumns = 4 end
    T.char.clusterLayout = T.char.clusterLayout or {}
    -- Earlier Clean Mode saves may have icons enabled but no compact row.
    -- Only try once, before the new zone preferences are first initialized.
    if T.char.cleanMode and not T.char.cleanRow and not T.char.cleanPanelBorder then
        T.ApplyCleanMode(true)
    end
    T.editingBlizzard = EditModeManagerFrame and EditModeManagerFrame:IsEditModeActive()
    local desired = T.names[T.char.resumePreset] and T.char.resumePreset or T.char.active
    T.char.resumePreset = nil
    T.char.active = "off"
    syncSpec(true)
    if InCombatLockdown() then
        startAfterCombat = true
        -- Reloading or logging out again during combat must retain the requested preset.
        T.char.resumePreset = desired
        T.pending, T.pendingQuiet = desired, true
        T.Say("Reloaded in combat. Regular WoW bindings are active until Deck can load its profiles after combat.")
    else
        T.StartProfileSwitches()
        T.Select(desired, true, true)
        T.InitMinimap()
    end
    if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
        local panel = CreateFrame("Frame")
        T.Text(panel,"GameFontNormalLarge","Tartarus Deck",18,20)
        T.Text(panel,"GameFontHighlight","Build keypad panels, edit bindings, or choose a movement profile.",18,55)
        T.Control(panel,"Open panel editor",18,86,170,30,function()
            if InCombatLockdown() then T.Say("Edit panels after combat."); return end
            HideUIPanel(SettingsPanel)
            T.OpenPanels()
        end)
        Settings.RegisterAddOnCategory(Settings.RegisterCanvasLayoutCategory(panel,"Tartarus Deck"))
    end
    if not T.char.introduced then
        T.Say("Click the keypad on the minimap or type /tartarus panels to build your layout.")
        T.char.introduced = true
    end
end

EventRegistry:RegisterCallback("EditMode.Enter", function()
    T.editingBlizzard = true
    T.CloseArrangement()
    T.CloseEditor()
    if T.char then T.Refresh() end
end)
EventRegistry:RegisterCallback("EditMode.Exit", function()
    T.editingBlizzard = false
    T.CloseEditPreviews()
    if T.char then schedule(true) end
end)

events:SetScript("OnEvent", function(_, event, arg)
    if event == "PLAYER_LOGIN" then login(); return end
    if not T.char then return end
    if event == "ACTIONBAR_SHOWGRID" or event == "ACTIONBAR_HIDEGRID" or event == "CURSOR_CHANGED" then
        T.RevealEmptySlots(event == "ACTIONBAR_SHOWGRID" or (GetCursorInfo and GetCursorInfo() ~= nil))
        return
    end
    if event == "PLAYER_REGEN_DISABLED" then
        T.CloseArrangement()
        T.CloseEditPreviews()
        T.CloseEditor()
        T.PaintWatches()
    elseif event == "PLAYER_REGEN_ENABLED" then
        specPending = false
        syncSpec()
        local starting = startAfterCombat
        if startAfterCombat then
            startAfterCombat = nil
            T.char.resumePreset = nil
            T.StartProfileSwitches()
            T.InitMinimap()
        end
        local request, previous = T.syncAfterCombat, T.combatLayoutProfile
        T.combatLayoutProfile, T.syncAfterCombat = nil, nil
        if T.pending then T.Select(T.pending, T.pendingQuiet, starting)
        else
            if previous and previous ~= T.char.active then
                T.char.currentLayout = nil
                if T.LoadPresetDefault then T.LoadPresetDefault(T.char.active, true) end
            end
            if request and request == T.char.active then T.StickAngle.RequestProfile(request, true) end
        end
        if T.CloseCombatPicker then T.CloseCombatPicker() end
        schedule(true)
    elseif event == "ACTIVE_TALENT_GROUP_CHANGED" or event == "PLAYER_TALENT_UPDATE" then
        -- Several talent events can arrive during one switch. Read the final group
        -- after WoW updates it and defer protected binding changes through combat.
        if T.char.specBindingsEnabled then
            specPending = true
            schedule(false,"timers")
        end
    elseif event == "UPDATE_BINDINGS" then
        bindingsPending = true
        schedule(true)
    elseif event == "MODIFIER_STATE_CHANGED" then
        if T.MovingButtons() then T.QueueButtonHandles() end
        local p = T.db[T.char.active]
        if T.editingBlizzard and not InCombatLockdown() and (T.char.layout == "dynamic" or (p and (p.thumbPanel or (p.pad and not p.separatePadLayers)))) then
            schedule(true)
        elseif T.char.layout == "dynamic" then T.PaintWatches() end
    else
        if event=="UNIT_PET" and arg~="player" then return end
        local petOrPage=event=="UNIT_PET" or event=="PET_UI_UPDATE" or event=="PET_BAR_UPDATE"
            or event=="UPDATE_STEALTH" or event=="UPDATE_SHAPESHIFT_FORMS" or event=="UPDATE_POSSESS_BAR"
        if event == "ACTIONBAR_SLOT_CHANGED" or event == "ACTIONBAR_PAGE_CHANGED" or event == "UPDATE_SHAPESHIFT_FORM"
            or petOrPage or event == "UPDATE_BONUS_ACTIONBAR" or event == "UPDATE_OVERRIDE_ACTIONBAR" or event == "UPDATE_VEHICLE_ACTIONBAR" then
            T.QueueButtonVisibility(event=="ACTIONBAR_SLOT_CHANGED" and arg)
        end
        if event == "PLAYER_ENTERING_WORLD" then
            specPending = T.char.specBindingsEnabled
            if not startAfterCombat and not InCombatLockdown() then T.InitMinimap() end
        end
        local previewSlotsChanged = T.editingBlizzard and (event == "ACTIONBAR_SLOT_CHANGED" or event == "UPDATE_MACROS" or event == "SPELLS_CHANGED"
            or petOrPage or event == "ACTIONBAR_PAGE_CHANGED" or event == "UPDATE_SHAPESHIFT_FORM" or event == "UPDATE_BONUS_ACTIONBAR")
        -- Cooldowns and usability belong to HUD buttons and pinned reminders. A changed
        -- action in the same event burst still refreshes the open settings once.
        schedule(event == "PLAYER_ENTERING_WORLD" or event == "EDIT_MODE_LAYOUTS_UPDATED"
            or event == "UI_SCALE_CHANGED" or event == "DISPLAY_SIZE_CHANGED" or previewSlotsChanged, stateEvents[event])
    end
end)

for _, event in ipairs({ "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_DISABLED",
    "ACTIVE_TALENT_GROUP_CHANGED", "PLAYER_TALENT_UPDATE",
    "PLAYER_REGEN_ENABLED", "UPDATE_BINDINGS", "ACTIONBAR_SLOT_CHANGED", "ACTIONBAR_PAGE_CHANGED",
    "ACTIONBAR_SHOWGRID", "ACTIONBAR_HIDEGRID", "CURSOR_CHANGED",
    "ACTIONBAR_UPDATE_STATE", "ACTIONBAR_UPDATE_COOLDOWN", "UPDATE_SHAPESHIFT_FORM", "UPDATE_BONUS_ACTIONBAR",
    "UPDATE_SHAPESHIFT_FORMS", "UPDATE_STEALTH", "UPDATE_POSSESS_BAR", "UNIT_PET", "PET_UI_UPDATE",
    "PET_BAR_UPDATE","PET_BAR_UPDATE_COOLDOWN","PET_BAR_UPDATE_USABLE",
    "SPELL_UPDATE_USABLE", "ACTIONBAR_UPDATE_USABLE", "SPELL_UPDATE_USES", "SPELL_UPDATE_CHARGES", "SPELL_UPDATE_COOLDOWN", "UPDATE_MACROS", "SPELLS_CHANGED",
    "UPDATE_OVERRIDE_ACTIONBAR", "UPDATE_VEHICLE_ACTIONBAR", "EDIT_MODE_LAYOUTS_UPDATED",
    "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED", "MODIFIER_STATE_CHANGED" }) do
    events:RegisterEvent(event)
end
