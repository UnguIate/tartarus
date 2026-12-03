local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local T=scene:Load()
T.InitPanelModes(T.char)
T.Refresh()
local base,shift,ctrl,alt=TartarusDeckNativeBase,TartarusDeckNativeShift,TartarusDeckNativeCtrl,TartarusDeckNativeAlt
local keypads={base,shift,ctrl,alt}
local function near(a,b) assert(math.abs(a-b)<.00001,tostring(a).." vs "..tostring(b)) end
for i,p in ipairs(keypads) do T.SaveClusterPlacement(p,-480+170*i,120-i*6,.6+.05*i) end
T.char.clusterLayout.NativeBase.custom="preserve"
T.ToggleArrangement()
local corner
for _,frame in ipairs(scene.nodes) do
    if frame.kind=="Button" and frame.parent==base.handle then corner=frame;break end
end
assert(corner)
local mouseX,mouseY,held=120,120,true
function GetCursorPosition() return mouseX,mouseY end
function IsMouseButtonDown() return held end
UIParent:SetScale(.73)
T.char.linkPanelSizes=true
-- Shift reaches its own limit first. The other keypads keep their proportions.
shift.maxZoom=.77
local prior={}
for _,p in ipairs(keypads) do prior[p]=T.CopyPanelPlacement(T.char.clusterLayout[p.clusterKey]) end
corner.scripts.OnMouseDown(corner,"LeftButton")
local function apply(delta)
    mouseX=120+UIParent:GetEffectiveScale()*base:GetWidth()*delta
    mouseY=120-UIParent:GetEffectiveScale()*base:GetHeight()*delta
    TartarusDeckArrange.scripts.OnUpdate(TartarusDeckArrange)
end
local function at(factor)
    for _,p in ipairs(keypads) do
        near(p.layoutX,prior[p].x);near(p.layoutY,prior[p].y);near(p.zoom,prior[p].scale*factor)
    end
end
apply(.4);at(shift.maxZoom/prior[shift].scale)
apply(.015);at(1+.015/prior[base].scale)
held=false;corner.scripts.OnMouseUp(corner,"LeftButton")
assert(T.char.autoArrangeUndo.NativeBase.before.custom=="preserve")
local undo=T.char.autoArrangeUndo
-- Clicking a grip without moving it preserves the last useful undo.
held=true;corner.scripts.OnMouseDown(corner,"LeftButton")
held=false;corner.scripts.OnMouseUp(corner,"LeftButton")
assert(T.char.autoArrangeUndo==undo)
-- A later edit to a layout record must survive undo of an earlier gesture.
T.char.clusterLayout.NativeCtrl.custom="later"
T.UndoAutoArrange()
for _,p in ipairs({base,shift,alt}) do near(p.zoom,prior[p].scale) end
assert(T.char.clusterLayout.NativeBase.custom=="preserve" and T.char.clusterLayout.NativeCtrl.custom=="later")
near(ctrl.zoom,prior[ctrl].scale*(1+.015/prior[base].scale))
-- Multiple wheel notches are one undoable edit. Starting against an edge,
-- reversing the wheel should recover the original anchored position.
local now=100
function GetTime() return now end
local w,h=UIParent:GetWidth()/2,UIParent:GetHeight()/2
T.char.linkPanelSizes=nil
T.SaveClusterPlacement(base,w-base:GetWidth(),-h+base:GetHeight(),1)
local edge=T.CopyPanelPlacement(T.char.clusterLayout.NativeBase)
local function scroll(delta)
    now=now+.06
    base.handle.scripts.OnMouseWheel(base.handle,delta)
end
scroll(1);scroll(1);scroll(1);near(base.zoom,1.15)
assert(base.layoutX<edge.x)
T.UndoAutoArrange();near(base.layoutX,edge.x);near(base.layoutY,edge.y);near(base.zoom,1)
scroll(1);scroll(1);scroll(-1);scroll(-1)
near(base.layoutX,edge.x);near(base.layoutY,edge.y);near(base.zoom,1)
assert(not T.char.autoArrangeUndo)
print("Linked grips share limits, reverse without drift and preserve independent placement edits.")
