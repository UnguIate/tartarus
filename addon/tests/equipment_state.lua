local scene=assert(loadfile("tests/fixtures/ui.lua"))()
local T=scene:Load()
local sets={[7]="Shield",[11]="DPS",[13]="Fishing",[22]="Empty"}
local wornSet=7
C_EquipmentSet={
    GetEquipmentSetID=function(name) for id,label in pairs(sets) do if name==label then return id end end end,
    GetEquipmentSetInfo=function(id)
        local name=sets[id]
        if name then return name,133000,id,wornSet==id,id==22 and 0 or 3 end
    end,
    UseEquipmentSet=function() error("status display attempted to equip") end,
}
local gear={[16]=12225,[18]=217315}
local names={[12225]="Blump Family Fishing Pole",[217315]="Ranged weapon",[6975]="Whirlwind Axe"}
C_Item={IsEquippableItem=function(item) return names[item]~=nil end,
    IsEquippedItem=function(item) for _,id in pairs(gear) do if id==item then return true end end;return false end,
    GetItemNameByID=function(id) return names[id] end,
    GetItemInfoInstant=function(name) for id,label in pairs(names) do if label==name then return id end end end}
function GetInventoryItemID(_,slot) return gear[slot] end
local macros={
    [1]={"Block","#showtooltip Shield Block\n/cast [nostance:2] Defensive Stance\n/equipset [noequipped:Shields] Shield\n/cast [stance:2,equipped:Shields] Shield Block"},
    [2]={"Change gear","#showtooltip\n/equipset [noequipped:Shields] Shield"},
    [3]={"FF_Tackle_Rest","#FF-TACKLE-1\n/stopmacro [nocombat]\n/equipslot [combat] 16 item:12225\n/equipslot [combat] 18 item:217315"},
    [4]={"Switcher","/equipset [mod:shift] Shield; DPS"},
}
function GetMacroInfo(i) if macros[i] then return macros[i][1],133000,macros[i][2] end end
function GetMacroIndexByName(name) for id,v in pairs(macros) do if name==v[1] then return id end end; return 0 end
local actions={}
function GetActionInfo(slot) if actions[slot] then return actions[slot][1],actions[slot][2] end end
C_ActionBar.GetActionText=function(slot) return actions[slot] and actions[slot][3] end
local first,second=MultiBar5Button12,MultiBar6Button12
local a,b=first:CalculateAction(),second:CalculateAction()
actions[a],actions[b]={"equipmentset","Shield"},{"equipmentset",11}
local function check(slot,expected,label)
    local val,name=T.EquipmentState(slot)
    assert(val==expected and (not label or name==label),tostring(val).." / "..tostring(name))
end
check(a,true,"Shield");check(b,false,"DPS")
actions[900]={"equipmentset","Deleted"};check(900,nil)
wornSet=22;actions[900]={"equipmentset","Empty"};check(900,nil)
wornSet=7
actions[900]={"macro",1};check(900,nil)
actions[900]={"macro",2};check(900,true,"Shield")
actions[900]={"macro",100,"Change gear"};check(900,true,"Shield")
actions[900]={"macro",4};check(900,nil)
actions[900]={"macro",3};check(900,true,"FF_Tackle_Rest")
gear[18]=nil;check(900,false);gear[18]=217315
macros[3][2]="/equipslot 16 Whirlwind Axe";check(900,false)
macros[3][2]="/equipslot 16 |cffffffff|Hitem:12225:0|h[Blump Family Fishing Pole]|h|r";check(900,true)
macros[3][2]="/run print('DPS')";check(900,nil)
actions[900]={"item",12225};check(900,true,names[12225])
actions[900]={"item",6975};check(900,false,names[6975])
actions[900]={"item",12345};check(900,nil)
actions[900]={"spell",58984};check(900,nil)

local pending={}
C_Timer={After=function(_,cb) pending[#pending+1]=cb end}
T.Refresh()
assert(first.tartarusEquipped:IsShown() and second.tartarusEquipped==nil)
local listener
for _,frame in ipairs(scene.nodes) do
    if frame.events and frame.events.EQUIPMENT_SWAP_FINISHED then listener=frame;break end
end
assert(listener and listener.events.BAG_UPDATE_DELAYED)
local function flush()
    local active=pending;pending={}
    for _,cb in ipairs(active) do cb() end
end
local function send(event,slot) listener.scripts.OnEvent(listener,event,slot) end
local duplicate=CreateFrame("Frame",nil,UIParent)
T.PaintEquipmentIndicator(duplicate,a)
local originalState,reads=T.EquipmentState,0
T.EquipmentState=function(slot)
    if slot==a then reads=reads+1 end
    return originalState(slot)
end
send("ACTIONBAR_SLOT_CHANGED",b);send("ACTIONBAR_SLOT_CHANGED",b)
assert(#pending==1);flush();assert(reads==0,"an unrelated slot change scanned equipment on the whole deck")
send("ACTIONBAR_SLOT_CHANGED",a);send("ACTIONBAR_SLOT_CHANGED",b)
flush();assert(reads==1,"two dirty slots in one frame should share one pass")
reads=0
wornSet=11
send("ACTIONBAR_SLOT_CHANGED",b)
send("PLAYER_EQUIPMENT_CHANGED"); send("BAG_UPDATE_DELAYED"); send("EQUIPMENT_SWAP_FINISHED")
assert(#pending==1)
flush()
assert(reads==1 and not duplicate.tartarusEquipped:IsShown())
T.EquipmentState=originalState
assert(not first.tartarusEquipped:IsShown() and second.tartarusEquipped:IsShown())
local roster=T.MouseGroupRoster()
local index
for i,slot in ipairs(roster.slots) do if slot.view.entry.button==second then index=i end end
assert(index and T.AssignMouseGroup(roster,{[roster.slots[index].command]=true},"new","Weapons"))
assert(second.tartarusEquipped:IsVisible() and second.tartarusEquipped:GetParent()==second)
actions[b]={"item",12225}; gear[16]=6975
send("ACTIONBAR_SLOT_CHANGED");flush();assert(not second.tartarusEquipped:IsShown())
gear[16]=12225;send("PLAYER_EQUIPMENT_CHANGED");flush();assert(second.tartarusEquipped:IsVisible())
T.ReleaseNative()
assert(not second.tartarusEquipped:IsShown())
send("BAG_UPDATE_DELAYED");flush();assert(not second.tartarusEquipped:IsShown())
print("Equipped state, native sets and items, gear-only macros, detached mouse cells and restore passed.")
