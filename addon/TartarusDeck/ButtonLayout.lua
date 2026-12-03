local _, T = ...
local panels, faded = {}, {}
local revealSlots = false
local muted, inputDriver, inputsChanged = {}, nil, false

-- Empty slots are click-through at rest. Arm mouse input before combat paging can
-- put a spell into one of them. Only the secure state handler changes input in combat.
local function syncInputs()
    if not inputsChanged or InCombatLockdown() then return end
    inputsChanged = false
    if not inputDriver then
        inputDriver = CreateFrame("Frame",nil,UIParent,"SecureHandlerStateTemplate")
        inputDriver:SetAttribute("_onstate-tdbuttoninput", [[
            if newstate == "combat" then
                for i=1,self:GetAttribute("count") or 0 do self:GetFrameRef("target"..i):EnableMouse(true) end
            end
        ]])
        RegisterStateDriver(inputDriver,"tdbuttoninput","[combat] combat; rest")
    end
    local n = 0
    for frame, secure in pairs(muted) do
        if secure then
            n = n+1
            inputDriver:SetFrameRef("target"..n,frame)
        end
    end
    inputDriver:SetAttribute("count",n)
end

-- Position edits follow a control on this panel and modifier even when its binding changes.
-- Mouse and Other already store positions by action command and mouse shape.
function T.ButtonView(panel, entry, page)
    if page and not page.tartarusArrangeHook then
        page:HookScript("OnShow", T.QueueButtonHandles)
        page:HookScript("OnHide", T.QueueButtonHandles)
        page.tartarusArrangeHook = true
    end
    local list = panel.buttonViews
    if not list then
        list = {}
        panel.buttonViews = list
        panels[panel] = true
    end
    local token = entry.key or (entry.zoneAction and ("cell"..entry.cellIndex)) or entry.command
    local scope = T.char.active.."/"..(entry.editClusterKey or panel.clusterKey).."/"..(entry.layer or "slots")
    local group = T.char.buttonEdits and T.char.buttonEdits[scope]
    local setting = group and group[token] or {}
    local scale = tonumber(setting.scale) or 1
    if not (scale >= 0.5 and scale <= 2) then scale = 1 end
    local utility = panel.utilityCells ~= nil
    local view = {panel=panel, page=page, entry=entry, scope=scope, token=token, index=#list+1,
        col=entry.col, row=entry.row, scale=scale*(entry.diameter or 1), userScale=scale, hidden=setting.hidden == true, utility=utility}
    if not utility then
        view.col = view.col + (tonumber(setting.x) or 0)
        view.row = view.row + (tonumber(setting.y) or 0)
    end
    local snap = not entry.zoneAction and entry.key and T.SnapFor(T.char.active, entry.key, entry.layer)
    if snap then
        view.press = T.Effective(T.char.active, T.db[T.char.active], entry.key, entry.layer)
        view.release = T.SnapRelease(snap)
    end
    list[view.index] = view
    return view
end

local function fade(frame, hide)
    if not frame then return end
    if hide then
        if faded[frame] == nil then faded[frame] = frame:GetAlpha(); frame:SetAlpha(0) end
        if not InCombatLockdown() and muted[frame] == nil and frame:IsMouseClickEnabled() and frame:IsMouseMotionEnabled() then
            -- Only explicitly protected action buttons can be referenced by the combat handler.
            -- The ordinary backing cell handles drops and binding edits outside combat.
            local _, explicit = frame:IsProtected()
            frame:EnableMouse(false)
            muted[frame] = explicit == true
            inputsChanged = inputsChanged or explicit
        end
    elseif faded[frame] ~= nil then
        frame:SetAlpha(faded[frame])
        faded[frame] = nil
    end
    if not hide and muted[frame] ~= nil and not InCombatLockdown() then
        frame:EnableMouse(true)
        inputsChanged = inputsChanged or muted[frame]
        muted[frame] = nil
    end
end

function T.BeginButtonLayout()
    for frame, alpha in pairs(faded) do frame:SetAlpha(alpha); faded[frame] = nil end
    for frame, secure in pairs(muted) do
        frame:EnableMouse(true)
        inputsChanged = inputsChanged or secure
        muted[frame] = nil
    end
    syncInputs()
    for panel in pairs(panels) do panel.buttonViews = nil; panels[panel] = nil end
end

local function occupied(command)
    if not command or command == "" or command == "NONE" then return false end
    local slot = T.Slot(command)
    if slot then return C_ActionBar.HasAction(slot),slot end
    if T.PetSlot and T.PetSlot(command) then return T.FaceInfo(command)~=nil end
    return true -- Movement, menus, stances, named spells and macros can all be useful without an icon.
end

local function updateView(view)
    local e = view.entry
    local used,slot = occupied(e.command)
    if issecretvalue and issecretvalue(slot) then view.occupancySlot=false
    else view.occupancySlot=slot end
    local empty = not used
    if empty then empty = not occupied(view.press) and not occupied(view.release) end
    view.empty = empty
    local hide = empty and not revealSlots and not (T.MovingButtons and T.MovingButtons())
    -- Alpha can follow action-page and slot changes in combat. The secure action and drop target stay intact.
    local changed=(not not view.emptyFaded)~=hide
    view.emptyFaded=hide
    fade(view.anchor, hide)
    if view.face ~= view.anchor then fade(view.face, hide) end
    return changed
end

function T.ResetButtonPositions(panel)
    if InCombatLockdown() then return end
    if panel.utilityCells then T.ResetUtilityPositions(panel.utilityCells); return end
    local all = T.char.buttonEdits
    if not all then return end
    for _, view in ipairs(panel.buttonViews or {}) do
        local group = all[view.scope]
        local setting = group and group[view.token]
        if setting then
            setting.x, setting.y = nil, nil
            if not next(setting) then group[view.token] = nil end
            if not next(group) then all[view.scope] = nil end
        end
    end
    if not next(all) then T.char.buttonEdits = nil end
    T.Refresh()
end

function T.RefreshButtonVisibility(changedSlots)
    if not T.char.hideUnused then return end
    for panel in pairs(panels) do
        local changed=false
        for _, view in ipairs(panel.buttonViews) do
            -- SnapFlex can depend on either edge. The usual single action only
            -- needs another lookup if its own slot changed or the page changed.
            if view.anchor and not view.hidden and (not changedSlots or view.empty==nil or
                view.occupancySlot==false or changedSlots[view.occupancySlot] or view.press or view.release) then
                changed=updateView(view) or changed
            end
        end
        if changed and panel.utilityCells then
            if panel.utilityBorderHosts then T.PreparePanelBorder(panel) end
            T.MouseArrangeVisibilityChanged(panel)
        end
    end
    syncInputs()
end

function T.RevealEmptySlots(on)
    on = not not on
    if revealSlots ~= on then revealSlots = on; T.RefreshButtonVisibility() end
end

local visibilityPending
function T.QueueButtonVisibility(slot)
    if not T.char.hideUnused or visibilityPending==true then return end
    local queued=visibilityPending
    if type(slot)=="number" and not (issecretvalue and issecretvalue(slot)) and slot>0 then
        visibilityPending=queued or {}
        visibilityPending[slot]=true
    else
        visibilityPending=true
    end
    if queued then return end
    C_Timer.After(0, function()
        local changed=visibilityPending
        visibilityPending=nil
        T.RefreshButtonVisibility(changed~=true and changed)
        T.QueueButtonHandles()
    end)
end

function T.ClearZoneButtonEdits(clusterKey)
    local all = T.char.buttonEdits
    if not all then return end
    for scope in pairs(all) do
        if scope:match("^[^/]+/([^/]+)/") == clusterKey then all[scope] = nil end
    end
    if not next(all) then T.char.buttonEdits = nil end
end

function T.AttachButtonView(view, anchor, face)
    view.anchor, view.face = anchor, face
    if view.hidden then
        anchor:Hide()
        if face and face ~= anchor then face:Hide() end
    end
end

local function setPosition(setting, entry, col, row)
    local dx, dy = col-entry.col, row-entry.row
    setting.x = math.abs(dx)>1e-7 and dx or nil
    setting.y = math.abs(dy)>1e-7 and dy or nil
end

function T.EditButtonView(view, change, a, b)
    if InCombatLockdown() or not view or not view.panel.buttonViews
        or view.panel.buttonViews[view.index] ~= view then return end
    local all = T.char.buttonEdits or {}
    local group = all[view.scope] or {}
    local setting = group[view.token] or {}
    if change == "position" then
        if view.utility then
            T.MoveUtilityButton(view.panel.utilityCells, view.entry.command, a, b)
            return
        end
        for _, peer in ipairs(view.panel.buttonViews) do
            if peer ~= view and peer.scope == view.scope and peer.token ~= view.token
                and math.abs(peer.col-a)<1e-7 and math.abs(peer.row-b)<1e-7 then
                local other = group[peer.token] or {}
                setPosition(other, peer.entry, view.col, view.row)
                group[peer.token] = next(other) and other or nil
                break
            end
        end
        setPosition(setting, view.entry, a, b)
    elseif change == "scale" then
        if type(a) ~= "number" or not (a >= 0.5 and a <= 2) then return end
        setting.scale = a ~= 1 and a or nil
    elseif change == "hidden" then
        setting.hidden = a or nil
    else return end
    group[view.token] = next(setting) and setting or nil
    all[view.scope] = next(group) and group or nil
    T.char.buttonEdits = next(all) and all or nil
    T.Refresh()
end
