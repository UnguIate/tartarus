local _,T=...

local function drop(command,snap)
    if not GetCursorInfo or not GetCursorInfo() then return false end
    if InCombatLockdown() then T.Say("Place abilities after combat."); return true end
    if snap then T.Say("Edit this key's press and release actions in Snap Flex."); return true end
    local slot=T.Slot(command)
    if slot then
        PlaceAction(slot)
        T.UpdateEditor()
    else
        T.Say("Choose an action-bar slot for this button before dropping an ability.")
    end
    return true
end
T.DropOnPanelPreview=drop

function T.PickUpPanelPreview(command,snap)
    if snap or InCombatLockdown() or GetCursorInfo() then return end
    local slot=T.Slot(command)
    if slot then PickupAction(slot) end
end

-- One editor for panel keys, Focus layers and controls outside the visible grid.
-- Freeze the physical key and layer at click time, even when a held modifier
-- is released while the command picker or input capture is open.
function T.MakePanelCellInspector(e,modal,picker,sources)
    local window,panel=modal(e,492,300,10,.72)
    local function text(font,x,y,width)
        local label=T.Text(panel,font,"",x,y)
        label:SetWidth(width); label:SetWordWrap(true)
        return label
    end
    e.keyName=text("GameFontNormalLarge",18,19,220)
    T.Control(panel,"Done",397,12,77,29,function() window:Hide() end)
    local face=CreateFrame("Button",nil,panel)
    face:SetPoint("TOPLEFT",18,-54); face:SetSize(62,62)
    T.Fill(face,"BACKGROUND",.14,.20,.23)
    local icon=face:CreateTexture(nil,"ARTWORK")
    icon:SetAllPoints(); icon:SetTexCoord(.07,.93,.07,.93)
    e.chord=text("GameFontHighlightSmall",94,55,376)
    e.action=text("GameFontHighlight",94,76,376)
    e.detail=text("GameFontNormalSmall",94,99,376)
    for _,label in ipairs({e.chord,e.action,e.detail}) do label:SetMaxLines(1); label:SetWordWrap(false) end
    e.note=text("GameFontHighlightSmall",18,131,456)
    local index,zoneID,pos,id,tab,layout,cellKey,bar
    local function current()
        if not window:IsShown() or InCombatLockdown() or T.char.active~=id
            or T.char.editorTab~=tab or T.char.layout~=layout then return end
        local p=T.db[id]
        if not p then return end
        if not index then
            if T.KeypadControlEnabled(p,window.key) then
                return p,nil,nil,T.FaceCommand(id,p,window.key,window.layer)
            end
            return
        end
        local zone=T.Zones()[index]
        if not zone or zone.id~=zoneID or zone.bar~=bar or zone.layer~=window.layer then return end
        local cols,rows,keys=T.ZoneGrid(zone,p)
        if pos<1 or pos>cols*rows or keys[pos]~=cellKey then return end
        local source,command=T.ZoneCellSource(zone,pos,cellKey,id,p)
        return p,zone,source,command
    end
    function window:CanEdit(control,bank)
        return control and control==self.key and bank==self.layer and current()~=nil
    end
    e.assign=T.Control(panel,"Choose binding",18,175,223,34,function()
        local p=current()
        if p and window.key and T.Input(id,p,window.key) and not T.EditReason(id,p,window.key,window.layer) then
            e.picker:Show()
        end
    end)
    e.learn=T.Control(panel,"Learn input",251,175,223,34,function()
        if current() and window.key then e.capture:Start(window.key,window) end
    end)
    e.snap=T.Control(panel,"Snap Flex…",250,12,137,29,function()
        if current() then T.OpenSnapEditor(window.key,window.layer) end
    end)
    e.watch=T.Control(panel,"",18,229,456,30,function()
        local p=current()
        if p and window.key then T.ToggleWatch(p,window.key,window.layer) end
    end)
    e.placeWatch=T.Control(panel,"Place reminders",299,229,175,30,function()
        if current() then T.ToggleArrangement(true) end
    end)
    local move=T.Control(panel,"",18,234,223,30,function()
        local p,zone=current()
        if not zone then return end
        window:Hide(); picker:Start(zone,index,pos,cellKey,id,p)
    end)
    local sourceButton=T.Control(panel,"Action source and row…",251,234,223,30,function()
        local _,zone=current()
        if zone then window:Hide(); sources:Start(index,zone,pos,id) end
    end)
    local function cursorAction(run)
        local p,zone,_,cmd=current()
        if not p then return end
        local explicit=zone and zone.actions and zone.actions[pos]
        run(cmd,window.key and not explicit and T.SnapFor(id,window.key,window.layer))
    end
    local function place() cursorAction(drop) end
    face:SetScript("OnReceiveDrag",place); face:SetScript("OnClick",place)
    face:RegisterForDrag("LeftButton")
    face:SetScript("OnDragStart",function() cursorAction(T.PickUpPanelPreview) end)

    function window:RefreshContext()
        if not self:IsShown() then return end
        local p,zone,source,command=current()
        if not p then self:Hide(); return end
        local key,layer=self.key,self.layer
        local texture,slot=T.FaceInfo(command)
        T.SetFaceTexture(icon,texture,command)
        local keyed=not not key
        local watchable=keyed and layout=="dynamic"
        local native=zone~=nil
        local menuKey=keyed and (T.thumbNames[key] or key=="StickClick" and p.pad and T.Input(id,p,key))
        e.assign:SetShown(keyed); e.learn:SetShown(keyed)
        e.snap:SetShown(type(key)=="number")
        e.thumbMenu:SetShown(not not menuKey)
        e.watch:SetShown(watchable)
        e.placeWatch:Hide()
        move:SetShown(native); sourceButton:SetShown(native)
        local y=keyed and 234 or 175
        move:SetPoint("TOPLEFT",panel,"TOPLEFT",18,-y)
        sourceButton:SetPoint("TOPLEFT",panel,"TOPLEFT",251,-y)
        move.label:SetText(bar and "Choose bar button…" or "Choose keypad key…")
        panel:SetHeight(not keyed and 225 or native and 284 or watchable and 279 or 229)
        local name=T.SlotName(slot)
        e.detail:SetText(name or (slot and (C_ActionBar.HasAction(slot) and "Occupied action slot" or "Empty action slot") or ""))
        if not key then
            e.keyName:SetText(bar and cellKey and ("Bar "..bar.." · button "..cellKey) or "Empty position")
            e.chord:SetText(T.ZoneName(zone))
            e.action:SetText(source and T.ZoneActionDescription(source) or T.CommandName(command))
            e.note:SetText(bar and "This position displays a WoW action slot. Choose a bar button or change its action source."
                or "Choose a keypad key for this position to edit its binding or learn its input.")
            return
        end
        local inp=T.Input(id,p,key)
        local assigned=T.Effective(id,p,key,layer)
        local snap=T.SnapFor(id,key,layer)
        local reason=T.EditReason(id,p,key,layer)
        local note=reason
        if not note and (key==7 or key==13) and T.BindingKey(id,p,13)==7 then
            note="Keys 7 and 13 share an input. Changing the binding affects both."
        elseif not note and T.IsMouseButton(inp) then
            note="This key shares "..T.MouseKeyName(inp).." with your mouse. Changing the action affects both."
        elseif not note and not inp then
            note="Use Learn input to record the keystroke this control sends."
        end
        e.keyName:SetText(T.KeyName(key))
        local scope=T.char.specBindingsEnabled and ("   /   "..e.openScope) or ""
        e.chord:SetText(T.layerNames[layer].."   /   "..(inp and ("Sends "..T.Short(inp)) or "Input unknown")..scope)
        e.action:SetText(T.modifiers[inp] and (T.Short(inp).." modifier") or T.CommandName(assigned))
        if zone and zone.actions and zone.actions[pos] and assigned~=command then
            e.detail:SetText("Panel shows "..(source and T.ZoneActionDescription(source) or T.CommandName(command)))
            note=note or "This cell has its own action source. Changing the key binding leaves that source in place."
        elseif snap then
            e.detail:SetText("Release  "..snap.output.."  ·  "..T.CommandName(T.SnapRelease(snap)))
            note=note or "Use Snap Flex to change the release action or the displayed icon."
        end
        if menuKey then
            local other=T.BindingKey(id,p,key)
            if other~=key then
                note="Menu action also changes "..T.KeyName(other).." on this layer. Learn a separate input to split them."
            elseif not note then note="Use Menu action to open a WoW menu with this button." end
        end
        e.note:SetText(note or "Bindings apply to this layer. The learned input applies to all layers.")
        T.Mark(e.snap,snap~=nil)
        local canAssign=not not inp and not reason
        T.Mark(e.assign,canAssign,canAssign)
        T.Mark(e.learn,not canAssign)
        if watchable then
            local watched=T.IsWatched(p,key,layer)
            local _,faceSlot,faceSpell=T.FaceInfo(command,nil,snap and T.SnapRelease(snap) or assigned)
            local canPin=T.KeypadControlEnabled(p,key,layer) and (faceSlot~=nil or faceSpell~=nil)
            e.watch:SetWidth(watched and 271 or 456)
            e.watch.label:SetText(watched and "Unpin cooldown reminder" or "Pin cooldown reminder")
            T.Mark(e.watch,watched,watched or not not canPin)
            e.placeWatch:SetShown(watched==true)
            T.Mark(e.placeWatch,false,T.char.bars)
        end
    end
    local function open(control,bank)
        T.StopBindingLocator()
        if e.panelEditor.zoneName and e.panelEditor.zoneName:HasFocus() then e.panelEditor.zoneName:ClearFocus() end
        id,tab,layout=T.char.active,T.char.editorTab,T.char.layout
        window.key,window.layer=control,bank
        window:Show(); window:RefreshContext()
    end
    function window:Start(grid,position)
        if grid.id~=T.char.active then return end
        index,zoneID,pos,bar=grid.index,grid.zone.id,position,grid.zone.bar
        cellKey=grid.keys[pos]
        local control
        if not bar then control=cellKey end
        open(control,grid.zone.layer)
    end
    function window:StartKey(control,bank)
        index,zoneID,pos,cellKey,bar=nil,nil,nil,nil,nil
        open(control,bank)
    end
    window:EnableKeyboard(true); window:SetPropagateKeyboardInput(false)
    window:SetScript("OnKeyDown",function(self,input) if input=="ESCAPE" then self:Hide() end end)
    return window
end

-- Spell updates and modifier presses repaint the face on an existing key.
-- Re-anchor only when its preview geometry changes.
function T.PlacePreviewCell(button,x,y,size)
    if button.previewX==x and button.previewY==y and button.previewSize==size then return end
    button:ClearAllPoints()
    button:SetPoint("TOPLEFT",button:GetParent(),"TOPLEFT",x,y)
    button:SetSize(size,size)
    button.previewX,button.previewY,button.previewSize=x,y,size
end

local function sampleGrid(parent)
    local box=CreateFrame("Frame",nil,parent)
    box.cells={}
    local function tile(i)
        local b=CreateFrame("Button",nil,box)
        b.fill=T.Fill(b,"BACKGROUND",.14,.20,.23)
        b.squareKeyArt,b.modifierInLegend=true,true
        b.icon=b:CreateTexture(nil,"ARTWORK"); b.icon:SetAllPoints(); b.icon:SetTexCoord(.07,.93,.07,.93)
        b.legend=T.Text(b,"GameFontHighlightSmall","",0,0)
        b.legend:ClearAllPoints(); b.legend:SetPoint("BOTTOMRIGHT",-2,2)
        b:SetScript("OnClick",function(self)
            if InCombatLockdown() or box.id~=T.char.active or T.char.layout~="dynamic" then return end
            if not drop(self.command,self.snap) then T.OpenKeypadBinding(self.key,box.layer) end
        end)
        b:SetScript("OnReceiveDrag",function(self)
            if box.id==T.char.active and T.char.layout=="dynamic" then drop(self.command,self.snap) end
        end)
        b:RegisterForDrag("LeftButton")
        b:SetScript("OnDragStart",function(self)
            if box.id==T.char.active and T.char.layout=="dynamic" then T.PickUpPanelPreview(self.command,self.snap) end
        end)
        local function tooltip(self,location)
            GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
            GameTooltip:AddLine(T.layerNames[box.layer].." · "..T.KeyName(self.key),unpack(T.accent[box.layer]))
            if self.command then GameTooltip:AddLine(T.SlotName(T.Slot(self.command)) or T.CommandName(self.command),1,1,1,true) end
            GameTooltip:AddLine("Click to change the binding or learn input.",.65,.87,.79)
            if location then GameTooltip:AddLine(location,1,.83,.42,true) end
            GameTooltip:Show()
        end
        b:SetScript("OnEnter",function(self)
            T.StartBindingLocator(self,"Panels",self.key,box.layer,tooltip)
        end)
        b:SetScript("OnLeave",function(self) T.StopBindingLocator(self); GameTooltip:Hide() end)
        box.cells[i]=b
        return b
    end
    function box:Paint(id,p,layer,cols,rows,keys,hidePrefix)
        self.id,self.layer=id,layer
        local pitch=math.min(48,math.floor(self:GetWidth()/cols),math.floor(self:GetHeight()/rows))
        local x=math.floor((self:GetWidth()-cols*pitch)/2)
        local y=math.floor((self:GetHeight()-rows*pitch)/2)
        for i=1,math.max(cols*rows,self.previousSize or 0) do
            local key=i<=cols*rows and keys[i]
            local b=self.cells[i]
            if key then
                b=b or tile(i)
                b.key,b.layer,b.command,b.snap=key,layer,T.FaceCommand(id,p,key,layer),T.SnapFor(id,key,layer)
                T.PlacePreviewCell(b,x+(i-1)%cols*pitch,-y-math.floor((i-1)/cols)*pitch,math.max(1,T.char.cleanMode and pitch or pitch-1))
                T.SetFaceTexture(b.icon,T.FaceInfo(b.command),b.command)
                T.StyleButtonFace(b,p,key,b.icon)
                local input=T.Input(id,p,key)
                local label=p.showModifierNames and T.ModifierKeyName(p,key,input) or T.KeypadLegend(p,key,layer,input,hidePrefix)
                b.legend:SetText(pitch>=22 and label or "")
                b:Show()
            elseif b then b:Hide() end
        end
        self.previousSize=cols*rows
    end
    return box
end

function T.MakeFocusPreview(parent,menuButton)
    local frame=CreateFrame("Frame",nil,parent)
    frame:SetPoint("TOPLEFT",16,-12); frame:SetSize(438,280)
    T.Text(frame,"GameFontNormalLarge","Focus preview",0,0)
    local main,extra=sampleGrid(frame),sampleGrid(frame)
    frame.main,frame.extra=main,extra
    local caption=T.Text(frame,"GameFontNormal","",0,47)
    local extraCaption=T.Text(frame,"GameFontNormal","",229,47)
    local footer=T.Text(frame,"GameFontHighlightSmall","Click a key to bind it or learn input. Hold a modifier to switch layers.",0,258)
    local selection,profileID
    local choice=menuButton(frame,"",213,0,222,function(button)
        T.ContextMenu(button,function(_,menu)
            menu:CreateRadio("Follow held modifier",function() return selection==nil end,function() selection=nil; frame:Paint() end)
            for _,layer in ipairs(T.layers) do
                if layer=="Base" or T.DynamicLayers()[layer] then
                    menu:CreateRadio(T.layerNames[layer],function(v) return selection==v end,function(v) selection=v; frame:Paint() end,layer)
                end
            end
        end)
    end)
    function frame:Paint()
        local id,p=T.char.active,T.db[T.char.active]
        if not p or not self:IsVisible() or T.char.layout~="dynamic" then return end
        if id~=profileID then profileID,selection=id,nil end
        local enabled=T.DynamicLayers()
        if selection and selection~="Base" and not enabled[selection] then selection=nil end
        local layer=selection or T.HeldLayer(enabled)
        local d=T.char.dynamic
        local split=d.mode~="single"
        choice.label:SetText(selection and ("Preview · "..T.layerNames[layer]) or "Follow held modifier")
        main:ClearAllPoints(); main:SetPoint("TOPLEFT",0,-75); main:SetSize(split and 216 or 438,166)
        extra:ClearAllPoints(); extra:SetPoint("TOPLEFT",226,-75); extra:SetSize(208,166)
        extra:SetShown(split); extraCaption:SetShown(split)
        caption:SetText(T.layerNames[layer].." · focus")
        if split then extraCaption:SetText(T.layerNames[d.static].." · fixed") end
        local cols,rows,keys=T.SharedGrid("dynamic",p)
        main:Paint(id,p,layer,cols,rows,keys,d.hideCenterPrefix)
        if split then extra:Paint(id,p,d.static,cols,rows,keys,d.hideSidePrefix) end
        footer:SetText(selection and "Choose Follow held modifier to preview keyboard input." or "Click a key to bind it or learn input. Hold a modifier to switch layers.")
    end
    frame:SetScript("OnShow",function(self) self:RegisterEvent("MODIFIER_STATE_CHANGED"); self:Paint() end)
    frame:SetScript("OnHide",function(self) self:UnregisterEvent("MODIFIER_STATE_CHANGED") end)
    frame:SetScript("OnEvent",function(self)
        if not selection and main.layer~=T.HeldLayer(T.DynamicLayers()) then self:Paint() end
    end)
    return frame
end
