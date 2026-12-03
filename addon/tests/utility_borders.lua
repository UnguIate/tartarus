-- All-panels borders follow the actual Mouse / Other button geometry, including
-- existing unsplit layouts whose buttons have left their original grid entirely.
local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local T=scene:Load()
local function near(a,b) assert(math.abs(a-b)<0.000001,tostring(a).." vs "..tostring(b)) end
local function bounds(panel)
    local result={}
    for _,host in ipairs(panel.utilityBorderHosts or {}) do
        if host:IsVisible() and host.border:IsVisible() then
            local pos,parent,anchor,x,y=host:GetPoint(1)
            assert(pos=="TOPLEFT" and parent==panel and anchor=="TOPLEFT")
            result[#result+1]={left=x/T.buttonSize,top=-y/T.buttonSize,w=host:GetWidth()/T.buttonSize,h=host:GetHeight()/T.buttonSize,host=host}
        end
    end
    return result
end
local function box(v,l,t,w,h)
    assert(v); near(v.left,l);near(v.top,t);near(v.w,w);near(v.h,h)
end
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
local a=bounds(mouse);assert(#a==2);box(a[1],8.4,5.73,2,1.02);box(a[2],18.3,6.74,1.3,2.3)
local o=bounds(other);assert(#o==1);box(o[1],8.12425,10.26703,1,1)
local firstHost,otherHost=a[1].host,o[1].host
local held,cx,cy=false,0,0
function IsMouseButtonDown() return held end
function GetCursorPosition() return cx,cy end
T.SaveClusterPlacement(mouse,-400,200,1)
T.SaveClusterPlacement(other,-225,200,1)
T.char.snapPanels=false
T.ToggleArrangement()
local sets=mouse.mouseArrangeOutlines
assert(sets[1]:IsVisible() and sets[2]:IsVisible() and not mouse.handle:IsVisible())
-- The two play-mode border hosts keep their different bounds while arranging.
local arranged=bounds(mouse);box(arranged[1],8.4,5.73,2,1.02);box(arranged[2],18.3,6.74,1.3,2.3)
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
-- Resizing the panel keeps non-unit screen strokes and local coordinates attached.
T.SaveClusterPlacement(mouse,-180,210,1.32)
T.RefreshClusterBorders()
a=bounds(mouse);assert(a[1].host==firstHost);box(a[1],8.4,5.73,2,1.02)
assert(bounds(other)[1].host==otherHost)
T.SetPanelBorderMode("off")
assert(#bounds(mouse)==0 and #bounds(other)==0)
T.SetPanelBorderMode("all")
local slot=T.Slot(first.command)
C_ActionBar.HasAction=function(n) return n==slot end
T.char.hideUnused=true;T.Refresh()
a=bounds(mouse); assert(#a==1);box(a[1],8.4,5.75,1,1);assert(#bounds(other)==0)
-- Slot/page changes and dragging a spell reveal and retire only the relevant cosmetic frames.
T.RevealEmptySlots(true);assert(#bounds(mouse)==2 and #bounds(other)==1)
T.RevealEmptySlots(false);assert(#bounds(mouse)==1 and #bounds(other)==0)
slot=T.Slot(other.utilityCells[1].command);T.RefreshButtonVisibility()
assert(#bounds(mouse)==0 and #bounds(other)==1 and bounds(other)[1].host==otherHost)
T.EditButtonView(other.buttonViews[1],"hidden",true);assert(#bounds(other)==0)
assert(not T.nativeIssue)
print("Legacy scattered Mouse and displaced Other slots use individual connected bounds, scaling and live visibility.")

