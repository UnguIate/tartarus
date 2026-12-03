-- Forever's C API omits presets from GetLayouts(). Its actions and active
-- index still count presets. This fixture also models a stored change which
-- the UI has not received because the import notification failed.
local T={char={savedLayouts={}},ReleaseNative=function() end,Refresh=function() end}
assert(loadfile("TartarusDeck/SavedHUD.lua"))("TartarusDeck",T)
Enum={EditModeLayoutType={Preset=0,Account=1,Character=2},InputDeviceInterfaceType={Mkb=0}}
InCombatLockdown=function() return false end
local function layout(name,kind,data)
    return {layoutName=name,layoutType=kind,interfaceStyle=0,systems={{system=1,position=data}}}
end
local presets={layout("Modern",0,"1"),layout("Classic",0,"2")}
local custom={layout("Classic layout",1,"3"),layout("Raid layout",2,"4")}
local active=3
local m={layoutInfo={}}
EditModeManagerFrame=m
local function notify()
    local all={unpack(presets)}
    for _,v in ipairs(custom) do all[#all+1]=v end
    m.layoutInfo={activeLayout=active,layouts=all}
end
function m:GetLayouts() return self.layoutInfo.layouts end
function m:GetActiveLayoutInfo() return self:GetLayouts()[self.layoutInfo.activeLayout] end
function m:GetLayoutName(info) return info.layoutName end
function m:IsEditModeActive() return false end
function m:HasActiveChanges() return false end
function m:AreLayoutsOfTypeMaxed() return false end
function m:MakeNewLayout() error("Addon called the interactive Edit Mode import") end
m.SelectLayout,m.DeleteLayout=m.MakeNewLayout,m.MakeNewLayout
notify()
local failAdd,silentSelection
local deletes=0
C_EditMode={
    ConvertStringToLayoutInfo=function(data) return layout(nil,nil,data:gsub(" ","")) end,
    ConvertLayoutInfoToString=function(info) return info.systems[1].position end,
    IsValidLayoutName=function(name) return name~="" end,
    GetLayouts=function() return {activeLayout=active,layouts={unpack(custom)},metadata="preserve"} end,
    SaveLayouts=function(saved)
        assert(saved.activeLayout==active and saved.metadata=="preserve")
        for i,layout in ipairs(presets) do assert(saved.layouts[i]==layout) end
        custom={}
        for i=#presets+1,#saved.layouts do
            assert(saved.layouts[i].layoutType~=0)
            custom[#custom+1]=saved.layouts[i]
        end
    end,
    SetActiveLayout=function(index)
        assert(index>=1 and index<=#presets+#custom)
        if not silentSelection then active=index;notify() end
    end,
    OnLayoutAdded=function(index,activate,imported)
        assert(index==#presets+#custom and activate and imported)
        if failAdd then error("client refused activation",0) end
        active=index;notify()
    end,
    OnLayoutDeleted=function(index)
        assert(index==#presets+#custom+1 and active~=index)
        deletes=deletes+1;notify()
    end,
}
local oldAccount,oldCharacter=custom[1],custom[2]
local function plan(data) return assert(T.PlanSavedHUD({name="Classic layout",data=data,interfaceStyle=0})) end
assert(plan("5  1")()=="Deck 1" and active==5)
assert(plan("6  2")()=="Deck 2" and active==6)
assert(plan("5  1")()=="Deck 1" and active==5 and #custom==4)
assert(plan("3")()=="Classic layout" and active==3)
assert(plan("2")()=="Classic" and active==2)
assert(custom[1]==oldAccount and oldAccount.systems[1].position=="3")
assert(custom[2]==oldCharacter and oldCharacter.systems[1].position=="4")
-- Persisted import was invisible to the UI. Only its matching new slot may be removed.
failAdd=true
local ok,err=pcall(plan("new"))
assert(not ok and err:find("client refused activation",1,true),err)
assert(not err:find("Check Edit Mode",1,true) and deletes==1 and #custom==4 and active==2)
failAdd=nil
silentSelection=true
ok,err=pcall(plan("3"))
assert(not ok and err:find("kept a different layout active",1,true),err)
assert(#custom==4 and active==2)
print("Public Edit Mode HUD restore, preset indices, readback, canonical export and isolated rollback passed.")
