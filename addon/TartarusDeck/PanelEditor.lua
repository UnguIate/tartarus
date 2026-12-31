local _, T = ...
local function tip(button, title, body)
    button:SetScript("OnEnter",function(self)
        GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
        GameTooltip:AddLine(title, 0.5,0.92,0.75)
        GameTooltip:AddLine(body, 1,1,1,true)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave",function() GameTooltip:Hide() end)
end

local function stepper(parent, label, x, y, change)
    T.Text(parent,"GameFontHighlight",label,x,y+6)
    local g = {}
    g.minus = T.Control(parent,"−",x+81,y,28,26,function() change(-1) end)
    g.value = T.Text(parent,"GameFontHighlight", "",x+113,y+6)
    g.value:SetWidth(24); g.value:SetJustifyH("CENTER")
    g.plus = T.Control(parent,"+",x+142,y,28,26,function() change(1) end)
    function g:Update(value)
        self.value:SetText(value)
        T.Mark(self.minus,false,value > 1)
        T.Mark(self.plus,false,value < 12)
    end
    return g
end

local function cellPicker(parent, modal)
    local overlay, panel = modal(parent,436,302)
    local title = T.Text(panel,"GameFontNormalLarge","",16,14)
    local buttons = {}
    local zoneID, index, pos, profileID
    local function assign(key)
        local zone = T.Zones()[index]
        if zone and zone.id == zoneID and T.char.active==profileID and T.char.layout=="native" then T.EditZone(index,"cell",pos,key) end
        overlay:Hide()
    end
    for key=1,27 do
        local value = key
        buttons[key] = T.Control(panel,"",0,0,63,33,function() assign(value) end)
    end
    local thumbButtons={}
    for i,key in ipairs(T.thumbControls) do
        local slot=({24,29,30})[i]-1
        local b=T.Control(panel,T.padMarks[key],16+slot%6*68,47+math.floor(slot/6)*40,63,33,function() assign(key) end)
        thumbButtons[key]=b
        tip(b,T.KeyName(key),"Use this thumb button's binding for the zone's modifier.")
    end
    T.Control(panel,"Clear cell",16,257,105,28,function() assign(nil) end)
    T.Control(panel,"Cancel",329,257,90,28,function() overlay:Hide() end)
    overlay:EnableKeyboard(true)
    overlay:SetPropagateKeyboardInput(false)
    overlay:SetScript("OnKeyDown",function(self,input) if input=="ESCAPE" then self:Hide() end end)
    function overlay:Start(zone, selected, slot, current, id, p)
        zoneID, index, pos, profileID = zone.id, selected, slot, id
        title:SetText(zone.bar and ("Choose a slot from Bar "..zone.bar) or "Choose a keypad key")
        for key,b in pairs(thumbButtons) do b:SetShown(not zone.bar); T.Mark(b,key==current) end
        for key, b in ipairs(buttons) do
            local visible = not zone.bar or key <= 12
            b:SetShown(visible)
            if visible then
                local i = not zone.bar and key > 23 and key or key-1
                b:ClearAllPoints()
                b:SetPoint("TOPLEFT",panel,"TOPLEFT",16+(i%6)*68,-(47+math.floor(i/6)*40))
                local input = not zone.bar and T.Input(id,p,key)
                b.label:SetText(zone.bar and tostring(key) or ("%d · %s"):format(key,T.Short(input)))
                T.Mark(b,key == current)
            end
        end
        self:Show()
    end
    function overlay:RefreshContext()
        if not self:IsShown() then return end
        local zone=T.Zones()[index]
        if profileID~=T.char.active or T.char.layout~="native" or not zone or zone.id~=zoneID then self:Hide() end
    end
    return overlay
end

local function makeGrid(parent, inspector, sources)
    local grid = CreateFrame("Frame",nil,parent)
    grid:SetPoint("TOPLEFT",parent,"TOPLEFT",236,-112)
    grid:SetSize(490,167)
    grid.tiles = {}
    local function newTile(i)
        local b = T.Control(grid,"",0,0,32,32,function(_,which)
            if T.char.active~=grid.id or T.char.layout~="native" or InCombatLockdown() then return end
            if which=="RightButton" then sources:Start(grid.index,grid.zone,i,grid.id)
            elseif not T.DropOnPanelPreview(grid.tiles[i].command,grid.tiles[i].snap) then inspector:Start(grid,i) end
        end)
        b:RegisterForClicks("LeftButtonUp","RightButtonUp")
        b:SetScript("OnReceiveDrag",function(self)
            if T.char.active==grid.id and T.char.layout=="native" then T.DropOnPanelPreview(self.command,self.snap) end
        end)
        b:RegisterForDrag("LeftButton")
        b:SetScript("OnDragStart",function(self)
            if T.char.active==grid.id and T.char.layout=="native" then T.PickUpPanelPreview(self.command,self.snap) end
        end)
        b.modifierInLegend=true
        b.sourceMark=b:CreateTexture(nil,"OVERLAY")
        b.sourceMark:SetPoint("TOPLEFT",1,-1);b.sourceMark:SetPoint("TOPRIGHT",-1,-1);b.sourceMark:SetHeight(2)
        b.sourceBadge=T.Text(b,"GameFontNormalSmall","",2,3)
        b.icon = b:CreateTexture(nil,"ARTWORK")
        b.icon:SetAllPoints(); b.icon:SetTexCoord(0.07,0.93,0.07,0.93); b.icon:SetAlpha(0.62)
        local function tooltip(self,location)
            GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
            GameTooltip:AddLine(self.description,1,1,1)
            if self.sourceDetail then GameTooltip:AddLine(self.sourceDetail,.75,.88,.87,true) end
            GameTooltip:AddLine(self.key and "Click to change the binding or learn input." or "Click to edit this position.",.6,.86,.76,true)
            GameTooltip:AddLine("Right-click for action sources.",.6,.86,.76,true)
            if location then GameTooltip:AddLine(location,1,.83,.42,true) end
            GameTooltip:Show()
        end
        b:SetScript("OnEnter",function(self)
            if self.key then T.StartBindingLocator(self,"Panels",self.key,self.layer,tooltip)
            else tooltip(self) end
        end)
        b:SetScript("OnLeave",function(self) T.StopBindingLocator(self); GameTooltip:Hide() end)
        return b
    end
    function grid:Update(zone, index, id, p)
        local cols, rows, keys = T.ZoneGrid(zone,p)
        self.zone,self.index,self.id,self.profile,self.keys = zone,index,id,p,keys
        local pitch = math.min(48,math.floor(self:GetWidth()/cols),math.floor(self:GetHeight()/rows))
        local left = math.floor((self:GetWidth()-pitch*cols)/2)
        local top = math.floor((self:GetHeight()-pitch*rows)/2)
        local used,following,pets = 0,0,0
        local slotLegends = zone.bar and T.KeypadSlotLegends(id,p)
        for i=1,cols*rows do
            local b = self.tiles[i] or newTile(i)
            self.tiles[i] = b
            T.PlacePreviewCell(b,left+((i-1)%cols)*pitch,-top-math.floor((i-1)/cols)*pitch,T.char.cleanMode and pitch or pitch-2)
            local key = keys[i]
            local action,command=T.ZoneCellSource(zone,i,key,id,p)
            b.key,b.layer,b.command=not zone.bar and key or nil,zone.layer,command
            local label
            if key then
                used = used+1
                if zone.bar then
                    local control = slotLegends and slotLegends[command]
                    local chord = command and GetBindingKey(command)
                    label = control and T.KeypadLegend(p,control.key,control.layer,nil,true) or (chord and GetBindingText(chord,1)) or tostring(key)
                else
                    local input = T.Input(id,p,key)
                    label = T.ModifierKeyName(p,key,input) or T.KeypadLegend(p,key,zone.layer,input,true) or T.Short(input)
                end
            end
            local explicit=zone.actions and zone.actions[i]
            b.snap=key and not zone.bar and not explicit and T.SnapFor(id,key,zone.layer)
            if explicit and not key then used=used+1 end
            if explicit and (not key or (not zone.bar and T.Effective(id,p,key,zone.layer)~=command)) then
                label="#"..((explicit.slot-1)%12+1)
            end
            b.sourceMark:SetShown(action~=nil and (action.kind=="main" or action.kind=="pet"))
            b.sourceBadge:SetText(pitch>=26 and action and (action.kind=="main" and "|cff69e8c4M|r" or action.kind=="pet" and "|cffffc257P|r") or "")
            b.sourceDetail=action and T.ZoneActionDescription(action) or nil
            if action and action.kind=="main" then
                following=following+1
                b.sourceMark:SetColorTexture(.41,.91,.77,1)
                b.sourceDetail=b.sourceDetail.." · follows stance and form changes"
            elseif action and action.kind=="pet" then
                pets=pets+1;b.sourceMark:SetColorTexture(1,.76,.34,1)
            end
            b.description = (key or explicit) and ((key and (zone.bar and ("Slot "..key) or T.KeyName(key)) or "Panel button").." · "..T.CommandName(command)) or "Empty cell"
            b.label:SetText(pitch >= 19 and (label or "+") or "")
            T.SetFaceTexture(b.icon,T.FaceInfo(command),command)
            T.StyleButtonFace(b, p, not zone.bar and key)
            b.fill:SetColorTexture(key and 0.16 or 0.075,key and 0.25 or 0.105,key and 0.28 or 0.125,1)
            b:Show()
        end
        for i=cols*rows+1,#self.tiles do self.tiles[i]:Hide() end
        return used,following,pets
    end
    return grid
end

function T.MakePanelEditor(e, page, card, modal, menuButton)
    local ui = {families={}, listRows={}, sources={}, barButtons={}, layerButtons={}}
    local index, zone, profile
    local function edit(action, a, b) T.EditZone(index,action,a,b) end
    local function family(id) return function() T.SetLayout(id) end end
    local modes=card(page,20,112,245,70)
    T.Text(modes,"GameFontNormalSmall","Panel mode",10,8)
    for i, item in ipairs({{"native","Native zones"},{"dynamic","Focus"}}) do
        ui.families[item[1]] = T.Control(modes,item[2],10+(i-1)*115,30,110,29,family(item[1]))
    end
    local options=card(page,275,112,745,70)
    local contextTitle=T.Text(options,"GameFontNormalSmall","",12,8)
    ui.visible=T.Control(options,"",600,30,132,29,T.ToggleBars)

    local list = card(page,20,194,222,322)
    local details = card(page,254,194,766,322)
    ui.list,ui.details = list,details
    local heading=T.Text(list,"GameFontNormalLarge","Zones",14,12)
    local prev = T.Control(list,"‹",155,8,24,24,function() ui:Select(index-1) end)
    local nextZone = T.Control(list,"›",184,8,24,24,function() ui:Select(index+1) end)
    for i=1,5 do
        local row = T.Control(list,"",10,43+(i-1)*30,202,27,function(self) ui:Select(self.index) end)
        row.label:ClearAllPoints(); row.label:SetPoint("LEFT",8,0)
        row.label:SetWidth(143); row.label:SetMaxLines(1); row.label:SetJustifyH("LEFT")
        row.shape=T.Text(row,"GameFontHighlightSmall","",155,7)
        row.selection=row:CreateTexture(nil,"OVERLAY")
        row.selection:SetPoint("TOPLEFT"); row.selection:SetPoint("BOTTOMLEFT"); row.selection:SetWidth(3)
        row.selection:SetColorTexture(0.47,0.91,0.72,1)
        ui.listRows[i] = row
    end
    function ui:Select(n)
        if n < 1 or n > #T.Zones() then return end
        T.char.zoneSelection = n
        T.UpdateEditor()
    end
    list:EnableMouseWheel(true)
    list:SetScript("OnMouseWheel",function(_,delta) ui:Select(index+(delta>0 and -1 or 1)) end)
    T.Control(list,"+ Add zone",10,204,99,28,function() edit("add") end)
    local duplicate=T.Control(list,"Duplicate",115,204,97,28,function() edit("duplicate") end)
    local remove=T.Control(list,"Remove",10,240,99,27,function() edit("remove") end)
    local undo=T.Control(list,"Undo",115,240,97,27,function() edit("undo") end)
    tip(undo,"Undo zone edit","Restore the previous zone list, name, grid or cell assignment.")
    local restore=T.Control(list,"Restore starter zones",10,276,202,23,function() edit("restore") end)
    tip(restore,"Restore starter zones","Bring back the original four keypad zones. Undo restores your custom list.")

    T.Text(details,"GameFontNormalSmall","ZONE NAME",16,12)
    local name=T.StyleUIText(CreateFrame("EditBox",nil,details,"InputBoxTemplate"))
    ui.zoneName=name
    name:SetSize(147,26); name:SetPoint("TOPLEFT",details,"TOPLEFT",20,-34)
    name:SetAutoFocus(false); name:SetMaxLetters(32)
    local function rename() local value=name:GetText(); name:ClearFocus(); edit("name",value); T.UpdateEditor() end
    T.Control(details,"Rename",174,33,62,26,rename)
    name:SetScript("OnEnterPressed",rename)
    name:SetScript("OnEscapePressed",function() name:ClearFocus(); T.UpdateEditor() end)
    T.Text(details,"GameFontNormalSmall","SHOW ACTIONS FROM",277,12)
    local sourceNames = {{"Base","Native"},{"Shift","Shift"},{"Ctrl","Ctrl"},{"Alt","Alt"},{"bar","WoW bar"}}
    for i, source in ipairs(sourceNames) do
        local value=source[1]
        ui.sources[value]=T.Control(details,source[2],277+(i-1)*91,33,84,26,function()
            edit("source", value == "bar" and (zone.bar or 4) or value)
        end)
    end
    for i=1,8 do
        local bar=i
        ui.barButtons[i]=T.Control(details,tostring(i),277+(i-1)*52,66,47,23,function() edit("source",bar) end)
    end
    T.Text(details,"GameFontNormalSmall","GRID",16,90)
    local main=T.Control(details,"5 × 3",16,112,77,28,function() edit("preset","main") end)
    local full=T.Control(details,"Full keypad",99,112,109,28,function() edit("preset","full") end)
    local function resize(dx,dy)
        local c,r=T.ZoneGrid(zone,profile)
        edit("resize",c+dx,r+dy)
    end
    local columns=stepper(details,"Columns",16,145,function(n) resize(n,0) end)
    local rows=stepper(details,"Rows",16,175,function(n) resize(0,n) end)
    ui.physicalColumns=menuButton(details,"Key columns…",16,206,192,function(button)
        local selected,zoneID,preset=index,zone.id,T.char.active
        T.ContextMenu(button,function(_,menu)
            T.KeypadColumnMenu(menu,T.ZoneColumns(zone,profile),function(chosen)
                local current=T.Zones()[selected]
                if current and current.id==zoneID and T.char.active==preset then T.EditZone(selected,"columns",chosen) end
            end)
        end)
    end)
    ui.includeThumbs=T.Control(details,"Thumb keys",16,241,103,25,function() edit("thumbs",not zone.thumbs) end)
    tip(ui.includeThumbs,"Thumb keys in the grid","Use HyperShift and the two thumb switches in the three gaps of the full keypad. Their actions follow the selected modifier.")
    local blank=T.Control(details,"Clear grid",124,241,84,25,function() edit("preset","blank") end)
    tip(blank,"Clear this grid","Empty the cells in this zone. Your abilities and bindings stay available.")
    local sources=T.MakeZoneActionEditor(e,modal,menuButton)
    ui.actionSources=sources
    local sourceButton=T.Control(details,"Advanced sources…",16,273,192,27,function()
        if zone then sources:Start(index,zone,1,T.char.active) end
    end)
    tip(sourceButton,"Action sources","Choose which buttons or rows follow the main action page, stay on a fixed slot or show pet commands.")
    local picker=cellPicker(e,modal)
    ui.picker=picker
    ui.inspector=T.MakePanelCellInspector(e,modal,picker,sources)
    local grid=makeGrid(details,ui.inspector,sources)
    ui.grid=grid
    local gridSummary=T.Text(details,"GameFontHighlightSmall","",236,292)
    gridSummary:SetWidth(490); gridSummary:SetJustifyH("CENTER")

    local empty=card(page,254,194,766,322)
    T.Text(empty,"GameFontNormalLarge","Add your first zone",26,100)
    T.Text(empty,"GameFontHighlight","Choose a keypad layer or a WoW action bar to display.",26,138)
    T.Control(empty,"+ Add zone",26,179,125,30,function() edit("add") end)
    local mouse=T.Control(options,"",280,30,106,29,function()
        if not InCombatLockdown() then T.char.hideNativeMouse=not T.char.hideNativeMouse; T.Refresh() end
    end)
    local spare=T.Control(options,"",394,30,159,29,function()
        if not InCombatLockdown() then T.char.showUnplaced=not T.char.showUnplaced; T.Refresh() end
    end)
    tip(spare,"Unplaced action slots","Show the rest of the six managed action bars in Other slots. Displaced keypad abilities are available there automatically.")

    ui.align=T.Control(options,"Line up zones",12,30,111,29,function() T.AlignZoneRow(T.ZoneRowGap()) end)
    tip(ui.align,"Line up zones","Place one zone for each modifier in a level row, keeping their left-to-right order.")
    ui.rowGap=menuButton(options,"",131,30,141,function(button)
        T.ContextMenu(button,function(_,menu)
            menu:CreateTitle("Space between zones")
            for _,gap in ipairs(T.zoneRowGaps) do
                menu:CreateRadio(gap.." px",function(v) return T.ZoneRowGap()==v end,T.AlignZoneRow,gap)
            end
            if T.char.rowGapUndo then
                menu:CreateDivider()
                menu:CreateButton("Undo row alignment",T.UndoAutoArrange)
            end
        end)
    end)
    local other=card(page,20,194,514,322)
    local previewCard=card(page,546,194,474,322)
    ui.focusPreview=T.MakeFocusPreview(previewCard,menuButton)
    T.Text(other,"GameFontNormalLarge","Focus keypad",16,16)
    T.Text(other,"GameFontHighlight","Hold to switch",16,65)
    for i,value in ipairs(T.padModifiers) do
        local layer=value
        ui.layerButtons[layer]=T.Control(other,layer,162+(i-1)*108,55,102,29,function()
            if InCombatLockdown() then return end
            local enabled=T.DynamicLayers()
            enabled[layer]=not enabled[layer]
            T.char.dynamic.layers=enabled
            T.Refresh()
        end)
    end
    T.Text(other,"GameFontHighlight","Keypad shape",16,107)
    local five=T.Control(other,"5 × 3",162,97,76,28,function() T.SetSharedGrid("main") end)
    local all=T.Control(other,"Full keypad",244,97,108,28,function() T.SetSharedGrid("full") end)
    local thumbs=T.Control(other,"",358,97,122,28,function()
        local shape=T.char.gridShapes and T.char.gridShapes.dynamic
        T.SetSharedGrid("thumbs",not (shape and shape.thumbs))
    end)
    tip(thumbs,"Thumb keys in the grid","Show the thumb buttons in rows four and five. Full keypad displays all three thumb positions.")
    local columnsMenu=menuButton(other,"Key columns",16,140,126,function(button)
        T.ContextMenu(button,function(_,menu)
            T.KeypadColumnMenu(menu,T.SharedColumns("dynamic",profile),function(cols) T.SetSharedGrid("columns",cols) end)
        end)
    end)
    local function sharedResize(dx,dy)
        local c,r=T.SharedGrid("dynamic",profile)
        T.SetSharedGrid(nil,c+dx,r+dy)
    end
    local sharedCols=stepper(other,"Columns",148,140,function(n) sharedResize(n,0) end)
    local sharedRows=stepper(other,"Rows",326,140,function(n) sharedResize(0,n) end)
    local companionNames={single="Off",split="Always visible",dim="Dim in combat",hide="Hide in combat"}
    local function companionMode()
        local d=T.char.dynamic
        return d.mode=="rest" and (d.hideRest and "hide" or "dim") or d.mode
    end
    local companion=menuButton(options,"",12,30,230,function(button)
        T.ContextMenu(button,function(_,menu)
            menu:CreateTitle("Extra fixed panel")
            for _,v in ipairs({"single","split","dim","hide"}) do
                menu:CreateRadio(companionNames[v],function(k) return companionMode()==k end,function(k)
                    if InCombatLockdown() then return end
                    local d=T.char.dynamic
                    d.mode=(k=="dim" or k=="hide") and "rest" or k
                    d.hideRest=k=="hide" or nil
                    T.Refresh()
                end,v)
            end
        end)
    end)
    local companionLayer=menuButton(options,"",251,30,187,function(button)
        T.ContextMenu(button,function(_,menu)
            menu:CreateTitle("Layer on the fixed panel")
            for _,v in ipairs(T.layers) do
                menu:CreateRadio(T.layerNames[v],function(k) return T.char.dynamic.static==k end,function(k)
                    if not InCombatLockdown() then T.char.dynamic.static=k; T.Refresh() end
                end,v)
            end
        end)
    end)
    ui.companion,ui.companionLayer=companion,companionLayer
    local line=other:CreateTexture(nil,"ARTWORK")
    line:SetColorTexture(0.21,0.29,0.32); line:SetHeight(1)
    line:SetPoint("TOPLEFT",16,-191); line:SetPoint("TOPRIGHT",-16,-191)
    local watchTitle=T.Text(other,"GameFontNormalLarge","Cooldown reminders",16,207)
    T.Text(other,"GameFontHighlightSmall","Click a key in the Focus preview and choose Pin cooldown reminder.",16,239)
    local arrange=T.Control(other,"Place reminders",16,266,227,30,function() T.ToggleArrangement(true) end)
    tip(arrange,"Place reminders","Drag each reminder anywhere in Arrange panels. All pinned reminders appear while arranging.")
    ui.reminderOptions=menuButton(other,"Reminder options",253,266,238,T.OpenWatchOptions)
    local off=card(page,20,118,1000,152)
    T.Text(off,"GameFontNormalLarge","How do you move your character?",18,18)
    local guide=T.Text(off,"GameFontHighlight","Choose Analog preset above if you steer with your thumbstick. Choose ESDF or WASD if you move with those keys.",18,60)
    guide:SetWidth(960); guide:SetWordWrap(true)
    T.Text(off,"GameFontHighlightSmall","Off uses your regular WoW bars and bindings. You can switch back at any time.",18,108)

    function ui:Update(id,p)
        sources:RefreshContext()
        picker:RefreshContext()
        profile = p
        local layout=T.char.layout
        local native=layout=="native"
        local zones=p and T.Zones()
        index=zones and math.max(1,math.min(tonumber(T.char.zoneSelection) or 1,#zones))
        zone=zones and zones[index]
        off:SetShown(not p)
        modes:SetShown(p~=nil)
        options:SetShown(p~=nil)
        for key,b in pairs(self.families) do T.Mark(b,key==layout,p~=nil) end
        self.visible.label:SetText(T.char.bars and "Panels · On" or "Panels · Off")
        T.Mark(self.visible,T.char.bars,p~=nil)
        list:SetShown(native and p~=nil)
        details:SetShown(native and p~=nil and zone~=nil)
        empty:SetShown(native and p~=nil and zone==nil)
        other:SetShown(not native and p~=nil)
        previewCard:SetShown(not native and p~=nil)
        companion:SetShown(not native and p~=nil)
        companionLayer:SetShown(not native and p~=nil and T.char.dynamic.mode~="single")
        mouse:SetShown(native and p~=nil)
        spare:SetShown(native and p~=nil)
        self.align:SetShown(native and p~=nil)
        self.rowGap:SetShown(native and p~=nil)
        if not p then return end
        if native then
            local count=0
            for _,layer in ipairs(T.layers) do if T.PrimaryZone(layer) then count=count+1 end end
            local canAlign=p and T.char.bars and not T.nativeIssue and count>=2
            T.Mark(self.align,false,not not canAlign)
            T.Mark(self.rowGap,false,not not canAlign)
            self.rowGap.label:SetText("Zone gap · "..T.ZoneRowGap().." px")
        end
        contextTitle:SetText(native and (zone and zone.bar and "Click a button to change its action source." or "Click a key in the preview to change its binding or learn input.") or "Hold a modifier to change the keys on one panel.")
        if not native then
            local d=T.char.dynamic
            for layer,b in pairs(self.layerButtons) do T.Mark(b,T.DynamicLayers()[layer]) end
            local c,r=T.SharedGrid("dynamic",p)
            sharedCols:Update(c); sharedRows:Update(r)
            local columns=T.SharedColumns("dynamic",p)
            T.Mark(five,c==5 and r==3 and table.concat(columns,",")=="2,3,4,5,6")
            T.Mark(all,c==6 and r==5 and table.concat(columns,",")=="1,2,3,4,5,6")
            companion.label:SetText("Fixed panel · "..companionNames[companionMode()])
            companionLayer.label:SetText("Layer · "..T.layerNames[d.static])
            local shape=T.char.gridShapes and T.char.gridShapes.dynamic
            thumbs.label:SetText("Thumb keys · "..(shape and shape.thumbs and "On" or "Off"))
            T.Mark(thumbs,shape and shape.thumbs)
            self.focusPreview:Paint()
            local count=0
            for layer,keys in pairs(p.watches or {}) do
                for key,on in pairs(keys) do
                    if on and T.KeypadControlEnabled(p,key,layer) then count=count+1 end
                end
            end
            watchTitle:SetText(count>0 and ("Cooldown reminders · "..count) or "Cooldown reminders")
            T.Mark(arrange,false,count>0 and T.char.bars)
            return
        end
        mouse.label:SetText(T.char.hideNativeMouse and "Mouse · Off" or "Mouse · On")
        spare.label:SetText(T.char.showUnplaced and "Unplaced slots · On" or "Unplaced slots · Off")
        T.Mark(mouse,not T.char.hideNativeMouse); T.Mark(spare,T.char.showUnplaced)
        heading:SetText("Zones · "..#zones)
        T.Mark(prev,false,index>1); T.Mark(nextZone,false,index<#zones)
        local start=math.max(1,math.min(index-2,#zones-4))
        for i,b in ipairs(self.listRows) do
            local n=start+i-1
            local z=zones[n]
            b.index=n; b:SetShown(z~=nil)
            if z then
                local c,r=T.ZoneGrid(z,p)
                b.label:SetText(T.ZoneName(z)); b.shape:SetText(c.." × "..r)
                b.selection:SetShown(n==index)
                T.Mark(b,n==index)
            end
        end
        T.Mark(duplicate,false,zone~=nil); T.Mark(remove,false,zone~=nil); T.Mark(undo,false,T.ZoneUndoAvailable())
        T.Mark(restore,false,T.char.nativeZones~=nil)
        if not zone then return end
        if self.namedZone~=zone or not name:HasFocus() then name:SetText(T.ZoneName(zone)); self.namedZone=zone end
        for source,b in pairs(self.sources) do T.Mark(b,source==(zone.bar and "bar" or zone.layer)) end
        for bar,b in ipairs(self.barButtons) do b:SetShown(zone.bar~=nil); T.Mark(b,zone.bar==bar) end
        local c,r=T.ZoneGrid(zone,p)
        main.label:SetText(zone.bar and "6 × 2" or "5 × 3")
        T.Mark(main,zone.shape~="custom" and zone.shape~="full" and (zone.bar or c==5))
        full:SetShown(not zone.bar); T.Mark(full,zone.shape=="full")
        columns:Update(c); rows:Update(r)
        ui.physicalColumns:SetShown(not zone.bar); ui.includeThumbs:SetShown(not zone.bar)
        ui.includeThumbs.label:SetText(zone.thumbs and "Thumb keys · On" or "Thumb keys · Off")
        T.Mark(ui.includeThumbs,zone.thumbs==true)
        local used,following,pets=grid:Update(zone,index,id,p)
        local summary=("%d %s"):format(used,zone.bar and "slots" or "buttons")
        if following>0 then summary=summary..("   |cff69e8c4M · %d follow main bar|r"):format(following) end
        if pets>0 then summary=summary..("   |cffffc257P · %d pet|r"):format(pets) end
        gridSummary:SetText(summary.."\nClick to edit  ·  Drop an ability onto an action slot")
    end
    return ui
end
