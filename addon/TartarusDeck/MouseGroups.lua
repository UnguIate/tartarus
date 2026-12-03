local _, T = ...

-- A detached row gets a real panel. Its stock buttons keep the same commands
-- and bindings, while its position and scale have their own screen anchor.
local function groupKey(scope, id)
    return "MouseGroup"..scope:gsub("/", "_").."_"..id
end

local function current(scope)
    return scope == T.char.active.."/mouse"..(T.char.mouseColumns or 4)
end

local function groupStore(scope)
    return T.char.mouseGroups and T.char.mouseGroups[scope]
end

function T.MouseBorderKeys(panel, selectedOnly)
    local list=panel and panel.utilityCells
    if not list then return end
    local scope=list.mouseScope or list.scope
    if not scope or (panel.clusterKey~="NativeMouse" and not list.mouseGroup) then return end
    local root="NativeMouse_"..scope:gsub("/","_")
    local selected=list.mouseGroup and panel.clusterKey or root
    if selectedOnly then return selected end
    local keys={root}
    local groups=groupStore(scope)
    if groups then
        for id=1,12 do
            if groups[id] then keys[#keys+1]="Native"..groupKey(scope,id) end
        end
    end
    return selected, keys
end

local function components(panel, forBorder)
    local sets, pending = {}, {}
    for _, view in ipairs(panel.buttonViews or {}) do
        local hideEmpty=(forBorder and view.emptyFaded) or (not forBorder and T.char.hideUnused and view.empty)
        if not view.hidden and not hideEmpty then
            pending[#pending+1]={view=view,left=view.col,top=view.row,size=view.scale}
        end
    end
    while #pending>0 do
        local members = {table.remove(pending,1)}
        local i = 1
        while i<=#members do
            for j=#pending,1,-1 do
                if T.TouchingTiles(members[i],pending[j]) then members[#members+1]=table.remove(pending,j) end
            end
            i=i+1
        end
        sets[#sets+1]=members
    end
    return sets
end

-- Explicit membership can include gaps. An ungrouped mouse layout may instead
-- contain several islands which should each get their own arrangement handle.
function T.MouseArrangeSets(panel)
    local list=panel and panel.utilityCells
    if not list or (panel.clusterKey~="NativeMouse" and not list.mouseGroup) then return end
    if list.mouseGroup then
        local visible={}
        for _,v in ipairs(panel.buttonViews or {}) do
            if not v.hidden and not (T.char.hideUnused and v.empty) then visible[#visible+1]=v end
        end
        return #visible>0 and {visible} or {}
    end
    local sets={}
    for _,set in ipairs(components(panel,false)) do
        local views={}
        for _,tile in ipairs(set) do views[#views+1]=tile.view end
        sets[#sets+1]=views
    end
    return sets
end

-- Local UI units, measured from the panel's top left. During a full redraw
-- the new native entries are available before their corresponding button views.
function T.MouseGroupBounds(panel, views)
    local list=panel and panel.utilityCells
    if not list or (not views and not list.mouseGroup) then return end
    local left,top,right,bottom
    local sizes=T.char.buttonEdits and T.char.buttonEdits[T.char.active.."/NativeMouse/slots"]
    for _,cell in ipairs(views or panel.buttonViews or list) do
        local hidden=cell.hidden or (not cell.entry and sizes and sizes[cell.command] and sizes[cell.command].hidden)
        local empty=cell.empty
        if not cell.entry and T.char.hideUnused then
            local slot=T.Slot(cell.command)
            empty=slot and not C_ActionBar.HasAction(slot)
        end
        if not hidden and not (T.char.hideUnused and empty) then
            local x,y=cell.col*T.buttonSize,cell.row*T.buttonSize
            local size=(cell.scale or 1)*T.buttonSize
            left,top=math.min(left or x,x),math.min(top or y,y)
            right,bottom=math.max(right or x,x+size),math.max(bottom or y,y+size)
        end
    end
    if left then return left,top,right-left,bottom-top end
end

local function positionOnGroup(anchor,panel,set)
    local tile=set[1]
    local l,t,r,b=tile.left,tile.top,tile.left+tile.size,tile.top+tile.size
    for j=2,#set do
        tile=set[j]
        l,t=math.min(l,tile.left),math.min(t,tile.top)
        r,b=math.max(r,tile.left+tile.size),math.max(b,tile.top+tile.size)
    end
    anchor:SetSize((r-l)*T.buttonSize,(b-t)*T.buttonSize)
    anchor:SetPoint("TOPLEFT",panel,"TOPLEFT",l*T.buttonSize,-t*T.buttonSize)
end

-- Keep a single panel handle for an unsplit layout, on the largest visible set.
-- The cosmetic anchor inherits zoom from the real panel without reparenting buttons.
function T.AnchorUtilityHandle(panel,handle)
    local left,top,width,height=T.MouseGroupBounds(panel)
    local largest
    if not left then
        for _,set in ipairs(components(panel,false)) do
            if not largest or #set>#largest then largest=set end
        end
        if not largest then return false end
    end
    local anchor=panel.utilityHandleAnchor
    if not anchor then
        anchor=CreateFrame("Frame",nil,panel)
        anchor:EnableMouse(false)
        panel.utilityHandleAnchor=anchor
    end
    if left then
        anchor:SetSize(width,height)
        anchor:SetPoint("TOPLEFT",panel,"TOPLEFT",left,-top)
    else positionOnGroup(anchor,panel,largest) end
    handle:ClearAllPoints()
    handle:SetAllPoints(anchor)
    return true
end

-- Utility slots can be anywhere on screen, including well outside their original
-- grid. Draw each connected outline on a decorative child. Protected buttons
-- continue to use their own anchors for keybindings, targeting and action paging.
function T.DrawUtilityBorders(panel, finish, width, gap, style, visible)
    local sets=visible and components(panel,true) or {}
    if not panel.utilityBorderHosts and panel.border then panel.border:Hide() end
    local hosts=panel.utilityBorderHosts or {}
    panel.utilityBorderHosts=hosts
    local reserve=0
    for i,set in ipairs(sets) do
        local host=hosts[i]
        if not host then
            host=CreateFrame("Frame",nil,panel.stock or panel)
            host:EnableMouse(false)
            hosts[i]=host
        end
        host.nativeButtonLevel=panel.nativeButtonLevel
        positionOnGroup(host,panel,set)
        T.DrawClusterBorder(host,finish,width,gap,style)
        host.border:Show()
        host:Show()
        reserve=math.max(reserve,host.border.outerPixels or 0)
    end
    for i=#sets+1,#hosts do
        hosts[i].border:Hide()
        hosts[i]:Hide()
    end
    panel.border=hosts[1] and hosts[1].border
    panel.borderReserve=reserve
    return true
end

-- A scattered mouse layout can be screen-clamped across an automatic zone's
-- nominal home. Pinning its anchor changes collision priority in custom layouts.
local function keepMouseHome(panel,undo)
    local saved=T.char.clusterLayout.NativeMouse
    if saved and saved.x==panel.layoutX and saved.y==panel.layoutY and saved.scale==panel.zoom then return end
    T.HoldPanelNeighbours(panel,undo)
    T.SaveClusterPlacement(panel,panel.layoutX,panel.layoutY,panel.zoom)
    T.FinishPanelNeighbours()
end

local function detach(panel, sets)
    if InCombatLockdown() or not panel or not panel:IsVisible() or not panel.buttonViews then return end
    local list=panel.utilityCells
    if panel.clusterKey~="NativeMouse" or not list or not current(list.scope) then return end
    local all=T.char.mouseGroups or {}
    local groups=all[list.scope] or {}
    for _,members in ipairs(sets) do
        local id=1
        while groups[id] do id=id+1 end
        local x,y=members[1].left,members[1].top
        for _,m in ipairs(members) do
            x,y=math.min(x,m.left),math.min(y,m.top)
        end
        local slots={}
        for _,m in ipairs(members) do
            slots[m.view.entry.command]={col=m.left-x,row=m.top-y,factor=m.view.entry.diameter}
        end
        groups[id]=slots
        local key="Native"..groupKey(list.scope,id)
        T.CopyPanelBorderPolicy(T.PanelBorderKey(panel),key)
        local pitch=T.buttonSize*panel.zoom
        T.char.clusterLayout[key]={
            x=panel.layoutX+x*pitch,y=panel.layoutY-y*pitch,scale=panel.zoom}
    end
    all[list.scope]=groups
    T.char.mouseGroups=all
    -- Preserve the pre-split home when the preset was using an automatic position.
    keepMouseHome(panel)
    T.Refresh()
    return true
end

local function rejoin(scope, id)
    if InCombatLockdown() or not current(scope) then return end
    local groups=groupStore(scope)
    if not groups then return end
    local positions=T.char.utilityPositions
    for k in pairs(groups) do
        if not id or k==id then
            groups[k]=nil
            local key="Native"..groupKey(scope,k)
            T.char.clusterLayout[key]=nil
            T.ClearPanelBorderPolicy(key)
            if positions then positions[scope.."/group"..k]=nil end
        end
    end
    if not next(groups) then T.char.mouseGroups[scope]=nil end
    if not next(T.char.mouseGroups) then T.char.mouseGroups=nil end
    if positions and not next(positions) then T.char.utilityPositions=nil end
    T.Refresh()
end

local function sameLine(panel, origin, axis)
    local members={}
    for _,v in ipairs(panel.buttonViews) do
        if not v.hidden and not (T.char.hideUnused and v.empty) and math.abs(v[axis]-origin[axis])<0.08 then
            members[#members+1]={view=v,left=v.col,top=v.row}
        end
    end
    return members
end

function T.MouseGroupMenu(menu, panel, view, arrangeAfterSplit)
    if not panel then return end
    local list=panel.utilityCells
    if not list then return end
    if list.mouseGroup then
        menu:CreateDivider()
        local groups=groupStore(list.mouseScope)
        local original=groups and groups[list.mouseGroup]
        menu:CreateButton("Return this group to Mouse",function()
            local live=groupStore(list.mouseScope)
            if live and live[list.mouseGroup]==original then rejoin(list.mouseScope,list.mouseGroup) end
        end)
    elseif panel.clusterKey=="NativeMouse" and current(list.scope) then
        local split=panel.buttonViews and #components(panel)>1
        if not view and not split then return end
        menu:CreateDivider()
        if view then
            local create=menu:CreateButton("Make independent mouse group")
            create:CreateButton("This button",function()
                if panel.buttonViews and panel.buttonViews[view.index]==view then
                    detach(panel,{{{view=view,left=view.col,top=view.row}}})
                end
            end)
            for _,item in ipairs({{"This row","row"},{"This column","col"}}) do
                local label,axis=item[1],item[2]
                if #sameLine(panel,view,axis)>1 then
                    create:CreateButton(label,function()
                        if panel.buttonViews and panel.buttonViews[view.index]==view then
                            detach(panel,{sameLine(panel,view,axis)})
                        end
                    end)
                end
            end
        end
        if split then
            menu:CreateButton("Split Mouse into touching groups",function()
                if not panel:IsVisible() or not panel.buttonViews or not current(list.scope) then return end
                local setsNow=components(panel)
                if #setsNow>1 and detach(panel,setsNow) and arrangeAfterSplit then T.ArrangeMouseLayout(false) end
            end)
        end
    end
end

function T.MouseGroupArrangeMenu(menu, arrangeAfterSplit)
    local panel=_G.TartarusDeckNativeMouse
    if panel and panel:IsVisible() then T.MouseGroupMenu(menu,panel,nil,arrangeAfterSplit) end
    local scope=T.char.active.."/mouse"..(T.char.mouseColumns or 4)
    local original=groupStore(scope)
    if original then
        menu:CreateButton("Return all groups to Mouse",function()
            if groupStore(scope)==original then rejoin(scope) end
        end)
    end
end

function T.CanArrangeMouseGroups()
    if not T.char or not T.char.bars or T.char.active=="off" or T.editingBlizzard or InCombatLockdown() then return false end
    local panel=_G.TartarusDeckNativeMouse
    if panel and panel:IsVisible() then return true end
    local scope=T.char.active.."/mouse"..(T.char.mouseColumns or 4)
    for id in pairs(groupStore(scope) or {}) do
        local group=_G["TartarusDeckNative"..groupKey(scope,id)]
        if group and group:IsVisible() then return true end
    end
    return false
end

function T.OpenMouseGroups(owner)
    if not T.CanArrangeMouseGroups() then return end
    T.ContextMenu(owner,function(_,menu)
        menu:CreateTitle("Mouse groups")
        menu:CreateButton("Manage groups…",function() T.OpenMouseGroupEditor() end)
        menu:CreateButton("Arrange individual buttons…",function() T.ArrangeMouseLayout(true) end)
        if groupStore(T.char.active.."/mouse"..(T.char.mouseColumns or 4)) then
            menu:CreateButton("Move or resize groups…",function() T.ArrangeMouseLayout(false) end)
        end
        T.MouseGroupArrangeMenu(menu,true)
    end)
end

local function mousePanel(scope,id)
    return _G[id==0 and "TartarusDeckNativeMouse" or "TartarusDeckNative"..groupKey(scope,id)]
end

-- Slot numbers in this roster always refer to the original twelve action commands.
-- Read screen geometry from the live view; the panel may have moved since a menu opened.
function T.MouseGroupRoster()
    if not T.CanArrangeMouseGroups() then return end
    local scope=T.char.active.."/mouse"..(T.char.mouseColumns or 4)
    local groups=groupStore(scope) or {}
    local roster={scope=scope,layout=T.char.layout,named=T.char.currentLayout,anchors=T.char.clusterLayout,groups={},slots={}}
    local byCommand={}
    for id=0,12 do
        local panel=mousePanel(scope,id)
        local list=panel and panel.utilityCells
        if panel and panel:IsVisible() and list and (list.mouseScope or list.scope)==scope then
            local record=id~=0 and groups[id]
            if record then
                roster.groups[id]={id=id,name=record.name or "Mouse group "..id,commands={},identity=record}
            end
            for _,v in ipairs(panel.buttonViews or {}) do
                local cmd=v.entry.command
                byCommand[cmd]={command=cmd,label=v.entry.label,group=id,hidden=v.hidden,view=v}
                if record then table.insert(roster.groups[id].commands,cmd) end
            end
        end
    end
    for i=1,12 do
        local _,_,cmd=T.MouseSlot(i,T.char.mouseColumns)
        local slot=byCommand[cmd]
        if not slot then return end
        slot.index=i
        roster.slots[i]=slot
    end
    return roster
end

local function liveRoster(previous)
    local live=T.MouseGroupRoster()
    if not previous or not live or live.scope~=previous.scope or live.layout~=previous.layout
        or live.named~=previous.named or live.anchors~=previous.anchors then return end
    for id=1,12 do
        local old,now=previous.groups[id],live.groups[id]
        if (old and old.identity)~=(now and now.identity) then return end
    end
    for i,slot in ipairs(live.slots) do
        if slot.group~=previous.slots[i].group then return end
    end
    return live
end

local function cleanName(name)
    if type(name)~="string" then return end
    name=name:gsub("[%c|]",""):match("^%s*(.-)%s*$")
    -- Count UTF-8 leading bytes so multilingual names are never split mid-glyph.
    local _,length=name:gsub("[^\128-\191]","")
    if length>32 then return nil,"Choose a group name of 32 characters or fewer." end
    return name~="" and name or nil
end

local stale="The mouse layout changed. Reopen the group editor and select the buttons again."

function T.RenameMouseGroup(previous,id,name)
    local live=liveRoster(previous)
    if not live or not live.groups[id] then return false,stale end
    local text,err=cleanName(name)
    if err then return false,err end
    live.groups[id].identity.name=text
    T.Refresh()
    return true,id
end

local function world(slot)
    local v=slot.view
    local panel=v.panel
    local pitch=panel.zoom*T.buttonSize
    return panel.layoutX+v.col*pitch,panel.layoutY-v.row*pitch,v.scale*panel.zoom/v.userScale
end

local function copy(t)
    local cloned={}
    for k,v in pairs(t or {}) do cloned[k]=v end
    return cloned
end

-- The position solver may have parked an unplaced slot in somebody else's
-- vacant grid cell. Keep survivors there when members leave the original set.
local function keepSurvivors(allPos,panel,selected)
    local scope=panel.utilityCells.scope
    local positions=copy(allPos[scope])
    for _,v in ipairs(panel.buttonViews) do
        if not selected[v.entry.command] then
            if v.col~=v.entry.homeCol or v.row~=v.entry.homeRow then
                positions[v.entry.command]={col=v.col,row=v.row}
            else positions[v.entry.command]=nil end
        end
    end
    allPos[scope]=next(positions) and positions or nil
end

-- Selection is a set of native action commands. Destination 0 means ungroup
-- in place; the original "Return to Mouse" action still restores the old grid.
local function assignMouseGroup(previous,selected,target,name,gesture,preserveDonors)
    local live=liveRoster(previous)
    if not live or type(selected)~="table" then return false,stale end
    local groups=groupStore(live.scope) or {}
    local creating=target=="new"
    local join=gesture and gesture.join
    if not creating and target~=0 and not live.groups[target] then return false,stale end
    local selection,unchanged,known={},{},{}
    for _,slot in ipairs(live.slots) do
        known[slot.command]=true
        if selected[slot.command] and slot.group~=target then selection[#selection+1]=slot
        elseif slot.group==target then unchanged[#unchanged+1]=slot end
    end
    for cmd,on in pairs(selected) do if on and not known[cmd] then return false,stale end end
    if #selection==0 then return false,"Select buttons to move into a different group." end

    local text,err=cleanName(name)
    if err then return false,err end
    local x,y,zoom
    if creating then
        target=1
        while groups[target] do target=target+1 end
        if target>12 then target=selection[1].group end -- All twelve groups are single buttons.
        zoom=join and join.panel.zoom or selection[1].view.panel.zoom
    else
        local panel=mousePanel(live.scope,target)
        local saved=T.char.clusterLayout.NativeMouse
        if target==0 and not (panel and panel:IsVisible()) then
            if not saved then return false,stale end
            x,y,zoom=saved.x,saved.y,saved.scale
        else x,y,zoom=panel.layoutX,panel.layoutY,panel.zoom end
    end

    local members={}
    for _,slot in ipairs(unchanged) do table.insert(members,slot) end
    for _,slot in ipairs(selection) do table.insert(members,slot) end
    local points={}
    local boundOrigin=target~=0 and (not join or creating)
    if boundOrigin then x,y=nil,nil end
    for _,slot in ipairs(members) do
        local wx,wy,factor=world(slot)
        if join and slot.command==join.command then wx,wy=join.x,join.y end
        for _,p in pairs(points) do
            if math.abs(wx-p.x)<1e-6 and math.abs(wy-p.y)<1e-6 then
                return false,"Two buttons occupy the same spot. Move one slightly and try again."
            end
        end
        points[slot.command]={x=wx,y=wy,factor=factor/zoom}
        if boundOrigin then x=math.min(x or wx,wx);y=math.max(y or wy,wy) end
    end

    -- Validate above, then write the complete membership change in one refresh.
    -- Original per-slot size edits stay shared across shapes. The conversion
    -- factor belongs to this arrangement only, so mixed zooms keep their sizes.
    local roots=T.char.mouseRootFactors or {}
    local factors=copy(roots[live.scope])
    local allPos=T.char.utilityPositions or {}
    local remaining=copy(groups)
    local donors={}
    for _,slot in ipairs(selection) do
        if slot.group~=0 then
            local id=slot.group
            if not donors[id] then
                donors[id]=copy(groups[id])
                remaining[id]=donors[id]
            end
            donors[id][slot.command]=nil
            local positions=allPos[live.scope.."/group"..id]
            if positions then
                positions[slot.command]=nil
                if not next(positions) then allPos[live.scope.."/group"..id]=nil end
            end
        end
    end
    if creating then
        T.CopyPanelBorderPolicy(T.PanelBorderKey(join and join.panel or selection[1].view.panel),"Native"..groupKey(live.scope,target))
    end
    for id,donor in pairs(donors) do
        local hasMember=false
        for cmd in pairs(donor) do if cmd~="name" then hasMember=true;break end end
        if not hasMember then
            remaining[id]=nil
            local key="Native"..groupKey(live.scope,id)
            T.char.clusterLayout[key]=nil
            if not creating or id~=target then T.ClearPanelBorderPolicy(key) end
            allPos[live.scope.."/group"..id]=nil
        end
    end
    local destination={}
    local receiving=join and not creating
    if target==0 then destination=copy(allPos[live.scope])
    elseif creating then destination.name=text
    elseif receiving then destination=copy(groups[target])
    else destination.name=groups[target].name end
    for cmd,p in pairs(points) do
        -- Existing members keep their original home and individual overrides.
        if not receiving or cmd==join.command then
            local factor=math.abs(p.factor-1)>1e-7 and p.factor or nil
            destination[cmd]={col=(p.x-x)/(zoom*T.buttonSize),row=(y-p.y)/(zoom*T.buttonSize)}
            if target==0 then factors[cmd]=factor else destination[cmd].factor=factor end
        end
    end
    if target==0 then
        allPos[live.scope]=destination
        roots[live.scope]=next(factors) and factors or nil
        T.char.mouseRootFactors=next(roots) and roots or nil
    else
        remaining[target]=destination
        local key="Native"..groupKey(live.scope,target)
        if not receiving then
            T.char.clusterLayout[key]=gesture and not join and {x=x+gesture.dx,y=y+gesture.dy,scale=zoom*gesture.factor}
                or {x=x,y=y,scale=zoom}
            allPos[live.scope.."/group"..target]=nil
        else
            -- A saved anchor can be off-screen after a resolution change.
            -- Keep the receiver at its current, clamped home as its bounds grow.
            T.SaveClusterPlacement(join.panel,x,y,zoom)
        end
    end
    local allGroups=T.char.mouseGroups or {}
    allGroups[live.scope]=next(remaining) and remaining or nil
    T.char.mouseGroups=next(allGroups) and allGroups or nil
    T.char.utilityPositions=next(allPos) and allPos or nil
    local mouse=mousePanel(live.scope,0)
    if mouse and mouse:IsVisible() and (not T.char.clusterLayout.NativeMouse
        or gesture and (gesture.panel==mouse or join and join.panel==mouse)) then
        keepMouseHome(mouse,gesture and gesture.neighbours)
    end
    if preserveDonors then
        local visited={}
        for _,slot in ipairs(selection) do
            local donor=slot.view.panel
            if not visited[donor] and (slot.group==0 or remaining[slot.group]) then
                visited[donor]=true
                if slot.group==0 then keepMouseHome(donor)
                else T.SaveClusterPlacement(donor,donor.layoutX,donor.layoutY,donor.zoom) end
                keepSurvivors(allPos,donor,selected)
            end
        end
        T.char.utilityPositions=next(allPos) and allPos or nil
    end
    if gesture then
        local source=gesture.panel
        local id=source.utilityCells.mouseGroup
        if id and remaining[id] then
            -- Removing an outside member can relax the donor's old screen clamp.
            T.SaveClusterPlacement(source,source.layoutX,source.layoutY,source.zoom)
        end
        keepSurvivors(allPos,gesture.panel,selected)
        if join and creating and join.panel~=gesture.panel then keepSurvivors(allPos,join.panel,selected) end
        T.char.utilityPositions=next(allPos) and allPos or nil
        gesture.finish()
    end
    T.Refresh()
    return true,target
end

function T.AssignMouseGroup(previous,selected,target,name,preserveDonors)
    return assignMouseGroup(previous,selected,target,name,nil,preserveDonors)
end

-- A subset drag stays cosmetic until release. Capture command identities and
-- screen geometry so a late mouse-up cannot edit a different character layout.
local function beginComponent(panel,views,pull)
    if not panel or panel.editPreview or not views or #views==0 or not panel:IsVisible() then return end
    local list=panel.utilityCells
    if not list or (panel.clusterKey~="NativeMouse" and not list.mouseGroup) then return end
    local roster=T.MouseGroupRoster()
    if not roster then return end
    local donor=list.mouseGroup or 0
    local chosen={}
    for _,v in ipairs(views) do
        if v.panel~=panel or panel.buttonViews[v.index]~=v or v.hidden or (T.char.hideUnused and v.empty) then return end
        chosen[v.entry.command]=true
    end
    local points,count,total={},0,0
    for _,slot in ipairs(roster.slots) do
        if slot.group==donor then
            total=total+1
            if chosen[slot.command] then
                local x,y=world(slot)
                points[slot.command]={x=x,y=y,scale=slot.view.scale}
                count=count+1
            end
        end
    end
    if count~=#views or (count>=total and not pull) then return end
    local left,top,w,h=T.MouseGroupBounds(panel,views)
    if not left then return end
    local zoom=panel.zoom
    return {roster=roster,donor=donor,panel=panel,points=points,selected=chosen,zoom=zoom,
        pull=pull,whole=count==total,
        left=panel.layoutX+left*zoom,top=panel.layoutY-top*zoom,width=w*zoom,height=h*zoom}
end

function T.BeginMouseComponent(panel,views)
    return beginComponent(panel,views,false)
end

function T.BeginMousePull(view)
    if view then return beginComponent(view.panel,{view},true) end
end

local function finite(n) return type(n)=="number" and math.abs(n)<math.huge end

function T.ClampMouseComponent(s,dx,dy,factor)
    if not s or not finite(dx) or not finite(dy) or not finite(factor) or factor<=0 then return end
    local sw,sh=UIParent:GetWidth(),UIParent:GetHeight()
    factor=math.min(math.max(math.min(.5,s.zoom)/s.zoom,factor),2/s.zoom,sw/s.width,sh/s.height)
    local x=math.max(-sw/2,math.min(s.left+dx,sw/2-s.width*factor))
    local y=math.min(sh/2,math.max(s.top+dy,-sh/2+s.height*factor))
    return x-s.left,y-s.top,factor
end

-- A drop points at a currently displayed arrange set. For loose Mouse
-- islands this is one connected component, not every slot on the root panel.
local function targetCommands(views)
    local first=views and views[1]
    if not first then return end
    local panel=first.panel
    if not panel or not panel:IsVisible() then return end
    local wanted={}
    for _,v in ipairs(views) do
        if v.panel~=panel or not panel.buttonViews or panel.buttonViews[v.index]~=v or wanted[v] then return end
        wanted[v]=true
    end
    for _,set in ipairs(T.MouseArrangeSets(panel) or {}) do
        if #set==#views then
            local commands={}
            local matches=true
            for _,v in ipairs(set) do
                if not wanted[v] then matches=false;break end
                commands[v.entry.command]=true
            end
            if matches then return panel,commands end
        end
    end
end

-- All candidates touch a visible destination button, including empty holes in
-- irregular groups. Compare in screen units so disparate zooms cannot overlap.
function T.MouseJoinDrop(s,views,dx,dy)
    if not s or not s.pull or not finite(dx) or not finite(dy) then return end
    local live=liveRoster(s.roster)
    if not live then return end
    local panel,commands=targetCommands(views)
    local command=next(s.selected)
    if not panel or commands[command] then return end
    local target=panel.utilityCells.mouseGroup or 0
    local targets,obstacles={},{}
    local side=s.width
    local desiredX,desiredY=s.left+dx,-s.top-dy
    local sw,sh=UIParent:GetWidth()/2,UIParent:GetHeight()/2
    for _,slot in ipairs(live.slots) do
        if slot.command~=command then
            local v=slot.view
            local visible=not v.hidden and not (T.char.hideUnused and v.empty)
            if visible or (target~=0 and slot.group==target) then
                local x,y=world(slot)
                local rect={x=x,y=-y,side=v.scale*v.panel.zoom*T.buttonSize}
                obstacles[#obstacles+1]=rect
                if commands[slot.command] then targets[#targets+1]=rect end
            end
        end
    end
    local bestX,bestY,distance
    local epsilon=1e-5
    local function try(x,y)
        if x < -sw-epsilon or y < -sh-epsilon or x+side > sw+epsilon or y+side > sh+epsilon then return end
        local d=(desiredX-x)^2+(desiredY-y)^2
        if distance and d>=distance-epsilon then return end
        for _,r in ipairs(obstacles) do
            if x<r.x+r.side-epsilon and x+side>r.x+epsilon and y<r.y+r.side-epsilon and y+side>r.y+epsilon then return end
        end
        bestX,bestY,distance=x,y,d
    end
    local function edge(vertical,fixed,from,to)
        local low,high=math.min(from,to),math.max(from,to)
        local function at(v)
            if v>=low-epsilon and v<=high+epsilon then
                if vertical then try(fixed,v) else try(v,fixed) end
            end
        end
        at(math.min(high,math.max(low,vertical and desiredY or desiredX)))
        if high-low<=epsilon then return end
        at(low);at(high)
        -- A larger member's edge may be partially occupied on either end.
        for _,r in ipairs(obstacles) do
            local coord=vertical and r.y or r.x
            at(coord-side);at(coord+r.side)
        end
    end
    -- Prefer fully aligned rows and columns. In tighter layouts the same
    -- half-edge contact used by touching groups can still provide a clear fit.
    local function search(halfEdge)
        for _,r in ipairs(targets) do
            local extra=halfEdge and math.min(side,r.side)/2 or 0
            local low=math.min(0,r.side-side)-extra
            local high=math.max(0,r.side-side)+extra
            edge(true,r.x+r.side,r.y+low,r.y+high)
            edge(false,r.y+r.side,r.x+low,r.x+high)
            edge(true,r.x-side,r.y+low,r.y+high)
            edge(false,r.y-side,r.x+low,r.x+high)
        end
    end
    search(false)
    if not distance then search(true) end
    if distance then
        return {panel=panel,target=target,views=views,commands=commands,command=command,
            x=bestX,y=-bestY,dx=bestX-s.left,dy=-bestY-s.top}
    end
end

-- Look for a row or column aligned by its leading edge, centres or trailing
-- edge. Different sized buttons can share any of those baselines.
function T.MouseStripAlignment(tiles,along,cross)
    if #tiles<2 then return end
    local smallest,spread=math.huge,math.huge
    for _,t in ipairs(tiles) do smallest=math.min(smallest,t.size) end
    local alignment
    for _,fraction in ipairs({0,.5,1}) do
        local lo,hi=math.huge,-math.huge
        for _,t in ipairs(tiles) do
            local v=t[cross]+fraction*t.size
            lo,hi=math.min(lo,v),math.max(hi,v)
        end
        if hi-lo<spread then alignment,spread=fraction,hi-lo end
    end
    -- Hand-aligned rows can wander slightly. Measure the entire strip against
    -- a common baseline so a chain of staggered neighbours cannot form stairs.
    if spread>smallest/4+1e-5 then return end
    table.sort(tiles,function(a,b) return a[along]<b[along] end)
    for i=2,#tiles do
        local prev=tiles[i-1]
        if tiles[i][along]<prev[along]+prev.size-smallest/8 then return end
    end
    return alignment
end

local function sameTile(a,b)
    return math.abs(a.left-b.left)<1e-5 and math.abs(a.top-b.top)<1e-5
end

local function reorderFits(live,commands,points,starts,owner)
    local sw,sh=UIParent:GetWidth()/2,UIParent:GetHeight()/2
    for cmd,t in pairs(points) do
        if not sameTile(t,starts[cmd]) then
            if t.left < -sw-1e-5 or t.left+t.size > sw+1e-5 or t.top < -sh-1e-5 or t.top+t.size > sh+1e-5 then return false end
            for _,slot in ipairs(live.slots) do
                local v=slot.view
                local visible=not v.hidden and not (T.char.hideUnused and v.empty)
                if slot.command~=cmd and (visible or slot.group==owner) then
                    local other=points[slot.command]
                    if not other then
                        local x,y=world(slot)
                        other={left=x,top=-y,size=v.scale*v.panel.zoom*T.buttonSize}
                    end
                    if t.left<other.left+other.size-1e-5 and t.left+t.size>other.left+1e-5
                        and t.top<other.top+other.size-1e-5 and t.top+t.size>other.top+1e-5 then return false end
                    -- A loose island must not accidentally attach to the row beside it.
                    if owner==0 and slot.group==0 and visible and not commands[slot.command] and T.TouchingTiles(t,other) then return false end
                end
            end
        end
    end
    if owner==0 then
        local first=next(points)
        local reached,queue={[first]=true},{points[first]}
        local i=1
        while i<=#queue do
            for cmd,t in pairs(points) do
                if not reached[cmd] and T.TouchingTiles(queue[i],t) then reached[cmd]=true;queue[#queue+1]=t end
            end
            i=i+1
        end
        for cmd in pairs(points) do if not reached[cmd] then return false end end
    end
    return true
end

-- The pointer is in UIParent units relative to centre, Y upwards. Returned
-- ghost tiles use the same left/top (Y down) coordinates as the Arrange overlay.
function T.MouseReorderDrop(s,views,hover,cursorX,cursorY)
    if not s or not s.pull or not hover or not finite(cursorX) or not finite(cursorY) then return end
    local live=liveRoster(s.roster)
    if not live then return nil,"blocked" end
    local panel,commands=targetCommands(views)
    local cmd=next(s.selected)
    if panel~=s.panel or not commands or not commands[cmd] or hover.panel~=panel
        or panel.buttonViews[hover.index]~=hover or not commands[hover.entry.command] then return end
    local tiles,starts,points={}, {}, {}
    for _,slot in ipairs(live.slots) do
        if commands[slot.command] then
            local x,y=world(slot)
            local t={command=slot.command,left=x,top=-y,size=slot.view.scale*panel.zoom*T.buttonSize}
            tiles[#tiles+1]=t;starts[slot.command]=t
            points[slot.command]=copy(t)
        end
    end
    local hit,dragged=starts[hover.entry.command],starts[cmd]
    local x,y=cursorX-hit.left,-cursorY-hit.top
    local inX,inY=x>=0 and x<=hit.size,y>=0 and y<=hit.size
    local along,cross="left","top"
    local align
    if #tiles>1 then
        align=T.MouseStripAlignment(tiles,along,cross)
        if not align then
            along,cross="top","left"
            align=T.MouseStripAlignment(tiles,along,cross)
        end
    end
    local kind,axis,destination="stay"
    local first=tiles[1]==hit
    local endpoint=align and (first or tiles[#tiles]==hit)
    local outward
    if not (inX and inY) then
        if not endpoint then return end
        local c=along=="left" and y or x
        local a=along=="left" and x or y
        local reach=hit.size*.75
        if a>=0 and a<=hit.size and (c<0 and c>=-reach or c>hit.size and c<=hit.size+reach) then
            outward=c<0 and -1 or 1
        elseif not (c>=0 and c<=hit.size and ((first and a<0 and a>=-reach)
            or (not first and a>hit.size and a<=hit.size+reach))) then return end
    end
    if outward then
        kind,axis="reshape",along=="left" and "column" or "row"
        local index=first and 1 or #tiles
        local step=first and 1 or -1
        local cursor=hit[cross]
        while tiles[index+step] do
            local old,new=tiles[index],tiles[index+step]
            local gap=step==1 and new[along]-old[along]-old.size or old[along]-new[along]-new.size
            gap=math.max(0,gap)
            cursor=cursor+(outward==1 and old.size+gap or -new.size-gap)
            local p=points[new.command]
            p[cross]=cursor
            p[along]=hit[along]+align*(hit.size-new.size)
            index=index+step
        end
    elseif hit~=dragged and align then
        kind="reorder"
        local sequence,from,to={},nil,nil
        for i,t in ipairs(tiles) do
            sequence[i]=t
            if t==dragged then from=i end
            if t==hit then to=i end
        end
        destination=to
        table.remove(sequence,from);table.insert(sequence,to,dragged)
        local cursor=tiles[1][along]
        for i,t in ipairs(sequence) do
            local old,p=tiles[i],points[t.command]
            p[along]=cursor
            p[cross]=old[cross]+align*(old.size-t.size)
            if tiles[i+1] then cursor=cursor+t.size+math.max(0,tiles[i+1][along]-old[along]-old.size) end
        end
    elseif hit~=dragged then
        kind="swap"
        points[cmd].left,points[cmd].top=hit.left,hit.top
        points[hit.command].left,points[hit.command].top=dragged.left,dragged.top
    end
    if kind~="stay" and not reorderFits(live,commands,points,starts,s.donor) then return nil,"blocked" end
    local p=points[cmd]
    local preview={p}
    for _,old in ipairs(tiles) do
        local new=points[old.command]
        if old.command~=cmd and not sameTile(old,new) then preview[#preview+1]=new end
    end
    return {kind=kind,axis=axis,index=destination,count=#tiles,panel=panel,target=s.donor,views=views,hover=hover,cursorX=cursorX,cursorY=cursorY,
        command=cmd,tiles=preview,dx=p.left-s.left,dy=-p.top-s.top}
end

-- Undo stores only the entries touched by the promotion. Rechecking these
-- entries avoids reusing an old group ID or overwriting subsequent edits.
local function pullPaths(scope,donor,target,transfer,loose,reorder)
    if reorder then
        local layout=donor==0 and "NativeMouse" or "Native"..groupKey(scope,donor)
        local positions=donor==0 and scope or scope.."/group"..donor
        return {{"utilityPositions",positions},{"clusterLayout",layout},{"mouseGroups",scope}}
    end
    local key="Native"..groupKey(scope,target)
    local positionScope=donor==0 and scope or scope.."/group"..donor
    local paths={
        {"mouseGroups",scope,target},{"clusterLayout",key},
        {"utilityPositions",positionScope},{"utilityPositions",scope.."/group"..target},
        {"panelBorder","overrides",key},{"panelBorder","includedAlways",key},{"panelBorder","artwork",key},
    }
    if donor>0 then
        paths[#paths+1]={"mouseGroups",scope,donor}
        paths[#paths+1]={"clusterLayout","Native"..groupKey(scope,donor)}
    end
    paths[#paths+1]={"clusterLayout","NativeMouse"}
    -- Appended only for new transfers; saved pull undo records use the
    -- original path indexes and remain valid after upgrading.
    if transfer and donor>0 then
        local source="Native"..groupKey(scope,donor)
        for _,field in ipairs({"overrides","includedAlways","artwork"}) do
            paths[#paths+1]={"panelBorder",field,source}
        end
        if loose then paths[#paths+1]={"utilityPositions",scope} end
    end
    return paths
end

local function clone(value)
    if type(value)~="table" then return value end
    local out={}
    for k,v in pairs(value) do out[k]=clone(v) end
    return out
end

local function equal(a,b)
    if a==b then return true end
    if type(a)~="table" or type(b)~="table" then return false end
    for k,v in pairs(a) do if not equal(v,b[k]) then return false end end
    for k in pairs(b) do if a[k]==nil then return false end end
    return true
end

T.CopyMouseSetting,T.SameMouseSetting=clone,equal

local function read(path)
    local value=T.char
    for _,k in ipairs(path) do
        if type(value)~="table" then return end
        value=value[k]
    end
    return value
end

local function restore(node,path,i,value)
    local k=path[i]
    if i==#path then node[k]=clone(value);return end
    if not node[k] then
        if value==nil then return end
        node[k]={}
    end
    restore(node[k],path,i+1,value)
    if not next(node[k]) and k~="clusterLayout" then node[k]=nil end
end

local liveUndo
function T.CommitMouseComponent(s,dx,dy,factor,drop)
    factor=factor or 1
    if not s or (not drop and dx==0 and dy==0 and factor==1) then return false end
    local live=liveRoster(s.roster)
    if not live or not s.panel:IsVisible() or s.panel.zoom~=s.zoom then return false end
    for _,slot in ipairs(live.slots) do
        local point=s.points[slot.command]
        if point then
            local v=slot.view
            local x,y=world(slot)
            if v.panel~=s.panel or v.hidden or (T.char.hideUnused and v.empty)
                or point.x~=x or point.y~=y or point.scale~=v.scale then return false end
        end
    end
    local selected=s.selected
    local existing
    local reorder=drop and drop.kind~=nil
    if reorder then
        if not s.pull or factor~=1 or drop.kind=="stay" then return false end
        local fresh=T.MouseReorderDrop(s,drop.views,drop.hover,drop.cursorX,drop.cursorY)
        if not fresh or fresh.kind~=drop.kind or fresh.axis~=drop.axis or not equal(fresh.tiles,drop.tiles) then return false end
        drop,existing=fresh,s.donor
    elseif drop then
        if factor~=1 or not s.pull then return false end
        local fresh=T.MouseJoinDrop(s,drop.views,dx,dy)
        if not fresh or fresh.panel~=drop.panel or fresh.target~=drop.target
            or math.abs(fresh.dx-dx)>1e-5 or math.abs(fresh.dy-dy)>1e-5 then return false end
        drop=fresh
        if drop.target~=0 then existing=drop.target
        else
            selected=copy(drop.commands)
            selected[drop.command]=true
        end
    else
        dx,dy,factor=T.ClampMouseComponent(s,dx,dy,factor)
        if not dx or (math.abs(dx)<1e-6 and math.abs(dy)<1e-6 and math.abs(factor-1)<1e-7) then return false end
    end
    local wholeMove=not drop and s.whole and s.donor>0
    local target=existing or (wholeMove and s.donor)
    if not target then
        local groups=groupStore(live.scope) or {}
        target=1
        while groups[target] do target=target+1 end
        if target>12 then return false end
    end
    local undo={scope=live.scope,layout=live.layout,named=live.named,donor=s.donor,target=target,
        reorder=reorder or nil,transfer=drop and not reorder or nil,loose=drop and not reorder and drop.target==0 or nil,before={},after={},neighbours={}}
    local paths=pullPaths(live.scope,s.donor,target,undo.transfer,undo.loose,undo.reorder)
    for i,path in ipairs(paths) do undo.before[i]=clone(read(path)) end
    local function finish()
        for i,path in ipairs(paths) do undo.after[i]=clone(read(path)) end
        local members=groupStore(live.scope) or {}
        liveUndo={record=undo,target=members[target],donor=members[s.donor],anchors=T.char.clusterLayout}
        T.char.autoArrangeUndo,T.char.rowGapUndo={mousePull=undo},nil
    end
    if reorder then
        if s.donor==0 then keepMouseHome(s.panel,undo.neighbours)
        else T.SaveClusterPlacement(s.panel,s.panel.layoutX,s.panel.layoutY,s.panel.zoom) end
        local posScope=s.panel.utilityCells.scope
        local allPos=T.char.utilityPositions or {}
        -- Freeze fallback slots in their present cells before changing the
        -- selected positions. This includes unselected and hidden buttons.
        keepSurvivors(allPos,s.panel,{})
        local positions=copy(allPos[posScope])
        local byCommand={}
        for _,v in ipairs(s.panel.buttonViews) do byCommand[v.entry.command]=v end
        local pitch=s.zoom*T.buttonSize
        for _,t in ipairs(drop.tiles) do
            local col,row=(t.left-s.panel.layoutX)/pitch,(t.top+s.panel.layoutY)/pitch
            local entry=byCommand[t.command].entry
            if math.abs(col-entry.homeCol)<1e-6 and math.abs(row-entry.homeRow)<1e-6 then positions[t.command]=nil
            else positions[t.command]={col=col,row=row} end
        end
        allPos[posScope]=next(positions) and positions or nil
        T.char.utilityPositions=next(allPos) and allPos or nil
        finish()
        T.Refresh()
        return true,target
    end
    if wholeMove then
        T.SaveClusterPlacement(s.panel,s.panel.layoutX+dx,s.panel.layoutY+dy,s.zoom)
        finish()
        T.Refresh()
        return true,target
    end
    return assignMouseGroup(live,selected,existing or "new",nil,
        {panel=s.panel,join=drop,dx=dx,dy=dy,factor=factor,finish=finish,neighbours=undo.neighbours})
end

function T.UndoMousePull(undo)
    if InCombatLockdown() or not current(undo.scope) or undo.layout~=T.char.layout
        or undo.named~=T.char.currentLayout or T.editingBlizzard then return false end
    -- IDs may be reused after a dissolve. While the session is live, also check
    -- record identity. After a reload the persisted before/after values suffice.
    if liveUndo and liveUndo.record==undo then
        local groups=groupStore(undo.scope) or {}
        if liveUndo.anchors~=T.char.clusterLayout or liveUndo.target~=groups[undo.target]
            or liveUndo.donor~=groups[undo.donor] then return false end
    end
    local paths=pullPaths(undo.scope,undo.donor,undo.target,undo.transfer,undo.loose,undo.reorder)
    for i,path in ipairs(paths) do
        if not equal(read(path),undo.after[i]) then return false end
    end
    for i,path in ipairs(paths) do
        if not equal(undo.before[i],undo.after[i]) then restore(T.char,path,1,undo.before[i]) end
    end
    for key,entry in pairs(undo.neighbours or {}) do
        if T.SamePanelPlacement(T.char.clusterLayout[key],entry.after) then
            T.char.clusterLayout[key]=T.CopyPanelPlacement(entry.before) or nil
        end
    end
    liveUndo=nil
    T.char.autoArrangeUndo,T.char.rowGapUndo=nil,nil
    T.Refresh()
    return true
end

-- The binding editor keeps its original twelve-slot diagram. Only the HUD and
-- Edit Mode preview distribute these same entries to the saved panels.
function T.MouseGroupLists(list, positionUtility)
    local groups=groupStore(list.scope)
    local roots=T.char.mouseRootFactors and T.char.mouseRootFactors[list.scope]
    local edits=T.char.buttonEdits and T.char.buttonEdits[T.char.active.."/NativeMouse/slots"]
    local function size(entry,factor)
        local setting=edits and edits[entry.command]
        entry.diameter=type(factor)=="number" and factor>0 and factor<math.huge and factor or nil
        local scale=tonumber(setting and setting.scale)
        entry.scale=(scale and scale>=.5 and scale<=2 and scale or 1)*(entry.diameter or 1)
    end
    if not groups then
        if roots then for _,entry in ipairs(list) do size(entry,roots[entry.command]) end end
        return list
    end
    local base={cols=list.cols,rows=list.rows,scope=list.scope,mouseDormant=true}
    local sections={}
    for _,entry in ipairs(list) do
        local owner,pt
        for id,slots in pairs(groups) do
            if type(id)=="number" and id>=1 and id<=12 and type(slots)=="table" and type(slots[entry.command])=="table" then
                local point=slots[entry.command]
                if type(point.col)=="number" and math.abs(point.col)<math.huge and type(point.row)=="number" and math.abs(point.row)<math.huge then
                    owner,pt=id,point; break
                end
            end
        end
        if owner then
            local section=sections[owner] or {mouseGroup=owner,mouseScope=list.scope,key=groupKey(list.scope,owner),mouseDormant=true}
            sections[owner]=section
            section.name=groups[owner].name
            size(entry,pt.factor)
            entry.col,entry.row,entry.editClusterKey=pt.col,pt.row,"NativeMouse"
            section[#section+1]=entry
        else
            entry.col,entry.row=entry.homeCol,entry.homeRow
            size(entry,roots and roots[entry.command])
            base[#base+1]=entry
            if not (edits and edits[entry.command] and edits[entry.command].hidden) then base.mouseDormant=nil end
        end
    end
    -- A detached button's former grid cell is now available on the original panel.
    positionUtility(base,list.scope,list.cols,list.rows)
    for id,section in pairs(sections) do
        positionUtility(section,list.scope.."/group"..id,1,1)
        section.cols,section.rows=0.5,0.5
        for _,entry in ipairs(section) do
            local setting=edits and edits[entry.command]
            if not (setting and setting.hidden) then section.mouseDormant=nil end
            section.cols=math.max(section.cols,entry.col+entry.scale)
            section.rows=math.max(section.rows,entry.row+entry.scale)
        end
    end
    return #base>0 and base or nil,sections
end

