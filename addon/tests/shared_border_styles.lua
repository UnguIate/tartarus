local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local T=scene:Load()
-- Old per-panel policies no longer control the pair. A single-style save
-- keeps its active artwork even when the resting style is edited first.
local choices={NativeBase={resting="Verdant",active="Runic"},NativeShift={active="Sentinel"}}
local options={mode="all",colour="Layer colour",width=3,gap=2,artwork=choices,
    sharedStyles=false,overrides={NativeAlt="never"}}
T.char.panelBorder=options
T.char.simpleBorders=true
T.Refresh()
local base,shift,alt=TartarusDeckNativeBase,TartarusDeckNativeShift,TartarusDeckNativeAlt
local driver
for _,f in ipairs(scene.nodes) do if f.attrs["rule-tdzone"] then driver=f;break end end
local function hold(layer)
    driver:SetAttribute("state-tdzone",layer)
    driver.scripts.OnAttributeChanged(driver,"state-tdzone")
end
hold("Base")
assert(base.border.style=="Simple" and shift.border.style=="Simple" and alt.border:IsShown())
T.ChooseBorderArtwork(nil,"resting","Elaborate")
assert(base.border.style=="Simple" and shift.border.style=="Elaborate")
assert(T.GetBorderArtwork(nil,"active")=="Simple" and options.width==3)
T.ChooseBorderArtwork(nil,"active","Sunforged")
hold("Alt")
assert(base.border.style=="Elaborate" and alt.border.style=="Sunforged")
T.ChooseBorderArtwork(nil,"active","Unknown")
T.ChooseBorderArtwork("NativeBase","active","Fantasy")
T.ChooseBorderArtwork(nil,"resting",nil)
assert(T.GetBorderArtwork(nil,"active")=="Sunforged" and T.GetBorderArtwork(nil,"resting")=="Elaborate")
assert(not T.char.simpleBorders and options.artwork==choices and options.overrides.NativeAlt=="never")

local combat=true
function InCombatLockdown() return combat end
T.SetPanelBorderMode("active")
T.ChooseBorderArtwork(nil,"active","Line")
T.ChooseBorderArtwork(nil,"resting","Simple")
T.ChooseBorderColour("active","Violet")
hold("Shift")
assert(base.border.style=="Elaborate" and shift.border.style=="Sunforged" and shift.border.finish=="Gold")
assert(T.GetPanelBorderMode()=="all" and T.GetActiveZoneColour()=="Layer colour")
combat=false

-- Direct colour choices for both rows must work even when they share the
-- same frame. A modifier changes the tint without changing the chosen pair.
T.ChooseBorderArtwork(nil,"active","Elaborate")
for _,colour in ipairs(T.activeZoneColours) do
    if colour~="Layer colour" then
        T.ChooseBorderColour("resting",colour)
        T.ChooseBorderColour("active",colour)
        assert(base.border.materialFinish==colour and shift.border.materialFinish==colour)
    end
end
T.ChooseBorderColour("resting","Silver")
T.ChooseBorderColour("active","Mint")
hold("Base")
assert(base.border.materialFinish=="Mint" and shift.border.materialFinish=="Silver")
hold("Shift")
assert(base.border.materialFinish=="Silver" and shift.border.materialFinish=="Mint")
print("Global zone artwork and colour pairs, role independence, legacy settings and combat guards passed.")
