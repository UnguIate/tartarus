local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local T=scene:Load()
local function saved(overrides)
    T.char.panelBorder={mode="active",colour="Layer colour",width=3,gap=2,artwork=overrides}
    return T.char.panelBorder
end

local options=saved()
assert(T.UsesSharedBorderStyles() and options.mode=="active")
options=saved({Unused={}})
assert(T.UsesSharedBorderStyles())
local choices={NativeBase={resting="Verdant",active="Runic"},NativeShift={active="Sentinel"}}
options=saved(choices)
options.sharedStyles="obsolete"
options.overrides={NativeAlt="never"}
T.char.simpleBorders=true
assert(not T.UsesSharedBorderStyles())
assert(T.GetBorderArtwork("NativeBase","resting")=="Verdant" and T.GetBorderArtwork("NativeShift","resting")=="Simple")

local originalRefresh=T.Refresh
local refreshes=0
function T.Refresh()
    refreshes=refreshes+1
    originalRefresh()
end
local combat
InCombatLockdown=function() return combat end
local function untouched()
    assert(options.sharedStyles==false and options.mode=="active" and not options.activeStyle)
    assert(T.char.simpleBorders and not T.char.borderStyle and refreshes==0)
    assert(options.artwork==choices and options.overrides.NativeAlt=="never")
end
assert(not T.SetSharedBorderPair("Unknown","Fantasy"));untouched()
assert(not T.SetSharedBorderPair("Simple","Unknown"));untouched()
assert(not T.SetSharedBorderPair("Simple",nil));untouched()
assert(not T.SetSharedBorderStyles("yes"));untouched()
combat=true
assert(not T.SetSharedBorderPair("Simple","Fantasy"));untouched()
assert(not T.SetSharedBorderStyles(true));untouched()
T.SetBorderArtwork("NativeBase","active","Simple");untouched()
combat=false

assert(T.SetSharedBorderPair("Elaborate","Sunforged"))
assert(refreshes==1 and T.UsesSharedBorderStyles() and T.GetPanelBorderMode()=="all")
assert(options.width==3 and options.gap==2 and options.colour=="Layer colour")
assert(not T.char.simpleBorders and T.GetBorderStyle()=="Elaborate")
assert(T.GetBorderArtworkChoice("NativeBase","resting")=="Verdant")
assert(T.GetBorderArtworkChoice("NativeBase","active")=="Runic")
local driver
for _,f in ipairs(scene.nodes) do if f.attrs["rule-tdzone"] then driver=f;break end end
local function hold(layer)
    driver:SetAttribute("state-tdzone",layer)
    driver.scripts.OnAttributeChanged(driver,"state-tdzone")
end
local base,shift,alt=TartarusDeckNativeBase,TartarusDeckNativeShift,TartarusDeckNativeAlt
hold("Shift")
assert(base.border.style=="Elaborate" and shift.border.style=="Sunforged")
hold("Base")
assert(base.border.style=="Sunforged" and shift.border.style=="Elaborate")
hold("Alt")
assert(T.GetPanelBorderMode("NativeAlt")=="off" and (not alt.border or not alt.border:IsShown()))

assert(T.SetSharedBorderStyles(false) and refreshes==2 and T.GetPanelBorderMode()=="all")
hold("Base")
assert(base.border.style=="Runic" and shift.border.style=="Elaborate")
hold("Shift")
assert(base.border.style=="Verdant" and shift.border.style=="Sentinel")
assert(T.SetSharedBorderStyles(true) and refreshes==3)
-- Copying stored exceptions during a group split must preserve shared mode.
T.CopyPanelBorderPolicy("NativeBase","NativeMouseGroupwow_mouse4_1")
assert(T.UsesSharedBorderStyles() and T.GetBorderArtwork("NativeMouseGroupwow_mouse4_1","active")=="Sunforged")
assert(T.GetBorderArtworkChoice("NativeMouseGroupwow_mouse4_1","active")=="Runic")
-- Re-selecting an already saved exception intentionally reactivates individual styles.
T.SetBorderArtwork("NativeShift","active","Sentinel")
assert(not T.UsesSharedBorderStyles() and refreshes==4)
assert(T.GetBorderArtwork("NativeBase","resting")=="Verdant")
assert(T.SetSharedBorderStyles(true) and refreshes==5)
T.SetBorderArtwork(nil,"active","Fantasy")
assert(T.UsesSharedBorderStyles() and T.GetBorderArtwork("NativeShift","active")=="Fantasy" and refreshes==6)
T.SetBorderArtwork("NativeBase","active",nil)
assert(not T.UsesSharedBorderStyles() and refreshes==7)
assert(T.GetBorderArtwork("NativeBase","active")=="Fantasy" and T.GetBorderArtwork("NativeBase","resting")=="Verdant")
assert(T.GetBorderArtwork("NativeShift","active")=="Sentinel" and options.overrides.NativeAlt=="never")
print("Shared border pair migration, atomic apply, excluded panels, dormant overrides and individual-mode restoration passed.")

