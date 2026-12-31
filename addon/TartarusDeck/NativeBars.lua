local _, T = ...
local titles = T.layerNames
local SIZE = T.buttonSize
local groups, originals, shells = {}, {}, {}
local customContext,heldNeighbours
local visibility, appliedLayout
local mainGates = {}
local hookedHotkeys = {}
local mouseLetters = {Base="A", Shift="B", Ctrl="C", Alt="D"}

-- Keep each zone's three separator slots together in every mouse shape.
function T.MouseSlot(index, columns)
    local group, row = math.floor((index-1)/3), (index-1)%3
    local layer = T.layers[group+1]
    local bar = T.rowBars[layer][row+1]
    local command = T.barPrefixes[bar] .. (group%2 == 0 and 6 or 12)
    columns = columns or 4
    if columns == 3 or columns == 6 then
        return (index-1)%columns, math.floor((index-1)/columns), command, layer, row+1
    end
    return group%columns, math.floor(group/columns)*3 + row, command, layer, row+1
end

-- Save the position of the action slot, since the set of displaced slots can
-- change when a keypad zone is edited. Keep the cluster anchor and scale stable
-- even if a button is dragged away from its original grid.
local function positionUtility(list, scope, cols, rows, diagram)
    if #list == 0 then return end
    list.scope, list.cols, list.rows = scope, cols, rows
    local saved = T.char and T.char.utilityPositions and T.char.utilityPositions[scope]
    local used, placed = {}, {}
    local function position(entry, col, row)
        local column = used[col]
        if column and column[row] then return end
        if not column then column = {}; used[col] = column end
        entry.col, entry.row = col, row
        column[row], placed[entry] = true, true
        return true
    end
    for _, entry in ipairs(list) do
        entry.homeCol, entry.homeRow = entry.col, entry.row
        local pt = saved and saved[entry.command]
        if type(pt) == "table" and type(pt.col) == "number" and math.abs(pt.col) < math.huge
            and type(pt.row) == "number" and math.abs(pt.row) < math.huge then
            local col, row = pt.col, pt.row
            if diagram then
                -- Keep all twelve buttons selectable in the binding editor's fixed grid.
                col, row = math.floor(col+0.5), math.floor(row+0.5)
            end
            if not diagram or (col >= 0 and col < cols and row >= 0 and row < rows) then
                position(entry, col, row)
            end
        end
    end
    if not saved then return end
    for _, entry in ipairs(list) do
        if not placed[entry] then position(entry, entry.homeCol, entry.homeRow) end
    end
    for _, entry in ipairs(list) do
        if not placed[entry] then
            for _, home in ipairs(list) do
                if position(entry, home.homeCol, home.homeRow) then break end
            end
        end
    end
end

local function mouseScope(id, columns) return id.."/mouse"..columns end

function T.MouseDiagramPositions(id, columns)
    local list = {}
    for i=1,12 do
        local x,y,command = T.MouseSlot(i,columns)
        list[i] = {col=x,row=y,command=command}
    end
    positionUtility(list, mouseScope(id,columns), columns, 12/columns, true)
    return list
end

local function samePoint(x, y, col, row)
    return math.abs(x-col) < 1e-7 and math.abs(y-row) < 1e-7
end

local function saveUtilityPoint(saved, entry, x, y)
    if samePoint(entry.homeCol, entry.homeRow, x, y) then saved[entry.command] = nil
    else saved[entry.command] = {col=x, row=y} end
end

function T.MoveUtilityButton(list, command, col, row)
    if InCombatLockdown() or not list or not list.scope then return end
    local source, target
    for _, entry in ipairs(list) do
        if entry.command == command then source = entry end
        if samePoint(entry.col, entry.row, col, row) then target = entry end
    end
    if not source or source == target then return end
    local all = T.char.utilityPositions or {}
    local saved = all[list.scope] or {}
    if target then
        col, row = target.col, target.row
        saveUtilityPoint(saved, target, source.col, source.row)
    end
    saveUtilityPoint(saved, source, col, row)
    all[list.scope] = next(saved) and saved or nil
    T.char.utilityPositions = next(all) and all or nil
    T.Refresh()
end

function T.MoveUtilityGroup(members, dx, dy)
    if InCombatLockdown() or samePoint(dx, dy, 0, 0) then return end
    local first=members[1]
    if not first then return end
    local moves, lists, samePanel = {}, {}, true
    local scale = UIParent:GetEffectiveScale()
    for _, m in ipairs(members) do
        local panel = m.panel
        if panel~=first.panel then samePanel=false end
        local list = panel.utilityCells
        local e = list and list[m.index]
        if not panel:IsVisible() or not e or list.scope ~= m.scope or e.command ~= m.command
            or panel.buttonViews[m.index] ~= m.view or e.col ~= m.col or e.row ~= m.row
            or T.buttonSize*panel:GetEffectiveScale()/scale ~= m.pitch or m.pitch*m.view.scale ~= m.size
            or not samePoint(panel.layoutX+e.col*m.pitch, -panel.layoutY+e.row*m.pitch, m.left, m.top) then return end
        local x, y = m.col+dx/m.pitch, m.row+dy/m.pitch
        moves[e] = {col=x, row=y}
        lists[list] = true
    end
    local list=first.panel.utilityCells
    if list.mouseGroup and samePanel and #members==#list then
        -- A full detached row (or a single detached key) moves by its own anchor,
        -- keeping the resize handle and group border attached to the buttons.
        T.SaveClusterPlacement(first.panel,first.panel.layoutX+dx,first.panel.layoutY-dy,first.panel.zoom)
        T.Refresh()
        return
    elseif #members==1 then
        T.MoveUtilityButton(list,first.command,first.col+dx/first.pitch,first.row+dy/first.pitch)
        return
    end
    -- Validate the entire drop before writing. Moving a group must never swap an unrelated button.
    for list in pairs(lists) do
        for _, member in ipairs(list) do
            local to = moves[member]
            if to then
                for _, other in ipairs(list) do
                    if not moves[other] and samePoint(to.col, to.row, other.col, other.row) then
                        T.Say("A button already occupies that spot. Drag the group to a clear position.")
                        return
                    end
                end
            end
        end
    end
    local all = T.char.utilityPositions or {}
    for list in pairs(lists) do
        local saved = all[list.scope] or {}
        for _, e in ipairs(list) do
            local to = moves[e] or e
            saveUtilityPoint(saved, e, to.col, to.row)
        end
        all[list.scope] = next(saved) and saved or nil
    end
    T.char.utilityPositions = next(all) and all or nil
    T.Refresh()
end

function T.ResetUtilityPositions(list)
    if InCombatLockdown() or not list or not T.char.utilityPositions then return end
    T.char.utilityPositions[list.scope] = nil
    if not next(T.char.utilityPositions) then T.char.utilityPositions = nil end
    T.Refresh()
end

-- Claim these first so a second binding for a mouse slot cannot remove it from the cluster.
function T.NativePlan(id, profile, mouseColumns, zones, showUnplaced)
    local plan = { mouse = {}, zones = {}, pad = {}, padLayers = {}, other = {}, parked = {}, buttons = {} }
    local included = {}
    local slotLegends = T.KeypadSlotLegends(id, profile)
    plan.padLayers.Base = plan.pad
    local function add(list, col, row, command, label, input)
        local c = { col = col, row = row, command = command, label = label, input = input }
        c.slotControl = slotLegends and slotLegends[command]
        list[#list + 1] = c
        local bar, index = T.BarInfo(command)
        if not bar then return end
        local first = plan.buttons[command]
        if first then c.alias = first.label; return end
        c.bar, c.index = bar, index
        plan.buttons[command] = c
    end
    for i=1,12 do
        local x, y, command, layer, row = T.MouseSlot(i, mouseColumns)
        add(plan.mouse, x, y, command, ("Mouse %s%d"):format(mouseLetters[layer], row))
        plan.mouse[i].mouseSlot = i
    end
    local left = profile.left and 1 or 0
    local function keyCell(list, col, row, key, layer)
        local location = type(key) == "string" and T.KeyName(key) or (titles[layer].." "..key)
        local input = T.Input(id, profile, key)
        local command=T.Effective(id,profile,key,layer)
        local directAbility = command and (command:match("^SPELL ") or command:match("^MACRO "))
        if directAbility or key=="StickClick" or (type(key)=="string" and T.MenuIcon and T.MenuIcon(command)) or T.SnapFor(id, key, layer)
            or (T.DirectActionSlot and (T.DirectActionSlot(command) or T.PetSlot(command))) then
            list[#list+1] = {col=col, row=row, label=location, input=input, mirror=true,
                command=T.FaceCommand(id, profile, key, layer)}
        else
            add(list, col, row, command, location, input)
        end
        list[#list].key, list[#list].layer = key, layer
    end
    if zones then
        for _, zone in ipairs(zones) do
            local cols, rows, cells = T.ZoneGrid(zone, profile)
            local list = {cols=cols, rows=rows, zone=zone}
            plan.zones[zone.id] = list
            for i = 1, cols*rows do
                local key = cells[i]
                local action=T.ZoneActionCommand and T.ZoneActionCommand(zone,i)
                if key or action then
                    local col, row = (i-1)%cols, math.floor((i-1)/cols)
                    if action then
                        -- A panel copy never claims or moves the stock action button. The
                        -- original binding only becomes its legend if it really invokes it.
                        local physical=not zone.bar and key or nil
                        local input=physical and T.Input(id,profile,physical)
                        local bound=input and T.Effective(id,profile,physical,zone.layer)==action
                        list[#list+1]={col=col,row=row,command=action,direct=action,mirror=true,zoneAction=true,
                            label=T.CommandName(action),key=physical,layer=zone.layer,input=bound and input or nil,
                            bindingMatches=bound,cellIndex=i}
                        if physical and T.gridIndex[physical] then included[T.GridCommand(physical,zone.layer)]=true end
                    elseif zone.bar then
                        local command = T.barPrefixes[zone.bar]..key
                        add(list, col, row, command, T.CommandName(command))
                        list[#list].direct = command
                    else
                        keyCell(list, col, row, key, zone.layer)
                        if T.gridIndex[key] then included[T.GridCommand(key, zone.layer)] = true end
                    end
                    if list[#list].alias then list[#list].mirror = true end
                end
            end
        end
    else
        for _, layer in ipairs(T.layers) do
            local list = {}
            plan.zones[layer] = list
            for i, key in ipairs(T.grid) do
                keyCell(list, left + (i-1)%5, math.floor((i-1)/5), key, layer)
            end
        end
    end
    if profile.pad then
        local controls, _, firstCol = T.PadLayout(profile)
        for _, layer in ipairs(T.layers) do
            if layer == "Base" or profile.padLayers[layer] then
                local list = layer == "Base" and plan.pad or {}
                plan.padLayers[layer] = list
                for _, key in ipairs(controls) do
                    local pos = T.cross[key]
                    local col, row = pos[1]-firstCol, pos[2]
                    if layer == "Base" and not T.thumbNames[key] then
                        keyCell(list, col, row, key, layer)
                    else
                        list[#list+1] = {col=col, row=row, key=key, layer=layer, mirror=true, label=T.KeyName(key),
                            command=T.Effective(id, profile, key, layer), input=T.Input(id, profile, key)}
                    end
                end
            end
        end
    end
    if profile.left and not zones then
        for _, layer in ipairs(T.layers) do
            for i, key in ipairs(T.leftKeys) do keyCell(plan.zones[layer], 0, i-1, key, layer) end
        end
    end
    -- A movement key or a custom binding can displace a populated native slot.
    -- Keep every one of the six source bars' buttons reachable.
    for _, pair in ipairs({"Base", "Ctrl"}) do
        for _, bar in ipairs(T.rowBars[pair]) do
            for index = 1, 12 do
                local command = T.barPrefixes[bar] .. index
                if not plan.buttons[command] then
                    local list = (zones and not showUnplaced and not included[command]) and plan.parked or plan.other
                    local i = #list
                    add(list, i%6, math.floor(i/6), command, T.CommandName(command))
                end
            end
        end
    end
    local columns = mouseColumns or 4
    positionUtility(plan.mouse, mouseScope(id,columns), columns, 12/columns)
    positionUtility(plan.other, id.."/other", math.min(6,#plan.other), math.ceil(#plan.other/6))
    return plan
end

local function save(frame)
    local state = originals[frame]
    if state then return state end
    state = { parent = frame:GetParent(), scale = frame:GetScale(), level = frame:GetFrameLevel(),
        ignoreAlpha = frame:IsIgnoringParentAlpha(), points = {} }
    for i = 1, frame:GetNumPoints() do state.points[i] = {frame:GetPoint(i)} end
    originals[frame] = state
    return state
end

-- Blizzard rewrites HotKey on rebinding and input-device changes, including in combat.
-- Strip the layer from the binding token and let WoW localise the remaining chord.
local function shortenNativeHotkey(button)
    local state = originals[button]
    if not state or not state.hotkeyLayer then return end
    state.fullHotkey, state.shortHotkey = nil, nil
    local key = button.bindingAction and GetBindingKey(button.bindingAction)
    key = key or GetBindingKey("CLICK "..button:GetName()..":LeftButton")
    if not key then return end
    local chord = T.WithoutLayerModifier(key, state.hotkeyLayer)
    if chord == key then return end
    local full = GetBindingText(key, 1)
    if not full or full == "" or button.HotKey:GetText() ~= full then return end
    local short = GetBindingText(chord, 1)
    if not short or short == "" or short == full then return end
    state.fullHotkey, state.shortHotkey = full, short
    button.HotKey:SetText(short)
end

local function setHotkeyLayer(button, state, layer)
    if state.hotkeyLayer == layer or not button.HotKey or not button.UpdateHotkeys then return end
    if state.shortHotkey and button.HotKey:GetText() == state.shortHotkey then
        button.HotKey:SetText(state.fullHotkey)
    end
    state.hotkeyLayer, state.fullHotkey, state.shortHotkey = layer, nil, nil
    if layer then
        if not hookedHotkeys[button] then
            hooksecurefunc(button, "UpdateHotkeys", shortenNativeHotkey)
            hookedHotkeys[button] = true
        end
        shortenNativeHotkey(button)
    end
end

-- A main-bar button must still follow its Blizzard container during stance and
-- vehicle changes. A child of that container adds just the modifier condition.
local function mainParent(frame, original, condition)
    local gate = mainGates[frame]
    if condition then
        if not gate then
            gate = CreateFrame("Frame", nil, original, "SecureHandlerStateTemplate")
            gate:SetAllPoints(original)
            gate:SetAttribute("useparent-actionpage", true)
            mainGates[frame] = gate
        end
        if gate.condition ~= condition then
            RegisterStateDriver(gate, "visibility", condition)
            gate.condition = condition
        end
        return gate
    end
    if gate and gate.condition then
        UnregisterStateDriver(gate, "visibility")
        gate:Hide()
        gate.condition = nil
    end
    return original
end

local function mouseMacroLabel(frame, state, hide)
    local name=frame.Name
    if not name then return end
    if hide then
        if state.mouseNameAlpha==nil then state.mouseNameAlpha=name:GetAlpha() end
        name:SetAlpha(0)
    elseif state.mouseNameAlpha~=nil then
        name:SetAlpha(state.mouseNameAlpha)
        state.mouseNameAlpha=nil
    end
end

local function restore(frame, state)
    if frame.tartarusCleanSkin then T.SkinNativeButton(frame,false) end
    if state.pagerAlpha then frame:SetAlpha(state.pagerAlpha) end
    T.PaintEquipmentIndicator(frame,nil)
    mouseMacroLabel(frame,state,false)
    setHotkeyLayer(frame, state, nil)
    T.ShowKeypadLegend(frame, nil, frame.HotKey)
    T.StyleButtonFace(frame)
    frame:ClearAllPoints()
    if frame:GetParent() ~= state.parent then frame:SetParent(state.parent) end
    if mainGates[frame] then mainParent(frame, state.parent) end
    frame:SetScale(state.scale)
    frame:SetFrameLevel(state.level)
    frame:SetIgnoreParentAlpha(state.ignoreAlpha)
    for _, point in ipairs(state.points) do frame:SetPoint(unpack(point)) end
    originals[frame] = nil
end

function T.ReleaseNative()
    customContext,heldNeighbours=nil,nil
    if InCombatLockdown() then return end
    appliedLayout = nil
    for f, state in pairs(originals) do restore(f, state) end
    for bar, state in pairs(shells) do
        bar:SetAlpha(state.alpha)
        bar:SetMouseClickEnabled(state.clicks)
        shells[bar] = nil
    end
    for _, panel in pairs(groups) do panel:Hide() end
end

local function sizeButton(button, panel)
    local scale = originals[button].buttonScale or 1
    button:SetScale(scale * SIZE / button:GetWidth() * panel:GetEffectiveScale() / button:GetParent():GetEffectiveScale())
end

local function panelFor(key, title)
    if groups[key] then groups[key].clusterName = title; return groups[key] end
    if not visibility then
        visibility = CreateFrame("Frame", "TartarusDeckNativeVisibility", UIParent)
        visibility:SetAllPoints()
        RegisterStateDriver(visibility, "visibility", "[petbattle] hide; show")
    end
    local f = T.NewCluster(visibility, "Native" .. key, title)
    f:Hide()
    f.cells, f.mainButtons = {}, {}
    f.stock = CreateFrame("Frame", nil, f)
    f.stock:SetAllPoints()
    RegisterStateDriver(f.stock, "visibility", "[petbattle][overridebar][vehicleui][possessbar] hide; show")
    -- Multibar buttons inherit the cluster scale. Main-bar buttons inherit
    -- Blizzard's paging and visibility, so update their own scale on resize.
    f.onScale = function(panel)
        for _, button in ipairs(panel.mainButtons) do sizeButton(button, panel) end
    end
    groups[key] = f
    return f
end

local function drop(cell)
    if InCombatLockdown() or not cell.entry.bar or not GetCursorInfo() then return end
    if cell.entry.bar == 1 then
        if not MainActionBar:IsVisible() then return end
    elseif not cell.panel.stock:IsVisible() then return end
    local slot = T.Slot(cell.entry.command)
    if slot then PlaceAction(slot) end
end

local function cellAt(panel, i, entry, view)
    local cell = panel.cells[i]
    if not cell then
        cell = CreateFrame("Frame", nil, panel)
        cell.panel = panel
        cell:SetSize(SIZE, SIZE)
        cell.text = cell:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        cell.text:SetPoint("CENTER")
        cell.text:SetWidth(SIZE)
        cell:EnableMouse(true)
        cell:SetScript("OnEnter", function(self)
            local c = self.entry
            if c.button and KeybindFrames_InQuickKeybindMode() then
                QuickKeybindFrame:SetSelected(c.command, c.button)
                self:EnableMouseWheel(true)
            end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(c.label)
            GameTooltip:AddLine(T.CommandName(c.command), 1, 1, 1)
            if c.alias then GameTooltip:AddLine("Also assigned at " .. c.alias, 0.5, 0.9, 0.72) end
            if type(c.key) == "number" and not c.button then GameTooltip:AddLine("Right-click to edit Snap Flex.", 0.76, 0.8, 0.84) end
            GameTooltip:Show()
        end)
        cell:SetScript("OnLeave", function(self)
            if QuickKeybindFrame and QuickKeybindFrame.mouseOverButton == self.entry.button and self.entry.button then
                QuickKeybindFrame:SetSelected(nil, nil)
            end
            self:EnableMouseWheel(false)
            GameTooltip:Hide()
        end)
        cell:SetScript("OnReceiveDrag", drop)
        cell:SetScript("OnMouseUp", function(self, button)
            if button == "RightButton" and type(self.entry.key) == "number" and not self.entry.button
                and not InCombatLockdown() and not KeybindFrames_InQuickKeybindMode() then
                T.OpenSnapEditor(self.entry.key, self.entry.layer)
                return
            end
            if self.entry.button and KeybindFrames_InQuickKeybindMode() and button ~= "LeftButton" and button ~= "RightButton" then
                QuickKeybindFrame:OnKeyDown(button)
            end
        end)
        cell:SetScript("OnMouseWheel", function(self, delta)
            if self.entry.button and KeybindFrames_InQuickKeybindMode() then QuickKeybindFrame:OnMouseWheel(delta) end
        end)
        cell:EnableMouseWheel(false)
        panel.cells[i] = cell
    end
    local cellParent = entry.bar == 1 and panel or panel.stock
    if cell:GetParent() ~= cellParent then cell:SetParent(cellParent) end
    cell.entry = entry
    cell:ClearAllPoints()
    cell:SetSize(view.scale*SIZE, view.scale*SIZE)
    cell:SetPoint("TOPLEFT", panel, "TOPLEFT", view.col*SIZE, -view.row*SIZE)
    if entry.bar or entry.mirror then cell.text:SetText("")
    elseif entry.alias then cell.text:SetText("Also")
    else cell.text:SetText(T.moveLabels[entry.command] or "") end
    cell:Show()
    return cell
end

local function entryLegend(entry, hidePrefix)
    if entry.zoneAction and not entry.bindingMatches then return "" end
    local control = entry.key and entry or entry.slotControl
    if control then return T.KeypadLegend(T.db[T.char.active], control.key, control.layer, control.input, hidePrefix) end
end

local function place(frame, cell, panel, onMain, hidePrefix, scale)
    local state = save(frame)
    state.parked = nil
    local layer = cell.entry.layer
    setHotkeyLayer(frame, state, hidePrefix and layer ~= "Base" and layer or nil)
    local parent = onMain and mainParent(frame, state.parent, panel.condition) or panel.stock
    if frame:GetParent() ~= parent then frame:SetParent(parent) end
    -- Main buttons stay under Blizzard's visibility controller. Every button keeps
    -- its original bar, container, ID, scripts and secure action-page inheritance.
    if onMain then frame:SetIgnoreParentAlpha(true) end
    state.buttonScale = scale
    sizeButton(frame, panel)
    local level = math.max(state.level, cell:GetFrameLevel() + 3)
    frame:SetFrameLevel(level)
    panel.nativeButtonLevel = math.max(panel.nativeButtonLevel, level)
    frame:ClearAllPoints()
    frame:SetPoint("CENTER", cell, "CENTER")
    local mouse=cell.entry.mouseSlot~=nil
    local hideHotkey=mouse and (T.char.cleanMode or T.char.hideMouseHotkeys)
    T.ShowKeypadLegend(frame,not hideHotkey and entryLegend(cell.entry,hidePrefix),frame.HotKey,hideHotkey)
    mouseMacroLabel(frame,state,T.char.cleanMode or (mouse and T.char.hideMouseMacros))
    if T.char.cleanMode or frame.tartarusCleanSkin then T.SkinNativeButton(frame,T.char.cleanMode) end
    T.PaintEquipmentIndicator(frame,mouse and T.Slot(cell.entry.command),mouse and cell.entry.command)
    T.StyleButtonFace(frame, T.db[T.char.active], cell.entry.key)
end

-- Unplaced stock buttons keep their bindings. A parked main-bar button returns to
-- its Blizzard location for vehicle/override pages and still inherits actionpage.
local parking
local function park(entries)
    for _, entry in ipairs(entries) do
        local frame = entry.button
        if frame then
            local state = save(frame)
            if not state.parked then
                if frame.tartarusCleanSkin then T.SkinNativeButton(frame,false) end
                T.PaintEquipmentIndicator(frame,nil)
                mouseMacroLabel(frame,state,false)
                setHotkeyLayer(frame, state, nil)
                T.ShowKeypadLegend(frame, nil, frame.HotKey)
                T.StyleButtonFace(frame)
                if entry.bar == 1 then
                    frame:SetParent(mainParent(frame, state.parent, "[vehicleui][overridebar][possessbar] show; hide"))
                    frame:SetIgnoreParentAlpha(true)
                    frame:ClearAllPoints()
                    for _, point in ipairs(state.points) do frame:SetPoint(unpack(point)) end
                    frame:SetScale(state.scale)
                    frame:SetFrameLevel(state.level)
                else
                    if not parking then parking = CreateFrame("Frame", nil, UIParent); parking:Hide() end
                    frame:SetParent(parking)
                end
                state.parked = true
            end
        end
    end
end

-- Use the previous deck's button locations as the starting positions, including
-- any saved deck or mouse drag. Every new anchor is relative to UIParent alone.
local function startingPositions(p, otherCount)
    local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
    if T.char.fourZoneStarter and T.char.layout=="native" then
        local cols,rows=T.ZoneGrid({},p)
        local w,h=cols*SIZE,rows*SIZE
        local items={}
        for _,layer in ipairs(T.layers) do
            items[#items+1]={key=layer,dx=0,dy=0,w=w,h=h,zoom=1,minZoom=0.5}
        end
        local pos=T.ZoneRowPositions(items,T.ZoneRowGap(),0,-sh/2+68+h)
        if pos then
            local scale=pos.Base[3]
            local left,right,top=pos.Base[1],pos.Alt[1]+w*scale,pos.Base[2]
            local above=top+34+T.GetTitleGap()
            local mouseCols=T.char.mouseColumns or 4
            local thumbWidth=T.ThumbGeometry()*SIZE
            pos.Mouse={right-mouseCols*SIZE*scale,above+12/mouseCols*SIZE*scale}
            pos.Pad={left+thumbWidth+12,above+3*SIZE*scale}
            pos.Other={left,above+(4+math.ceil(otherCount/6))*SIZE*scale}
            return pos,scale
        end
    end
    local oldStep = 42 -- Reconstruct the original cluster anchors from the previous deck.
    local strideX = (p.left and 6 or 5)*oldStep + 9
    local strideY = (p.left and 5 or 3)*oldStep + 25
    local padW = p.pad and T.padColumns*oldStep+9 or 0
    local across = strideX*4 + padW + 32 <= sw and 4 or 2
    local deckW = across*strideX + padW + 16
    local othersY = 32 + strideY*(4/across)
    local deckH = othersY + (otherCount > 0 and 20 + math.ceil(otherCount/6)*oldStep or 0)
    local mouseW, mouseH = 4*oldStep + 16, 52 + 3*oldStep
    local scale = math.min(1, (sw-20)/deckW, (sh-60)/deckH)
    local together = (deckW + mouseW + 24)*scale <= sw
    local left = -scale*(deckW + (together and mouseW+12 or 0))/2
    local top = -sh/2 + (100 + deckH)*scale
    local old = T.char.nativePositions or {}
    if old.Deck then left, top = old.Deck[1]-deckW*scale/2, old.Deck[2]+deckH*scale/2 end
    local mx = left + (together and deckW+12 or deckW-mouseW)*scale
    local my = top + (together and 0 or mouseH+7)*scale
    if old.Mouse then mx, my = old.Mouse[1]-mouseW*scale/2, old.Mouse[2]+mouseH*scale/2 end

    local function fromDeck(x, y) return {left + x*scale, top - y*scale} end
    local pos = {Mouse = {mx + 8*scale, my - 44*scale}, Pad = fromDeck(8 + across*strideX, 44),
        Other = fromDeck(8, othersY + 18)}
    for i, layer in ipairs(T.layers) do
        pos[layer] = fromDeck(8 + (i-1)%across*strideX, 44 + math.floor((i-1)/across)*strideY)
    end
    return pos, scale
end

local function dimensions(list)
    if list.cols then return list.cols*SIZE, list.rows*SIZE end
    local cols, rows = 0, 0
    for _, entry in ipairs(list) do
        cols, rows = math.max(cols, entry.col+1), math.max(rows, entry.row+1)
    end
    return cols*SIZE, rows*SIZE
end

local function customPositions(zones, plan, mouse, profile)
    local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
    local pos, order, sizes = {}, {}, {}
    local x, y, rowHeight, width = 0, 0, 0, 0
    local function add(key, list)
        if not list or (#list == 0 and not list.cols) then return end
        local w,h = dimensions(list)
        sizes[key] = {w,h}
        order[#order+1] = key
        if x > 0 and x+w > sw-32 then x, y, rowHeight = 0, y+rowHeight+24, 0 end
        pos[key] = {x,y}
        width, rowHeight = math.max(width,x+w), math.max(rowHeight,h)
        x = x+w+16
    end
    for _, zone in ipairs(zones) do add(zone.id, plan.zones[zone.id]) end
    if mouse then add("Mouse",plan.mouse) end
    add("Pad",plan.pad)
    for _, layer in ipairs(T.padModifiers) do add("Pad"..layer,plan.padLayers[layer]) end
    add("Other",plan.other)
    local height = y+rowHeight
    local scale = math.min(1,(sw-20)/math.max(1,width),(sh-50)/math.max(1,height))
    local top = math.min(sh/2-20, -sh/2+height*scale+80)
    for _, pt in pairs(pos) do pt[1], pt[2] = (pt[1]-width/2)*scale, top-pt[2]*scale end

    local legacy, oldScale = startingPositions(profile,#plan.other)
    local occupied = {}
    local function rect(key, left, topY, zoom)
        local w,h = sizes[key][1]*zoom,sizes[key][2]*zoom
        left = math.max(-sw/2, math.min(left,sw/2-w))
        topY = math.min(sh/2, math.max(topY,-sh/2+h))
        return {left=left,right=left+w,top=topY,bottom=topY-h}
    end
    local function available(a)
        for _, b in ipairs(occupied) do
            if a.left < b.right+6 and a.right+6 > b.left and a.bottom < b.top+6 and a.top+6 > b.bottom then return false end
        end
        return true
    end
    -- Keep hand-placed panels first. New zones try the adjoining edges before
    -- falling back to the packed layout if the available screen space is full.
    for _, key in ipairs(order) do
        local saved = T.char.clusterLayout["Native"..key]
        if saved then occupied[#occupied+1] = rect(key,saved.x,saved.y,saved.scale) end
    end
    for pass=1,2 do
        for _, key in ipairs(order) do
            local home = legacy[key]
            if (home ~= nil) == (pass == 1) and not T.char.clusterLayout["Native"..key] then
                local pt, zoom = home or pos[key], home and math.min(oldScale,scale) or scale
                local best = rect(key,pt[1],pt[2],zoom)
                if not available(best) then
                    local distance
                    local function try(px,py)
                        local candidate = rect(key,px,py,zoom)
                        local d = (candidate.left-pt[1])^2+(candidate.top-pt[2])^2
                        if (not distance or d<distance) and available(candidate) then best,distance=candidate,d end
                    end
                    try(pos[key][1],pos[key][2])
                    for _, r in ipairs(occupied) do
                        try(r.right+12,r.top); try(r.left,r.bottom-18)
                        try(r.left-sizes[key][1]*zoom-12,r.top); try(r.left,r.top+sizes[key][2]*zoom+18)
                    end
                end
                occupied[#occupied+1]=best
                pos[key]={best.left,best.top,zoom}
            end
        end
    end
    return pos, scale, order
end

-- A custom native grid finds homes in the open space between placed panels.
-- Compare its before/after proposals when somebody manually moves a keypad.
-- Keep only those automatic neighbours that would otherwise jump on refresh.
function T.HoldPanelNeighbours(panel,undo)
    if T.char.layout=="dynamic" then
        if panel.clusterKey=="NativeDynamic" then T.HoldReminderParking(panel,undo) end
        return
    end
    local ctx=customContext
    if heldNeighbours and heldNeighbours.ctx~=ctx then heldNeighbours=nil end
    if not ctx or (not not panel.editPreview)~=ctx.preview or heldNeighbours then return end
    local key=panel.clusterKey:match("^Native(.+)$")
    if not key or not ctx.positions[key] then return end
    local candidates={}
    local prefix="TartarusDeck"..(ctx.preview and "Preview" or "").."Native"
    for _,otherKey in ipairs(ctx.order) do
        local other=_G[prefix..otherKey]
        if other and other:IsVisible() and other.zoom and not T.char.clusterLayout[other.clusterKey] then
            candidates[#candidates+1]={key=otherKey,panel=other,x=other.layoutX,y=other.layoutY,scale=other.zoom}
        end
    end
    heldNeighbours={ctx=ctx,candidates=candidates,undo=undo}
end

function T.FinishPanelNeighbours()
    local held=heldNeighbours
    heldNeighbours=nil
    if not held or held.ctx~=customContext then return end
    local ctx=held.ctx
    local positions,scale=customPositions(ctx.zones,ctx.plan,ctx.mouse,ctx.profile)
    for _,home in ipairs(held.candidates) do
        local p=home.panel
        local before,after=ctx.positions[home.key],positions[home.key]
        local function changed(i,fallbackA,fallbackB)
            return math.abs((before[i] or fallbackA)-(after[i] or fallbackB))>0.00001
        end
        if not T.char.clusterLayout[p.clusterKey] and before and after and
            (changed(1) or changed(2) or changed(3,ctx.scale,scale)) then
            -- Its frame is already at this point. Only persist the home: a drag
            -- may be ending as combat hides the arrangement overlay.
            T.RememberPanelPlacement(p.clusterKey)
            if p.editPreview then T.RememberEditChange(p.clusterKey,nil) end
            local at={x=home.x,y=home.y,scale=home.scale}
            T.char.clusterLayout[p.clusterKey]=at
            if held.undo then held.undo[p.clusterKey]={before=false,after=T.CopyPanelPlacement(at)} end
            -- Reinstating an early neighbour can also restore all later homes.
            positions,scale=customPositions(ctx.zones,ctx.plan,ctx.mouse,ctx.profile)
        end
    end
end

local function styleSideCell(labels, background, bezel, modifierName)
    if modifierName and T.char.dynamic.sideIconsOnly then modifierName:Hide() end
    labels:SetShown(not T.char.dynamic.sideIconsOnly)
    background:SetShown(not T.char.dynamic.transparentSides)
    if bezel then bezel:SetShown(not T.char.cleanMode and not T.char.dynamic.transparentSides) end
end

local function previewCells(panel, list, mirrorAliases, side, hidePrefix)
    for _, entry in ipairs(list) do
        local command = entry.command
        local label = T.moveLabels[command]
        local legend = entryLegend(entry, hidePrefix)
        if not legend and entry.bar then
            local chord = GetBindingKey(command)
            legend = chord and GetBindingText(chord, 1)
        end
        if entry.alias and not mirrorAliases and not entry.mirror then
            command, label = nil, "Also"
        end
        local view = T.ButtonView(panel, entry)
        local cell = T.EditPreviewCell(panel, view.col*SIZE, view.row*SIZE, view.scale*SIZE, command, label, T.IsDpadControl(entry.key))
        T.ShowKeypadLegend(cell, not (side and T.char.dynamic.sideIconsOnly or entry.mouseSlot and (T.char.cleanMode or T.char.hideMouseHotkeys)) and legend)
        T.StyleButtonFace(cell, T.db[T.char.active], entry.key or (entry.mouseSlot and "Mouse"..entry.mouseSlot))
        if side then styleSideCell(cell.label, cell.background, nil, cell.tartarusModifierName) end
        T.AttachButtonView(view, cell)
    end
end

local function renderCells(panel, list, host, mirrorAliases, hidePrefix)
    if panel.stock.mirrors then
        for _, b in pairs(panel.stock.mirrors) do b:Hide() end
    end
    for i, entry in ipairs(list) do
        local view = T.ButtonView(host, entry, panel ~= host and panel or nil)
        local cell = cellAt(panel, i, entry, view)
        local face
        T.ShowKeypadLegend(cell, not entry.button and not entry.mirror and not (entry.mouseSlot and (T.char.cleanMode or T.char.hideMouseHotkeys)) and entryLegend(entry, hidePrefix))
        T.StyleButtonFace(cell, T.db[T.char.active], not entry.button and not entry.mirror and (entry.key or (entry.mouseSlot and "Mouse"..entry.mouseSlot)))
        if entry.mirror or (entry.alias and mirrorAliases) then
            local b = T.ShowMirror(panel.stock, i, T.char.active, T.db[T.char.active], entry.key, entry.layer,
                view.col*SIZE, view.row*SIZE, hidePrefix, entry.direct, entry.direct and entryLegend(entry, hidePrefix), view.scale)
            b:SetFrameLevel(cell:GetFrameLevel()+2)
            face = b
            cell:Hide()
        elseif entry.button and view.hidden then
            park({entry})
        elseif entry.button then
            place(entry.button, cell, panel, entry.bar == 1, hidePrefix, view.scale)
            face = entry.button
            host.nativeButtonLevel = math.max(host.nativeButtonLevel, panel.nativeButtonLevel)
            if entry.bar == 1 then host.mainButtons[#host.mainButtons+1] = entry.button end
        end
        T.AttachButtonView(view, cell, face)
    end
    for i = #list+1, #panel.cells do panel.cells[i]:Hide() end
end

local function draw(key, title, list, pos, scale, preview)
    if not list or (#list == 0 and not list.cols) then
        if not preview and groups[key] then groups[key]:Hide() end
        return
    end
    local panel = preview and T.EditPreviewCluster("Native" .. key, title) or panelFor(key, title)
    panel.arrangeKeypad=T.layerNames[key]~=nil or list.zone~=nil
    panel.utilityCells = list.scope and list or nil
    panel.mouseDormant = list.mouseDormant
    scale = pos[3] or scale
    panel.mainButtons, panel.nativeButtonLevel = {}, panel:GetFrameLevel()
    local w, h = dimensions(list)
    if key == "Base" then panel.maxZoom = 3
    elseif list.mouseGroup then
        local saved=T.char.clusterLayout[panel.clusterKey]
        panel.minZoom=math.min(0.5,saved and saved.scale or 1)
    elseif titles[key] or list.zone then
        local saved = T.char.clusterLayout[panel.clusterKey]
        panel.minZoom = math.min(0.3, scale, saved and saved.scale or 1)
    end
    T.PositionCluster(panel, w, h, pos[1], pos[2], scale)
    local first = list[1] or {}
    local layer = list.zone and list.zone.layer or first.layer
    local pad = type(first.key) == "string"
    T.LayerTitle(panel, preview and panel or panel.stock, layer, layer ~= "Base" and not pad, pad, list.zone and title)
    if preview then previewCells(panel, list, false, false, T.char.hideNativePrefixes)
    else renderCells(panel, list, panel, false, layer and T.char.layout == "native" and T.char.hideNativePrefixes) end
    panel:Show()
end

local function driver(frame, condition)
    if frame.visibilityRule ~= condition then
        RegisterStateDriver(frame, "visibility", condition)
        frame.visibilityRule = condition
    end
end

local specialHide = "[petbattle][overridebar][vehicleui][possessbar] hide; "
local function pageFor(host, layer)
    host.pages = host.pages or {}
    local page = host.pages[layer]
    if not page then
        page = CreateFrame("Frame", nil, host.stock, "SecureHandlerStateTemplate")
        page:SetAllPoints(host)
        page.stock, page.cells = page, {}
        host.pages[layer] = page
    end
    return page
end

local function dynamicPanel(key, title, lists, enabled, pos, scale, preview)
    if not lists.Base or #lists.Base == 0 then
        if not preview and groups[key] then groups[key]:Hide() end
        return
    end
    local host = preview and T.EditPreviewCluster("Native"..key, title) or panelFor(key, title)
    host.arrangeKeypad=key=="Dynamic"
    host.clusterName = title
    local w,h = dimensions(lists.Base)
    host.maxZoom = key=="Dynamic" and 3 or nil
    host.mainButtons, host.nativeButtonLevel = {}, host:GetFrameLevel()
    T.PositionCluster(host, w, h, pos[1], pos[2], scale)
    local hidePrefix = T.char.dynamic[key == "Dynamic" and "hideCenterPrefix" or "hidePadPrefix"]
    if key=="Pad" then hidePrefix=T.char.hideNativePrefixes end
    local isPad=key=="Pad" or key=="DynamicPad"
    if preview then
        local layer = T.HeldLayer(enabled)
        if not lists[layer] then layer = "Base" end
        T.LayerTitle(host, host, layer, false, isPad)
        previewCells(host, lists[layer], true, false, hidePrefix)
        return host
    end
    driver(host.stock, specialHide .. "show")
    for _, layer in ipairs(T.layers) do
        local entries = lists[layer]
        if entries then
            local page = pageFor(host, layer)
            page.condition = T.LayerVisibility(layer, enabled)
            page.nativeButtonLevel = page:GetFrameLevel()
            driver(page, page.condition)
            T.LayerTitle(host, page, layer, false, isPad)
            renderCells(page, entries, host, true, hidePrefix)
        elseif host.pages[layer] then driver(host.pages[layer], "hide") end
    end
    host:Show()
    return host
end

local function mirrorLayer(host, body, list)
    for i, entry in ipairs(list) do
        local view = T.ButtonView(host, entry, body)
        local b = T.ShowMirror(body, i, T.char.active, T.db[T.char.active], entry.key, entry.layer,
            view.col*SIZE, view.row*SIZE, T.char.dynamic.hideSidePrefix, nil, nil, view.scale)
        styleSideCell(b.labels, b.background, b.tartarusBezel, b.tartarusModifierName)
        T.AttachButtonView(view, b)
    end
    for i = #list+1, #body.mirrors do body.mirrors[i]:Hide() end
end

local function staticPanel(list, pos, scale, preview)
    local d = T.char.dynamic
    if d.mode ~= "split" and d.mode ~= "rest" then
        if not preview and groups.Static then groups.Static:Hide() end
        return
    end
    local title = d.static == "Base" and "Static Native" or "Static "..d.static
    local panel = preview and T.EditPreviewCluster("NativeStatic", title) or panelFor("Static", title)
    panel.arrangeKeypad=true
    panel.clusterName = title
    local w,h = dimensions(list)
    T.PositionCluster(panel, w, h, pos[1], pos[2], scale)
    T.LayerTitle(panel, preview and panel or panel.stock, d.static, true)
    if preview then previewCells(panel, list, true, true, d.hideSidePrefix); return end
    local body = panel.stock
    driver(body, specialHide .. (d.mode == "rest" and d.hideRest and "[combat] hide; " or "") .. "show")
    mirrorLayer(panel, body, list)
    local blockInCombat = d.mode == "rest" and not d.hideRest
    for _, button in ipairs(body.mirrors) do
        local shield = button.restShield
        if blockInCombat and not shield then
            shield = CreateFrame("Button", nil, button, "SecureHandlerStateTemplate")
            shield:SetAllPoints(button)
            shield:EnableMouse(true)
            shield:SetFrameLevel(button:GetFrameLevel()+12)
            shield.shade = T.Fill(shield, "OVERLAY", 0.12, 0.13, 0.14, 0.55)
            shield:SetScript("OnShow", function() button.icon:SetDesaturated(true) end)
            shield:SetScript("OnHide", function() button.icon:SetDesaturated(false) end)
            button.restShield = shield
        end
        if shield then
            shield.shade:SetShown(not d.transparentSides)
            driver(shield, blockInCombat and "[combat] show; hide" or "hide")
        end
    end
    panel:Show()
end

local function apply(id, p, preview)
    local dynamic = T.char.layout == "dynamic"
    local zones = not dynamic and T.char.nativeZones or nil
    local gridZones = zones or (dynamic and T.DynamicGrids(p))
    local mouse = dynamic or not T.char.hideNativeMouse
    local plan = T.NativePlan(id, p, T.char.mouseColumns, gridZones, not dynamic and T.char.showUnplaced)
    local managed = {}
    for _, layer in ipairs({"Base", "Ctrl"}) do
        for _, barIndex in ipairs(T.rowBars[layer]) do managed[barIndex] = true end
    end
    local expected = {}
    for _, c in pairs(plan.buttons) do
        local button = _G[T.barFrames[c.bar] .. c.index]
        if not button or not button.bar or not button.container or button:IsForbidden() then
            error("Blizzard button unavailable: " .. T.CommandName(c.command), 0)
        end
        c.button = button
        expected[button] = true
    end
    local pager = MainActionBar.ActionBarPageNumber
    if pager then expected[pager] = true end
    for frame, state in pairs(originals) do if not expected[frame] then restore(frame, state) end end

    local pos,scale
    customContext=nil
    if zones then
        local order
        pos,scale,order=customPositions(zones,plan,mouse,p)
        customContext={zones=zones,plan=plan,mouse=mouse,profile=p,positions=pos,order=order,scale=scale,preview=not not preview}
    else pos,scale=startingPositions(p,#plan.other) end
    local _, padColumns = T.PadLayout(p)
    if not preview then park(plan.parked) end
    if dynamic then
        local w,h = dimensions(plan.zones.Base)
        local d = T.char.dynamic
        local keypadScale=math.min(1.45,(UIParent:GetWidth()-32)/w,(UIParent:GetHeight()-32)/h)
        local x,y=-w*keypadScale/2,-UIParent:GetHeight()/2+150*scale+h*keypadScale
        dynamicPanel("Dynamic", "Focus keypad", plan.zones, T.DynamicLayers(), {x,y}, keypadScale, preview)
        staticPanel(plan.zones[d.static], {x+w*keypadScale+12*scale,y}, scale, preview)
        local padPos={x-padColumns*SIZE*scale-12*scale,y}
        dynamicPanel("DynamicPad", "D-pad", plan.padLayers, p.padLayers, padPos, scale, preview)
    else
        local shown = {}
        for _, zone in ipairs(T.Zones()) do
            draw(zone.id, T.ZoneName(zone), plan.zones[zone.id], pos[zone.id], scale, preview)
            shown[zone.id] = true
        end
        if not preview then
            for key, panel in pairs(groups) do
                if (titles[key] or key:match("^Zone%d+$")) and not shown[key] then panel:Hide() end
            end
        end
        local separate=p.separatePadLayers
        dynamicPanel("Pad","D-pad",separate and {Base=plan.pad} or plan.padLayers,
            separate and {} or p.padLayers,pos.Pad,scale,preview)
        for i, layer in ipairs(T.padModifiers) do
            local start = pos["Pad"..layer]
            if not zones then start = {pos.Base[1]+(i-1)*(padColumns*SIZE+12)*scale, pos.Base[2]+(3*SIZE+12)*scale} end
            draw("Pad"..layer, layer.." D-pad", separate and plan.padLayers[layer] or nil, start, scale, preview)
        end
    end
    local mouseList, detached
    if mouse then mouseList,detached=T.MouseGroupLists(plan.mouse,positionUtility) end
    draw("Mouse", "Mouse", mouseList, pos.Mouse, scale, preview)
    local mouseAnchor=mouseList and groups.Mouse
    local activeGroups={}
    for i=1,12 do
        local list=detached and detached[i]
        if list then
            draw(list.key,list.name or "Mouse group "..i,list,pos.Mouse,scale,preview)
            activeGroups[list.key]=true
            mouseAnchor=mouseAnchor or groups[list.key]
        end
    end
    if not preview then
        for key,panel in pairs(groups) do
            if key:match("^MouseGroup") and not activeGroups[key] then panel:Hide() end
        end
        if not mouse then park(plan.mouse) end
    end
    draw("Other", "Other slots", plan.other, pos.Other, scale, preview)
    if preview then return end

    -- Leave the stock bars at their Edit Mode coordinates so frames snapped to
    -- them (bags, tracking bars, etc.) keep their anchors. Mute only the six shells.
    for barIndex in pairs(managed) do
        local bar = _G[T.barFrames[barIndex] .. 1].bar
        if not shells[bar] then shells[bar] = {alpha = bar:GetAlpha(), clicks = bar:IsMouseClickEnabled()} end
        bar:SetAlpha(0)
        bar:SetMouseClickEnabled(false)
    end
    if pager then
        local state = save(pager)
        if T.char.cleanMode and pager.GetAlpha then
            state.pagerAlpha=state.pagerAlpha or pager:GetAlpha()
            pager:SetAlpha(0)
        elseif state.pagerAlpha then
            pager:SetAlpha(state.pagerAlpha)
            state.pagerAlpha=nil
        end
        local anchor = dynamic and groups.Dynamic
        if not dynamic then
            local first = T.Zones()[1]
            anchor = first and groups[first.id] or mouseAnchor or (#plan.pad > 0 and groups.Pad) or (#plan.other > 0 and groups.Other)
        end
        local parent = mainParent(pager, state.parent, not anchor and "[vehicleui][overridebar][possessbar] show; hide" or nil)
        if pager:GetParent() ~= parent then pager:SetParent(parent) end
        pager:SetIgnoreParentAlpha(true)
        pager:ClearAllPoints()
        if anchor then pager:SetPoint("RIGHT", anchor, "LEFT", -4, 0)
        else for _, point in ipairs(state.points) do pager:SetPoint(unpack(point)) end end
    end
end

function T.LayoutNative(preview)
    if InCombatLockdown() then return end
    if appliedLayout and appliedLayout ~= T.char.layout then T.ReleaseNative() end
    appliedLayout = T.char.layout
    local ok, message = pcall(apply, T.char.active, T.db[T.char.active], preview)
    if not ok then
        T.ReleaseNative()
        if T.nativeIssue ~= message then T.Say("Showing backup action buttons. " .. tostring(message)) end
        T.nativeIssue = message
        return false
    end
    T.nativeIssue = nil
    return true
end
