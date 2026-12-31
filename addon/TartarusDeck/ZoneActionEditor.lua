local _,T=...
local names={main="Follow main bar",fixed="Fixed slot",pet="Pet bar",default="Zone default"}
local function defaultCommand(zone,key,id,p)
    if not key then return end
    if zone.bar then return T.barPrefixes[zone.bar]..key end
    return T.FaceCommand(id,p,key,zone.layer)
end

-- The inspector describes the action a panel actually displays, including inherited
-- main-bar commands in older layouts that have no explicit source metadata.
function T.ZoneCellSource(zone,pos,key,id,p)
    local command=T.ZoneActionCommand(zone,pos) or defaultCommand(zone,key,id,p)
    local action=T.ZoneActionFromCommand(command)
    return action,command
end

local function describe(action)
    if action.kind=="main" then return "Main bar · button "..action.slot end
    if action.kind=="pet" then return "Pet bar · button "..action.slot end
    return ("Fixed page %d · button %d"):format(math.ceil(action.slot/12),(action.slot-1)%12+1)
end
T.ZoneActionDescription=describe

-- Changing the displayed source and changing the physical keys are separate
-- operations. Validate the entire selection before installing a binding plan.
local function bindKeys(zone,first,count,id,p)
    if InCombatLockdown() or T.char.active~=id or not p or zone.bar then return nil,"Choose a keypad zone outside combat." end
    local _,_,keys=T.ZoneGrid(zone,p)
    local changes={}
    local mapped=0
    for pos=first,first+count-1 do
        local key=keys[pos]
        if key then
            local why=T.EditReason(id,p,key,zone.layer)
            if why then return nil,T.KeyName(key).." · "..why end
            if T.SnapFor(id,key,zone.layer) then return nil,T.KeyName(key).." uses Snap Flex. Click its preview and choose Snap Flex." end
            if not T.Input(id,p,key) or T.BindingKey(id,p,key)~=key then
                return nil,T.KeyName(key).." needs a separate input. Click its preview and choose Learn input."
            end
            local source=zone.actions and zone.actions[pos]
            local command=source and T.ZoneActionBinding(source)
            if not command then return nil,"Apply a source to the panel before binding its keys." end
            if changes[key] and changes[key]~=command then return nil,T.KeyName(key).." appears twice with different actions." end
            changes[key]=command
            mapped=mapped+1
        end
    end
    if mapped==0 then return nil,"Assign a keypad key to this position first." end
    local scoped=T.KeyBindings(id,p)
    local bindings={}
    for k,v in pairs(scoped[zone.layer]) do bindings[k]=v end
    for key,command in pairs(changes) do bindings[key]=command end
    local ok,err=T.Change(scoped,zone.layer,bindings)
    if ok then return true,("Bound %d %s on %s · %s."):format(mapped,mapped==1 and "key" or "keys",T.profileLabels[id],T.layerNames[zone.layer]) end
    return nil,err
end

function T.MakeZoneActionEditor(parent,modal,menuButton)
    local window,panel=modal(parent,610,354)
    T.Text(panel,"GameFontNormalLarge","Advanced action sources",18,15)
    local subtitle=T.Text(panel,"GameFontHighlight","",18,46)
    local id,index,zoneID,position,wholeRow,kind,slot,message
    local update,selectPosition
    local function current()
        local zone=T.Zones()[index]
        if T.char.active==id and T.char.layout=="native" and zone and zone.id==zoneID then
            return zone,T.db[id]
        end
    end
    local function range(cols)
        return wholeRow and math.floor((position-1)/cols)*cols+1 or position,wholeRow and cols or 1
    end
    local function posName(row,col) return ("Row %d · column %d"):format(row,col) end
    local positionMenu=menuButton(panel,"",18,69,229,function(b)
        local zone,p=current()
        if not zone then return end
        local cols,rows=T.ZoneGrid(zone,p)
        T.ContextMenu(b,function(_,menu)
            menu:CreateTitle("Choose a panel position")
            for row=1,rows do
                local rowNo=row
                local sub=wholeRow and menu or menu:CreateButton("Row "..row)
                if wholeRow then
                    sub:CreateButton("Row "..row,function() selectPosition((rowNo-1)*cols+1,true) end)
                else
                    for col=1,cols do
                        local pos=(row-1)*cols+col
                        sub:CreateButton(posName(row,col),function() selectPosition(pos,false) end)
                    end
                end
            end
        end)
    end)
    local one=T.Control(panel,"This button",258,69,150,29,function() selectPosition(position,false) end)
    local row=T.Control(panel,"Whole row",418,69,174,29,function() selectPosition(position,true) end)
    T.Text(panel,"GameFontNormal","Show actions from",18,114)
    local choices={}
    for i,v in ipairs({"default","main","fixed","pet"}) do
        local value=v
        choices[v]=T.Control(panel,names[v],18+(i-1)*145,136,139,30,function()
            local zone,p=current()
            if not zone then return end
            local cols=T.ZoneGrid(zone,p)
            local _,n=range(cols)
            if value~="default" then
                local cap=T.ZoneActionLimit(value)
                if not T.ZoneActionSupported(value) or n>cap then return end
                if kind~=value then
                    local preferred=value=="fixed" and slot or (slot-1)%12+1
                    slot=math.min(preferred,cap-n+1)
                end
            end
            kind,message=value,nil
            update()
        end)
    end
    local pageMenu=menuButton(panel,"",18,181,204,function(b)
        T.ContextMenu(b,function(_,menu)
            menu:CreateTitle("Fixed action page")
            for page=1,math.ceil(T.ZoneActionLimit("fixed")/12) do
                local n=page
                local label="Page "..page
                for bar,pageID in ipairs(T.barPages) do
                    if pageID==page then label=label.." · Bar "..bar;break end
                end
                menu:CreateRadio(label,function() return math.ceil(slot/12)==n end,function()
                    slot=(n-1)*12+(slot-1)%12+1
                    message=nil;update()
                end)
            end
        end)
    end)
    local slotMenu=menuButton(panel,"",233,181,205,function(b)
        T.ContextMenu(b,function(_,menu)
            menu:CreateTitle(wholeRow and "First button in row" or "Source button")
            local base=kind=="fixed" and math.floor((slot-1)/12)*12 or 0
            local zone,p=current()
            if not zone then return end
            local cols=T.ZoneGrid(zone,p)
            local _,n=range(cols)
            local max=math.min(kind=="pet" and 10 or 12,T.ZoneActionLimit(kind)-base-n+1)
            for i=1,max do
                local value=base+i
                menu:CreateRadio(tostring(i),function() return slot==value end,function() slot=value;message=nil;update() end)
            end
        end)
    end)
    local hint=T.Text(panel,"GameFontHighlight","",18,226)
    hint:SetWidth(570);hint:SetWordWrap(true);hint:SetJustifyH("LEFT")
    local status=T.Text(panel,"GameFontHighlightSmall","",18,267)
    status:SetWidth(574);status:SetWordWrap(true);status:SetJustifyH("LEFT")
    local apply=T.Control(panel,"Apply to panel",18,307,174,30,function()
        local zone,p=current()
        if not zone or InCombatLockdown() then return end
        local cols=T.ZoneGrid(zone,p)
        local descriptor=kind~="default" and {kind=kind,slot=slot} or nil
        local target=wholeRow and math.ceil(position/cols) or position
        local ok=T.EditZone(index,wholeRow and "actionRow" or "action",target,descriptor)
        message=ok and (wholeRow and "Row updated." or "Button updated.") or nil
        update()
    end)
    local bind=T.Control(panel,"Bind keypad to panel",201,307,224,30,function()
        local zone,p=current()
        if not zone then return end
        local cols=T.ZoneGrid(zone,p)
        local first,n=range(cols)
        local _,msg=bindKeys(zone,first,n,id,p)
        message=msg;update()
    end)
    T.Control(panel,"Done",488,307,104,30,function() window:Hide() end)
    update=function()
        local zone,p=current()
        if not zone or not p then window:Hide();return end
        local cols,rows,keys=T.ZoneGrid(zone,p)
        if position>cols*rows then window:Hide();return end
        local first,n=range(cols)
        local matching,assigned=true,0
        local counts={main=0,fixed=0,pet=0}
        for i=0,n-1 do
            local source=T.ZoneCellSource(zone,first+i,keys[first+i],id,p)
            if source then counts[source.kind]=counts[source.kind]+1 end
            local saved=zone.actions and zone.actions[first+i]
            if kind=="default" then matching=matching and not saved
            else matching=matching and saved and saved.kind==kind and saved.slot==slot+i end
            if keys[first+i] then assigned=assigned+1 end
        end
        local currentSource
        if wholeRow then
            currentSource=("%d main bar, %d fixed, %d pet"):format(counts.main,counts.fixed,counts.pet)
        else
            local source,command=T.ZoneCellSource(zone,position,keys[position],id,p)
            currentSource=source and describe(source) or (command and T.CommandName(command) or "Empty")
        end
        subtitle:SetText(T.ZoneName(zone).." · "..T.profileLabels[id].."     Current · "..currentSource)
        positionMenu.label:SetText(wholeRow and "Row "..math.ceil(position/cols) or posName(math.ceil(position/cols),(position-1)%cols+1))
        T.Mark(one,not wholeRow);T.Mark(row,wholeRow)
        for v,b in pairs(choices) do T.Mark(b,kind==v,v=="default" or (T.ZoneActionSupported(v) and n<=T.ZoneActionLimit(v))) end
        local fixedPageVisible=kind=="fixed"
        pageMenu:SetShown(fixedPageVisible);pageMenu.label:SetText("Page · "..math.ceil(slot/12))
        if slotMenu.fixedPageVisible~=fixedPageVisible then
            slotMenu:ClearAllPoints()
            slotMenu:SetPoint("TOPLEFT",panel,"TOPLEFT",fixedPageVisible and 233 or 18,-181)
            slotMenu.fixedPageVisible=fixedPageVisible
        end
        slotMenu:SetShown(kind~="default");slotMenu.label:SetText((wholeRow and "First button · " or "Button · ")..((slot-1)%12+1))
        local effect=({default="Uses the zone’s assigned keypad action or WoW bar slot.",main="Follows WoW’s main action page when you change stance, form, stealth or page.",fixed="Always uses this numbered action slot, whichever main page is showing.",pet="Follows the abilities and commands on your current pet’s bar."})[kind]
        if wholeRow and kind~="default" then effect=effect.." The row uses consecutive slots." end
        hint:SetText(effect)
        local fits=kind=="default" or (T.ZoneActionSupported(kind) and slot+n-1<=T.ZoneActionLimit(kind))
        if kind=="fixed" and not fits then hint:SetText("Choose an earlier starting button or page so the whole row fits.") end
        local editable=not InCombatLockdown()
        T.Mark(apply,false,editable and fits and not matching)
        bind:SetShown(not zone.bar and kind~="default")
        T.Mark(bind,false,not not (editable and fits and matching and assigned>0))
        status:SetText(message or (zone.bar and "Changes the buttons in this zone." or "Apply to panel updates these buttons. To use the same actions on your keypad, apply first, then bind."))
    end
    selectPosition=function(pos,all)
        local zone,p=current()
        if not zone then return end
        position,wholeRow,message=pos,all,nil
        local cols=T.ZoneGrid(zone,p)
        local first,n=range(cols)
        local saved=zone.actions and zone.actions[first]
        kind=saved and saved.kind or "default"
        local _,_,keys=T.ZoneGrid(zone,p)
        local effective=T.ZoneCellSource(zone,first,keys[first],id,p)
        slot=(saved or effective or {}).slot or (first-1)%cols+1
        if n>1 and kind~="default" and slot+n-1>T.ZoneActionLimit(kind) then kind="default" end
        update()
    end
    function window:RefreshContext()
        if self:IsShown() then update() end
    end
    function window:Start(selected,zone,pos,profileID)
        index,zoneID,id=selected,zone.id,profileID
        selectPosition(pos or 1,false)
        self:Show()
    end
    window:EnableKeyboard(true);window:SetPropagateKeyboardInput(false)
    window:SetScript("OnKeyDown",function(self,key) if key=="ESCAPE" then self:Hide() end end)
    return window
end

