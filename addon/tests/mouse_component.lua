-- Scattered legacy layouts and explicit mixed-size groups share the same
-- geometry and guarded membership transaction used by both arrangement modes.
local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local T=scene:Load()
function SetBinding() error("Unexpected binding change") end
function PlaceAction() error("Unexpected action change") end
function PickupAction() error("Unexpected action change") end
local function near(a,b) assert(math.abs(a-b)<1e-6,tostring(a).." vs "..tostring(b)) end
local function slots() return assert(T.MouseGroupRoster()).slots end
local function geometry()
    local result={}
    for i,s in ipairs(slots()) do
        local v,p=s.view,s.view.panel
        local pitch=T.buttonSize*p.zoom
        result[i]={x=p.layoutX+v.col*pitch,y=p.layoutY-v.row*pitch,size=v.scale*pitch,
            group=s.group,button=v.entry.button,command=v.entry.command,hidden=v.hidden}
    end
    return result
end
local function verify(before,affected,id,dx,dy,factor,left,top)
    local now=geometry()
    for i,b in ipairs(before) do
        local a=now[i]
        assert(a.button==b.button and a.command==b.command and a.hidden==b.hidden)
        if affected and affected[i] then
            assert(a.group==id);near(a.size,b.size*factor)
            near(a.x,left+dx+(b.x-left)*factor);near(a.y,top+dy+(b.y-top)*factor)
        else
            assert(a.group==b.group);near(a.x,b.x);near(a.y,b.y);near(a.size,b.size)
        end
    end
end
T.Refresh()
local root=TartarusDeckNativeMouse
T.SaveClusterPlacement(root,-310,225,.9)
UIParent:SetScale(.75)
local initial=slots()
local scope=root.utilityCells.scope
local a,b,c,d=initial[1].command,initial[2].command,initial[3].command,initial[4].command
T.char.utilityPositions={[scope]={[a]={col=-2.5,row=-1.2},[b]={col=-1.5,row=-1.2},
    [c]={col=4,row=2.1},[d]={col=4,row=3.1}}}
T.char.buttonEdits={["wow/NativeMouse/slots"]={[b]={scale=1.5}}}
for i=5,12 do T.char.buttonEdits["wow/NativeMouse/slots"][initial[i].command]={hidden=true} end
T.Refresh()
local before=geometry()
local sets=T.MouseArrangeSets(root)
assert(#sets==2 and #sets[1]==2 and #sets[2]==2)
assert(not T.BeginMousePull(slots()[5].view))
local gesture=assert(T.BeginMouseComponent(root,sets[1]))
near(gesture.left,before[1].x);near(gesture.top,before[1].y)
near(gesture.width,2.5*T.buttonSize*root.zoom);near(gesture.height,1.5*T.buttonSize*root.zoom)
assert(not T.CommitMouseComponent(gesture,0,0,1) and not T.char.mouseGroups)
local dx,dy,f=T.ClampMouseComponent(gesture,3000,3000,4)
near(f,2/.9);near(gesture.left+dx+gesture.width*f,UIParent:GetWidth()/2);near(gesture.top+dy,UIParent:GetHeight()/2)
local ok,id=T.CommitMouseComponent(gesture,19,12,1.25)
assert(ok and id==1)
verify(before,{true,true},id,19,12,1.25,gesture.left,gesture.top)
T.Refresh();verify(before,{true,true},id,19,12,1.25,gesture.left,gesture.top)
assert(not T.CommitMouseComponent(gesture,42,42,1)) -- Stale grip / id.
local undo=T.char.autoArrangeUndo
T.char.layout="dynamic";assert(not T.UndoAutoArrange() and T.char.autoArrangeUndo==undo);T.char.layout="native"
T.char.mouseColumns=6;assert(not T.UndoAutoArrange());T.char.mouseColumns=4
T.char.currentLayout="Different deck";assert(not T.UndoAutoArrange());T.char.currentLayout=nil
assert(T.UndoAutoArrange() and not T.char.mouseGroups);verify(before)
assert(not T.char.autoArrangeUndo)
-- Slot 1 occupies slot 2's original home. Pulling 1 out must not cause the
-- fallback grid solver to jump 2 back to the newly vacant cell.
local prior=T.char.utilityPositions[scope]
local col,row=T.MouseSlot(2,T.char.mouseColumns)
T.char.utilityPositions[scope]={[a]={col=col,row=row}}
T.Refresh()
local collision=geometry()
local pull=assert(T.BeginMousePull(slots()[1].view))
ok,id=T.CommitMouseComponent(pull,-17,8);assert(ok)
verify(collision,{true},id,-17,8,1,pull.left,pull.top)
assert(T.UndoAutoArrange());verify(collision)
T.char.utilityPositions[scope]=prior;T.Refresh()
-- An explicitly named, disconnected group is one outline, including its gap;
-- with negative offsets the outline and its resize pivot match actual buttons.
ok,id=T.AssignMouseGroup(T.MouseGroupRoster(),{[a]=true,[b]=true,[d]=true},"new","Actions");assert(ok)
local panel=slots()[1].view.panel
T.MoveUtilityButton(panel.utilityCells,a,-1.2,-.3)
local ss=slots()
local left,top,w,h=T.MouseGroupBounds(panel)
local function checkBounds()
    local items=T.MouseArrangeSets(panel)
    assert(#items==1 and #items[1]==3)
    local l,t,r,bm
    for _,v in ipairs(items[1]) do
        l=math.min(l or v.col,v.col);t=math.min(t or v.row,v.row)
        r=math.max(r or v.col,v.col+v.scale);bm=math.max(bm or v.row,v.row+v.scale)
    end
    near(left,l*T.buttonSize);near(top,t*T.buttonSize);near(w,(r-l)*T.buttonSize);near(h,(bm-t)*T.buttonSize)
    local handle=CreateFrame("Frame",nil,panel)
    assert(T.AnchorUtilityHandle(panel,handle))
    local anchor=panel.utilityHandleAnchor
    local _,_,_,ax,ay=anchor:GetPoint(1)
    near(ax,left);near(ay,-top);near(anchor:GetWidth(),w);near(anchor:GetHeight(),h)
end
checkBounds()
local orig=geometry()
gesture=assert(T.BeginMousePull(ss[1].view))
-- A different layout with the same preset and shape cannot complete this drag.
local origAnchors=T.char.clusterLayout;T.char.clusterLayout={}
assert(not T.CommitMouseComponent(gesture,62,12));T.char.clusterLayout=origAnchors
ok,id=T.CommitMouseComponent(gesture,62,12)
assert(ok and id==2 and T.MouseGroupRoster().groups[1].name=="Actions")
verify(orig,{true},id,62,12,1,gesture.left,gesture.top)
assert(T.BeginMousePull(slots()[1].view).whole) -- Independent but still eligible to join another panel.
local new=slots()[1].view.panel
local placement=T.char.clusterLayout[new.clusterKey]
placement.x=placement.x+3;assert(not T.UndoAutoArrange());placement.x=placement.x-3
assert(T.UndoAutoArrange());verify(orig);assert(not T.MouseGroupRoster().groups[id])
local old=InCombatLockdown
gesture=assert(T.BeginMousePull(slots()[2].view))
InCombatLockdown=function() return true end
assert(not T.CommitMouseComponent(gesture,50,0));InCombatLockdown=old
-- A distant hidden member cannot shrink the visible pair, even when the
-- group's actual frame origin is outside the screen at its top-right edge.
T.EditButtonView(slots()[4].view,"hidden",true)
T.MoveUtilityButton(panel.utilityCells,d,55,-31)
T.SaveClusterPlacement(panel,4000,4000,1.5)
T.Refresh()
local edge=geometry()
near(panel.zoom,1.5)
near(math.max(edge[1].x+edge[1].size,edge[2].x+edge[2].size),UIParent:GetWidth()/2)
near(math.max(edge[1].y,edge[2].y),UIParent:GetHeight()/2)
assert(edge[4].hidden and not T.BeginMousePull(slots()[4].view))
local occupied=T.Slot(a)
C_ActionBar.HasAction=function(slot) return slot==occupied end
T.char.hideUnused=true;T.Refresh()
local boundsLeft,boundsTop,width,height=T.ClusterExtents(panel)
local visible=slots()[1].view
near(width,visible.scale*T.buttonSize);near(height,width)
near(boundsLeft,visible.col*T.buttonSize);near(boundsTop,visible.row*T.buttonSize)
assert(#T.MouseArrangeSets(panel)[1]==1 and not T.BeginMousePull(slots()[2].view))
assert(not T.nativeIssue)
print("Mouse group bounds, subset scaling, independent detach, persistent placement and scoped Undo passed.")
