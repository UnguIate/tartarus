local _,T=...

local colours={{.37,.78,.89},{.95,.69,.34},{.62,.83,.46},{.80,.60,.94},{.95,.55,.64},{.40,.83,.70}}
local function groupName(roster,id)
    return roster.groups[id] and roster.groups[id].name or "Mouse"
end

local function count(set)
    local n=0
    for _ in pairs(set) do n=n+1 end
    return n
end

local function selectedGroup(roster,selected,n)
    for id,g in pairs(roster.groups) do
        if id>0 and #g.commands==n then
            local matches=true
            for _,cmd in ipairs(g.commands) do
                if not selected[cmd] then matches=false; break end
            end
            if matches then return id end
        end
    end
end

local function canAdd(roster,selected,target)
    for _,slot in ipairs(roster.slots) do
        if selected[slot.command] and slot.group~=target then return true end
    end
    return false
end

local function showStatus(f,message)
    f.status:SetText(message or "")
end

local function groupMenu(f,button,title,entry,includeMouse,onlyDestinations)
    local roster,session=f.roster,f.session
    if not roster then return end
    T.ContextMenu(button,function(_,menu)
        menu:CreateTitle(title)
        for id=includeMouse and 0 or 1,12 do
            local commands={}
            for _,slot in ipairs(roster.slots) do
                if slot.group==id then commands[#commands+1]=slot.command end
            end
            if #commands>0 and (not onlyDestinations or canAdd(roster,f.selected,id)) then
                local target=id
                local label=groupName(roster,id).."  ·  "..#commands
                menu:CreateButton(label,function()
                    if f:IsVisible() and f.session==session then entry(roster,target,commands) end
                end)
            end
        end
    end)
end

local function apply(f,roster,selected,target,name)
    local ok,result=T.AssignMouseGroup(roster,selected,target,name)
    if ok then f.name:SetText(""); f.name:ClearFocus() end
    f:Refresh()
    if not f.roster then return end
    showStatus(f,ok and (target==0 and "Returned to Mouse." or "Assigned to "..groupName(f.roster,result)..".") or result)
end

local function makeSlot(f,i)
    local b=T.Control(f.panel,"",0,0,100,50,function()
        local slot=f.roster and f.roster.slots[i]
        if not slot then return end
        f.selected[slot.command]=not f.selected[slot.command] or nil
        showStatus(f); f:Paint()
    end)
    b.icon=b:CreateTexture(nil,"ARTWORK")
    b.icon:SetPoint("LEFT",7,0); b.icon:SetTexCoord(.07,.93,.07,.93)
    b.groupEdge=b:CreateTexture(nil,"ARTWORK")
    b.groupEdge:SetPoint("TOPLEFT"); b.groupEdge:SetPoint("BOTTOMLEFT"); b.groupEdge:SetWidth(3)
    b.label:ClearAllPoints()
    b.label:SetPoint("LEFT",b,"LEFT",37,7); b.label:SetJustifyH("LEFT")
    b.label:SetWordWrap(false); b.label:SetMaxLines(1)
    b.membership=T.StyleUIText(b:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall"))
    b.membership:SetPoint("LEFT",b,"LEFT",37,-8); b.membership:SetJustifyH("LEFT")
    b.membership:SetWordWrap(false); b.membership:SetMaxLines(1)
    b.check=b:CreateTexture(nil,"OVERLAY")
    b.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    b.check:SetSize(19,19); b.check:SetPoint("TOPRIGHT",1,2)
    b:SetScript("OnEnter",function(self)
        local slot=f.roster and f.roster.slots[i]
        if not slot then return end
        local _,_,_,layer,n=T.MouseSlot(i,T.char.mouseColumns)
        GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
        GameTooltip:AddLine("Mouse · "..T.layerNames[layer].." "..n)
        local action=T.Slot(slot.command)
        GameTooltip:AddLine(T.MouseActionDescription(action),1,1,1,true)
        GameTooltip:AddLine("Binding · "..T.MouseKeyName(self.chord),.8,.87,.9,true)
        GameTooltip:AddLine("Group · "..groupName(f.roster,slot.group),.8,.87,.9,true)
        if slot.hidden then GameTooltip:AddLine("Hidden on the action panel",.8,.87,.9) end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave",function() GameTooltip:Hide() end)
    return b
end

local function makeHudPicker(editor,f)
    -- A click shield consumes the whole screen, including clicks between mouse
    -- slots. Each selectable overlay follows the exact anchor used by Move buttons.
    local pick=CreateFrame("Frame",nil,UIParent)
    pick:SetFrameStrata("FULLSCREEN_DIALOG")
    pick:SetAllPoints(UIParent); pick:EnableMouse(true); pick:EnableKeyboard(true)
    pick:EnableMouseWheel(true)
    pick:SetScript("OnMouseWheel",function() end)
    T.Fill(pick,"BACKGROUND",.025,.045,.06,.16)
    local bar=CreateFrame("Frame",nil,pick)
    bar:SetSize(493,46); bar:SetPoint("TOP",UIParent,"TOP",0,-28)
    bar:SetFrameLevel(pick:GetFrameLevel()+5)
    bar:SetMovable(true); bar:SetClampedToScreen(true); bar:EnableMouse(true)
    bar:RegisterForDrag("LeftButton")
    bar:SetScript("OnDragStart",function(self) self:StartMoving() end)
    bar:SetScript("OnDragStop",function(self) self:StopMovingOrSizing() end)
    T.Fill(bar,"BACKGROUND",.06,.10,.12,.98)
    pick.counter=T.Text(bar,"GameFontHighlight","",14,15)
    T.Control(bar,"Use selection",251,8,130,29,function()
        if InCombatLockdown() or not pick.draft then return end
        f.selected=pick.draft; pick:Hide(); f:Refresh()
    end)
    T.Control(bar,"Cancel",389,8,96,29,function() pick:Hide() end)
    pick.cells={}
    function pick:Paint()
        self.counter:SetText("Pick mouse buttons · "..count(self.draft).." selected")
        for _,b in ipairs(self.cells) do
            if b.command then
                local selected=self.draft[b.command]
                b.check:SetShown(selected)
                b.fill:SetColorTexture(.21,.83,.66,selected and .30 or .04)
                for _,line in ipairs(b.lines) do
                    if selected then line:SetColorTexture(.49,1,.76) else line:SetColorTexture(.69,.82,.84,.88) end
                end
            end
        end
    end
    for i=1,12 do
        local b=CreateFrame("Button",nil,pick)
        b:RegisterForClicks("AnyUp")
        b.fill=T.Fill(b,"BACKGROUND",.21,.83,.66,.04)
        b.lines={}
        for j,points in ipairs({{"TOPLEFT","TOPRIGHT"},{"BOTTOMLEFT","BOTTOMRIGHT"},{"TOPLEFT","BOTTOMLEFT"},{"TOPRIGHT","BOTTOMRIGHT"}}) do
            local line=b:CreateTexture(nil,"OVERLAY")
            line:SetPoint(points[1]); line:SetPoint(points[2])
            if j<=2 then line:SetHeight(2) else line:SetWidth(2) end
            b.lines[j]=line
        end
        b.check=b:CreateTexture(nil,"OVERLAY")
        b.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
        b.check:SetPoint("CENTER"); b.check:SetSize(25,25)
        b:SetScript("OnClick",function(self,button)
            if button~="LeftButton" or not pick.draft or not self.command or InCombatLockdown() then return end
            pick.draft[self.command]=not pick.draft[self.command] or nil
            pick:Paint()
        end)
        pick.cells[i]=b
    end
    function pick:Position(roster)
        for i,slot in ipairs(roster.slots) do
            local v,b=slot.view,self.cells[i]
            local visible=not slot.hidden and not v.emptyFaded and v.anchor and v.anchor:IsVisible()
            b.command=visible and slot.command or nil
            b:ClearAllPoints()
            if visible then b:SetAllPoints(v.anchor) end
            b:SetShown(visible)
        end
        self:Paint()
    end
    function pick:Start()
        if not f.roster or InCombatLockdown() then return end
        self.draft={}
        for cmd in pairs(f.selected) do self.draft[cmd]=true end
        self.originalAlpha=editor:GetAlpha()
        self:SetPropagateKeyboardInput(false)
        self:Position(f.roster)
        editor:SetAlpha(0); self:Show()
    end
    pick:SetScript("OnKeyDown",function(self,key)
        if InCombatLockdown() then self:Hide(); return end
        if key=="ESCAPE" then self:Hide() end
    end)
    pick:RegisterEvent("PLAYER_REGEN_DISABLED")
    pick:SetScript("OnEvent",function(self) if self:IsShown() then self:Hide() end end)
    pick:SetScript("OnHide",function(self)
        if self.originalAlpha then editor:SetAlpha(self.originalAlpha) end
        self.originalAlpha,self.draft=nil,nil
    end)
    pick:Hide()
    return pick
end

function T.MakeMouseGroupEditor(e,modal,menuButton)
    local f,panel=modal(e,974,424)
    T.Text(panel,"GameFontNormalLarge","Mouse groups",20,16)
    f.scope=T.Text(panel,"GameFontHighlightSmall","",20,46)
    f.done=T.Control(panel,"Done",852,12,102,28,function() f:Finish() end)
    f.pick=T.Control(panel,"Pick on panels",20,74,157,29,function()
        f.name:ClearFocus()
        f.hudPicker=f.hudPicker or makeHudPicker(e,f)
        f.hudPicker:Start()
    end)
    f.selectGroup=menuButton(panel,"Select group…",309,74,160,function(button)
        groupMenu(f,button,"Select all buttons in a group",function(_,_,commands)
            f.selected={}
            for _,cmd in ipairs(commands) do f.selected[cmd]=true end
            showStatus(f); f:Paint()
        end,true)
    end)
    f.clear=T.Control(panel,"Clear",476,74,88,29,function() f.selected={}; showStatus(f); f:Paint() end)
    f.slots={}
    for i=1,12 do f.slots[i]=makeSlot(f,i) end
    f.selection=T.Text(panel,"GameFontHighlight","",20,374)

    local side=CreateFrame("Frame",nil,panel)
    side:SetPoint("TOPLEFT",panel,"TOPLEFT",582,-73); side:SetSize(372,334)
    T.Fill(side,"BACKGROUND",.065,.10,.12)
    T.Text(side,"GameFontNormal","Group name (optional)",14,16)
    f.name=T.StyleUIText(CreateFrame("EditBox",nil,side,"InputBoxTemplate"))
    f.name:SetSize(332,27); f.name:SetPoint("TOPLEFT",side,"TOPLEFT",21,-40)
    f.name:SetAutoFocus(false); f.name:SetMaxLetters(32)
    f.name:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
    f.name:SetScript("OnEnterPressed",function(self) self:ClearFocus() end)
    f.create=T.Control(side,"Create group",14,79,168,30,function()
        apply(f,f.roster,f.selected,"new",f.name:GetText())
    end)
    f.rename=T.Control(side,"Rename group",190,79,168,30,function()
        local id=selectedGroup(f.roster,f.selected,count(f.selected))
        if not id then return end
        local name=f.name:GetText()
        if not name:find("%S") then
            showStatus(f,"Enter the new group name.")
            f.name:SetFocus()
            return
        end
        local ok,reason=T.RenameMouseGroup(f.roster,id,name)
        if ok then f.name:SetText(""); f.name:ClearFocus() end
        f:Refresh(); showStatus(f,ok and "Group renamed." or reason)
    end)
    f.add=menuButton(side,"Add to group…",14,127,168,function(button)
        groupMenu(f,button,"Move selected buttons to",function(roster,id) apply(f,roster,f.selected,id) end,false,true)
    end)
    f.remove=T.Control(side,"Return to Mouse",190,127,168,29,function() apply(f,f.roster,f.selected,0) end)
    local guide=T.Text(side,"GameFontHighlightSmall","To merge groups, select a whole group and add it to another.",14,171)
    guide:SetWidth(344); guide:SetWordWrap(true)
    f.dissolve=menuButton(side,"Dissolve a group…",14,221,344,function(button)
        groupMenu(f,button,"Return all of this group’s buttons to Mouse",function(roster,_,commands)
            local members={}
            for _,cmd in ipairs(commands) do members[cmd]=true end
            apply(f,roster,members,0)
        end)
    end)
    local note=T.Text(side,"GameFontHighlightSmall","Grouping and dissolving keep button positions, sizes and bindings.",14,267)
    note:SetWidth(344); note:SetWordWrap(true)
    f.status=T.Text(panel,"GameFontNormalSmall","",20,397)
    f.status:SetWidth(545); f.status:SetWordWrap(true)

    function f:Paint()
        local roster=self.roster
        if not roster then return end
        local n=count(self.selected)
        local assigned,hasGroups,canAssign=false,false,false
        for id in pairs(roster.groups) do
            if id>0 then
                hasGroups=true
                canAssign=canAssign or canAdd(roster,self.selected,id)
            end
        end
        for i,b in ipairs(self.slots) do
            local slot=roster.slots[i]
            local selected=self.selected[slot.command]==true
            local grouped=slot.group>0
            if grouped and selected then assigned=true end
            local col=grouped and colours[(slot.group-1)%#colours+1] or {.38,.46,.49}
            b.groupEdge:SetColorTexture(unpack(col))
            b.membership:SetText(groupName(roster,slot.group))
            b.membership:SetTextColor(unpack(col))
            T.Mark(b,selected); b.check:SetShown(selected)
        end
        local whole=selectedGroup(roster,self.selected,n)
        local summary=n==0 and "Click the buttons you want to group." or (n==1 and "1 button selected" or n.." buttons selected")
        self.selection:SetText(whole and summary.." · "..groupName(roster,whole) or summary)
        self.scope:SetText((T.profileLabels[T.char.active] or "").."   ·   "..T.char.mouseColumns.." × "..(12/T.char.mouseColumns).." mouse layout")
        T.Mark(self.clear,false,n>0)
        T.Mark(self.create,false,n>0)
        T.Mark(self.rename,false,whole~=nil)
        T.Mark(self.add,false,canAssign)
        T.Mark(self.remove,false,assigned)
        T.Mark(self.dissolve,false,hasGroups)
    end

    function f:Refresh()
        local roster=T.MouseGroupRoster()
        if not roster or (self.roster and roster.scope~=self.roster.scope) then self:Hide(); return end
        self.roster=roster
        local cols=T.char.mouseColumns
        local rows=12/cols
        local w=math.floor((544-(cols-1)*5)/cols)
        local h=math.min(81,math.floor((246-(rows-1)*5)/rows))
        local positions=T.MouseDiagramPositions(T.char.active,cols)
        for i,b in ipairs(self.slots) do
            local slot=roster.slots[i]
            local _,_,_,layer,number=T.MouseSlot(i,cols)
            b:SetSize(w,h)
            b:ClearAllPoints(); b:SetPoint("TOPLEFT",panel,"TOPLEFT",20+positions[i].col*(w+5),-115-positions[i].row*(h+5))
            local slotID=T.Slot(slot.command)
            b.icon:SetSize(math.min(25,h-6),math.min(25,h-6))
            T.SetDeckIcon(b.icon,slotID and C_ActionBar.GetActionTexture(slotID))
            b.chord=T.MouseBindings(i)[1]
            local label=b.chord and T.MouseKeyName(b.chord,true) or T.layerNames[layer].." "..number
            if w<100 and not b.chord then label=layer:sub(1,1)..number end
            b.label:SetText(label); b.label:SetWidth(w-49)
            b.membership:SetWidth(w-42)
        end
        self:Paint()
        if self.hudPicker and self.hudPicker:IsShown() then self.hudPicker:Position(roster) end
    end
    function f:Start(command,resume,fromEditor)
        self.selected=command and {[command]=true} or {}
        self.roster=nil; self.name:SetText(""); showStatus(self)
        self.resume,self.fromEditor=resume,fromEditor
        self.session=(self.session or 0)+1
        self:Show(); self:Refresh()
    end
    function f:Finish()
        local resume,fromEditor=self.resume,self.fromEditor
        self:Hide()
        if resume and T.CanArrangeMouseGroups() then T.ToggleArrangement(fromEditor,resume=="buttons") end
    end
    f:SetScript("OnHide",function(self)
        if self.hudPicker then self.hudPicker:Hide() end
        self.name:ClearFocus(); self.roster,self.selected,self.resume=nil,nil,nil
        self.session=(self.session or 0)+1
        GameTooltip:Hide()
    end)
    return f
end
