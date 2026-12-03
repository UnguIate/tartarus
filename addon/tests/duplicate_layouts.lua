local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local T=scene:Load()

-- Exercise SavedHUD's actual import/select code. Each stock creation consumes a
-- slot even when two layouts have identical exported coordinates.
Enum={EditModeLayoutType={Preset=0,Account=1,Character=2},InputDeviceInterfaceType={Mkb=0,Gamepad=1}}
InputUtil={GetCurrentInterfaceStyle=function() return 0 end}
C_EditMode={
    IsValidLayoutName=function(name) return type(name)=="string" and name~="" end,
    ConvertLayoutInfoToString=function(info) return "hud:"..info.systems[1].anchorX end,
    ConvertStringToLayoutInfo=function(data)
        local x=tonumber(data:match("^hud:(%d+)$"))
        if x then return {systems={{anchorX=x}},interfaceStyle=0} end
    end,
}
local function stock(name,x,kind)
    return {layoutName=name,layoutType=kind or 2,systems={{anchorX=x}},interfaceStyle=0}
end
local m={layoutInfo={activeLayout=1,layouts={stock("Home",11),stock("Workspace",99),stock("Raid copy",37,1)}}}
EditModeManagerFrame=m
function m:GetLayouts() return self.layoutInfo.layouts end
function m:GetLayoutName(info) return info.layoutName end
function m:GetActiveLayoutInfo() return self:GetLayouts()[self.layoutInfo.activeLayout] end
function m:IsEditModeActive() return false end
function m:HasActiveChanges() return false end
function m:AreLayoutsOfTypeMaxed() return self.full==true end
function m:SelectLayout(index) self.layoutInfo.activeLayout=index end
function m:MakeNewLayout(info,kind,name,imported)
    assert(kind==2 and imported and not self.full)
    for _,other in ipairs(self:GetLayouts()) do
        assert(other.layoutName:lower()~=name:lower(),"overwrote an existing native HUD")
    end
    if self.refuse then return end
    local layouts=self:GetLayouts()
    layouts[#layouts+1]=stock(name,info.systems[1].anchorX,kind)
    if not self.partial then self:SelectLayout(#layouts) end
end

function m:DeleteLayout(i)
    assert(i~=self.layoutInfo.activeLayout)
    table.remove(self:GetLayouts(),i)
end

local p=T.db.wow
local function position(x)
    T.char.clusterLayout.NativeBase={x=x,y=12,scale=.9}
end
local function x() return T.char.clusterLayout.NativeBase.x end
position(31)
p.inputs[2]="F7"
p.watchSlots={Shift2=8}
T.char.snapFlex={wow={Shift={[2]={output="F9",command="ACTIONBUTTON9"}}}}
assert(T.SaveNamedLayout("Home deck",true,true))
assert(T.TogglePresetLayout("Home deck"))
local original=T.GetSavedLayout("Home deck")
assert(original.hud.data=="hud:11")
-- Work on another preset and stock HUD. Duplicate must clone the selected save.
assert(T.Select("sweetie",true))
m:SelectLayout(2);position(902)
assert(T.SaveNamedLayout("Workspace deck",false,false))
local requested={}
T.RequestSynapsePreset=function(id) requested[#requested+1]=id end
local function baselineUntouched(name)
    assert(not T.GetSavedLayout(name))
    assert(T.char.active=="sweetie" and T.char.currentLayout=="Workspace deck" and x()==902)
    assert(m.layoutInfo.activeLayout==2 and #m:GetLayouts()==3)
    assert(T.char.presetLayouts.wow=="Home deck" and #requested==0)
end
for _,name in ipairs({"", "  ", "bad|name", string.rep("x",61)}) do
    local result,reason=T.DuplicateNamedLayout("Home deck",name)
    assert(not result and reason);baselineUntouched(name)
end
assert(not T.DuplicateNamedLayout("unknown","Missing"));baselineUntouched("Missing")
assert(not T.DuplicateNamedLayout("Home deck","Workspace deck"))
assert(T.GetSavedLayout("Home deck")==original and T.GetSavedLayout("Workspace deck").preset=="sweetie")
local lock=InCombatLockdown;InCombatLockdown=function() return true end
assert(not T.DuplicateNamedLayout("Home deck","Combat"));baselineUntouched("Combat")
InCombatLockdown=lock
T.editingBlizzard=true
assert(not T.DuplicateNamedLayout("Home deck","Unsaved HUD"));baselineUntouched("Unsaved HUD")
T.editingBlizzard=nil
m.full=true
assert(not T.DuplicateNamedLayout("Home deck","Full"));baselineUntouched("Full")
m.full=nil
-- A bad source binding cannot consume a native HUD slot.
original.bindings.inputs[3]="F7"
assert(not T.DuplicateNamedLayout("Home deck","Invalid binds"));baselineUntouched("Invalid binds")
original.bindings.inputs[3]=nil
-- The required HUD fork may fail even after successful planning.
m.refuse=true
assert(not T.DuplicateNamedLayout("Home deck","Stock refused"));baselineUntouched("Stock refused")
m.refuse=nil
m.partial=true
assert(not T.DuplicateNamedLayout("Home deck","Partial import"));baselineUntouched("Partial import")
m.partial=nil
local capture=T.CaptureSavedHUD
T.CaptureSavedHUD=function() return nil,"no active HUD" end
assert(not T.DuplicateNamedLayout("Workspace deck","Unavailable"));baselineUntouched("Unavailable")
T.CaptureSavedHUD=capture

assert(T.DuplicateNamedLayout("Home deck","Raid copy")=="Raid copy")
local copied=T.GetSavedLayout("Raid copy")
local hud=m:GetActiveLayoutInfo()
assert(hud.systems[1].anchorX==11 and hud.layoutName~="Home" and hud.layoutName~="Raid copy")
assert(copied.hud.ownedName==hud.layoutName and copied.hud.data==original.hud.data)
assert(T.char.currentLayout=="Raid copy" and T.char.active=="wow" and x()==31)
assert(p.inputs[2]=="F7" and copied.bindings.inputs[2]=="F7")
assert(#requested==1 and requested[1]=="wow")
assert(original.snap.Shift[2]~=copied.snap.Shift[2] and copied.snap.Shift[2].command=="ACTIONBUTTON9")
assert(copied.panels.clusterLayout.NativeBase~=original.panels.clusterLayout.NativeBase and copied.display.watchSlots~=original.display.watchSlots)
assert(T.char.presetLayouts.wow=="Home deck" and #m:GetLayouts()==4)
-- Equal exports must still switch selected native identities in each direction.
assert(T.LoadNamedLayout("Home deck",true,true));assert(m:GetActiveLayoutInfo().layoutName=="Home")
assert(T.LoadNamedLayout("Raid copy",true,true));assert(m:GetActiveLayoutInfo()==hud)
-- Update the copy after ordinary edits in both Deck and WoW.
p.inputs[2]="F8";p.watchSlots.Shift2=9;position(52);hud.systems[1].anchorX=62
assert(T.SaveNamedLayout("Raid copy",true,true,true))
assert(original.bindings.inputs[2]=="F7" and original.display.watchSlots.Shift2==8 and original.hud.data=="hud:11")
assert(T.LoadNamedLayout("Home deck",true,true))
assert(x()==31 and p.inputs[2]=="F7" and m:GetActiveLayoutInfo().layoutName=="Home")
assert(T.LoadNamedLayout("Raid copy",true,true))
assert(x()==52 and p.inputs[2]=="F8" and m:GetActiveLayoutInfo()==hud and #m:GetLayouts()==4)
assert(T.GetSavedLayout("Raid copy").hud.ownedName==hud.layoutName)
-- A Deck-only source uses the current stock HUD but keeps its original exclusion of bindings.
assert(T.DuplicateNamedLayout("Workspace deck","Open world")=="Open world")
local deckOnly=T.GetSavedLayout("Open world")
assert(deckOnly.hud.data=="hud:62" and deckOnly.hud.ownedName==m:GetActiveLayoutInfo().layoutName)
assert(m:GetActiveLayoutInfo()~=hud and #m:GetLayouts()==5)
assert(not deckOnly.bindings and not deckOnly.snap and not T.GetSavedLayout("Workspace deck").hud)
assert(T.char.currentLayout=="Open world" and T.char.active=="sweetie" and x()==902)
local longName=string.rep("界",40)
assert(T.DuplicateNamedLayout("Workspace deck",longName)==longName)
assert(T.GetSavedLayout(longName).hud.ownedName==string.rep("界",30))
print("Independent Deck and native HUD copies, source binding policy, cross-preset rollback and update/reload passed.")
