local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local T=scene:Load()
T.db.wow.thumbPanel=true
T.Refresh()
local base,shift,thumb=TartarusDeckNativeBase,TartarusDeckNativeShift,TartarusDeckThumbButtons
assert(base and shift and thumb)
T.SetBorderStyle("Simple")
T.SetPanelBorderMode("all")
assert(base.border:IsShown() and shift.border:IsShown() and thumb.border:IsShown())
T.SetPanelBorderPolicy(base.clusterKey,"never")
T.SetPanelBorderPolicy(thumb.clusterKey,"never")
T.SetPanelBorderPolicy(shift.clusterKey,"always")
T.SetPanelBorderMode("off")
T.SetActiveZoneBorder("Violet")
assert(T.GetPanelBorderMode()=="off" and T.GetPanelBorderMode(shift.clusterKey)=="all")
T.SetBorderWidth("resting",5); T.SetBorderWidth("active",5)
T.SetActiveZoneBorderGap(6)
local reserve=T.BorderOutset(5,6)
assert(shift.border:IsShown() and shift.borderReserve==reserve)
assert(math.abs(shift.border.stroke*shift:GetEffectiveScale()-5)<.001)
assert(not base.border:IsShown() and base.borderReserve==0)
assert(not thumb.border:IsShown() and thumb.borderReserve==0)

-- The stored rule changes the colour of an opted-in zone even if every inherited
-- border is off. Never/Always edits during combat cannot change that rule.
local driver
for _,frame in ipairs(scene.nodes) do if frame.attrs["rule-tdzone"] then driver=frame;break end end
assert(driver)
local function held(layer)
    driver:SetAttribute("state-tdzone",layer)
    driver.scripts.OnAttributeChanged(driver,"state-tdzone")
end
local locked=false
function InCombatLockdown() return locked end
locked=true
held("Shift")
assert(shift.border:IsShown() and shift.border.finish=="Violet")
held("Base")
assert(shift.border:IsShown() and shift.border.finish=="Resting" and not base.border:IsShown())
assert(not T.SetPanelBorderPolicy(base.clusterKey,"always"))
assert(not T.SetOnlyPanelBorderPolicy(base.clusterKey,{base.clusterKey,shift.clusterKey}))
assert(T.GetPanelBorderPolicy(base.clusterKey)=="never")
locked=false

-- Equal gaps are measured from the actual border of each neighbouring zone.
local function positions()
    local items={}
    for _,key in ipairs({"Base","Shift","Ctrl"}) do
        items[#items+1]={key=key,w=50,h=30,dx=0,dy=0,zoom=1,minZoom=.5}
    end
    return assert(T.ZoneRowPositions(items,4,0,0))
end
local pos=positions()
assert(pos.Shift[1]-pos.Base[1]==54+reserve)
assert(pos.Ctrl[1]-pos.Shift[1]==54+reserve)
T.SetPanelBorderPolicy(shift.clusterKey,"inherit")
assert(not shift.border:IsShown() and shift.borderReserve==0)
pos=positions()
assert(pos.Shift[1]-pos.Base[1]==54 and pos.Ctrl[1]-pos.Shift[1]==54)
T.SetPanelBorderPolicy("NativeAlt","always")
T.AlignZoneRow(4)
local anchor=T.char.clusterLayout.NativeBase.x
T.AlignZoneRow(4)
assert(math.abs(T.char.clusterLayout.NativeBase.x-anchor)<.000001)
T.SetPanelBorderPolicy("NativeAlt","inherit")
T.SetPanelBorderMode("active")
held("Shift")
assert(shift.border:IsShown())
held("Base")
assert(not base.border:IsShown() and not shift.border:IsShown())
T.SetPanelBorderMode("all")
assert(not base.border:IsShown() and shift.border:IsShown() and not thumb.border:IsShown())
T.SetPanelBorderPolicy(base.clusterKey,"inherit")
T.SetPanelBorderPolicy(thumb.clusterKey,"inherit")
assert(base.border:IsShown() and thumb.border:IsShown() and not T.char.panelBorder.overrides)

-- Undo restores the same zone. Reusing its frame ID for a new zone starts fresh.
T.EditZone(1,"add")
local n=#T.Zones()
local key="Native"..T.Zones()[n].id
T.SetPanelBorderPolicy(key,"never")
T.EditZone(n,"remove")
T.EditZone(1,"undo")
assert("Native"..T.Zones()[n].id==key and T.GetPanelBorderPolicy(key)=="never")
T.EditZone(n,"remove")
T.EditZone(1,"add")
assert("Native"..T.Zones()[n].id==key and T.GetPanelBorderPolicy(key)=="inherit")
print("Panel border policy persistence, modifier changes, width, spacing and frame reuse passed.")
