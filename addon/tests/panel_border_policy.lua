local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local T=scene:Load()
T.db.wow.thumbPanel=true
T.char.panelBorder={
    mode="off",colour="Violet",width=2,gap=8,
    overrides={NativeBase="never",NativeShift="always",NativeMouse="always",NativeZone1="never"},
}
T.char.borderStyle="Simple"
T.Refresh()
local base,shift,thumb,mouse=TartarusDeckNativeBase,TartarusDeckNativeShift,TartarusDeckThumbButtons,TartarusDeckNativeMouse
assert(base and shift and thumb and mouse)
assert(T.GetPanelBorderMode()=="active")
local driver
for _,f in ipairs(scene.nodes) do if f.attrs["rule-tdzone"] then driver=f;break end end
local function hold(layer)
    driver:SetAttribute("state-tdzone",layer)
    driver.scripts.OnAttributeChanged(driver,"state-tdzone")
end
hold("Base")
assert(base.border:IsShown() and base.border.outerPixels==2 and not shift.border:IsShown())
T.SetPanelBorderMode("all")
T.SetPanelBorderMode("off")
hold("Shift")
assert(T.GetPanelBorderMode()=="all" and base.border:IsShown() and shift.border:IsShown())
assert(shift.border.finish=="Violet" and base.border.finish=="Resting")
assert(not thumb.border and not mouse.border and thumb.borderReserve==0 and mouse.borderReserve==0)

-- A static action bar has no active modifier. Reusing its ID for a duplicate
-- layer must let both live grids light up and clear the old state on removal.
T.EditZone(1,"add")
local n=#T.Zones()
local id=T.Zones()[n].id
local extra=assert(_G["TartarusDeckNative"..id])
assert(T.Zones()[n].bar and extra.zonePanel and not extra.borderTarget)
T.SetBorderWidth("active",5)
assert(extra.border:IsShown() and extra.borderReserve==2 and T.PanelBorderOutset(extra.clusterKey,true)==2)
T.SetPanelBorderMode("active")
assert(not extra.border:IsShown() and extra.borderReserve==0)
T.EditZone(n,"source","Shift")
hold("Shift")
assert(extra.borderTarget and extra.border:IsShown() and shift.border:IsShown())
assert(not base.border:IsShown() and extra.border.finish=="Violet")
T.EditZone(n,"remove")
assert(not extra.zonePanel and not extra.border:IsShown())
T.EditZone(1,"undo")
hold("Shift")
assert(extra.border:IsShown() and extra.borderTarget)
T.EditZone(n,"remove");T.EditZone(1,"add")
assert(T.Zones()[n].id==id and T.Zones()[n].bar and not extra.borderTarget and not extra.border:IsShown())
T.SetPanelBorderMode("all")
assert(extra.border:IsShown() and extra.border.finish=="Resting")
T.SetLayout("focus")
assert(not base.zonePanel and not extra.zonePanel and not extra.border:IsShown())
assert(TartarusDeckNativeDynamic.zonePanel and TartarusDeckNativeDynamic.border:IsShown())
print("Only zones receive borders. Legacy exclusions, reused IDs, static action bars and focus layouts passed.")
