local _, T = ...

local function tile(slot,axis)
    local v=slot.view
    local p=v.panel
    local pitch=T.buttonSize*p.zoom
    local x,y=p.layoutX+v.col*pitch,-p.layoutY+v.row*pitch
    if axis=="column" then x,y=y,x end
    return {slot=slot,along=x,cross=y,size=pitch*v.scale}
end

local function sameLane(a,b)
    local offset=a.cross-b.cross
    local sizes=a.size-b.size
    return math.min(math.abs(offset),math.abs(offset+sizes/2),math.abs(offset+sizes))<=math.min(a.size,b.size)*.25+1e-5
end

local function destination(roster,commands,source)
    local best,size,named
    for id=1,12 do
        local group=roster.groups[id]
        if group and #group.commands>0 then
            local whole=true
            for _,cmd in ipairs(group.commands) do if not commands[cmd] then whole=false;break end end
            local n=#group.commands
            local hasName=group.identity.name~=nil
            if whole and (not best or hasName and not named or hasName==named and (n>size or n==size and id==source)) then
                best,size,named=id,n,hasName
            end
        end
    end
    return best or "new"
end

-- Grow outward only along a straight line through the clicked button.
-- Ambiguous overlapping neighbours cannot be identified by a right-click.
function T.MouseStripCandidate(view,axis)
    if not view or (axis~="row" and axis~="column") then return end
    local roster=T.MouseGroupRoster()
    if not roster then return end
    local tiles,start={},nil
    for _,slot in ipairs(roster.slots) do
        if not slot.hidden and not (T.char.hideUnused and slot.view.empty) then
            local t=tile(slot,axis)
            tiles[#tiles+1]=t
            if slot.view==view then start=t end
        end
    end
    if not start then return end
    local commands,geometry,line={},{},{}
    local count,mixed=0,false
    local function add(t)
        local cmd=t.slot.command
        commands[cmd]=true
        geometry[cmd]=t
        line[#line+1]=t
        count=count+1
        if t.slot.group~=start.slot.group then mixed=true end
    end
    add(start)
    for direction=-1,1,2 do
        local last=start
        while true do
            local nextTile
            for _,t in ipairs(tiles) do
                if not commands[t.slot.command] and sameLane(start,t) and sameLane(last,t) then
                    local gap=direction==1 and t.along-last.along-last.size or last.along-t.along-t.size
                    if math.abs(gap)<=math.min(last.size,t.size)*.15+1e-5 then
                        if nextTile then return end
                        nextTile=t
                    end
                end
            end
            if not nextTile then break end
            add(nextTile)
            last=nextTile
        end
    end
    if count<2 or (not mixed and start.slot.group~=0) or not T.MouseStripAlignment(line,"along","cross") then return end
    return {axis=axis,count=count,source=start.slot.index,commands=commands,geometry=geometry,
        roster=roster,target=destination(roster,commands,start.slot.group)}
end

local copy,equal=T.CopyMouseSetting,T.SameMouseSetting

-- Compare each placement, group and border entry separately. Undo should
-- survive unrelated edits made after grouping, including another panel moving.
local function branches(scope)
    return {{"mouseGroups",scope},{"utilityPositions"},{"clusterLayout"},{"mouseRootFactors"},
        {"panelBorder","overrides"},{"panelBorder","includedAlways"},{"panelBorder","artwork"}}
end

local function branch(path,create)
    local node=T.char
    for _,key in ipairs(path) do
        if not node[key] then
            if not create then return end
            node[key]={}
        end
        node=node[key]
    end
    return node
end

local function prune(node,path,i)
    local key=path[i]
    if path[i+1] and node[key] then prune(node[key],path,i+1) end
    if node[key] and not next(node[key]) and key~="clusterLayout" then node[key]=nil end
end

local liveUndo
function T.GroupMouseStrip(candidate)
    local stale="The mouse buttons changed. Right-click the row or column again."
    if not candidate or not T.ArrangingPanels() or T.MovingButtons() then return false,stale end
    local roster=T.MouseGroupRoster()
    local src=roster and roster.slots[candidate.source]
    local current=src and T.MouseStripCandidate(src.view,candidate.axis)
    if not current or current.count~=candidate.count or current.target~=candidate.target then return false,stale end
    for cmd,t in pairs(candidate.geometry) do
        local now=current.geometry[cmd]
        if not now or now.slot.group~=t.slot.group or math.abs(now.along-t.along)>1e-5
            or math.abs(now.cross-t.cross)>1e-5 or math.abs(now.size-t.size)>1e-5 then return false,stale end
    end
    local paths=branches(roster.scope)
    local before={}
    for i,path in ipairs(paths) do before[i]=copy(branch(path) or {}) end
    local ok,id=T.AssignMouseGroup(candidate.roster,candidate.commands,candidate.target,nil,true)
    if not ok then return false,id end
    local undo={scope=roster.scope,layout=roster.layout,named=roster.named,changes={}}
    local identities={}
    for i,path in ipairs(paths) do
        local old,now=before[i],branch(path) or {}
        local function remember(key)
            if not equal(old[key],now[key]) then
                undo.changes[#undo.changes+1]={path=path,key=key,before=old[key],after=copy(now[key])}
                if i==1 then identities[key]=now[key] or false end
            end
        end
        for key in pairs(old) do remember(key) end
        for key in pairs(now) do if old[key]==nil then remember(key) end end
    end
    liveUndo={record=undo,identities=identities,anchors=T.char.clusterLayout}
    T.char.autoArrangeUndo,T.char.rowGapUndo={mouseStrip=undo},nil
    return true,id
end

function T.UndoMouseStrip(undo)
    if InCombatLockdown() or T.editingBlizzard or undo.scope~=T.char.active.."/mouse"..(T.char.mouseColumns or 4)
        or undo.layout~=T.char.layout or undo.named~=T.char.currentLayout then return false end
    if liveUndo and liveUndo.record==undo then
        if liveUndo.anchors~=T.char.clusterLayout then return false end
        local groups=T.char.mouseGroups and T.char.mouseGroups[undo.scope] or {}
        for key,identity in pairs(liveUndo.identities) do if (groups[key] or false)~=identity then return false end end
    end
    for _,change in ipairs(undo.changes) do
        local now=branch(change.path)
        if not equal(now and now[change.key],change.after) then return false end
    end
    for _,change in ipairs(undo.changes) do
        local now=branch(change.path,true)
        now[change.key]=copy(change.before)
        prune(T.char,change.path,1)
    end
    liveUndo=nil
    T.char.autoArrangeUndo,T.char.rowGapUndo=nil,nil
    T.Refresh()
    return true
end
