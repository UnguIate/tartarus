local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local T=scene:Load()
local order={"Shift","Base","Ctrl","Alt"}
local layout=T.char.clusterLayout
for i,id in ipairs(order) do layout["Native"..id]={x=-440+(i-1)*222,y=40,scale=1.1} end
layout.NativeMouseGroupwow_mouse4_1={x=-311,y=82,scale=1}
T.char.panelBorder={mode="all",colour="Gold",activeStyle="Fantasy",width=2}
T.char.borderStyle="Simple"
T.Refresh()
local base,shift=TartarusDeckNativeBase,TartarusDeckNativeShift
local driver
for _,f in ipairs(scene.nodes) do if f.attrs["rule-tdzone"] then driver=f;break end end
local function hold(layer)
    driver:SetAttribute("state-tdzone",layer)
    driver.scripts.OnAttributeChanged(driver,"state-tdzone")
end
local function gap(expected)
    local left,right=layout.NativeShift,layout.NativeBase
    assert(math.abs(right.x-left.x-5*T.buttonSize*left.scale-expected)<.001)
    assert(math.abs(left.x+3*T.buttonSize*left.scale-layout.NativeMouseGroupwow_mouse4_1.x)<.001)
end
hold("Base")
assert(base.border.style=="Fantasy" and shift.border.style=="Simple")
T.SetCleanMode(true)
gap(4)
assert(T.GetPanelBorderMode()=="active" and T.GetBorderWidth("active")==3)
assert(base.cleanLine:IsShown() and not shift.cleanLine:IsShown())
for i=1,3 do assert(base.cleanLine.color[i]==T.accent.Base[i]) end
T.SetPanelBorderMode("all")
T.ChooseBorderColour("active","Violet");T.ChooseBorderColour("resting","Silver")
T.SetBorderWidth("active",5);T.SetBorderWidth("resting",2)
assert(shift.restingLine:IsShown() and not shift.cleanLine:IsShown() and not base.restingLine:IsShown())
assert(base.cleanLine:GetHeight()==5/base.zoom and shift.restingLine:GetHeight()==2/shift.zoom)
for i,v in ipairs({T.LineColour("Violet")}) do assert(base.cleanLine.color[i]==v) end
for i,v in ipairs({T.LineColour("Silver")}) do assert(shift.restingLine.color[i]==v) end
gap(4)

-- Either row can use the top line. Both mixed pairs are prepared before
-- combat so no textures, anchors, geometry or title offsets move on hold.
local combat
function InCombatLockdown() return combat end
for _,role in ipairs({"active","resting"}) do
    T.ChooseBorderArtwork(nil,role,"Fantasy")
    gap(role=="active" and 7 or 8)
    hold("Base")
    local n=#scene.nodes
    local reserve=base.borderReserve
    combat=true
    hold("Shift")
    if role=="active" then
        assert(shift.border:IsShown() and not shift.restingLine:IsShown())
        assert(base.restingLine:IsShown() and not base.border:IsShown())
    else
        assert(shift.cleanLine:IsShown() and not shift.border:IsShown())
        assert(base.border:IsShown() and not base.cleanLine:IsShown())
    end
    assert(#scene.nodes==n and reserve==base.borderReserve)
    combat=false
    T.ChooseBorderArtwork(nil,role,"Line")
    gap(4)
end
T.ChooseBorderArtwork(nil,"resting","Simple")
T.ChooseBorderArtwork(nil,"active","Fantasy")
gap(9)
assert(layout.NativeShift.x==T.char.cleanRow.NativeShift.after.x)
-- A dormant strip keeps its original position when row spacing is updated
-- for another mouse layout. Restore must still find the old strip.
T.char.mouseColumns=6;T.Refresh()
T.SetBorderWidth("resting",3)
assert(T.char.cleanRow.NativeMouseGroupwow_mouse4_1.before.x==-311)
T.SetBorderWidth("resting",2)
T.char.mouseColumns=4;T.Refresh()
T.SetCleanMode(false)
assert(layout.NativeBase.x==-218 and layout.NativeMouseGroupwow_mouse4_1.x==-311)
assert(T.GetActiveZoneColour()=="Gold" and T.GetBorderWidth("active")==2)
T.ChooseBorderArtwork(nil,"active","Line");hold("Base")
assert(base.cleanLine:IsShown() and not base.border:IsShown() and shift.border:IsShown())
T.SetCleanMode(true);gap(9)
assert(T.GetActiveZoneColour()=="Violet" and T.GetBorderWidth("active")==5)
local unchanged=layout.NativeShift.x
layout.NativeBase.x=27
T.SetBorderWidth("resting",5)
assert(layout.NativeBase.x==27 and layout.NativeShift.x==unchanged)
T.SetCleanMode(false)
assert(layout.NativeBase.x==27 and layout.NativeShift.x==-440)
print("Line colours, frame/line swaps, independent clean settings, automatic spacing and user placement preservation passed.")
