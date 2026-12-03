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

function T.MakePanelCellInspector(editor,modal,picker,sources)
    local window,panel=modal(editor,456,282)
    local title=T.Text(panel,"GameFontNormalLarge","",18,16)
    T.Control(panel,"Done",355,12,83,26,function() window:Hide() end)
    local face=CreateFrame("Button",nil,panel)
    face:SetPoint("TOPLEFT",18,-57); face:SetSize(61,61)
    T.Fill(face,"BACKGROUND",.14,.20,.23)
    local icon=face:CreateTexture(nil,"ARTWORK")
    icon:SetAllPoints(); icon:SetTexCoord(.07,.93,.07,.93)
    local ability=T.Text(panel,"GameFontHighlight","",91,63)
    ability:SetWidth(340); ability:SetJustifyH("LEFT")
    local binding=T.Text(panel,"GameFontHighlightSmall","",91,85)
    binding:SetWidth(340); binding:SetJustifyH("LEFT")
    local hint=T.Text(panel,"GameFontHighlightSmall","",18,134)
    hint:SetWidth(420); hint:SetJustifyH("LEFT")
    local index,zoneID,pos,id
    local function current()
        if id~=T.char.active or T.char.layout~="native" or InCombatLockdown() then return end
        local p,zone=T.db[id],T.Zones()[index]
        if not p or not zone or zone.id~=zoneID then return end
        local cols,rows,keys=T.ZoneGrid(zone,p)
        if pos<1 or pos>cols*rows then return end
        local key=keys[pos]
        local action,command=T.ZoneCellSource(zone,pos,key,id,p)
        return zone,p,key,cols,action,command
    end
    local bind=T.Control(panel,"Edit keybinding…",18,170,202,31,function()
        local zone,p,key=current()
        if not zone or zone.bar or not key then return end
        window:Hide()
        if T.SnapFor(id,key,zone.layer) then T.OpenSnapEditor(key,zone.layer)
        else T.OpenKeypadBinding(key,zone.layer,true) end
    end)
    local move=T.Control(panel,"Choose keypad key…",230,170,208,31,function()
        local zone,p,key=current()
        if not zone then return end
        window:Hide(); picker:Start(zone,index,pos,key,id,p)
    end)
    local divider=panel:CreateTexture(nil,"ARTWORK")
    divider:SetColorTexture(.22,.3,.34,1); divider:SetHeight(1)
    divider:SetPoint("TOPLEFT",18,-224); divider:SetPoint("TOPRIGHT",-18,-224)
    T.Text(panel,"GameFontNormalSmall","Advanced",18,245)
    T.Control(panel,"Action source and row…",191,232,247,31,function()
        local zone=current()
        if zone then window:Hide(); sources:Start(index,zone,pos,id) end
    end)
    local function cursorAction(run)
        local zone,_,key,_,_,cmd=current()
        if zone then run(cmd,key and not zone.bar and not (zone.actions and zone.actions[pos]) and T.SnapFor(id,key,zone.layer)) end
    end
    local function place() cursorAction(drop) end
    face:SetScript("OnReceiveDrag",place); face:SetScript("OnClick",place)
    face:RegisterForDrag("LeftButton")
    face:SetScript("OnDragStart",function() cursorAction(T.PickUpPanelPreview) end)
    function window:RefreshContext()
        if not self:IsShown() then return end
        local zone,p,key,cols,action,command=current()
        if not zone then self:Hide(); return end
        title:SetText(key and (zone.bar and "Bar "..zone.bar.." · button "..key or T.KeyName(key)) or "Empty position")
        local texture,slot=T.FaceInfo(command)
        T.SetFaceTexture(icon,texture,command)
        local name=slot and T.SlotName(slot)
        ability:SetText(name or (slot and "Empty action slot" or command and T.CommandName(command) or "No action assigned"))
        local detail=action and T.ZoneActionDescription(action) or (command and T.CommandName(command))
        local location=T.ZoneName(zone).."  ·  "..(detail or ("Row %d, column %d"):format(math.ceil(pos/cols),(pos-1)%cols+1))
        if key and not zone.bar and zone.actions and zone.actions[pos] then
            local assigned=T.Effective(id,p,key,zone.layer)
            if assigned~=command then location=location.."\nKey currently uses "..(assigned and T.CommandName(assigned) or "no binding") end
        end
        binding:SetText(location)
        local snap=key and not zone.bar and T.SnapFor(id,key,zone.layer)
        hint:SetText(snap and not (zone.actions and zone.actions[pos]) and "Snap Flex uses separate press and release actions. Choose Edit keybinding to change them."
            or slot and "Drag an ability between action slots, or drop one here from your spellbook or bags."
            or (key and not zone.bar and "Choose a WoW command or an action-bar slot for this key." or "Choose a position or an action source for this button."))
        local editable=key and not zone.bar and not T.EditReason(id,p,key,zone.layer)
        T.Mark(bind,false,not not editable)
        move.label:SetText(zone.bar and "Choose bar button…" or "Choose keypad key…")
    end
    function window:Start(grid,position)
        index,zoneID,pos,id=grid.index,grid.zone.id,position,grid.id
        self:Show(); self:RefreshContext()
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
        b:SetScript("OnEnter",function(self)
            GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
            GameTooltip:AddLine(T.layerNames[box.layer].." · "..T.KeyName(self.key),unpack(T.accent[box.layer]))
            if self.command then GameTooltip:AddLine(T.SlotName(T.Slot(self.command)) or T.CommandName(self.command),1,1,1,true) end
            GameTooltip:AddLine("Click to edit this key.",.65,.87,.79)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave",function() GameTooltip:Hide() end)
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
                b.key,b.command,b.snap=key,T.FaceCommand(id,p,key,layer),T.SnapFor(id,key,layer)
                T.PlacePreviewCell(b,x+(i-1)%cols*pitch,-y-math.floor((i-1)/cols)*pitch,math.max(1,pitch-1))
                T.SetFaceTexture(b.icon,T.FaceInfo(b.command),b.command)
                T.DrawFingerGuide(b,p,key,b.icon)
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
    local footer=T.Text(frame,"GameFontHighlightSmall","Hold a modifier to preview its bindings.",0,258)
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
        footer:SetText(selection and "Choose Follow held modifier to preview keyboard input." or "Hold a modifier to preview its bindings.")
    end
    frame:SetScript("OnShow",function(self) self:RegisterEvent("MODIFIER_STATE_CHANGED"); self:Paint() end)
    frame:SetScript("OnHide",function(self) self:UnregisterEvent("MODIFIER_STATE_CHANGED") end)
    frame:SetScript("OnEvent",function(self)
        if not selection and main.layer~=T.HeldLayer(T.DynamicLayers()) then self:Paint() end
    end)
    return frame
end
