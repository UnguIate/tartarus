local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local T=scene:Load()
local p=T.db.wow
local function click(button) button.scripts.OnClick(button,"LeftButton") end

T.OpenPanels()
scene:Click("Layouts")
local lib=TartarusDeckEditor.library
-- Opening Edit Mode via the player's chat submission keeps the stock
-- unit-frame setup out of the add-on button's execution path.
local priorManager,priorChat,priorShow=EditModeManagerFrame,ChatFrameUtil,ShowUIPanel
local pending
EditModeManagerFrame={CanEnterEditMode=function() return true end}
ChatFrameUtil={OpenChat=function(text) pending=text end}
ShowUIPanel=function() error("Stock HUD was opened from an add-on click") end
click(lib.editHUD)
assert(pending==(SLASH_EDITMODE1 or "/editmode") and not TartarusDeckEditor:IsShown())
EditModeManagerFrame,ChatFrameUtil,ShowUIPanel=priorManager,priorChat,priorShow
T.OpenPanels();scene:Click("Layouts")
local function saveAs(name)
    lib.name:SetText(name)
    click(lib.save)
    assert(T.GetSavedLayout(name),lib.feedback:GetText())
end
assert(not lib.load.enabled and not lib.hudToggle.enabled)
T.char.cleanPanelBorder={mode="active",activeStyle="Line",activeWidth=3}
p.watchSlots={Shift2=7}
T.char.buttonEdits={NativeBase={[1]={scale=1.2}}}
T.char.clusterLayout.NativeBase={x=30,y=11,scale=.8}
T.char.circleStrafeCue=true
saveAs("Analog compact")
local compact=T.GetSavedLayout("Analog compact")
assert(not compact.bindings and not compact.hud)
assert(compact.panels.clusterLayout.NativeBase.x==30)
T.char.clusterLayout.NativeBase.x=75
T.char.circleStrafeCue=nil
T.char.cleanPanelBorder.mode="all"
assert(T.EditZone(1,"preset","full"))
p.showModifierNames=true
p.watchSlots.Shift2=8
p.inputs[2]="F7"
click(lib.bindingToggle)
saveAs("Analog full")
assert(compact.panels.clusterLayout.NativeBase.x==30 and compact.display.watchSlots.Shift2==7)
assert(not T.SaveNamedLayout("Analog full",false,false))
assert(not T.SaveNamedLayout("|cffff0000",false,false))
assert(T.LoadNamedLayout("Analog compact",false,true))
assert(T.StickAngle.CentrePointer() and T.char.cleanPanelBorder.mode=="active")
assert(T.char.clusterLayout.NativeBase.x==30 and not p.showModifierNames)
assert(p.inputs[2]=="F7" and p.watchSlots.Shift2==7)
p.inputs[2]="F8"
assert(T.LoadNamedLayout("Analog full",false,true))
assert(not T.StickAngle.CentrePointer() and T.char.cleanPanelBorder.mode=="all")
assert(p.inputs[2]=="F7" and p.showModifierNames and T.char.clusterLayout.NativeBase.x==75)
local selected="Analog full"
assert(T.TogglePresetLayout(selected))
assert(T.Select("sweetie",true))
T.char.clusterLayout.NativeBase.x=125
assert(T.SaveNamedLayout("ESDF setup",false,true))
assert(T.TogglePresetLayout("ESDF setup"))
assert(T.Select("wow",true) and T.char.currentLayout==selected and T.char.clusterLayout.NativeBase.x==75)
assert(T.Select("sweetie",true) and T.char.currentLayout=="ESDF setup" and T.char.clusterLayout.NativeBase.x==125)
assert(not T.SaveNamedLayout("Analog compact",false,false,true))
local realLock=InCombatLockdown
InCombatLockdown=function() return true end
assert(not T.LoadNamedLayout(selected) and not T.DeleteNamedLayout(selected) and not T.SaveNamedLayout("unsafe"))
assert(T.char.active=="sweetie" and T.char.currentLayout=="ESDF setup")
InCombatLockdown=realLock
assert(T.DeleteNamedLayout("ESDF setup") and not T.char.presetLayouts.sweetie)
assert(T.LoadNamedLayout(selected,false,true))
-- Simulate a rejected binding plan. Neither the preset nor the current panels may be lost.
local broken=T.GetSavedLayout(selected)
broken.bindings.inputs[3]="F7"
broken.panels.clusterLayout.NativeBase.x=999
local previousAnchors,previousInputs,previousLayer=T.char.clusterLayout,p.inputs,p.binds.Base
assert(not T.LoadNamedLayout(selected,false,true))
assert(T.char.clusterLayout.NativeBase.x==75 and p.inputs[3]~="F7")
assert(T.char.clusterLayout==previousAnchors and p.inputs==previousInputs and p.binds.Base==previousLayer,
    "A rejected layout invalidated the working tables used by arrangement undo and binding editors.")

local calls={}
T.CaptureSavedHUD=function() return {data="sample"} end
T.PlanSavedHUD=function(s) assert(s.data=="sample"); return function() calls[#calls+1]="restored" end end
assert(T.SaveNamedLayout("With HUD",true,false))
assert(T.LoadNamedLayout("With HUD",false,true) and #calls==0)
assert(T.LoadNamedLayout("With HUD",true,true) and #calls==1)
T.PlanSavedHUD=function() return nil,"No HUD slot available" end
T.char.clusterLayout.NativeBase.x=96
local ok,err=T.LoadNamedLayout("With HUD",true,true)
assert(not ok and err=="No HUD slot available" and T.char.clusterLayout.NativeBase.x==96)
T.PlanSavedHUD=function() error("WoW layout catalogue was unreadable",0) end
ok,err=T.LoadNamedLayout("With HUD",true,true)
assert(not ok and err=="WoW layout catalogue was unreadable" and T.char.clusterLayout.NativeBase.x==96)
T.PlanSavedHUD=function() return function() error("WoW kept a different HUD active.",0) end end
ok,err=T.LoadNamedLayout("With HUD",true,true)
assert(ok=="With HUD" and err=="Deck panels loaded. WoW kept a different HUD active.")
lib.selected="With HUD"; lib:Update()
click(lib.delete); assert(T.GetSavedLayout("With HUD") and lib.cancel:IsShown())
click(lib.cancel); click(lib.delete); click(lib.delete)
assert(not T.GetSavedLayout("With HUD"))

-- A damaged or unsupported entry can be inspected and deleted alongside healthy layouts.
T.char.savedLayouts["Damaged"]={version=1,preset="wow",panels={},display={},bindings={}}
T.char.savedLayouts["Future"]={version=2,preset="new preset"}
T.char.savedLayouts["Unreadable"]=7
T.char.presetLayouts.dpad="Damaged"
local activeAnchors=T.char.clusterLayout
for _,name in ipairs({"Damaged","Future","Unreadable"}) do
    lib.selected=name; lib:Update()
    assert(lib.choose.enabled and lib.delete.enabled and not lib.load.enabled and not lib.update.enabled and not lib.duplicate.enabled)
    assert(not T.LoadNamedLayout(name) and not T.TogglePresetLayout(name))
    assert(lib.summary:GetText()~="" and T.char.clusterLayout==activeAnchors)
    click(lib.delete);click(lib.delete)
    assert(T.char.savedLayouts[name]==nil)
end
assert(T.char.presetLayouts.dpad==nil and T.GetSavedLayout("Analog compact"))
print("Named layout snapshots, optional bindings and HUD, preset defaults, confirmation and rollback passed.")
