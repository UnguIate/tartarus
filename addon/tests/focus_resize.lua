local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local T=scene:Load()
local function state(panel)
    assert(panel and panel.zoom)
    return {x=panel.layoutX,y=panel.layoutY,scale=panel.zoom}
end
local function near(actual,expected)
    assert(math.abs(actual-expected)<.001,tostring(actual).." vs "..tostring(expected))
end
local function same(panel,old)
    near(panel.layoutX,old.x);near(panel.layoutY,old.y);near(panel.zoom,old.scale)
end
local p=T.db.wow
p.pad,p.thumbPanel=true,true
p.watches={Shift={[2]=true,[3]=true},Ctrl={[5]=true}}
T.char.stickCircle="both"
T.InitPanelModes(T.char);T.SetLayout("focus")
T.char.dynamic.mode,T.char.dynamic.static="split","Alt"
T.Refresh()
local main=TartarusDeckNativeDynamic
local companion=TartarusDeckNativeStatic
local pad=TartarusDeckNativeDynamicPad
local mouse=TartarusDeckNativeMouse
local thumb=TartarusDeckThumbButtons
local compass=TartarusDeckStickCompass
local a,b=TartarusDeckWatchwowShift2,TartarusDeckWatchwowShift3
assert(T.IsArrangementKeypad(main) and T.IsArrangementKeypad(companion))
for _,pnl in ipairs({pad,mouse,thumb,compass,a}) do assert(not T.IsArrangementKeypad(pnl)) end
local roster=assert(T.MouseGroupRoster())
assert(T.AssignMouseGroup(roster,{[roster.slots[1].command]=true,[roster.slots[2].command]=true},"new","Wheel row"))
local detached
for _,pnl in T.EachCluster() do if pnl.utilityCells and pnl.utilityCells.mouseGroup then detached=pnl end end
assert(detached and detached:IsVisible() and not T.IsArrangementKeypad(detached))
local stationary={}
for _,pnl in ipairs({companion,pad,mouse,detached,thumb,compass,a,b}) do stationary[pnl]=state(pnl) end
local function geometry(button)
    local panel=button.panel
    return {x=panel.layoutX+button.col*T.buttonSize*panel.zoom,y=panel.layoutY-button.row*T.buttonSize*panel.zoom,
        scale=button.scale*panel.zoom}
end
local slot,point=detached.buttonViews[1]
point=geometry(slot)
local original=state(main)
local cursorX,cursorY,down=0,0,false
function GetCursorPosition() return cursorX,cursorY end
function IsMouseButtonDown() return down end
local function drag(pnl,x,y)
    local handle=pnl.handle
    assert(handle:IsVisible())
    cursorX,cursorY,down=120,160,true
    handle.scripts.OnMouseDown(handle,"LeftButton")
    local scale=UIParent:GetEffectiveScale()
    cursorX,cursorY=cursorX+(x-pnl.layoutX)*scale,cursorY+(y-pnl.layoutY)*scale
    handle.parent.scripts.OnUpdate(handle.parent)
    down=false;handle.scripts.OnMouseUp(handle,"LeftButton")
end
T.ToggleArrangement()
drag(main,main.layoutX+81,main.layoutY+65)
T.Refresh()
for pnl,old in pairs(stationary) do same(pnl,old) end
local now=geometry(detached.buttonViews[1]);near(now.x,point.x);near(now.y,point.y);near(now.scale,point.scale)
assert(T.char.clusterLayout.WatchParkingwow and T.char.autoArrangeUndo.WatchParkingwow.before==false)
assert(not T.char.clusterLayout[a.clusterKey] and not T.char.clusterLayout[b.clusterKey] and not a.watchGroup and not b.watchGroup)
T.UndoAutoArrange();same(main,original);assert(not T.char.clusterLayout.WatchParkingwow)
T.char.linkPanelSizes=true
main.handle.scripts.OnMouseWheel(main.handle,1)
T.Refresh()
assert(main.zoom>original.scale);near(companion.zoom/stationary[companion].scale,main.zoom/original.scale)
near(companion.layoutX,stationary[companion].x);near(companion.layoutY,stationary[companion].y)
for pnl,old in pairs(stationary) do if pnl~=companion then same(pnl,old) end end
assert(T.char.autoArrangeUndo.WatchParkingwow.before==false and not a.watchGroup)
T.UndoAutoArrange();same(main,original);same(companion,stationary[companion]);assert(not T.char.clusterLayout.WatchParkingwow)
T.char.linkPanelSizes=nil
-- Explicit packing may move both keypads. Detached mouse groups and other utilities stay fixed.
T.SaveClusterPlacement(companion,main.layoutX+268,main.layoutY+7,.65)
local oldMain,oldSide=state(main),state(companion)
local visible={}
for _,pnl in T.EachCluster() do visible[#visible+1]=pnl end
T.AutoArrangePanels(visible,false)
near(main.zoom,companion.zoom)
for pnl,old in pairs(stationary) do if pnl~=companion then same(pnl,old) end end
assert(not a.watchGroup and not b.watchGroup)
T.UndoAutoArrange();same(main,oldMain);same(companion,oldSide)
assert(not T.char.clusterLayout.WatchParkingwow)
-- With custom native zones, manual keypad edits can intersect an unsaved neighbour.
-- Keep that neighbour at its displayed position, leaving unrelated automatic defaults unset.
T.SetLayout("native")
assert(T.EditZone(1,"name","Front"))
local base,shift=TartarusDeckNativeBase,TartarusDeckNativeShift
local oldShift=state(shift)
local before={}
for _,pnl in T.EachCluster() do
    if pnl:IsVisible() and pnl.zoom then before[pnl]=state(pnl) end
end
drag(base,shift.layoutX,shift.layoutY);T.Refresh()
same(shift,oldShift)
for pnl,old in pairs(before) do if pnl~=base then same(pnl,old) end end
assert(not T.char.clusterLayout.NativeAlt and not T.char.clusterLayout.NativeCtrl)
assert(T.char.autoArrangeUndo.NativeShift and T.char.clusterLayout.NativeShift)
T.UndoAutoArrange();assert(not T.char.clusterLayout.NativeShift)
for pnl,old in pairs(before) do same(pnl,old) end
print("Focus resize and keypad packing preserve pin parking, thumb, D-pad, compass and detached mouse anchors; native neighbour stability passed.")
