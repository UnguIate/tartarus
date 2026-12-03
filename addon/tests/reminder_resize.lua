local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local T=scene:Load()
local combat=false
function InCombatLockdown() return combat end
C_ActionBar.GetActionTexture=function(slot) return 80000+slot end
C_ActionBar.HasAction=function() return true end
UIParent:SetScale(0.8)
T.InitPanelModes(T.char)
T.SetLayout("focus")
local preset=T.db.wow
for _,entry in ipairs({{2,"Shift"},{3,"Shift"},{4,"Ctrl"},{5,"Alt"},{6,"Shift"}}) do
    T.ToggleWatch(preset,unpack(entry))
end
local a,b,c,d=TartarusDeckWatchwowShift2,TartarusDeckWatchwowShift3,TartarusDeckWatchwowCtrl4,TartarusDeckWatchwowAlt5
local parked=TartarusDeckWatchwowShift6
local saved=T.char.clusterLayout
local function near(actual,expected)
    assert(math.abs(actual-expected)<0.00001,tostring(actual).." vs "..expected)
end
local function at(p,x,y,z)
    near(p.layoutX,x); near(p.layoutY,y); near(p.zoom,z)
    near(saved[p.clusterKey].x,x); near(saved[p.clusterKey].y,y); near(saved[p.clusterKey].scale,z)
end
T.SaveClusterPlacement(a,0,120,1)
T.SaveClusterPlacement(b,38,120,0.75)
T.SaveClusterPlacement(c,0,82,1.25)
T.SaveClusterPlacement(d,260,20,1)
T.RebuildWatchGroups()
assert(a.watchGroup and a.watchGroup==b.watchGroup and a.watchGroup==c.watchGroup)
assert(not d.watchGroup and not parked.watchGroup)

-- Exercise the actual arrangement handles, including Undo and combat ending
-- an unfinished drag. Every touched placement and legacy membership is restored.
T.ToggleArrangement()
local shift=false
function IsShiftKeyDown() return shift end
local function bounds(panel)
    local outline=assert(panel.watchGroup and panel.watchGroup.arrangeOutline,"missing shared reminder outline")
    assert(outline:IsVisible() and outline:GetParent()==TartarusDeckArrange)
    assert(not outline:IsMouseClickEnabled(),"the vacant cells must stay click-through")
    local grip=assert(outline.corner)
    assert(grip:IsVisible() and grip:IsMouseClickEnabled())
    local gripPoint,relative,relativePoint=grip:GetPoint(1)
    assert(gripPoint=="BOTTOMRIGHT" and relative==outline and relativePoint=="BOTTOMRIGHT")
    local point,anchor,anchorPoint,left,top=outline:GetPoint(1)
    assert(point=="TOPLEFT" and anchor==UIParent and anchorPoint=="CENTER")
    near(outline:GetEffectiveScale(),UIParent:GetEffectiveScale())
    return outline,left,top,outline:GetWidth(),outline:GetHeight()
end
local function groupBox(left,top,width,height)
    local outline,x,y,w,h=bounds(a)
    near(x,left);near(y,top);near(w,width);near(h,height)
    for _,p in ipairs(a.watchGroup) do
        assert(p.watchGroup.arrangeOutline==outline and p.handle:IsVisible() and not p.handle.corner:IsVisible())
    end
    assert(d.handle.corner:IsVisible() and parked.handle.corner:IsVisible())
    return outline
end
-- The lower-right corner of this uneven L is vacant. The outline exists at rest,
-- even before anybody hovers a reminder, and exposes one grip at the actual bounds.
local outline=groupBox(0,120,66.5,85.5)
-- Two independent groups get exactly one grip each. Disbanding either retires
-- the spare outline without stealing the other group's grip or changing its bounds.
T.SaveClusterPlacement(parked,d.layoutX+38,d.layoutY,1)
T.RebuildWatchGroups()
local other,x2,y2,w2,h2=bounds(d)
assert(d.watchGroup==parked.watchGroup and other~=a.watchGroup.arrangeOutline)
near(x2,260);near(y2,20);near(w2,76);near(h2,38)
assert(not d.handle.corner:IsVisible() and not parked.handle.corner:IsVisible())
local first=a.watchGroup.arrangeOutline
saved[parked.clusterKey]=nil
T.Refresh()
assert(not d.watchGroup and not parked.watchGroup and (not first:IsVisible() or not other:IsVisible()))
outline=groupBox(0,120,66.5,85.5)
b:Hide()
assert(not outline:IsVisible() and a.handle.corner:IsVisible())
b:Show()
outline=groupBox(0,120,66.5,85.5)
T.char.dragReminderGroups=false;T.Refresh()
assert(not outline:IsVisible())
for _,p in ipairs({a,b,c}) do assert(p.handle.corner:IsVisible()) end
T.char.dragReminderGroups=true;T.Refresh()
groupBox(0,120,66.5,85.5)
local cursorX,cursorY,down
function GetCursorPosition() return cursorX,cursorY end
function IsMouseButtonDown() return down end
local function start(handle,dx,dy,screenX,screenY)
    local host=a.handle.parent
    cursorX,cursorY,down=screenX or 100,screenY or 300,true
    handle.scripts.OnMouseDown(handle,"LeftButton")
    local scale=UIParent:GetEffectiveScale()
    cursorX,cursorY=cursorX+dx*scale,cursorY+dy*scale
    host.scripts.OnUpdate(host)
    return host
end
local function release(handle)
    down=false
    handle.scripts.OnMouseUp(handle,"LeftButton")
end
local function original()
    at(a,0,120,1); at(b,38,120,.75); at(c,0,82,1.25); at(d,260,20,1)
    assert(a.watchGroup and #a.watchGroup==3 and not d.watchGroup)
    for _,p in ipairs({a,b,c,d}) do assert(saved[p.clusterKey].watchGroup==nil) end
    assert(not saved[parked.clusterKey])
end
local function screenPoint(x,y)
    local scale=UIParent:GetEffectiveScale()
    return (UIParent:GetWidth()/2+x)*scale,(UIParent:GetHeight()/2+y)*scale
end
local grip=groupBox(0,120,66.5,85.5).corner
start(grip,66.5*.2,-85.5*.2,screenPoint(66.5,120-85.5))
local _,left,top,width,height=bounds(a)
local gx,gy=screenPoint(left+width,top-height)
near(gx,cursorX);near(gy,cursorY)
release(grip)
at(a,0,120,1.2);at(b,45.6,120,.9);at(c,0,74.4,1.5)
groupBox(0,120,66.5*1.2,85.5*1.2)
T.UndoAutoArrange();original();groupBox(0,120,66.5,85.5)

-- Group drag uses a member's face and leaves the hole unobstructed.
start(b.handle,19,-7);release(b.handle)
at(a,19,113,1);at(b,57,113,.75);at(c,19,75,1.25)
groupBox(19,113,66.5,85.5)
T.UndoAutoArrange();original()
-- A Shift-click is harmless. A real Shift-drag stays detached even if released
-- inside the old snap radius after Shift itself is released.
T.char.snapReminders=true
local beforeUndo=T.char.autoArrangeUndo
shift=true
start(b.handle,0,0);release(b.handle)
assert(T.char.autoArrangeUndo==beforeUndo and a.watchGroup==b.watchGroup)
start(b.handle,.5,-.5);release(b.handle)
assert(T.char.autoArrangeUndo==beforeUndo and a.watchGroup==b.watchGroup)
original()
local host=start(b.handle,18,0)
assert(not b.watchGroup and a.watchGroup==c.watchGroup and #a.watchGroup==2)
shift=false
cursorX=100+2*UIParent:GetEffectiveScale()
host.scripts.OnUpdate(host)
release(b.handle)
at(b,40,120,.75);at(a,0,120,1);at(c,0,82,1.25)
assert(saved[b.clusterKey].watchGroup==false and not b.watchGroup and b.handle.corner:IsVisible())
groupBox(0,120,47.5,85.5)
T.Refresh();assert(not b.watchGroup and a.watchGroup==c.watchGroup)
T.UndoAutoArrange();original();groupBox(0,120,66.5,85.5)
-- The toolbar's button editor has different hit targets and no group decoration.
outline=a.watchGroup.arrangeOutline
T.ArrangeMouseLayout(true)
assert(T.MovingButtons() and not outline:IsVisible())
T.ArrangeMouseLayout(false)
assert(not T.MovingButtons());groupBox(0,120,66.5,85.5)
T.char.snapReminders=false
b.handle.scripts.OnMouseWheel(b.handle,1);near(b.zoom,.8); near(a.zoom,.8/.75)
T.UndoAutoArrange();original()
T.char.snapReminders=true
start(d.handle,38+28.5+1-260,120-20);release(d.handle)
assert(#a.watchGroup==4 and d.watchGroup==a.watchGroup)
T.UndoAutoArrange();original()
T.char.snapReminders=false
outline=a.watchGroup.arrangeOutline
host=start(a.handle,24,-12)
at(a,24,108,1); at(b,62,108,.75); at(c,24,70,1.25)
combat=true
host.scripts.OnUpdate(host)
assert(not T.ArrangingPanels() and not host.scripts.OnUpdate and not outline:IsVisible())
T.UndoAutoArrange();at(a,24,108,1)
combat,down=false,false
T.UndoAutoArrange();original()
-- No tile occupies the group's lower-right corner. The real grip drives the
-- resize along its own diagonal while the group upper-left stays stationary.
local drag=T.BeginWatchDrag(c)
local w,h=c.layoutX+c:GetWidth()*c.zoom-drag.left,-c.layoutY+c:GetHeight()*c.zoom-drag.top
assert(T.ResizeWatchDrag(drag,w*.25,h*.25,"BOTTOMRIGHT"))
assert(not T.ResizeWatchDrag(drag,w*.25,h*.25,"BOTTOMRIGHT"))
at(a,0,120,1.25); at(b,47.5,120,.9375); at(c,0,72.5,1.5625); at(d,260,20,1)
assert(saved[a.clusterKey].watchGroup and saved[a.clusterKey].watchGroup==saved[c.clusterKey].watchGroup)
T.RebuildWatchGroups()
assert(T.ScaleWatchByWheel(a,1))
at(a,0,120,1.3); at(b,38*1.3,120,.75*1.3); at(c,0,120-38*1.3,1.25*1.3)
T.Refresh()
assert(a.watchGroup and #a.watchGroup==3 and a.watchGroup==b.watchGroup and a.watchGroup==c.watchGroup)
assert(not saved[parked.clusterKey] and not parked.watchGroup)
-- A wheel step stops uniformly at the first member's zoom limit.
for i=1,10 do T.ScaleWatchByWheel(a,1) end
at(a,0,120,1.6); at(b,38*1.6,120,1.2); at(c,0,120-38*1.6,2)
assert(not T.ScaleWatchByWheel(b,1))
drag=T.BeginWatchDrag(b)
w,h=drag.right-drag.left,drag.bottom-drag.top
local bx,by=b.layoutX,b.layoutY
local dx,dy=(drag.right-bx)*.25,(drag.bottom+by)*.25
assert(T.ResizeWatchDrag(drag,dx,dy,"TOPLEFT"))
near(b.layoutX,bx+dx); near(b.layoutY,by-dy)
near(a.layoutX,w*.25); near(a.layoutY,120-h*.25)
near(b.layoutX+38*b.zoom,drag.right); near(c.layoutY-38*c.zoom,-drag.bottom)
T.RebuildWatchGroups()
-- Move the group against the right screen edge; enlarging cannot crush
-- the spaces between its members or slide the fixed pivot along the edge.
drag=T.BeginWatchDrag(a)
T.MoveWatchDrag(drag,10000,10,true); T.RebuildWatchGroups()
near(b.layoutX+38*b.zoom,UIParent:GetWidth()/2)
local x,y=a.layoutX,a.layoutY
assert(not T.ScaleWatchByWheel(b,1))
at(a,x,y,1.2); at(b,x+38*1.2,y,.9); at(c,x,y-38*1.2,1.5)
-- A loose neighbour can sit flush against the group and stay independent
-- over a refresh and the next group move with snapping disabled.
T.char.snapReminders=false
T.MoveWatchDrag(T.BeginWatchDrag(d),x-38-d.layoutX,d.layoutY-y,true)
T.RebuildWatchGroups(); assert(not d.watchGroup and saved[d.clusterKey].watchGroup==false)
T.Refresh(); assert(not d.watchGroup and #a.watchGroup==3)
drag=T.BeginWatchDrag(b); T.MoveWatchDrag(drag,-140,0,true); T.RebuildWatchGroups()
at(d,x-38,y,1)
-- Individual resize preserves the neighbours and detaches the edited pin
-- even if its new left edge still touches the original group.
local ax,ay=a.layoutX,a.layoutY
T.char.dragReminderGroups=false
assert(T.ScaleWatchByWheel(b,-1))
at(a,ax,ay,1.2); at(c,ax,ay-45.6,1.5); at(b,ax+45.6,ay,.85)
assert(not b.watchGroup and a.watchGroup==c.watchGroup and #a.watchGroup==2)
T.Refresh()
assert(not b.watchGroup and not d.watchGroup and not saved[parked.clusterKey])
combat=true
assert(not T.ScaleWatchByWheel(a,1))
assert(not T.ResizeWatchDrag(T.BeginWatchDrag(a),10,10,"BOTTOMRIGHT"))
assert(not T.MoveWatchDrag(T.BeginWatchDrag(a),10,10,true))
-- A tolerated subpixel seam in a tiny legacy group scales with its members.
-- An already-flush loose pin can also be enrolled with a small snap gesture.
combat=false
T.char.dragReminderGroups=true
T.SaveClusterPlacement(a,-220,80,.5); T.SaveClusterPlacement(b,-200.35,80,.5)
saved[a.clusterKey].watchGroup=nil; saved[b.clusterKey].watchGroup=nil
T.RebuildWatchGroups(); assert(a.watchGroup and a.watchGroup==b.watchGroup)
assert(T.ScaleWatchByWheel(a,30))
T.Refresh(); assert(a.watchGroup and a.watchGroup==b.watchGroup)
T.char.dragReminderGroups=false
T.MoveWatchDrag(T.BeginWatchDrag(b),a.layoutX+76-b.layoutX,0,true)
T.RebuildWatchGroups(); assert(not a.watchGroup and not b.watchGroup)
local flush=b.layoutX
T.char.snapReminders=true
T.MoveWatchDrag(T.BeginWatchDrag(b),.4,0,true); T.RebuildWatchGroups()
near(b.layoutX,flush); assert(a.watchGroup and a.watchGroup==b.watchGroup)
-- At minimum zoom, a shared grip covers much of the bottom-right member.
-- Shift-drag anywhere over that member still pulls out the intended pin.
T.char.dragReminderGroups=true
T.SaveClusterPlacement(a,-220,80,.5);T.SaveClusterPlacement(b,-201,80,.5)
saved[a.clusterKey].watchGroup=nil;saved[b.clusterKey].watchGroup=nil
T.RebuildWatchGroups()
if not T.ArrangingPanels() then T.ToggleArrangement() end
local smallGrip=assert(a.watchGroup.arrangeOutline).corner
shift=true
start(smallGrip,14,0,screenPoint(-184,63));release(smallGrip)
shift=false
at(a,-220,80,.5);at(b,-187,80,.5)
assert(not a.watchGroup and not b.watchGroup)
T.UndoAutoArrange()
at(a,-220,80,.5);at(b,-201,80,.5);assert(a.watchGroup==b.watchGroup and a.watchGroup.arrangeOutline)
print("Grouped reminder corner and wheel sizing, old saves, independent pins and edge limits passed.")
