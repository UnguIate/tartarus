-- All zones applies to keypad/bar zones only, whatever the shape of nearby utilities.
local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local T=scene:Load()
local function near(a,b) assert(math.abs(a-b)<0.000001,tostring(a).." vs "..tostring(b)) end
local function noRim(panel)
    assert(not panel.zonePanel and not panel.border and not panel.cleanLine and not panel.restingLine)
    assert(not panel.utilityBorderHosts and panel.borderReserve==0)
end
T.db.wow.thumbPanel=true
T.db.wow.binds.Base[2]="TOGGLEWORLDMAP"
T.Refresh()
local mouse,other=TartarusDeckNativeMouse,TartarusDeckNativeOther
assert(#other.utilityCells==1)
local first,second,third,fourth=mouse.utilityCells[1],mouse.utilityCells[2],mouse.utilityCells[3],mouse.utilityCells[4]
local source=mouse.utilityCells.scope
local ms,os={},{}
T.char.utilityPositions={[source]=ms,[other.utilityCells.scope]=os}
ms[first.command],ms[second.command]={col=8.4,row=5.75},{col=9.4,row=5.73}
ms[third.command],ms[fourth.command]={col=18.3,row=6.74},{col=18.3,row=7.74}
os[other.utilityCells[1].command]={col=8.12425,row=10.26703}
local edits={[fourth.command]={scale=1.3}}
for i=5,12 do edits[mouse.utilityCells[i].command]={hidden=true} end
T.char.buttonEdits={["wow/NativeMouse/slots"]=edits}
T.SetPanelBorderMode("all")
noRim(mouse);noRim(other);noRim(TartarusDeckThumbButtons)
assert(TartarusDeckNativeBase.border:IsShown() and TartarusDeckNativeShift.border:IsShown())
local held,cx,cy=false,0,0
function IsMouseButtonDown() return held end
function GetCursorPosition() return cx,cy end
T.SaveClusterPlacement(mouse,-400,200,1)
T.SaveClusterPlacement(other,-225,200,1)
T.char.snapPanels=false
T.ToggleArrangement()
local sets=mouse.mouseArrangeOutlines
assert(sets[1]:IsVisible() and sets[2]:IsVisible() and not mouse.handle:IsVisible())
noRim(mouse);noRim(other)
local function otherAnchor()
    assert(other.handle:IsVisible() and other.handle.all==other.utilityHandleAnchor)
    local _,parent,_,x,y=other.utilityHandleAnchor:GetPoint(1)
    assert(parent==other);near(x,8.12425*T.buttonSize);near(-y,10.26703*T.buttonSize)
end
otherAnchor()
local left,top=other.layoutX,other.layoutY
held=true; other.handle.scripts.OnMouseDown(other.handle,"LeftButton");cx,cy=cx+13,cy-9
held=false;other.handle.scripts.OnMouseUp(other.handle,"LeftButton")
near(other.layoutX,left+13);near(other.layoutY,top-9);otherAnchor()
T.CloseArrangement()
-- Moving, shrinking, revealing empty slots or changing pages never adds a rim.
T.SaveClusterPlacement(mouse,-180,210,1.32)
T.RefreshClusterBorders()
noRim(mouse);noRim(other)
local slot=T.Slot(first.command)
C_ActionBar.HasAction=function(n) return n==slot end
T.char.hideUnused=true;T.Refresh()
noRim(mouse);noRim(other)
T.RevealEmptySlots(true);noRim(mouse);noRim(other)
T.RevealEmptySlots(false);noRim(mouse);noRim(other)
slot=T.Slot(other.utilityCells[1].command);T.RefreshButtonVisibility()
T.EditButtonView(other.buttonViews[1],"hidden",true)
T.SetCleanMode(true)
T.SetPanelBorderMode("all")
noRim(mouse);noRim(other);noRim(TartarusDeckThumbButtons)
assert(not T.nativeIssue)
print("No utility or thumb borders, including displaced slots, hidden actions and independent arrange handles.")
