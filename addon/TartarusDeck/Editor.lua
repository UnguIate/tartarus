local _, T = ...
local editor
local key, layer = 2, "Base"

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

local function modal(parent, w, h)
    local shade = CreateFrame("Frame", nil, parent)
    shade:SetAllPoints()
    shade:SetFrameLevel(parent:GetFrameLevel() + 20)
    shade:EnableMouse(true)
    T.Fill(shade, "BACKGROUND", 0.02, 0.035, 0.05, 0.93)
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
        self.profileID,selectedKey,selectedLayer=T.char.active,key,layer
        self.bindingScope=bindingScope()
        self.items = self.menuOnly and T.MenuChoices(false) or catalog(self.onPick or T.char.specBindingsEnabled)
        scope:SetShown(not not self.menuOnly and not self.iconMenu)
        scope.label:SetText("All bindings")
        local group = not self.caption and T.char.specBindingsEnabled and T.SpecBindingLabel()
        self.title:SetText(self.caption or (T.KeyName(key) .. "   /   " .. T.layerNames[layer] .. (group and "   /   "..group or "")))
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
    local profileID,position,requested
    local function accept(input)
        if profileID~=T.char.active then overlay:Hide(); return end
        if InCombatLockdown() then overlay:Hide(); return end
        if input == "ESCAPE" then overlay:Hide(); return end
        if T.modifiers[input] then return end
        if IsShiftKeyDown() or IsControlKeyDown() or IsAltKeyDown() then
            result:SetText("Release the modifiers and press the control again.")
            return
        end
        local ok, err = T.Learn(position, input)
        if ok then
            key=position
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
        if profileID~=T.char.active then overlay:Hide(); return end
        local _, p = current()
        local ok, err = T.Change(T.PadInputMap(p,position) or p.inputs, position, nil)
        if ok then overlay:Hide(); feedback(T.KeyName(position) .. " now uses its preset input.")
        else result:SetText(err) end
    end)
    T.Control(panel, "Cancel", 342, 125, 82, 24, function() overlay:Hide() end)
    overlay:SetScript("OnShow", function(self)
        profileID,position=T.char.active,requested or key
        requested=nil
        self.title:SetText("Learn input   /   " .. T.KeyName(position))
        help:SetText(position=="StickClick" and "Press the key assigned to stick click in Synapse. You can type it on your keyboard or press the stick."
            or T.thumbNames[position]
            and "Press the thumb button by itself. If it controls a Synapse function, give it an unused keystroke in Synapse first."
            or "Press the physical control by itself. For a modifier position, first assign an ordinary key in Synapse.")
        result:SetText("")
    end)
    function overlay:Start(control)
        requested=control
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
        local index = e.guideMouseIndex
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
    local finger = T.FingerFor(p, b.key)
    if finger then GameTooltip:AddLine("Finger guide · "..finger, unpack(T.fingerColors[finger])) end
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
        key = id
        feedback("")
        T.UpdateEditor()
    end)
    b.key = id
    b.squareKeyArt = true
    b.texture = b:CreateTexture(nil, "ARTWORK")
    b.texture:SetPoint("TOPLEFT", 1, -1)
    b.texture:SetPoint("BOTTOMRIGHT", -1, 1)
    b.texture:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    b.texture:SetAlpha(0.36)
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
        if T.char.editorTab=="Keybindings" then T.StartBindingLocator(self,"Keypad",self.key,layer,inspect)
        else inspect(self) end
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

local tabNames = {"Panels", "Keybindings", "Appearance", "Finger guides", "Compass", "Layouts"}
local movementNames = {Stick="Analogue stick", WASD="WASD", ESDF="ESDF"}
local function makeKeypad(e)
    e.diagram = CreateFrame("Frame", nil, e)
    e.diagram:SetPoint("TOPLEFT", 20, -169)
    e.diagram:SetSize(625, 270)
    dragSurface(e.diagram)
    T.Text(e.diagram, "GameFontNormal", "Keypad", 0, 4)
    e.modifierNames=T.Control(e.diagram,"Modifier names",151,0,169,23,function()
        local _,p=current()
        if p and not InCombatLockdown() then p.showModifierNames=not p.showModifierNames or nil; T.Refresh() end
    end)
    T.Text(e.diagram, "GameFontNormal", "Thumb buttons", 342, 4)
    T.Text(e.diagram, "GameFontNormal", "D-pad", 478, 4)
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
    e.guideMouseIndex = 1
    e.mouseDiagram = CreateFrame("Frame", nil, e)
    e.mouseDiagram:SetPoint("TOPLEFT", 20, -169)
    e.mouseDiagram:SetSize(522, 247)
    T.Text(e.mouseDiagram, "GameFontNormal", "Mouse panel", 0, 4)
    e.mouseCaps = {}
    for i=1,12 do
        local index = i
        local b = T.Control(e.mouseDiagram, "", 0, 0, 77, 31, function()
            if e.guideMouseIndex ~= index then e.mouseSelectedKey = nil end
            e.guideMouseIndex = index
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
            if T.char.editorTab=="Keybindings" then T.StartBindingLocator(self,"Mouse",self.mouseIndex,nil,inspectMouse) end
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
    local index = e.guideMouseIndex
    local target = T.MouseFishingTarget(index)
    local function selected()
        return e.mouseDetails:IsVisible() and e.guideMouseIndex == index and T.char.active == target.profile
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
                        e.guideMouseIndex,e.mouseSelectedKey = choice,nil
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
            for _, chord in ipairs(T.MouseBindings(e.guideMouseIndex)) do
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
        local _,command,context = T.MouseBindings(e.guideMouseIndex)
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

local function makeBindingPage(e, page)
    e.bindingSource, e.bindingSources = "Keypad", {}
    for i, id in ipairs({"Keypad","Mouse"}) do
        local source = id
        e.bindingSources[source] = T.Control(page, source, 20+(i-1)*84, 124, 78, 28, function()
            e.bindingSource = source; feedback(""); T.UpdateEditor()
        end)
    end
    makeMouseDetails(e, page)
    e.manageMouseGroups=T.Control(page,"Manage groups…",202,124,180,28,function() T.OpenMouseGroupEditor() end)
    e.mouseLabels=menuButton(page,"Mouse labels…",815,124,205,openMouseLabels)
    e.mouseHint = wrapped(page, "GameFontHighlightSmall", 204, 470, 700)
    e.quickMouseBind = T.Control(page, "WoW Quick Keybind", 20, 469, 167, 29, function()
        if InCombatLockdown() then return end
        if not QuickKeybindFrame then C_AddOns.LoadAddOn("Blizzard_QuickKeybind") end
        if QuickKeybindFrame then e:Hide(); QuickKeybindFrame:Show()
        else feedback("Open Quick Keybind Mode in WoW's Keybindings options.") end
    end)
    e.keypadBindings = CreateFrame("Frame", nil, page)
    e.keypadBindings:SetAllPoints(page)
    page = e.keypadBindings
    T.Text(page, "GameFontHighlight", "Layer", 209, 133)
    e.layers = {}
    for i, value in ipairs(T.layers) do
        local choice = value
        e.layers[choice] = T.Control(page, T.layerNames[choice], 264+(i-1)*74, 124, 69, 28, function()
            layer = choice; feedback(""); T.UpdateEditor()
        end)
    end
    e.specBindings = T.Control(page, "", 724, 124, 296, 28, function()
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
    local details = card(page, 660, 169, 360, 274)
    e.keyName = T.Text(details, "GameFontNormalLarge", "", 14, 12)
    e.snap = T.Control(details, "Snap Flex…", 240, 7, 105, 27, function() T.OpenSnapEditor(key, layer) end)
    e.thumbMenu=menuButton(details,"Menu action",213,7,133,function(button)
        local id,p=current()
        if not p or InCombatLockdown() then return end
        local control,mod,scope=key,layer,bindingScope()
        local function assign(choice)
            if scope~=bindingScope() then return end
            local ok,err=T.BindThumbMenu(id,control,mod,choice)
            feedback(err or (ok and T.MenuTitle(choice).." assigned to "..T.KeyName(control).." · "..T.layerNames[mod].."."))
        end
        local function pick(iconOnly)
            local title=(iconOnly and "Menu icon" or "Menu action").."  /  "..T.KeyName(control).."  /  "..T.layerNames[mod]
            e.picker:Menus(title,iconOnly,iconOnly and function(choice) T.SetThumbIcon(id,control,mod,choice) end or assign)
        end
        T.ContextMenu(button,function(_,menu)
            menu:CreateTitle(T.KeyName(control).." · "..T.layerNames[mod])
            if control=="StickClick" and not T.KeypadControlEnabled(p,control,mod) then
                menu:CreateButton("Enable "..T.layerNames[mod].." on this D-pad",function()
                    changeProfileOption(p,p.padLayers,mod,true)
                end)
                return
            end
            menu:CreateButton("Browse all WoW menus…",function() pick(false) end)
            for _,choice in ipairs(T.thumbDefaults) do
                local command=choice
                menu:CreateButton(T.MenuTitle(command),function() assign(command) end)
            end
            menu:CreateButton("Use WoW binding",function()
                if scope==bindingScope() then
                    local ok,err=T.BindThumbMenu(id,control,mod,false)
                    feedback(err or (ok and "Using the saved WoW binding on this layer."))
                end
            end)
            menu:CreateDivider()
            menu:CreateButton("Choose icon only…",function() pick(true) end)
            menu:CreateButton("Use matching icon",function() T.SetThumbIcon(id,control,mod,nil) end)
            if T.thumbNames[control] and mod=="Base" then
                menu:CreateDivider()
                menu:CreateButton("Set HS to Bags, KM to Character, PF to Quest Log",function()
                    if scope~=bindingScope() then return end
                    local ok,err=T.BindThumbMenu(id,nil,"Base")
                    feedback(err or (ok and "Native thumb menus assigned. Use Learn input for any unlearned button."))
                end)
            end
        end)
    end)
    e.chord = T.Text(details, "GameFontHighlightSmall", "", 14, 40)
    e.action = wrapped(details, "GameFontHighlight", 14, 73, 331)
    e.detail = wrapped(details, "GameFontNormalSmall", 14, 98, 331)
    e.note = wrapped(details, "GameFontHighlightSmall", 14, 127, 331)
    e.watch = T.Control(details, "", 14, 189, 332, 27, function()
        local _, p = current()
        if p then T.ToggleWatch(p, key, layer) end
    end)
    e.placeWatch = T.Control(details,"Place reminders",224,189,122,27,function() T.ToggleArrangement(true) end)
    e.assign = T.Control(details, "Choose binding", 14, 226, 161, 31, function() e.picker:Show() end)
    e.learn = T.Control(details, "Learn input", 184, 226, 162, 31, function() e.capture:Show() end)
    e.move = menuButton(page, "", 20, 469, 239, function(button)
        local _, p = current()
        if not p then return end
        T.ContextMenu(button, function(_, menu)
            menu:CreateTitle("Movement")
            for _, id in ipairs({"Stick", "WASD", "ESDF"}) do
                menu:CreateRadio(movementNames[id], function(v) return p.move == v end, function(v) changeProfileOption(p,p,"move",v) end, id)
            end
        end)
    end)
    e.dpad = menuButton(page,"",273,469,239,function(button)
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
    e.keypadThumbPanel = thumbPanelToggle(page,779,469,241)
    e.padLayers = menuButton(page, "D-pad modifiers", 526, 469, 239, function(button)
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

local function makeFingerPage(e, page)
    e.guideSource = "Keypad"
    e.sources = {}
    for i, id in ipairs({"Keypad","Mouse"}) do
        local source = id
        e.sources[id] = T.Control(page, id, 20+(i-1)*84, 124, 78, 28, function()
            e.guideSource = source; T.UpdateEditor()
        end)
    end
    T.Text(page, "GameFontHighlightSmall", "Choose a key and a finger to colour its button rim.", 206, 133)
    e.showFingers = T.Control(page, "", 801, 124, 219, 29, function()
        local _, p = current()
        if p and not InCombatLockdown() then p.showFingers = p.showFingers == false; T.Refresh() end
    end)
    local box = card(page, 660, 169, 360, 274)
    e.guideTitle = T.Text(box, "GameFontNormalLarge", "", 14, 14)
    e.guideAssignment = T.Text(box, "GameFontHighlight", "", 14, 46)
    e.fingerChoices = {}
    local choices = {unpack(T.fingers)}
    choices[#choices+1] = "Unassigned"
    for i,name in ipairs(choices) do
        local finger = name
        local b = T.Control(box,name,14+((i-1)%2)*149,88+math.floor((i-1)/2)*44,141,34,function()
            local _, p = current()
            local physical = e.guideSource == "Mouse" and "Mouse"..e.guideMouseIndex or key
            T.SetFinger(p, physical, finger ~= "Unassigned" and finger or nil)
        end)
        local c = T.fingerColors[name]
        if c then
            local swatch = b:CreateTexture(nil, "ARTWORK")
            swatch:SetColorTexture(c[1],c[2],c[3],0.95)
            swatch:SetSize(10,10); swatch:SetPoint("LEFT",11,0)
        end
        e.fingerChoices[name] = b
    end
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
        local b = T.Control(e,name,20+(i-1)*136,66,128,32,function()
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
    makeKeypad(e)
    makeMouseGrid(e)
    makeBindingPage(e,e.pages.Keybindings)
    e.panelEditor = T.MakePanelEditor(e,e.pages.Panels,card,modal,menuButton)
    makeAppearancePage(e,e.pages.Appearance)
    e.library = T.MakeLayoutLibrary(e.pages.Layouts,card,menuButton)
    T.MakeCompassPage(e,e.pages.Compass,card,menuButton)
    makeFingerPage(e,e.pages["Finger guides"])
    e.status = wrapped(e, "GameFontNormalSmall", 20, 533, 1000)
    e.picker, e.capture = makePicker(e), makeCapture(e)
    e.mouseCapture = makeMouseCapture(e)
    e:SetScript("OnHide", function()
        T.StopBindingLocator()
        if e.dragging then e:EndWindowDrag() end
        e.capture:Hide(); e.picker:Hide(); e.mouseCapture:Hide()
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
    local slot = T.Slot(select(3,T.MouseSlot(editor.guideMouseIndex,T.char.mouseColumns)))
    local equipped,name = T.EquipmentState(slot)
    local action = T.MouseActionDescription(slot)
    if name and action == "Equipment set" then action = action.." · "..name end
    if equipped ~= nil then action = action..(equipped and " · Equipped" or " · Inactive") end
    editor.mouseAction:SetText(action)
end

local function updateMouseGrid(e, p, binding)
    local positions = T.MouseDiagramPositions(T.char.active,T.char.mouseColumns)
    local width, height = 77, 31
    if binding then
        local columns = T.char.mouseColumns
        local rows = 12/columns
        width = math.min(112, math.floor((518-(columns-1)*7)/columns))
        height = math.min(62, math.floor((213-(rows-1)*4)/rows))
    end
    for i,b in ipairs(e.mouseCaps) do
        local _, _, command, layer, number = T.MouseSlot(i, T.char.mouseColumns)
        local col, row = positions[i].col, positions[i].row
        local name = T.layerNames[layer].." "..number
        local selected = i == e.guideMouseIndex
        b:SetSize(width, height)
        b:ClearAllPoints(); b:SetPoint("TOPLEFT",e.mouseDiagram,"TOPLEFT",col*(width+7),-30-row*(height+4))
        b.binding:SetWidth(width-6)
        b.label:SetText(name)
        b.label:ClearAllPoints()
        if binding then b.label:SetPoint("TOP", 0, -2) else b.label:SetPoint("CENTER") end
        local slot = T.Slot(command)
        b.icon:SetTexture(slot and C_ActionBar.GetActionTexture(slot))
        T.PaintEquipmentIndicator(b,slot,command)
        T.Mark(b,selected)
        T.DrawFingerGuide(b,p,"Mouse"..i)
        b.label:SetShown(not binding or not T.char.hideMouseDiagramLabels)
        b.binding:SetShown(binding and not T.char.hideMouseDiagramLabels)
        if selected then e.mouseName = "Mouse · "..name end
        if binding then
            local keys, _, context = T.MouseBindings(i)
            b.binding:SetText(keys[1] and T.MouseKeyName(keys[1],true) or "—")
            if selected then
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
end

local function updateFingerPage(e, p)
    local mouse = e.guideSource == "Mouse"
    for source,b in pairs(e.sources) do T.Mark(b, e.guideSource == source) end
    local physical = mouse and "Mouse"..e.guideMouseIndex or key
    local title = mouse and e.mouseName or T.KeyName(key)
    local finger = T.FingerFor(p,physical)
    e.guideTitle:SetText(p and title or "Profiles off")
    e.guideAssignment:SetText(p and (finger or "Unassigned") or "Select a profile to assign fingers.")
    e.showFingers.label:SetText("Finger borders · "..(p and p.showFingers ~= false and "On" or "Off"))
    T.Mark(e.showFingers,p and p.showFingers ~= false,p ~= nil)
    for name,b in pairs(e.fingerChoices) do T.Mark(b,p and name == (finger or "Unassigned"),p ~= nil) end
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

function T.UpdateEditor()
    if not editor or not editor:IsShown() then return end
    local e, id, p = editor, current()
    local scope = bindingScope()
    if e.openProfile and (e.openProfile~=id or e.openScope~=scope) then
        e.picker:Hide()
        e.capture:Hide()
        e.mouseCapture:Hide()
        if e.snapEditor then e.snapEditor:Hide() end
        e.panelEditor.actionSources:Hide()
        e.panelEditor.inspector:Hide()
        e.panelEditor.picker:Hide()
    end
    e.openProfile,e.openScope=id,scope
    local tab = e.pages[T.char.editorTab] and T.char.editorTab or "Panels"
    local training = tab == "Finger guides"
    if tab ~= "Compass" then
        if e.padCalibration then e.padCalibration:Hide() end
        if e.stickPanel then e.stickPanel:Hide() end
    end
    if p and not T.KeypadControlEnabled(p, key) then key = 2 end
    for name, page in pairs(e.pages) do
        local selected = name == tab
        page:SetShown(selected)
        T.Mark(e.tabs[name], selected)
        e.tabs[name].line:SetShown(selected)
    end
    local mouseBinding = tab == "Keybindings" and e.bindingSource == "Mouse"
    e.manageMouseGroups:SetShown(mouseBinding)
    if mouseBinding then T.Mark(e.manageMouseGroups,false,T.CanArrangeMouseGroups()) end
    if e.groupEditor and e.groupEditor:IsShown() then e.groupEditor:Refresh() end
    local mouse = mouseBinding or (training and e.guideSource == "Mouse" and p ~= nil)
    e.mouseDiagram:SetShown(mouse)
    e.mouseDetails:SetShown(mouseBinding)
    e.quickMouseBind:SetShown(mouseBinding)
    e.mouseLabels:SetShown(mouseBinding)
    e.mouseHint:SetShown(mouseBinding)
    e.keypadBindings:SetShown(e.bindingSource == "Keypad")
    e.diagram:SetShown((tab == "Keybindings" and not mouseBinding) or (training and e.guideSource == "Keypad"))
    T.RefreshBindingLocator(layer)
    for source,b in pairs(e.bindingSources) do T.Mark(b,e.bindingSource == source) end
    if mouse then updateMouseGrid(e,p,mouseBinding) end
    if training then updateFingerPage(e, p) end
    for value, b in pairs(e.profiles) do T.Mark(b, id == value) end
    T.Mark(e.arrange, false, p ~= nil and (T.char.bars or T.StickAngle.CircleEnabled()) and not T.editingBlizzard)
    if tab == "Panels" then e.panelEditor:Update(id,p); return end
    if tab == "Layouts" then e.library:Update(); return end
    if tab == "Appearance" then updateAppearancePage(e,p); return end
    if tab == "Compass" then T.UpdateCompassPage(e,p); return end
    if not e.diagram:IsShown() then return end
    e.modifierNames.label:SetText(p and p.showModifierNames and "Modifier names · On" or "Modifier names · Off")
    T.Mark(e.modifierNames,p and p.showModifierNames,p~=nil)
    for pos, b in pairs(e.caps) do
        local available = p and T.KeypadControlEnabled(p, pos)
        local input = p and T.Input(id, p, pos)
        local legend = T.KeypadLegend(p, pos, layer, input, true)
        b.label:SetText(available and (legend or (input and T.Short(input)) or "—") or "")
        if type(pos)=="string" then
            b:SetShown((pos~="StickClick" or available) and (not T.diagonals[pos] or (p and p.pad and p.padWays==8)))
            b.number:SetShown(not T.thumbNames[pos] and (not available or not p or p.keyLabels~="physical"))
            if available and not input and p.keyLabels~="physical" then b.label:SetText("—") end
        else b.number:SetShown(not available) end
        local cmd = available and T.FaceCommand(id, p, pos, layer)
        T.SetFaceTexture(b.texture,T.FaceInfo(cmd),cmd)
        b.number:SetTextColor(unpack(T.accent[layer]))
        T.Mark(b, pos == key, not not available)
        T.DrawFingerGuide(b, p, pos, b.texture)
    end
    e.stickText:SetText(p and (p.pad and p.padWays==8 and "Teach each diagonal a distinct Synapse key with Learn input."
        or p.pad and "Select a direction to bind it. Learn stick click in the D-pad menu."
        or p.move=="Stick" and "Analogue stick movement" or "D-pad off") or "")
    if training then return end
    for value, b in pairs(e.layers) do T.Mark(b, layer == value, p ~= nil) end
    e.specBindings.label:SetText("Spec bindings · " .. scope)
    T.Mark(e.specBindings, T.char.specBindingsEnabled, p ~= nil)
    local inp = p and T.Input(id, p, key)
    local cmd = p and T.Effective(id, p, key, layer)
    local slot = T.Slot(cmd)
    local snap = T.SnapFor(id, key, layer)
    local reason = p and T.EditReason(id, p, key, layer)
    local note = reason
    if p and not note and (key == 7 or key == 13) and T.BindingKey(id, p, 13) == 7 then
        note = "07 and 13 send the same key. A binding applies to both. Use distinct Synapse outputs to split them."
    elseif p and not note and T.IsMouseButton(inp) then
        note = "This key shares " .. T.MouseKeyName(inp) .. " with your mouse. Choosing an action here changes both."
    elseif p and not note and not inp then
        note = "Assign this control an unused keystroke in Synapse, then choose Learn input."
    end
    e.keyName:SetText(p and T.KeyName(key) or "Profiles off")
    e.chord:SetText(p and (T.layerNames[layer] .. "   /   " .. (inp and ("Sends " .. T.Short(inp)) or "Input unknown")) or "")
    e.action:SetText(p and (T.modifiers[inp] and (T.Short(inp) .. " modifier") or T.CommandName(cmd)) or "Regular WoW bindings are active.")
    e.detail:SetText(slot and (T.SlotName(slot) or (C_ActionBar.HasAction(slot) and "Occupied action slot" or "Empty action slot")) or "")
    if snap then
        e.detail:SetText("Release  " .. snap.output .. "  ·  " .. T.CommandName(T.SnapRelease(snap)))
        note = "Panel shows " .. T.CommandName(T.FaceCommand(id, p, key, layer)) .. "."
    end
    local menuKey=p and (T.thumbNames[key] or (key=="StickClick" and p.pad and inp))
    e.thumbMenu:SetShown(not not menuKey)
    T.Mark(e.thumbMenu,false,not not menuKey)
    if menuKey then
        local source=T.BindingKey(id,p,key)
        if source~=key then
            note="This input is shared with "..T.KeyName(source)..". A menu assignment applies to both on this layer."
        elseif T.IsMouseButton(inp) then
            note="This thumb button also sends "..T.MouseKeyName(inp)..". A menu assignment applies to the mouse on this layer too."
        elseif not inp then
            note="Choose a menu, then use Learn input to record the key this button sends."
        elseif not reason then note="Choose Menu action to bind a WoW menu on this layer." end
    end
    e.snap:SetShown(p ~= nil and type(key) == "number" and T.KeypadControlEnabled(p, key, layer))
    T.Mark(e.snap, snap ~= nil)
    local prompt = T.char.specBindingsEnabled and "Choose a spell, macro or action-bar slot for this spec."
        or "Choose a WoW command or action-bar slot for this position."
    e.note:SetText(note or (p and prompt or "Select a profile above to edit its keypad."))
    local padName=p and p.pad and (p.padWays==8 and "8-way" or "4-way") or "Off"
    T.Mark(e.assign, false, p ~= nil and inp ~= nil and not reason)
    T.Mark(e.learn, false, p ~= nil)
    e.move.label:SetText("Movement · " .. (p and (movementNames[p.move] or p.move) or "—"))
    e.dpad.label:SetText("D-pad · "..padName)
    local thumbLabel = "Thumb panel · " .. (p and p.thumbPanel and "On" or "Off")
    e.keypadThumbPanel.label:SetText(thumbLabel)
    T.Mark(e.keypadThumbPanel,p and p.thumbPanel,p~=nil)
    local dynamic=T.char.layout=="dynamic"
    T.Mark(e.padLayers, p and p.pad and next(p.padLayers) ~= nil, p ~= nil and p.pad)
    local watched = p and T.IsWatched(p, key, layer)
    local watchable=p and T.KeypadControlEnabled(p,key,layer)
    e.watch:SetShown(dynamic)
    e.watch:SetWidth(watched and 201 or 332)
    e.placeWatch:SetShown(dynamic and watched==true)
    T.Mark(e.placeWatch,false,p~=nil and T.char.bars)
    e.watch.label:SetText(watched and "Unpin cooldown reminder" or "Pin cooldown reminder")
    local _, faceSlot, faceSpell = T.FaceInfo(p and T.FaceCommand(id, p, key, layer), nil, snap and T.SnapRelease(snap) or cmd)
    T.Mark(e.watch, watched, watched or (watchable and (faceSlot ~= nil or faceSpell ~= nil)) or false)
    T.Mark(e.move, false, p ~= nil)
    T.Mark(e.dpad, p and p.pad, p ~= nil)

end

function T.ToggleEditor()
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
    T.char.editorTab="Keybindings"
    key,layer=position,bank
    T.OpenEditor()
    editor.bindingSource="Keypad"
    T.UpdateEditor()
    if choose and not T.EditReason(T.char.active,profile,position,bank) then editor.picker:Show() end
end
T.OpenThumbBinding=T.OpenKeypadBinding

function T.OpenPanels()
    if InCombatLockdown() then T.Say("Edit panels after combat."); return end
    T.char.editorTab = "Panels"
    T.OpenEditor()
    T.UpdateEditor()
end

function T.OpenSnapEditor(position, bank)
    if InCombatLockdown() then return end
    local id, p = current()
    if not p or type(position) ~= "number" or not T.KeypadControlEnabled(p, position, bank) then return end
    T.OpenEditor()
    key, layer = position, bank
    T.char.editorTab, editor.bindingSource = "Keybindings", "Keypad"
    T.UpdateEditor()
    editor.snapEditor = editor.snapEditor or T.MakeSnapEditor(editor, modal, makePicker)
    editor.snapEditor:Start(id, p, key, layer)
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
