local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local combat,pet,pending=false,nil,{}
function InCombatLockdown() return combat end
function PetHasActionBar() return pet~=nil end
local petDrivers={}
function RegisterAttributeDriver(b,attr,rule)
    assert(not combat and attr=="*type1" and rule=="[@pet,exists,nodead] pet; nil")
    petDrivers[b]=true; b.attrs[attr]=pet and "pet" or nil
end
function UnregisterAttributeDriver(b,attr)
    assert(not combat and attr=="*type1"); petDrivers[b]=nil
end
function GetPetActionInfo(i)
    if pet and i==1 then return pet.name,pet.icon,pet.token,false,false,false,pet.id end
end
function GetPetActionCooldown(i) return 500+i,pet and pet.cooldown or 0,1 end
function GetPetActionSlotUsable(i) return pet and pet.usable~=false end
function CooldownFrame_Set(f,start,duration,enabled) f.timer={start,duration,enabled} end
function SetBinding() error("A panel edit changed saved bindings") end
SaveBindings,PlaceAction,PickupAction=SetBinding,SetBinding,SetBinding
C_Timer={After=function(_,fn) pending[#pending+1]=fn end}
local methods=getmetatable(UIParent).__index
local function guarded(name)
    local original=methods[name]
    methods[name]=function(self,...)
        assert(not (combat and self:IsProtected()),"insecure change of "..name)
        return original(self,...)
    end
end
for _,name in ipairs({"SetAttribute","SetParent","EnableMouse","SetSize","SetPoint","SetScale","SetID"}) do guarded(name) end
function methods:SetCooldownFromDurationObject(object) self.timer=object end
function methods:Clear() self.timer=nil end
local T=scene:Load()
local current=1
-- Mirror Forever's SecureActionButtonMixin. IDs > 0 look up the inherited page
-- through frame.bar before the actual parent; ID 0 uses the absolute action attribute.
function methods:CalculateAction()
    local i=self.actionID
    if i==nil then return self.slot end
    if i==0 then return self:GetAttribute("action") or 1 end
    local page=self:GetAttribute("actionpage")
    if not page and self:GetAttribute("useparent-actionpage") then
        page=(self.bar or self:GetParent()):GetAttribute("actionpage")
    end
    return ((page or C_ActionBar.GetActionBarPage())-1)*12+i
end
for i=1,12 do
    local b=_G["ActionButton"..i]
    b:SetID(i); b:SetAttribute("useparent-actionpage",true); b.bar=MainActionBar
end
C_ActionBar.GetActionBarPage=function() return current end
C_ActionBar.GetActionTexture=function(i) return i*100 end
C_ActionBar.GetActionDisplayCount=function(i) return tostring(i) end
C_ActionBar.GetActionCooldownDuration=function(i) return {slot=i} end
C_ActionBar.GetActionChargeDuration=function(i) return {slot=i} end
C_ActionBar.HasAction=function() return true end
local function dispatch(event,arg)
    for b in pairs(petDrivers) do b.attrs["*type1"]=pet and "pet" or nil end
    for _,f in ipairs(scene.nodes) do
        if f.events and f.events[event] then f.scripts.OnEvent(f,event,arg) end
    end
    while #pending>0 do table.remove(pending,1)() end
end

-- Load a real-world starting shape: a modifier profile with no custom action sources.
local p=T.db.wow
p.keyLabels="physical"
T.char.hideUnused=true
T.Refresh()
local planBefore=assert(T.BuildPlan("wow",p))
assert(T.ZoneActionCommand(T.Zones()[1],1)==nil)
assert(T.EditZone(1,"action",1,{kind="main",slot=2}))
assert(T.EditZone(1,"action",2,{kind="fixed",slot=2}))
assert(T.EditZone(1,"action",3,{kind="pet",slot=1}))
assert(T.EditZone(1,"action",4,{kind="fixed",slot=180}))
local planAfter=assert(T.BuildPlan("wow",p))
for chord,command in pairs(planBefore) do assert(planAfter[chord]==command) end
for chord,command in pairs(planAfter) do assert(planBefore[chord]==command) end
local base=TartarusDeckNativeBase
local main,fixed,petButton,high=unpack(base.stock.mirrors,1,4)
assert(main.bar==MainActionBar and main:GetParent()~=MainActionBar and main:GetAttribute("*type1")=="action")
assert(fixed:GetAttribute("action")==2 and fixed:GetAttribute("*type1")=="action")
assert(not petButton:GetAttribute("*type1") and petButton:GetAttribute("action")==1)
assert(not petButton.icon:IsShown() and petButton:GetAlpha()==0 and petButton.mark:GetText()=="")
assert(high:CalculateAction()==180 and high.direct=="MULTIACTIONBAR7BUTTON12")
assert(main.hotkey:GetText()=="" and fixed.hotkey:GetText()=="","panel-only changes advertised an unrelated key")
local function classState(page,event)
    -- The client updates the secure page before Deck's batched event callback.
    MainActionBar.attrs.actionpage=page
    dispatch(event)
    local shown=(page-1)*12+2
    assert(main:CalculateAction()==shown and main.icon.texture==shown*100 and main.cooldown.timer.slot==shown)
    assert(main.count:GetText()==tostring(shown) and T.Slot(main.command)==shown)
    assert(main.chargeCooldown and main.chargeCooldown.timer.slot==shown,"the paged mirror lost its recharge indicator")
    assert(fixed.chargeCooldown and fixed.chargeCooldown.timer.slot==2 and high.chargeCooldown.timer.slot==180)
    assert(not petButton.chargeCooldown)
    assert(fixed:CalculateAction()==2 and fixed.icon.texture==200 and fixed.cooldown.timer.slot==2)
    assert(high:CalculateAction()==180 and high.icon.texture==18000)
end
combat=true
classState(1,"ACTIONBAR_PAGE_CHANGED")
classState(7,"UPDATE_SHAPESHIFT_FORM") -- form/stance reflected in the main action page
classState(8,"UPDATE_STEALTH")
classState(1,"UPDATE_BONUS_ACTIONBAR")
current=2; classState(2,"ACTIONBAR_PAGE_CHANGED"); current=1; classState(1,"ACTIONBAR_PAGE_CHANGED")
local revisions=#scene.nodes
PET_ACTION_ATTACK="Attack"; PET_ACTION_ATTACK_TEXTURE=1222
pet={name="PET_ACTION_ATTACK",icon="PET_ACTION_ATTACK_TEXTURE",token=true,cooldown=0}
dispatch("UNIT_PET","player")
assert(petButton:GetAttribute("*type1")=="pet" and petButton:GetAlpha()==1 and petButton.icon.texture==1222 and petButton.cooldown.timer[2]==0)
pet={name="Firebolt",icon=400004,id=21,cooldown=3}
dispatch("PET_BAR_UPDATE")
assert(petButton.icon.texture==400004 and petButton.cooldown.timer[2]==3)
pet.cooldown=8; dispatch("PET_BAR_UPDATE_COOLDOWN"); assert(petButton.cooldown.timer[2]==8)
pet.usable=false; dispatch("PET_BAR_UPDATE_USABLE"); assert(petButton.icon:GetVertexColor()==0.4)
pet=nil; dispatch("PET_UI_UPDATE")
assert(not petButton:GetAttribute("*type1") and not petButton.icon:IsShown() and not petButton.cooldown.timer and petButton:GetAlpha()==0)
assert(#scene.nodes==revisions and not T.EditZone(1,"action",3,nil))
combat=false

-- Explicitly binding that physical control creates a working target, including
-- the first PrepareCombatProfiles pass for a slot used only in an inactive profile.
T.StartProfileSwitches()
local fixedBinding=T.ZoneActionBinding({kind="fixed",slot=2})
local inactive=T.ZoneActionBinding({kind="fixed",slot=93})
T.db.dpad.binds.Alt[6]=inactive
assert(T.Change(p.binds.Base,3,fixedBinding))
assert(base.stock.mirrors[2].hotkey:GetText()=="3")
assert(TartarusDeckFixedSlot2:CalculateAction()==2 and TartarusDeckFixedSlot93:CalculateAction()==93)
for _,b in ipairs({TartarusDeckFixedSlot2,TartarusDeckFixedSlot93}) do
    assert(b:IsVisible() and not b:IsMouseClickEnabled() and b:GetAttribute("*type1")=="action" and b.actionID==0)
end
local controller
for _,n in ipairs(scene.nodes) do if n.attrs.switchProfile then controller=n end end
local stored={}
for i=1,controller:GetAttribute("dpad-count") do stored[controller:GetAttribute("dpad-key"..i)]=controller:GetAttribute("dpad-action"..i) end
assert(stored[T.Chord("Alt",T.Input("dpad",T.db.dpad,6))]==inactive)

-- Row setters fill blank positions, reject overflow atomically and each undo is one edit.
assert(T.EditZone(1,"preset","blank"))
local before=T.Zones()[1]; assert(not next(before.cells) and not before.actions)
assert(T.EditZone(1,"actionRow",1,{kind="pet",slot=6}))
for i=1,5 do assert(T.ZoneActionCommand(T.Zones()[1],i)=="BONUSACTIONBUTTON"..(5+i)) end
assert(not T.EditZone(1,"actionRow",1,{kind="pet",slot=7}))
assert(T.EditZone(1,"actionRow",1,nil) and not T.Zones()[1].actions and not next(T.Zones()[1].cells))
assert(T.EditZone(1,"undo") and T.ZoneActionCommand(T.Zones()[1],5)=="BONUSACTIONBUTTON10")
assert(T.EditZone(1,"cell",1,nil) and not T.ZoneActionCommand(T.Zones()[1],1) and not T.Zones()[1].cells[1])
assert(T.EditZone(1,"undo") and T.ZoneActionCommand(T.Zones()[1],1)=="BONUSACTIONBUTTON6")
assert(T.EditZone(1,"source","Ctrl") and not T.Zones()[1].actions)
assert(T.EditZone(1,"undo") and T.ZoneActionCommand(T.Zones()[1],1)=="BONUSACTIONBUTTON6")
local saved={nativeZones={{id="Base",layer="Base",actions={[1]={kind="fixed",slot=180},[2]={kind="fixed",slot=181},
    [3]={kind="pet",slot=0},[4]={kind="unknown",slot=1},[145]={kind="main",slot=1}}}}}
T.InitZones(saved)
assert(T.ZoneActionFromCommand(T.ZoneActionCommand(saved.nativeZones[1],1)).slot==180)
for _,i in ipairs({2,3,4,145}) do assert(not saved.nativeZones[1].actions[i]) end
for _,kind in ipairs({"main","fixed","pet"}) do
    for i=1,T.ZoneActionLimit(kind) do
        local restored=T.ZoneActionFromCommand(T.ZoneActionBinding({kind=kind,slot=i}))
        assert(restored and restored.kind==kind and restored.slot==i)
    end
end
print("Paged, absolute and pet slots follow secure clicks, keybinds and live in-combat HUD changes.")
