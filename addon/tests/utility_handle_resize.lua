local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local T=scene:Load()
T.db.wow.binds.Base[2]="TOGGLEWORLDMAP"
T.Refresh()
local other=TartarusDeckNativeOther
local list=other.utilityCells
T.char.utilityPositions={[list.scope]={[list[1].command]={col=5.35,row=4.8}}}
T.char.linkPanelSizes=nil
UIParent:SetScale(.73)
T.Refresh()
T.SaveClusterPlacement(other,-310,288,.95)
T.ToggleArrangement()
local handle,anchor=other.handle,other.utilityHandleAnchor
assert(handle.all==anchor and handle:IsVisible())
local function near(a,b) assert(math.abs(a-b)<.00001,tostring(a).." vs "..tostring(b)) end
local function rectangle()
    local _,parent,_,ox,oy=anchor:GetPoint(1)
    assert(parent==other)
    return other.layoutX+ox*other.zoom,other.layoutY+oy*other.zoom,
        anchor:GetWidth()*other.zoom,anchor:GetHeight()*other.zoom
end
local left,top=rectangle()
handle.scripts.OnMouseWheel(handle,1)
local x,y=rectangle()
near(left,x);near(top,y);near(other.zoom,1)
local corner
for _,n in ipairs(scene.nodes) do if n.kind=="Button" and n.parent==handle then corner=n;break end end
assert(corner)
local cx,cy,held=0,0,true
function GetCursorPosition() return cx,cy end
function IsMouseButtonDown() return held end
corner.scripts.OnMouseDown(corner,"LeftButton")
local sw,sh=anchor:GetWidth(),anchor:GetHeight()
local delta=.4
cx,cy=sw*delta*UIParent:GetEffectiveScale(),-sh*delta*UIParent:GetEffectiveScale()
TartarusDeckArrange.scripts.OnUpdate(TartarusDeckArrange)
held=false
corner.scripts.OnMouseUp(corner,"LeftButton")
local w,h
x,y,w,h=rectangle();near(left,x);near(top,y);near(w,sw*1.4);near(h,sh*1.4)
T.CloseArrangement();T.Refresh();x,y=rectangle()
near(left,x);near(top,y);near(other.zoom,1.4)
local stored=T.char.utilityPositions[list.scope][list[1].command]
near(stored.col,5.35);near(stored.row,4.8)
print("Resizing the displaced utility handle preserves its screen-space pivot and matches the dragged corner.")

