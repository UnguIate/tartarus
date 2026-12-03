-- Drive the visible Arrange panels overlays against real native mouse slots.
local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local T=scene:Load()
local x,y,held,shift=0,0,false,false
function GetCursorPosition() return x,y end
function IsMouseButtonDown() return held end
function IsShiftKeyDown() return shift end
function SetBinding() error("A panel gesture changed bindings") end
function PlaceAction() error("A panel gesture changed action slots") end
function PickupAction() error("A panel gesture picked up an action") end
local function near(a,b) assert(math.abs(a-b)<0.00001,tostring(a).." vs "..tostring(b)) end
local function read()
    local slots={}
    for i,slot in ipairs(assert(T.MouseGroupRoster()).slots) do
        local v=slot.view
        local p=v.panel
        local pitch=T.buttonSize*p.zoom
        slots[i]={x=p.layoutX+v.col*pitch,y=p.layoutY-v.row*pitch,size=v.scale*pitch,
            command=slot.command,id=slot.group,panel=p,button=v.entry.button}
    end
    return slots
end
local function check(before,changed,dx,dy,factor,left,top)
    local now=read()
    for i,a in ipairs(before) do
        local b=now[i]
        local affected=changed and changed[i]
        local sx,sy=a.x,a.y
        if affected then
            sx=(left or 0)+(a.x-(left or 0))*(factor or 1)+(dx or 0)
            sy=(top or 0)+(a.y-(top or 0))*(factor or 1)+(dy or 0)
        end
        near(b.x,sx); near(b.y,sy); near(b.size,a.size*(affected and factor or 1))
        assert(a.command==b.command and a.button==b.button)
    end
end
local function assign(indices,name)
    local r=T.MouseGroupRoster()
    local commands={}
    for i in pairs(indices) do commands[r.slots[i].command]=true end
    local ok,id=T.AssignMouseGroup(r,commands,"new",name)
    assert(ok,id)
    return id
end
local function locate(slot)
    local p=slot.panel
    for _,o in ipairs(p.mouseArrangeOutlines or {}) do
        if o:IsVisible() then
            for _,hit in ipairs(o.members) do
                if hit:IsVisible() and hit.view.entry.command==slot.command then return o,hit end
            end
        end
    end
    error("No Arrange panels hit target for "..slot.command)
end
local function box(slots,ids)
    local outline,left,top,right,bottom
    for i in pairs(ids) do
        local s=slots[i]
        local o,hit=locate(s)
        assert(not outline or o==outline,"Members must use one outer grip")
        outline=o
        left=math.min(left or s.x,s.x);top=math.max(top or s.y,s.y)
        right=math.max(right or s.x,s.x+s.size);bottom=math.min(bottom or s.y,s.y-s.size)
        assert(hit:IsMouseClickEnabled() and not s.panel.handle:IsVisible())
    end
    assert(outline and outline.corner:IsVisible() and not outline:IsMouseClickEnabled())
    local point,p,relative,ox,oy=outline:GetPoint(1)
    assert(point=="TOPLEFT" and relative=="TOPLEFT")
    near(outline:GetEffectiveScale(),p:GetEffectiveScale())
    near(p.layoutX+ox*p.zoom,left);near(p.layoutY+oy*p.zoom,top)
    near(outline:GetWidth()*p.zoom,right-left);near(outline:GetHeight()*p.zoom,top-bottom)
    return outline,left,top,right-left,top-bottom
end
local function press(target,uiX,uiY,pull)
    assert(target:IsVisible() and T.ArrangingPanels() and not T.MovingButtons())
    local scale=UIParent:GetEffectiveScale()
    x,y=(UIParent:GetWidth()/2+uiX)*scale,(UIParent:GetHeight()/2+uiY)*scale
    shift,held=pull or false,true
    target.scripts.OnMouseDown(target,"LeftButton")
end
local function move(dx,dy)
    local scale=UIParent:GetEffectiveScale()
    x,y=x+dx*scale,y+dy*scale
    if TartarusDeckArrange.scripts.OnUpdate then TartarusDeckArrange.scripts.OnUpdate(TartarusDeckArrange,0.016) end
end
local function release(target)
    held=false
    target.scripts.OnMouseUp(target,"LeftButton")
    shift=false
end
local function face(slot,pull)
    local _,hit=locate(slot)
    press(hit,slot.x+slot.size/2,slot.y-slot.size/2,pull)
    return hit
end
local function pointAt(px,py,skipUpdate)
    local scale=UIParent:GetEffectiveScale()
    x,y=(UIParent:GetWidth()/2+px)*scale,(UIParent:GetHeight()/2+py)*scale
    if not skipUpdate then TartarusDeckArrange.scripts.OnUpdate(TartarusDeckArrange,.016) end
end
local function over(slot,skipUpdate)
    pointAt(slot.x+slot.size/2,slot.y-slot.size/2,skipUpdate)
end
local function preview()
    local ghost=assert(TartarusDeckArrange.ghost)
    assert(ghost:IsVisible() and not ghost:IsMouseClickEnabled())
    local point,parent,anchor,x,y=ghost:GetPoint(1)
    assert(point=="TOPLEFT" and parent==UIParent and anchor=="CENTER")
    return x*ghost:GetScale(),y*ghost:GetScale()
end
local function unobstructed(incoming,destination)
    for _,slot in ipairs(destination) do
        local width=math.min(incoming.x+incoming.size,slot.x+slot.size)-math.max(incoming.x,slot.x)
        local height=math.min(incoming.y,slot.y)-math.max(incoming.y-incoming.size,slot.y-slot.size)
        assert(width<1e-6 or height<1e-6,"Dropped on top of an existing button")
    end
end
local function highlighted(outline,on)
    assert((not not outline.dropTarget)==on)
    assert(outline.dropLabel:IsVisible()==on)
    for _,edge in ipairs(outline.edges) do
        local tint=edge.color
        assert((tint[1]>tint[3])==on,"Expected the highlighted outline to change from teal to gold")
    end
end
local function resize(before,ids,factor)
    local outline,l,t,w,h=box(before,ids)
    press(outline.corner,l+w,t-h)
    move(w*(factor-1),-h*(factor-1))
    release(outline.corner)
    check(before,ids,0,0,factor,l,t)
    box(read(),ids)
end
local function copy(value)
    if type(value)~="table" then return value end
    local t={}
    for key,val in pairs(value) do t[key]=copy(val) end
    return t
end
-- Re-create the frame tree, addon locals and named frames as on a UI reload.
-- Only the saved character settings and profile data cross the boundary.
local function reloadRoster()
    local env=setmetatable({}, {__index=function(_,name)
        if type(name)~="string" or not name:match("^TartarusDeck") then return _G[name] end
    end})
    env._G=env
    function env.loadfile(path)
        local fn=assert(loadfile(path));return setfenv(fn,env)
    end
    local fresh=env.loadfile("tests/fixtures/ui.lua")():Load()
    fresh.char,fresh.db=copy(T.char),copy(T.db)
    fresh.Refresh()
    return assert(fresh.MouseGroupRoster()),fresh
end
UIParent:SetScale(.8)
T.Refresh()
local mouse=TartarusDeckNativeMouse
T.SaveClusterPlacement(mouse,-240,138,1)
T.char.linkPanelSizes=true
T.char.snapButtons=true
T.char.snapButtonGrid=true
T.ToggleArrangement()
local all={}
for i=1,12 do all[i]=true end
local initial=read()
local rootOutline=box(initial,all)
resize(initial,all,1.2)
T.UndoAutoArrange();check(initial)
T.CloseArrangement()
assert(not rootOutline:IsVisible())
-- A row and column parked far apart in the original Mouse layout each have
-- their own group grip. Resizing and moving the row leave the column in place.
local row={[1]=true,[2]=true,[3]=true,[4]=true}
local column,positions={},{}
local scope=mouse.utilityCells.scope
for i,s in ipairs(initial) do
    if row[i] then positions[s.command]={col=i-1,row=0}
    else column[i]=true;positions[s.command]={col=7,row=i-5} end
end
T.char.utilityPositions={[scope]=positions};T.Refresh();T.ToggleArrangement()
local separate=read()
local parkedRow,l,t,w,h=box(separate,row)
assert(parkedRow~=box(separate,column))
local priorUndo=T.char.autoArrangeUndo
local idle=face(separate[1],true);release(idle)
press(parkedRow.corner,l+w,t-h);release(parkedRow.corner)
check(separate);assert(priorUndo==T.char.autoArrangeUndo)
for _,s in ipairs(read()) do assert(s.id==0) end
resize(separate,row,1.25)
T.UndoAutoArrange();check(separate)
local looseHit=face(separate[2]);move(-42,24);release(looseHit)
check(separate,row,-42,24);box(read(),column)
T.UndoAutoArrange();check(separate)
for _,s in ipairs(read()) do assert(s.id==0) end
local singleHit=face(separate[3],true);move(23,68);release(singleHit)
check(separate,{[3]=true},23,68)
local pulled=read()[3]
assert(pulled.id~=0 and #T.MouseGroupRoster().groups[pulled.id].commands==1)
T.UndoAutoArrange();check(separate);assert(read()[3].id==0)
-- The source and destination here share the original Mouse frame. Joining
-- creates a group for the receiving column and its guest, with the row intact.
local colFrame=box(separate,column)
singleHit=face(separate[3],true);over(separate[6])
assert(colFrame.dropTarget and not parkedRow.dropTarget)
local gx,gy=preview()
check(separate);release(singleHit)
assert(not colFrame.dropTarget and not TartarusDeckArrange.ghost:IsVisible())
local received=read()
local columnId=received[6].id
assert(columnId~=0 and received[3].id==columnId)
for i in pairs(column) do assert(received[i].id==columnId) end
for _,i in ipairs({1,2,4}) do assert(received[i].id==0) end
check(separate,{[3]=true},gx-separate[3].x,gy-separate[3].y)
local oldColumn={}
for i in pairs(column) do oldColumn[#oldColumn+1]=separate[i] end
unobstructed(received[3],oldColumn)
T.UndoAutoArrange();check(separate)
for _,s in ipairs(read()) do assert(s.id==0) end
T.CloseArrangement()
T.char.utilityPositions=nil;T.Refresh()
-- A named group may intentionally include disconnected buttons. Its one grip
-- spans all visible members. Pulling a button leaves a separately named group untouched.
local members={[1]=true,[2]=true,[5]=true,[12]=true}
local other={[3]=true,[4]=true}
local first=assign(members,"Tools")
local second=assign(other,"Consumables")
T.EditButtonView(T.MouseGroupRoster().slots[1].view,"scale",.75)
T.ToggleArrangement()
local original=read()
local frame=box(original,members)
assert(frame~=box(original,other))
resize(original,members,1.25)
T.UndoAutoArrange();check(original)
local hit=face(original[2])
move(-14,23);release(hit)
check(original,members,-14,23)
T.UndoAutoArrange();check(original)
local undo=T.char.autoArrangeUndo
hit=face(original[2],true);move(1.25,-.5);release(hit)
check(original);assert(read()[2].id==first and undo==T.char.autoArrangeUndo)
-- Capture Shift at press and release it over empty space. Dropping at a
-- fractional position must move only the chosen slot.
hit=face(original[2],true)
local freeX,freeY=-531.75,-229.5
pointAt(freeX,freeY);shift=false
assert(TartarusDeckArrange.ghost:IsVisible() and not TartarusDeckArrange.ghost:IsMouseClickEnabled())
check(original)
release(hit)
assert(not TartarusDeckArrange.ghost:IsVisible())
check(original,{[2]=true},freeX-original[2].x-original[2].size/2,freeY-original[2].y+original[2].size/2)
local after=read()
assert(after[2].id~=0 and after[2].id~=first and after[1].id==first and after[5].id==first and after[12].id==first)
local roster=T.MouseGroupRoster()
assert(#roster.groups[after[2].id].commands==1)
assert(roster.groups[first].name=="Tools" and #roster.groups[first].commands==3)
assert(roster.groups[second].name=="Consumables" and #roster.groups[second].commands==2)
local reloaded,fresh=reloadRoster()
for i,slot in ipairs(reloaded.slots) do
    local v=slot.view
    local p=v.panel
    assert(slot.command==after[i].command and slot.group==after[i].id and v.entry.button~=after[i].button)
    near(p.layoutX+v.col*T.buttonSize*p.zoom,after[i].x)
    near(p.layoutY-v.row*T.buttonSize*p.zoom,after[i].y)
    near(v.scale*T.buttonSize*p.zoom,after[i].size)
end
fresh.UndoAutoArrange()
local restored=fresh.MouseGroupRoster()
assert(restored.slots[2].group==first and #restored.groups[first].commands==4)
T.UndoAutoArrange();check(original)
assert(read()[2].id==first and #T.MouseGroupRoster().groups[first].commands==4)
frame=box(read(),members)
local mode=TartarusDeckArrange.mode
mode.scripts.OnClick(mode,"LeftButton")
assert(T.MovingButtons() and not frame:IsVisible() and original[1].panel.buttonHandles[1]:IsVisible())
mode.scripts.OnClick(mode,"LeftButton");frame=box(read(),members)
T.CloseArrangement();assert(not frame:IsVisible())

-- A complete Shift-drop between named groups, including the former singleton
-- case. Open space inside a large hollow target follows the ordinary free-drop path.
local third=assign({[6]=true,[10]=true},"Trinkets")
local singleton=assign({[11]=true},"Bag")
local slots=read()
local spaced=slots[10].panel
T.MoveUtilityButton(spaced.utilityCells,slots[10].command,5,0)
T.SaveClusterPlacement(slots[1].panel,-490,250,1)
T.SaveClusterPlacement(slots[3].panel,60,200,1.25)
T.SaveClusterPlacement(spaced,260,0,.85)
T.SaveClusterPlacement(slots[11].panel,-450,-95,.75)
T.Refresh();T.ToggleArrangement()
slots=read()
local tools=locate(slots[1])
local consumes=locate(slots[3])
local trinkets=locate(slots[6])
local bag=locate(slots[11])
hit=face(slots[11],true)
over(slots[3]);highlighted(consumes,true);highlighted(trinkets,false);highlighted(bag,false)
over(slots[6]);highlighted(trinkets,true);highlighted(consumes,false)
spaced:Hide();move(0,0)
assert(not trinkets.dropTarget and not trinkets.dropLabel:IsVisible())
spaced:Show();move(0,0);highlighted(trinkets,true)
gx,gy=preview()
pointAt((slots[6].x+slots[10].x+slots[10].size)/2,slots[6].y-slots[6].size/2)
assert(not trinkets.dropTarget and not consumes.dropTarget)
pointAt(-650,-300);assert(not tools.dropTarget and not bag.dropTarget)
over(slots[3]);assert(consumes.dropTarget)
check(slots)
-- MouseUp sees a newer position than the last rendered hover. Commit to the
-- current cursor destination and place the button exactly where its preview was.
shift=false;over(slots[6],true);release(hit)
local joined=read()
assert(joined[11].id==third and not T.MouseGroupRoster().groups[singleton])
assert(not trinkets.dropTarget and not consumes.dropTarget and not TartarusDeckArrange.ghost:IsVisible())
near(joined[11].x,gx);near(joined[11].y,gy)
check(slots,{[11]=true},gx-slots[11].x,gy-slots[11].y)
unobstructed(joined[11],{slots[6],slots[10]})
local savedDrop,restarted=reloadRoster()
assert(savedDrop.slots[11].group==third and #savedDrop.groups[third].commands==3)
assert(savedDrop.groups[third].name=="Trinkets" and not savedDrop.groups[singleton])
restarted.UndoAutoArrange()
assert(restarted.MouseGroupRoster().groups[singleton].name=="Bag")
T.UndoAutoArrange();check(slots)
assert(read()[11].id==singleton and #T.MouseGroupRoster().groups[third].commands==2)

-- Closing arrangement clears a hot target and makes no membership or undo entry.
undo=T.char.autoArrangeUndo
hit=face(slots[2],true);over(slots[3]);assert(consumes.dropTarget)
T.CloseArrangement();held,shift=false,false
assert(not consumes.dropTarget and not TartarusDeckArrange.ghost:IsVisible())
check(slots);assert(read()[2].id==first and T.char.autoArrangeUndo==undo)
T.ToggleArrangement()
-- When two destination faces coincide, exactly one outline highlights. The
-- newer (higher) outline wins the exact tie and no hidden destination receives it.
local v=T.MouseGroupRoster().slots[6].view
local target=slots[3]
local zoom=target.size/(T.buttonSize*v.scale)
T.SaveClusterPlacement(spaced,target.x+target.size+2-v.col*T.buttonSize*zoom,target.y+v.row*T.buttonSize*zoom,zoom)
T.Refresh();slots=read()
consumes,trinkets=locate(slots[3]),locate(slots[6])
hit=face(slots[2],true)
pointAt(target.x+target.size-1,target.y-target.size/2)
highlighted(consumes,true);highlighted(trinkets,false)
T.CloseArrangement();held,shift=false,false;T.ToggleArrangement()
T.SaveClusterPlacement(spaced,target.x-v.col*T.buttonSize*zoom,target.y+v.row*T.buttonSize*zoom,zoom)
T.Refresh();slots=read()
near(slots[6].x,slots[3].x);near(slots[6].y,slots[3].y);near(slots[6].size,slots[3].size)
consumes,trinkets=locate(slots[3]),locate(slots[6])
hit=face(slots[2],true);over(slots[3])
assert(trinkets.dropTarget and not consumes.dropTarget)
release(hit);assert(read()[2].id==third and #T.MouseGroupRoster().groups[second].commands==2)
T.UndoAutoArrange();check(slots)
-- Enclose the small Bag target at the upper-left screen corner. The screen
-- edges block two sides and larger visible buttons occupy the other two.
local edgeX,edgeY=-UIParent:GetWidth()/2,UIParent:GetHeight()/2
for _,i in ipairs({3,6}) do T.MoveUtilityButton(slots[i].panel.utilityCells,slots[i].command,0,0) end
T.SaveClusterPlacement(slots[11].panel,edgeX,edgeY,.5)
local bagSize=T.buttonSize*.5
T.SaveClusterPlacement(spaced,edgeX+bagSize,edgeY,1.5)
T.SaveClusterPlacement(slots[3].panel,edgeX,edgeY-bagSize,1.5)
T.Refresh()
hit=face(read()[2]);move(13,-3);release(hit)
local blocked=read()
near(blocked[11].x,edgeX);near(blocked[11].y,edgeY)
near(blocked[6].x,edgeX+bagSize);near(blocked[3].y,edgeY-bagSize)
undo=assert(T.char.autoArrangeUndo)
local say,message=T.Say
T.Say=function(text) message=text end
hit=face(blocked[2],true);over(blocked[11])
assert(not locate(blocked[11]).dropTarget)
release(hit)
assert(type(message)=="string" and message:find("group") and message:find("empty space"))
check(blocked);assert(read()[2].id==first and T.char.autoArrangeUndo==undo)
T.Say=say
T.CloseArrangement()
print("Mouse group grips, Shift pull, direct drop, hover, reload and Undo passed.")
