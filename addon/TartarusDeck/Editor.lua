local _, T = ...
local editor
local chooserLayer = "Base"

local function current()
    local id = T.char.active
    return id, T.db[id]
end

local function bindingScope()
    if T.char.specBindingsEnabled then return T.SpecBindingLabel() or "Waiting for talents" end
    return "Shared"
end

local function wrapped(parent, font, x, y, width)
    local fs = T.Text(parent, font, "", x, y)
    fs:SetWidth(width)
    fs:SetJustifyV("TOP")
    fs:SetWordWrap(true)
    return fs
end

local function feedback(message)
    editor.status:SetText(message or "")
    if message and message~="" and editor.panelEditor.inspector:IsVisible() then
        editor.note:SetText(message)
    end
end

local function catalog(includeAbilities)
    local items, seen = {}, {}
    local function add(command, title, detail)
        if seen[command] then return end
        seen[command] = true
        local label = detail and (title .. "   ·   " .. detail) or title
        items[#items + 1] = { command = command, label = label, search = (label .. " " .. command):lower() }
    end
    if includeAbilities then T.AddSnapChoices(add) end
    for bar, prefix in ipairs(T.barPrefixes) do
        for slot = 1, 12 do
            local command = prefix .. slot
            add(command, T.CommandName(command), T.SlotName(T.Slot(command)))
        end
    end
    local others = {}
    for i = 1, GetNumBindings() do
        local command = GetBinding(i)
        if command and not seen[command] and not command:match("^HEADER") then
            others[#others + 1] = {command, T.CommandName(command)}
        end
    end
    table.sort(others, function(a, b) return a[2] < b[2] end)
    for _, item in ipairs(others) do add(item[1], item[2]) end
    return items
end

local function modal(parent, w, h, level, dim)
    local shade = CreateFrame("Frame", nil, parent)
    shade:SetAllPoints()
    shade:SetFrameLevel(parent:GetFrameLevel() + (level or 20))
    shade:EnableMouse(true)
    T.Fill(shade, "BACKGROUND", 0.02, 0.035, 0.05, dim or 0.93)
    local panel = CreateFrame("Frame", nil, shade)
    panel:SetPoint("CENTER")
    panel:SetSize(w, h)
    T.Fill(panel, "BACKGROUND", 0.09, 0.13, 0.16)
    shade.panel = panel
    shade:Hide()
    return shade, panel
end

local function makePicker(e)
    local overlay, panel = modal(e, 444, 384)
    local selectedKey, selectedLayer
    local function storeBinding(command)
        local id,p=current()
        if not overlay:IsShown() or not p or id~=overlay.profileID or overlay.bindingScope~=bindingScope() then return end
        if not e.panelEditor.inspector:CanEdit(selectedKey,selectedLayer) then overlay:Hide(); return end
        local reason=T.EditReason(id,p,selectedKey,selectedLayer)
        if reason then feedback(reason); return end
        local _,err=T.Change(T.KeyBindings(id,p)[selectedLayer],T.BindingKey(id,p,selectedKey),command)
        overlay:Hide()
        feedback(err)
    end
    overlay.title = T.Text(panel, "GameFontNormalLarge", "", 14, 14)
    T.Text(panel, "GameFontHighlightSmall", "Search", 16, 50)
    local search = T.StyleUIText(CreateFrame("EditBox", nil, panel, "InputBoxTemplate"))
    search:SetSize(330, 24)
    search:SetPoint("TOPLEFT", 78, -43)
    search:SetAutoFocus(false)
    overlay.search = search
    local rows, filtered = {}, {}
    local offset, page = 0, 8
    local count = T.Text(panel, "GameFontHighlightSmall", "", 120, 304)
    local empty = T.Text(panel, "GameFontHighlight", "No matches. Try a different name.", 16, 86)
    local previous, following
    local function render()
        for i, row in ipairs(rows) do
            local item = filtered[offset + i]
            row:SetShown(item ~= nil)
            if item then
                row.command = item.command
                row.label:SetText(item.label)
                local ability = item.command:match("^SPELL ") or item.command:match("^MACRO ")
                local texture = (ability or overlay.onPick or T.MenuIcon(item.command)) and T.FaceInfo(item.command)
                T.SetFaceTexture(row.icon,texture,item.command)
                row.icon:SetShown(not not texture)
                row.label:SetPoint("LEFT", texture and 32 or 7, 0)
                row.label:SetWidth(texture and 377 or 399)
            end
        end
        local paged = #filtered > page
        empty:SetShown(#filtered == 0)
        previous:SetShown(paged); following:SetShown(paged); count:SetShown(paged)
        if paged then
            T.Mark(previous,false,offset > 0)
            T.Mark(following,false,offset + page < #filtered)
            count:SetText(("%d–%d of %d"):format(offset + 1, math.min(offset + page, #filtered), #filtered))
        end
    end
    local function turn(step)
        local last = math.max(0, math.floor((#filtered - 1) / page) * page)
        local nextOffset = math.max(0, math.min(last, offset + step * page))
        if nextOffset == offset then return end
        offset = nextOffset
        render()
    end
    local function filter()
        filtered, offset = {}, 0
        local terms = {}
        for word in search:GetText():lower():gmatch("%S+") do terms[#terms + 1] = word end
        local query = search:GetText():match("^%s*(.-)%s*$")
        if overlay.forIcon and query ~= "" then
            local file = tonumber(query:match("^(%d+)$"))
            if file and file > 0 then
                filtered[#filtered+1] = {command="ICON "..query, label="Texture file ID · "..query}
            end
            local info = C_Spell.GetSpellInfo(file or query)
            if info then filtered[#filtered+1] = {command="SPELL "..info.name, label="Spell icon · "..info.name} end
        end
        for _, item in ipairs(overlay.items or {}) do
            local match = true
            for _, word in ipairs(terms) do
                if not item.search:find(word, 1, true) then match = false; break end
            end
            if match then filtered[#filtered + 1] = item end
        end
        render()
    end
    for i = 1, page do
        local row = T.Control(panel, "", 14, 78 + (i - 1) * 27, 416, 25, function(self)
            if overlay.onPick then
                local accept = overlay.onPick
                overlay:Hide()
                accept(self.command)
            else
                storeBinding(self.command)
            end
        end)
        row.label:ClearAllPoints()
        row.label:SetPoint("LEFT", 7, 0)
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(19, 19)
        row.icon:SetPoint("LEFT", 7, 0)
        row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        row.label:SetWidth(399)
        row.label:SetJustifyH("LEFT")
        row.label:SetMaxLines(1)
        rows[i] = row
    end
    panel:EnableMouseWheel(true)
    panel:SetScript("OnMouseWheel", function(_, delta) turn(delta > 0 and -1 or 1) end)
    previous = T.Control(panel, "Previous", 14, 297, 82, 23, function() turn(-1) end)
    following = T.Control(panel, "Next", 348, 297, 82, 23, function() turn(1) end)
    local preset = T.Control(panel, "Use preset", 14, 338, 105, 28, function() storeBinding(nil) end)
    local ordinary = T.Control(panel, "Use WoW binding", 126, 338, 140, 28, function() storeBinding(false) end)
    T.Control(panel, "Cancel", 348, 338, 82, 28, function() overlay:Hide() end)
    local scope=T.Control(panel,"All bindings",14,338,154,28,function()
        overlay.includeAll=not overlay.includeAll
        overlay.items=T.MenuChoices(overlay.includeAll)
        overlay.scope.label:SetText(overlay.includeAll and "Menus only" or "All bindings")
        filter()
    end)
    overlay.scope=scope
    search:SetScript("OnTextChanged", filter)
    search:SetScript("OnEscapePressed", function() overlay:Hide() end)
    overlay:SetScript("OnShow", function(self)
        self.profileID=T.char.active
        if not self.onPick then
            local inspector=e.panelEditor.inspector
            selectedKey,selectedLayer=inspector.key,inspector.layer
            if not inspector:CanEdit(selectedKey,selectedLayer) then self:Hide(); return end
        end
        self.bindingScope=bindingScope()
        self.items = self.menuOnly and T.MenuChoices(false) or catalog(self.onPick or T.char.specBindingsEnabled)
        scope:SetShown(not not self.menuOnly and not self.iconMenu)
        scope.label:SetText("All bindings")
        local group = not self.caption and T.char.specBindingsEnabled and T.SpecBindingLabel()
        self.title:SetText(self.caption or (T.KeyName(selectedKey) .. "   /   " .. T.layerNames[selectedLayer] .. (group and "   /   "..group or "")))
        preset:SetShown(not self.onPick)
        ordinary:SetShown(not self.onPick)
        search:SetText("")
        filter()
        search:SetFocus()
    end)
    overlay:SetScript("OnHide", function(self)
        search:ClearFocus()
        self.items, filtered = nil, {}
        self.onPick,self.caption,self.forIcon,self.menuOnly,self.iconMenu,self.includeAll=nil,nil,nil,nil,nil,nil
    end)
    function overlay:Menus(caption,iconOnly,accept)
        self.menuOnly,self.iconMenu,self.caption,self.onPick=true,iconOnly,caption,accept
        self:Show()
    end
    function overlay:Choose(caption, forIcon, accept)
        self.caption, self.forIcon, self.onPick = caption, forIcon, accept
        self:Show()
    end
    return overlay
end

local function makeCapture(e)
    local overlay, panel = modal(e, 440, 162)
    overlay.title = T.Text(panel, "GameFontNormalLarge", "", 16, 15)
    local help = wrapped(panel, "GameFontHighlight", 16, 48, 408)
    local result = wrapped(panel, "GameFontNormalSmall", 16, 94, 406)
    local profileID,position,owner,bank,scope
    local function valid()
        return overlay:IsShown() and profileID==T.char.active and not InCombatLockdown()
            and scope==bindingScope() and (owner and owner:CanEdit(position,bank)
                or not owner and T.char.editorTab=="Setup" and e.bindingSource=="Setup")
    end
    local function accept(input)
        if not valid() then overlay:Hide(); return end
        if input == "ESCAPE" then overlay:Hide(); return end
        if T.modifiers[input] then return end
        if IsShiftKeyDown() or IsControlKeyDown() or IsAltKeyDown() then
            result:SetText("Release the modifiers and press the control again.")
            return
        end
        local ok, err = T.Learn(position, input)
        if ok then
            overlay:Hide()
            T.UpdateEditor()
            feedback(T.KeyName(position) .. " sends " .. T.Short(input) .. ".")
        else result:SetText(err) end
    end
    overlay:EnableKeyboard(true)
    overlay:SetPropagateKeyboardInput(false)
    local function onButtonDown(_, input) accept(input) end
    overlay:SetScript("OnKeyDown", onButtonDown)
    overlay:SetScript("OnGamePadButtonDown", onButtonDown)
    overlay:EnableMouseWheel(true)
    overlay:SetScript("OnMouseWheel", function(_, n) accept(n > 0 and "MOUSEWHEELUP" or "MOUSEWHEELDOWN") end)
    overlay:SetScript("OnMouseDown", function(_, button)
        local n = button:match("^Button(%d+)$")
        if n then accept("BUTTON" .. n)
        elseif button == "MiddleButton" then accept("BUTTON3") end
    end)
    T.Control(panel, "Restore profile input", 16, 125, 166, 24, function()
        if not valid() then overlay:Hide(); return end
        local _, p = current()
        local ok, err = T.Change(T.PadInputMap(p,position) or p.inputs, position, nil)
        if ok then overlay:Hide(); feedback(T.KeyName(position) .. " now uses its preset input.")
        else result:SetText(err) end
    end)
    T.Control(panel, "Cancel", 342, 125, 82, 24, function() overlay:Hide() end)
    overlay:SetScript("OnShow", function(self)
        self.title:SetText("Learn input   /   " .. T.KeyName(position))
        help:SetText(position=="StickClick" and "Press the key assigned to stick click in Synapse. You can type it on your keyboard or press the stick."
            or T.thumbNames[position]
            and "Press the thumb button by itself. If it controls a Synapse function, give it an unused keystroke in Synapse first."
            or "Press the key by itself, without holding a modifier.")
        result:SetText("")
    end)
    function overlay:Start(control,inspector)
        if InCombatLockdown() or self:IsShown() then return end
        profileID,position,owner,bank,scope=T.char.active,control,inspector,inspector and inspector.layer,bindingScope()
        self:Show()
    end
    return overlay
end

local function makeMouseCapture(e)
    local overlay, panel = modal(e, 462, 218)
    local title = T.Text(panel, "GameFontNormalLarge", "", 16, 14)
    local help = wrapped(panel, "GameFontHighlightSmall", 16, 47, 430)
    local input = T.Text(panel, "GameFontHighlight", "", 16, 84)
    local note = wrapped(panel, "GameFontNormalSmall", 16, 112, 430)
    local function previewChord(chord)
        overlay.chord = chord
        local saved, override = T.MouseOwners(chord, overlay.context)
        overlay.expectedOwner = saved
        input:SetText(T.MouseKeyName(chord))
        local hints = {}
        if saved == overlay.command then
            hints[1] = "Already bound to this slot."
        elseif saved then
            hints[1] = "Currently bound to "..T.CommandName(saved)..". Reassign moves this input to the selected slot."
        end
        if override and override ~= overlay.command then
            hints[#hints+1] = "An active override uses this input for "..T.CommandName(override).."."
        end
        note:SetText(table.concat(hints, "\n"))
        overlay.apply.label:SetText(saved and saved ~= overlay.command and "Reassign" or "Save binding")
        T.Mark(overlay.apply, true, saved ~= overlay.command)
    end
    local function record(raw)
        if raw == "ESCAPE" then overlay:Hide(); return end
        if overlay.mode == "remove" or InCombatLockdown() then return end
        local key = GetConvertedKeyOrButton(raw)
        if not IsKeyPressIgnoredForBinding(key) then previewChord(CreateKeyChordStringUsingMetaKeyState(key)) end
    end
    overlay.apply = T.Control(panel, "Save binding", 188, 174, 141, 29, function()
        if not overlay:IsVisible() then return end
        local ok, why = T.EditMouseBinding(overlay.index, overlay.old, overlay.chord, overlay.expectedOwner, overlay.bindingSet)
        if not ok then note:SetText(why); return end
        e.mouseSelectedKey = overlay.chord
        overlay:Hide()
        T.Refresh()
        feedback(overlay.chord and "Mouse binding saved." or "Mouse binding removed.")
    end)
    local cancel = T.Control(panel, "Cancel", 340, 174, 106, 29, function() overlay:Hide() end)
    overlay:EnableKeyboard(true)
    overlay:SetPropagateKeyboardInput(false)
    overlay:SetScript("OnKeyDown", function(_, raw) record(raw) end)
    for _, target in ipairs({overlay, overlay.apply, cancel}) do
        target:EnableMouseWheel(true)
        target:SetScript("OnMouseDown", function(self, button)
            if self == overlay or button ~= "LeftButton" then record(button) end
        end)
        target:SetScript("OnMouseWheel", function(_, delta) record(delta > 0 and "MOUSEWHEELUP" or "MOUSEWHEELDOWN") end)
    end
    function overlay:Start(mode, presetChord)
        local index = e.selectedMouseIndex
        local _, command, context = T.MouseBindings(index)
        local _, _, _, layer, number = T.MouseSlot(index, T.char.mouseColumns)
        self.mode, self.index, self.command, self.context = mode, index, command, context
        self.old = mode ~= "add" and e.mouseSelectedKey or nil
        self.bindingSet, self.chord, self.expectedOwner = GetCurrentBindingSet(), nil, nil
        title:SetText("Mouse · "..T.layerNames[layer].." "..number)
        if mode == "remove" then
            help:SetText("Remove this input from "..T.CommandName(command).."?")
            input:SetText(T.MouseKeyName(self.old))
            self.apply.label:SetText("Remove binding")
        else
            help:SetText("With the pointer inside the window, press a mouse button, scroll the wheel or press a key. Hold any modifiers you want to include.")
            input:SetText(mode == "change" and ("Replacing "..T.MouseKeyName(self.old)) or "Waiting for input…")
            self.apply.label:SetText("Save binding")
        end
        note:SetText("")
        T.Mark(self.apply, true, mode == "remove")
        if presetChord then previewChord(presetChord) end
        self:Show()
    end
    return overlay
end

local function inspect(b,location)
    local id, p = current()
    if not p then return end
    GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
    GameTooltip:AddLine(T.KeyName(b.key), 0.48, 0.93, 0.75)
    local layer=chooserLayer
    local input = T.Input(id, p, b.key)
    GameTooltip:AddLine(input and ("Sends "..T.Short(input)) or "Input not learned", 0.9, 0.93, 0.95)
    GameTooltip:AddLine(T.CommandName(T.Effective(id, p, b.key, layer)), 1, 1, 1)
    local snap = T.SnapFor(id, b.key, layer)
    if snap then GameTooltip:AddLine("Release  " .. snap.output .. "  ·  " .. T.CommandName(T.SnapRelease(snap)), 0.5, 0.9, 0.72, true) end
    if location then GameTooltip:AddLine(location, 1,.83,.42,true) end
    GameTooltip:Show()
end

local function cap(e, id, x, y, w, h)
    local b = T.Control(e.diagram, "", x, y, w, h, function()
        if not e.keyChooser:IsVisible() or InCombatLockdown() then return end
        e.keyChooser:Hide()
        e.panelEditor.inspector:StartKey(id,chooserLayer)
    end)
    b.key = id
    b.squareKeyArt = true
    b.texture = b:CreateTexture(nil, "ARTWORK")
    b.texture:SetPoint("TOPLEFT", 1, -1)
    b.texture:SetPoint("BOTTOMRIGHT", -1, 1)
    b.texture:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    b.texture:SetAlpha(0.55)
    local name = T.padMarks[id] or tostring(id)
    b.number = T.Text(b, T.thumbNames[id] and "GameFontHighlightSmall" or "NumberFontNormalSmall", name, 4, 3)
    b.label:ClearAllPoints()
    b.label:SetPoint("BOTTOMRIGHT", -4, 4)
    b.label:SetJustifyH("RIGHT")
    if T.thumbNames[id] then
        b.label:SetWidth(w-8)
        b.label:SetMaxLines(1)
        b.label:SetWordWrap(false)
    end
    b:SetScript("OnEnter",function(self)
        T.StartBindingLocator(self,"Keypad",self.key,chooserLayer,inspect)
    end)
    b:SetScript("OnLeave",function(self) T.StopBindingLocator(self); GameTooltip:Hide() end)
    e.caps[id] = b
end

local function changeProfileOption(profile,field,key,value)
    if profile~=T.db[T.char.active] then return end
    local _,err=T.Change(field,key,value)
    feedback(err)
end

-- Buttons and edit boxes own their clicks. Bare card surfaces forward only left drags.
local function dragSurface(frame)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart",function() editor:BeginWindowDrag() end)
    frame:SetScript("OnDragStop",function() editor:EndWindowDrag() end)
end

local function card(parent, x, y, w, h)
    local f = CreateFrame("Frame", nil, parent)
    f:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
    f:SetSize(w, h)
    dragSurface(f)
    T.Fill(f, "BACKGROUND", 0.095, 0.14, 0.17)
    return f
end

local function menuButton(parent, text, x, y, w, click)
    local b = T.Control(parent, text, x, y, w, 29, click)
    b.label:ClearAllPoints()
    b.label:SetPoint("LEFT", 10, 0)
    b.label:SetPoint("RIGHT", b, "RIGHT", -26, 0)
    b.label:SetJustifyH("LEFT")
    local arrow = b:CreateTexture(nil, "ARTWORK")
    b.arrow=arrow
    arrow:SetSize(16, 16)
    arrow:SetPoint("RIGHT", -5, 0)
    arrow:SetTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up")
    return b
end

-- Both entry points use the same modes. Keep the menu owner visible until
-- a choice is made, then close the minimap picker outside combat.
function T.MakeTrainingButton(parent,x,y,width,picker)
    local train=menuButton(parent,"Training",x,y,width,function(button)
        if InCombatLockdown() then return end
        local function start(mode)
            if InCombatLockdown() or not button:IsVisible() then return end
            if picker then picker:Hide() end
            T.StartTraining(mode)
        end
        T.ContextMenu(button,function(_,menu)
            menu:CreateButton("Highlight only",function() start("panels") end)
            menu:CreateButton("Guided",function() start() end)
            menu:CreateButton("Hard",function() start("hard") end)
        end)
    end)
    train:SetScript("OnEnter",function(self)
        GameTooltip:SetOwner(self,"ANCHOR_BOTTOM")
        GameTooltip:AddLine("Training")
        GameTooltip:AddLine("Highlight only lights up a panel ability. Press its binding or click the tile.",1,1,1,true)
        GameTooltip:AddLine("Guided shows the spell and key together.",1,1,1,true)
        GameTooltip:AddLine(("Hard reveals the key after a miss or %d seconds."):format(T.trainingHintDelay),1,1,1,true)
        GameTooltip:AddLine("Practise outside combat. Press Esc to stop.",.44,.96,.74,true)
        GameTooltip:Show()
    end)
    return train
end

local tabNames = {"Panels", "Appearance", "Compass", "Layouts", "Setup"}
local movementNames = {Stick="Analogue stick", WASD="WASD", ESDF="ESDF"}
-- Controls outside the selected panel are available on demand in Setup.
local function makeKeyChooser(e)
    local shade,panel=modal(e,660,336,10,.75)
    e.keyChooser=shade
    T.Text(panel,"GameFontNormalLarge","Other keys",18,19)
    local done=T.Control(panel,"Done",0,0,72,28,function() shade:Hide() end)
    done:ClearAllPoints(); done:SetPoint("TOPRIGHT",-14,-12)
    e.layers={}
    for i,bank in ipairs(T.layers) do
        local choice=bank
        e.layers[choice]=T.Control(panel,T.layerNames[choice],126+(i-1)*71,12,66,28,function()
            chooserLayer=choice
            T.UpdateEditor()
        end)
    end
    shade:EnableKeyboard(true)
    shade:SetPropagateKeyboardInput(false)
    shade:SetScript("OnKeyDown",function(self,input) if input=="ESCAPE" then self:Hide() end end)
    shade:SetScript("OnHide",function() T.StopBindingLocator() end)
    e.diagram = CreateFrame("Frame", nil, panel)
    e.diagram:SetPoint("TOPLEFT",18,-62)
    e.diagram:SetSize(625,260)
    e.keypadTitle = T.Text(e.diagram, "GameFontNormal", "Keypad", 0, 4)
    e.thumbTitle = T.Text(e.diagram, "GameFontNormal", "Thumb buttons", 342, 4)
    e.padTitle = T.Text(e.diagram, "GameFontNormal", "D-pad", 478, 4)
    e.caps = {}
    local xs = {0, 66, 118, 170, 222, 274}
    local widths = {61, 47, 47, 47, 47, 47}
    for row=0,2 do
        for col=1,6 do cap(e,row*6+col,xs[col],29+row*43,widths[col],38) end
    end
    for col=1,5 do cap(e,18+col,xs[col],158,col==5 and 99 or widths[col],38) end
    for col=1,4 do cap(e,23+col,xs[col],201,col==4 and 101 or widths[col],38) end
    for _, id in ipairs(T.stickDirections) do
        local xy=T.cross[id]
        cap(e,id,478+(xy[1]-1)*45,43+xy[2]*45,43,43)
    end
    e.stickText=wrapped(e.diagram,"GameFontHighlightSmall",342,202,268)
    local cols,rows=T.ThumbGeometry()
    local pitch=math.min(40,117/cols,155/rows)
    for i,id in ipairs(T.thumbControls) do
        local col,row,diameter=T.ThumbGeometry(i)
        local side=pitch*diameter-2
        cap(e,id,342+(117-cols*pitch)/2+col*pitch,34+row*pitch,side,side)
        local b=e.caps[id]
        b.label:ClearAllPoints(); b.label:SetPoint("BOTTOM",0,5)
        b.label:SetWidth(side-6); b.label:SetJustifyH("CENTER")
        b.number:ClearAllPoints(); b.number:SetPoint("TOP",0,-5)
    end
end

local function inspectMouse(b,location,slot,occupied)
    local _,_,command,mod,row=T.MouseSlot(b.mouseIndex,T.char.mouseColumns)
    GameTooltip:SetOwner(b,"ANCHOR_RIGHT")
    if occupied then
        GameTooltip:SetAction(slot)
        if T.EquipmentState(slot) then GameTooltip:AddLine("Equipped",.45,1,.63) end
    end
    GameTooltip:AddLine("Mouse · "..T.layerNames[mod].." "..row, .48,.93,.75)
    GameTooltip:AddLine(T.CommandName(command),1,1,1)
    if not occupied then GameTooltip:AddLine("Empty action slot",.80,.83,.86) end
    local inputs=T.MouseBindings(b.mouseIndex)
    for i,chord in ipairs(inputs) do inputs[i]=T.MouseKeyName(chord) end
    GameTooltip:AddLine(#inputs>0 and table.concat(inputs," / ") or "No key bound",.8,.85,.90)
    GameTooltip:AddLine(location,1,.83,.42,true)
    GameTooltip:Show()
end

local function makeMouseGrid(e)
    e.selectedMouseIndex = 1
    e.mouseDiagram = CreateFrame("Frame", nil, e.mouseBindings)
    e.mouseDiagram:SetPoint("TOPLEFT", 20, -169)
    e.mouseDiagram:SetSize(522, 247)
    T.Text(e.mouseDiagram, "GameFontNormal", "Mouse panel", 0, 4)
    e.mouseCaps = {}
    for i=1,12 do
        local index = i
        local b = T.Control(e.mouseDiagram, "", 0, 0, 77, 31, function()
            if e.selectedMouseIndex ~= index then e.mouseSelectedKey = nil end
            e.selectedMouseIndex = index
            feedback(""); T.UpdateEditor()
        end)
        b.icon = b:CreateTexture(nil,"ARTWORK")
        b.squareKeyArt = true
        b.icon:SetAllPoints(); b.icon:SetTexCoord(0.07,0.93,0.07,0.93); b.icon:SetAlpha(0.40)
        b.binding = T.StyleUIText(b:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall"))
        b.binding:SetPoint("BOTTOM", 0, 2)
        b.binding:SetJustifyH("CENTER")
        b.binding:SetMaxLines(1)
        b.binding:SetWordWrap(false)
        b.mouseIndex=index
        b:HookScript("OnEnter",function(self)
            T.StartBindingLocator(self,"Mouse",self.mouseIndex,nil,inspectMouse)
        end)
        b:HookScript("OnLeave",function(self) T.StopBindingLocator(self) end)
        e.mouseCaps[i] = b
    end
end

local function openMouseLabels(button)
    T.ContextMenu(button,function(_,menu)
        local function option(label,field,update)
            menu:CreateCheckbox(label,function() return not T.char[field] end,function()
                if InCombatLockdown() then return end
                T.char[field]=not T.char[field] or nil
                update()
            end)
        end
        menu:CreateTitle("Mouse button labels")
        option("Slot names and bindings in editor","hideMouseDiagramLabels",T.UpdateEditor)
        option("Hotkeys on mouse panels","hideMouseHotkeys",T.Refresh)
        option("Macro names on mouse panels","hideMouseMacros",T.Refresh)
        menu:CreateDivider()
        menu:CreateButton("Icons only",function()
            if InCombatLockdown() then return end
            T.char.hideMouseDiagramLabels,T.char.hideMouseHotkeys,T.char.hideMouseMacros=true,true,true
            T.Refresh()
        end)
    end)
end

local function openFishingGear(e,button)
    local index = e.selectedMouseIndex
    local target = T.MouseFishingTarget(index)
    local function selected()
        return e.mouseDetails:IsVisible() and e.selectedMouseIndex == index and T.char.active == target.profile
    end
    T.ContextMenu(button,function(_, menu)
        menu:CreateTitle("Fishing gear · "..e.mouseName)
        if not target.slot then menu:CreateTitle("Select an action-bar slot."); return end
        if C_ActionBar.HasAction(target.slot) or GetActionInfo(target.slot) then
            menu:CreateTitle("This slot already has an action.")
            local picker = menu:CreateButton("Select an empty mouse slot")
            local found = false
            for i=1,#e.mouseCaps do
                local choice = i
                local _,_,command,mod,row = T.MouseSlot(i,T.char.mouseColumns)
                local slot = T.Slot(command)
                if slot and not C_ActionBar.HasAction(slot) and not GetActionInfo(slot) then
                    found = true
                    picker:CreateButton(T.layerNames[mod].." "..row,function()
                        if not selected() then return end
                        e.selectedMouseIndex,e.mouseSelectedKey = choice,nil
                        T.UpdateEditor()
                        feedback("Open Fishing gear to choose an action for "..e.mouseName..".")
                    end)
                end
            end
            if not found then picker:CreateTitle("All mouse slots are occupied.") end
            return
        end
        local choices = T.FishingChoices()
        menu:CreateTitle("Place an action on this button")
        local other, suggested
        for _, entry in ipairs(choices) do
            local choice = entry
            local group = menu
            if choice.priority == 3 then
                other = other or menu:CreateButton("Other saved equipment sets")
                group = other
            else
                suggested = true
            end
            local label = (choice.kind == "item" and "Pole · " or "Set · ")..choice.name
            group:CreateButton(label,function()
                if not selected() then return end
                local ok,err = T.PlaceFishingAction(target,choice)
                T.UpdateEditor()
                feedback(ok and (choice.name.." added to "..e.mouseName..". Click the action to equip it, or add a binding.") or err)
            end)
        end
        if not suggested then menu:CreateTitle("Carry a fishing pole or save a Fishing equipment set.") end
    end)
end

local function makeMouseDetails(e, page)
    local box = card(page, 660, 169, 360, 274)
    e.mouseDetails = box
    e.mouseTitle = T.Text(box, "GameFontNormalLarge", "", 14, 12)
    e.mouseSlot = T.Text(box, "GameFontHighlightSmall", "", 14, 40)
    e.mouseAction = wrapped(box, "GameFontHighlight", 14, 62, 290)
    e.mouseAction:SetMaxLines(2)
    T.Text(box, "GameFontNormalSmall", "Current bindings", 14, 104)
    e.mouseCurrent = menuButton(box, "", 14, 124, 290, function(button)
        T.ContextMenu(button, function(_, menu)
            for _, chord in ipairs(T.MouseBindings(e.selectedMouseIndex)) do
                menu:CreateRadio(T.MouseKeyName(chord), function(v) return e.mouseSelectedKey == v end,
                    function(v) e.mouseSelectedKey = v; T.UpdateEditor() end, chord)
            end
        end)
    end)
    e.mouseAdd = T.Control(box, "Add binding", 14, 163, 99, 29, function() e.mouseCapture:Start("add") end)
    e.mouseChange = T.Control(box, "Change", 120, 163, 87, 29, function() e.mouseCapture:Start("change") end)
    e.mouseRemove = T.Control(box, "Remove", 214, 163, 90, 29, function() e.mouseCapture:Start("remove") end)
    e.mouseScope = T.Text(box, "GameFontHighlightSmall", "", 14, 205)
    e.mouseFishing = menuButton(box,"Fishing gear…",14,232,145,function(button) openFishingGear(e,button) end)
    e.mouseShiftClick = T.Control(box,"Bind Shift + wheel click…",166,232,180,29,function()
        if InCombatLockdown() then return end
        local _,command,context = T.MouseBindings(e.selectedMouseIndex)
        local saved,override = T.MouseOwners("SHIFT-BUTTON3",context)
        if saved == command and (not override or override == command) then
            feedback("Shift + wheel click is already bound to this mouse slot.")
        elseif saved or override then
            feedback("Shift + wheel click already controls "..T.CommandName(override or saved)..". Use Add binding to review it.")
        else
            e.mouseCapture:Start("add","SHIFT-BUTTON3")
        end
    end)
end

local function thumbPanelToggle(parent, x, y, width)
    local b = T.Control(parent, "", x, y, width, 29, function()
        local _, p = current()
        if not p or InCombatLockdown() then return end
        p.thumbPanel = not p.thumbPanel
        T.Refresh()
    end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Thumb panel")
        GameTooltip:AddLine("Show HyperShift, Keymap Cycle and Profile Cycle on a separate panel. Hold a modifier to see its actions and cooldowns.", 1, 1, 1, true)
        GameTooltip:AddLine("Choose the hardware circles, a straight row or a column in Appearance.", 0.76, 0.8, 0.84, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
end

local function makeSetupPage(e,page)
    e.bindingSource,e.bindingSources="Setup",{}
    for i,entry in ipairs({{"Setup","Keypad & stick"},{"Mouse","Mouse"}}) do
        local source,label=unpack(entry)
        e.bindingSources[source]=T.Control(page,label,20+(i-1)*167,118,159,32,function()
            e.bindingSource=source
            feedback("")
            T.UpdateEditor()
        end)
    end
    e.mouseBindings=CreateFrame("Frame",nil,page)
    e.mouseBindings:SetAllPoints(page)
    e.bindingSetup=CreateFrame("Frame",nil,page)
    e.bindingSetup:SetAllPoints(page)
    e.otherKeys=T.Control(e.bindingSetup,"Other keys…",847,118,173,32,function()
        if InCombatLockdown() or not T.db[T.char.active] then return end
        if not e.keyChooser then makeKeyChooser(e) end
        e.keyChooser:Show()
        T.UpdateEditor()
    end)
    e.otherKeys:HookScript("OnEnter",function(b)
        GameTooltip:SetOwner(b,"ANCHOR_BOTTOM")
        GameTooltip:SetText("Other keys")
        GameTooltip:AddLine("Choose a key, thumb button or D-pad direction that isn't on your panels.",1,1,1,true)
        GameTooltip:Show()
    end)
    makeMouseGrid(e)
    page = e.mouseBindings
    makeMouseDetails(e, page)
    e.moreTools = false
    e.mouseTools = T.Control(page,"More tools",870,124,150,28,function()
        e.moreTools = not e.moreTools
        T.UpdateEditor()
    end)
    e.manageMouseGroups=T.Control(page,"Manage groups…",679,124,180,28,function() T.OpenMouseGroupEditor() end)
    e.mouseLabels=menuButton(page,"Mouse labels…",463,124,205,openMouseLabels)
    e.mouseHint = wrapped(page, "GameFontHighlightSmall", 204, 470, 700)
    e.quickMouseBind = T.Control(page, "WoW Quick Keybind", 20, 469, 167, 29, function()
        if InCombatLockdown() then return end
        if not QuickKeybindFrame then C_AddOns.LoadAddOn("Blizzard_QuickKeybind") end
        if QuickKeybindFrame then e:Hide(); QuickKeybindFrame:Show()
        else feedback("Open Quick Keybind Mode in WoW's Keybindings options.") end
    end)
end

local function makeThumbMenu(e)
    local inspector=e.panelEditor.inspector
    e.thumbMenu=menuButton(inspector.panel,"Menu action",250,12,137,function(button)
        local id,p=current()
        local control,mod,scope=inspector.key,inspector.layer,bindingScope()
        local function valid()
            return scope==bindingScope() and T.char.active==id and inspector:CanEdit(control,mod)
        end
        if not p or not valid() then return end
        local function assign(choice)
            if not valid() then return end
            local ok,err=T.BindThumbMenu(id,control,mod,choice)
            feedback(err or (ok and T.MenuTitle(choice).." assigned to "..T.KeyName(control).." · "..T.layerNames[mod].."."))
        end
        local function pick(iconOnly)
            if not valid() then return end
            local title=(iconOnly and "Menu icon" or "Menu action").."  /  "..T.KeyName(control).."  /  "..T.layerNames[mod]
            e.picker:Menus(title,iconOnly,iconOnly and function(choice) if valid() then T.SetThumbIcon(id,control,mod,choice) end end or assign)
        end
        T.ContextMenu(button,function(_,menu)
            menu:CreateTitle(T.KeyName(control).." · "..T.layerNames[mod])
            if control=="StickClick" and not T.KeypadControlEnabled(p,control,mod) then
                menu:CreateButton("Enable "..T.layerNames[mod].." on this D-pad",function()
                    if valid() then changeProfileOption(p,p.padLayers,mod,true) end
                end)
                return
            end
            menu:CreateButton("Browse all WoW menus…",function() pick(false) end)
            for _,choice in ipairs(T.thumbDefaults) do
                local command=choice
                menu:CreateButton(T.MenuTitle(command),function() assign(command) end)
            end
            menu:CreateButton("Use WoW binding",function()
                if valid() then
                    local ok,err=T.BindThumbMenu(id,control,mod,false)
                    feedback(err or (ok and "Using the saved WoW binding on this layer."))
                end
            end)
            menu:CreateDivider()
            menu:CreateButton("Choose icon only…",function() pick(true) end)
            menu:CreateButton("Use matching icon",function() if valid() then T.SetThumbIcon(id,control,mod,nil) end end)
            if T.thumbNames[control] and mod=="Base" then
                menu:CreateDivider()
                menu:CreateButton("Set HS to Bags, KM to Character, PF to Quest Log",function()
                    if not valid() then return end
                    local ok,err=T.BindThumbMenu(id,nil,"Base")
                    feedback(err or (ok and "Native thumb menus assigned. Use Learn input for any unlearned button."))
                end)
            end
        end)
    end)
end

local function makeBindingSetup(e)
    local movement = card(e.bindingSetup,20,169,491,310)
    local options = card(e.bindingSetup,523,169,497,310)
    T.Text(movement,"GameFontNormalLarge","Stick and D-pad",16,16)
    T.Text(options,"GameFontNormalLarge","Keypad options",16,16)
    T.Text(movement,"GameFontHighlightSmall","Match the movement keys in your Synapse profile.",16,91)
    T.Text(movement,"GameFontHighlightSmall","Enable direction bindings or learn a stick click.",16,174)
    e.padHint = T.Text(movement,"GameFontHighlightSmall","Choose which modifiers change direction bindings.",16,257)
    T.Text(options,"GameFontHighlightSmall","Switch bindings automatically when you change talents.",16,91)
    T.Text(options,"GameFontHighlightSmall","Show the three thumb buttons on their own panel.",16,174)
    T.Text(options,"GameFontHighlightSmall","Show names like Shift and Ctrl on the keys that send them.",16,257)
    e.specBindings = T.Control(options, "", 16, 52, 465, 29, function()
        local ok,err=T.SetSpecBindingsEnabled(not T.char.specBindingsEnabled)
        feedback(not ok and err)
    end)
    e.specBindings:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self,"ANCHOR_BOTTOM")
        GameTooltip:AddLine("Spec bindings")
        GameTooltip:AddLine("Save separate keypad bindings for this character’s Primary and Secondary talents. Switching talents loads that set automatically.",1,1,1,true)
        local hint = T.char.specBindingsEnabled and "Click to use shared bindings."
            or T.char.specBindings and "Click to use your saved spec bindings again."
            or "Click to start with a copy of your current bindings."
        GameTooltip:AddLine(hint,0.6,0.86,0.76,true)
        GameTooltip:Show()
    end)
    e.specBindings:SetScript("OnLeave", function() GameTooltip:Hide() end)
    e.modifierNames=T.Control(options,"Modifier names",16,218,465,29,function()
        local _,p=current()
        if p and not InCombatLockdown() then p.showModifierNames=not p.showModifierNames or nil; T.Refresh() end
    end)
    e.move = menuButton(movement, "", 16, 52, 459, function(button)
        local _, p = current()
        if not p then return end
        T.ContextMenu(button, function(_, menu)
            menu:CreateTitle("Movement")
            for _, id in ipairs({"Stick", "WASD", "ESDF"}) do
                menu:CreateRadio(movementNames[id], function(v) return p.move == v end, function(v) changeProfileOption(p,p,"move",v) end, id)
            end
        end)
    end)
    e.dpad = menuButton(movement,"",16,135,459,function(button)
        local _,p=current()
        if not p then return end
        T.ContextMenu(button,function(_,menu)
            menu:CreateTitle("Joystick buttons")
            for _,ways in ipairs({0,4,8}) do
                menu:CreateRadio(ways==0 and "Off" or ways.."-way D-pad",
                    function(v) return (p.pad and p.padWays or 0)==v end,
                    function(v) local _,err=T.SetPadWays(p,v); feedback(err) end,ways)
            end
            if p.pad then
                menu:CreateDivider()
                menu:CreateButton("Calibrate directions…",function() if p==T.db[T.char.active] then T.OpenStickAngle("pad") end end)
                menu:CreateButton(p.inputs.StickClick and "Change stick click input…" or "Learn stick click…",function()
                    if p==T.db[T.char.active] then e.capture:Start("StickClick") end
                end)
                if p.inputs.StickClick then
                    menu:CreateButton("Disable stick click",function()
                        changeProfileOption(p,p.inputs,"StickClick",nil)
                    end)
                end
            end
        end)
    end)
    e.keypadThumbPanel = thumbPanelToggle(options,16,135,465)
    e.padLayers = menuButton(movement, "D-pad modifiers", 16, 218, 459, function(button)
        local _, p = current()
        if not p or not p.pad then return end
        T.ContextMenu(button, function(_, menu)
            menu:CreateTitle("Enable direction bindings on these layers")
            for _, name in ipairs(T.padModifiers) do
                menu:CreateCheckbox(name, function(id) return p.padLayers[id] end,
                    function(id) changeProfileOption(p,p.padLayers,id,not p.padLayers[id] or nil) end, name)
            end
            if T.char.layout=="native" then
                menu:CreateDivider()
                menu:CreateCheckbox("Show each layer as a separate D-pad",function() return p.separatePadLayers end,function()
                    if p==T.db[T.char.active] and not InCombatLockdown() then p.separatePadLayers=not p.separatePadLayers or nil; T.Refresh() end
                end)
            end
        end)
    end)
end

local function makeAppearancePage(e, page)
    local display = T.MakeAppearanceGallery(e,page,card,menuButton)
    local box = card(display,20,169,491,257)
    local layout = card(display,523,169,497,257)
    T.Text(box,"GameFontNormalLarge","Key labels",16,18)
    T.Text(layout,"GameFontNormalLarge","Panel layout",16,18)
    local function chooseLabels(mode, offset)
        local _, p = current()
        if InCombatLockdown() or not p then return end
        p.keyLabels = mode
        if offset then p.numberOffset = offset end
        T.Refresh()
    end
    e.keyboardLabels = T.Control(box, "Keyboard keys", 16, 60, 125, 29, function() chooseLabels(nil) end)
    e.tartarusLabels = T.Control(box, "Tartarus numbers", 148, 60, 153, 29, function() chooseLabels("physical") end)
    e.numberOffset = menuButton(box, "", 308, 60, 164, function(button)
        local _, p = current()
        if not p or p.keyLabels == "physical" then return end
        T.ContextMenu(button, function(_, menu)
            menu:CreateTitle("Keyboard number offset")
            local function choose(n)
                if p ~= T.db[T.char.active] or p.keyLabels == "physical" then return end
                chooseLabels(n ~= 0 and "offset" or nil, n ~= 0 and n or nil)
            end
            menu:CreateRadio("Actual keys", function() return p.keyLabels ~= "offset" end, choose, 0)
            for _, n in ipairs({-2, -1, 1, 2, 3, 4, 5}) do
                menu:CreateRadio(("%+d  ·  1 → %d"):format(n, 1+n),
                    function(v) return p.keyLabels == "offset" and p.numberOffset == v end, choose, n)
            end
        end)
    end)
    e.nativePrefixes = menuButton(box,"",16,105,292,function(button)
        if InCombatLockdown() then return end
        if T.char.layout=="native" then
            T.char.hideNativePrefixes=not T.char.hideNativePrefixes or nil
            T.Refresh()
            return
        end
        T.ContextMenu(button,function(_,menu)
            menu:CreateTitle("Hide modifier prefixes on")
            local d=T.char.dynamic
            local fields={{"hideCenterPrefix","Focus keypad"},{"hidePadPrefix","D-pad and thumb buttons"}}
            if d.mode~="single" then fields[#fields+1]={"hideSidePrefix","Extra fixed panel"} end
            for _,pair in ipairs(fields) do
                menu:CreateCheckbox(pair[2],function(k) return d[k] end,function(k)
                    if not InCombatLockdown() then d[k]=not d[k] or nil; T.Refresh() end
                end,pair[1])
            end
        end)
    end)
    e.copyLayout = menuButton(layout, "Copy arrangement", 16, 150,222, function(button)
        T.ContextMenu(button, function(_, menu)
            menu:CreateTitle("Copy these panel positions and sizes")
            local target = T.char.layout == "native" and "Focus" or "Native zones"
            menu:CreateButton("Copy to "..target, function() feedback(T.CopyArrangement()) end)
            if T.char.arrangementUndo then
                menu:CreateDivider()
                menu:CreateButton("Undo last copy", function() feedback(T.UndoArrangementCopy()) end)
            end
        end)
    end)
    e.left = T.Control(layout, "", 16, 60, 222, 29, function()
        local _, p = current(); if p then changeProfileOption(p,p,"left",not p.left) end
    end)
    e.mouseLayout = menuButton(layout, "", 16, 105, 222, function(button)
        T.ContextMenu(button, function(_, menu)
            menu:CreateTitle("Mouse layout")
            for _, cols in ipairs({4, 3, 6, 2}) do
                menu:CreateRadio(("%d × %d"):format(cols, 12/cols), function(n) return n == T.char.mouseColumns end,
                    function(n)
                        if InCombatLockdown() then return end
                        T.char.mouseColumns = n; T.Refresh()
                    end, cols)
            end
        end)
    end)
    e.hideUnused = T.Control(layout, "", 248, 60, 232, 29, function()
        if InCombatLockdown() then return end
        T.char.hideUnused = not T.char.hideUnused or nil
        T.Refresh()
    end)
    e.hideUnused:SetScript("OnEnter",function(button)
        GameTooltip:SetOwner(button,"ANCHOR_RIGHT")
        GameTooltip:AddLine("Hide unused buttons")
        GameTooltip:AddLine("Empty action slots and unbound controls reappear when assigned. Move buttons shows every position for editing.",1,1,1,true)
        GameTooltip:Show()
    end)
    e.hideUnused:SetScript("OnLeave",function() GameTooltip:Hide() end)
    e.mouseGroups=T.Control(layout,"Mouse groups…",248,105,232,29,T.OpenMouseGroups)
    local companion = card(display,20,441,1000,66)
    e.legacyBridge=companion
    T.Text(companion,"GameFontHighlight","Legacy profile bridge",16,24)
    e.syncStatus = T.Text(companion,"GameFontHighlightSmall","",200,25)
    e.syncApply = T.Control(companion,"Sync preset now",558,18,204,30,function()
        TartarusDeck_Command("sync apply")
    end)
    e.syncToggle = T.Control(companion,"",778,18,206,30,function()
        if not InCombatLockdown() then T.StickAngle.Follow(T.db.followSynapse == false); T.UpdateEditor() end
    end)
end

local function makeEditor()
    local e = CreateFrame("Frame", "TartarusDeckEditor", UIParent)
    e:SetSize(1040, 565)
    e:SetPoint("CENTER")
    e:SetMovable(true)
    e:RegisterForDrag("LeftButton")
    function e:BeginWindowDrag()
        self.dragging=true
        self:StartMoving()
    end
    function e:EndWindowDrag()
        if not self.dragging then return end
        self:StopMovingOrSizing()
        self:SetUserPlaced(false)
        self.dragging=nil
        local x,y=self:GetCenter()
        local cx,cy=UIParent:GetCenter()
        if x and cx then
            local scale=self:GetScale()
            T.char.editorPosition={(x*scale-cx)/UIParent:GetWidth(),(y*scale-cy)/UIParent:GetHeight()}
        end
    end
    e:SetScript("OnDragStart",e.BeginWindowDrag)
    e:SetScript("OnDragStop",e.EndWindowDrag)
    local function fit(self)
        local width,height=UIParent:GetWidth(),UIParent:GetHeight()
        local scale=math.min(1,(width-16)/self:GetWidth(),(height-16)/self:GetHeight())
        self:SetScale(scale)
        local pos=T.char.editorPosition or {}
        local dx=math.max(0,(width-self:GetWidth()*scale)/2)
        local dy=math.max(0,(height-self:GetHeight()*scale)/2)
        local x=math.max(-dx,math.min(dx,(tonumber(pos[1]) or 0)*width))
        local y=math.max(-dy,math.min(dy,(tonumber(pos[2]) or 0)*height))
        self:ClearAllPoints()
        self:SetPoint("CENTER",UIParent,"CENTER",x/scale,y/scale)
    end
    e:SetScript("OnShow",fit)
    e:RegisterEvent("DISPLAY_SIZE_CHANGED")
    e:RegisterEvent("UI_SCALE_CHANGED")
    e:SetScript("OnEvent",function(self) if self:IsShown() then fit(self) end end)
    e:SetFrameStrata("DIALOG")
    e:SetClampedToScreen(true)
    e:EnableMouse(true)
    T.Fill(e, "BACKGROUND", 0.055, 0.085, 0.105)
    local icon = e:CreateTexture(nil,"ARTWORK")
    icon:SetSize(32,32)
    icon:SetPoint("TOPLEFT",20,-13)
    icon:SetTexture("Interface\\AddOns\\TartarusDeck\\MinimapIcon")
    T.Text(e, "GameFontNormalHuge", "Tartarus Deck", 62, 16)
    T.MakeTrainingButton(e,270,16,120)
    local close = CreateFrame("Button", nil, e, "UIPanelCloseButton")
    close:SetSize(32,32)
    close:SetPoint("TOPRIGHT", -4, -5)
    close:SetScript("OnClick", function() e:Hide() end)
    UISpecialFrames[#UISpecialFrames+1] = "TartarusDeckEditor"
    T.Text(e, "GameFontHighlightSmall", "Binding profile", 448, 24)
    e.profiles = {}
    local x = 555
    for _, value in ipairs({"wow", "sweetie", "dpad", "off"}) do
        local id = value
        local width = id == "off" and 58 or 110
        e.profiles[id] = T.Control(e,T.profileLabels[id],x,16,width,28,function() feedback(""); T.Select(id) end)
        e.profiles[id]:SetScript("OnEnter",function(self)
            GameTooltip:SetOwner(self,"ANCHOR_BOTTOM")
            GameTooltip:AddLine(T.profileLabels[id])
            local p=T.db[id]
            if p then
                GameTooltip:AddLine("Movement · "..(movementNames[p.move] or p.move),1,1,1)
                if T.StickAngle.HasLegacyCompanion() and T.db.followSynapse ~= false then GameTooltip:AddLine("Synapse preset link · "..T.names[id],0.6,0.86,0.76) end
            else GameTooltip:AddLine("Use your regular WoW bindings and action bars.",1,1,1) end
            GameTooltip:Show()
        end)
        e.profiles[id]:SetScript("OnLeave",function() GameTooltip:Hide() end)
        x = x+width+5
    end
    e.tabs, e.pages = {}, {}
    for i,name in ipairs(tabNames) do
        local tab = name
        local page = CreateFrame("Frame", nil, e)
        page:SetAllPoints(e)
        e.pages[name] = page
        local b = T.Control(e,name,20+(i-1)*165,66,157,32,function()
            T.char.editorTab = tab; feedback(""); T.UpdateEditor()
        end)
        b.line = b:CreateTexture(nil,"OVERLAY")
        b.line:SetColorTexture(0.43,0.88,0.72)
        b.line:SetPoint("BOTTOMLEFT"); b.line:SetPoint("BOTTOMRIGHT"); b.line:SetHeight(2)
        e.tabs[name] = b
    end
    local divider=e:CreateTexture(nil,"ARTWORK")
    divider:SetColorTexture(0.21,0.29,0.32)
    divider:SetPoint("TOPLEFT",20,-105); divider:SetPoint("TOPRIGHT",-20,-105); divider:SetHeight(1)
    e.arrange=T.Control(e,"Arrange panels",854,66,166,32,function() T.ToggleArrangement(true) end)
    makeSetupPage(e,e.pages.Setup)
    makeBindingSetup(e)
    e.panelEditor = T.MakePanelEditor(e,e.pages.Panels,card,modal,menuButton)
    makeThumbMenu(e)
    makeAppearancePage(e,e.pages.Appearance)
    e.library = T.MakeLayoutLibrary(e.pages.Layouts,card,menuButton)
    T.MakeCompassPage(e,e.pages.Compass,card,menuButton)
    e.status = wrapped(e, "GameFontNormalSmall", 20, 533, 1000)
    e.picker, e.capture = makePicker(e), makeCapture(e)
    e.mouseCapture = makeMouseCapture(e)
    -- Only the topmost dialog handles Escape or typed input.
    local inspector=e.panelEditor.inspector
    local function onChild(dialog)
        dialog:HookScript("OnShow",function() inspector:EnableKeyboard(false) end)
        dialog:HookScript("OnHide",function() inspector:EnableKeyboard(true) end)
    end
    onChild(e.picker); onChild(e.capture)
    e.wireKeyDialog=onChild
    inspector:HookScript("OnHide",function()
        e.picker:Hide()
        e.capture:Hide()
        if e.snapEditor then e.snapEditor:Hide() end
        inspector:EnableKeyboard(true)
    end)
    e:SetScript("OnHide", function()
        T.StopBindingLocator()
        if e.dragging then e:EndWindowDrag() end
        e.capture:Hide(); e.picker:Hide(); e.mouseCapture:Hide()
        if e.keyChooser then e.keyChooser:Hide() end
        if e.groupEditor then e.groupEditor:Hide() end
        e.panelEditor.picker:Hide()
        e.panelEditor.inspector:Hide()
        e.panelEditor.actionSources:Hide()
        if e.snapEditor then e.snapEditor:Hide() end
        if e.stickPanel then e.stickPanel:Hide() end
        if e.padCalibration then e.padCalibration:Hide() end
    end)
    e:Hide()
    return e
end

function T.RefreshEquipmentDetail()
    if not editor or not editor.mouseDetails:IsVisible() then return end
    local slot = T.Slot(select(3,T.MouseSlot(editor.selectedMouseIndex,T.char.mouseColumns)))
    local equipped,name = T.EquipmentState(slot)
    local action = T.MouseActionDescription(slot)
    if name and action == "Equipment set" then action = action.." · "..name end
    if equipped ~= nil then action = action..(equipped and " · Equipped" or " · Inactive") end
    editor.mouseAction:SetText(action)
end

local function updateMouseGrid(e, p)
    local positions = T.MouseDiagramPositions(T.char.active,T.char.mouseColumns)
    local columns = T.char.mouseColumns
    local rows = 12/columns
    local width = math.min(112, math.floor((518-(columns-1)*7)/columns))
    local height = math.min(62, math.floor((213-(rows-1)*4)/rows))
    e.mouseTools.label:SetText(e.moreTools and "Fewer tools" or "More tools")
    e.mouseLabels:SetShown(e.moreTools)
    e.mouseFishing:SetShown(e.moreTools)
    e.mouseShiftClick:SetShown(e.moreTools)
    e.quickMouseBind:SetShown(e.moreTools)
    e.mouseHint:ClearAllPoints()
    e.mouseHint:SetPoint("TOPLEFT", e.mouseBindings, "TOPLEFT", e.moreTools and 204 or 20, -478)
    for i,b in ipairs(e.mouseCaps) do
        local _, _, command, layer, number = T.MouseSlot(i, T.char.mouseColumns)
        local col, row = positions[i].col, positions[i].row
        local name = T.layerNames[layer].." "..number
        local selected = i == e.selectedMouseIndex
        b:SetSize(width, height)
        b:ClearAllPoints(); b:SetPoint("TOPLEFT",e.mouseDiagram,"TOPLEFT",col*(width+7),-30-row*(height+4))
        b.binding:SetWidth(width-6)
        b.label:SetText(name)
        b.label:ClearAllPoints()
        b.label:SetPoint("TOP", 0, -2)
        local slot = T.Slot(command)
        T.SetDeckIcon(b.icon,slot and C_ActionBar.GetActionTexture(slot))
        T.PaintEquipmentIndicator(b,slot,command)
        T.Mark(b,selected)
        T.StyleButtonFace(b,p,"Mouse"..i)
        b.label:SetShown(not T.char.hideMouseDiagramLabels)
        b.binding:SetShown(not T.char.hideMouseDiagramLabels)
        local keys, _, context = T.MouseBindings(i)
        b.binding:SetText(keys[1] and T.MouseKeyName(keys[1],true) or "—")
        if selected then
            e.mouseName = "Mouse · "..name
            local selectedKey = keys[1]
            for _,chord in ipairs(keys) do if chord == e.mouseSelectedKey then selectedKey = chord; break end end
            e.mouseSelectedKey = selectedKey
            e.mouseTitle:SetText(e.mouseName)
            e.mouseSlot:SetText(T.CommandName(command))
            T.RefreshEquipmentDetail()
            T.Mark(e.mouseFishing,false,not InCombatLockdown())
            T.Mark(e.mouseShiftClick,false,not InCombatLockdown())
            e.mouseCurrent.label:SetText(selectedKey and T.MouseKeyName(selectedKey) or "Click only · no key bound")
            T.Mark(e.mouseCurrent, false, selectedKey ~= nil)
            T.Mark(e.mouseChange, false, selectedKey ~= nil)
            T.Mark(e.mouseRemove, false, selectedKey ~= nil)
            e.mouseScope:SetText(GetCurrentBindingSet() == Enum.BindingSet.Character and "Saved to this character’s WoW bindings." or "Saved to your account’s WoW bindings.")
            local override = selectedKey and select(2, T.MouseOwners(selectedKey, context))
            if override and override ~= command then
                e.mouseHint:SetText(T.MouseKeyName(selectedKey).." currently activates "..T.CommandName(override).." through a binding override.")
            else
                e.mouseHint:SetText("Hover over a slot to find it on your panels. Choose Manage groups to move several mouse buttons together.")
            end
        end
    end
end

function T.UpdateSynapseStatus()
    local e = editor
    if not (e and e.syncToggle and e.legacyBridge:GetParent():IsVisible()) then return end
    local available=T.StickAngle.HasLegacyCompanion() or T.db.followSynapse==true
    e.legacyBridge:SetShown(available)
    if not available then return end
    local follows = T.db.followSynapse ~= false
    e.syncStatus:SetText(T.StickAngle.SyncStatus())
    e.syncApply:SetShown(follows and T.char.active ~= "off")
    T.Mark(e.syncApply,false,not InCombatLockdown())
    e.syncToggle.label:SetText("Synapse profile sync · "..(follows and "On" or "Off"))
    T.Mark(e.syncToggle,follows)
end

local function updateAppearancePage(e,p)
    T.UpdateAppearanceGallery(e)
    if not e.keyboardLabels:IsVisible() then return end
    e.left.label:SetText("Preset left column · " .. (p and p.left and "On" or "Off"))
    local native=T.char.layout=="native"
    e.mouseLayout.label:SetText(("Mouse layout · %d × %d"):format(T.char.mouseColumns,12/T.char.mouseColumns))
    e.nativePrefixes.arrow:SetShown(not native)
    e.nativePrefixes.label:SetText(native and (T.char.hideNativePrefixes and "Modifier prefixes · Hidden" or "Modifier prefixes · Shown") or "Modifier prefixes")
    T.Mark(e.nativePrefixes,native and T.char.hideNativePrefixes,p~=nil)
    T.Mark(e.copyLayout,false,p~=nil and T.char.bars and not T.nativeIssue)
    T.Mark(e.left, p and p.left, p ~= nil)
    e.hideUnused.label:SetText("Hide unused · "..(T.char.hideUnused and "On" or "Off"))
    T.Mark(e.hideUnused, T.char.hideUnused, p ~= nil)
    local physical = p and p.keyLabels == "physical"
    T.Mark(e.keyboardLabels, p and not physical, p ~= nil)
    T.Mark(e.tartarusLabels, physical, p ~= nil)
    local offset = p and p.keyLabels == "offset" and (p.numberOffset or 1) or 0
    e.numberOffset.label:SetText(offset == 0 and "Offset · 0" or ("Offset · %+d"):format(offset))
    T.Mark(e.numberOffset, offset ~= 0, p ~= nil and not physical)
    T.UpdateSynapseStatus()
    T.Mark(e.mouseGroups,false,T.CanArrangeMouseGroups())
end

local function updateKeyChooser(e,id,p)
    local layer=chooserLayer
    e.keyChooser.panel:SetWidth(p.pad and 660 or 500)
    e.diagram:SetWidth(p.pad and 625 or 459)
    e.padTitle:SetShown(not not p.pad)
    e.stickText:SetShown(not not p.pad)
    for pos, b in pairs(e.caps) do
        local available = p and T.KeypadControlEnabled(p, pos)
        b:SetShown(not T.IsDpadControl(pos) or not not available)
        local input = p and T.Input(id, p, pos)
        local legend = T.KeypadLegend(p, pos, layer, input, true)
        b.label:SetText(available and (legend or (input and T.Short(input)) or "—") or "")
        if type(pos)=="string" then
            b.number:SetShown(not T.thumbNames[pos] and (not available or not p or p.keyLabels~="physical"))
            if available and not input and p.keyLabels~="physical" then b.label:SetText("—") end
        else b.number:SetShown(not available) end
        local cmd = available and T.FaceCommand(id, p, pos, layer)
        T.SetFaceTexture(b.texture,T.FaceInfo(cmd),cmd)
        b.number:SetTextColor(unpack(T.accent[layer]))
        T.Mark(b, false, not not available)
        T.StyleButtonFace(b, p, pos, b.texture)
    end
    if p.pad then
        e.stickText:SetText(p.padWays==8 and "Teach each diagonal a distinct Synapse key with Learn input."
            or "Select a direction to bind it. Learn stick click in Setup.")
    end
    for value, b in pairs(e.layers) do T.Mark(b, layer == value, p ~= nil) end
end

local function updateBindingSetup(e,p,scope)
    T.Mark(e.otherKeys,false,p~=nil)
    e.specBindings.label:SetText("Spec bindings · " .. scope)
    T.Mark(e.specBindings, T.char.specBindingsEnabled, p ~= nil)
    e.modifierNames.label:SetText(p and p.showModifierNames and "Modifier names · On" or "Modifier names · Off")
    T.Mark(e.modifierNames,p and p.showModifierNames,p~=nil)
    local padName=p and p.pad and (p.padWays==8 and "8-way" or "4-way") or "Off"
    e.move.label:SetText("Movement · " .. (p and (movementNames[p.move] or p.move) or "—"))
    e.dpad.label:SetText("D-pad · "..padName)
    local thumbLabel = "Thumb panel · " .. (p and p.thumbPanel and "On" or "Off")
    e.keypadThumbPanel.label:SetText(thumbLabel)
    T.Mark(e.keypadThumbPanel,p and p.thumbPanel,p~=nil)
    T.Mark(e.move, false, p ~= nil)
    T.Mark(e.dpad, p and p.pad, p ~= nil)
    e.padLayers:SetShown(p and p.pad or false)
    e.padHint:SetShown(p and p.pad or false)
    if p and p.pad then T.Mark(e.padLayers, next(p.padLayers) ~= nil) end
end

function T.UpdateEditor()
    if not editor or not editor:IsShown() then return end
    local e, id, p = editor, current()
    local scope = bindingScope()
    if e.openProfile and (e.openProfile~=id or e.openScope~=scope) then
        e.picker:Hide()
        e.capture:Hide()
        e.mouseCapture:Hide()
        if e.keyChooser then e.keyChooser:Hide() end
        if e.snapEditor then e.snapEditor:Hide() end
        e.panelEditor.actionSources:Hide()
        e.panelEditor.inspector:Hide()
        e.panelEditor.picker:Hide()
    end
    if e.openProfile~=id then chooserLayer="Base" end
    e.openProfile,e.openScope=id,scope
    local tab = e.pages[T.char.editorTab] and T.char.editorTab or "Panels"
    T.char.editorTab = tab
    if tab ~= "Compass" then
        if e.padCalibration then e.padCalibration:Hide() end
        if e.stickPanel then e.stickPanel:Hide() end
    end
    for name, page in pairs(e.pages) do
        local selected = name == tab
        page:SetShown(selected)
        T.Mark(e.tabs[name], selected)
        e.tabs[name].line:SetShown(selected)
    end
    if e.keyChooser and (tab~="Setup" or e.bindingSource~="Setup" or not p) then e.keyChooser:Hide() end
    e.panelEditor.inspector:RefreshContext()
    e.mouseBindings:SetShown(e.bindingSource == "Mouse")
    e.bindingSetup:SetShown(e.bindingSource == "Setup")
    if e.groupEditor and e.groupEditor:IsShown() then e.groupEditor:Refresh() end
    T.RefreshBindingLocator(chooserLayer)
    for source,b in pairs(e.bindingSources) do T.Mark(b,e.bindingSource == source) end
    for value, b in pairs(e.profiles) do T.Mark(b, id == value) end
    T.Mark(e.arrange, false, p ~= nil and (T.char.bars or T.StickAngle.CircleEnabled()) and not T.editingBlizzard)
    if tab == "Panels" then e.panelEditor:Update(id,p); return end
    if tab == "Layouts" then e.library:Update(); return end
    if tab == "Appearance" then updateAppearancePage(e,p); return end
    if tab == "Compass" then T.UpdateCompassPage(e,p); return end
    if e.bindingSource == "Mouse" then
        T.Mark(e.manageMouseGroups,false,T.CanArrangeMouseGroups())
        updateMouseGrid(e,p)
        return
    end
    updateBindingSetup(e,p,scope)
    if e.keyChooser and e.keyChooser:IsShown() then updateKeyChooser(e,id,p) end
end

function T.ToggleEditor()
    T.StopTraining()
    if InCombatLockdown() then T.Say("Open the editor after combat."); return end
    if not T.editingBlizzard then T.CloseArrangement() end
    editor = editor or makeEditor()
    if editor:IsShown() then editor:Hide(); return end
    editor:Show()
    feedback("")
    T.UpdateEditor()
end

function T.CloseEditor()
    if editor then editor:Hide() end
end

function T.OpenEditor()
    if not editor or not editor:IsShown() then T.ToggleEditor() end
end

function T.OpenMouseGroupEditor(command)
    if not T.CanArrangeMouseGroups() then return end
    local resume=T.ArrangingPanels() and (T.MovingButtons() and "buttons" or "panels")
    local fromEditor=resume and TartarusDeckArrange.fromEditor
    T.OpenEditor()
    editor.groupEditor=editor.groupEditor or T.MakeMouseGroupEditor(editor,modal,menuButton)
    editor.groupEditor:Start(command,resume,fromEditor)
end

function T.OpenAppearance(section)
    if InCombatLockdown() then return end
    T.OpenEditor()
    T.char.editorTab="Appearance"
    editor.appearanceSection=editor.appearancePages[section] and section or "Panel borders"
    T.UpdateEditor()
end

function T.OpenKeypadBinding(position,bank,choose)
    local profile=T.db[T.char.active]
    if InCombatLockdown() or not profile or not T.KeypadControlEnabled(profile,position,bank) then return end
    T.OpenPanels()
    editor.panelEditor.inspector:StartKey(position,bank)
    if choose and T.Input(T.char.active,profile,position)
        and not T.EditReason(T.char.active,profile,position,bank) then editor.picker:Show() end
end
T.OpenThumbBinding=T.OpenKeypadBinding

function T.OpenPanels()
    if InCombatLockdown() then T.Say("Edit panels after combat."); return end
    T.char.editorTab = "Panels"
    if editor then editor.panelEditor.inspector:Hide() end
    T.OpenEditor()
    T.UpdateEditor()
end

function T.OpenSnapEditor(position, bank)
    if InCombatLockdown() then return end
    local id, p = current()
    if not p or type(position) ~= "number" or not T.KeypadControlEnabled(p, position, bank) then return end
    if not editor or not editor:IsShown() or not editor.panelEditor.inspector:CanEdit(position,bank) then
        T.OpenKeypadBinding(position,bank)
    end
    if not editor.snapEditor then
        editor.snapEditor=T.MakeSnapEditor(editor,modal,makePicker)
        editor.wireKeyDialog(editor.snapEditor)
    end
    editor.snapEditor:Start(id,p,position,bank)
end

function T.OpenCompass(section)
    if InCombatLockdown() then return end
    T.OpenEditor()
    T.char.editorTab="Compass"
    editor.compassSection=editor.compassTabs[section] and section or "display"
    T.UpdateEditor()
end

function T.OpenStickAngle(kind)
    local p=T.db[T.char.active]
    local pad=p and p.pad and (kind=="pad" or p.move~="Stick")
    T.OpenCompass(pad and "pad" or p and p.move=="Stick" and "stick" or "display")
end
