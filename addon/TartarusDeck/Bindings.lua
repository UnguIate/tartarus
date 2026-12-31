local _, T = ...
local owner
local installed = {}
local spellClicks, spellCommands = {}, {}
local spellTargetCount = 0
T.profileClickActions = {}

local function bindingOwner()
    if not owner then owner = CreateFrame("Frame", nil, UIParent, "SecureHandlerBaseTemplate") end
    return owner
end

function T.Say(message)
    print("|cff65dfaeTartarus Deck|r  " .. message)
end

function T.CommandName(command)
    if not command or command == "" or command == "NONE" then return "Unbound" end
    command = spellCommands[command] or command
    local fixed=T.DirectActionSlot and T.DirectActionSlot(command)
    if fixed then return ("Fixed slot %d (page %d, button %d)"):format(fixed,math.ceil(fixed/12),(fixed-1)%12+1) end
    local pet=T.PetSlot and T.PetSlot(command)
    if pet then return "Pet button "..pet end
    local kind, name = command:match("^(%u+) (.+)$")
    if kind == "MACRO" then return "Macro · " .. name end
    if kind == "SPELL" then return "Spell · " .. name end
    if kind == "ICON" then return "Icon · " .. name end
    if T.MenuIcon and T.MenuIcon(command) then return T.MenuTitle(command) end
    local bar, slot = T.BarInfo(command)
    if bar then return ("Bar %d / Button %d"):format(bar, slot) end
    return T.moveLabels[command] or _G["BINDING_NAME_" .. command] or command
end

-- A companion can forward Alt+F4 as Alt+6 while WoW is focused. A saved
-- binding always wins. Ignore our own current override when rebuilding or
-- preparing another preset, but leave an unrelated addon override alone.
local function altSixAvailable()
    local saved = GetBindingAction("ALT-6", false)
    if saved and saved ~= "" and saved ~= "NONE" then return false end
    local active = GetBindingAction("ALT-6", true)
    if not active or active == "" or active == "NONE" then return true end
    local old = installed["ALT-6"]
    return old and (active == old or spellCommands[active] == old or T.profileClickActions[old] == active)
end

function T.BuildPlan(id, p)
    local plan, sources, physical, pressKeys = {}, {}, {}, {}
    local function add(chord, command, label)
        if not chord or not command then return true end
        if plan[chord] and plan[chord] ~= command then
            return nil, ("%s is shared by %s and %s. Give them different Synapse outputs."):format(
                chord, sources[chord], label)
        end
        plan[chord], sources[chord] = command, label
        return true
    end
    local function mapControl(key)
        local input = T.Input(id, p, key)
        if not input or not T.KeypadControlEnabled(p, key) then return true end
        local previous = physical[input]
        local label = T.KeyName(key)
        if previous and T.BindingKey(id, p, previous) ~= T.BindingKey(id, p, key) then
            return nil, ("%s and %s both send %s. Choose distinct Synapse outputs."):format(
                T.KeyName(previous), label, T.Short(input))
        end
        physical[input] = previous or key
        for _, layer in ipairs(T.layers) do
            local chord = T.Chord(layer, input)
            if T.KeypadControlEnabled(p, key, layer) then pressKeys[chord] = label end
            local ok, err = add(chord, T.Assignment(id, p, key, layer), label)
            if not ok then return nil, err end
        end
        return true
    end
    for key = 1, 27 do
        local ok, err = mapControl(key)
        if not ok then return nil, err end
    end
    for _, control in ipairs(T.padControls) do
        local ok, err = mapControl(control)
        if not ok then return nil, err end
    end
    for key, command in pairs(T.AlternateMovement(p)) do
        if physical[key] and T.MoveFor(p, physical[key], key) ~= command then
            return nil, T.KeyName(physical[key]) .. " also sends keyboard movement key " .. key .. "."
        end
        local ok, err = add(key, command, "keyboard " .. p.move)
        if not ok then return nil, err end
        pressKeys[key] = pressKeys[key] or ("keyboard " .. p.move)
    end
    local altF4 = pressKeys["ALT-F4"] and plan["ALT-F4"]
    local releases = {}
    for _, layer in ipairs(T.layers) do
        for key = 1, 27 do
            local snap = T.SnapFor(id, key, layer)
            if snap then
                local chord, label = snap.output, T.KeyName(key) .. " / " .. T.layerNames[layer]
                local ordinary = GetBindingAction(chord, false) or ""
                local wanted = snap.command or ordinary
                if pressKeys[chord] and (plan[chord] or ordinary) ~= wanted then
                    return nil, chord .. " is already a press input for " .. pressKeys[chord] .. ". Choose a different release output."
                end
                if releases[chord] and releases[chord] ~= wanted then
                    return nil, chord .. " has a different Snap Flex release action on another key or layer."
                end
                releases[chord] = wanted
                local ok, err = add(chord, snap.command, label .. " release")
                if not ok then return nil, err end
            end
        end
    end
    local stickMode=T.StickAngle and T.StickAngle.ArrowMode(id,p)
    if stickMode then
        -- These same keys also arrive as a calibrated virtual stick. Reserve them
        -- on this preset so native arrows cannot turn or move the character twice.
        local moves={UP="MOVEFORWARD",DOWN="MOVEBACKWARD",LEFT="STRAFELEFT",RIGHT="STRAFERIGHT"}
        for _,key in ipairs(T.StickAngle.arrowKeys) do
            for _,prefix in ipairs({"","SHIFT-","CTRL-","ALT-","ALT-CTRL-","ALT-SHIFT-","CTRL-SHIFT-","ALT-CTRL-SHIFT-"}) do
                plan[prefix..key]=stickMode=="virtual" and "TARTARUSDECK_FOURWAY" or moves[key]
            end
        end
    end
    -- Only mirror a native keypad press. Never repurpose another control,
    -- even one deliberately delegated to WoW, or a Snap Flex release.
    if T.char and T.char.altF4Alias and T.BarInfo(altF4) and not physical["6"]
        and not pressKeys["ALT-6"] and not plan["ALT-6"] and not releases["ALT-6"] and altSixAvailable() then
        plan["ALT-6"] = altF4
    end
    return plan
end

-- Keep absolute bonus/page-one slots callable even when the display panel is hidden.
-- Preparing an inactive preset also creates any targets it will need during combat.
local function prepareSlotBinding(command)
    local slot=T.DirectActionSlot and T.DirectActionSlot(command)
    if not slot then return end
    local name="TartarusDeckFixedSlot"..slot
    if _G[name] then return end
    local b=CreateFrame("Button",name,UIParent,"SecureActionButtonTemplate")
    b:SetSize(1,1)
    b:SetPoint("TOPLEFT",UIParent,"BOTTOMLEFT",0,-2)
    b:EnableMouse(false)
    b:RegisterForClicks("AnyDown","AnyUp")
    b:SetID(0)
    b:SetAttribute("*type1","action")
    b:SetAttribute("action",slot)
end

-- The protected button performs the cast on WoW's configured activation edge.
-- Both input edges reach PostClick even when the spell cannot currently be cast.
-- A target belongs to one chord and spell so preparing a different preset can
-- never retarget a live binding or light another key assigned the same ability.
local function bindingAction(chord, command)
    local spell = command:match("^SPELL (.+)$")
    if not spell then return T.profileClickActions[command] or command end
    local byChord = spellClicks[chord]
    if not byChord then byChord = {}; spellClicks[chord] = byChord end
    if byChord[spell] then return byChord[spell] end
    spellTargetCount = spellTargetCount + 1
    local name = "TartarusDeckSpellKey"..spellTargetCount
    local button = CreateFrame("Button", name, UIParent, "SecureActionButtonTemplate")
    button:SetSize(1,1)
    button:SetPoint("TOPLEFT",UIParent,"BOTTOMLEFT",0,-2)
    button:EnableMouse(false)
    button:RegisterForClicks("AnyDown","AnyUp")
    button:SetAttribute("*type1","spell")
    button:SetAttribute("*spell1",spell)
    button:SetAttribute("checkselfcast",true)
    button:SetAttribute("checkfocuscast",true)
    button:SetScript("PostClick",function(_,_,down)
        T.SpellBindingPressed(chord,spell,down)
    end)
    local click = "CLICK "..name..":LeftButton"
    spellCommands[click], byChord[spell] = command, click
    return click
end

local function writeOverrides(plan, target)
    target = target or bindingOwner()
    ClearOverrideBindings(target)
    for chord, command in pairs(plan) do
        prepareSlotBinding(command)
        local kind, name = command:match("^(%u+) (.+)$")
        if kind == "MACRO" then SetOverrideBindingMacro(target, false, chord, name)
        else SetOverrideBinding(target, false, chord, bindingAction(chord, command)) end
    end
end

local function sameBindings(a, b)
    if not a or not b then return false end
    for k, v in pairs(a) do if b[k] ~= v then return false end end
    for k in pairs(b) do if not a[k] then return false end end
    return true
end

local function install(id, plan)
    local reason
    if not plan then
        if id == "off" then plan = {} else plan, reason = T.BuildPlan(id, T.db[id]) end
    end
    if not plan then return nil, reason end
    if sameBindings(plan, installed) then return true end
    local ok, err = pcall(writeOverrides, plan)
    if not ok then
        local restored = pcall(writeOverrides, installed)
        if not restored then
            ClearOverrideBindings(owner)
            installed, T.char.active = {}, "off"
            if T.ResetSpellPresses then T.ResetSpellPresses() end
            return nil, "Could not restore the preceding profile. WoW's regular bindings are active."
        end
        return nil, "WoW rejected the binding change: " .. tostring(err)
    end
    installed = plan
    if T.ResetSpellPresses then T.ResetSpellPresses() end
    return true
end

function T.DeckOverride(chord)
    return installed[chord]
end

local function commitCombatProfile(id, plan)
    local previous = T.char.active
    local fromSynapse = T.pending == id and T.pendingQuiet
    T.pending, T.pendingQuiet = nil, nil
    installed, T.char.active = plan, id
    if id == "sweetie" or id == "dpad" then T.char.alternate = id end
    if previous ~= id then
        if T.ResetSpellPresses then T.ResetSpellPresses() end
        T.combatLayoutProfile = T.combatLayoutProfile or previous
        T.syncAfterCombat = not fromSynapse and id or nil
        T.Say((id == "off" and "Regular WoW bindings" or T.profileLabels[id] .. " bindings") .. " active now.")
    elseif fromSynapse then
        T.syncAfterCombat = nil
    end
    T.UpdateProfileIndicator()
    if T.SyncDirectionCircle then T.SyncDirectionCircle() end
    T.PaintWatches()
end

-- Reconcile preset fallbacks when the saved WoW binding for a shared input changes.
function T.SyncBindingOverrides()
    local id = T.char.active
    if id == "off" then return true end
    return install(id)
end

function T.RequestSynapsePreset(id)
    if not T.StickAngle then return end
    local _, route = T.StickAngle.RequestProfile(id)
    if route == "saved" then
        T.Say("Synapse live link unavailable. Close the AddOns window and check the three profile-link folders.")
    elseif route == "failed" then
        T.Say("WoW could not save the Synapse profile request. Use Sync preset now to retry.")
    end
end

function T.Select(id, quiet, skipLayout)
    if not T.names[id] then return end
    if InCombatLockdown() then
        if T.char.resumePreset then T.char.resumePreset = id end
        if id == T.char.active then T.pending = nil else T.pending = id end
        T.pendingQuiet = T.pending and quiet or nil
        if T.UpdateProfileIndicator then T.UpdateProfileIndicator() end
        T.Say(T.pending and ("Click the minimap keypad and choose " .. T.profileLabels[id] .. " to switch now. Otherwise it will switch after combat.")
            or (T.profileLabels[id] .. " is active."))
        return
    end
    T.pending, T.pendingQuiet = nil, nil
    if not skipLayout and id ~= T.char.active and T.LoadPresetDefault and T.LoadPresetDefault(id,quiet) then return true end
    local ok, err = install(id)
    if not ok then T.Say(err); T.Refresh(); return nil, err end
    if T.char.active ~= id and not skipLayout then T.char.currentLayout = nil end
    T.char.active = id
    if id == "sweetie" or id == "dpad" then T.char.alternate = id end
    if not quiet then T.RequestSynapsePreset(id) end
    T.Refresh()
    if not quiet then
        T.Say(id == "off" and "Off. Your regular WoW bindings are active." or (T.profileLabels[id] .. " active."))
    end
    return true
end

function T.Change(field, key, value)
    if InCombatLockdown() then return nil, "Edit bindings after combat." end
    if T.char.active == "off" then return nil, "Select a profile first." end
    local scopeError = T.SpecBindingEditError and T.SpecBindingEditError()
    if scopeError then return nil, scopeError end
    local previous = field[key]
    field[key] = value
    if field == T.db[T.char.active] and key == "left" then
        T.Refresh()
        return true
    end
    local ok, err = install(T.char.active)
    if not ok then field[key] = previous end
    T.Refresh()
    return ok, err
end

-- Validate the selected width and enabled state as one binding change.
function T.SetPadWays(p, ways)
    if InCombatLockdown() or p ~= T.db[T.char.active] then return nil, "Edit the D-pad after combat." end
    if ways ~= 0 and ways ~= 4 and ways ~= 8 then return end
    local pad, width, thumb = p.pad, p.padWays, p.thumbPanel
    if ways>0 and not pad and thumb==nil then
        p.thumbPanel=true
    end
    p.pad, p.padWays = ways > 0, ways > 0 and ways or width
    local ok, err = install(T.char.active)
    if not ok then p.pad, p.padWays, p.thumbPanel = pad, width, thumb end
    T.Refresh()
    return ok, err
end

-- Stage unlearned thumb buttons as well. Learning their Synapse outputs later activates
-- the same commands. The whole set is installed or rolled back by Change.
function T.BindThumbMenu(id,key,layer,command)
    local p=T.db[id]
    if id~=T.char.active or not p or InCombatLockdown() then return nil,"Edit the active profile outside combat." end
    if not T.layerNames[layer] or (key and not T.thumbNames[key] and key~="StickClick") then return end
    local edits={}
    local function add(control,choice)
        if not T.KeypadControlEnabled(p,control,layer) then
            return T.EditReason(id,p,control,layer) or "Learn the stick click first."
        end
        local source=T.BindingKey(id,p,control)
        local reason=T.EditReason(id,p,source,layer)
        if reason then return reason end
        if edits[source] and edits[source]~=choice then return "These controls send the same input. Learn separate keys first." end
        edits[source]=choice
    end
    if key then
        local why=add(key,command)
        if why then return nil,why end
    else
        if layer~="Base" then return nil,"Choose Native for the three-button preset." end
        for i,control in ipairs(T.thumbControls) do
            local why=add(control,T.thumbDefaults[i])
            if why then return nil,why end
        end
    end
    local scoped = T.KeyBindings(id, p)
    local binds={}
    for control,old in pairs(scoped[layer]) do binds[control]=old end
    for control,choice in pairs(edits) do binds[control]=choice end
    local ok,err=T.Change(scoped,layer,binds)
    if not ok then return nil,err end
    local extras=T.SpecThumbExtras(id, p, true)
    local changed=false
    local function remember(control,choice)
        local token=layer.."/"..control
        local extra=choice and not T.MenuIcon(choice) and not T.BarInfo(choice) and not T.moveLabels[choice]
            and not choice:match("^SPELL ") and not choice:match("^MACRO ") and choice or nil
        if extras[token]~=extra then extras[token],changed=extra,true end
    end
    if key then remember(key,command)
    else for i,control in ipairs(T.thumbControls) do remember(control,T.thumbDefaults[i]) end end
    if changed then
        T.Refresh()
    end
    return true
end

function T.SetThumbIcon(id,key,layer,command)
    local p=T.db[id]
    if id~=T.char.active or not p or InCombatLockdown() or (not T.thumbNames[key] and key~="StickClick") or not T.layerNames[layer] then return end
    p.thumbIcons=p.thumbIcons or {}
    local icons=p.thumbIcons[layer] or {}
    icons[key]=command
    p.thumbIcons[layer]=next(icons) and icons or nil
    if not next(p.thumbIcons) then p.thumbIcons=nil end
    T.Refresh()
end

function T.SaveSnap(id, key, layer, snap)
    if InCombatLockdown() then return nil, "Edit Snap Flex after combat." end
    local p = T.db[id]
    if id ~= T.char.active or not p then return nil, "Select the original profile first." end
    if type(key) ~= "number" or key < 1 or key > 27 or not T.layerNames[layer] or not T.KeypadControlEnabled(p, key, layer) then
        return nil, "Select a numbered keypad key on this layer."
    end
    if snap and (type(snap.output) ~= "string" or snap.output == "" or T.modifiers[snap.output]) then
        return nil, "Record the keystroke Synapse sends on release."
    end
    local scopeError = T.SpecBindingEditError and T.SpecBindingEditError()
    if scopeError then return nil, scopeError end
    local profiles = T.SpecSnapBindings(true)
    profiles[id] = profiles[id] or {}
    profiles[id][layer] = profiles[id][layer] or {}
    return T.Change(profiles[id][layer], key, snap)
end

function T.Learn(key, input)
    local id = T.char.active
    if id == "off" then return nil, "Select a profile first." end
    local p = T.db[id]
    if T.modifiers[input] then return nil, "Press the ordinary key assigned in Synapse." end
    if input == T.Input(id, p, key) then return true end
    for i = 1, 27 do
        local linkedTabs = (i == 7 and key == 13) or (i == 13 and key == 7)
        if i ~= key and not linkedTabs and T.Input(id, p, i) == input then
            return nil, T.KeyName(i) .. " already sends " .. T.Short(input) .. ". Choose another Synapse output."
        end
    end
    for _, other in ipairs(T.padControls) do
        if other ~= key and T.KeypadControlEnabled(p, other) and T.Input(id, p, other) == input then
            return nil, T.KeyName(other) .. " already sends " .. T.Short(input) .. "."
        end
    end
    local alias = T.AlternateMovement(p)[input]
    if alias and alias ~= T.MoveFor(p, key) then
        return nil, T.Short(input) .. " is used by keyboard " .. p.move .. "."
    end
    return T.Change(T.PadInputMap(p,key) or p.inputs, key, input)
end

-- Install the complete compass together so even swapping Up and Right is atomic.
function T.SavePadCalibration(id,p,ways,keys)
    if not p or p~=T.db[T.char.active] or id~=T.char.active or InCombatLockdown() or not p.pad or p.padWays~=ways then
        return nil,"Reopen calibration for the active D-pad outside combat."
    end
    local saved={}
    for width,map in pairs(p.padCalibration or {}) do saved[width]=map end
    if keys then
        local map,seen={},{}
        for _,dir in ipairs(ways==8 and T.eightDirections or T.directions) do
            local input=keys[dir]
            if type(input)~="string" or input=="" or T.modifiers[input] or input=="ESCAPE" then
                return nil,"Record one ordinary Synapse key for each direction."
            end
            if seen[input] then return nil,T.Short(input).." is assigned to two directions." end
            seen[input],map[dir]=dir,input
        end
        -- BuildPlan permits a thumb button to inherit a duplicate key. A new
        -- direction must not silently take over an existing thumb shortcut.
        for _,thumb in ipairs(T.thumbControls) do
            local input=T.Input(id,p,thumb)
            local dir=seen[input]
            if dir and T.Input(id,p,dir)~=input then
                return nil,T.KeyName(thumb).." already sends "..T.Short(input)..". Choose another direction key in Synapse."
            end
        end
        saved[ways]=map
    else saved[ways]=nil end
    return T.Change(p,"padCalibration",next(saved) and saved or nil)
end

local controller, probe, shortcutOwner
local prepared, errors, shortcuts = {}, {}, {}
local switches = {
    {"wow", "TARTARUSDECK_WOW", "TartarusDeckProfileAnalog"},
    {"sweetie", "TARTARUSDECK_SWEETIE", "TartarusDeckProfileESDF"},
    {"dpad", "TARTARUSDECK_DPAD", "TartarusDeckProfileWASD"},
    {"off", "TARTARUSDECK_OFF", "TartarusDeckProfileOff"},
    {"swap", "TARTARUSDECK_SWAP", "TartarusDeckProfileSwap"},
}
local receivers = {}
for _, entry in ipairs(switches) do
    receivers[entry[2]] = entry[3]
    T.profileClickActions[entry[2]] = "CLICK " .. entry[3] .. ":LeftButton"
end

-- Only this hardware-click handler writes overrides in combat. All key and
-- action strings are prepared as data before combat, including macro names.
local switchProfile = [[
    local id = ...
    local active = self:GetAttribute("active")
    if id == "swap" then
        id = active == "wow" and self:GetAttribute("alternate") or "wow"
    end
    if SecureCmdOptionParse("[combat] yes; no") ~= "yes" then
        self:CallMethod("SelectOrdinary", id)
        return
    end
    local count = self:GetAttribute(id .. "-count")
    if not count then
        self:CallMethod("ReportUnavailable", id)
        return
    end
    if active ~= id then
        self:ClearBindings()
        for i = 1, count do
            local key = self:GetAttribute(id .. "-key" .. i)
            local action = self:GetAttribute(id .. "-action" .. i)
            local kind, name = strmatch(action, "^(%u+) (.+)$")
            if kind == "MACRO" then self:SetBindingMacro(false, key, name)
            else self:SetBinding(false, key, action) end
        end
        self:SetAttribute("active", id)
        if id == "sweetie" or id == "dpad" then self:SetAttribute("alternate", id) end
    end
    self:CallMethod("CombatSelected", id)
]]

function T.NewProfileSwitch(parent, name, id, closePicker)
    local b = CreateFrame("Button", name, parent, "SecureHandlerClickTemplate")
    b:RegisterForClicks("LeftButtonUp")
    b:SetFrameRef("controller", controller)
    b:SetAttribute("choice", id)
    b:SetAttribute("closePicker", closePicker)
    b:SetAttribute("_onclick", [[
        if down then return end
        local controller = self:GetFrameRef("controller")
        controller:RunAttribute("switchProfile", self:GetAttribute("choice"))
        if self:GetAttribute("closePicker") then self:GetParent():Hide() end
    ]])
    return b
end

function T.StartProfileSwitches()
    controller = bindingOwner()
    probe, shortcutOwner = CreateFrame("Frame"), CreateFrame("Frame")
    controller:SetAttribute("switchProfile", switchProfile)
    controller.SelectOrdinary = function(_, id) T.Select(id) end
    controller.CombatSelected = function(_, id) commitCombatProfile(id, prepared[id]) end
    controller.ReportUnavailable = function(_, id)
        T.Say(T.profileLabels[id] .. " could not activate. " .. (errors[id] or "Check its bindings after combat."))
    end
    for _, entry in ipairs(switches) do
        local b = T.NewProfileSwitch(UIParent, entry[3], entry[1])
        b:SetSize(1, 1)
        b:SetPoint("TOPLEFT")
        b:EnableMouse(false)
    end
end

local function prepare(id)
    local plan, reason
    if id == "off" then plan = {} else plan, reason = T.BuildPlan(id, T.db[id]) end
    -- The active plan has already passed the real setters. This also recovers a
    -- previously rejected preset if a later ordinary selection installed it.
    local alreadyInstalled = id == T.char.active and sameBindings(plan, installed)
    if sameBindings(plan, prepared[id]) and not (errors[id] and alreadyInstalled) then return end
    -- Check the exact setters on a separate owner. An invalid inactive preset
    -- must never clear working movement bindings when selected mid-fight.
    if plan and next(plan) and not alreadyInstalled then
        local ok, err = pcall(writeOverrides, plan, probe)
        ClearOverrideBindings(probe)
        if not ok then reason = "WoW rejected a binding: " .. tostring(err) end
    end
    prepared[id], errors[id] = plan, reason
    local count = 0
    if not reason then
        for key, command in pairs(plan) do
            count = count + 1
            controller:SetAttribute(id .. "-key" .. count, key)
            controller:SetAttribute(id .. "-action" .. count, bindingAction(key, command))
        end
    end
    local oldCount = controller:GetAttribute(id .. "-count") or 0
    for i = count + 1, oldCount do
        controller:SetAttribute(id .. "-key" .. i, nil)
        controller:SetAttribute(id .. "-action" .. i, nil)
    end
    controller:SetAttribute(id .. "-count", not reason and count or nil)
end

local function refreshShortcuts()
    local current = {}
    local function remember(key)
        current[key] = receivers[GetBindingAction(key, false)]
    end
    for key in pairs(shortcuts) do remember(key) end
    for _, entry in ipairs(switches) do
        for _, key in ipairs({GetBindingKey(entry[2])}) do remember(key) end
    end
    if sameBindings(current, shortcuts) then return end
    ClearOverrideBindings(shortcutOwner)
    for key, name in pairs(current) do
        SetOverrideBindingClick(shortcutOwner, true, key, name, "LeftButton")
    end
    shortcuts = current
end

function T.PrepareCombatProfiles()
    if not controller or InCombatLockdown() then return end
    for _, id in ipairs(T.profiles) do prepare(id) end
    prepare("off")
    controller:SetAttribute("active", T.char.active)
    controller:SetAttribute("alternate", T.char.alternate)
    refreshShortcuts()
end

if SlashCmdList then
    SLASH_TARTARUSDECKSHIELD1 = "/tdshield"
    SlashCmdList.TARTARUSDECKSHIELD = function(message)
        if not T.char then return end
        local cmd = (message or ""):lower():match("^%s*(.-)%s*$")
        if cmd ~= "" and cmd ~= "status" and cmd ~= "on" and cmd ~= "off" then
            T.Say("Use /tdshield on, off or status.")
            return
        end
        if InCombatLockdown() then T.Say("Check or change the Alt+6 alias after combat."); return end
        if cmd == "on" or cmd == "off" then
            local previous = T.char.altF4Alias
            T.char.altF4Alias = cmd == "on" or nil
            local ok, err = T.SyncBindingOverrides()
            if not ok then T.char.altF4Alias = previous; T.Say(err); return end
            T.PrepareCombatProfiles()
        end
        local target = GetBindingAction("ALT-6", true) or ""
        local slot = T.BarInfo(target) and T.Slot(target)
        local action = slot and (T.SlotName(slot) or (GetActionInfo(slot) and "Unknown" or "Empty"))
        local matches = slot and target == GetBindingAction("ALT-F4", true)
        T.Say("Alt+6 alias "..(T.char.altF4Alias and "on" or "off")..". Alt+6 = "..T.CommandName(target)
            ..(action and (" ("..action..")") or "")..(matches and ". Matches Alt+F4." or ". No matching Alt+F4 slot."))
        if cmd == "on" and matches then
            T.Say("Enable Alt+F4 forwarding in Tartarus Deck Companion before using that shortcut.")
        end
    end
end
