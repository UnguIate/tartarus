local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local T=scene:Load()
Enum={EditModeLayoutType={Character=2}}
local liveHUD="original HUD"
T.CanSaveHUD=function() return liveHUD~=nil end
T.CaptureSavedHUD=function()
    if liveHUD then return {data=liveHUD} end
    return nil,"Current HUD unavailable."
end
local activeHUD,restored
T.PlanSavedHUD=function(hud,name)
    return function() activeHUD,restored=name,hud.data; return name end
end

T.OpenPanels(); scene:Click("Layouts")
local lib=TartarusDeckEditor.library
local dialog=lib.duplicatePrompt
local function click(b)
    assert(b:IsVisible() and b.enabled)
    b.scripts.OnClick(b,"LeftButton")
end
local function save(name,hud)
    assert(T.SaveNamedLayout(name,hud,false))
    lib:Update()
end
local function choose(name)
    local choices={}
    MenuUtil={CreateContextMenu=function(_,build)
        build(nil,{CreateRadio=function(_,label,_,callback) choices[label]=callback end})
    end}
    click(lib.choose); assert(choices[name])()
end
local function enter(name)
    dialog.name:SetText(name)
    dialog.name.scripts.OnEnterPressed(dialog.name)
end

assert(not lib.duplicate.enabled)
save("Raid",true); save("Raid copy",false)
choose("Raid")
click(lib.restore); assert(lib.applyHUD==false)
click(lib.delete); assert(lib.confirm=="delete")
click(lib.duplicate)
assert(dialog:IsVisible() and dialog.name:HasFocus() and not lib.confirm)
assert(dialog.name:GetText()=="Raid copy 2" and dialog.help:GetText():find("saved HUD",1,true))
enter("Raid copy")
assert(dialog:IsVisible() and dialog.issue:GetText():find("already",1,true))
assert(lib.selected=="Raid" and lib.applyHUD==false and not activeHUD)
enter("")
assert(dialog:IsVisible() and dialog.issue:GetText()~="" and not activeHUD)
dialog.name.scripts.OnEscapePressed(dialog.name)
assert(not dialog:IsVisible() and not dialog.name:HasFocus() and lib.selected=="Raid")
click(lib.duplicate); click(dialog.cancel); assert(not dialog:IsVisible())

liveHUD="some other HUD"
click(lib.duplicate); enter("  Dungeons  ")
assert(not dialog:IsVisible() and lib.selected=="Dungeons" and lib.choose.label:GetText()=="Dungeons")
assert(T.char.currentLayout=="Dungeons" and activeHUD=="Dungeons" and restored=="original HUD")
assert(lib.restore.enabled and lib.restore.label:GetText()=="Restore WoW HUD · On")
assert(T.GetSavedLayout("Raid").hud.ownedName==nil and T.GetSavedLayout("Dungeons").hud.ownedName=="Dungeons")
assert(lib.feedback:GetText():find("Update from current setup",1,true))

choose("Raid copy");click(lib.duplicate)
assert(dialog.help:GetText():find("current WoW HUD",1,true))
liveHUD=nil; enter("Solo")
assert(dialog:IsVisible() and dialog.issue:GetText():find("unavailable",1,true))
assert(not T.GetSavedLayout("Solo") and T.char.currentLayout=="Dungeons" and activeHUD=="Dungeons")
liveHUD="outdoors"; click(dialog.accept)
assert(lib.selected=="Solo" and T.char.currentLayout=="Solo" and restored=="outdoors" and activeHUD=="Solo")
assert(T.GetSavedLayout("Raid copy").hud==nil)
click(lib.duplicate); lib.selected="Raid"; lib:Update()
assert(not dialog:IsVisible())
click(lib.duplicate)
scene:Click("Panels"); scene:Click("Layouts")
assert(not dialog:IsVisible() and not lib.confirm)
choose("Raid copy"); liveHUD=nil; click(lib.duplicate)
assert(dialog.help:GetText():find("regular HUD first",1,true))
assert(T.DeleteNamedLayout("Raid copy")); lib:Update()
assert(not dialog:IsVisible() and lib.selected=="Solo" and lib.choose.enabled)
print("Duplicate layout naming, HUD choice, independent selection, cancellation and validation passed.")
